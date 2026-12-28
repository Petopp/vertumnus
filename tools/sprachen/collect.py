"""Sammelt alle Textschluessel des Spiels und zeigt, was in den Sprachdateien fehlt."""
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from lex import literals  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent.parent
BACKSLASH = chr(92)


def unescape(raw):
    out = []
    i = 0
    while i < len(raw):
        c = raw[i]
        if c == BACKSLASH and i + 1 < len(raw):
            n = raw[i + 1]
            out.append({"n": "\n", "t": "\t", '"': '"', BACKSLASH: BACKSLASH}.get(n, BACKSLASH + n))
            i += 2
        else:
            out.append(c)
            i += 1
    return "".join(out)


def keys():
    found = {}
    dynamic = []
    for path in sorted((ROOT / "scripts").rglob("*.gd")):
        text = path.read_text(encoding="utf-8").replace("\r\n", "\n")
        for line, s, a, b in literals(text):
            before = text[max(0, a - 7):a]
            if before.endswith("Loc.t(") or before.endswith("Loc.tf(") or before.endswith("Net.t(") or text[max(0, a - 7):a].endswith("Net.tf("):
                after = text[b:b + 2].lstrip()
                if after.startswith("+"):
                    dynamic.append("%s:%d %s" % (path.name, line, s))
                else:
                    found.setdefault(unescape(s), path.name)
        for const in ("LABELS", "STATS", "RESOURCE_NAMES", "AIR_CLASS_NAMES", "TITLES", "HINTS"):
            m = re.search(r"^const %s := \{(.*?)\}" % const, text, re.S | re.M)
            if m:
                for value in re.findall(r':\s*"((?:[^"\\]|\\.)*)"', m.group(1)):
                    found.setdefault(unescape(value), path.name)
    return found, dynamic


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    found, dynamic = keys()
    base = json.loads((ROOT / "locale" / "de.json").read_text(encoding="utf-8"))
    code = [k for k in found if k not in base]
    print("Kennungen in de.json:", len(base), " Texte aus dem Code:", len(code))
    print("zusammengesetzt:", dynamic)
    if "--ids" in sys.argv:
        for k, v in base.items():
            print("%s\t%s" % (k, json.dumps(v, ensure_ascii=False)))
    if "--code" in sys.argv:
        for i, k in enumerate(sorted(code)):
            print("%d\t%s" % (i, json.dumps(k, ensure_ascii=False)))
        (Path(__file__).parent / "code_keys.json").write_text(json.dumps(sorted(code), ensure_ascii=False, indent=0), encoding="utf-8")
    if "--missing" in sys.argv:
        for lang in ("en", "fr", "es"):
            p = ROOT / "locale" / (lang + ".json")
            have = json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}
            lost = [k for k in list(base) + code if k not in have]
            print(lang, "fehlt", len(lost), [k[:40] for k in lost[:15]])
            for k in code:
                if k in have:
                    a = re.findall(r"%[-+0-9.]*[sdf%]", k)
                    b = re.findall(r"%[-+0-9.]*[sdf%]", have[k])
                    if a != b:
                        print("  Platzhalter ungleich:", repr(k), repr(have[k]))
            for k, v in base.items():
                if k in have and re.findall(r"%[sdf]", v) != re.findall(r"%[sdf]", have[k]):
                    print("  Platzhalter ungleich:", k, repr(have[k]))
