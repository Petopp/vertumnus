extends Node
# Version 0.1.5: Bildserie im sichtbaren Fenster nach uebergabe/version_0_1_5_bilder/ (SHOTDIR).
# python3 tests/run.py bilder015
# Jedes Bild wird nach dem Speichern geprueft (Datei vorhanden, Bild nicht einfarbig).

var main: Node
var world: Node
var bad := 0
var dir := ""


func _ready() -> void:
	if get_tree().root.has_meta("bilder015"):
		queue_free()
		return
	get_tree().root.set_meta("bilder015", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	dir = OS.get_environment("SHOTDIR")
	_run()


func _check(label: String, ok: bool, extra: Variant = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", str(extra))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _loading_screens() -> int:
	var n := 0
	for node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if node.layer == 100 and node.get_script() != null and String(node.get_script().resource_path).ends_with("loading_screen.gd"):
			n += 1
	return n


func _shot(name: String) -> void:
	get_window().grab_focus()
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := dir + "/" + name + ".png"
	image.save_png(path)
	# Bild darf nicht einfarbig sein (Stichprobe aus 64 Punkten)
	var colors := {}
	for i in 64:
		var c := image.get_pixel(int(image.get_width() * ((i % 8) + 0.5) / 8.0), int(image.get_height() * ((i / 8) + 0.5) / 8.0))
		colors[c.to_html(false)] = true
	_check("Bild %s" % name, FileAccess.file_exists(path) and colors.size() > 4 and _loading_screens() == 0, "%dx%d, %d Farben, Ladebildschirme %d" % [image.get_width(), image.get_height(), colors.size(), _loading_screens()])


func _until_clear(seconds: float) -> bool:
	var left := seconds
	while left > 0.0 and _loading_screens() > 0:
		await _wait(0.2)
		left -= 0.2
	return _loading_screens() == 0


func _army(pid: int) -> Array:
	var army: Array = []
	for id in world.entities:
		var e: Dictionary = world.entities[id]
		if int(e.get("owner", -1)) == pid and String(e.get("kind", "")) == "unit" and String(e.get("type", "")) != "citizen":
			army.append(id)
	return army


func _run() -> void:
	# Absichtlich: neue Partie, waehrend die Startpartie noch aufgebaut wird. Bis 0.1 blieb dabei der alte
	# Ladebildschirm stehen (main.gd); seit 0.1.5 muss er verschwinden.
	Net.map_type = "plains"
	Net.map_seed = 7
	Net.start_epoch = 12
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 2, "normal")
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	var clear := await _until_clear(20.0)
	_check("Ladebildschirm verschwunden", clear, _loading_screens())
	await _wait(2.0)
	await _shot("01_partiebeginn_epoche12")
	var ids: Array = world._sorted_player_ids()
	var types := ["short_sword", "stinger_soldier", "panzer", "howitzer_cannon", "long_sword", "sherman"]
	var per := ceili(270.0 / ids.size())
	for pid in ids:
		world.players[pid]["pop_cap"] = 2000
		var front: Vector3 = world._player_center(pid).lerp(Vector3.ZERO, 0.55)
		var side := ceili(sqrt(per))
		for n in per:
			var spot := front + Vector3((n % side - side * 0.5) * 2.2, 0.0, (n / side - side * 0.5) * 2.2)
			spot.y = world._terrain_height(spot.x, spot.z)
			world._create_unit(String(types[n % types.size()]), pid, spot)
	world.camera_rig.position = world._player_center(ids[0]).lerp(Vector3.ZERO, 0.55)
	await _wait(3.0)
	await _shot("02_270_einheiten_bereit")
	world._toggle_diagnose()
	await _wait(2.0)
	await _shot("03_diagnoseanzeige_F9")
	_check("Diagnose zeigt Werte", world.diag != null and world.diag.report_text().contains("FPS"), "")
	world._toggle_diagnose()
	_check("Diagnose wieder aus", world.diag == null, "")
	for pid in ids:
		world._apply_attack_move(pid, _army(pid), Vector3.ZERO)
	world.camera_rig.position = Vector3.ZERO
	await _wait(12.0)
	await _shot("04_schlacht_mitte")
	world._toggle_diagnose()
	await _wait(2.0)
	await _shot("05_schlacht_mit_diagnose")
	world._toggle_diagnose()
	await _wait(12.0)
	await _shot("06_schlacht_spaeter")
	world._toggle_pause_menu()
	await _wait(1.0)
	await _shot("07_pausemenue")
	world._toggle_pause_menu()
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
