extends Node
# Version 0.2: Sichtpruefung Posen-Zwischenspeicher im Fenster (python3 tests/run.py posen).
# Bedienung ueber regulaere Godot-Eingabeereignisse (Viewport.push_input): Rahmen ziehen = Auswahl,
# Rechtsklick = Bewegen, dann Richtungswechsel, dann Angriff auf Gegner. Bildfolgen nach SHOTDIR.
# EE_POSEN_AB=3 (alt) oder 1 (neu) waehlt das Verfahren; der Dateiname traegt es.

var main: Node
var world: Node
var bad := 0
var dir := ""
var tag := ""


func _ready() -> void:
	if get_tree().root.has_meta("posen"):
		queue_free()
		return
	get_tree().root.set_meta("posen", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	dir = OS.get_environment("SHOTDIR")
	tag = "posen_ab_" + (OS.get_environment("EE_POSEN_AB") if OS.has_environment("EE_POSEN_AB") else "1")
	_run()


func _check(label: String, ok: bool, extra: Variant = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", str(extra))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(dir + "/" + tag + "_" + name + ".png")


func _series(name: String, count: int, gap: float) -> void:
	for k in count:
		await _shot("%s_%02d" % [name, k])
		await _wait(gap)


func _mouse(button: int, pressed: bool, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)


func _move_mouse(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)


func _screen(pos: Vector3) -> Vector2:
	return world.camera.unproject_position(pos)


func _box_select(ids: Array) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for id in ids:
		var p := _screen(world.entities[id]["pos"])
		lo = lo.min(p)
		hi = hi.max(p)
	lo -= Vector2(30, 40)
	hi += Vector2(30, 20)
	_move_mouse(lo)
	_mouse(MOUSE_BUTTON_LEFT, true, lo)
	await get_tree().process_frame
	for k in 6:
		_move_mouse(lo.lerp(hi, (k + 1) / 6.0))
		await get_tree().process_frame
	_mouse(MOUSE_BUTTON_LEFT, false, hi)
	await get_tree().process_frame


func _right_click(pos: Vector3) -> void:
	var at := _screen(pos)
	_move_mouse(at)
	_mouse(MOUSE_BUTTON_RIGHT, true, at)
	await get_tree().process_frame
	_mouse(MOUSE_BUTTON_RIGHT, false, at)
	await get_tree().process_frame


func _run() -> void:
	Net.map_type = "plains"
	Net.map_seed = 7
	Net.start_epoch = 12
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 1, "normal")
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 120000:
		await get_tree().process_frame
		if main.world != null and main.world != old and main.world.setup_done:
			break
	world = main.world
	if world == null or not world.setup_done:
		_check("Partie gestartet", false)
		_finish()
		return
	for pid in world.players:
		world.players[pid]["ai"] = false
	var me: int = world.local_id
	var enemy: int = world._sorted_player_ids().filter(func(p): return p != me)[0]
	var home: Vector3 = world._player_center(me)
	var spot := home.lerp(Vector3.ZERO, 0.35)
	spot.y = world._terrain_height(spot.x, spot.z)
	var mine: Array = []
	var types := ["short_sword", "long_sword", "stinger_soldier", "short_sword", "long_sword", "short_sword"]
	for k in types.size():
		var p := spot + Vector3((k % 3) * 2.4, 0, (k / 3) * 2.4)
		p.y = world._terrain_height(p.x, p.z)
		mine.append(world._create_unit(String(types[k]), me, p))
	world.camera_rig.position = spot + Vector3(2.4, 0, 1.2)
	world.camera_base_position.y = 24.0
	world.camera_base_position.z = 19.0
	await _wait(2.0)
	await _shot("01_ruhend")
	await _box_select(mine)
	var picked: int = mine.filter(func(i): return i in world.selected).size()
	_check("[%s] Auswahl per Rahmen (Eingabeereignis)" % tag, picked == mine.size(), [picked, mine.size()])
	await _shot("02_ausgewaehlt")
	await _right_click(spot + Vector3(14, 0, 0))
	await _wait(0.3)
	await _series("03_laufen", 8, 0.12)
	var walked := 0
	for id in mine:
		if String(world.entities[id].get("state", "")) == "move":
			walked += 1
	_check("[%s] Bewegungsbefehl per Rechtsklick" % tag, walked >= mine.size() - 1, walked)
	await _wait(0.6)
	await _right_click(spot + Vector3(4, 0, 12))
	await _wait(0.15)
	await _series("04_richtungswechsel", 8, 0.12)
	await _wait(3.0)
	# Gegner zum Kampf
	var foes: Array = []
	var near: Vector3 = world.entities[mine[0]]["pos"]
	for k in 4:
		var p := near + Vector3(6 + k * 1.6, 0, -3)
		p.y = world._terrain_height(p.x, p.z)
		foes.append(world._create_unit("short_sword", enemy, p))
	world.camera_rig.position = near + Vector3(4, 0, -1)
	await _wait(0.4)
	await _right_click(world.entities[foes[0]]["pos"])
	await _wait(1.2)
	var hp0 := 0.0
	for id in foes:
		hp0 += float(world.entities.get(id, {}).get("hp", 0.0))
	await _series("05_kampf", 10, 0.15)
	await _wait(2.0)
	var hp1 := 0.0
	for id in foes:
		hp1 += float(world.entities.get(id, {}).get("hp", 0.0))
	_check("[%s] Treffer im Kampf (Gegnerleben sinkt)" % tag, hp1 < hp0, [hp0, hp1])
	var pose_used := 0
	for id in mine + foes:
		if not world.entity_visuals.has(id):
			continue
		var visual: Node = world.entity_visuals[id].get("visual")
		if visual != null and visual.get("pose_view") != null and (visual.get("pose_view") as Node3D).visible:
			pose_used += 1
	print("T MESSUNG [%s] Figuren mit Posen-Zwischenspeicher: %d" % [tag, pose_used])
	_finish()


func _finish() -> void:
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
