extends Node
# Phase 2 Leistung: Wo bleibt die Zeit bei vielen Einheiten? Nur mit `python3 tests/run.py profil`
# (run.py baut in der Testkopie Zeitmessungen um die grossen Teilschritte von world.gd).
# Ablauf im sichtbaren Fenster: Partie mit 2 Computergegnern, ~270 Einheiten wie im Fall last250.
# Messung A: KI an, ruhend. B: KI aus, ruhend. C: KI an, Angriffsbewegung zur Mitte.

var main: Node
var world: Node
var frames: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	if get_tree().root.has_meta("profil"):
		queue_free()
		return
	get_tree().root.set_meta("profil", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _process(delta: float) -> void:
	frames.append(delta)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _measure(label: String, seconds: float) -> void:
	world.prof.clear()
	frames.clear()
	await _wait(seconds)
	var total := 0.0
	for v in frames:
		total += v
	var n := frames.size()
	var rows: Array = []
	for key in world.prof:
		rows.append([float(world.prof[key]) / 1000.0 / maxf(1.0, n), key])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	var text := ""
	for r in rows.slice(0, 22):
		text += "  %s=%.2f" % [r[1], r[0]]
	var sorted: Array = frames.duplicate()
	sorted.sort()
	var median := float(sorted[n / 2]) * 1000.0 if n > 0 else 0.0
	var worst := float(sorted[mini(n - 1, int(n * 0.99))]) * 1000.0 if n > 0 else 0.0
	var units := 0
	var seen := 0
	for id in world.entity_visuals:
		if String(world.entities.get(id, {}).get("kind", "")) != "unit":
			continue
		units += 1
		if world.camera.is_position_in_frustum((world.entity_visuals[id]["root"] as Node3D).global_position):
			seen += 1
	print("T PROFIL %s: %.1f fps, %.1f ms je Bild, Einheiten=%d | ms je Bild:%s" % [label, n / maxf(0.001, total), total * 1000.0 / maxf(1, n), world.entities.size(), text])
	print("T REIHE %s | Einheiten gesamt=%d sichtbar=%d | Median %.1f ms (%.1f fps) | 1%%-schlechteste %.1f ms (%.1f fps) | Bilder=%d | Animationsscheiben=%d Massenschritt=%d" % [label, units, seen,
		median, 1000.0 / maxf(0.01, median), worst, 1000.0 / maxf(0.01, worst), n, int(world.anim_slices), int(world.crowd_stride)])
	print("T ENGINE %s: process=%.1f ms physik=%.1f ms zeichenaufrufe=%d objekte=%d dreiecke=%d knoten=%d skelette=%d animationsspieler=%d speicher=%.0f MB video=%.0f MB" % [label,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		_count(get_tree().root, "Skeleton3D"), _count(get_tree().root, "AnimationPlayer"),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])


func _count(node: Node, cls: String) -> int:
	var n := 1 if node.is_class(cls) else 0
	for child in node.get_children():
		n += _count(child, cls)
	return n


func _run() -> void:
	# PROFIL_MAP / PROFIL_KI / PROFIL_EPOCHE: andere Ausgangslage (Version 0.1.5, Fall Langlauf)
	Net.map_type = OS.get_environment("PROFIL_MAP") if OS.has_environment("PROFIL_MAP") else "plains"
	Net.map_seed = 7
	Net.start_epoch = int(OS.get_environment("PROFIL_EPOCHE")) if OS.has_environment("PROFIL_EPOCHE") else 12
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, int(OS.get_environment("PROFIL_KI")) if OS.has_environment("PROFIL_KI") else 2, "normal")
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	await _wait(3.0)
	print("T BEDINGUNGEN Karte=%s Saat=%d Epoche=%d KI=%d Fenster=%s Darstellung=%s Tempo=%.1f Kamera=%s Bildschirmsync=%s" % [Net.map_type, Net.map_seed, Net.start_epoch,
		world.players.values().filter(func(p): return bool(p.get("ai", false))).size(), str(get_window().size), str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		Engine.time_scale, str(world.camera_rig.position), str(DisplayServer.window_get_vsync_mode())])
	await _measure("leer, KI an", 5.0)
	var ids: Array = world._sorted_player_ids()
	var types := ["short_sword", "stinger_soldier", "panzer", "howitzer_cannon", "long_sword", "sherman"]
	# PROFIL_EINHEITEN: Zahl der kuenstlich aufgestellten Einheiten (Belastungsreihe 100/250/500/750)
	var wanted := float(OS.get_environment("PROFIL_EINHEITEN")) if OS.has_environment("PROFIL_EINHEITEN") else 270.0
	var per := ceili(wanted / ids.size())
	for pid in ids:
		world.players[pid]["pop_cap"] = 2000
		var home: Vector3 = world._player_center(pid)
		var front: Vector3 = home.lerp(Vector3.ZERO, 0.55)
		var side := ceili(sqrt(per))
		for n in per:
			var spot := front + Vector3((n % side - side * 0.5) * 2.2, 0.0, (n / side - side * 0.5) * 2.2)
			spot.y = world._terrain_height(spot.x, spot.z)
			world._create_unit(String(types[n % types.size()]), pid, spot)
	await _wait(1.0)
	await _measure("A %d Einheiten ruhend, KI an" % int(wanted), 6.0)
	var ai_ids: Array = []
	for pid in ids:
		if bool(world.players[pid].get("ai", false)):
			ai_ids.append(pid)
			world.players[pid]["ai"] = false
	await _measure("B %d Einheiten ruhend, KI aus" % int(wanted), 6.0)
	var keep: Vector3 = world.camera_rig.position
	world.camera_rig.position = Vector3(-world.map_half + 30.0, 0, -world.map_half + 30.0) if "map_half" in world else Vector3(-150, 0, -150)
	await _measure("E Kamera abgewandt, KI aus", 6.0)
	world.camera_rig.position = keep
	await _wait(1.0)
	await _experiments()
	for pid in ai_ids:
		world.players[pid]["ai"] = true
	for pid in ids:
		var army: Array = []
		for id in world.entities:
			var e: Dictionary = world.entities[id]
			if int(e.get("owner", -1)) == pid and String(e.get("kind", "")) == "unit" and String(e.get("type", "")) != "citizen":
				army.append(id)
		world._apply_attack_move(pid, army, Vector3.ZERO)
	await _measure("C Angriffsbewegung, KI an", 10.0)
	world.camera_rig.position = Vector3.ZERO
	await _measure("D Schlacht im Bild, KI an", 10.0)
	print("T Fehler gesamt 0")
	QuitGuard.shutdown()


func _unit_roots() -> Array:
	var roots: Array = []
	for id in world.entity_visuals:
		if String(world.entities.get(id, {}).get("kind", "")) == "unit":
			roots.append(world.entity_visuals[id]["root"])
	return roots


func _census(roots: Array) -> String:
	var counts := {}
	for root in roots:
		for node in (root as Node).find_children("*", "", true, false):
			var key := node.get_class()
			if node is AnimationPlayer:
				var ap := node as AnimationPlayer
				key = "AnimationPlayer[%s,%s]" % ["manuell" if ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL else "laufend", "spielt" if ap.is_playing() else "steht"]
			elif node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
				var mi := node as MeshInstance3D
				if mi.get_blend_shape_count() > 0:
					key = "MeshInstance3D(Formschluessel)"
			elif node.get_script() != null and node.has_method("_process"):
				key = node.get_class() + "+Skript"
			counts[key] = int(counts.get(key, 0)) + 1
	var keys: Array = counts.keys()
	keys.sort()
	var text := ""
	for k in keys:
		if k in ["Node3D", "MeshInstance3D"] and int(counts[k]) > 0:
			text += " %s=%d" % [k, counts[k]]
		elif k not in ["Node3D", "MeshInstance3D"]:
			text += " %s=%d" % [k, counts[k]]
	return text


func _experiments() -> void:
	"""Schaltversuche bei sichtbaren Einheiten (KI aus, ruhend)."""
	var roots := _unit_roots()
	print("T BESTAND Knoten unter Einheiten:", _census(roots))
	world.set_process(false)
	await _wait(0.5)
	await _measure("F0 Welt-_process aus (nur Engine)", 4.0)
	var players: Array = []
	for root in roots:
		players.append_array((root as Node).find_children("*", "AnimationPlayer", true, false))
	var modes: Array = []
	for ap in players:
		modes.append([(ap as AnimationPlayer).callback_mode_process, (ap as AnimationPlayer).is_playing()])
		(ap as AnimationPlayer).callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	await _measure("F1 Welt aus + alle Animationsspieler manuell", 4.0)
	for k in players.size():
		(players[k] as AnimationPlayer).callback_mode_process = modes[k][0]
	for root in roots:
		(root as Node).process_mode = Node.PROCESS_MODE_DISABLED
	await _measure("F2 Welt aus + Einheiten-Knoten ohne Verarbeitung", 4.0)
	for root in roots:
		(root as Node).process_mode = Node.PROCESS_MODE_INHERIT
		(root as Node3D).visible = false
	await _measure("F3 Welt aus + Einheiten unsichtbar", 4.0)
	for root in roots:
		(root as Node3D).visible = true
	world.set_process(true)
