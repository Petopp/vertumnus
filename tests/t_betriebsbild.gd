extends Node
# Bilder aller Betriebe bei der Arbeit, zwei Aufnahmen kurz nacheinander (Bewegung sichtbar).

const SaveGame := preload("res://scripts/game/save_game.gd")

var main: Node
var world: Node
var bad := 0
var made: Array = []


func _ready() -> void:
	if get_tree().root.has_meta("betriebsbild"):
		queue_free()
		return
	get_tree().root.set_meta("betriebsbild", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seconds(seconds: float) -> void:
	var done := 0.0
	while done < seconds:
		await get_tree().process_frame
		done += get_process_delta_time()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _await_world(old: Node) -> void:
	var waited := 0
	while (main.world == null or main.world == old or not main.world.setup_done) and waited < 6000:
		await get_tree().process_frame
		waited += 1
	world = main.world


func _new_game(map: String, seed_value: int, foes: int) -> void:
	Net.map_type = map
	Net.map_seed = seed_value
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, foes, "normal")
	await _await_world(old)
	for pid in world.players.keys():
		world.players[pid]["ai"] = false


func _rich(pid: int) -> void:
	for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
		world.players[pid][key] = 50000


func _center(pid: int) -> int:
	for id in world.entities:
		if int(world.entities[id].get("owner", -1)) == pid and world.entities[id]["type"] in ["settlement", "town_center", "capitol"]:
			return id
	return 0


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	if OS.get_environment("EE_TEIL") == "oel":
		await _oil()
		print("T Fehler gesamt ", bad)
		QuitGuard.shutdown()
		return
	Net.start_epoch = 5
	await _new_game("mountains", 21, 1)
	var me: int = world.local_id
	_rich(me)
	var home: Vector3 = world._player_spawn(0)
	var geo = world.geology_sys
	var shops := {}
	for type_id in ["lumber_camp", "sawmill", "charcoal_kiln", "smelter"]:
		shops[type_id] = _place(type_id, me, home, 14.0)
	shops["pit"] = _place("pit", me, geo.deposits[geo.nearest(home, 60.0)]["pos"], 0.0)
	for ring in range(10, 100, 3):
		for step in 24:
			var at: Vector3 = home + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 24.0) * ring
			at.y = world._terrain_height(at.x, at.z)
			if not shops.has("mine") and world._placement_problem("mine", at, 0.0, me) == "" and world.navigation.land_region(at) == world.navigation.land_region(home):
				shops["mine"] = world._create_building("mine", me, at, true, world._natural_yaw("mine", at))
	for type_id in shops:
		var spot: Vector3 = world.entities[shops[type_id]]["pos"]
		var people: Array = []
		for i in world.workshop_sys.TYPES[type_id]["workers"]:
			people.append(world._create_unit("citizen", me, world.navigation.walkable_goal(spot + Vector3(4 + i, 0, 5))))
		world._apply_gather(me, people, int(world.entities[shops[type_id]]["farm_node"]))
	var scout: int = world._create_unit("geologist", me, world.navigation.walkable_goal(home + Vector3(0, 0, 9)))
	shops["geologist"] = scout
	await _seconds(9.0)
	var folder := OS.get_environment("SHOTDIR")
	for type_id in shops:
		world.camera_rig.position = world.entities[shops[type_id]]["pos"]
		world.camera_base_position = Vector3(0, 13, 11) if type_id != "geologist" else Vector3(0, 7, 6)
		if type_id == "geologist":
			world.geology_sys._begin(world.entities[scout], false)
		await _seconds(1.2)
		for shot in 2:
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [folder, type_id, shot + 1])
			await _seconds(0.7)
		_check("Bild " + type_id, true)
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()


func _place(type_id: String, me: int, near: Vector3, from: float) -> int:
	for ring in 14:
		for step in 16:
			var spot := near + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 16.0) * (from + ring * 2.0)
			spot.y = world._terrain_height(spot.x, spot.z)
			if world._placement_problem(type_id, spot, 0.0, me) == "" and world.navigation.land_region(spot) == world.navigation.land_region(world._player_spawn(0)):
				return world._create_building(type_id, me, spot, true)
	return 0


func _oil() -> void:
	"""EE_TEIL=oel: die Betriebe ab Waffenschmiede, Bohrinsel, Suchschiff und Tanker."""
	Net.start_epoch = 10
	await _new_game("small_islands", 77, 1)
	var me: int = world.local_id
	_rich(me)
	var home: Vector3 = world._player_spawn(0)
	var geo = world.geology_sys
	var shown := {}
	for type_id in ["armory", "brickworks", "refinery"]:
		shown[type_id] = _place(type_id, me, home, 13.0)
	var well: Vector3 = geo.deposits[geo.nearest(home, 500.0, ["oil"])]["pos"]
	shown["oil_pump"] = world._create_building("oil_pump", me, well, true)
	for type_id in shown:
		var spot: Vector3 = world.entities[shown[type_id]]["pos"]
		var people: Array = []
		for i in world.workshop_sys.TYPES[type_id]["workers"]:
			people.append(world._create_unit("citizen", me, world.navigation.walkable_goal(spot + Vector3(4 + i, 0, 5))))
		world._apply_gather(me, people, int(world.entities[shown[type_id]]["farm_node"]))
	shown["warehouse"] = _place("warehouse", me, world.entities[shown["refinery"]]["pos"], 9.0)
	var sea: Vector3 = geo.deposits[geo.nearest(home, 500.0, ["oil"], true)]["pos"]
	shown["oil_rig"] = world._create_building("oil_rig", me, sea, true)
	world.entities[shown["oil_rig"]]["store"] = 190.0
	shown["oil_tanker"] = world._create_unit("oil_tanker", me, world.navigation.launch_water(sea + Vector3(20, 0, 0), 9.0))
	shown["survey_ship"] = world._create_unit("survey_ship", me, world.navigation.launch_water(sea + Vector3(-20, 0, 12), 9.0))
	await _seconds(24.0)
	var folder := OS.get_environment("SHOTDIR")
	for type_id in shown:
		var ship: bool = type_id in ["oil_rig", "oil_tanker", "survey_ship"]
		world.camera_rig.position = world.entities[shown[type_id]]["pos"]
		world.camera_base_position = Vector3(0, 24, 22) if ship else Vector3(0, 13, 11)
		world.selected = [shown[type_id]]
		await _seconds(1.2)
		for shot in 2:
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [folder, type_id, shot + 1])
			await _seconds(0.7)
		_check("Bild " + type_id, true)
