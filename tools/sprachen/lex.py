import pathlib
import re
import sys

BACKSLASH = chr(92)


def literals(text):
    """Alle Zeichenketten in doppelten Anfuehrungszeichen: (Zeile, Inhalt, Start, Ende)."""
    out = []
    i = 0
    n = len(text)
    line = 1
    while i < n:
        c = text[i]
        if c == "\n":
            line += 1
            i += 1
            continue
        if c == "#":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if text.startswith('"""', i):
            j = text.index('"""', i + 3)
            line += text.count("\n", i, j)
            i = j + 3
            continue
        if c == '"':
            j = i + 1
            while j < n and text[j] != '"':
                j += 2 if text[j] == BACKSLASH else 1
            out.append((line, text[i + 1:j], i, j + 1))
            i = j + 1
            continue
        if c == "'":
            j = i + 1
            while j < n and text[j] != "'":
                j += 2 if text[j] == BACKSLASH else 1
            i = j + 1
            continue
        i += 1
    return out


def visible(s):
    if len(s) < 3 or s.startswith(("res://", "user://")):
        return False
    if re.fullmatch(r"[a-z0-9_\.\-/:%]+", s) or re.fullmatch(r"[A-Z0-9_]+", s):
        return False
    return " " in s or re.search(r"[äöüÄÖÜß]", s) is not None or re.fullmatch(r"[A-ZÄÖÜ][a-zäöüß]+", s) is not None


if __name__ == "__main__":
    root = pathlib.Path(sys.argv[1])
    total = 0
    for p in sorted(root.rglob("*.gd")):
        text = p.read_text(encoding="utf-8", errors="replace")
        for line, s, a, b in literals(text):
            if visible(s):
                print("%s:%d: %s" % (p.relative_to(root), line, s))
                total += 1
    print(total, file=sys.stderr)
