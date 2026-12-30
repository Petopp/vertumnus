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
		world.players[pid][key] = 5000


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
	if OS.get_environment("EE_TEIL") == "neu":
		await _news()
		print("T Fehler gesamt ", bad)
		QuitGuard.shutdown()
		return
	if OS.get_environment("EE_TEIL") == "frueh":
		await _early()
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


func _shoot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("SHOTDIR"), name])


func _early() -> void:
	"""EE_TEIL=frueh: Felsen mit Schatten, Grube der ersten Epoche, Hof mit Arbeitern, Traeger beim Abladen, volle Titelleiste."""
	Net.start_epoch = 2
	await _new_game("continental", 21, 1)
	var me: int = world.local_id
	_rich(me)
	var home: Vector3 = world._player_spawn(0)
	var geo = world.geology_sys
	var rocks: Array = world.nodes.values().filter(func(n): return n["kind"] == "stone")
	rocks.sort_custom(func(a, b): return a["pos"].distance_to(home) < b["pos"].distance_to(home))
	for i in 3:
		world._create_unit("citizen", me, world.navigation.walkable_goal(rocks[i * 3]["pos"] + Vector3(3, 0, 3)))
	for i in 3:
		world.camera_rig.position = rocks[i * 3]["pos"]
		world.camera_base_position = Vector3(0, 15, 13)
		await _seconds(1.5)
		_shoot("fels_%d" % i)
	var pit := _place("pit", me, geo.deposits[geo.nearest(home, 60.0)]["pos"], 0.0)
	var farm := _place("farm", me, home, 14.0)
	for shop in [[pit, 4], [farm, 5]]:
		var people: Array = []
		for i in shop[1]:
			people.append(world._create_unit("citizen", me, world.navigation.walkable_goal(world.entities[shop[0]]["pos"] + Vector3(4 + i, 0, 5))))
		world._apply_gather(me, people, int(world.entities[shop[0]]["farm_node"]))
	world.camera_rig.position = world.entities[pit]["pos"]
	world.camera_base_position = Vector3(0, 13, 11)
	await _seconds(9.0)
	world.selected.assign([pit])
	await _seconds(0.6)
	_shoot("grube_1")
	world.camera_rig.position = world.entities[farm]["pos"]
	world.selected.assign([farm])
	await _seconds(1.0)
	_shoot("hof")
	await _unloading("korb")
	world.players[me]["epoch"] = 7
	await _seconds(8.0)
	await _unloading("karren")
	world.players[me]["epoch"] = 13
	world.selected.assign([_center(me)])
	await _seconds(1.5)
	_shoot("leiste")
	var bar: Control = world.goods_lines.get_parent().get_parent().get_parent()
	print("T     Leiste: ", bar.size, " ", bar.get_combined_minimum_size(), " ", get_viewport().get_visible_rect().size, " Reihen ", world.goods_lines.get_children().map(func(l): return l.get_combined_minimum_size()), " Knopf ", world.hud_options_button.get_combined_minimum_size())
	_check("Bilder", true)


func _unloading(name: String) -> void:
	var waited := 0.0
	while waited < 40.0 and not world.carrier_view.carriers.any(func(c): return float(c["pause"]) > 1.5 and not c["loaded"]):
		await _frames(1)
		waited += get_process_delta_time()
	for carrier in world.carrier_view.carriers:
		if float(carrier["pause"]) > 1.0 and not carrier["loaded"]:
			world.camera_rig.position = carrier["pos"]
			world.camera_base_position = Vector3(0, 8, 7)
			for shot in 4:
				_shoot("%s_%d" % [name, shot])
				await _seconds(0.45)
			return


func _news() -> void:
	"""EE_TEIL=neu: Steinmetz in vier Zeitstufen, Nachpflanzen an und aus, roter Preis im Hinweis und am Bauplan."""
	Net.start_epoch = 4
	await _new_game("continental", 21, 1)
	var me: int = world.local_id
	_rich(me)
	var home: Vector3 = world._player_spawn(0)
	var hut := _place("stonecutter", me, home, 14.0)
	var camp := _place("lumber_camp", me, home, 14.0)
	for shop in [hut, camp]:
		var people: Array = []
		for i in 3:
			people.append(world._create_unit("citizen", me, world.navigation.walkable_goal(world.entities[shop]["pos"] + Vector3(4 + i, 0, 5))))
		world._apply_gather(me, people, int(world.entities[shop]["farm_node"]))
	world.camera_base_position = Vector3(0, 13, 11)
	world.camera_rig.position = world.entities[hut]["pos"]
	await _seconds(3.0)
	_shoot("steinmetz_4")
	world.selected.assign([hut])
	world.camera_base_position = Vector3(0, 30, 24)
	await _seconds(1.0)
	_shoot("steinmetz_umkreis")
	world.selected.assign([camp])
	world.camera_rig.position = world.entities[camp]["pos"]
	await _seconds(1.0)
	_shoot("pflanzen_an")
	for id in world._nodes_near(world.entities[camp]["pos"].x, world.entities[camp]["pos"].z, 23.0):
		if world.nodes[id]["kind"] == "wood" and not world.nodes[id].has("farm"):
			world._remove_node(id)
	world.fog_enabled = false
	world.fog.visible = false
	world._update_prop_visibility()
	world.camera_rig.position = world.entities[camp]["pos"]
	await _seconds(0.3)
	var fresh: int = world.next_node_id
	world.workshop_sys._plant(world.entities[camp])
	if world.nodes.has(fresh):
		world.camera_rig.position = world.nodes[fresh]["pos"]
		world.camera_base_position = Vector3(0, 9, 8)
		await _seconds(1.0)
		_shoot("setzling")
	world.workshop_sys.toggle(me, camp)
	await _seconds(0.5)
	_shoot("pflanzen_aus")
	world.players[me]["stone"] = 10
	world.selected.assign([world.workshop_sys.workers_of(hut)[0]])
	world._open_build()
	await _seconds(0.6)
	for child in world.buttons_box.get_children():
		if child is Button and child.tooltip_text.begins_with(GameData.building_name("temple")):
			var spot: Vector2 = child.get_global_transform_with_canvas() * (child.size * 0.5)
			get_window().grab_focus()
			get_viewport().warp_mouse(spot + Vector2(0, -60))
			await _seconds(0.2)
			get_viewport().warp_mouse(spot)
			for x in [-3, 0]:
				var event := InputEventMouseMotion.new()
				event.position = spot + Vector2(x, 0)
				event.global_position = event.position
				event.relative = Vector2(3, 0)
				get_viewport().push_input(event, true)
				await _frames(2)
	await _seconds(1.0)
	_shoot("preis_rot")
	world._on_build_selected("temple")
	get_viewport().warp_mouse(get_viewport().get_visible_rect().size * 0.5)
	await _seconds(0.4)
	_shoot("bauplan_rot")
	world._cancel_menu()
	for epoch in [6, 10, 14]:
		world.players[me]["epoch"] = epoch
		var other := _place("stonecutter", me, home, 20.0)
		world.camera_rig.position = world.entities[other]["pos"]
		world.camera_base_position = Vector3(0, 11, 9)
		await _seconds(1.5)
		_shoot("steinmetz_%d" % epoch)
	_check("Bilder", true)
