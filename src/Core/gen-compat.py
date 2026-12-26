# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
"""Regenerate the class inventory for the local compatibility screen."""
import re
import sys
from pathlib import Path

src = Path(__file__).resolve().parents[1]
files = re.findall(r'[\w/]+\.x\b', (src / "Makefile").read_text(encoding="utf-8"))
names = set()
for file in files:
    text = (src / file).read_text(encoding="utf-8-sig")
    names.update(re.findall(r"^\s*%hook\s+((?:AWE|TTK|TikTok)\w+)\b", text, re.M))
if not names:
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    sys.exit("No TikTok hook targets found")
output = src / "Core/CLDHookTargets.inc"
rows = [f'    @"{name}",' for name in sorted(names)]
notice = "// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data."
rows.insert(len(rows) // 2, notice)
rows = [notice, *rows, notice]
data = ("\n".join(rows) + "\n").encode()
if "--check" in sys.argv:
    if output.read_bytes() != data:
        sys.exit("Run python3 src/Core/gen-compat.py")
else:
    output.write_bytes(data)
print(f"{len(names)} TikTok class names")
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
