extends SceneTree
# Godot --path . --script tests/t_ground_fleet.gd -- --skirmish-test
# Screenshots unter user://ground_fleet oder im angegebenen Ausgabeordner.

var world: Node3D
var fps: Array[int] = []
var last_fps := 0
var failures := 0
var output := "user://ground_fleet"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	_run.call_deferred()

func _frame(center: Vector3, zoom: Vector3) -> void:
	world.camera_rig.position = center
	world.camera_base_position = zoom
	await process_frame
	var now := Time.get_ticks_msec()
	if now >= last_fps + 1000:
		last_fps = now
		fps.append(roundi(Engine.get_frames_per_second()))

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(output + "/" + name + ".png")
	if result != OK:
		failures += 1
		print("CAPTURE_ERROR ", result, " ", name)

func _check(name: String, ok: bool) -> void:
	print("CHECK ", "OK " if ok else "FAILED ", name)
	if not ok:
		failures += 1

func _right_click(point: Vector3) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	mouse.position = world.camera.unproject_position(point)
	mouse.pressed = true
	root.push_input(mouse, true)
	var release := mouse.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)

func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	root.get_node("Net").map_seed = 4711
	var main := scene.instantiate()
	root.add_child(main)
	var start := Time.get_ticks_msec()
	while main.get("world") == null or not main.get("world").get("setup_done"):
		await process_frame
		if Time.get_ticks_msec() - start > 50000:
			print("SETUP_TIMEOUT")
			quit(2)
			return
	world = main.get("world")
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	root.move_to_center()
	await process_frame
	for player in world.players.values():
		player["ai"] = false
		player["epoch"] = 11
	world.start_delay = 0.0
	world.fog_enabled = false
	world.fog.visible = false
	var me := int(world.local_id)
	var enemy: int = world._sorted_player_ids().filter(func(pid): return int(pid) != me)[0]
	var center: Vector3 = world._player_spawn(0)
	center.x += 47.0 if center.x < 0.0 else -47.0
	center.z -= 37.0
	var nearby := center
	for x in [0, -16, 16, -32, 32, -48, 48]:
		var sample := nearby + Vector3(x, 0, 0)
		if world._terrain_height(sample.x - 15.0, sample.z) > 0.3 and world._terrain_height(sample.x + 15.0, sample.z) > 0.3:
			center = sample
			break
	var renderer := RenderingServer.get_video_adapter_name()
	print("WINDOW_READY ", root.size, " GPU ", renderer)
	var zoom := Vector3(0, 22, 21)
	print("CENTER ", center)
	for z in range(-120, 120, 18):
		var open := true
		for x in range(-16, 17, 2):
			for dz in range(-10, 11, 2):
				var point := Vector3(center.x+x, 0, z+dz)
				if world._terrain_height(point.x, point.z) < 0.6 or not world.navigation.is_walkable(point):
					open = false
		if open:
			center.z = z
			break
	print("FIELD ", center)
	var houses := []
	for dz in [-6, 6]:
		houses.append(world._create_building("house", me, center+Vector3(0, 0, dz), true))
	var squad := []
	for i in 8:
		squad.append(world._create_unit("marine", me, center+Vector3(-10-i%2*2, 0,(i-3.5)*1.8)))
	world._apply_move(me, squad, center+Vector3(10, 0, 0))
	await _frame(center, zoom)
	await create_timer(2.0).timeout
	await _shot("00-Engstelle")
	await create_timer(5.5).timeout
	_check("Engstelle", squad.all(func(i):return world.entities[i].pos.x > center.x+4))
	for id in squad:
		world.entity_visuals[id].root.queue_free()
		world.entity_visuals.erase(id)
		world.entities.erase(id)
	world._collect_dead(houses, false)
	var army := []
	for kind in ["panzer", "marine", "marine", "artillery"]:
		army.append(world._create_unit(kind, me, center+Vector3(-12, 0, army.size()*3-4)))
	world._apply_move(me, army, center+Vector3(10, 0, 0))
	_check("Reihen", world.entities[army[0]].target.x > world.entities[army[1]].target.x and world.entities[army[1]].target.x > world.entities[army[3]].target.x)
	await _frame(center, zoom)
	await create_timer(2.6).timeout
	await _shot("01-Marsch")
	_check("Gelaende", army.all(func(i):return world.entities[i].terrain_factor > 0.0 and world.entities[i].terrain_factor <= 1.0))
	_check("Marschtempo", army.all(func(i):return world.entities[i].march.pace == world.entities[army[3]].speed))
	world._collect_dead(army, false)
	for type_id in ["sherman", "m1", "leopard", "laser_tank", "heavy_laser_tank"]:
		var other: int = world._create_unit(type_id, me, center)
		_check(type_id, world.entity_visuals[other].visual.has_meta("turret"))
		world._collect_dead([other], false)
	var tank: int = world._create_unit("panzer", me, center)
	var gun: int = world._create_unit("artillery", me, center+Vector3(-5, 0, 3))
	var dummy: int = world._create_unit("marine", enemy, center+Vector3(8, 0, 0))
	world.entities[dummy].attack = 0
	world.entities[dummy].hp = 3000
	world.entities[tank].hp = 95
	world.entities[tank].attack_cd = 4.0
	world._apply_attack(me, [tank, gun], dummy)
	await _frame(center+Vector3(2, 0, 0), Vector3(0, 12, 14))
	await create_timer(0.65).timeout
	await _shot("02-Geschuetz")
	_check("Granate unterwegs", world.flying_shots > 0 and world.entities[dummy].hp == 3000)
	var entry: Dictionary = world.entity_visuals[tank]
	var turret: Node3D = entry.visual.get_meta("turret", null) if entry.visual.has_meta("turret") else null
	_check("Turm", turret != null and absf(turret.rotation.y) > 0.6)
	_check("Feuer", entry.has("fire") and entry.fire.emitting)
	await create_timer(1.07).timeout
	await _shot("03-Treffer")
	_check("Artillerieschaden", world.entities[dummy].hp < 3000)
	world._collect_dead([tank, gun, dummy], false)
	var ocean := Vector3(world.COAST_END+13, -1.6, -80)
	var sub: int = world._create_unit("u_boat", me, ocean)
	var vessel: int = world._create_unit("transport_atomic", enemy, ocean+Vector3(12, 0, 0))
	_check("Verborgen", world._is_hidden_from(enemy, world.entities[sub]))
	var hull_hp: int = world.entities[vessel].hp
	world._apply_attack(me, [sub], vessel)
	await _frame(ocean+Vector3(6, 0, 0), zoom)
	await create_timer(0.92).timeout
	await _shot("04-Torpedo")
	_check("Torpedo unterwegs", world.flying_shots > 0 and world.entities[vessel].hp == hull_hp)
	await create_timer(1.23).timeout
	await _shot("05-Wasser")
	_check("Schiffstreffer", world.entities[vessel].hp < hull_hp)
	var hunter: int = world._create_unit("frigate_world_war", enemy, ocean+Vector3(0, 0, 20))
	_check("Sonar", world._can_attack_target(world.entities[hunter], world.entities[sub]))
	world._collect_dead([hunter], false)
	_check("Sonarverlust", world._is_hidden_from(enemy, world.entities[sub]))
	var wreck: Node3D = world.entity_visuals[vessel].root
	world._collect_dead([vessel])
	await create_timer(1.8).timeout
	_check("Schlagseite", is_instance_valid(wreck) and absf(wreck.rotation.z) > 0.3)
	await _shot("06-Untergang")
	world._collect_dead([sub], false)
	var convoy := []
	for kind in ["transport_atomic", "frigate_world_war"]:
		convoy.append(world._create_unit(kind, me, ocean+Vector3(0, 0, convoy.size()*24)))
	world._apply_move(me, convoy, ocean+Vector3(0, 0, 49))
	await _frame(ocean+Vector3(0, 0, 30), Vector3(0, 46, 36))
	await create_timer(2).timeout
	var slow: float = world.entities[convoy[0]].speed_now
	await create_timer(3).timeout
	_check("Beschleunigung", slow > 0 and world.entities[convoy[0]].speed_now > slow)
	await _shot("07-Flotte")
	world.selected = [convoy[1]]
	_right_click(world.entities[convoy[0]].pos)
	await process_frame
	_check("Rechtsklick", world.entities[convoy[1]].state == "guard")
	world.selected = []
	await create_timer(3).timeout
	_check("Geleit", world.entities[convoy[1]].state == "guard")
	await _shot("08-Geleit")
	await create_timer(2.2).timeout
	_check("Bremsweg", world.entities[convoy[0]].speed_now < slow)
	_check("Wrack entfernt", not is_instance_valid(wreck))
	world._collect_dead(convoy, false)
	var shore := Vector3(world.COAST_END, 0, 55)
	while shore.x > 0 and world._terrain_height(shore.x, shore.z) < 0:
		shore.x -= 1
	var boat: int = world._create_unit("transport_atomic", me, shore+Vector3(12, 0, 0))
	var second: int = world._create_unit("transport_atomic", me, shore+Vector3(14, 0, 24))
	var extra := []
	for i in 3:
		extra.append(world._create_unit("marine", me, shore+Vector3(-3, 0, 22+i)))
	var men := []
	for i in 5:
		men.append(world._create_unit("marine", me, shore+Vector3(-2, 0, i)))
	await _frame(shore, Vector3(0, 33, 30))
	world._apply_board(me, men, boat)
	world._apply_board(me, extra, second)
	await create_timer(1.3).timeout
	_check("Einstieg", world.entities[boat].get("cargo", []).size() == 5)
	_check("Zweiter Einstieg", world.entities[second].get("cargo", []).size() == 3)
	men.append_array(extra)
	var beach := shore+Vector3(-3, 0, 18)
	world._apply_unload(me, [boat, second], beach)
	_check("Separate Anfahrt", world.entities[boat].target.distance_to(world.entities[second].target) > 6)
	await _frame(beach+Vector3(11, 0, 0), Vector3(0, 55, 47))
	for i in 30:
		await create_timer(0.5).timeout
		if world.entities[boat].get("cargo", []).is_empty() and world.entities[second].get("cargo", []).is_empty():
			break
	print("BEACH ", beach, " boat ", world.entities[boat].pos, " goal ", world.entities[boat].target)
	_check("Landung", men.all(func(i):return world.entities.has(i) and world.navigation.is_walkable(world.entities[i].pos)))
	world._apply_move(me, men, beach-Vector3(10, 0, 0))
	await create_timer(0.25).timeout
	await _shot("09-Landung")
	_check("Marsch nach Landung", men.all(func(i):return world.entities[i].state == "move"))
	await create_timer(1.0).timeout
	print("FINAL fps_samples = ", fps, " elapsed = ", (Time.get_ticks_msec() - start) / 1000.0, " failures = ", failures)
	await create_timer(0.7).timeout
	main.queue_free()
	await process_frame
	await process_frame
	root.get_node("QuitGuard").shutdown(1 if failures > 0 else 0)
