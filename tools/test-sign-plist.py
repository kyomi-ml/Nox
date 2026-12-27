# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
"""Exercise the signing script's plist writer with synthetic metadata, no release key."""
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
signer = (root / 'tools/sign-build.sh').read_text(encoding='utf-8')
publisher = (root / 'tools/publish-release.sh').read_text(encoding='utf-8')
writer = re.search(r'python3 -I - "\$PLIST".*?<<\x27PY\x27\n([\s\S]+?)\nPY\n', signer)
if not writer or publisher.count('"$WORK/signed-additions.plist"') != 2:
    raise SystemExit('Expected signing and packaging to use the same staged plist')
template = (root / 'build/info-additions.plist').read_bytes()
with tempfile.TemporaryDirectory() as work:
    path = Path(work) / 'template.plist'
    path.write_bytes(template)
    target = path.with_name('signed.plist')
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    command = [sys.executable, '-I', '-c', writer.group(1), str(path), 'fake-signature', 'fake-digest']
    subprocess.run([*command, str(target)], check=True)
    if not subprocess.run([*command, str(path)], capture_output=True).returncode:
        raise SystemExit('Signer accepted an existing output')
    expected = plistlib.loads(template)
    expected.update(KyoTokBuildSignature='fake-signature', KyoTokBuildHash='fake-digest')
    if plistlib.loads(target.read_bytes()) != expected or path.read_bytes() != template:
        raise SystemExit('Incorrect signed plist or changed source template')
print('Staged plist verified')
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
