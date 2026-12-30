extends Node

var units: Dictionary = {}
var buildings: Dictionary = {}
var techs: Dictionary = {}
var civs: Dictionary = {}
var epochs: Array = []
var unit_models: Dictionary = {}
var building_models: Dictionary = {}
# Gebaeudetyp -> {ab Epoche: Modellstufe}, nur wo beides verschieden ist
var _building_stages: Dictionary = {}
var building_regions: Dictionary = {}
var _building_region_by_civ: Dictionary = {}
var civ_tones: Dictionary = {}
var meshy_models: Dictionary = {}
var unit_sizes: Dictionary = {}
# Abfolgen, in denen eine Einheit die vorige abloest
var unit_lines: Array = []
var unit_scale: Dictionary = {}
var icon_map: Dictionary = {}
# Forschung -> Symbol (tools/tech_icons.py)
var tech_icons: Dictionary = {}
var role_icons: Dictionary = {}
var building_palettes: Dictionary = {}
var _icon_cache: Dictionary = {}


func _ready() -> void:
	_load_unit_models()
	units = _load_dict("res://data/units.json")
	buildings = _load_dict("res://data/buildings.json")
	techs = _load_dict("res://data/techs.json")
	civs = _load_dict("res://data/civilizations.json")
	building_regions = _load_dict("res://data/building_regions.json")
	# EE_OHNE_TOENE=1 zum Vergleich: alle Voelker einer Region sehen gleich aus
	if not OS.has_environment("EE_OHNE_TOENE"):
		civ_tones = _load_dict("res://data/civ_tones.json")
	for region in building_regions:
		for civ_id in building_regions[region]["civs"]:
			_building_region_by_civ[civ_id] = region
	epochs = _load_dict("res://data/epochs.json").get("epochs", [])
	icon_map = _load_dict("res://data/icon_map.json")
	tech_icons = _load_dict("res://data/tech_icons.json")
	role_icons = _load_dict("res://data/role_icons.json")
	building_palettes = _load_dict("res://data/building_palettes.json")


func _load_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Datendatei fehlt: " + path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed
	push_warning("Ungueltiges JSON: " + path)
	return {}


func unit_name(type_id: String) -> String:
	var def: Dictionary = units.get(type_id, {})
	return Loc.name_of("unit", type_id, String(def.get("de", def.get("name", type_id))))


func building_name(type_id: String) -> String:
	var def: Dictionary = buildings.get(type_id, {})
	return Loc.name_of("building", type_id, String(def.get("de", def.get("name", type_id))))


func tech_name(tech_id: String) -> String:
	var def: Dictionary = techs.get(tech_id, {})
	return Loc.name_of("tech", tech_id, String(def.get("de", def.get("name", tech_id))))


# Seit 27.12.2026 gibt es zwoelf Voelker. Alte Spielstaende und Aufstellungen nennen noch die frueheren.
const CIV_SUCCESSORS := {
	"byzantine_rome": "rome", "italy": "rome", "kingdom_of_italy": "rome", "england": "great_britain", "franks": "france",
	"united_states": "canada", "austria": "germany", "russia": "ukraine", "novaya_russia": "ukraine", "rebel_forces": "european_union", "carthage": "spain",
	"assyrian_empire": "ottoman_empire", "babylon": "ottoman_empire", "kingdom_of_israel": "classical_greece",
}


func current_civ(civ_id: String) -> String:
	return String(CIV_SUCCESSORS.get(civ_id, civ_id))


# Seit 27.12.2026 heissen 49 Einheiten anders. Schluessel: String.hash() der frueheren Kennung aus alten Spielstaenden.
const UNIT_SUCCESSORS := {
	2187402854: "wall_breaker", 161041713: "frigate_world_war",
	814125855: "pulse_at_gun", 3472428317: "plasma_at_gun",
	2561089210: "siege_howitzer", 1410486103: "heavy_artillery", 2481695103: "heavy_transport_ship", 436118369: "missile_frigate",
	3287780097: "capital_ship", 406290780: "air_defense_cruiser", 3821824959: "supercarrier", 1335220977: "hunter_submarine",
	515893029: "missile_submarine", 275326339: "multirole_fighter", 104152555: "supersonic_fighter", 3634884050: "stealth_bomber",
	275622085: "heavy_atomic_bomber", 1228086509: "carrier_fighter", 2756853437: "heavy_transport_helicopter", 3655927841: "battle_helicopter",
	242963119: "tank_hunter_helicopter", 1700067895: "submarine_hunter_helicopter", 2883884896: "plasma_fighter", 265413116: "space_fighter",
	2544627420: "laser_tank", 1591165500: "heavy_laser_tank", 344963434: "anti_aircraft_tank", 2090087088: "hover_walker",
	1071716033: "hover_walker_ii", 2608716650: "assault_walker", 3199188283: "assault_walker_ii", 3848158867: "amphibious_walker",
	1928313796: "amphibious_walker_ii", 2937009716: "tank_hunter_walker", 2791939013: "tank_hunter_walker_ii", 4065122828: "repair_walker",
	4266833715: "demolition_walker", 3635397287: "antimatter_walker", 2090971884: "heavy_battle_walker", 261086250: "time_walker",
	1285618502: "cloaked_walker",
}


func current_unit(unit_id: String) -> String:
	return unit_id if units.has(unit_id) else String(UNIT_SUCCESSORS.get(unit_id.hash(), unit_id))


func civ_name(civ_id: String) -> String:
	var def: Dictionary = civs.get(civ_id, {})
	return Loc.name_of("civ", civ_id, String(def.get("de", def.get("name", civ_id))))


func epoch_name(index: int) -> String:
	var i := clampi(index - 1, 0, maxi(0, epochs.size() - 1))
	if epochs.is_empty():
		return str(index)
	return Loc.epoch_title(i, String(epochs[i].get("de", index)))


func building_model_source(type_id: String, epoch: int) -> String:
	if type_id == "gate" and epoch in [8, 10]:
		type_id = "tower"
	return "res://assets/models/bld_%s_%02d.gltf" % [type_id, int(_building_stages.get(type_id, {}).get(epoch, epoch))]


func regional_building_model(path: String, region: String) -> String:
	if region.is_empty() or region == "europe" or not path.begins_with("res://assets/models/bld_"):
		return ""
	var regional_path := "res://assets/buildings/%s/%s.glb" % [region, path.get_file().get_basename()]
	return regional_path if ResourceLoader.exists(regional_path) else ""


func model_path_for(path: String, civ_id: String = "") -> String:
	"""Gebäude nach regionalem Entwurf, eigenem Grundmodell oder bisheriger Zuordnung auflösen."""
	var regional_path := regional_building_model(path, String(_building_region_by_civ.get(current_civ(civ_id), "")))
	if not regional_path.is_empty():
		return regional_path
	var stem := path.get_file().get_basename()
	if path.begins_with("res://assets/models/bld_"):
		var own_model := "res://assets/buildings/%s.glb" % stem
		if ResourceLoader.exists(own_model):
			return own_model
	var replace: Dictionary = meshy_models.get("replace", {})
	return String(replace.get(stem, path))


func civ_tones_for(civ_id: String, board: String) -> PackedVector4Array:
	"""Farbtoene eines Volkes fuer die 24 Felder einer Texturtafel; leer, wenn alles bleibt wie im Modell."""
	var result := PackedVector4Array()
	var wanted: Dictionary = civ_tones.get("civs", {}).get(current_civ(civ_id), {})
	var layout: Dictionary = civ_tones.get("boards", {}).get(board, {})
	if wanted.is_empty() or layout.is_empty():
		return result
	result.resize(24)
	for index in 24:
		var entry: Array = wanted.get(layout["fields"][index], [])
		if entry.is_empty():
			continue
		var color := Color(String(entry[0])).srgb_to_linear()
		var light := float(layout["light"][index])
		result[index] = Vector4(color.r / light, color.g / light, color.b / light, float(entry[1]))
	return result


func trains_units(building_type: String, epoch: int, current_epoch: int) -> Array:
	"""Was das Gebaeude in dieser Epoche anbietet (erste bis letzte Epoche)."""
	var result: Array = []
	for id in units.keys():
		var unit: Dictionary = units[id]
		if not unit.get("trained_at", []).has(building_type):
			# Stadtzentrum und Hauptstadt bieten dasselbe wie die Siedlung
			if not (building_type == "settlement" and unit.get("trained_at", []).has("town_center")):
				continue
		if current_epoch < int(unit.get("epoch", 1)) or current_epoch > int(unit.get("last_epoch", 15)):
			continue
		result.append(String(id))
	result.sort_custom(func(a, b): return int(units[a].get("epoch", 1)) < int(units[b].get("epoch", 1)))
	return result


func buildable_buildings(current_epoch: int) -> Array:
	var result: Array = []
	for id in buildings.keys():
		var building: Dictionary = buildings[id]
		if current_epoch < int(building.get("epoch", 1)) or current_epoch > int(building.get("last_epoch", 15)):
			continue
		# Das Stadtzentrum entsteht durch Aufwerten der Siedlung
		if id in ["town_center", "capitol"]:
			continue
		result.append(String(id))
	result.sort_custom(func(a, b): return int(buildings[a].get("epoch", 1)) < int(buildings[b].get("epoch", 1)))
	return result


func techs_for_building(building_type: String, current_epoch: int, researched: Array) -> Array:
	var building: Dictionary = buildings.get(building_type, {})
	var categories: Array = building.get("research", [])
	var result: Array = []
	for id in techs.keys():
		var tech: Dictionary = techs[id]
		if not categories.has(String(tech.get("category", ""))):
			continue
		if int(tech.get("epoch", 1)) > current_epoch:
			continue
		if researched.has(id):
			continue
		var requires: Array = tech.get("requires", [])
		var blocked := false
		for req in requires:
			if not researched.has(req):
				blocked = true
				break
		if not blocked:
			result.append(String(id))
	result.sort_custom(func(a, b): return int(techs[a].get("epoch", 1)) < int(techs[b].get("epoch", 1)))
	return result


func _load_unit_models() -> void:
	var text := FileAccess.get_file_as_string("res://data/unit_models.json")
	var parsed = JSON.parse_string(text)
	unit_models = parsed if parsed is Dictionary else {}
	var buildings_text = JSON.parse_string(FileAccess.get_file_as_string("res://data/building_models.json"))
	building_models = buildings_text if buildings_text is Dictionary else {}
	for type_id in building_models:
		var starts := []
		for entry in building_models[type_id]:
			# [ab Epoche, Modellstufe]: das Modell traegt noch die Nummer einer anderen Epoche
			if entry is Array:
				if not _building_stages.has(type_id):
					_building_stages[type_id] = {}
				_building_stages[type_id][int(entry[0])] = int(entry[1])
				starts.append(int(entry[0]))
			else:
				starts.append(int(entry))
		building_models[type_id] = starts
	var sizes_text = JSON.parse_string(FileAccess.get_file_as_string("res://data/unit_sizes.json"))
	unit_sizes = sizes_text if sizes_text is Dictionary else {}
	var lines_text = JSON.parse_string(FileAccess.get_file_as_string("res://data/unit_lines.json"))
	unit_lines = lines_text if lines_text is Array else []
	var meshy_text = JSON.parse_string(FileAccess.get_file_as_string("res://data/meshy_models.json"))
	meshy_models = meshy_text if meshy_text is Dictionary else {}
	var scale_text = JSON.parse_string(FileAccess.get_file_as_string("res://data/unit_scale.json"))
	unit_scale = scale_text if scale_text is Dictionary else {}



func icon_for(type_id: String, role: String = "") -> Texture2D:
	var filename := ""
	if icon_map.has(type_id):
		filename = String(icon_map[type_id])
	elif role_icons.has(role):
		filename = String(role_icons[role]).get_basename() + ".png"
	if filename.is_empty():
		return null
	if _icon_cache.has(filename):
		return _icon_cache[filename]
	var path := "res://assets/oberflaeche/icons/" + filename
	if not ResourceLoader.exists(path):
		return null
	var texture: Texture2D = load(path)
	_icon_cache[filename] = texture
	return texture


func tech_icon(tech_id: String) -> Texture2D:
	"""Symbol einer Forschung; ohne eigenes Bild das der Universitaet."""
	var stem := String(tech_icons.get(tech_id, ""))
	var texture: Texture2D = null
	if not stem.is_empty():
		var path := "res://assets/oberflaeche/icons/%s.png" % stem
		if _icon_cache.has(path):
			texture = _icon_cache[path]
		elif ResourceLoader.exists(path):
			texture = load(path)
			_icon_cache[path] = texture
	return texture if texture != null else icon_for("university", "building")


func button_icon(asset_stem: String) -> Texture2D:
	"""Symbol zu einem Namen, z. B. 'act_stop' oder 'catapult'."""
	if asset_stem.is_empty():
		return null
	var key := asset_stem.to_lower()
	if _icon_cache.has("orig:" + key):
		return _icon_cache["orig:" + key]
	var candidates := ["res://assets/oberflaeche/icons/%s.png" % key]
	var texture: Texture2D = null
	for candidate in candidates:
		if ResourceLoader.exists(candidate):
			texture = load(candidate)
			break
	_icon_cache["orig:" + key] = texture
	return texture


func palette_for(type_id: String) -> Dictionary:
	return building_palettes.get(type_id, {})


func merge_effects(base: Dictionary, extra: Dictionary) -> Dictionary:
	var result := base.duplicate(true)
	for key in extra.keys():
		var value = extra[key]
		if value is float or value is int:
			result[key] = float(result.get(key, 0.0)) + float(value)
		else:
			result[key] = value
	return result
