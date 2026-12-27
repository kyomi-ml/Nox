# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
"""Offline regression checks for KyoTok's iOS bundle branding."""
from pathlib import Path
import plistlib
import re
import runpy
import shutil
import tempfile
import unittest
from zipfile import ZipFile

BUILD = Path(__file__).resolve().parent
BRAND = runpy.run_path(str(BUILD / "install-icons.py"))


class ControlArtworkTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.app = self.root / "Payload" / "TikTok.app"
        self.app.mkdir(parents=True)
        self.info = self.app / "Info.plist"
        self.before = plistlib.dumps({
            "CFBundleDisplayName": "KyoTok",
            "UILaunchStoryboardName": "Launch Screen I18N",
            "UILaunchStoryboardName~ipad": "OldTablet",
            "UILaunchImageFile": "Old",
            "CFBundleIcons": {"CFBundlePrimaryIcon": {"CFBundleIconName": "Old"}},
            "CFBundleIcons~ipad": {"CFBundleAlternateIcons": {"old": {}}},
        })
        self.info.write_bytes(self.before)

    def test_artwork_survives_repacking_for_both_device_families(self):
        legacy = self.app / "cld_icon_old@2x.png"
        legacy.write_bytes(b"obsolete")
        for _ in range(2):
            BRAND["install_icons"](self.app, BUILD / "sumi-icons")
            manifest = plistlib.loads(self.info.read_bytes())
            self.assertEqual(manifest["CFBundleDisplayName"], "KyoTok")
            self.assertFalse(legacy.exists())
            self.assertEqual([k for k in manifest if k.startswith("UILaunch")], ["UILaunchScreen"])
            self.assertEqual(manifest["UILaunchScreen"]["UIImageName"], "KyoLaunch")
            for family in ("CFBundleIcons", "CFBundleIcons~ipad"):
                icons = manifest[family]
                self.assertNotIn("CFBundleIconName", icons["CFBundlePrimaryIcon"])
                self.assertEqual(set(icons["CFBundleAlternateIcons"]), set(BRAND["ICON_IDS"]))
                self.assertEqual(len(icons["CFBundleAlternateIcons"]), 5)
                for entry in [icons["CFBundlePrimaryIcon"], *icons["CFBundleAlternateIcons"].values()]:
                    for stem in entry["CFBundleIconFiles"]:
                        self.assertTrue(list(self.app.glob(stem + "@*.png")), stem)
            for name in BRAND["expected_assets"]():
                self.assertEqual((self.app / name).read_bytes(), (BUILD / "sumi-icons" / name).read_bytes())
            for name in ("sun.png", "fuji.png", "KyoLaunch@2x.png", "KyoLaunch@3x.png"):
                dest = self.app if name.startswith("KyoLaunch") else self.app / "KyoTokArt"
                self.assertEqual((dest / name).read_bytes(), (BUILD / "KyoTokArt" / name).read_bytes())

# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    def test_each_icon_size_has_six_distinct_finishes(self):
        stems = BRAND["launcher_artwork"]()
        sizes = BRAND["icon_variant_sizes"](stems[0])
        self.assertEqual(len(sizes), 10)
        for file, pixels in sizes.items():
            suffix = file[len(stems[0]):]
            renders = {BRAND["asset_data"](BUILD / "sumi-icons", stem + suffix, pixels)
                       for stem in stems}
            self.assertEqual(len(renders), 6, suffix)

    def test_candidate_archive_rejects_stale_version_and_replaced_art(self):
        check = runpy.run_path(str(BUILD / "check-ipa.py"))["check"]
        header = (BUILD.parent / "src/Core/CLDVersion.h").read_text(encoding="utf-8")
        version = re.search(r'CLD_VERSION @"([^"]+)"', header)[1]
        base = re.search(r'CLD_TIKTOK_VERSION @"([^"]+)"', header)[1]
        build = int(re.search(r'CLD_BUILD (\d+)', header)[1])
        target = self.root / f"Nox_{version}_cc-{build}.ipa"
        BRAND["install_icons"](self.app, BUILD / "sumi-icons")
        info = plistlib.loads(self.info.read_bytes())
        info.update(CFBundleDisplayName="Nox", CFBundleShortVersionString=base,
                    NoxAuthor="@stesnyaashka", NoxSource="https://github.com/Kyomi-ml/Nox",
                    KyoTokDisplayVersion=version, KyoTokBuildNumber=build,
                    KyoTokReleaseID=f"cc-{build}", KyoTokBuildSignature="fixture", KyoTokBuildHash="fixture")

        def pack():
            self.info.write_bytes(plistlib.dumps(info))
            with ZipFile(target, "w") as archive:
                for member in self.app.rglob("*"):
                    if member.is_file():
                        archive.write(member, member.relative_to(self.root).as_posix())
                archive.writestr("Payload/TikTok.app/Frameworks/KyoTok.dylib", b"fixture")

        for font in (BUILD / "fonts").glob("*.ttf"):
            shutil.copyfile(font, self.app / font.name)
        shippori = self.app / "Shippori Mincho.ttf"
        shippori.unlink()
        pack()
        with self.assertRaisesRegex(KeyError, "Shippori Mincho"):
            check(target)
        shutil.copyfile(BUILD / "fonts" / shippori.name, shippori)
        pack()
        check(target)
        for key in ("NoxAuthor", "NoxSource"):
            value = info.pop(key)
            pack()
            with self.assertRaisesRegex(ValueError, key):
                check(target)
            info[key] = value
        info["KyoTokBuildNumber"] = build - 1
        pack()
        with self.assertRaisesRegex(ValueError, "KyoTokBuildNumber"):
            check(target)
        info["KyoTokBuildNumber"] = build
        (self.app / "KyoLaunch@3x.png").write_bytes(b"old")
        pack()
        with self.assertRaisesRegex(ValueError, "KyoLaunch@3x"):
            check(target)

    def test_invalid_portrait_does_not_replace_launch_configuration(self):
        assets = self.root / "sumi-icons"
        shutil.copytree(BUILD / "sumi-icons", assets)
        art = self.root / "KyoTokArt"
        art.mkdir()
        for scale in (2, 3):
            shutil.copyfile(BUILD / "KyoTokArt" / "KyoLaunch@2x.png", art / f"KyoLaunch@{scale}x.png")
        with self.assertRaisesRegex(ValueError, "KyoLaunch@3x"):
            BRAND["install_icons"](self.app, assets)
        self.assertEqual(self.info.read_bytes(), self.before)


if __name__ == "__main__":
    unittest.main()
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
