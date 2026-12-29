extends Node
# Bildrate im Vollbild: schaltet Teile einzeln ab und zeigt, was bremst. Start: python3 tests/run.py bildrate
# BILD_EPOCHE / BILD_KARTE / BILD_KI: Ausgangslage. Aendert keine gespeicherten Einstellungen.
var main: Node
var world: Node
var frames: Array = []

func _ready() -> void:
	if get_tree().root.has_meta("bildrate"):
		queue_free()
		return
	get_tree().root.set_meta("bildrate", true)
	_start.call_deferred()

func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()

func _process(delta: float) -> void:
	frames.append(delta * 1000.0)

func _measure(label: String) -> void:
	if OS.get_environment("BILD_VERSUCHE") == "1" and not label.begins_with("  ") and not label.contains("laufen, 100"):
		return
	await get_tree().create_timer(0.7).timeout
	frames.clear()
	if "prof" in world:
		world.prof.clear()
	await get_tree().create_timer(1.2).timeout
	var list := frames.duplicate()
	list.sort()
	var middle: float = list[list.size() / 2]
	var rid := get_tree().root.get_viewport_rid()
	print("T BILD %-34s %5.1f fps  %6.1f ms | Skripte %5.1f | Zeichnen CPU %5.1f GPU %5.1f | Aufrufe %5d Dreiecke %.2f Mio Objekte %d" % [label, 1000.0 / middle, middle,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(rid), RenderingServer.viewport_get_measured_render_time_gpu(rid),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])

	if "prof" in world:
		var rows: Array = []
		for key in world.prof:
			rows.append([float(world.prof[key]) / 1000.0 / maxf(1.0, frames.size()), key])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		print("T   Skriptzeit ", ", ".join(rows.slice(0, 16).map(func(row): return "%s=%.2f" % [row[1], row[0]])))


func _env(key: String, other: String) -> String:
	return OS.get_environment(key) if OS.has_environment(key) else other

func _run() -> void:
	Net.map_type = _env("BILD_KARTE", "continental")
	Net.map_seed = 7
	Net.start_epoch = int(_env("BILD_EPOCHE", "6"))
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, int(_env("BILD_KI", "3")), "normal")
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	var root := get_tree().root
	if OS.has_environment("BILD_ENDE"):
		# Partie starten und gleich beenden: bleibt Speicher haengen?
		if OS.get_environment("BILD_ENDE") == "ohne":
			world.nature_batch.wanted.clear()
		await get_tree().create_timer(4.0).timeout
		print("T Fehler gesamt 0")
		QuitGuard.shutdown()
		return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.scaling_3d_scale = 1.0
	await get_tree().create_timer(4.0).timeout
	print("T BEDINGUNGEN Fenster ", root.size, " Karte ", Net.map_type, " Epoche ", Net.start_epoch, " Einheiten+Gebaeude ", world.entities.size(), " Vorkommen ", world.nodes.size())
	if OS.get_environment("BILD_BERGE") == "1":
		await _mountains(root)
		return
	var far := Vector3(0.0, 96.0, 88.0)
	world.camera_base_position = far
	await _measure("Beginn, weit, 100 %")
	# Spaete Partie: Karte aufgedeckt
	world.fog.explored.fill(1)
	world.fog.shades.fill(107)
	world.view_sys._update_prop_visibility()
	await _measure("aufgedeckt, weit, 100 %")
	root.scaling_3d_scale = 0.5
	await _measure("aufgedeckt, weit, 50 %")
	if OS.get_environment("BILD_HELL") == "1":
		await _brightness(root)
		return
	if OS.get_environment("BILD_ZOOM") == "1":
		root.scaling_3d_scale = 1.0
		# Dieselbe Stelle einmal ganz mit Modellen, einmal ganz mit Fernbildern
		world.camera_base_position = Vector3(0.0, 59.0, 52.6)
		for pair in [["modell", 500.0], ["bild", 0.0]]:
			for group in world.nature_batch.groups.values():
				if group["distant"] != null:
					group["view"].visibility_range_end = maxf(pair[1], 0.01)
					group["distant"].visibility_range_begin = pair[1]
			await get_tree().create_timer(0.5).timeout
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://vergleich_%s.png" % pair[0]))
		for group in world.nature_batch.groups.values():
			if group["distant"] != null:
				group["view"].visibility_range_end = world.nature_batch.NEAR
				group["distant"].visibility_range_begin = world.nature_batch.NEAR
		root.scaling_3d_scale = float(_env("BILD_SKALA", "1.0"))
		_army()
		await get_tree().create_timer(1.5).timeout
		await _zoom(root, "Heer")
		print("T Fehler gesamt 0")
		QuitGuard.shutdown()
		return
	if OS.get_environment("BILD_LAUB") == "1":
		await _leaves()
		return
	if OS.get_environment("BILD_TEILE") == "1":
		await _parts(root)
		return
	world.sun_light.shadow_enabled = false
	await _measure("  dazu ohne Schatten")
	world.sun_light.shadow_enabled = true
	var trees: Array = []
	for id in world.node_visuals:
		if world.node_visuals[id]["root"].visible:
			trees.append(world.node_visuals[id]["root"])
	for part in trees:
		part.visible = false
	await _measure("  dazu ohne Vorkommen (%d)" % trees.size())
	for part in world.scenery_props:
		if is_instance_valid(part):
			part.visible = false
	await _measure("  dazu ohne Zierde (%d)" % world.scenery_props.size())
	world.view_sys._update_prop_visibility()
	# Heer von 250 Einheiten im Bild
	var types: Array = OS.get_environment("BILD_TYPEN").split(",") if OS.has_environment("BILD_TYPEN") else ["citizen", "long_sword", "knight", "citizen"]
	var middle: Vector3 = world.camera_rig.position
	world.players[world.local_id]["pop_cap"] = 2000
	for n in 250:
		var spot := middle + Vector3((n % 18 - 9) * 2.6, 0.0, (n / 18 - 7) * 2.6)
		spot.y = world._terrain_height(spot.x, spot.z)
		world._create_unit(String(types[n % types.size()]), world.local_id, spot)
	await _measure("250 Einheiten stehen, 50 %")
	world.set_process(false)
	await _measure("  Welt-Skript aus")
	world.set_process(true)
	world.sun_light.shadow_enabled = false
	await _measure("  ohne Schatten")
	world.sun_light.shadow_enabled = true
	var army: Array = world.entities.keys().filter(func(id): return int(world.entities[id].get("owner", -1)) == world.local_id and String(world.entities[id].get("kind", "")) == "unit")
	world._apply_move(world.local_id, army, middle + Vector3(40.0, 0.0, 0.0))
	await _measure("250 Einheiten laufen, 50 %")
	world._toggle_diagnose()
	await _measure("  mit Diagnose F9")
	print("T DIAGNOSE ", world.diag.report_text().replace("\n", " | ") if world.diag != null else "-")
	root.scaling_3d_scale = 1.0
	await _measure("250 Einheiten laufen, 100 %")
	if OS.get_environment("BILD_VERSUCHE") == "1":
		root.mesh_lod_threshold = 4.0
		await _measure("  LOD 4")
		root.mesh_lod_threshold = 10.0
		await _measure("  LOD 10")
		root.mesh_lod_threshold = 1.0
		world.sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		await _measure("  Schatten 2 Stufen")
		world.sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		await _measure("  Schatten 1 Stufe")
		world.sun_light.shadow_enabled = false
		await _measure("  ohne Schatten")
		for title in ["Terrain", "Water", "FogOfWar"]:
			var part: Node3D = world.find_child(title, true, false)
			part.visible = false
			await _measure("  ohne Schatten, ohne " + title)
			part.visible = true
		world.hud_root.visible = false
		await _measure("  ohne Schatten, ohne Oberflaeche")
		world.hud_root.visible = true
		world.set_process(false)
		await _measure("  ohne Schatten, ohne Welt-Skript")
		world.set_process(true)
	root.scaling_3d_scale = 1.0
	world.sun_light.shadow_enabled = true
	world.camera_base_position = Vector3(0.0, 48.0, 44.0)
	await get_tree().create_timer(0.6).timeout
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://bildrate.png"))
	print("T Fehler gesamt 0")
	QuitGuard.shutdown()


func _mountains(root: Window) -> void:
	"""Gleiche Stelle auf der Karte, damit sich BILD_KARTE=mountains und plains vergleichen lassen."""
	var shape = preload("res://scripts/game/map_shape.gd").new()
	shape.setup("mountains", 7, world.MAP_SIZE, world.config.get("starts", []))
	var massif: Dictionary = shape.massifs[0]
	var spot: Vector2 = massif["a"].lerp(massif["b"], 0.5)
	world.fog.explored.fill(1)
	world.fog.shades.fill(107)
	world.view_sys._update_prop_visibility()
	world.camera_rig.position = Vector3(spot.x, 0.0, spot.y)
	for view in [["weit", Vector3(0, 96, 88)], ["mittel", Vector3(0, 48, 44)], ["nah", Vector3(0, 24, 19)]]:
		world.camera_base_position = view[1]
		await _measure("Bergstelle " + view[0])
	world.camera_base_position = Vector3(0, 48, 44)
	world.players[world.local_id]["pop_cap"] = 2000
	var types := ["citizen", "long_sword", "knight", "citizen"]
	var army: Array = []
	for n in 150:
		var at := Vector3(spot.x + (n % 25 - 12) * 2.4, 0, spot.y - float(massif["half"]) - 3.0 - (n / 25) * 2.4)
		at.y = world._terrain_height(at.x, at.z)
		army.append(world._create_unit(types[n % 4], world.local_id, at))
	await _measure("150 Einheiten hinter dem Berg")
	print("T verdeckt ", world.outline_sys.covered.size())
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://berge_%s.png" % Net.map_type))
	world._apply_move(world.local_id, army, world._player_spawn(1))
	await _measure("150 Einheiten laufen")
	for system in [["Umrisse", func(): world.outline_sys.wait = 0.0; world.outline_sys.tick(0.0)],
			["Sicht", func(): world.fog.update_visibility([world.local_id], world.entities, Callable(world, "_vision_of"))]]:
		var begin := Time.get_ticks_usec()
		for n in 10:
			system[1].call()
		print("T Rechenzeit %s je Aufruf %.2f ms" % [system[0], (Time.get_ticks_usec() - begin) / 10000.0])
	print("T Fehler gesamt 0")
	QuitGuard.shutdown()


func _toggle(label: String, parts: Array) -> void:
	"""Teile kurz ausblenden, messen, wieder zeigen."""
	var shown: Array = parts.filter(func(part): return is_instance_valid(part) and part.visible)
	for part in shown:
		part.visible = false
	await _measure("    ohne %s (%d)" % [label, shown.size()])
	for part in shown:
		part.visible = true


func _parts(root: Window) -> void:
	var by_kind := {}
	for id in world.node_visuals:
		var node: Dictionary = world.nodes[id]
		var name := "Tiere" if node.has("animal") else String(node["kind"])
		if not by_kind.has(name):
			by_kind[name] = []
		by_kind[name].append(world.node_visuals[id]["root"])
	for name in by_kind:
		await _toggle(name, by_kind[name])
	await _toggle("Naturfelder", world.nature_batch.get_children())
	await _toggle("Wasser", [world.find_child("Water", true, false)])
	await _toggle("Boden", [world.find_child("Terrain", true, false)])
	await _toggle("Nebel", [world.fog])
	await _toggle("Oberflaeche", [world.hud_root])
	print("T Fehler gesamt 0")
	QuitGuard.shutdown()


func _leaves() -> void:
	"""Laub: was kostet daran die Zeit?"""
	var materials := {}
	for view in world.nature_batch.get_children():
		view.set_meta("bias", view.lod_bias)
		for surface in view.multimesh.mesh.get_surface_count():
			var material = view.multimesh.mesh.surface_get_material(surface)
			materials[material] = [material.cull_mode, material.transparency, material.shading_mode]
	var masks: Array = materials.keys().filter(func(m): return m.transparency != 0)
	print("T LAUB ", materials.size(), " Materialien, mit Loechern ", masks.map(func(m): return m.albedo_texture.resource_path.get_file() if m.albedo_texture else "-"))
	var back := func():
		for m in materials:
			m.cull_mode = materials[m][0]
			m.transparency = materials[m][1]
			m.shading_mode = materials[m][2]
			m.disable_receive_shadows = false
	for view in world.nature_batch.get_children():
		view.lod_bias = 0.3
	await _measure("    grobere Modelle")
	for view in world.nature_batch.get_children():
		view.lod_bias = 1.0
	for m in masks: m.cull_mode = 0
	await _measure("    Laub einseitig")
	back.call()
	for m in masks: m.disable_receive_shadows = true
	await _measure("    Laub ohne empfangene Schatten")
	back.call()
	for m in masks: m.transparency = 0
	await _measure("    Laub ohne Loecher")
	back.call()
	for m in masks: m.shading_mode = 0
	await _measure("    Laub unbeleuchtet")
	back.call()
	for view in world.nature_batch.get_children():
		view.set_meta("cast", view.cast_shadow)
		view.cast_shadow = 0
	await _measure("    Natur wirft keine Schatten")
	for m in masks: m.shading_mode = 0
	await _measure("    beides")
	print("T Fehler gesamt 0")
	QuitGuard.shutdown()


func _army() -> void:
	var types := ["citizen", "long_sword", "knight", "citizen"]
	var middle: Vector3 = world.camera_rig.position
	world.players[world.local_id]["pop_cap"] = 2000
	for n in 250:
		var spot := middle + Vector3((n % 18 - 9) * 2.6, 0.0, (n / 18 - 7) * 2.6)
		spot.y = world._terrain_height(spot.x, spot.z)
		world._create_unit(String(types[n % types.size()]), world.local_id, spot)


func _zoom(root: Window, label: String) -> void:
	for height in [96.0, 77.0, 59.0, 44.0, 36.0, 24.0]:
		world.camera_base_position = Vector3(0.0, height, 19.0 + (height - 24.0) * 0.96)
		await _measure("%s, Hoehe %d" % [label, int(height)])
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://zoom_%s_%d.png" % [label, int(height)]))


func _brightness(root: Window) -> void:
	"""Helligkeit knapp unter und ueber jeder Zoomgrenze: darf nicht springen."""
	root.scaling_3d_scale = 1.0
	world.hud_root.visible = false
	for height in [61.0, 77.9, 78.1, 80.0, -80.0]:
		if height < 0.0:
			# Schatten im Menue aus: Fernbilder muessen neu aufgenommen werden
			var old: int = world.nature_batch.pictures.values()[0].get_instance_id()
			Settings.values["shadows"] = false
			await get_tree().create_timer(1.0).timeout
			print("T HELL Schatten aus, Fernbilder neu: ", world.nature_batch.pictures.values()[0].get_instance_id() != old)
			height = 80.0
		world.camera_base_position = Vector3(0.0, height, 19.0 + (height - 24.0) * 0.96)
		await get_tree().create_timer(0.6).timeout
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.resize(64, 36, Image.INTERPOLATE_LANCZOS)
		var sum := Color(0, 0, 0)
		for y in 36:
			for x in 64:
				sum += image.get_pixel(x, y)
		sum /= 64.0 * 36.0
		print("T HELL Hoehe %.1f  Rot %.1f Gruen %.1f Blau %.1f" % [height, sum.r * 255.0, sum.g * 255.0, sum.b * 255.0])
	await _measure("weit, Hoehe 80")
	world.camera_base_position = Vector3(0.0, 96.0, 88.0)
	await _measure("weit, Hoehe 96")
	print("T Fehler gesamt 0")
	QuitGuard.shutdown()
