#!/usr/bin/env bash
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KEY="${KYOTOK_SIGN_KEY:-$HOME/.config/kyotok/release-signing.pem}"
DYLIB="${1:-$ROOT/src/.theos/obj/arm64/KyoTok.dylib}"
PLIST="$ROOT/build/info-additions.plist"
OUTPUT="${2:?usage: sign-build.sh <dylib> <new-plist-path>}"
TOOLDIR="$ROOT/tools/signtool"

[ -f "$KEY" ]   || { echo "ABORT: signing key not found at $KEY (generate it once, keep it out of the repo)"; exit 1; }
[ -f "$DYLIB" ] || { echo "ABORT: dylib not found ($DYLIB) — run build/build.sh first"; exit 1; }
[ -f "$PLIST" ] || { echo "ABORT: $PLIST missing"; exit 1; }

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

PUB="$TMP/pub.pem"
openssl ec -in "$KEY" -pubout -conv_form uncompressed -out "$PUB" 2>/dev/null
openssl pkey -pubin -in "$PUB" -outform DER -out "$TMP/pub.der"
python3 -I - "$TMP/pub.der" "$ROOT/src/Features/Guard/CLDIntegrity.m" <<'PY'
import re
import sys
from pathlib import Path

key, source = map(Path, sys.argv[1:])
declaration = re.search(r"kCLDPub\[65\]\s*=\s*\{([^}]+)\}", source.read_text(encoding="utf-8-sig"))
expected = bytes(int(pair, 16) for pair in re.findall(r"0x([\da-fA-F]{2})", declaration[1])) if declaration else b""
if len(expected) != 65 or not key.read_bytes().endswith(expected):
    sys.exit("ABORT: release signing key does not match the key trusted by the iOS module")
PY

# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
cc -O2 -o "$TMP/cld-machhash" "$TOOLDIR/machhash-main.c" "$ROOT/src/Features/Guard/CLDMachHash.c"
HEX="$("$TMP/cld-machhash" "$DYLIB")"
[ "${#HEX}" -eq 64 ] || { echo "ABORT: bad digest '$HEX'"; exit 1; }
echo "__TEXT sha256: $HEX"

printf '%s' "$HEX" | xxd -r -p > "$TMP/digest.bin"
[ "$(wc -c < "$TMP/digest.bin")" -eq 32 ] || { echo "ABORT: digest not 32 bytes"; exit 1; }
openssl pkeyutl -sign -inkey "$KEY" -in "$TMP/digest.bin" -out "$TMP/sig.der"
if ! openssl pkeyutl -verify -pubin -inkey "$PUB" -in "$TMP/digest.bin" -sigfile "$TMP/sig.der" >/dev/null 2>&1; then
  echo "ABORT: self-verify failed" >&2
  exit 1
fi
SIG_B64="$(base64 -w0 < "$TMP/sig.der")"
HASH_B64="$(printf '%s' "$HEX" | xxd -r -p | base64 -w0)"

python3 -I - "$PLIST" "$SIG_B64" "$HASH_B64" "$OUTPUT" <<'PY'
import plistlib, sys
path, sig, h, output = sys.argv[1:]
with open(path, 'rb') as template:
    d = plistlib.load(template)
d['KyoTokBuildSignature'] = sig
d['KyoTokBuildHash'] = h
with open(output, 'xb') as signed:
    plistlib.dump(d, signed)
print('wrote KyoTokBuildSignature / KyoTokBuildHash to', output)
PY

echo "self-verify: OK"
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
