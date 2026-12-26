# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
import base64
from datetime import datetime, timezone
from hashlib import sha256
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile


def file_digest(path):
    digest = sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return "sha256:" + digest.hexdigest()


def stage_qa(ipa, root, notes, commit):
    match = re.fullmatch(r"(?:Nox|nosociety|KyoTok)_([0-9]+\.[0-9]+\.[0-9]+)(?:_(cc-[1-9][0-9]{0,8}))?\.ipa", ipa.name)
    if not match:
        raise ValueError("Invalid IPA filename")
    version = match[1]
    with ZipFile(ipa) as archive:
        paths = archive.namelist()
        app = next(name for name in paths if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", name))
        if app.removesuffix("Info.plist") + "Frameworks/KyoTok.dylib" not in paths:
            raise ValueError("KyoTok.dylib is missing from the IPA")
        info = plistlib.loads(archive.read(app))
        tiktok = info["CFBundleShortVersionString"]
        release_id = info.get("KyoTokReleaseID")
        build = info.get("KyoTokBuildNumber")
        raw_title = info.get("KyoTokUpdateName")
        update_name = raw_title.strip() if isinstance(raw_title, str) else ""
        if len(update_name) > 60 or any(ord(char) < 32 or ord(char) == 127 for char in update_name):
            update_name = ""
        if (info.get("KyoTokDisplayVersion") != version or type(build) is not int or not 1 <= build <= 999999999 or
                release_id != f"cc-{build}" or not info.get("KyoTokBuildSignature")):
            raise ValueError("QA requires an IPA with signed release metadata")
        if match[2] is not None and match[2] != release_id:
            raise ValueError("IPA filename does not match the embedded release ID")

    root.mkdir(parents=True, exist_ok=True)
    folder = root / "qa-files"
    folder.mkdir(exist_ok=True)
    feed = root / "releases.json"
    asset_name = f"KyoTok_{version}_{release_id}.ipa"
    target = folder / asset_name
    tag = f"v{version}"
    before = json.loads(feed.read_text(encoding="utf-8")) if feed.exists() else []
    if not isinstance(before, list):
        raise ValueError("Expected a release array")
    identity = lambda item: item.get("release_id") or item.get("tag_name")
    previous = next((row for row in before if identity(row) == release_id), None)
    if (previous and not previous.get("qa_only")) or (root / "files" / asset_name).exists():
        raise ValueError("A public release cannot be moved to QA. Set a new build.")
    with tempfile.TemporaryDirectory(prefix=".kyotok-ipa-", dir=folder) as staging:
        stage = Path(staging) / asset_name
        shutil.copyfile(ipa, stage)
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        stage.chmod(0o644)
        digest = file_digest(stage)
        size = stage.stat().st_size
        asset = {
            "name": asset_name, "size": size, "digest": digest,
            "browser_download_url": "https://edge.yukihoshi.online:60000/files/" + asset_name,
        }
        key = Path(os.environ.get("KYOTOK_SIGN_KEY") or Path.home() / ".config/kyotok/release-signing.pem")
        fields = {"release_id": release_id, "version": version, "build": build, "tiktok_version": tiktok,
                  "name": asset_name, "size": size, "sha256": digest.removeprefix("sha256:"), "qa_only": True}
        manifest = json.dumps(fields, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
        signature = subprocess.run(["openssl", "dgst", "-sha256", "-sign", str(key)],
                                   input=manifest.encode(), check=True, capture_output=True).stdout
        public_key = subprocess.run(["openssl", "pkey", "-in", str(key), "-pubout"],
                                    check=True, capture_output=True).stdout
        public = Path(staging) / "public.pem"
        public.write_bytes(public_key)
        proof = Path(staging) / "manifest.sig"
        proof.write_bytes(signature)
        subprocess.run(["openssl", "dgst", "-sha256", "-verify", str(public), "-signature", str(proof)],
                       input=manifest.encode(), check=True, capture_output=True)
        try:
            os.link(stage, target)
        except FileExistsError:
            if target.stat().st_size != size or file_digest(target) != digest:
                raise ValueError(f"{target.name} already exists with different content. Set a new version.")
    release = {
        "tag_name": tag,
        "name": f"Nox {version}" + (f" · {update_name}" if update_name and update_name.lower() not in ("nosociety", "nox") else ""),
        "body": notes,
        "published_at": datetime.now(timezone.utc).isoformat(),
        "mod_version": version,
        "tiktok_version": tiktok,
        "source_commit": commit or None,
        "prerelease": False,
        "assets": [asset],
        "release_id": release_id,
        "mod_build": build,
        "manifest": manifest,
        "manifest_signature": base64.b64encode(signature).decode(),
        "qa_only": True,
    }
    fd, temporary = tempfile.mkstemp(prefix=".releases-", dir=root)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump([release, *(r for r in before if identity(r) != identity(release))], handle, ensure_ascii=False, indent=2)
            handle.write("\n")
            handle.flush()
            os.fsync(handle.fileno())
        os.chmod(temporary, 0o644)
        os.replace(temporary, feed)
    finally:
        Path(temporary).unlink(missing_ok=True)
    return release


if __name__ == "__main__":
    args = sys.argv[1:]
    if args[:1] == ["--qa"]:
        args = args[1:]
    if len(args) != 4:
        raise SystemExit("Usage: publish-ipa.py [--qa] IPA RELEASE_DIR NOTES COMMIT")
    ipa, root, notes, commit = args
    release = stage_qa(Path(ipa), Path(root), notes, commit)
    print(release["assets"][0]["digest"].removeprefix("sha256:"))
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
