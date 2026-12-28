extends Node
# Leistungsmessung: grosse Flotten, grosse Heere, beides zusammen.

var main: Node
var world: Node


func _ready() -> void:
	if get_tree().root.has_meta("fleet"):
		queue_free()
		return
	get_tree().root.set_meta("fleet", true)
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


func _count(role_naval: bool) -> int:
	var n := 0
	for id in world.entities:
		var e: Dictionary = world.entities[id]
		if e.get("kind") == "unit" and (e.get("role") == "naval") == role_naval:
			n += 1
	return n


func _measure(label: String, seconds: float) -> void:
	await get_tree().create_timer(1.5).timeout
	if "prof" in world:
		world.prof.clear()
	var times: Array = []
	var last := Time.get_ticks_usec()
	var start := last
	while last - start < int(seconds * 1000000.0):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var total := 0.0
	for t in times:
		total += t
	print("T %-30s fps=%5.1f  schlecht=%6.1fms  land=%4d schiffe=%4d  zeichn=%d" % [label, 1000.0 * times.size() / total,
		times[int(times.size() * 0.95)], _count(false), _count(true),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	if "prof" in world:
		var parts: Array = world.prof.keys()
		parts.sort_custom(func(a, b): return world.prof[a] > world.prof[b])
		var line := "T    je Bild:"
		for name in parts.slice(0, 8):
			line += " %s %.1f;" % [name, world.prof[name] / 1000.0 / times.size()]
		print(line)


func _camera(point: Vector3, height: float) -> void:
	world.camera_rig.position = point
	world.camera_base_position = Vector3(0.0, height, height * 0.92)


func _sea(index: int, total: int, extra: float) -> Vector3:
	var angle := TAU * float(index) / float(total) + 0.2
	var radius: float = world.COAST_END + extra
	var point := Vector3(cos(angle), 0.0, sin(angle))
	# Auf die quadratische Kueste hochrechnen
	point *= radius / maxf(absf(point.x), absf(point.z))
	return point


func _fleet(per_player: int) -> void:
	var names: Array = GameData.units.keys().filter(func(u): return String(GameData.units[u].get("role", "")) == "naval" and int(GameData.units[u].get("epoch", 1)) in [10, 11] and not String(u).contains("fishing") and not String(u).contains("transport"))
	var index := 0
	for pid in world.players.keys():
		var base := _sea(index, world.players.size(), 18.0)
		var side := Vector3(-base.z, 0.0, base.x).normalized()
		for i in per_player:
			var spot := base + side * ((i % 6) * 7.0 - 18.0) + base.normalized() * ((i / 6) * 6.0)
			world._create_unit(names[i % names.size()], pid, spot)
		index += 1


func _army(per_player: int) -> void:
	var names: Array = GameData.units.keys().filter(func(u): return int(GameData.units[u].get("epoch", 1)) == 10 and String(GameData.units[u].get("role", "")) not in ["citizen", "naval", "air"])
	var index := 0
	for pid in world.players.keys():
		var base: Vector3 = world._player_spawn(index)
		for i in per_player:
			var spot := base + Vector3((i % 8) * 2.2 - 9.0, 0.0, (i / 8) * 2.2 + 6.0)
			spot.y = world._terrain_height(spot.x, spot.z)
			world._create_unit(names[i % names.size()], pid, spot)
		index += 1


func _march(naval: bool, target: Vector3) -> void:
	for pid in world.players.keys():
		var ids: Array = []
		for id in world.entities:
			var e: Dictionary = world.entities[id]
			if int(e.get("owner", -1)) == pid and e.get("kind") == "unit" and e.get("role") != "citizen" and (e.get("role") == "naval") == naval:
				ids.append(id)
		var before := Time.get_ticks_msec()
		world._apply_attack_move(pid, ids, target)
		print("T    Befehl an %d: %d ms" % [ids.size(), Time.get_ticks_msec() - before])
		await _frames(2)


func _fresh() -> void:
	Net.start_skirmish("Test", "germany", 0, 7, "normal")
	await _frames(3)
	world = main.world
	while not world.setup_done:
		await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for pid in world.players.keys():
		world.players[pid]["epoch"] = 11
		world.players[pid]["ai"] = false
	world.fog_enabled = true


func _run() -> void:
	seed(5)
	world = main.world
	while not world.setup_done:
		await get_tree().process_frame
	await _fresh()
	if OS.has_environment("CUT"):
		_army(130)
		_camera(world._player_spawn(0), 60.0)
		await get_tree().create_timer(3.0).timeout
		await _measure("alles", 5.0)
		var sun: Array = world.find_children("*", "DirectionalLight3D", true, false)
		for light in sun:
			light.shadow_enabled = false
		await _measure("- Schatten", 5.0)
		for light in sun:
			light.shadow_enabled = true
		var meshes: Array = []
		for id in world.entity_visuals:
			if world.entities[id]["kind"] == "unit":
				meshes.append_array(world.entity_visuals[id]["root"].find_children("*", "GeometryInstance3D", true, false))
		for mesh in meshes:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await _measure("- Schatten nur der Einheiten", 5.0)
		var players: Array = []
		for id in world.entity_visuals:
			players.append_array(world.entity_visuals[id]["root"].find_children("*", "AnimationPlayer", true, false))
		for a in players:
			a.active = false
		await _measure("- und Animationen", 5.0)
		world.set_process(false)
		await _measure("- und Spielschleife", 5.0)
		world.visual_root.visible = false
		await _measure("- und alle Figuren unsichtbar", 5.0)
		print("T ENDE")
		QuitGuard.shutdown()
		return
	var home := _sea(0, 8, 18.0)
	for step in [12, 12, 14]:
		_fleet(step)
		_camera(home, 60.0)
		await _measure("Flotten liegen", 5.0)
	await _march(true, _sea(2, 8, 20.0))
	_camera(home, 60.0)
	await _measure("Flotten fahren", 6.0)
	await get_tree().create_timer(15.0).timeout
	_camera(_sea(2, 8, 20.0), 70.0)
	await _measure("Seeschlacht", 8.0)
	await _fresh()
	home = world._player_spawn(0)
	_army(75)
	_camera(home, 60.0)
	await _measure("Heere 600 stehen", 5.0)
	await _march(false, Vector3.ZERO)
	await _measure("Heere 600 marschieren", 6.0)
	_army(55)
	await _measure("Heere ~1050", 5.0)
	await _march(false, Vector3.ZERO)
	await _measure("Heere ~1050 marschieren", 6.0)
	await get_tree().create_timer(12.0).timeout
	_camera(Vector3.ZERO, 70.0)
	await _measure("Landschlacht Mitte", 8.0)
	await _fresh()
	_army(50)
	_fleet(20)
	_camera(world._player_spawn(0), 60.0)
	await _march(false, Vector3.ZERO)
	await _march(true, _sea(2, 8, 20.0))
	await _measure("400 Land + 160 Schiffe", 8.0)
	print("T ENDE")
	QuitGuard.shutdown()
