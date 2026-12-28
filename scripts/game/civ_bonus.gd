extends RefCounted
# Voelkerboni mit eigenen Werten (data/civ_bonuses.json, erzeugt von tools/voelker.py).
# Alle Voelker sehen gleich aus; sie unterscheiden sich nur in diesen Werten.

const LABELS := {
	"economy": "Sammeln", "citizens": "Bürger und Fischerboote", "buildings": "Gebäude und Mauern",
	"civ": "Ganzes Volk", "inf_spear": "Speerkämpfer",
	"inf_sword": "Nahkämpfer", "inf_ranged": "Schützen", "arch_foot": "Bogenschützen", "cav_spear": "Lanzenreiter",
	"cav_sword": "Schwertreiter", "cav_ranged": "Berittene Schützen", "siege": "Belagerung",
	"field_cannon": "Geschütze", "tanks": "Panzer", "ships_battle": "Große Kriegsschiffe und Träger",
	"ships_frigate": "Leichte Kriegsschiffe und Kreuzer", "ships_galley": "Galeeren, Transporter, U-Boote",
	"mechs_combat": "Kampfroboter", "mechs_ultra": "Großroboter", "fighters": "Jäger", "bombers": "Bomber",
	"helicopters": "Hubschrauber", "trait": "Besonderheit",
}
const STATS := {
	"attack": "+%d%% Angriff", "hp": "+%d%% Lebenspunkte", "speed": "+%d%% Tempo", "range": "+%d%% Reichweite",
	"armor": "+%d%% Panzerung", "cost": "%d%% billiger", "build_time": "%d%% schneller gebaut",
	"fire_rate": "+%d%% Feuerrate", "flight_time": "+%d%% Flugzeit", "area": "+%d%% Flächenschaden",
	"pop_cap": "+%d%% Bevölkerung", "hunt": "+%d%% Jagd und Sammeln", "farm": "+%d%% Ackerbau",
	"fish": "+%d%% Fischfang", "wood": "+%d%% Holz", "stone": "+%d%% Stein", "gold": "+%d%% Gold",
	"iron": "+%d%% Eisen",
	# Besonderheiten: gleiche Schluessel wie die Wirkungen der Forschungen
	"carry": "Bürger tragen %d%% mehr", "research_speed": "Forschung %d%% schneller", "cavalry_hp": "Reiter +%d%% Lebenspunkte",
	"temple_radius": "Tempel wirken %d%% weiter", "epoch_discount": "Epochenaufstieg %d%% billiger",
	"ship_hp": "Schiffe +%d%% Lebenspunkte", "heal": "Hospitäler heilen %d%% schneller", "build_speed": "Bürger bauen %d%% schneller",
	"temple_work": "Tempel: Bürger arbeiten weitere %d%% schneller",
}
const FIELD_CANNON := ["culverin_cannon", "serpentine_cannon", "bronze_cannon", "artillery", "howitzer_cannon",
	"heavy_artillery", "siege_howitzer", "57mm_at_gun", "120mm_at_gun", "pulse_at_gun", "plasma_at_gun"]
const INF_SPEAR := ["spear_man", "phalanx", "pike_man", "halberdier"]
const INF_SWORD := ["club_man", "mace_man", "short_sword", "long_sword", "barbarian", "viking", "wall_breaker"]
const ARCH_FOOT := ["rock_thrower", "slinger", "simple_bowman", "composite_bow", "long_bow", "javelin_thrower",
	"pilum", "cross_bow"]
const CAV_SPEAR := ["bronze_cavalry", "persian_cavalry", "knight", "war_elephant"]
const CAV_RANGED := ["chariot_archer", "cavalry_archer", "elephant_archer", "dragoon"]
const MECHS_ULTRA := ["repair_walker", "demolition_walker", "antimatter_walker", "heavy_battle_walker", "time_walker", "cloaked_walker"]

static var data: Dictionary = {}


static func _load() -> void:
	if data.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/civ_bonuses.json"))
		data = parsed if parsed is Dictionary else {}


static func category(type_id: String, kind: String, role: String, air_class: String) -> String:
	if kind == "building":
		return "buildings"
	if role == "citizen" or type_id.begins_with("fishing_"):
		return "citizens"
	if type_id in MECHS_ULTRA:
		return "mechs_ultra"
	if role == "cyber":
		return "mechs_combat"
	if role == "armor":
		return "tanks"
	if role == "siege":
		return "field_cannon" if type_id in FIELD_CANNON else "siege"
	if role == "air":
		return {"fighter": "fighters", "bomber": "bombers", "atom": "bombers", "helicopter": "helicopters"}.get(air_class, "")
	if role == "naval":
		for word in ["battleship", "dreadnought", "bismarck", "capital_ship", "carrier"]:
			if type_id.contains(word):
				return "ships_battle"
		for word in ["frigate", "good_hope", "missile_frigate", "cruiser", "air_defense_cruiser"]:
			if type_id.contains(word):
				return "ships_frigate"
		return "ships_galley"
	if role == "cavalry":
		if type_id in CAV_RANGED:
			return "cav_ranged"
		return "cav_spear" if type_id in CAV_SPEAR else "cav_sword"
	if type_id in INF_SPEAR:
		return "inf_spear"
	if type_id in INF_SWORD:
		return "inf_sword"
	if type_id in ARCH_FOOT:
		return "arch_foot"
	return "inf_ranged" if role in ["ranged", "infantry"] else ""


static func value(civ: String, group: String, stat: String) -> float:
	"""Bonus als Anteil, z. B. 0.2 fuer 20 %."""
	_load()
	return float(data.get(civ, {}).get(group, {}).get(stat, 0.0)) * 0.01


static func describe(civ: String) -> String:
	_load()
	var lines: Array[String] = []
	var bonuses: Dictionary = data.get(civ, {})
	for group in bonuses.keys():
		var parts: Array[String] = []
		for stat in bonuses[group].keys():
			if STATS.has(stat):
				parts.append(Loc.t(STATS[stat]) % int(bonuses[group][stat]))
		if not parts.is_empty():
			lines.append("%s: %s" % [Loc.t(LABELS.get(group, group)), ", ".join(parts)])
	return "\n".join(lines)
