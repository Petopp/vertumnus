#!/usr/bin/env python3
"""Prueft alle Netzwerkaufrufe (name.rpc(...) / name.rpc_id(ziel, ...)) gegen die Parameter der @rpc-Funktionen:
zu wenige oder zu viele Argumente fuehren in Godot zu "Method expected N arguments" auf der Gegenseite.
Aufruf: python3 tests/rpc_pruefen.py   (Rueckgabe 1 bei Fehlern)"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FUNC = re.compile(r"^func\s+(\w+)\((.*?)\)\s*(->\s*\w+)?\s*:", re.M)


def split_args(text: str) -> list:
    parts, depth, current, quote = [], 0, "", ""
    for ch in text:
        if quote:
            current += ch
            if ch == quote:
                quote = ""
            continue
        if ch in "\"'":
            quote = ch
        elif ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        elif ch == "," and depth == 0:
            parts.append(current.strip())
            current = ""
            continue
        current += ch
    if current.strip():
        parts.append(current.strip())
    return parts


def call_args(text: str, start: int) -> str:
    depth = 0
    for i in range(start, len(text)):
        if text[i] == "(":
            depth += 1
        elif text[i] == ")":
            depth -= 1
            if depth == 0:
                return text[start + 1:i]
    return ""


def main() -> int:
    bad = 0
    checked = 0
    for path in sorted((ROOT / "scripts").rglob("*.gd")):
        text = path.read_text(encoding="utf-8")
        rpcs = {}
        lines = text.split("\n")
        for i, line in enumerate(lines):
            if line.startswith("@rpc") and i + 1 < len(lines):
                m = FUNC.match(lines[i + 1])
                if m:
                    params = split_args(m.group(2))
                    required = sum(1 for p in params if "=" not in p)
                    rpcs[m.group(1)] = (required, len(params))
        for m in re.finditer(r"\b(\w+)\.(rpc|rpc_id)\(", text):
            name = m.group(1)
            if name not in rpcs:
                continue
            args = split_args(call_args(text, m.end() - 1))
            if m.group(2) == "rpc_id":
                args = args[1:]
            required, total = rpcs[name]
            checked += 1
            if not required <= len(args) <= total:
                bad += 1
                line = text.count("\n", 0, m.start()) + 1
                print("T FEHLER %s:%d %s mit %d Argumenten, erwartet %d..%d" % (path.relative_to(ROOT), line, name, len(args), required, total))
    print("T RPC %d Aufrufe geprueft, %d fehlerhaft" % (checked, bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
