# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
"""Check the exact local Nox archive against the sources used to build it."""
import argparse
import plistlib
from pathlib import Path
import re
import runpy
from zipfile import ZipFile, BadZipFile


HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def check(path):
    version = (ROOT / "src/Core/CLDVersion.h").read_text(encoding="utf-8")
    values = dict(re.findall(r'^#define CLD_(\w+) @?"?([\w.\-]+)"?$', version, re.M))
    release = values["RELEASE_ID"]
    if release != "cc-" + values["BUILD"]:
        raise ValueError("Build number and release ID disagree")
    name = f'Nox_{values["VERSION"]}_{release}.ipa'
    if path.name != name:
        raise ValueError(f"Expected {name} for this source tree")
    branding = runpy.run_path(str(HERE / "install-icons.py"))
    with ZipFile(path) as archive:
        names = archive.namelist()
        if len(set(names)) != len(names):
            raise ValueError("Duplicate archive members")
        plists = [n for n in names if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", n)]
        if len(plists) != 1:
            raise ValueError("Expected one main application")
        base = plists[0].removesuffix("Info.plist")
        info = plistlib.loads(archive.read(plists[0]))
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        for key, value in {
            "CFBundleDisplayName": "Nox",
            "NoxAuthor": "@stesnyaashka",
            "NoxSource": "https://github.com/Kyomi-ml/Nox",
            "KyoTokDisplayVersion": values["VERSION"],
            "KyoTokBuildNumber": int(values["BUILD"]),
            "KyoTokReleaseID": release,
            "CFBundleShortVersionString": values["TIKTOK_VERSION"],
        }.items():
            if info.get(key) != value:
                raise ValueError(f"Wrong {key}")
        if not info.get("KyoTokBuildSignature") or not info.get("KyoTokBuildHash"):
            raise ValueError("Missing build integrity metadata")
        if base + "Frameworks/KyoTok.dylib" not in names:
            raise ValueError("Missing module")
        if info["UILaunchScreen"]["UIImageName"] != "KyoLaunch":
            raise ValueError("Unexpected launch image")
        for suffix in ("", "~ipad"):
            icons = info["CFBundleIcons" + suffix]
            if set(icons["CFBundleAlternateIcons"]) != set(branding["ICON_IDS"]):
                raise ValueError(f"Wrong alternate icons for CFBundleIcons{suffix}")
            if icons["CFBundlePrimaryIcon"] != branding["icon_reference"](branding["PRIMARY_ICON"], bool(suffix)):
                raise ValueError(f"Wrong primary icon for CFBundleIcons{suffix}")
        artwork = {n: HERE / "sumi-icons" / n for n in branding["expected_assets"]()}
        for n in ("KyoLaunch@2x.png", "KyoLaunch@3x.png", "KyoTokArt/sun.png", "KyoTokArt/fuji.png"):
            artwork[n] = HERE / "KyoTokArt" / Path(n).name
        for name, source in artwork.items():
            if archive.read(base + name) != source.read_bytes():
                raise ValueError(f"Artwork mismatch: {name}")
        fonts = ("Manrope", "Onest", "Rubik", "Shippori Mincho", "Shippori Mincho Bold",
                 "Zen Maru Gothic", "Zen Maru Gothic Bold")
        for font in fonts:
            file = font + ".ttf"
            if archive.read(base + file) != (HERE / "fonts" / file).read_bytes():
                raise ValueError(f"Bundled font mismatch: {file}")
        if archive.testzip() is not None:
            raise ValueError("Archive CRC mismatch")
        print(f"{release}: {len(names)} entries, {len(artwork)} matching images, {len(fonts)} fonts, metadata and CRC OK")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    try:
        check(parser.parse_args().archive)
    except (OSError, KeyError, ValueError, BadZipFile, plistlib.InvalidFileException) as error:
        parser.exit(1, f"IPA check failed: {error}\n")
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
