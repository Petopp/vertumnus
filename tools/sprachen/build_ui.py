"""Baut locale/en.json, fr.json, es.json aus der Uebersetzungstabelle."""
import json
from pathlib import Path

SP = Path(__file__).resolve().parent
ROOT = SP.parent.parent / "locale"
code = json.loads((SP / "code_keys.json").read_text(encoding="utf-8"))
tables = {"en": {}, "fr": {}, "es": {}}
seen = set()
for line in (SP / "tr_ui.txt").read_text(encoding="utf-8").split("\n"):
    if not line.strip():
        continue
    parts = line.split("|")
    assert len(parts) == 4, line
    key = parts[0].replace("\\n", "\n")
    seen.add(key)
    for lang, value in zip(("en", "fr", "es"), parts[1:]):
        tables[lang][key] = value.replace("\\n", "\n")
base = json.loads((ROOT / "de.json").read_text(encoding="utf-8"))
missing = [k for k in list(base) + code if k not in seen]
assert not missing, missing
for lang, table in tables.items():
    (ROOT / (lang + ".json")).write_text(json.dumps(table, ensure_ascii=False, indent=1), encoding="utf-8")
    print(lang, len(table))
