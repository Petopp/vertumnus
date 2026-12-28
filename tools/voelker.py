"""Die zwoelf Voelker und ihre Boni (eigene Werte).

Schreibt data/civilizations.json und data/civ_bonuses.json. Danach in tools/sprachen: build_names.py.
Jedes Volk bekommt gleich viel: 2 Rohstoffe, 2 Werte fuer Buerger/Gebaeude/Volk und 4 Waffengattungen mit
je 2 Werten. Mindestens eine Gattung wirkt frueh, eine spaet. Dazu kommt eine Besonderheit (TRAITS), die zu den
Forschungen und Gebaeudeaufgaben gehoert (scripts/game/economy/economy_system.gd, effect).
"""

import json
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "data"

# Besonderheit je Volk in Prozent
TRAITS = {
    "rome": {"carry": 15}, "classical_greece": {"research_speed": 12}, "mongols": {"cavalry_hp": 8},
    "ottoman_empire": {"temple_radius": 30}, "spain": {"epoch_discount": 5}, "great_britain": {"ship_hp": 8},
    "france": {"heal": 40}, "germany": {"build_speed": 12}, "ukraine": {"carry": 15},
    "united_states": {"research_speed": 12}, "china": {"temple_work": 4}, "european_union": {"epoch_discount": 5},
}

# id: (englischer Name, deutscher Name, Boni in Prozent)
CIVS = {
    "rome": ("Rome", "Rom", {
        "economy": {"farm": 18, "stone": 12}, "buildings": {"hp": 20, "build_time": 15},
        "inf_sword": {"attack": 18, "armor": 12}, "siege": {"attack": 15, "hp": 18},
        "ships_battle": {"hp": 15, "cost": 12}, "tanks": {"hp": 15, "armor": 10}}),
    "classical_greece": ("Greece", "Griechenland", {
        "economy": {"fish": 18, "gold": 12}, "civ": {"pop_cap": 10}, "citizens": {"speed": 15},
        "inf_spear": {"attack": 15, "hp": 18}, "ships_galley": {"attack": 18, "speed": 12},
        "ships_frigate": {"range": 12, "hp": 15}, "fighters": {"hp": 15, "build_time": 18}}),
    "mongols": ("Mongols", "Mongolen", {
        "economy": {"hunt": 22, "wood": 12}, "citizens": {"speed": 15, "build_time": 12},
        "cav_ranged": {"attack": 18, "speed": 15}, "cav_sword": {"hp": 15, "build_time": 20},
        "arch_foot": {"range": 15, "cost": 12}, "helicopters": {"attack": 15, "speed": 18}}),
    "ottoman_empire": ("Ottoman Empire", "Osmanisches Reich", {
        "economy": {"stone": 18, "farm": 12}, "civ": {"pop_cap": 10}, "buildings": {"range": 12},
        "cav_sword": {"attack": 15, "armor": 12}, "siege": {"area": 18, "cost": 12},
        "field_cannon": {"attack": 18, "range": 12}, "inf_ranged": {"hp": 15, "fire_rate": 12}}),
    "spain": ("Spain", "Spanien", {
        "economy": {"gold": 18, "iron": 12}, "citizens": {"hp": 20, "cost": 12},
        "inf_spear": {"armor": 15, "cost": 12}, "cav_spear": {"attack": 15, "hp": 15},
        "ships_frigate": {"speed": 15, "hp": 18}, "helicopters": {"hp": 18, "cost": 12}}),
    "great_britain": ("Great Britain", "Großbritannien", {
        "economy": {"fish": 18, "wood": 12}, "buildings": {"attack": 15, "cost": 10},
        "arch_foot": {"attack": 15, "range": 15}, "ships_battle": {"attack": 18, "range": 12},
        "ships_frigate": {"attack": 15, "build_time": 18}, "fighters": {"attack": 15, "flight_time": 18}}),
    "france": ("France", "Frankreich", {
        "economy": {"farm": 18, "iron": 12}, "buildings": {"hp": 20, "range": 12},
        "cav_spear": {"armor": 15, "speed": 15}, "field_cannon": {"hp": 18, "fire_rate": 15},
        "inf_ranged": {"attack": 15, "build_time": 18}, "bombers": {"attack": 12, "hp": 15}}),
    "germany": ("Germany", "Deutschland", {
        "economy": {"iron": 18, "stone": 12}, "citizens": {"build_time": 12}, "buildings": {"build_time": 15},
        "cav_sword": {"armor": 12, "hp": 15}, "tanks": {"attack": 18, "armor": 12},
        "ships_galley": {"attack": 15, "hp": 15}, "bombers": {"speed": 15, "flight_time": 18}}),
    "ukraine": ("Ukraine", "Ukraine", {
        "economy": {"farm": 22, "iron": 12}, "citizens": {"hp": 20, "attack": 20},
        "cav_ranged": {"hp": 18, "cost": 12}, "siege": {"range": 12, "fire_rate": 15},
        "inf_ranged": {"range": 12, "armor": 12}, "fighters": {"cost": 12, "build_time": 20}}),
    "united_states": ("United States", "Vereinigte Staaten", {
        "economy": {"gold": 18, "wood": 12}, "civ": {"pop_cap": 10}, "citizens": {"build_time": 12},
        "arch_foot": {"hp": 15, "build_time": 18}, "ships_battle": {"hp": 18, "build_time": 18},
        "bombers": {"attack": 18, "cost": 12}, "helicopters": {"attack": 15, "hp": 15}}),
    "china": ("China", "China", {
        "economy": {"wood": 18, "farm": 12}, "civ": {"pop_cap": 12}, "citizens": {"cost": 12},
        "arch_foot": {"attack": 15, "cost": 12}, "field_cannon": {"armor": 12, "cost": 12},
        "tanks": {"cost": 12, "build_time": 18}, "mechs_ultra": {"hp": 18, "build_time": 18}}),
    "european_union": ("European Union", "Europäische Union", {
        "economy": {"gold": 18, "fish": 12}, "buildings": {"cost": 12, "build_time": 15},
        "inf_spear": {"hp": 15, "build_time": 18}, "tanks": {"range": 12, "hp": 15},
        "fighters": {"range": 12, "speed": 15}, "mechs_combat": {"attack": 18, "range": 12}}),
}
SOCIETY = {"citizens", "buildings", "civ"}
EARLY = {"inf_spear", "inf_sword", "arch_foot", "cav_spear", "cav_sword", "cav_ranged"}
LATE = {"tanks", "fighters", "bombers", "helicopters", "mechs_combat", "mechs_ultra", "inf_ranged", "field_cannon"}


def check():
    assert len(CIVS) == 12
    for key, (_, _, bonus) in CIVS.items():
        arms = [group for group in bonus if group not in SOCIETY | {"economy"}]
        assert len(bonus["economy"]) == 2, key
        assert sum(len(bonus.get(group, {})) for group in SOCIETY) == 2, key
        assert len(arms) == 4 and all(len(bonus[group]) == 2 for group in arms), key
        assert EARLY & set(arms) and LATE & set(arms), key


def main():
    check()
    civs = {key: {"id": key, "name": en, "de": de} for key, (en, de, _) in CIVS.items()}
    (DATA / "civilizations.json").write_text(json.dumps(civs, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    assert set(TRAITS) == set(CIVS)
    bonuses = {key: {"trait": TRAITS[key], **bonus} for key, (_, _, bonus) in CIVS.items()}
    (DATA / "civ_bonuses.json").write_text(json.dumps(bonuses, indent=1) + "\n", encoding="utf-8")
    for key, (_, de, bonus) in CIVS.items():
        print("%-20s Summe %d %%" % (de, sum(sum(stats.values()) for stats in bonus.values())))


if __name__ == "__main__":
    main()
