# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
import os
import plistlib
import re
import shutil
import subprocess
import sys
from pathlib import Path


TWEAK_NAME = "KyoTok.dylib"
LOAD_PATH = "@rpath/" + TWEAK_NAME
SUBSTRATE_FRAMEWORK = "/CydiaSubstrate.framework/CydiaSubstrate"
EMBEDDED_LIBRARY = re.compile(r"@(?:rpath/|(?:executable_path|loader_path)/Frameworks/)([a-zA-Z0-9._-]+\.dylib)")


def dependencies(executable):
    output = subprocess.check_output(["otool", "-arch", "arm64", "-L", str(executable)], text=True)
    return [line.strip().split(" (compatibility version", 1)[0] for line in output.splitlines() if line.startswith("\t")]


def bundle_layout(app):
    with (app / "Info.plist").open("rb") as plist:
        info = plistlib.load(plist)
    name = info.get("CFBundleExecutable")
    if not isinstance(name, str) or not name or Path(name).name != name:
        raise ValueError("Invalid CFBundleExecutable in the input app")
    executable = app / name
    frameworks = app / "Frameworks"
    return info, executable, frameworks


def embedded_tweaks(executable):
    return [(path, match[1]) for path in dependencies(executable) if (match := EMBEDDED_LIBRARY.fullmatch(path))]


def verify(app, display_name="Nox"):
    info, executable, frameworks = bundle_layout(app)
    links = embedded_tweaks(executable)
    if len(links) != 1 or links[0][1] != TWEAK_NAME or not (frameworks / TWEAK_NAME).is_file():
        raise ValueError("Expected exactly one embedded KyoTok module in the packaged app")
    if info.get("CFBundleDisplayName") != display_name:
        raise ValueError(f"Expected CFBundleDisplayName {display_name!r}")
    if "@rpath" + SUBSTRATE_FRAMEWORK not in dependencies(frameworks / TWEAK_NAME):
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        raise ValueError("The packaged module lacks the bundled Substrate dependency")
    if not (frameworks / SUBSTRATE_FRAMEWORK.lstrip("/")).is_file():
        raise ValueError("The packaged app lacks the Substrate framework")


def prepare(app, tweak, previous=None):
    info, executable, frameworks = bundle_layout(app)
    links = embedded_tweaks(executable)
    if not links:
        if previous:
            raise ValueError("The input has no embedded module to replace")
        return "clean"
    if len(links) != 1:
        raise ValueError("The input app has multiple embedded modules. Start with a clean base app")

    path, filename = links[0]
    old_module = frameworks / filename
    display = info.get("CFBundleDisplayName") or info.get("CFBundleName") or ""
    if previous and filename != previous:
        raise ValueError("The embedded module does not match KYOTOK_REPLACE_DYLIB")
    if not previous and filename != TWEAK_NAME and Path(filename).stem.casefold() != str(display).casefold():
        raise ValueError("The embedded module does not match the app name. Set KYOTOK_REPLACE_DYLIB explicitly")
    if not old_module.is_file() or not any(ref.endswith(SUBSTRATE_FRAMEWORK) for ref in dependencies(old_module)):
        raise ValueError("The embedded module is missing or does not depend on Substrate")

    if path != LOAD_PATH:
        subprocess.run(["install_name_tool", "-change", path, LOAD_PATH, str(executable)], check=True)
    shutil.copyfile(tweak, frameworks / TWEAK_NAME)
    if filename != TWEAK_NAME:
        old_module.unlink()
    return "prepared"


if __name__ == "__main__":
    try:
        mode, bundle, *args = sys.argv[1:]
        if mode == "prepare" and len(args) == 1:
            print(prepare(Path(bundle), Path(args[0]), os.environ.get("KYOTOK_REPLACE_DYLIB")))
        elif mode == "verify" and len(args) <= 1:
            verify(Path(bundle), *args)
        else:
            raise ValueError("Use prepare <app> <dylib> or verify <app>")
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(f"IPA module: {error}")
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
