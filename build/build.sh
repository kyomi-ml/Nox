#!/usr/bin/env bash
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
set -euo pipefail
export THEOS="$HOME/theos"
SRC="$(cd "$(dirname "$0")/../src" && pwd)"
cd "$SRC"
python3 -B Core/gen-loc.py --check

# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
make clean >/dev/null 2>&1 || true
make FINALPACKAGE=1 "$@" 2>&1 | tail -25

echo "--- artifacts ---"
find "$SRC/.theos/obj" -name '*.dylib' -exec sh -c 'echo "$1"; file "$1"' _ {} \;
find "$SRC/packages" -name '*.deb' 2>/dev/null -exec ls -la {} \; || true
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
