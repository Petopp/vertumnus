#!/usr/bin/env python3
"""Eigene Kosten und Forschungen: schreibt data/units.json (nur cost), data/buildings.json (cost, research),
data/techs.json, data/tech_icons.json und die Abschnitte tech/category/effect in tools/sprachen/tr_other.txt.

Aufruf: python3 -B tools/spielwerte.py [--zeigen]      danach: cd tools/sprachen && python3 build_names.py

Regel fuer Einheiten: Grundpreis der Gattung x Epoche (4 % je Epoche) x Staerke im Vergleich zu Gleichen,
aufgeteilt nach Ausruestung. Kampfwerte: tools/kampfwerte.py (vorher ausfuehren)."""
from pathlib import Path
import json
import math
import re
import statistics
import sys

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
GROWTH = 0.04


def mix(text):
    """'food 6 wood 4' -> Anteile"""
    parts = text.split()
    shares = {parts[i]: float(parts[i + 1]) for i in range(0, len(parts), 2)}
    total = sum(shares.values())
    return {key: value / total for key, value in shares.items()}


# Einzelne Einheiten, deren Ausruestung von ihrer Gattung abweicht: (Grundpreis, Anteile)
SPECIAL = {
    "club_man": (54, "food 8 wood 2"), "rock_thrower": (54, "food 7 stone 3"), "slinger": (56, "food 6 stone 4"),
    "spear_man": (62, "food 6 wood 4"), "mace_man": (62, "food 6 wood 2 iron 2"), "phalanx": (62, "food 5 wood 3 iron 2"),
    "pike_man": (62, "food 5 wood 3 iron 2"), "halberdier": (62, "food 5 wood 2 iron 3"),
    "javelin_thrower": (62, "food 5 wood 5"), "pilum": (62, "food 5 wood 3 iron 2"),
    "wall_breaker": (110, "food 3 wood 7"), "flame_thrower": (105, "food 4 iron 4 gold 2"),
    "cross_bow": (95, "food 3 wood 4 iron 3"), "hand_cannoneer": (92, "food 4 iron 5 gold 1"), "elite_guard": (80, "food 4 iron 3 gold 3"),
    "sharpshooter": (125, "food 4 iron 2 gold 4"),
    "machine_gun": (125, "food 4 iron 5 gold 1"), "trench_mortar": (130, "food 4 iron 6"), "heavy_mortar": (120, "food 4 iron 6"),
    "stinger_soldier": (76, "food 4 iron 3 gold 3"),
    "horseman": (115, "food 8 wood 2"), "war_elephant": (185, "food 8 wood 1 gold 1"), "elephant_archer": (185, "food 7 wood 2 gold 1"),
    "chariot_archer": (105, "food 4 wood 5 iron 1"), "cavalry_archer": (105, "food 6 wood 3 gold 1"),
    "ram": (135, "wood 9 iron 1"), "heavy_ram": (135, "wood 7 iron 3"), "catapult": (270, "wood 7 stone 3"),
    "stone_thrower": (270, "wood 6 stone 4"), "trebuchet": (270, "wood 7 stone 3"), "ballista": (270, "wood 6 iron 4"),
    "scout_drone": (42, "iron 4 gold 6"), "interceptor_drone": (75, "iron 4 gold 6"), "kamikaze_drone": (75, "iron 5 gold 5"),
    "attack_drone": (135, "iron 4 gold 6"), "swarm_drone": (150, "iron 4 gold 6"), "transport_drone": (60, "iron 5 gold 3"), "jammer": (135, "iron 6 gold 4"),
}


def kind_of(key, unit):
    """Gattung -> (Name fuer den Staerkevergleich, Grundpreis, Anteile)"""
    role, weapon, epoch = unit["role"], unit.get("weapon", ""), unit["epoch"]
    if role in ("citizen", "support"):
        return None
    if key in SPECIAL:
        return (key,) + SPECIAL[key]
    if role == "infantry":
        return "schwert", 64, "food 6 iron 4"
    if role == "ranged":
        if weapon == "Arrow":
            return "bogen", 66, "food 4 wood 6"
        if weapon == "Laser":
            return "laser", 62, "food 4 iron 2 gold 4"
        if weapon == "AT":
            return "rakete", 70, "food 4 iron 4 gold 2"
        return "gewehr", 64, "food 5 iron 4 gold 1"
    if role == "cavalry":
        return ("reiter", 112, "food 5 iron 3 gold 2") if epoch < 9 else ("reiter", 112, "food 5 iron 2 gold 3")
    if role == "siege":
        if weapon in ("AT", "AA"):
            return "geschuetz", 100 if weapon == "AT" else 135, "iron 7 gold 3"
        return ("kanone", 290, "wood 2 iron 6 gold 2") if epoch < 10 else ("kanone", 290, "iron 7 gold 3")
    if role == "armor":
        return "panzer" + weapon, {"AP": 175, "Laser": 150}.get(weapon, 140), "food 1 iron 7 gold 2"
    if role == "cyber":
        return "laeufer", 270, "iron 5 gold 5"
    if role == "air":
        if weapon == "AB":
            return "atom", 1000, "iron 4 gold 6"
        return {"B": ("bomber", 300), "H": ("hubschrauber", 170)}.get(weapon, ("jaeger", 150)) + ("iron 5 gold 5",)
    age = 0 if epoch <= 7 else 1 if epoch <= 9 else 2
    base = {"FB": 48, "T": 185, "F": 205, "G": 205, "B": 640, "C": 230, "S": 270, "AC": 430, "NS": 850}[weapon]
    if weapon in ("FB", "T"):
        return "schiff" + weapon, base, ("wood 1", "wood 8 iron 2", "wood 3 iron 7")[age]
    if weapon == "B":
        return "schiffB", base, ("wood 7 iron 1 gold 2", "wood 5 iron 3 gold 2", "iron 7 gold 3")[age]
    return "schiff" + weapon, base, ("wood 8 iron 2", "wood 6 iron 3 gold 1", "iron 7 gold 3")[age]


def tidy(value):
    return max(5, int(round(value / 5.0)) * 5)


def split(total, shares):
    return {key: tidy(total * share) for key, share in shares.items()}


# Feste Preise: Suchschiff und Tanker kosten keinen Treibstoff, sonst kaeme man nie an Oel
FIXED = {"survey_ship": {"metal": 90, "gold": 40}, "oil_tanker": {"metal": 140, "gold": 20}}
# Fahren mit Kernkraft und brauchen keinen Treibstoff
NUCLEAR = ("nautilus", "trident", "hunter_submarine", "missile_submarine", "supercarrier")


def with_fuel(key, unit, cost):
    """Flugzeuge, Panzer und Motorschiffe ab Epoche 10: ein Drittel des Metalls wird Treibstoff."""
    if unit["epoch"] < 10 or unit["role"] not in ("air", "armor", "naval") or key in NUCLEAR or "fishing" in key or unit.get("battery"):
        return cost
    fuel = tidy(cost.get("metal", 0) / 3)
    return {**cost, "metal": cost["metal"] - fuel, "fuel": fuel} if fuel else cost


def unit_costs(units):
    kinds = {key: None if key in FIXED else kind_of(key, unit) for key, unit in units.items()}
    power = {key: math.sqrt(max(1, u["hp"]) * max(1, u["attack"])) / 1.13 ** u["epoch"] for key, u in units.items()}
    groups = {}
    for key, kind in kinds.items():
        if kind:
            groups.setdefault(kind[0], []).append(power[key])
    costs = {}
    for key, unit in units.items():
        kind = kinds[key]
        if key in FIXED:
            costs[key] = dict(FIXED[key])
            continue
        if kind is None:
            costs[key] = {"food": 60 if key == "geologist" else 50}
            continue
        strength = (power[key] / statistics.median(groups[kind[0]])) ** 0.3
        total = kind[1] * (1 + GROWTH * (unit["epoch"] - 1)) * min(1.25, max(0.85, strength))
        costs[key] = split(total, mix(kind[2]))
        if unit["role"] in ("naval", "siege"):
            costs[key] = with_planks(costs[key], unit["epoch"])
        if unit["epoch"] >= 5:
            costs[key] = with_metal(costs[key])
        costs[key] = with_fuel(key, unit, costs[key])
    return costs


# Baumaterial der Zeit, in der das Gebaeude zuerst gebaut wird
BUILDINGS = {
    "settlement": "wood 110 stone 30", "town_center": "wood 160 stone 160", "capitol": "wood 240 stone 300 gold 80",
    "house": "wood 60 stone 20", "farm": "wood 60", "temple": "wood 110 stone 140", "university": "wood 130 stone 130 gold 50",
    "barracks": "wood 150 stone 80", "stable": "wood 180 stone 40", "archery_range": "wood 180 stone 40", "dock": "wood 190",
    "siege_factory": "wood 190 stone 50 iron 40", "hospital": "wood 130 stone 150", "tower": "wood 30 stone 90",
    "wall": "stone 25", "gate": "wood 15 stone 50", "fortress": "wood 80 stone 300 iron 60",
    "factory": "stone 160 iron 220", "naval_yard": "stone 120 iron 170", "airport": "stone 170 iron 170 gold 90",
    "cyber_factory": "stone 60 iron 260 gold 160", "aa_gun": "stone 30 iron 80 gold 40", "space_dock": "stone 80 iron 340 gold 220",
    "space_turret": "stone 90 iron 190 gold 50", "drone_station": "stone 80 iron 180 gold 90", "laser_defense": "stone 40 iron 130 gold 120",
}
# Betriebe der Warenketten kosten nie Bretter oder Metall, sonst gaebe es eine Sackgasse
WORKSHOPS = {"lumber_camp": "wood 50", "stonecutter": "wood 50", "sawmill": "wood 80 stone 40", "pit": "wood 60 stone 20", "mine": "wood 90 stone 30",
             "charcoal_kiln": "wood 60 stone 30", "smelter": "wood 100 stone 120", "brickworks": "wood 70 stone 60", "warehouse": "wood 80 stone 30",
             "armory": "wood 90 stone 110", "oil_pump": "wood 60 stone 40 iron 60", "refinery": "wood 60 stone 160 iron 80",
             "oil_rig": "stone 60 iron 160 gold 40", "bakery": "wood 70 stone 50", "concrete_plant": "wood 40 stone 120 iron 60",
             "electronics_plant": "stone 130 iron 110 gold 60", "power_plant": "stone 160 iron 140", "solar_park": "stone 80 iron 160 gold 180",
             "charging_pad": "stone 40 iron 60 gold 30"}
BUILDINGS |= WORKSHOPS
# Ab dieser Epoche gibt es Bretter; bis Epoche 9 ersetzen sie die Haelfte des Holzes (Gebaeude, Schiffe, Belagerung).
PLANKS = range(3, 10)


def with_metal(cost):
    """Einheiten ab Epoche 5 und Gebaeude ab Epoche 10 brauchen Metall aus der Schmelze statt Eisen."""
    return {"metal" if key == "iron" else key: value for key, value in cost.items()}


def with_planks(cost, epoch):
    wood = cost.get("wood", 0)
    if epoch not in PLANKS or wood < 60:
        return cost
    planks = tidy(wood / 2)
    result = {}
    for key, value in cost.items():
        result[key] = wood - planks if key == "wood" else value
        if key == "wood":
            result["planks"] = planks
    return result


# Wer erforscht was. 'culture' ersetzt die frueheren Priester-Forschungen, 'military' lag bisher brach.
RESEARCH = {
    "settlement": ["economy"], "town_center": ["economy", "civic"], "capitol": ["economy", "civic"],
    "university": ["science"], "temple": ["culture"], "hospital": ["medicine"],
    **{key: ["military"] for key in ("barracks", "stable", "dock", "naval_yard", "airport", "factory", "cyber_factory", "fortress", "space_dock")},
}

# Kennung | Epoche | Bereich | Wirkung(en) | Symbol | Englisch | Deutsch | Franzoesisch | Spanisch
TECHS = """
hand_axe|1|economy|gather_wood .1|handaxe|Hand Axe|Faustkeil|Biface|Bifaz
foraging_baskets|1|economy|gather_hunt .12|fineflakedtools|Foraging Baskets|Sammelkörbe|Paniers de cueillette|Cestas de recolección
hearth|1|economy|citizen_hp .15|oillamp|Hearth|Feuerstelle|Foyer|Hogar de fuego
ancestor_worship|1|culture|temple_work .03|ancestorworship|Ancestor Worship|Ahnenverehrung|Culte des ancêtres|Culto a los antepasados
polished_stone|2|economy|gather_stone .12|hafts|Polished Stone Tools|Geschliffene Steinwerkzeuge|Outils en pierre polie|Herramientas de piedra pulida
food_storage|2|civic|pop_cap 3|self_sufficiency_movement|Food Storage|Vorratshaltung|Stockage des vivres|Almacenamiento de víveres
hafted_weapons|2|military|melee_attack .1|hafts|Hafted Weapons|Geschäftete Waffen|Armes emmanchées|Armas enmangadas
irrigation|3|economy|gather_farm .12|irrigation|Irrigation|Bewässerung|Irrigation|Irrigación
copper_smelting|3|economy|gather_gold .1|metal_casting|Copper Smelting|Kupferschmelze|Fonte du cuivre|Fundición de cobre
wheel|3|civic|carry .15|wheeled_drawn_plow|Wheel|Rad und Wagen|Roue|Rueda
writing|3|culture|epoch_discount .04|law_schools|Writing|Schrift|Écriture|Escritura
bronze_casting|4|military|melee_attack .1|hardened_chisel|Bronze Casting|Bronzeguss|Coulée du bronze|Fundición de bronce
ox_plough|4|economy|gather_farm .1|wheeled_drawn_plow|Ox-Drawn Plough|Ochsenpflug|Araire à bœufs|Arado de bueyes
pulley|4|science|build_speed .12|pulley|Pulley|Flaschenzug|Palan|Polea
mythology|4|culture|temple_work .03|mythology|Mythology|Mythologie|Mythologie|Mitología
iron_saw|5|economy|gather_wood .1|saw|Iron Saw|Eisensäge|Scie en fer|Sierra de hierro
philosophy|5|science|research_speed .1|philosophy|Philosophy|Philosophie|Philosophie|Filosofía
mortar_masonry|5|science|building_hp .12|building_codes|Mortar Masonry|Mörtelbau|Maçonnerie au mortier|Mampostería con mortero
herbal_medicine|5|medicine|heal .25|herbal_medicines|Herbal Medicine|Kräuterheilkunde|Phytothérapie|Medicina herbal
three_field_system|6|economy|gather_farm .1|enclosure|Three-Field System|Dreifelderwirtschaft|Assolement triennal|Rotación trienal
stirrup|6|military|cavalry_hp .1|sandals|Stirrup|Steigbügel|Étrier|Estribo
windlass|6|economy|gather_stone .12|windlass|Windlass|Haspelwinde|Treuil|Torno
monasteries|6|culture|temple_radius .25|monotheism|Monasteries|Klöster|Monastères|Monasterios
printing_press|7|science|research_speed .12|digital_library|Printing Press|Buchdruck|Imprimerie|Imprenta
shaft_mining|7|economy|gather_iron .12|shaft_mining|Shaft Mining|Schachtbau|Exploitation par puits|Minería de pozo
pharmacy|7|medicine|citizen_hp .15|pharmacy|Pharmacies|Apotheken|Pharmacies|Farmacias
great_cathedrals|7|culture|pop_cap 5|sainthood|Cathedral Building|Kathedralenbau|Construction de cathédrales|Construcción de catedrales
rifled_barrels|8|military|gun_attack .08|explosives|Rifled Barrels|Gezogene Läufe|Canons rayés|Cañones estriados
trading_houses|8|economy|gather_gold .12|commercial_law|Trading Houses|Handelshäuser|Maisons de commerce|Casas de comercio
scientific_method|8|science|research_speed .1|scientific_method|Scientific Method|Wissenschaftliche Methode|Méthode scientifique|Método científico
dry_dock|8|science|ship_hp .1|drydock|Dry Dock|Trockendock|Cale sèche|Dique seco
steam_engine|9|economy|gather_iron .1; gather_stone .1|steam_engine|Steam Engine|Dampfmaschine|Machine à vapeur|Máquina de vapor
railway|9|civic|carry .2|hammer_drilling_rig|Railway|Eisenbahn|Chemin de fer|Ferrocarril
vaccination|9|medicine|pop_cap 5|vaccinations|Vaccination|Impfung|Vaccination|Vacunación
gas_lighting|9|science|building_los 1|gaslamp|Gas Lighting|Gasbeleuchtung|Éclairage au gaz|Alumbrado de gas
assembly_line|10|civic|build_speed .12|upgrade_unit|Assembly Line|Fließband|Chaîne de montage|Cadena de montaje
antiseptics|10|medicine|heal .25|sanitation|Antiseptics|Antiseptik|Antisepsie|Antisepsia
steel_concrete|10|science|building_hp .12|reinforced_concrete|Reinforced Concrete|Stahlbeton|Béton armé|Hormigón armado
monument_care|10|culture|temple_work .03|land_conservation|Monument Preservation|Denkmalpflege|Protection des monuments|Conservación de monumentos
motor_saw|11|economy|gather_wood .12|mechanized_logging|Motor Saw|Motorsäge|Tronçonneuse|Motosierra
radar|11|science|building_los 2|radioservices|Radar|Radar|Radar|Radar
antibiotics|11|medicine|citizen_hp .15|chemical_drugs|Antibiotics|Antibiotika|Antibiotiques|Antibióticos
armor_welding|11|military|armor_hp .08|basic_oxygen_furnace|Welded Armour|Geschweißte Panzerung|Blindage soudé|Blindaje soldado
crop_protection|12|economy|gather_farm .1|chemical_pesticides|Crop Protection|Pflanzenschutz|Protection des cultures|Protección de cultivos
microchip|12|science|research_speed .12|cybernetics|Microchip|Mikrochip|Microprocesseur|Microchip
jet_engines|12|military|air_attack .08|atom_manipulation|Jet Engines|Strahltriebwerke|Moteurs à réaction|Motores a reacción
civil_rights|12|culture|pop_cap 5|civil_liberties|Civil Rights|Bürgerrechte|Droits civiques|Derechos civiles
gene_therapy|13|medicine|citizen_hp .2|genetic_engineering|Genetic Engineering|Gentechnik|Génie génétique|Ingeniería genética
vertical_farming|13|economy|gather_farm .12|hydroponics|Vertical Farming|Hydrokultur|Culture hydroponique|Cultivo hidropónico
open_archives|13|culture|epoch_discount .06|digital_library|Digital Archives|Digitale Archive|Archives numériques|Archivos digitales
machine_learning|13|civic|build_speed .12|mind_control|Robotics|Robotik|Robotique|Robótica
deep_drilling|14|economy|gather_iron .12; gather_gold .12|core_mining|Deep Drilling|Tiefbohrung|Forage profond|Perforación profunda
nano_materials|14|science|building_hp .15|dna_research|Nanomaterials|Nanowerkstoffe|Nanomatériaux|Nanomateriales
energy_weapons|14|military|gun_attack .08|hydraulic_mining|Energy Focusing|Energiebündelung|Focalisation d'énergie|Focalización de energía
fusion_power|15|economy|gather_all .08|atom_manipulation|Fusion Power|Fusionsenergie|Énergie de fusion|Energía de fusión
space_medicine|15|medicine|heal .3|vitamins|Space Medicine|Raumfahrtmedizin|Médecine spatiale|Medicina espacial
orbital_sensors|15|science|building_los 3|oracle|Orbital Sensors|Orbitalsensoren|Capteurs orbitaux|Sensores orbitales
"""

# Wirkung -> Texte. N wird durch die Zahl ersetzt.
EFFECTS = {
    "gather_wood": ("+N% wood gathering", "+N % Holzfällen", "+N % coupe de bois", "+N % tala de madera"),
    "gather_stone": ("+N% stone gathering", "+N % Steinabbau", "+N % extraction de pierre", "+N % extracción de piedra"),
    "gather_gold": ("+N% gold gathering", "+N % Goldabbau", "+N % extraction d'or", "+N % extracción de oro"),
    "gather_iron": ("+N% iron gathering", "+N % Eisenabbau", "+N % extraction de fer", "+N % extracción de hierro"),
    "gather_farm": ("+N% farming", "+N % Ackerbau", "+N % agriculture", "+N % agricultura"),
    "gather_hunt": ("+N% hunting and foraging", "+N % Jagen und Sammeln", "+N % chasse et cueillette", "+N % caza y recolección"),
    "gather_all": ("+N% gathering of all resources", "+N % Sammeln aller Rohstoffe", "+N % récolte de toutes les ressources", "+N % recolección de todos los recursos"),
    "carry": ("Citizens carry N% more", "Bürger tragen N % mehr", "Les citoyens portent N % de plus", "Los ciudadanos cargan N % más"),
    "pop_cap": ("+N population limit", "+N Bevölkerungsgrenze", "+N limite de population", "+N límite de población"),
    "building_los": ("+N building sight range", "+N Sichtweite der Gebäude", "+N champ de vision des bâtiments", "+N visión de edificios"),
    "citizen_hp": ("+N% citizen health", "+N % Lebenspunkte der Bürger", "+N % points de vie des citoyens", "+N % vida de ciudadanos"),
    "building_hp": ("+N% building health", "+N % Lebenspunkte der Gebäude", "+N % points de vie des bâtiments", "+N % vida de edificios"),
    "build_speed": ("+N% construction speed", "+N % Bautempo", "+N % vitesse de construction", "+N % velocidad de construcción"),
    "research_speed": ("+N% research speed", "+N % Forschungstempo", "+N % vitesse de recherche", "+N % velocidad de investigación"),
    "epoch_discount": ("Advancing an epoch costs N% less", "Epochenaufstieg N % billiger", "Passage d'époque N % moins cher", "Avanzar de época cuesta N % menos"),
    "temple_work": ("Citizens near temples work N% faster", "Bürger bei Tempeln arbeiten N % schneller", "Les citoyens près des temples travaillent N % plus vite", "Los ciudadanos cerca de templos trabajan N % más rápido"),
    "temple_radius": ("+N% temple area", "+N % Wirkungskreis der Tempel", "+N % zone d'effet des temples", "+N % área de los templos"),
    "heal": ("Hospitals heal N% faster", "Hospitäler heilen N % schneller", "Les hôpitaux soignent N % plus vite", "Los hospitales curan N % más rápido"),
    "melee_attack": ("+N% melee attack", "+N % Angriff im Nahkampf", "+N % attaque au corps à corps", "+N % ataque cuerpo a cuerpo"),
    "gun_attack": ("+N% firearm attack", "+N % Angriff mit Schusswaffen", "+N % attaque des armes à feu", "+N % ataque con armas de fuego"),
    "cavalry_hp": ("+N% cavalry health", "+N % Lebenspunkte der Reiter", "+N % points de vie de la cavalerie", "+N % vida de la caballería"),
    "ship_hp": ("+N% ship health", "+N % Lebenspunkte der Schiffe", "+N % points de vie des navires", "+N % vida de los barcos"),
    "armor_hp": ("+N% tank health", "+N % Lebenspunkte der Panzer", "+N % points de vie des chars", "+N % vida de los tanques"),
    "air_attack": ("+N% aircraft attack", "+N % Angriff der Flugzeuge", "+N % attaque des avions", "+N % ataque de los aviones"),
}
COUNTED = ("pop_cap", "building_los")
CATEGORIES = """economy|Wirtschaft|Économie|Economía
civic|Bürger|Citoyens|Ciudadanos
science|Wissenschaft|Science|Ciencia
culture|Kultur|Culture|Cultura
medicine|Medizin|Médecine|Medicina
military|Militär|Militaire|Militar"""


def tech_cost(epoch, category):
    total = 50 + 32 * epoch
    late = epoch >= 9
    shares = {
        "economy": "food 5 iron 3 gold 2" if late else "food 6 wood 4",
        "civic": "food 5 iron 3 gold 2" if late else "food 6 wood 4",
        "science": "food 4 gold 6" if epoch >= 5 else "food 5 wood 5",
        "culture": "food 3 stone 4 gold 3" if epoch >= 3 else "food 6 stone 4",
        "medicine": "food 6 gold 4",
        "military": "food 3 iron 5 gold 2" if epoch >= 4 else "food 5 wood 5",
    }[category]
    return split(total, mix(shares))


def build_techs():
    techs, icons, rows, last = {}, {}, [], {}
    for line in TECHS.strip().splitlines():
        key, epoch, category, effect, icon, en, de, fr, es = line.split("|")
        epoch, effects, texts = int(epoch), {}, []
        for part in effect.split(";"):
            name, value = part.split()
            effects[name] = float(value)
            shown = value if name in COUNTED else "%d" % round(float(value) * 100)
            texts.append(EFFECTS[name][0].replace("N", shown, 1))
        first = next(iter(effects))
        techs[key] = {"id": key, "name": en, "de": de, "category": category, "epoch": epoch, "cost": tech_cost(epoch, category),
                      "time": 14.0 + 2.0 * epoch, "requires": [last[first]] if first in last else [], "effects": effects, "text": "; ".join(texts)}
        for name in effects:
            last[name] = key
        icons[key] = icon
        rows.append("|".join((key, de, fr, es)))
    return techs, icons, rows


def effect_rows(techs):
    rows = {}
    for tech in techs.values():
        names = list(tech["effects"])
        joined = ["; ".join(EFFECTS[n][i] for n in names) for i in range(4)]
        rows[joined[0]] = "|".join(joined)
    return list(rows.values())


def replace_sections(text, sections):
    out, skip = [], False
    for line in text.split("\n"):
        if line.startswith("#"):
            name = line[1:].split()[0]
            skip = name in sections
            out.append(line)
            if skip:
                out += sections[name] + [""]
            continue
        if not skip:
            out.append(line)
    return "\n".join(out)


def save(name, data, old):
    text = old.read_text(encoding="utf-8") if old.exists() else ""
    indent = len(re.match(r"\{\n( *)", text).group(1)) if re.match(r"\{\n( *)", text) else 2
    old.write_text(json.dumps(data, ensure_ascii=False, indent=indent) + ("\n" if text.endswith("\n") else ""), encoding="utf-8")


def main():
    units = json.loads((DATA / "units.json").read_text(encoding="utf-8"))
    buildings = json.loads((DATA / "buildings.json").read_text(encoding="utf-8"))
    costs = unit_costs(units)
    techs, icons, rows = build_techs()
    missing = [i for i in icons.values() if not (ROOT / "assets/oberflaeche/icons" / (i + ".png")).exists()]
    assert not missing, missing
    assert set(BUILDINGS) == set(buildings), set(BUILDINGS) ^ set(buildings)
    if "--zeigen" in sys.argv:
        for key, unit in sorted(units.items(), key=lambda x: (x[1]["role"], x[1]["epoch"])):
            print(unit["epoch"], unit["role"], key, unit["cost"], "->", costs[key])
        print(len(techs), "Forschungen", {e: sum(t["epoch"] == e for t in techs.values()) for e in range(1, 16)})
        return
    for key in units:
        units[key]["cost"] = costs[key]
    for key, building in buildings.items():
        parts = BUILDINGS[key].split()
        building["cost"] = {parts[i]: int(parts[i + 1]) for i in range(0, len(parts), 2)}
        if key not in WORKSHOPS:
            building["cost"] = with_planks(building["cost"], building["epoch"])
            if building["epoch"] >= 10:
                building["cost"] = with_metal(building["cost"])
        building["research"] = RESEARCH.get(key, [])
        if key == "temple":
            building.update({"trains": [], "pop_cap": 3})
    save("units", units, DATA / "units.json")
    save("buildings", buildings, DATA / "buildings.json")
    save("techs", techs, DATA / "techs.json")
    save("icons", icons, DATA / "tech_icons.json")
    table = ROOT / "tools/sprachen/tr_other.txt"
    table.write_text(replace_sections(table.read_text(encoding="utf-8"), {"tech": rows, "category": CATEGORIES.split("\n"), "effect": effect_rows(techs)}), encoding="utf-8")
    print("geschrieben:", len(units), "Einheiten,", len(buildings), "Gebaeude,", len(techs), "Forschungen")


if __name__ == "__main__":
    main()
