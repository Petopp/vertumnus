#!/usr/bin/env python3
"""Eigene Bauzeiten, Bevoelkerungsbedarf und Flugzeiten der Einheiten: schreibt build_time, pop und flight_time in data/units.json.

Aufruf: python3 -B tools/ausbildung.py [--zeigen]
Regel Bauzeit: Uebung und Groesse. Bauernwaffen gehen schnell, Bogen und Schwert brauchen Uebung, Armbrust und Muskete
nicht; Reiter, Geschuetze, Panzer, Laeufer und Schiffe brauchen Material und Werkzeug.
Regel Bevoelkerung: ungefaehr die Besatzung, zusammengestaucht auf 1 bis 6. Haeuser wachsen dafuer mit
(HOUSE_ROOM in scripts/game/economy/economy_system.gd).
Regel Flugzeit: nach der Reichweite des Vorbilds, stark gestaucht. Abfangjaeger kurz, Begleitjaeger laenger, schwere Bomber am laengsten.
Nur Flugzeuge haben eine Flugzeit; ohne sie gilt eine Einheit der Luftwaffe im Spiel als Hubschrauber."""
from pathlib import Path
import json
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import spielwerte

UNITS = Path(__file__).resolve().parents[1] / "data/units.json"
# Bauzeit in Sekunden | Bevoelkerung | Einheiten
VALUES = """
25 1 citizen
24 1 club_man rock_thrower spear_man
26 1 mace_man slinger partisan
28 1 javelin_thrower pilum barbarian
30 1 short_sword phalanx viking pike_man halberdier musketeer doughboy
32 1 simple_bowman arquebus carabineer grenadier marine sentinel
34 1 composite_bow cross_bow long_sword grenade_launcher bazooka guardian
36 1 hand_cannoneer stinger_soldier
40 1 wall_breaker flame_thrower
42 1 long_bow
45 1 elite_guard machine_gun trench_mortar heavy_mortar
60 1 sharpshooter
40 2 horseman
44 2 bronze_cavalry persian_cavalry
46 2 dragoon
48 2 chariot_archer cuirassier
50 2 cataphract cavalry_archer imperial_cuirassier
52 2 knight
70 3 war_elephant elephant_archer
45 2 ram 57mm_at_gun 120mm_at_gun pulse_at_gun plasma_at_gun
50 2 heavy_ram
60 2 ballista stone_thrower
62 2 culverin_cannon bronze_cannon
65 3 catapult artillery
70 3 bombard serpentine_cannon howitzer_cannon heavy_artillery
72 3 basilisk_cannon
75 3 trebuchet siege_howitzer
50 2 halftrack
55 2 anti_aircraft_tank
65 3 sherman
70 3 mkv
72 3 panzer m1
75 3 a7v leopard laser_tank
80 3 heavy_laser_tank
80 3 assault_walker assault_walker_ii repair_walker
85 3 hover_walker hover_walker_ii tank_hunter_walker tank_hunter_walker_ii time_walker
90 3 demolition_walker antimatter_walker cloaked_walker
95 4 amphibious_walker amphibious_walker_ii
100 4 heavy_battle_walker
30 1 fishing_raft fishing_boat_bronze fishing_boat_imperial fishing_boat_trawler fishing_boat_digital
45 2 war_raft
50 2 transport_raft transport_copper transport_bronze transport_imperial transport_atomic
60 2 heavy_transport_ship
55 2 galley_copper galley_bronze galley_byzantine galley_middle
60 2 frigate_copper frigate_bronze frigate_byzantine frigate_middle frigate_renaissance frigate_imperial frigate_royal good_hope
70 3 galleon_renaissance galleon_imperial galleon_royal
70 2 frigate_world_war missile_frigate
80 4 gunboat_cruiser dardo_cruiser air_defense_cruiser
85 3 u_boat nautilus hunter_submarine
130 5 battleship_copper battleship_bronze battleship_byzantine battleship_middle
140 5 battleship_imperial battleship_royal
150 5 dreadnought bismarck capital_ship trident missile_submarine
170 6 enterprise_carrier supercarrier
55 2 fokker_dr_1 sopwith me_109 me_262 spitfire p_51 typhoon a_10 f_15 multirole_fighter supersonic_fighter plasma_fighter space_fighter
40 1 corsair f_14 carrier_fighter
75 3 f_117
95 3 gotha he_111 b_17 b_2 stealth_bomber
180 4 b_29 b_52 heavy_atomic_bomber
65 2 helicopter_transport heavy_transport_helicopter helicopter_gunship helicopter_at battle_helicopter tank_hunter_helicopter sea_king submarine_hunter_helicopter
"""
# Flugzeit in Sekunden | Flugzeuge
FLIGHT = """
85 me_262
95 me_109
100 spitfire
105 typhoon fokker_dr_1
110 sopwith
125 corsair f_117
130 gotha f_14
135 he_111 f_15 carrier_fighter
140 a_10 multirole_fighter supersonic_fighter
145 p_51 b_17
150 plasma_fighter
165 b_29 space_fighter
175 b_2
180 b_52 stealth_bomber
185 heavy_atomic_bomber
"""
# Eigene Werte aus tools/drohnen_daten.py bleiben
OWN = {"scout_drone", "interceptor_drone", "kamikaze_drone", "attack_drone", "swarm_drone", "transport_drone", "jammer", "geologist", "survey_ship", "oil_tanker"}


def build(units):
    done = {}
    for row in VALUES.strip().split("\n"):
        time, pop, *keys = row.split()
        for key in keys:
            assert key not in done, key
            done[key] = {"build_time": float(time), "pop": int(pop)}
    assert set(done) | OWN == set(units), (set(done) | OWN) ^ set(units)
    planes = {key: int(row.split()[0]) for row in FLIGHT.strip().split("\n") for key in row.split()[1:]}
    expected = {key for key, unit in units.items() if unit["role"] == "air" and unit["weapon"] in ("F", "F/B", "B", "AB")}
    assert set(planes) == expected, set(planes) ^ expected
    for key, seconds in planes.items():
        done[key]["flight_time"] = seconds
    return done


def main():
    units = json.loads(UNITS.read_text(encoding="utf-8"))
    done = build(units)
    if "--zeigen" in sys.argv:
        for key, new in done.items():
            print(key, "Bauzeit %s->%s Bevoelkerung %s->%s" % (units[key]["build_time"], new["build_time"], units[key].get("pop", 1), new["pop"]),
                  "Flugzeit %s->%s" % (units[key].get("flight_time"), new["flight_time"]) if "flight_time" in new else "")
        return
    for key, new in done.items():
        units[key].update(new)
    spielwerte.save("units", units, UNITS)
    print("geschrieben:", len(done), "Bauzeiten und Bevoelkerungswerte,", len([1 for new in done.values() if "flight_time" in new]), "Flugzeiten")


if __name__ == "__main__":
    main()
