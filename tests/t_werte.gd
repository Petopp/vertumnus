extends Node
# Eigene Spielwerte (tools/spielwerte.py): Jede Forschung wirkt, Tempel, Hospital und Universitaet haben ihre Aufgabe,
# Voelkerbesonderheiten gelten, alte Spielstaende behalten nur bekannte Forschungen.
# python3 tests/run.py werte

const SaveGame := preload("res://scripts/game/save_game.gd")
const CivBonus := preload("res://scripts/game/civ_bonus.gd")
var world: Node
var eco: RefCounted
var bad := 0
var started := false
var me := 1


func _ready() -> void:
	world = get_parent()


func _process(_delta: float) -> void:
	if started or not world.setup_done:
		return
	started = true
	_run()


func _check(label: String, ok: bool, extra: Variant = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", str(extra))


func _reset(effects: Dictionary = {}) -> void:
	world.players[me]["techs"] = []
	world.players[me]["effects"] = effects
	eco._refresh_stats(me)
	eco._recalc_player(me)


func _gathered(citizen: int, node: Dictionary, seconds: float) -> float:
	"""Menge, die ein Buerger in der Zeit sammelt (direkt gerechnet, ohne Laufwege)."""
	var entity: Dictionary = world.entities[citizen]
	world.nodes[999001] = node
	entity["gather_node"] = 999001
	entity["carry"] = 0.0
	entity["state"] = "gather"
	entity["pos"] = node["pos"]
	eco._gather_resource(citizen, entity, seconds)
	world.nodes.erase(999001)
	entity["gather_node"] = 0
	return float(entity["carry"])


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	world.set_process(false)
	world.set_physics_process(false)
	me = world.local_id
	eco = world.economy_sys
	world.players[me]["civ"] = "keins"
	for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
		world.players[me][key] = 100000
	var center := 0
	var citizen := 0
	for id in world.entities:
		var e: Dictionary = world.entities[id]
		if int(e["owner"]) == me and String(e["type"]) in ["settlement", "town_center", "capitol"]:
			center = int(id)
		if int(e["owner"]) == me and String(e["type"]) == "citizen":
			citizen = int(id)
	var spot: Vector3 = world.entities[center]["pos"]
	var types := ["club_man", "musketeer", "knight", "frigate_copper", "panzer", "spitfire"]
	var ids := {}
	for type_id in types:
		ids[type_id] = world._create_unit(type_id, me, spot + Vector3(9, 0, 9))
	ids["citizen"] = citizen
	ids["center"] = center

	# Daten: jede Forschung wird von einem Gebaeude angeboten, Voraussetzungen liegen frueher oder gleich
	var fields := {}
	for type_id in GameData.buildings:
		for field in GameData.buildings[type_id].get("research", []):
			fields[field] = mini(int(fields.get(field, 99)), int(GameData.buildings[type_id].get("epoch", 1)))
	var wrong := []
	for id in GameData.techs:
		var tech: Dictionary = GameData.techs[id]
		if int(fields.get(tech["category"], 99)) > int(tech["epoch"]) or (tech["effects"] as Dictionary).is_empty():
			wrong.append(id)
		for need in tech["requires"]:
			if not GameData.techs.has(need) or int(GameData.techs[need]["epoch"]) > int(tech["epoch"]):
				wrong.append(id)
	_check("Forschungen erreichbar und mit Wirkung", wrong.is_empty(), wrong)

	# Jede Forschung einzeln: messbarer Unterschied
	var silent := []
	for id in GameData.techs:
		_reset()
		var before := _measure(ids, spot)
		eco._complete_research(me, String(id))
		var after := _measure(ids, spot)
		if before == after:
			silent.append(id)
	_check("Alle %d Forschungen wirken messbar" % GameData.techs.size(), silent.is_empty(), silent)

	# Tempel
	_reset()
	var node := {"id": 999001, "resource": "wood", "kind": "tree", "pos": spot + Vector3(12, 0, 0), "amount": 1000.0, "max_amount": 1000.0}
	var plain := _gathered(citizen, node, 1.0)
	var full: Dictionary = eco._queue_cost("epoch", me)
	var temple: int = world._create_building("temple", me, spot + Vector3(20, 0, 0), true)
	world._create_building("temple", me, spot + Vector3(20, 0, 14), true)
	world.entities[citizen]["pos"] = spot + Vector3(12, 0, 0)
	eco.support(1.1)
	_check("Tempel: Sammeln +10 %, zwei Tempel zaehlen einmal", is_equal_approx(_gathered(citizen, node, 1.0) / plain, 1.1), _gathered(citizen, node, 1.0) / plain)
	world.entities[citizen]["pos"] = spot + Vector3(90, 0, 0)
	eco.support(1.1)
	_check("Tempel: ausserhalb keine Wirkung", not bool(world.entities[citizen]["temple"]))
	var cheaper: Dictionary = eco._queue_cost("epoch", me)
	_check("Tempel: Epochenaufstieg 5 % billiger", int(cheaper["food"]) == int(round(int(full["food"]) * 0.95)), [full, cheaper])
	# Erstattung genau wie bezahlt, auch wenn der Tempel inzwischen weg ist
	# Das Lager endet bei 9999, darueber gibt es nichts zurueck
	for key in full:
		world.players[me][key] = eco.MOST
	var stock := int(world.players[me]["food"])
	var started_epoch: bool = eco._advance_epoch(me, center)
	for id in world.entities.keys():
		if world.entities[id]["type"] == "temple":
			world._remove_building_quietly(id)
	eco._cancel_queue(me, center, 0)
	_check("Epochenaufstieg: Erstattung gleich Zahlung", started_epoch and int(world.players[me]["food"]) == stock, [started_epoch, stock, world.players[me]["food"]])

	# Hospital
	world._create_building("hospital", me, spot + Vector3(-22, 0, 0), true)
	var knight: Dictionary = world.entities[ids["knight"]]
	var tank: Dictionary = world.entities[ids["panzer"]]
	for entity in [knight, tank]:
		entity["pos"] = spot + Vector3(-12, 0, 0)
		entity["hp"] = 100
	for k in 10:
		eco.support(1.0)
	_check("Hospital heilt Reiter, keine Panzer", int(knight["hp"]) == 100 + int(int(knight["max_hp"]) * 0.15) and int(tank["hp"]) == 100, [knight["hp"], tank["hp"]])
	knight["hp"] = int(knight["max_hp"]) - 1
	for k in 5:
		eco.support(1.0)
	_check("Hospital heilt nicht ueber das Hoechste", int(knight["hp"]) == int(knight["max_hp"]))

	# Universitaet
	var slow: float = eco._queue_duration("tech:hand_axe", me)
	world._create_building("university", me, spot + Vector3(0, 0, 26), true)
	_check("Universitaet: Forschung 15 % schneller", is_equal_approx(slow / eco._queue_duration("tech:hand_axe", me), 1.15))

	# Haeuser wachsen mit der Epoche, Einheiten zaehlen nach Groesse
	_reset()
	var keep := int(world.players[me]["epoch"])
	world.players[me]["epoch"] = 1
	eco._recalc_player(me)
	var empty := int(world.players[me]["pop_cap"])
	world._create_building("house", me, spot + Vector3(-30, 0, 20), true)
	var rooms := []
	for epoch in [1, 5, 6, 9, 10, 15]:
		world.players[me]["epoch"] = epoch
		eco._recalc_player(me)
		rooms.append(int(world.players[me]["pop_cap"]) - empty)
	_check("Haus: 5, ab Epoche 6 sieben, ab Epoche 10 zehn Plaetze", rooms == [5, 5, 7, 7, 10, 10], rooms)
	world.players[me]["epoch"] = keep
	eco._recalc_player(me)
	var used := int(world.players[me]["pop"])
	var big: int = world._create_unit("panzer", me, spot + Vector3(14, 0, 14))
	eco._recalc_player(me)
	_check("Panzer braucht drei Plaetze", int(world.players[me]["pop"]) - used == 3, int(world.players[me]["pop"]) - used)
	# Alter Spielstand: Bedarf nach heutigen Werten, auch bei Einheiten im Transporter
	var old_units := {1: {"kind": "unit", "type": "panzer", "pop": 2, "cargo": [{"type": "knight", "pop": 1}]}, 2: {"kind": "building", "type": "house", "pop": 0}}
	SaveGame._refresh_pop(old_units)
	_check("Alter Spielstand: Bevoelkerung neu gezaehlt", old_units[1]["pop"] == 3 and old_units[1]["cargo"][0]["pop"] == 2 and old_units[2]["pop"] == 0, old_units)
	world.entities.erase(big)
	world.entity_visuals[big]["root"].queue_free()
	world.entity_visuals.erase(big)

	# Abfolgen: Epochen steigen, jede militaerische Baustaette hat in jeder Epoche etwas anzubieten
	var steps := []
	for line in GameData.unit_lines:
		for index in range(1, line.size()):
			if int(GameData.units[line[index]]["epoch"]) <= int(GameData.units[line[index - 1]]["last_epoch"]):
				steps.append(line[index])
	_check("Abfolgen: Nachfolger erst nach dem Vorgaenger", steps.is_empty(), steps)
	var idle := []
	for type_id in ["barracks", "archery_range", "stable", "siege_factory", "factory", "dock", "naval_yard", "airport", "cyber_factory", "drone_station"]:
		var site: Dictionary = GameData.buildings[type_id]
		for epoch in range(int(site["epoch"]), int(site["last_epoch"] if site.get("last_epoch") != null else 15) + 1):
			if GameData.trains_units(type_id, 1, epoch).is_empty():
				idle.append([type_id, epoch])
	_check("Jede Baustaette bildet in jeder Epoche etwas aus", idle.is_empty(), idle)

	# Flugzeit: jedes Flugzeug kommt auf der normalen Karte (440) von Rand zu Rand und zurueck, mit Anflug und 5 s ueber dem Ziel
	var short := []
	var planes := 0
	for type_id in GameData.units:
		if float(GameData.units[type_id].get("flight_time", 0.0)) <= 0.0:
			continue
		planes += 1
		var plane := {"type": type_id, "owner": me, "speed": GameData.units[type_id]["speed"]}
		var cruise: float = world.flight_sys._cruise_speed(plane)
		var reach: float = (world.flight_sys._flight_time(plane) - 14.0) * cruise - world.APPROACH_LENGTH * 2.0 - world.flight_sys._turn_radius(plane) * 9.0
		if reach * 0.5 < 440.0:
			short.append([type_id, int(reach * 0.5)])
	_check("Alle 25 Flugzeuge schaffen die normale Karte hin und zurueck", planes == 25 and short.is_empty(), [planes, short])

	# Voelker: Besonderheit wirkt und steht im Tooltip
	var without := []
	for civ in GameData.civs:
		var trait_row: Dictionary = CivBonus.data.get(civ, {}).get("trait", {})
		world.players[me]["civ"] = String(civ)
		if trait_row.size() != 1 or eco.effect(me, String(trait_row.keys()[0])) <= 0.0 or not CivBonus.describe(String(civ)).contains(Loc.t("Besonderheit")):
			without.append(civ)
	_check("Zwoelf Voelker mit Besonderheit", GameData.civs.size() == 12 and without.is_empty(), without)
	world.players[me]["civ"] = "keins"
	print("T Tooltip Rom: ", CivBonus.describe("rome").replace("\n", " | "))

	# Alter Spielstand
	world.players[me]["techs"] = ["steam_engine", "televangelism", "hand_axe"]
	world.players[me]["effects"] = {"gather_gold": 0.15, "special": "x"}
	world.entities[center]["queue"] = ["tech:tarot", "citizen", "tech:wheel"]
	eco.adopt_old_techs()
	_check("Alter Spielstand: unbekannte Forschungen entfernt", world.players[me]["techs"] == ["steam_engine", "hand_axe"] and world.entities[center]["queue"] == ["citizen", "tech:wheel"] and not world.players[me]["effects"].has("special"), [world.players[me]["effects"], world.entities[center]["queue"]])

	# Alter Spielstand mit Helden (entfernt am 28.12.2026)
	var old := {1: {"kind": "unit", "type": "napoleon"}, 2: {"kind": "unit", "type": "club_man"},
		3: {"kind": "unit", "type": "transport_atomic", "cargo": [{"type": "isabella"}, {"type": "citizen"}]},
		4: {"kind": "building", "type": "town_center", "queue": ["gilgamesh", "citizen", "epoch", "tech:wheel"], "queue_time": 150.0}}
	SaveGame._drop_unknown_units(old)
	_check("Alter Spielstand: Helden entfernt, Rest bleibt", not old.has(1) and old.has(2) and old[3]["cargo"] == [{"type": "citizen"}] and old[4]["queue"] == ["citizen", "epoch", "tech:wheel"] and float(old[4]["queue_time"]) < 150.0, old)
	var offered: Array = GameData.units.keys().filter(func(t): return "town_center" in GameData.units[t].get("trained_at", []) and t not in ["citizen", "geologist"])
	_check("Zentrum bildet nur Buerger und Geologen aus", offered.is_empty(), offered)

	# Kosten: fruehe Einheiten ohne Eisen und Gold, alle Rohstoffe bekannt
	var odd := []
	for type_id in GameData.units:
		var cost: Dictionary = GameData.units[type_id]["cost"]
		if cost.is_empty() or int(GameData.units[type_id]["epoch"]) == 1 and (cost.has("iron") or cost.has("gold")):
			odd.append(type_id)
	_check("Einheiten der Vorgeschichte ohne Eisen und Gold", odd.is_empty(), odd)
	# Metall gibt es erst aus der Schmelze (Epoche 5); Betriebe duerfen weder Bretter noch Metall kosten
	odd = []
	for type_id in GameData.units:
		var unit: Dictionary = GameData.units[type_id]
		if unit["cost"].has("metal") and int(unit["epoch"]) < 5 or unit["cost"].has("iron") and int(unit["epoch"]) >= 5:
			odd.append(type_id)
	for type_id in GameData.buildings:
		var cost: Dictionary = GameData.buildings[type_id]["cost"]
		if cost.has("metal") and int(GameData.buildings[type_id]["epoch"]) < 10 or type_id in world.workshop_sys.TYPES and (cost.has("planks") or cost.has("metal")):
			odd.append(type_id)
	_check("Metall erst ab Epoche 5, Betriebe ohne Bretter und Metall", odd.is_empty(), odd)
	print("T Fehler gesamt ", bad)
	get_tree().quit(1 if bad > 0 else 0)


func _measure(ids: Dictionary, spot: Vector3) -> Array:
	var row := []
	for key in ids:
		row.append([world.entities[ids[key]]["max_hp"], world.entities[ids[key]]["attack"]])
	for resource in ["wood", "stone", "gold", "iron"]:
		row.append(_gathered(int(ids["citizen"]), {"id": 999001, "resource": resource, "kind": resource, "pos": spot, "amount": 1000.0}, 1.0))
	for kind in ["farm", "berries"]:
		row.append(_gathered(int(ids["citizen"]), {"id": 999001, "resource": "food", "kind": kind, "pos": spot, "amount": 1000.0}, 1.0))
	for key in ["carry", "build_speed", "temple_work", "temple_radius", "heal"]:
		row.append(eco.effect(me, key))
	row.append_array([eco._queue_duration("tech:hand_axe", me), eco._queue_cost("epoch", me)["food"], world.players[me]["pop_cap"], world._vision_of(world.entities[ids["center"]])])
	return row
