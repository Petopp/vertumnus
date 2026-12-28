extends Node
# Leistungsmessung: Ladezeit, Bildrate, Wegsuche, Nebel bei 8 Spielern.

var main: Node
var world: Node


func _ready() -> void:
	if get_tree().root.has_meta("perf"):
		queue_free()
		return
	get_tree().root.set_meta("perf", true)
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


func _measure(label: String, seconds: float) -> void:
	await get_tree().create_timer(1.0).timeout
	var times: Array = []
	var script_ms := 0.0
	if "prof" in world:
		world.prof.clear()
	var last := Time.get_ticks_usec()
	var start := last
	while last - start < int(seconds * 1000000.0):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		script_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	times.sort()
	if "prof" in world:
		var parts: Array = world.prof.keys()
		parts.sort_custom(func(a, b): return world.prof[a] > world.prof[b])
		var line := "T   Anteile je Bild:"
		for name in parts.slice(0, 7):
			line += " %s %.0fms;" % [name, world.prof[name] / 1000.0 / times.size()]
		print(line)
	var total := 0.0
	for t in times:
		total += t
	var units := 0
	for id in world.entities:
		if world.entities[id].get("kind") == "unit":
			units += 1
	print("T %-26s fps=%5.1f  schlechteste1%%=%6.1fms  max=%6.1fms  skript=%5.1fms  einheiten=%d zeichnungen=%d dreiecke=%.2fM ram=%dMB vram=%dMB" % [
		label, 1000.0 * times.size() / total, times[int(times.size() * 0.99)], times[-1], script_ms / times.size(), units,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0,
		int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])


func _camera(point: Vector3, height: float) -> void:
	world.camera_rig.position = point
	world.camera_base_position = Vector3(0.0, height, height * 0.92)


func _armies(per_player: int) -> void:
	var names: Array = GameData.units.keys().filter(func(u): return int(GameData.units[u].get("epoch", 1)) == 10 and String(GameData.units[u].get("role", "")) not in ["citizen", "naval", "air"])
	var index := 0
	for pid in world.players.keys():
		var base: Vector3 = world._player_spawn(index)
		for i in per_player:
			var spot := base + Vector3((i % 8) * 2.2 - 9.0, 0.0, (i / 8) * 2.2 + 6.0)
			spot.y = world._terrain_height(spot.x, spot.z)
			world._create_unit(names[i % names.size()], pid, spot)
		index += 1


func _run() -> void:
	seed(5)
	await _frames(10)
	Net.map_type = OS.get_environment("PERF_MAP") if OS.has_environment("PERF_MAP") else "continental"
	var before := Time.get_ticks_msec()
	Net.start_skirmish("Test", "germany", 0, 7, "normal")
	world = main.world
	var built := Time.get_ticks_msec() - before
	await _frames(3)
	print("T Karte %s Groesse %d: Aufbau %.1fs, erstes Bild nach %.1fs, Rohstoffknoten %d, Szenenknoten %d" % [Net.map_type, int(world.MAP_SIZE), built / 1000.0, (Time.get_ticks_msec() - before) / 1000.0, world.nodes.size(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for pid in world.players.keys():
		world.players[pid]["epoch"] = 10
	var home: Vector3 = world._player_spawn(0)
	await get_tree().create_timer(3.0).timeout
	_camera(home, 34.0)
	await _measure("Start, normale Ansicht", 6.0)
	_camera(home, 96.0)
	await _measure("Start, ganz rausgezoomt", 6.0)
	_camera(Vector3.ZERO, 96.0)
	await _measure("Kartenmitte rausgezoomt", 6.0)
	for step in [30, 40, 60]:
		_armies(step)
		_camera(home, 60.0)
		await _measure("Heere +%d je Spieler" % step, 6.0)
	# Alle ziehen quer ueber die Karte zur Mitte: Wegsuche und Kampf
	var worst := 0.0
	var total := 0.0
	for pid in world.players.keys():
		var ids: Array = []
		for id in world.entities:
			var e: Dictionary = world.entities[id]
			if int(e.get("owner", -1)) == pid and e.get("kind") == "unit" and e.get("role") != "citizen":
				ids.append(id)
		var t0 := Time.get_ticks_usec()
		world._apply_attack_move(pid, ids, Vector3(0.0, world._terrain_height(0, 0), 0.0))
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		worst = maxf(worst, ms)
		total += ms
		await _frames(2)
	print("T Marschbefehl: je Spieler laengstens %.0fms, zusammen %.0fms" % [worst, total])
	_camera(home, 60.0)
	await _measure("Alle marschieren", 8.0)
	await get_tree().create_timer(20.0).timeout
	_camera(Vector3.ZERO, 70.0)
	await _measure("Grosse Schlacht Mitte", 8.0)
	var t1 := Time.get_ticks_usec()
	for i in 10:
		world.fog.update_visibility(world.local_id, world.entities, Callable(world, "_vision_of"))
	print("T Nebel-Sichtberechnung %.1fms" % ((Time.get_ticks_usec() - t1) / 10000.0))
	t1 = Time.get_ticks_usec()
	var far: Array = world.navigation.find_path(home, -home)
	print("T Ein Weg quer ueber die Karte %.1fms (%d Punkte)" % [(Time.get_ticks_usec() - t1) / 1000.0, far.size()])
	print("T ENDE")
	get_tree().quit()
