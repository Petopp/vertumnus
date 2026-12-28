#!/usr/bin/env python3
"""Traegt Drohnenstation, Drohnen und Stoersender in data/ und tools/sprachen/ ein. Eigene Werte, mehrfach ausfuehrbar.

Danach in tools/sprachen: build_names.py. "battery" = Flugzeit in Sekunden (scripts/game/aviation/drone_system.gd)."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def unit(key, name, de, epoch, weapon, role, cost, attack, hp, reach, speed, vision, time, splash, special, battery):
    row = {"id": key, "name": name, "de": de, "epoch": epoch, "available_all": False, "weapon": weapon, "role": role, "cost": cost, "attack": attack, "hp": hp, "range": reach,
           "speed": speed, "vision": vision, "pop": 1, "build_time": time, "splash_radius": splash, "splash_friendly": 0.5 if splash else 0.0, "special": special, "last_epoch": 15, "trained_at": ["drone_station"]}
    if battery:
        row["battery"] = battery
    return key, row


UNITS = dict([
    unit("scout_drone", "Scout Drone", "Aufklärungsdrohne", 12, "", "air", {"gold": 40, "iron": 20}, 0, 90, 0.0, 11.0, 20.0, 18.0, 0.0, "Scouting; Battery", 150.0),
    unit("kamikaze_drone", "Kamikaze Drone", "Kamikazedrohne", 13, "AT", "air", {"gold": 60, "iron": 50}, 280, 110, 1.0, 12.0, 11.0, 24.0, 2.5, "One-way Attack; Good against Vehicles", 60.0),
    unit("interceptor_drone", "Interceptor Drone", "Abfangdrohne", 13, "AA", "air", {"gold": 70, "iron": 40}, 40, 150, 9.0, 13.0, 14.0, 24.0, 0.0, "Anti-Drone; Battery", 90.0),
    unit("attack_drone", "Attack Drone", "Angriffsdrohne", 13, "AT", "air", {"gold": 110, "iron": 90}, 70, 260, 9.0, 9.5, 12.0, 34.0, 0.0, "Guided Rockets; Good against Vehicles; Battery", 110.0),
    unit("swarm_drone", "Drone Swarm", "Drohnenschwarm", 14, "HE", "air", {"gold": 140, "iron": 80}, 75, 420, 5.0, 10.5, 12.0, 40.0, 2.0, "Seven Drones; Good against Infantry; Battery", 80.0),
    unit("jammer", "Jammer", "Störsender", 13, "", "siege", {"iron": 120, "gold": 80}, 0, 420, 0.0, 4.5, 12.0, 40.0, 0.0, "Jams Enemy Drones", 0.0),
])
STATION = {"id": "drone_station", "name": "Drone Station", "de": "Drohnenstation", "epoch": 12, "available_all": False, "role": "drone_station", "cost": {"wood": 200, "iron": 150}, "hp": 1500, "attack": 0,
           "range": 0.0, "vision": 12.0, "pop_cap": 0, "build_time": 36.0, "trains": ["drone"], "research": [], "size": [9.0, 5.0, 8.6]}
UNITS["swarm_drone"]["splash_friendly"] = 0.0
LASER = {"id": "laser_defense", "name": "Laser Defense", "de": "Laserabwehr", "epoch": 14, "available_all": False, "role": "laser_defense", "cost": {"iron": 150, "gold": 120}, "hp": 1300, "attack": 45,
         "range": 15.0, "vision": 20.0, "pop_cap": 0, "build_time": 28.0, "trains": [], "research": [], "size": [5.0, 4.0, 5.0]}
SIZES = {"attack_drone": 3.0, "swarm_drone": 3.4, "scout_drone": 2.4, "kamikaze_drone": 2.8, "interceptor_drone": 2.6, "jammer": 6.5}
NAMES = {"unit": ["attack_drone||Drone d’attaque|Dron de ataque", "swarm_drone||Essaim de drones|Enjambre de drones", "scout_drone||Drone de reconnaissance|Dron de reconocimiento", "kamikaze_drone||Drone kamikaze|Dron kamikaze", "interceptor_drone||Drone intercepteur|Dron interceptor", "jammer||Brouilleur|Inhibidor"],
         "building": ["laser_defense|Laserabwehr|Défense laser|Defensa láser", "drone_station|Drohnenstation|Station de drones|Estación de drones"],
         "special": ["Guided Rockets; Good against Vehicles; Battery|Lenkraketen; gut gegen Fahrzeuge und Geschütze; fliegt mit Akku|Roquettes guidées ; efficace contre véhicules et artillerie ; sur batterie|Cohetes guiados; eficaz contra vehículos y artillería; con batería",
                     "Seven Drones; Good against Infantry; Battery|Sieben kleine Drohnen; gut gegen Fußtruppen; fliegt mit Akku|Sept petits drones ; efficace contre l’infanterie ; sur batterie|Siete drones pequeños; eficaz contra infantería; con batería",
                     "Scouting; Battery|Aufklärung; fliegt mit Akku|Reconnaissance ; sur batterie|Reconocimiento; con batería",
                     "One-way Attack; Good against Vehicles|Stürzt sich einmalig aufs Ziel; gut gegen Fahrzeuge|Attaque unique ; efficace contre les véhicules|Ataque único; eficaz contra vehículos",
                     "Anti-Drone; Battery|Gegen Drohnen; fliegt mit Akku|Antidrone ; sur batterie|Antidrones; con batería",
                     "Jams Enemy Drones|Stört feindliche Drohnen im Umkreis|Brouille les drones ennemis proches|Interfiere drones enemigos cercanos"]}


def change(name, edit):
    path = ROOT / "data" / name
    text = path.read_text(encoding="utf-8")
    data = json.loads(text)
    edit(data)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=len(re.search(r"\n( +)", text).group(1))) + ("\n" if text.endswith("\n") else ""), encoding="utf-8")


change("units.json", lambda d: d.update(UNITS))
change("buildings.json", lambda d: d.update(drone_station=STATION, laser_defense=LASER))
change("building_models.json", lambda d: d.update(drone_station=[12, 14], laser_defense=[14]))
change("building_palettes.json", lambda d: d.update(drone_station=dict(d["airport"]), laser_defense=dict(d["aa_gun"])))
change("unit_models.json", lambda d: d.update({**{k: ["air_"] for k in UNITS if k != "jammer"}, "jammer": d["anti_aircraft_tank"]}))
change("unit_sizes.json", lambda d: d.update(SIZES))
change("icon_map.json", lambda d: d.update({k: k + ".png" for k in [*UNITS, "drone_station", "laser_defense"]}))
change("sounds.json", lambda d: d.update({"complete_drone_station": d["complete_airport"], "complete_laser_defense": d["complete_aa_gun"], **{
    event: ["res://assets/sounds_elevenlabs/%s_%02d.wav" % (event, n + 1) for n in range(count)]
    for event, count in {"drone_fly": 1, "drone_heavy": 1, "drone_swarm": 1, "drone_dive": 1, "drone_start": 1, "drone_jam": 1, "drone_pop": 1, "drone_crash": 2, "drone_rocket": 2, "laser_beam": 2, "laser_heavy": 2}.items()}}))
path = ROOT / "tools/sprachen/tr_units.txt"
text = path.read_text(encoding="utf-8").rstrip("\n")
path.write_text("\n".join([text] + [n for n in NAMES["unit"] if n not in text]) + "\n", encoding="utf-8")
path = ROOT / "tools/sprachen/tr_other.txt"
text = path.read_text(encoding="utf-8")
for part in ("building", "special"):
    for row in NAMES[part]:
        if row not in text:
            text = re.sub(r"(?m)^(#%s .*)$" % part, lambda m: m.group(1) + "\n" + row, text, count=1)
path.write_text(text, encoding="utf-8")
print("Daten eingetragen")
