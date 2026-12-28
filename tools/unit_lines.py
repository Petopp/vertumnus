"""Abloesung veralteter Einheiten: je Waffengattung eine Abfolge.

Jeder Eintrag ist (Einheit, erste Epoche). Eine Einheit ist baubar, bis ihr
Nachfolger erscheint; ein dritter Wert nennt eine fruehere letzte Epoche (am
Ende der Abfolge sonst 15). Epochen seit 28.12.2026 nach dem geschichtlichen
Vorbild der Waffe. Beim Epochenaufstieg werden vorhandene Einheiten entlang der Abfolge
aufgewertet. Schreibt data/units.json und data/unit_lines.json.
"""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

LINES = [
    # Kaserne
    [("club_man", 1), ("mace_man", 3), ("short_sword", 4), ("long_sword", 6, 7)],
    [("rock_thrower", 1, 2)], [("wall_breaker", 2, 3)], [("barbarian", 5, 6)], [("viking", 5, 6)],
    [("spear_man", 2), ("phalanx", 4), ("halberdier", 6), ("pike_man", 7, 8)],
    [("arquebus", 7), ("musketeer", 8), ("doughboy", 10), ("marine", 11), ("sentinel", 13), ("guardian", 14)],
    [("carabineer", 7, 7)], [("elite_guard", 8, 9)], [("grenadier", 9, 9)], [("partisan", 10, 11)],
    [("hand_cannoneer", 6, 7), ("trench_mortar", 10), ("heavy_mortar", 12)],
    [("grenade_launcher", 10), ("bazooka", 11)],
    [("sharpshooter", 10, 12)], [("machine_gun", 10, 12)], [("flame_thrower", 10, 12)], [("stinger_soldier", 12)],
    # Schiessplatz
    [("slinger", 2), ("simple_bowman", 3), ("composite_bow", 4), ("long_bow", 6, 7)],
    [("javelin_thrower", 3), ("pilum", 4, 5)], [("cross_bow", 5, 7)],
    [("chariot_archer", 4), ("cavalry_archer", 6, 7)], [("elephant_archer", 4, 5)],
    # Stall
    [("horseman", 3), ("cataphract", 5), ("cuirassier", 7), ("imperial_cuirassier", 9, 9)],
    [("bronze_cavalry", 3), ("persian_cavalry", 4), ("knight", 6, 7)],
    [("war_elephant", 4, 5)], [("dragoon", 9, 9)],
    # Belagerung
    [("ram", 4), ("heavy_ram", 6, 7)],
    [("catapult", 4), ("trebuchet", 6), ("basilisk_cannon", 7), ("serpentine_cannon", 8), ("howitzer_cannon", 10), ("siege_howitzer", 13)],
    [("ballista", 4), ("stone_thrower", 5), ("culverin_cannon", 7), ("bronze_cannon", 8), ("artillery", 10), ("heavy_artillery", 13)],
    [("bombard", 6, 7)],
    [("57mm_at_gun", 10), ("120mm_at_gun", 12), ("pulse_at_gun", 13), ("plasma_at_gun", 14)],
    # Fabrik
    [("a7v", 10), ("panzer", 11), ("leopard", 12), ("laser_tank", 13), ("heavy_laser_tank", 14)],
    [("mkv", 10), ("sherman", 11), ("m1", 12, 12)],
    [("halftrack", 10), ("anti_aircraft_tank", 13)],
    # Cyber-Fabrik
    [("hover_walker", 13), ("hover_walker_ii", 14)], [("assault_walker", 13), ("assault_walker_ii", 14)],
    [("amphibious_walker", 13), ("amphibious_walker_ii", 14)], [("tank_hunter_walker", 13), ("tank_hunter_walker_ii", 14)],
    # Flughafen
    [("sopwith", 10), ("spitfire", 11), ("f_15", 12), ("supersonic_fighter", 13), ("space_fighter", 14)],
    [("p_51", 11, 11)],
    [("fokker_dr_1", 10), ("me_109", 11), ("a_10", 12), ("multirole_fighter", 13), ("plasma_fighter", 14)],
    [("me_262", 11, 11)], [("typhoon", 11, 11)], [("f_117", 13, 13)],
    [("gotha", 10), ("b_17", 11), ("b_2", 13), ("stealth_bomber", 14)],
    [("he_111", 11, 11)],
    [("b_29", 11), ("b_52", 12), ("heavy_atomic_bomber", 13)],
    [("helicopter_gunship", 12), ("battle_helicopter", 14)],
    [("helicopter_at", 12), ("tank_hunter_helicopter", 13)],
    [("helicopter_transport", 12), ("heavy_transport_helicopter", 13)],
    [("sea_king", 12), ("submarine_hunter_helicopter", 14)],
    # Traegerflugzeuge
    [("corsair", 11), ("f_14", 12), ("carrier_fighter", 13)],
    # Hafen
    [("fishing_raft", 2), ("fishing_boat_bronze", 4), ("fishing_boat_imperial", 8), ("fishing_boat_trawler", 11), ("fishing_boat_digital", 13)],
    [("transport_raft", 2), ("transport_copper", 3), ("transport_bronze", 4), ("transport_imperial", 8), ("transport_atomic", 10), ("heavy_transport_ship", 13)],
    [("war_raft", 2, 2)],
    [("frigate_copper", 3), ("frigate_bronze", 4), ("frigate_byzantine", 5), ("frigate_middle", 6), ("frigate_renaissance", 7),
     ("frigate_imperial", 8), ("frigate_royal", 9), ("good_hope", 10), ("frigate_world_war", 11), ("missile_frigate", 13)],
    [("battleship_copper", 3), ("battleship_bronze", 4), ("battleship_byzantine", 5), ("battleship_middle", 6),
     ("battleship_imperial", 8), ("battleship_royal", 9), ("dreadnought", 10), ("bismarck", 11), ("capital_ship", 13)],
    [("galley_copper", 3), ("galley_bronze", 4), ("galley_byzantine", 5), ("galley_middle", 6), ("galleon_renaissance", 7),
     ("galleon_imperial", 8), ("galleon_royal", 9, 9)],
    [("gunboat_cruiser", 8), ("dardo_cruiser", 10), ("air_defense_cruiser", 13)],
    # Werft
    [("u_boat", 10), ("nautilus", 12), ("hunter_submarine", 14)],
    [("trident", 12), ("missile_submarine", 13)],
    [("enterprise_carrier", 11), ("supercarrier", 14)],
]

# Doppelt vorhanden (gleiche Einheit): nicht anbieten
HIDDEN = ["sniper"]


def apply(units):
    seen = set()
    for line in LINES:
        for index, entry in enumerate(line):
            name, first = entry[0], entry[1]
            assert name in units and name not in seen, name
            seen.add(name)
            unit = units[name]
            unit["epoch"] = first
            newer = line[index + 1][1] - 1 if index + 1 < len(line) else 15
            unit["last_epoch"] = min(newer, entry[2]) if len(entry) > 2 else newer
            assert first <= unit["last_epoch"], name
    for name in HIDDEN:
        units[name]["trained_at"] = []
    return seen


def main():
    path = ROOT / "data" / "units.json"
    units = json.loads(path.read_text(encoding="utf-8"))
    seen = apply(units)
    path.write_text(json.dumps(units, indent=1, ensure_ascii=False), encoding="utf-8")
    (ROOT / "data" / "unit_lines.json").write_text(
        json.dumps([[entry[0] for entry in line] for line in LINES]), encoding="utf-8")
    print("Einheiten in Abfolgen:", len(seen))


if __name__ == "__main__":
    main()
