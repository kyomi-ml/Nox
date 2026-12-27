#!/usr/bin/env bash
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
set -euo pipefail
BOX=kyotok
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
EXTRAS="${KYOTOK_EXTRAS:-$HOME/.kyotok-extract/extras}"
SWIFT="$ROOT/patcher/scripts/setup-toolchain.sh"
if (( $# > 1 )) || [[ $# == 1 && "$1" != --with-patcher ]]; then
  echo "usage: bash tools/setup-linux.sh [--with-patcher]" >&2
  exit 2
fi
if [[ $# == 1 && ! -f "$SWIFT" ]]; then
  echo "This checkout has no Swift patcher. Use the default setup." >&2
  exit 1
fi
export THEOS="$HOME/theos"
if [[ ! -d "$THEOS/makefiles" && -e "$THEOS" ]] &&
   [[ ! -d "$THEOS" || -n "$(ls -A "$THEOS")" ]]; then
  echo "Theos needs an empty destination. Keep the two SDKs in $EXTRAS/sdks before the initial clone." >&2
  exit 1
fi
SDKS=(iPhoneOS16.5.sdk iPhoneOS15.6.sdk)
for sdk in "${SDKS[@]}"; do
  if [[ ! -d "$THEOS/sdks/$sdk" && ! -d "$EXTRAS/sdks/$sdk" ]]; then
    echo "Missing SDK: $EXTRAS/sdks/$sdk" >&2
    exit 1
  fi
done

if [ -z "${CONTAINER_ID:-}" ] && [ ! -f /run/.containerenv ]; then
  command -v distrobox >/dev/null || { echo "install podman + distrobox first"; exit 1; }
  distrobox list | grep -qw "$BOX" || distrobox create -Y -n "$BOX" -i docker.io/library/ubuntu:24.04 || exit 1
  exec distrobox enter "$BOX" -- env KYOTOK_EXTRAS="$EXTRAS" bash "$ROOT/tools/setup-linux.sh" "$@"
fi

echo "== apt packages"
sudo DEBIAN_FRONTEND=noninteractive apt-get update -qq
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
  build-essential git curl wget zip unzip xz-utils file binutils perl fakeroot rsync xxd openssl \
  python3 python3-pip python3-venv python3-pil pipx \
  libssl-dev zlib1g-dev libxml2 libedit2 libncurses6 libtinfo6 libcurl4t64 libsqlite3-0 libz3-4 \
  ca-certificates >/dev/null || exit 1

echo "== Theos"
if [ ! -d "$THEOS/makefiles" ]; then
  git clone --recursive https://github.com/theos/theos.git "$THEOS" || exit 1
fi
if [ ! -x "$THEOS/toolchain/linux/iphone/bin/clang" ]; then
  mkdir -p "$THEOS/toolchain"
  curl -fsSL https://github.com/L1ghtmann/llvm-project/releases/latest/download/iOSToolchain-x86_64.tar.xz \
    | tar -xJ -C "$THEOS/toolchain" || exit 1
fi
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
if ldd "$THEOS/toolchain/linux/iphone/bin/clang" | grep 'libtinfo.so.5 => not found' >/dev/null; then
  # Only accept a package authenticated by APT. Do not fetch a loose .deb.
  sudo apt-get -y --no-install-recommends -o APT::Get::AllowUnauthenticated=false install libtinfo5 || {
    echo "No authenticated libtinfo5. Configure a signed compatible APT source or supply a toolchain linked to libtinfo6." >&2
    exit 1
  }
fi
mkdir -p "$THEOS/sdks"
for s in "${SDKS[@]}"; do
  [ -d "$THEOS/sdks/$s" ] || cp -a "$EXTRAS/sdks/$s" "$THEOS/sdks/" || { echo "SDK $s missing in $EXTRAS/sdks"; exit 1; }
done
grep -q 'export THEOS=' "$HOME/.bashrc" 2>/dev/null || echo 'export THEOS=~/theos' >> "$HOME/.bashrc"

echo "== ldid"
if ! command -v ldid >/dev/null && [ ! -x "$HOME/.local/bin/ldid" ]; then
  mkdir -p "$HOME/.local/bin"
  curl -fsSL -o "$HOME/.local/bin/ldid" https://github.com/ProcursusTeam/ldid/releases/latest/download/ldid_linux_x86_64 \
    && chmod +x "$HOME/.local/bin/ldid" || exit 1
fi

echo "== ipsw (blacktop) — used by tools/analysis verify scripts (ipsw macho info)"
if [ ! -x "$HOME/.local/bin/ipsw" ]; then
  U=$(curl -fsSL https://api.github.com/repos/blacktop/ipsw/releases/latest | python3 -I -c \
    'import json,sys;print([a["browser_download_url"] for a in json.load(sys.stdin)["assets"] if a["name"].startswith("ipsw_") and a["name"].endswith("_linux_x86_64.tar.gz")][0])') || exit 1
  T=$(mktemp -d); curl -fsSL "$U" | tar xz -C "$T" && install -m755 "$T/ipsw" "$HOME/.local/bin/ipsw" || exit 1
fi

echo "== cyan (pyzule-rw) + Pillow"
if [ ! -x "$HOME/.local/bin/cyan" ]; then
  pipx install --force https://github.com/asdfzxcvbn/pyzule-rw/archive/main.zip || exit 1
  pipx inject cyan pillow || exit 1
fi

if [[ $# == 1 ]]; then
  echo "== Swift toolchain for the patcher"
  bash "$SWIFT"
fi

echo "== versions"
"$THEOS/toolchain/linux/iphone/bin/clang" --version | sed -n '1p'
"$HOME/.local/bin/cyan" --help >/dev/null 2>&1
echo "cyan ok"
echo "== done"
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
