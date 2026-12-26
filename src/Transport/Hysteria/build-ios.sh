#!/usr/bin/env bash
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
set -euo pipefail

if [[ $# != 1 || "$1" != /* ]]; then
  printf 'Usage: %s /absolute/output/libKyoHy.a\n' "$0" >&2
  exit 2
fi

output=$1
here=$(cd "$(dirname "$0")" && pwd)
theos=${THEOS:?Set THEOS to the native KyoTok toolchain directory}
tools=${KYOTOK_IOS_TOOLS:-$theos/toolchain/linux/iphone/bin}
export KYOTOK_CGO_SDK=${KYOTOK_IOS_SDK:-$theos/sdks/iPhoneOS16.5.sdk}
export KYOTOK_CGO_CLANG=$tools/clang
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
go=${KYOTOK_GO:-go}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cat > "$work/cc" <<'CC'
#!/bin/sh
exec "$KYOTOK_CGO_CLANG" -target arm64-apple-ios15.0 -isysroot "$KYOTOK_CGO_SDK" "$@"
CC
chmod +x "$work/cc"
mkdir -p "$(dirname "$output")"
cd "$here"

GOTOOLCHAIN=local GOOS=ios GOARCH=arm64 CGO_ENABLED=1 CC="$work/cc" \
  "$go" build -mod=readonly -p="${KYOTOK_BUILD_JOBS:-2}" -trimpath \
  -ldflags="-extar=$tools/llvm-ar" -buildmode=c-archive -o "$output" .
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
