"""Wertet die Gefechtsmatrix (t_matrix.gd) aus: python3 tests/matrix_auswerten.py tests/_work/ergebnisse/matrix.log"""
import json
import sys
from pathlib import Path

UNITS = json.loads((Path(__file__).resolve().parents[1] / "data/units.json").read_text(encoding="utf-8"))
KIND = {"infantry": "Nahkampf", "ranged": "Schützen", "cavalry": "Reiter", "siege": "Geschütze", "armor": "Panzer", "cyber": "Läufer", "naval": "Schiffe", "air": "Luft"}
# Diese Waffen sollen gegen die eigene Gattung nicht staerker werden: Sondermittel gegen andere Ziele
SPECIAL = {"AA", "AT", "SW", "B", "NS", "S", "H"}


def rows(text):
    for line in text.splitlines():
        if line.startswith("M "):
            _, a, b, na, nb, ra, rb, sec = line.split()
            yield a, b, int(na), int(nb), float(ra), float(rb), int(sec)


def text(log: str) -> str:
    out, seen, harm, wins = [], {}, {}, {}
    upset = []
    for a, b, na, nb, ra, rb, sec in rows(log):
        for me, foe, mine, theirs, n, m in ((a, b, ra, rb, na, nb), (b, a, rb, ra, nb, na)):
            seen[me] = seen.get(me, 0) + 1
            harm[me] = harm.get(me, 0.0) + (1.0 - theirs)
            gap = UNITS[foe]["epoch"] - UNITS[me]["epoch"]
            box = "aelter" if gap <= -2 else "gleich" if gap < 2 else "neuer"
            wins.setdefault(me, {}).setdefault(box, []).append(1.0 if mine > theirs + 0.02 else 0.0 if theirs > mine + 0.02 else 0.5)
            same = UNITS[me]["role"] == UNITS[foe]["role"]
            if same and gap <= -2 and theirs > mine + 0.05 and UNITS[me]["weapon"] not in SPECIAL and UNITS[foe]["weapon"] not in SPECIAL:
                upset.append("%s (E%d, %d) verliert gegen %s (E%d, %d): %.0f %% zu %.0f %%" % (me, UNITS[me]["epoch"], n, foe, UNITS[foe]["epoch"], m, mine * 100, theirs * 100))
    out.append("Siege in Prozent gegen aeltere (2+ Epochen) / etwa gleich alte / neuere (2+ Epochen)")
    for key in sorted(seen, key=lambda k: (UNITS[k]["role"], UNITS[k]["epoch"], k)):
        parts = []
        for box in ("aelter", "gleich", "neuer"):
            got = wins[key].get(box, [])
            parts.append("%4.0f (%d)" % (100 * sum(got) / len(got), len(got)) if got else "   -")
        out.append("  %-10s E%-2d %-28s %s" % (KIND[UNITS[key]["role"]], UNITS[key]["epoch"], key, "  ".join(parts)))
    out += ["  Umkehrung: " + line for line in upset]

    def check(label, bad):
        out.append("T %s %s%s" % ("FEHLER" if bad else "ok    ", label, " " + ", ".join(bad[:20]) if bad else ""))

    fighters = {k for k, u in UNITS.items() if u["attack"] > 0 and u["weapon"] != "AB" and u["role"] != "citizen"}
    check("alle %d kaempfenden Einheiten waren dran" % len(fighters), sorted(fighters - set(seen)))
    check("jede Einheit richtet Schaden an", sorted(k for k in seen if harm[k] <= 0.0))
    check("jede Einheit gewinnt mindestens ein Gefecht (Abfangdrohne: Test drohnen, Mauerbrecher: Test kampf, Kriegsfloss: erstes Kriegsschiff, kein schwaecherer Gegner)", sorted(k for k in seen if k not in ("interceptor_drone", "wall_breaker", "war_raft") and not any(x == 1.0 for v in wins[k].values() for x in v)))
    check("neuere Einheiten schlagen aeltere derselben Gattung (hoechstens 5 Umkehrungen, sind %d)" % len(upset), upset if len(upset) > 5 else [])
    return "\n".join(out)


if __name__ == "__main__":
    print(text(Path(sys.argv[1]).read_text(encoding="utf-8")))
