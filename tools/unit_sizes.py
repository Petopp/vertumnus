"""Groessen der Fahrzeuge, Geschuetze, Flugzeuge und Schiffe (Mensch = 1,8 hoch).

Grundlage sind die ungefaehren Masse der Vorbilder in Metern. Damit Grosses
spielbar bleibt, wird ab 8 m gestaucht: Flugzeuge mit Exponent 0,6, Schiffe mit
0,55. Die Reihenfolge und die Verhaeltnisse bleiben dabei erhalten.
Ergebnis: data/unit_sizes.json (laengste Seite am Boden in Spieleinheiten).
"""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Fahrzeuge und Geschuetze: direkt in Spieleinheiten (kaum gestaucht)
GROUND = {
    "stone_thrower": 5.0, "catapult": 6.0, "ram": 6.5, "heavy_ram": 7.5, "ballista": 4.0, "trebuchet": 7.0,
    "culverin_cannon": 4.5, "serpentine_cannon": 5.0, "basilisk_cannon": 5.0, "bombard": 3.5, "bronze_cannon": 4.0,
    "trench_mortar": 2.2, "artillery": 3.0, "57mm_at_gun": 5.0, "howitzer_cannon": 7.0, "120mm_at_gun": 8.0,
    "pulse_at_gun": 7.0, "siege_howitzer": 7.0, "heavy_artillery": 5.5, "plasma_at_gun": 7.0, "anti_aircraft_tank": 6.0,
    "a7v": 7.5, "mkv": 8.0, "halftrack": 6.0, "panzer": 7.0, "sherman": 6.2, "leopard": 8.5, "m1": 9.0,
    "laser_tank": 8.0, "heavy_laser_tank": 9.0,
    # Laufroboter: so gewaehlt, dass sie 4,5 bis 6,5 hoch sind
    "hover_walker": 4.6, "hover_walker_ii": 4.6, "assault_walker": 4.8, "assault_walker_ii": 4.8, "amphibious_walker": 3.9, "amphibious_walker_ii": 3.9,
    "tank_hunter_walker": 4.2, "tank_hunter_walker_ii": 4.2, "repair_walker": 4.2, "demolition_walker": 3.7, "antimatter_walker": 3.1, "heavy_battle_walker": 5.1, "time_walker": 4.0,
    "cloaked_walker": 3.9,
    # Hubschrauber: Rumpf (bei den neueren Modellen einschliesslich Rotor)
    "helicopter_transport": 12.0, "helicopter_gunship": 10.0, "helicopter_at": 12.0, "sea_king": 10.5,
    "submarine_hunter_helicopter": 12.0, "battle_helicopter": 11.0, "tank_hunter_helicopter": 12.0,
    # Drohnen (vergroessert, damit man sie sieht) und Stoersender
    "scout_drone": 2.4, "kamikaze_drone": 2.8, "interceptor_drone": 2.6, "attack_drone": 3.0, "swarm_drone": 3.4, "transport_drone": 3.6, "jammer": 6.5,
    # Schiffe der Oelkette, Laenge im Spiel
    "survey_ship": 17.0, "oil_tanker": 27.0,
}

# Flugzeuge: groesseres Mass aus Spannweite und Laenge in Metern
PLANES = {
    "fokker_dr_1": 7.2, "sopwith": 8.5, "gotha": 23.7, "me_109": 9.9, "me_262": 12.5, "spitfire": 11.2, "p_51": 11.3,
    "he_111": 22.6, "b_17": 31.6, "typhoon": 12.7, "b_29": 43.0, "corsair": 12.5, "f_117": 20.0, "f_15": 19.4,
    "b_2": 52.0, "b_52": 56.0, "a_10": 17.5, "f_14": 19.5, "multirole_fighter": 18.0, "supersonic_fighter": 18.0, "stealth_bomber": 38.0,
    "heavy_atomic_bomber": 52.0, "carrier_fighter": 18.0, "heavy_transport_helicopter": 23.0, "plasma_fighter": 18.0, "space_fighter": 20.0,
}

# Schiffe: Laenge in Metern
SHIPS = {
    "fishing_raft": 5, "transport_raft": 8, "war_raft": 7, "transport_copper": 20, "frigate_copper": 22,
    "battleship_copper": 30, "galley_copper": 26, "fishing_boat_bronze": 10, "frigate_bronze": 28,
    "battleship_bronze": 37, "galley_bronze": 33, "transport_bronze": 25, "frigate_byzantine": 30,
    "battleship_byzantine": 45, "galley_byzantine": 38, "frigate_middle": 34, "battleship_middle": 52,
    "galley_middle": 40, "frigate_renaissance": 45, "galleon_renaissance": 48, "fishing_boat_imperial": 18,
    "transport_imperial": 46, "frigate_imperial": 50, "battleship_imperial": 70, "galleon_imperial": 62,
    "gunboat_cruiser": 56, "frigate_royal": 58, "battleship_royal": 90, "galleon_royal": 80,
    "transport_atomic": 130, "good_hope": 88, "dreadnought": 165, "dardo_cruiser": 25, "u_boat": 67,
    "fishing_boat_trawler": 22, "frigate_world_war": 128, "bismarck": 250, "enterprise_carrier": 270,
    "nautilus": 98, "trident": 170, "fishing_boat_digital": 22, "heavy_transport_ship": 250, "missile_frigate": 170,
    "capital_ship": 270, "air_defense_cruiser": 170, "supercarrier": 270, "hunter_submarine": 115, "missile_submarine": 175,
}


def squeeze(metres, exponent):
    return round(metres if metres <= 8 else 8.0 * (metres / 8.0) ** exponent, 1)


def main():
    sizes = dict(GROUND)
    sizes.update({name: squeeze(value, 0.6) for name, value in PLANES.items()})
    sizes.update({name: min(54.0, squeeze(value, 0.55)) for name, value in SHIPS.items()})
    units = json.loads((ROOT / "data" / "units.json").read_text(encoding="utf-8"))
    unknown = sorted(set(sizes) - set(units))
    assert not unknown, unknown
    (ROOT / "data" / "unit_sizes.json").write_text(json.dumps(sizes, indent=1), encoding="utf-8")
    print("Groessen:", len(sizes))


if __name__ == "__main__":
    main()
