extends Node
# Was bremst in einer langen Partie mit nur EINEM Spiel? Sechs Computer spielen im Vollbild mit sechsfacher
# Geschwindigkeit; an den Messpunkten laeuft die Partie in normalem Tempo, dann werden Teile einzeln abgeschaltet.
# Start: python3 tests/run.py bremse   (BREMSE_MARKEN=1,10,20,30 Spielminuten). Dauer rund 10 Minuten.
var main: Node
var world: Node
var frames: Array = []
var bad := 0
var view_at := Vector3.INF


func _ready() -> void:
	if get_tree().root.has_meta("bremse"):
		queue_free()
		return
	get_tree().root.set_meta("bremse", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _process(_delta: float) -> void:
	frames.append(Time.get_ticks_usec())
	# Steht der Mauszeiger am Bildrand, wuerde die Kamera sonst wegwandern
	if view_at != Vector3.INF and is_instance_valid(world):
		world.camera_rig.position = view_at


func _probe() -> float:
	"""Immer gleiche Rechenaufgabe: zeigt, ob der Rechner selbst langsamer wird."""
	var best := INF
	for turn in 3:
		var began := Time.get_ticks_usec()
		var sum := 0.0
		for i in 60000:
			sum += sqrt(float(i)) * 0.5
		best = minf(best, (Time.get_ticks_usec() - began) / 1000.0)
	return best


func _measure(label: String, seconds: float = 1.5) -> void:
	await get_tree().create_timer(0.5).timeout
	frames.clear()
	await get_tree().create_timer(seconds).timeout
	var gaps: Array = []
	for k in range(1, frames.size()):
		gaps.append((frames[k] - frames[k - 1]) / 1000.0)
	gaps.sort()
	if gaps.is_empty():
		return
	var rid := get_tree().root.get_viewport_rid()
	print("T BREMSE %-30s %5.1f fps  Median %5.1f ms  95%% %5.1f ms | Zeichnen CPU %5.1f GPU %5.1f | Aufrufe %5d Dreiecke %.2f Mio | Figuren %d" % [label,
		gaps.size() * 1000.0 / gaps.reduce(func(a, b): return a + b, 0.0), gaps[gaps.size() / 2], gaps[int(gaps.size() * 0.95)],
		RenderingServer.viewport_get_measured_render_time_cpu(rid), RenderingServer.viewport_get_measured_render_time_gpu(rid),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, world.anim_calls])


func _visuals(kind: String, shown: bool) -> void:
	# Die Teile darin schalten: den aeusseren Knoten setzt die Sichtpruefung des Spiels staendig neu
	for id in world.entity_visuals:
		if String(world.entities.get(id, {}).get("kind", "")) != kind:
			continue
		var visual: Node3D = world.entity_visuals[id].get("visual")
		if visual == null or not is_instance_valid(visual):
			continue
		for part in visual.get_children():
			if part is Node3D:
				if not shown:
					part.set_meta("war", part.visible)
				part.visible = shown and bool(part.get_meta("war", true))


func _no_shadows() -> void:
	# Nur im Speicher: die gespeicherten Einstellungen bleiben, wie sie sind
	var before: Variant = Settings.values.get("shadows", true)
	Settings.values["shadows"] = false
	await get_tree().create_timer(0.5).timeout
	await _measure("  ohne Schatten")
	Settings.values["shadows"] = before
	await get_tree().create_timer(0.5).timeout


func _nature(label: String) -> void:
	"""Landschaft zerlegen: welcher Teil kostet die Zeit?"""
	var batch: Node3D = world.nature_batch
	var root := get_tree().root
	await _measure(label + ", alles an", 3.0)
	await _no_shadows()
	var groups: Array = batch.groups.values().filter(func(g): return g["view"] != null)
	for g in groups:
		if g["caster"] != null:
			g["caster"].visible = false
	await _measure("  Natur wirft keine Schatten")
	for g in groups:
		batch._show(g)
	for g in groups:
		if not g["shadow"]:
			g["view"].visible = false
	await _measure("  ohne Gras")
	for g in groups:
		batch._show(g)
	for near in [45.0, 30.0, 0.0]:
		for g in groups:
			if g["distant"] != null:
				g["view"].visibility_range_end = maxf(near, 0.01)
				g["distant"].visibility_range_begin = near
		await _measure("  Fernbild ab %d m" % int(near))
	for g in groups:
		if g["distant"] != null:
			g["view"].visibility_range_end = batch.NEAR
			g["distant"].visibility_range_begin = batch.NEAR
	for g in groups:
		g["view"].lod_bias = 0.3
	await _measure("  groebere Modelle")
	for g in groups:
		g["view"].lod_bias = 1.0
	world.sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	await _measure("  Schatten in 1 Stufe")
	world.sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	batch.visible = false
	await _measure("  ohne Landschaft")
	batch.visible = true
	var ground: Node3D = world.find_child("Terrain", true, false)
	ground.visible = false
	await _measure("  ohne Boden")
	ground.visible = true
	world.hud_root.visible = false
	await _measure("  ohne Oberflaeche")
	world.hud_root.visible = true
	var smooth := root.msaa_3d
	root.msaa_3d = Viewport.MSAA_DISABLED
	await _measure("  ohne Kantenglaettung (war %d)" % smooth)
	root.msaa_3d = smooth
	for part in [0.77, 0.5]:
		root.scaling_3d_scale = part
		await _measure("  Aufloesung %d %%" % int(part * 100))
	root.scaling_3d_scale = 1.0


func _outline_shadows(label: String) -> void:
	"""Alter Schatten (ganzes Modell) gegen neuen (Umriss), mit Bildern zum Vergleich."""
	var batch: Node3D = world.nature_batch
	var root := get_tree().root
	print("T UMRISSE ", batch.outlines.size(), " von ", batch.pictures.size(), " Modellen; Dreiecke ", batch.groups.values().map(func(g): return batch._triangles(g["mesh"])).reduce(func(a, b): return maxi(a, b), 0))
	var groups: Array = batch.groups.values().filter(func(g): return g["caster"] != null and g["caster"].material_override != null)
	world.hud_root.visible = false
	world.camera_base_position = Vector3(0.0, 36.0, 32.0)
	await _measure(label + ", Umriss", 3.0)
	for back in [-0.6, -0.4, -0.2, 0.0]:
		for shade in batch.outlines.values():
			shade.set_shader_parameter("back", back)
		await _picture("%s_umriss_%d" % [label, int(back * 100)])
	for shade in batch.outlines.values():
		shade.set_shader_parameter("back", batch.SHADE_BACK)
	for height in [24.0, 60.0]:
		world.camera_base_position = Vector3(0.0, height, height * 0.9)
		await _picture("%s_umriss_hoehe_%d" % [label, int(height)])
	world.camera_base_position = Vector3(0.0, 36.0, 32.0)
	for near in [54.0, 45.0]:
		for g in batch.groups.values():
			if g["distant"] != null:
				g["view"].visibility_range_end = near
				g["distant"].visibility_range_begin = near
		await _measure("  Umriss, Fernbild ab %d m" % int(near))
		await _picture("%s_umriss_fern_%d" % [label, int(near)])
	for g in batch.groups.values():
		if g["distant"] != null:
			g["view"].visibility_range_end = batch.NEAR
			g["distant"].visibility_range_begin = batch.NEAR
	for g in groups:
		g["caster"].set_meta("neu", [g["caster"].multimesh, g["caster"].material_override])
		g["caster"].multimesh = g["view"].multimesh
		g["caster"].material_override = null
	await _measure("  bisheriger Schatten")
	await _picture(label + "_alt")
	for height in [24.0, 60.0]:
		world.camera_base_position = Vector3(0.0, height, height * 0.9)
		await _picture("%s_alt_hoehe_%d" % [label, int(height)])
	for g in groups:
		g["caster"].multimesh = g["caster"].get_meta("neu")[0]
		g["caster"].material_override = g["caster"].get_meta("neu")[1]
	world.camera_base_position = Vector3(0.0, 36.0, 32.0)
	world.hud_root.visible = true


func _picture(title: String) -> void:
	await get_tree().create_timer(0.4).timeout
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://schattenbilder"))
	var image := get_tree().root.get_texture().get_image()
	image.resize(1920, 1920 * image.get_height() / image.get_width())
	image.save_jpg(ProjectSettings.globalize_path("res://schattenbilder/%s.jpg" % title.replace(" ", "_").to_lower()), 0.9)


func _spot(label: String, pid: int) -> void:
	var center: Vector3 = world._player_center(pid)
	if center == Vector3.ZERO:
		return
	view_at = Vector3(center.x, world._terrain_height(center.x, center.z), center.z)
	var buildings: int = world.entities.values().filter(func(e): return int(e.get("owner", -1)) == pid and String(e.get("kind", "")) == "building").size()
	print("T ORT %s: Spieler %d, Epoche %d, %d Gebaeude" % [label, pid, int(world.players[pid].get("epoch", 1)), buildings])
	await _measure(label + ", alles an", 4.0)
	world.paused = true
	await _measure("  ohne Berechnung")
	world.paused = false
	await _no_shadows()
	_visuals("building", false)
	await _measure("  ohne Gebaeude")
	_visuals("building", true)
	_visuals("unit", false)
	await _measure("  ohne Einheiten")
	_visuals("unit", true)
	if world.nature_batch != null:
		world.nature_batch.visible = false
		await _measure("  ohne Landschaft")
		world.nature_batch.visible = true
	world.set_process(false)
	await _measure("  ohne jedes Spielskript")
	world.set_process(true)
	get_tree().root.scaling_3d_scale = 0.5
	await _measure("  halbe Aufloesung")
	get_tree().root.scaling_3d_scale = 1.0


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
	var root := get_tree().root
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.scaling_3d_scale = 1.0
	if OS.get_environment("BREMSE_NATUR") in ["1", "2"]:
		# Kurzer Durchgang (rund 2 Minuten) auf der aufgedeckten Karte
		await get_tree().create_timer(4.0).timeout
		world.fog.explored.fill(1)
		world.fog.shades.fill(107)
		world.view_sys._update_prop_visibility()
		for pid in world.players.keys().slice(0, 2):
			var center: Vector3 = world._player_center(int(pid))
			view_at = Vector3(center.x, world._terrain_height(center.x, center.z), center.z)
			await get_tree().create_timer(1.5).timeout
			if OS.get_environment("BREMSE_NATUR") == "2":
				await _outline_shadows("Stadt %d" % int(pid))
				continue
			await _nature("Stadt %d" % int(pid))
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://bremse_natur_%d.png" % int(pid)))
		print("T Fehler gesamt 0")
		QuitGuard.shutdown()
		return
	var text := OS.get_environment("BREMSE_MARKEN") if OS.has_environment("BREMSE_MARKEN") else "1,10,20,30"
	for mark in text.split(","):
		Engine.time_scale = 6.0
		while float(world.match_time) < float(mark) * 60.0 and not world.game_over:
			await get_tree().process_frame
		Engine.time_scale = 1.0
		await get_tree().create_timer(1.0).timeout
		print("T MARKE %s min | Fenster %s | Objekte %d | Probe %.2f ms | Speicher %.0f MB Bild %.0f MB" % [mark, root.size, world.entities.size(), _probe(),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
		await _spot("eigene Stadt", me)
		# Zum Vergleich die am weitesten ausgebaute Stadt im eigenen Team (die sieht man)
		var best := me
		var most := 0
		for pid in world.players:
			if int(world.players[pid].get("team", 0)) != int(world.players[me].get("team", 0)):
				continue
			var count: int = world.entities.values().filter(func(e): return int(e.get("owner", -1)) == int(pid) and String(e.get("kind", "")) == "building").size()
			if count > most:
				most = count
				best = int(pid)
		if best != me:
			await _spot("groesste Stadt", best)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://bremse_%s.png" % mark))
		view_at = Vector3.INF
		if world.game_over:
			print("T Partie entschieden bei %.1f min" % (float(world.match_time) / 60.0))
			break
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
