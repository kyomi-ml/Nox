#!/usr/bin/env bash
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
set -euo pipefail

BUILD_ONLY=0
if [[ "${1:-}" == "--build-only" ]]; then BUILD_ONLY=1; shift; fi
NOTES="${1:-Обновление Nox: улучшения стабильности и новые функции.}"
ROOT="${KYOTOK_BUILD_ROOT:-/root/kyotok-build}"
INPUT_IPA="${KYOTOK_INPUT_IPA:-$ROOT/input.ipa}"

export THEOS="${THEOS:-/root/theos}"
export PATH="/usr/local/bin:/usr/bin:/bin:/root/.local/bin:$THEOS/toolchain/linux/iphone/bin"

if [[ ! -f "$ROOT/tools/prepare-ipa-app.py" || ! -d "$ROOT/build/sumi-icons" || ! -d "$ROOT/build/fonts" ]]; then
  printf 'Sync the KyoTok source and build assets into %s before building.\n' "$ROOT" >&2
  exit 1
fi

VER=$(awk '/^Version:/ {print $2}' "$ROOT/src/control")
BUILD_NO=$(awk '/^#define CLD_BUILD / {print $3}' "$ROOT/src/Core/CLDVersion.h")
RELEASE_ID=$(awk -F'"' '/^#define CLD_RELEASE_ID / {print $2}' "$ROOT/src/Core/CLDVersion.h")
UPDATE_NAME=$(awk -F'"' '/^#define CLD_UPDATE_NAME / {print $2}' "$ROOT/src/Core/CLDVersion.h")
[[ "$VER" =~ ^[0-9]+(\.[0-9]+){2}$ && "$BUILD_NO" =~ ^[0-9]+$ && "$RELEASE_ID" == "cc-$BUILD_NO" ]]

cd "$ROOT/src"
python3 -B Core/gen-loc.py --check
python3 -B Core/gen-compat.py --check
make -j"${KYOTOK_BUILD_JOBS:-2}" FINALPACKAGE=1 2>&1 | tail -15

cd "$ROOT"
bash "$ROOT/tools/sign-build.sh" "$ROOT/src/.theos/obj/arm64/KyoTok.dylib"

DYLIB="$ROOT/src/.theos/obj/arm64/KyoTok.dylib"
OUT="$ROOT/build/out"
mkdir -p "$OUT"

WORK=$(mktemp -d)
trap 'rm -rf -- "$WORK"' EXIT
SOURCE="$WORK/source"
PACKED_IPA="$WORK/Nox_${VER}_${RELEASE_ID}.ipa"
unzip -q "$INPUT_IPA" -d "$SOURCE"
APP=$(find "$SOURCE/Payload" -mindepth 1 -maxdepth 1 -type d -name '*.app' -print -quit)
[ -n "$APP" ] || { echo "Input IPA does not contain an app" >&2; exit 1; }
STAGED_TWEAK="$WORK/KyoTok.dylib"
cp "$DYLIB" "$STAGED_TWEAK"
install_name_tool -change /Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate \
  @rpath/CydiaSubstrate.framework/CydiaSubstrate "$STAGED_TWEAK"
MODULE_MODE=$(python3 "$ROOT/tools/prepare-ipa-app.py" prepare "$APP" "$STAGED_TWEAK")
CYAN_MODULE=()
if [[ "$MODULE_MODE" == clean ]]; then CYAN_MODULE=(-f "$STAGED_TWEAK"); fi

cp "$ROOT/build/fonts/"* "$APP/"

(cd "$SOURCE" && zip -q -r -0 "$WORK/prepared.ipa" Payload)
rm -rf -- "$SOURCE"

# The intermediate archive is unpacked again below. Compress only the final payload.
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
cyan -i "$WORK/prepared.ipa" -o "$PACKED_IPA" "${CYAN_MODULE[@]}" \
  -b com.zhiliaoapp.musically -n Nox -m 15.0 -e -q -c 0 -s \
  -l "$ROOT/build/info-additions.plist" --overwrite
rm -f -- "$WORK/prepared.ipa"

APPDIR=$(unzip -Z1 "$PACKED_IPA" | awk -F/ '$2 ~ /\.app$/ && !d {d=$1"/"$2} END{print d}')
DROP=$(unzip -Z1 "$PACKED_IPA" | grep "^$APPDIR/Languages/[^/]*\.zip$" \
       | grep -v -E "/Languages/(en|ru|ja)(\.zip|-)" || true)
if [ -n "$DROP" ]; then
  echo "$DROP" | xargs zip -q -d "$PACKED_IPA"
fi

ES="$WORK/package"; mkdir -p "$ES"
MINENT="$ES/min.plist"
cat > "$MINENT" <<'PL'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>get-task-allow</key><true/></dict></plist>
PL
( cd "$ES" && unzip -q "$PACKED_IPA" )
APP2="$(find "$ES/Payload" -maxdepth 1 -type d -name '*.app' -print -quit)"
[ -n "$APP2" ] || { echo "Packaged IPA does not contain an app" >&2; exit 1; }
python3 "$ROOT/build/install-icons.py" "$APP2" "$ROOT/build/sumi-icons"
rm -rf "$APP2/Launch Screen I18N.storyboardc" "$APP2/LaunchScreenKyoTok.storyboardc"
python3 - "$APP2/Info.plist" "$VER" "$BUILD_NO" "$RELEASE_ID" "$UPDATE_NAME" <<'PY'
import plistlib, sys
p, version, build, release_id, update_name = sys.argv[1:]
d = plistlib.load(open(p, 'rb'))
d.update(NoxAuthor="@stesnyaashka", NoxSource="https://github.com/Kyomi-ml/Nox", KyoTokDisplayVersion=version, KyoTokBuildNumber=int(build), KyoTokReleaseID=release_id)
d['KyoTokUpdateName'] = update_name
plistlib.dump(d, open(p, 'wb'), fmt=plistlib.FMT_BINARY)
PY
python3 "$ROOT/tools/prepare-ipa-app.py" verify "$APP2"
while IFS= read -r b; do
  magic="$(od -An -tx1 -N4 "$b" 2>/dev/null | tr -d ' \n')"
  [ "$magic" = "cffaedfe" ] || continue
  ldid -e "$b" 2>/dev/null | grep -q '<key>' && continue
  ldid -S"$MINENT" "$b" 2>/dev/null || true
done < <(find "$APP2" -type f)
( cd "$ES" && rm -f -- "$PACKED_IPA" && zip -q -r -X -9 "$PACKED_IPA" Payload )
rm -rf -- "$ES"

python3 -B "$ROOT/build/check-ipa.py" "$PACKED_IPA"
OUT_IPA="$OUT/Nox_${VER}_${RELEASE_ID}.ipa"
if [[ -f "$OUT_IPA" ]]; then
  backup="$(mktemp -d "$OUT/previous.XXXXXXXX")"
  ln -- "$OUT_IPA" "$backup/$(basename "$OUT_IPA")" || cp -p -- "$OUT_IPA" "$backup/"
fi
mv "$PACKED_IPA" "$OUT_IPA"
if (( BUILD_ONLY )); then printf '%s\n' "$OUT_IPA"; exit 0; fi

RELEASES_DIR="/var/lib/kyotok/releases"
mkdir -p "$RELEASES_DIR"
COMMIT="$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || true)"
SHA="$(flock "$RELEASES_DIR/.publish.lock" python3 -I "$ROOT/tools/publish-ipa.py" --qa "$OUT_IPA" "$RELEASES_DIR" "$NOTES" "$COMMIT")"
printf 'Staged for QA: %s (%s)\n' "$RELEASE_ID" "$SHA"
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
