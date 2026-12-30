extends Node
# Wie stark bremst ein Epochenaufstieg, waehrend die Kamera ueber einer grossen Stadt steht?
# Start: python3 tests/run.py aufstieg   (AUFSTIEG_MINUTE=14, AUFSTIEG_VORRAT=0 ganz ohne, AUFSTIEG_ZAHL=4 Aufstiege nacheinander)
var main: Node
var world: Node
var frames: Array = []
# Je Bild: so viele Modelle sind geladen, so lange rechneten die Skripte
var loaded: Array = []
var thinking: Array = []
# Je Bild: [getauschte Modelle, laedt gerade, Zeichnen CPU, Zeichnen GPU]
var details: Array = []
var roots := {}
const ModelVisualScript := preload("res://scripts/game/model_visual.gd")
var view_at := Vector3.INF


func _ready() -> void:
	if get_tree().root.has_meta("aufstieg"):
		queue_free()
		return
	get_tree().root.set_meta("aufstieg", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _process(_delta: float) -> void:
	frames.append(Time.get_ticks_usec())
	loaded.append(ModelVisualScript._scenes.size())
	thinking.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	if view_at != Vector3.INF and is_instance_valid(world):
		var swapped := 0
		for id in world.entity_visuals:
			var root_id: int = world.entity_visuals[id]["root"].get_instance_id()
			if roots.get(id, 0) != root_id:
				roots[id] = root_id
				swapped += 1
		var rid := get_tree().root.get_viewport_rid()
		details.append([swapped, world.model_preload.loading != "", RenderingServer.viewport_get_measured_render_time_cpu(rid), RenderingServer.viewport_get_measured_render_time_gpu(rid)])
	# Steht der Mauszeiger am Bildrand, wuerde die Kamera sonst wegwandern
	if view_at != Vector3.INF and is_instance_valid(world):
		world.camera_rig.position = view_at


func _part(label: String, began: int, until: int) -> void:
	var gaps: Array = []
	var script_time := 0.0
	var models := 0
	for k in range(1, frames.size()):
		if frames[k] >= began and frames[k] < until:
			gaps.append((frames[k] - frames[k - 1]) / 1000.0)
			script_time += thinking[k]
			models += loaded[k] - loaded[k - 1]
	gaps.sort()
	if gaps.is_empty():
		return
	print("T AUFSTIEG %-22s %5.1f fps  Median %5.1f  95%% %5.1f  laengstes %5.1f ms  ueber 50 ms: %d  Skripte %.1f ms  Modelle geladen %d" % [label, gaps.size() * 1e6 / (until - began),
		gaps[gaps.size() / 2], gaps[int(gaps.size() * 0.95)], gaps[-1], gaps.filter(func(g): return g > 50.0).size(), script_time / gaps.size(), models])


func _causes(began: int, until: int) -> void:
	"""Mittlere Bildzeit, getrennt danach, was im Bild davor oder in diesem geschah."""
	var kinds := {}
	for k in range(1, mini(frames.size(), details.size())):
		if frames[k] < began or frames[k] >= until:
			continue
		var kind := ("Tausch" if details[k][0] > 0 or details[k - 1][0] > 0 else "kein Tausch") + (", laedt" if details[k][1] else "") + (", Modell fertig" if loaded[k] > loaded[k - 1] else "")
		var entry: Array = kinds.get_or_add(kind, [0, 0.0, 0.0, 0.0, 0])
		entry[0] += 1
		entry[1] += (frames[k] - frames[k - 1]) / 1000.0
		entry[2] += details[k][2]
		entry[3] += details[k][3]
		entry[4] += details[k][0]
	for kind in kinds:
		var entry: Array = kinds[kind]
		print("T AUFSTIEG    %-36s %4d Bilder, im Mittel %5.1f ms (Zeichnen CPU %5.1f GPU %5.1f), getauscht %d" % [kind, entry[0], entry[1] / entry[0], entry[2] / entry[0], entry[3] / entry[0], entry[4]])


func _swap_costs(pid: int) -> void:
	"""Jedes Modell des Spielers einmal neu anlegen: was kostet das je Art?"""
	var kinds := {}
	for id in world.entities.keys():
		var entity: Dictionary = world.entities.get(id, {})
		if int(entity.get("owner", -1)) != pid or not world.entity_visuals.has(id):
			continue
		await get_tree().process_frame
		var began := Time.get_ticks_usec()
		world.entity_visuals[id]["root"].queue_free()
		world.entity_visuals.erase(id)
		world._create_entity_visual(id, entity)
		var made := (Time.get_ticks_usec() - began) / 1000.0
		await get_tree().process_frame
		var entry: Array = kinds.get_or_add(String(entity["type"]), [0, 0.0, 0.0, 0.0])
		entry[0] += 1
		entry[1] += made
		entry[2] = maxf(entry[2], made)
		entry[3] += (Time.get_ticks_usec() - began) / 1000.0
	var order: Array = kinds.keys()
	order.sort_custom(func(a, b): return kinds[a][1] / kinds[a][0] > kinds[b][1] / kinds[b][0])
	for type_id in order.slice(0, 12):
		var entry: Array = kinds[type_id]
		print("T AUFSTIEG Neu anlegen %-18s %3d mal, im Mittel %5.1f ms, laengstes %5.1f ms, bis zum naechsten Bild %5.1f ms" % [type_id, entry[0], entry[1] / entry[0], entry[2], entry[3] / entry[0]])


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	Net.leave_session()
	while main.world != null and is_instance_valid(main.world):
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	Net.map_seed = 7
	Net.start_skirmish("Test", "germany", 0, 5, "hard", 1, [2, 1, 2, 1, 2])
	while main.world == null or not is_instance_valid(main.world) or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	var me := int(world.local_id)
	world.players[me]["ai"] = true
	if not world.ai_state.has(me):
		world.ai_state[me] = {"economy": 2.0, "build": 4.0, "military": 4.0, "attack": 120.0, "wave": 1}
	if OS.get_environment("AUFSTIEG_VORRAT") == "0":
		world.model_preload.stock = false
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
	Engine.time_scale = 6.0
	var minute := float(OS.get_environment("AUFSTIEG_MINUTE")) if OS.has_environment("AUFSTIEG_MINUTE") else 14.0
	while float(world.match_time) < minute * 60.0 and not world.game_over:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	var best := me
	var most := 0
	for pid in world.players:
		if int(world.players[pid].get("team", 0)) != int(world.players[me].get("team", 0)):
			continue
		var count: int = world.entities.values().filter(func(e): return int(e.get("owner", -1)) == int(pid) and String(e.get("kind", "")) == "building").size()
		if count > most:
			most = count
			best = int(pid)
	var center: Vector3 = world._player_center(best)
	view_at = Vector3(center.x, world._terrain_height(center.x, center.z), center.z)
	# Kein anderer steigt waehrend der Messung auf
	for entity in world.entities.values():
		entity.get("queue", []).erase("epoch")
	var preload_sys: RefCounted = world.model_preload
	await get_tree().create_timer(3.0).timeout
	print("T ORT Spieler %d, Epoche %d, %d Gebaeude, %d Objekte, Vorrat offen %d" % [best, int(world.players[best]["epoch"]), most, world.entities.size(), preload_sys.later.size()])
	for turn in (int(OS.get_environment("AUFSTIEG_ZAHL")) if OS.has_environment("AUFSTIEG_ZAHL") else 4):
		# Der naechste Aufstieg kommt im Spiel erst nach Minuten: der Vorrat darf vorher fertig werden
		var waited := Time.get_ticks_msec()
		while (not preload_sys.later.is_empty() or not preload_sys.urgent.is_empty() or preload_sys.loading != "") and Time.get_ticks_msec() - waited < 90000:
			await get_tree().process_frame
		waited = Time.get_ticks_msec() - waited
		for list in [frames, loaded, thinking, details]:
			list.clear()
		await get_tree().create_timer(4.0).timeout
		var poses := [ModelVisualScript._poses.size(), ModelVisualScript.pose_total]
		var rise := Time.get_ticks_usec()
		world.economy_sys._complete_epoch(best)
		await get_tree().create_timer(12.0).timeout
		print("T AUFSTIEG == nach Epoche %d, vorher %.1f s auf den Vorrat gewartet, offen %d, belegt %d MB" % [int(world.players[best]["epoch"]), waited / 1000.0, preload_sys.later.size(), preload_sys._used() / 1048576.0])
		print("T AUFSTIEG Posen berechnet: %d in %.0f ms" % [ModelVisualScript._poses.size() - poses[0], ModelVisualScript.pose_total - poses[1]])
		_part("vorher", int(frames[0]), rise)
		for step in [[0, 1], [1, 4], [4, 12]]:
			_part("Sekunde %d bis %d" % step, rise + int(step[0]) * 1000000, rise + int(step[1]) * 1000000)
		_causes(rise - 4000000, rise)
		_causes(rise, rise + 4000000)
	await _swap_costs(best)
	print("T Fehler gesamt 0")
	QuitGuard.shutdown()
