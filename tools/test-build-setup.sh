#!/usr/bin/env bash
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
# Run the real installer in a private HOME with fake package managers and compilers.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf -- "$WORK"' EXIT
export HOME="$WORK/home" CONTAINER_ID=fixture
export KYOTOK_EXTRAS="$WORK/local SDKs"
export PATH="$WORK/bin:$PATH"
export TRACE="$WORK/setup.log"
mkdir -p "$WORK/bin" "$WORK/repo with spaces/tools" "$HOME/Claudetok/patcher/scripts" "$HOME/.local/bin"
cp "$ROOT/tools/setup-linux.sh" "$WORK/repo with spaces/tools"
SETUP="$WORK/repo with spaces/tools/setup-linux.sh"
printf 'exit 79\n' > "$HOME/Claudetok/patcher/scripts/setup-toolchain.sh"
for command in curl sudo git ldd pipx; do
  cat > "$WORK/bin/$command" <<'STUB'
#!/usr/bin/env bash
set -eu
echo "${0##*/} $*" >> "$TRACE"
case "${0##*/}" in
  sudo)
    [[ "$*" == *"apt-get "* ]] || exit 81
    [[ "$*" != *"install libtinfo5"* || -z "${REJECT_PACKAGE:-}" ]] || exit 82 ;;
  git)
    [[ ! -e "$THEOS" ]] || exit 83
    mkdir -p "$THEOS/makefiles" "$THEOS/toolchain/linux/iphone/bin"
    cp "$HOME/.local/bin/cyan" "$THEOS/toolchain/linux/iphone/bin/clang" ;;
  ldd) echo 'libtinfo.so.5 => not found' ;;
  *) exit 84 ;;
esac
STUB
  chmod +x "$WORK/bin/$command"
done
for tool in ipsw cyan ldid; do
  printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/.local/bin/$tool"
  chmod +x "$HOME/.local/bin/$tool"
done
for sdk in iPhoneOS16.5.sdk iPhoneOS15.6.sdk; do
  mkdir -p "$KYOTOK_EXTRAS/sdks/$sdk"
done
if bash "$SETUP" --with-patcher >/dev/null 2>&1; then exit 1; fi
[[ ! -e "$TRACE" ]]
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
if REJECT_PACKAGE=1 bash "$SETUP" >/dev/null 2>&1; then exit 1; fi
grep -q 'AllowUnauthenticated=false install libtinfo5' "$TRACE"
[[ ! -d "$HOME/theos/sdks" ]]
bash "$SETUP"
[[ -d "$HOME/theos/sdks/iPhoneOS16.5.sdk" && -d "$HOME/theos/sdks/iPhoneOS15.6.sdk" ]]
KYOTOK_EXTRAS="$WORK/absent" bash "$SETUP"
[[ "$(grep -c '^git clone ' "$TRACE")" -eq 1 ]]
if grep -E '^curl |dpkg |\.deb' "$TRACE"; then exit 1; fi
mkdir -p "$WORK/repo with spaces/patcher/scripts"
printf 'echo patcher >> "$TRACE"\n' > "$WORK/repo with spaces/patcher/scripts/setup-toolchain.sh"
bash "$SETUP" --with-patcher
grep -q '^patcher$' "$TRACE"
if [[ -f "$ROOT/patcher/scripts/setup-toolchain.sh" ]]; then
  mkdir -p "$HOME/patcher-deps/swift-tc" "$HOME/theos/toolchain/linux/iphone-swift"
  echo 'preserve' > "$HOME/patcher-deps/swift-tc/previous"
  echo 'preserve' > "$HOME/theos/toolchain/linux/iphone-swift/previous"
  echo 'invalid' > "$HOME/patcher-deps/swift-5.8-ubuntu22.04.tar.xz"
  if bash "$ROOT/patcher/scripts/setup-toolchain.sh" >/dev/null 2>&1; then exit 1; fi
  grep -q preserve "$HOME/patcher-deps/swift-tc/previous"
  grep -q preserve "$HOME/theos/toolchain/linux/iphone-swift/previous"
fi
echo "Installer checks passed"
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
