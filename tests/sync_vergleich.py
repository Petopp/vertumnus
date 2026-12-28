#!/usr/bin/env python3
"""Zustandsvergleich Gastgeber/Gast aus zwei Protokollen (Zeilen von scripts/net/sync_check.gd).

    python3 tests/sync_vergleich.py gastgeber.log gast.log

Verglichen werden nur Generationen, die der Gast vollstaendig erhalten hat; damit beziehen sich beide
Seiten auf denselben Simulationsstand. Ergebnis als "T ok"/"T FEHLER"-Zeilen wie in den uebrigen Tests.
"""
import re
import sys

LINE = re.compile(r"^(SYNC|SYNCPL|SYNCE|SYNCP) ([HG]) gen=(\d+) (.*)$")
FIELDS = ["id", "Besitzer", "Typ", "Position(x10)", "LP", "Bau%", "Zustand", "Insassen", "Drehung", "Flug"]


def read(path: str) -> dict:
    data = {"SYNC": {}, "SYNCPL": {}, "SYNCE": {}, "SYNCP": {}}
    with open(path, encoding="utf-8", errors="replace") as handle:
        for raw in handle:
            match = LINE.match(raw.strip())
            if not match:
                continue
            kind, _side, gen, rest = match.group(1), match.group(2), int(match.group(3)), match.group(4)
            if kind in ("SYNC", "SYNCPL"):
                data[kind][gen] = rest
            else:
                data[kind].setdefault(gen, []).append(rest)
    return data


def compare(host: dict, guest: dict, label: str = "") -> int:
    bad = 0
    gens = sorted(set(host["SYNC"]) & set(guest["SYNC"]))
    differ = [g for g in gens if host["SYNC"][g] != guest["SYNC"][g]]
    print("T %s Zustandsvergleich%s: %d gemeinsame Generationen (Gastgeber %d, Gast vollstaendig %d), abweichend %d"
          % ("ok    " if gens and not differ else "FEHLER", label, len(gens), len(host["SYNC"]), len(guest["SYNC"]), len(differ)))
    if not gens:
        return 1
    bad += int(bool(differ))
    if differ:
        # Laengste Folge abweichender Generationen = Dauer der Abweichung (in Momentaufnahmen)
        runs, current, last = [], 0, None
        for g in differ:
            current = current + 1 if last is not None and g == last + 1 else 1
            last = g
            runs.append(current)
        print("T info   erste abweichende Generation %d, letzte %d, laengste Folge %d, selbst korrigiert: %s"
              % (differ[0], differ[-1], max(runs), "ja" if differ[-1] < gens[-1] else "nein"))
    # Einzelwerte, wo beide Seiten sie fuer dieselbe Generation geschrieben haben
    details = sorted(set(host["SYNCE"]) & set(guest["SYNCE"]))
    shown = 0
    for g in details:
        h = {line.split()[0]: line for line in host["SYNCE"][g]}
        c = {line.split()[0]: line for line in guest["SYNCE"][g]}
        for key in sorted(set(h) | set(c), key=int):
            if h.get(key) != c.get(key) and shown < 25:
                shown += 1
                print("T info   gen=%d Einheit %s: Gastgeber '%s' / Gast '%s'" % (g, key, h.get(key, "fehlt"), c.get(key, "fehlt")))
    pgens = sorted(set(host["SYNCPL"]) & set(guest["SYNCPL"]))
    pdiffer = [g for g in pgens if host["SYNCPL"][g] != guest["SYNCPL"][g]]
    print("T %s Spielerwerte%s: %d gemeinsame Generationen, abweichend %d"
          % ("ok    " if pgens and not pdiffer else "FEHLER", label, len(pgens), len(pdiffer)))
    bad += int(bool(pdiffer) or not pgens)
    for g in pdiffer[:3]:
        print("T info   gen=%d Spieler Gastgeber %s / Gast %s" % (g, host["SYNCP"].get(g, "?"), guest["SYNCP"].get(g, "?")))
    return bad


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(1 if compare(read(sys.argv[1]), read(sys.argv[2])) else 0)


if __name__ == "__main__":
    main()
