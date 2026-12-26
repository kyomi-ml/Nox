# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
import json
import re
import sys
from pathlib import Path

root = Path(__file__).parent
escapes = {"n": "\n", "r": "\r", "t": "\t", '"': '"', "\\": "\\"}


def literal(value):
    value = re.sub(r'\\([nrt"\\])', lambda match: escapes[match[1]], value)
    return json.dumps(value, ensure_ascii=False)


rows = {}
for number, entry in enumerate((root / "loc.tsv").read_text(encoding="utf-8").splitlines(), 1):
    if not entry or entry.startswith(("# ru\t", "# Nox by @stesnyaashka.")):
        continue
    fields = entry.split("\t")
    if len(fields) != 3 or not all(field.strip() for field in fields):
        raise SystemExit(f"Invalid translation row {number}: {entry!r}")
    if fields[0] in rows:
        raise SystemExit(f"Duplicate translation key on row {number}: {fields[0]!r}")
    english = fields[1]
    fields[2] += english[len(english.rstrip()):]
    rows[fields[0]] = fields

inline = set()
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
objc_string = r'@("(?:\\.|[^"\\])*")'
call = re.compile(r'\bCLDLocalized\(\s*' + r'\s*,\s*'.join([objc_string] * 3) + r'\s*\)')
for source in root.parent.rglob("*"):
    if source.suffix not in {".h", ".m", ".x"} or source.name == "CLDLocTable.h" or ".theos" in source.parts:
        continue
    for parts in call.findall(source.read_text(encoding="utf-8-sig")):
        try:
            english, russian, japanese = (json.loads(value) for value in parts)
        except json.JSONDecodeError:
            continue
        inline.add((russian, english, japanese))

output = ["static const char *kCLDLocRows[][3] = {"]
output.extend("    {" + ", ".join(map(literal, row)) + "}," for row in rows.values())
output.append("};")
output.append("static const char *kCLDInlineLocRows[][3] = {")
output.extend("    {" + ", ".join(json.dumps(value, ensure_ascii=False) for value in row) + "}," for row in sorted(inline))
output.append("};")
notice = "// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data."
output.insert(len(output) // 2, notice)
output = [notice, *output, notice]
generated = ("\n".join(output) + "\n").encode("utf-8")
target = root / "CLDLocTable.h"
if "--check" in sys.argv:
    if target.read_bytes() != generated:
        raise SystemExit("CLDLocTable.h is out of date")
else:
    target.write_bytes(generated)
print(f"{len(rows)} catalog entries and {len(inline)} inline translations")
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
