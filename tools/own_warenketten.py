#!/usr/bin/env python3
"""Traegt Backhaus, Betonwerk, Elektronikwerk, Kraftwerk, Solar- und Windpark, Ladestation und die Transportdrohne in
data/, locale/ und tools/sprachen/ ein. Mehrfach ausfuehrbar.

Danach: tools/ausbildung.py, kampfwerte.py, spielwerte.py, unit_sizes.py, dann in tools/sprachen build_names.py.
Kosten stehen in spielwerte.py, Modelle bauen textured_betriebe.py und textured_machines.py."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def building(key, name, de, epoch, hp, time, size):
    return key, {"id": key, "name": name, "de": de, "epoch": epoch, "available_all": False, "role": key, "cost": {}, "hp": hp, "attack": 0, "range": 0.0, "vision": 8.0,
                 "pop_cap": 0, "build_time": time, "trains": [], "research": [], "size": size, "last_epoch": 15}


BUILDINGS = dict([
    building("bakery", "Bakery", "Backhaus", 4, 560, 18.0, [5.8, 3.2, 5.2]),
    building("concrete_plant", "Concrete Plant", "Betonwerk", 10, 1100, 28.0, [7.7, 4.6, 6.9]),
    building("electronics_plant", "Electronics Plant", "Elektronikwerk", 12, 1100, 30.0, [7.3, 3.4, 6.3]),
    building("power_plant", "Power Plant", "Kraftwerk", 11, 1300, 32.0, [8.5, 5.2, 7.5]),
    building("solar_park", "Solar and Wind Park", "Solar- und Windpark", 14, 900, 32.0, [8.5, 6.4, 7.5]),
    building("charging_pad", "Charging Pad", "Ladestation", 13, 500, 14.0, [5.6, 1.8, 3.6]),
])
DRONE = {"id": "transport_drone", "name": "Transport Drone", "de": "Transportdrohne", "epoch": 13, "available_all": False, "weapon": "", "role": "air", "cost": {}, "attack": 0, "hp": 220,
         "range": 0.0, "speed": 10.0, "vision": 9.0, "pop": 1, "build_time": 22.0, "splash_radius": 0.0, "splash_friendly": 0.0, "special": "", "last_epoch": 15,
         "trained_at": ["drone_station"], "battery": 150.0}
WARES = {"bread": ("Brot", "Bread", "Pain", "Pan"), "concrete": ("Beton", "Concrete", "Béton", "Hormigón"),
         "electronics": ("Elektronik", "Electronics", "Électronique", "Electrónica")}
NAMES = ["bakery|Backhaus|Boulangerie|Panadería", "concrete_plant|Betonwerk|Centrale à béton|Planta de hormigón",
         "electronics_plant|Elektronikwerk|Usine électronique|Planta electrónica", "power_plant|Kraftwerk|Centrale électrique|Central eléctrica",
         "solar_park|Solar- und Windpark|Parc solaire et éolien|Parque solar y eólico", "charging_pad|Ladestation|Borne de recharge|Estación de carga"]
UNIT_NAME = "transport_drone||Drone de transport|Dron de transporte"


def change(path, edit):
    path = ROOT / path
    text = path.read_text(encoding="utf-8")
    data = json.loads(text)
    edit(data)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=len(re.search(r"\n( +)", text).group(1))) + ("\n" if text.endswith("\n") else ""), encoding="utf-8")


def merge(data, new):
    for key, row in new.items():
        data[key] = {**row, "cost": data.get(key, {}).get("cost", {})}


def after(data, key, new):
    """Neue Waren gleich hinter dem Treibstoff"""
    rows = [(k, v) for k, v in data.items() if k not in new]
    data.clear()
    for k, v in rows:
        data[k] = v
        if k == key:
            data.update(new)


change("data/buildings.json", lambda d: merge(d, BUILDINGS))
change("data/units.json", lambda d: merge(d, {"transport_drone": DRONE}))
path = ROOT / "data/building_models.json"                       # eine Zeile je Gebaeude
text = path.read_text(encoding="utf-8")
rows = "".join(',\n "%s": [%d]' % (key, row["epoch"]) for key, row in BUILDINGS.items() if '"%s"' % key not in text)
path.write_text(re.sub(r"\n\}(\s*)$", lambda m: rows + "\n}" + m.group(1), text), encoding="utf-8")
change("data/building_palettes.json", lambda d: d.update({key: dict(d["factory" if row["epoch"] > 9 else "farm"]) for key, row in BUILDINGS.items()}))
change("data/unit_models.json", lambda d: d.update(transport_drone=["air_"]))
change("data/icon_map.json", lambda d: d.update({key: key + ".png" for key in [*BUILDINGS, "transport_drone"]}))
for index, lang in enumerate(("de", "en", "fr", "es")):
    change("locale/%s.json" % lang, lambda d: after(d, "res_fuel", {"res_" + key: row[index] for key, row in WARES.items()}))
path = ROOT / "tools/sprachen/tr_units.txt"
text = path.read_text(encoding="utf-8").rstrip("\n")
path.write_text(text + ("" if UNIT_NAME in text else "\n" + UNIT_NAME) + "\n", encoding="utf-8")
path = ROOT / "tools/sprachen/tr_other.txt"
text = path.read_text(encoding="utf-8")
for row in reversed(NAMES):
    if row not in text:
        text = text.replace("\noil_rig|", "\n" + row + "\noil_rig|", 1)
path.write_text(text, encoding="utf-8")
print("eingetragen")
