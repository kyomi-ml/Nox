# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
from pathlib import Path
import os
import plistlib
import re
import struct
import sys
import tempfile


ICON_IDS = ("sumi_ink", "sumi_sakura", "sumi_moon", "sumi_gold", "sumi_porcelain")
PRIMARY_ICON = "cld_appicon_jade"
COMMON_ICON_STEMS = (("20x20", 20), ("29x29", 29), ("40x40", 40))
TABLET_ICON_STEMS = (("76x76", 152), ("83_5x83_5", 167))
OLD_PRIMARY_PNG = re.compile(r"(?:cyan_[a-fA-F0-9]{8}|TikTok_AppIcon[0-9]*)"
                             r"(?:20x20|29x29|40x40|60x60|76x76|83\.5x83\.5)"
                             r"(?:@[123]x)?(?:~ipad)?\.png")
LOGO_SIZES = {2: 66 * 2, 3: 66 * 3}
SPLASH_SIZES = {2: 251 * 2, 3: 251 * 3}


def launcher_artwork():
    return (PRIMARY_ICON, *(f"cld_icon_{icon}" for icon in ICON_IDS))


def icon_variant_sizes(stem):
    variants = {f"{stem}@{scale}x.png": 60 * scale for scale in (2, 3)}
    for suffix, points in COMMON_ICON_STEMS:
        for scale in (2, 3):
            variants[f"{stem}_{suffix}@{scale}x.png"] = points * scale
    for suffix, pixels in TABLET_ICON_STEMS:
        variants[f"{stem}_{suffix}@2x~ipad.png"] = pixels
    return variants


def icon_reference(stem, ipad):
    files = [f"{stem}_{suffix}" for suffix, _ in COMMON_ICON_STEMS]
    if ipad:
        files.extend(f"{stem}_{suffix}" for suffix, _ in TABLET_ICON_STEMS)
    else:
        files.append(stem)
    return {"CFBundleIconFiles": files, "UIPrerenderedIcon": False}


def expected_assets():
    names = {name: size for stem in launcher_artwork() for name, size in icon_variant_sizes(stem).items()}
    for stem, sizes in (("cld_logo", LOGO_SIZES), ("cld_splash_logo_cloud", SPLASH_SIZES)):
        names.update({f"{stem}@{scale}x.png": size for scale, size in sizes.items()})
    return names


def asset_data(assets, name, size):
    path = assets / name
    data = path.read_bytes()
    if data[:16] != b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR":
        raise ValueError(f"{path} is not a PNG image")
    if len(data) < 33 or struct.unpack_from(">II", data, 16) != (size, size):
        raise ValueError(f"{path} must be {size}×{size} pixels")
    return data


def write_resource(path, data):
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as handle:
            temporary = Path(handle.name)
            handle.write(data)
        os.chmod(temporary, 0o644)
        os.replace(temporary, path)
    finally:
        if temporary is not None:
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            temporary.unlink(missing_ok=True)


def install_icons(app, assets):
    if (app.suffix != ".app" or app.parent.name != "Payload" or
            app.is_symlink() or app.parent.is_symlink() or not app.is_dir()):
        raise ValueError(f"expected a real app directory directly under Payload: {app}")
    info = app / "Info.plist"
    if info.is_symlink() or not info.is_file():
        raise ValueError(f"expected a real bundle Info.plist: {info}")
    manifest = plistlib.loads(info.read_bytes())
    if not isinstance(manifest, dict):
        raise ValueError(f"expected a dictionary in {info}")

    files = {name: asset_data(assets, name, size) for name, size in expected_assets().items()}
    for ipad, key in ((False, "CFBundleIcons"), (True, "CFBundleIcons~ipad")):
        if not isinstance(manifest.get(key), dict):
            manifest[key] = {}
        old_primary = manifest[key].get("CFBundlePrimaryIcon")
        primary = old_primary.copy() if isinstance(old_primary, dict) else {}
        primary.pop("CFBundleIconName", None)
        primary.update(icon_reference(PRIMARY_ICON, ipad))
        manifest[key]["CFBundlePrimaryIcon"] = primary
        manifest[key]["CFBundleAlternateIcons"] = {
            icon: icon_reference(f"cld_icon_{icon}", ipad) for icon in ICON_IDS
        }
    for key in ("CFBundleIconName", "CFBundleIconFile", "CFBundleIconFiles"):
        manifest.pop(key, None)
        manifest.pop(f"{key}~ipad", None)
    art = assets.parent / "KyoTokArt"
    for scale in (2, 3):
        name = f"KyoLaunch@{scale}x.png"
        data = (art / name).read_bytes()
        if data[:8] != b"\x89PNG\r\n\x1a\n" or len(data) < 33 or struct.unpack_from(">II", data, 16) != (430 * scale, 932 * scale):
            raise ValueError(f"{name} must be a portrait Control launch image")
        files[name] = data
    for key in ("UILaunchStoryboardName", "UILaunchStoryboards", "UILaunchImages",
                "UILaunchImageFile", "UILaunchScreens", "UILaunchScreen"):
        for suffix in ("", "~ipad", "~iphone"):
            manifest.pop(key + suffix, None)
    manifest["UILaunchScreen"] = {
        "UIImageName": "KyoLaunch", "UIImageRespectsSafeAreaInsets": False
    }

    artwork = app / "KyoTokArt"
    if artwork.is_symlink():
        raise ValueError("unexpected symlink for KyoTok artwork")
    artwork.mkdir(exist_ok=True, mode=0o755)
    for name in ("sun.png", "fuji.png"):
        data = (art / name).read_bytes()
        if not data.startswith(b"\x89PNG\r\n\x1a\n"):
            raise ValueError(f"invalid Control image: {name}")
        write_resource(artwork / name, data)
    for name, data in files.items():
        write_resource(app / name, data)
    write_resource(info, plistlib.dumps(manifest, fmt=plistlib.FMT_BINARY))
    for file in app.glob("*.png"):
        obsolete = file.name.startswith(("cld_icon_", "cld_appicon_jade")) or OLD_PRIMARY_PNG.fullmatch(file.name)
        if obsolete and file.name not in files and (file.is_file() or file.is_symlink()):
            file.unlink()

    print("Installed Nox primary and alternate icons:", ", ".join(ICON_IDS))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("usage: install-icons.py Payload/App.app build/sumi-icons")
    try:
        install_icons(Path(sys.argv[1]), Path(sys.argv[2]))
    except (OSError, ValueError, plistlib.InvalidFileException) as error:
        raise SystemExit(f"cannot install KyoTok branding: {error}") from error

# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
