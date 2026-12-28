extends Node

var world: Node
var missing := {}
var offered_units := {}
var offered_buildings := {}


func _ready() -> void:
	world = get_parent()
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _clear() -> void:
	var dead: Array = []
	for id in world.entities.keys():
		world.entities[id]["hp"] = 0
		dead.append(id)
	world._collect_dead(dead, false)


func _check_visual(id: int, label: String) -> void:
	var entry: Dictionary = world.entity_visuals.get(id, {})
	if entry.is_empty():
		missing[label] = "kein Bild"
		return
	var visual: Node = entry.get("visual")
	var path := String(visual.get_script().resource_path)
	if path.ends_with("model_visual.gd"):
		if visual.get("model_root") == null:
			missing[label] = "Modell nicht geladen"
	else:
		missing[label] = "Ersatzfigur (" + path.get_file() + ")"


func _run() -> void:
	await _frames(20)
	var pid: int = world.local_id
	print("T pid ", pid, " buildings ", GameData.buildings.size(), " units ", GameData.units.size())
	for epoch in range(1, 16):
		_clear()
		await _frames(2)
		for other in world.players.keys():
			world.players[other]["epoch"] = epoch
			for key in ["food", "wood", "gold", "stone", "iron"]:
				world.players[other][key] = 999999
			world.players[other]["pop_cap"] = 5000
		var column := 0
		var built := 0
		var spawned := 0
		var types: Array = GameData.buildings.keys()
		for type_id in types:
			var def: Dictionary = GameData.buildings[type_id]
			if int(def.get("epoch", 1)) > epoch or epoch > int(def.get("last_epoch", 15)):
				continue
			var point := Vector3(-150.0 + float(column % 10) * 32.0, 0.0, -120.0 + float(column / 10) * 36.0)
			column += 1
			var id: int = world._create_building(type_id, pid, point, true)
			if id == 0:
				missing["B " + type_id] = "nicht erzeugt"
				continue
			built += 1
			offered_buildings[type_id] = true
			_check_visual(id, "B %s E%d" % [type_id, epoch])
			var list: Array = GameData.trains_units(type_id, 1, epoch)
			for unit_type in list:
				offered_units[unit_type] = true
				if int(GameData.units[unit_type].get("epoch", 1)) > epoch:
					missing["U " + unit_type] = "zu frueh in E%d" % epoch
				var before: int = world.next_entity_id
				world._spawn_from(world.entities[id], unit_type)
				if world.next_entity_id == before:
					missing["U %s @%s" % [unit_type, type_id]] = "nicht erschienen E%d" % epoch
					continue
				spawned += 1
				_check_visual(before, "U " + unit_type)
				var target: String = world._upgrade_target(unit_type, pid)
				if target != "" and not GameData.units.has(target):
					missing["U " + unit_type] = "Aufwertung unbekannt " + target
				if target != "":
					missing["U " + unit_type + " alt"] = "angeboten trotz Nachfolger %s in E%d" % [target, epoch]
		# Befehle an alle: quer ueber die Karte ziehen
		for entity in world.entities.values():
			if entity.get("kind") == "unit":
				entity["state"] = "move"
				entity["target"] = entity["pos"] + Vector3(12.0, 0.0, 9.0)
		await _frames(90)
		print("T E", epoch, " Gebaeude ", built, " Einheiten ", spawned, " Eintraege ", world.entities.size())
	for key in missing.keys():
		print("T FEHLT ", key, ": ", missing[key])
	var never: Array = []
	for unit_type in GameData.units.keys():
		if not offered_units.has(unit_type) and not unit_type in world.HEROES:
			never.append("%s(%s,E%s)" % [unit_type, str(GameData.units[unit_type].get("trained_at", [])), str(GameData.units[unit_type].get("epoch", "?"))])
	print("T NIE ANGEBOTEN ", never)
	var heroes_never: Array = world.HEROES.filter(func(i): return GameData.units.has(i) and not offered_units.has(i))
	print("T HELDEN NIE ", heroes_never)
	print("T UNGENUTZT Gebaeude ", GameData.buildings.keys().filter(func(i): return not offered_buildings.has(i)))
	print("T ENDE")
	get_tree().quit()
