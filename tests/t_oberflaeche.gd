extends Node
# Version 0.2: Lobby und Ladebildschirm im sichtbaren Fenster bei einer Aufloesung (python3 tests/run.py oberflaeche).
# Prueft: Auswahlfelder zeigen den vollen Text, Lobby passt ins Fenster, Hintergrund fuellt das Fenster,
# Ladebildschirm-Texte liegen im Bild. Bilder nach SHOTDIR (Name enthaelt die Aufloesung).

var main: Node
var bad := 0
var dir := ""
var tag := ""


func _ready() -> void:
	if get_tree().root.has_meta("oberflaeche"):
		queue_free()
		return
	get_tree().root.set_meta("oberflaeche", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	dir = OS.get_environment("SHOTDIR")
	tag = OS.get_environment("EE_AUFLOESUNG")
	_run()


func _check(label: String, ok: bool, extra: Variant = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " [", tag, "] ", label, " ", str(extra))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	get_window().grab_focus()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir + "/oberflaeche_" + tag + "_" + name + ".png")


func _run() -> void:
	# Zurueck ins Hauptmenue (der Test haengt in der Welt)
	# Fenstergroesse selbst setzen: das Spiel startet sonst mit der gespeicherten Groesse/Vollbild
	var parts := tag.split("x")
	if parts.size() == 2:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		await _wait(0.8)
		get_window().size = Vector2i(int(parts[0]), int(parts[1]))
		get_window().position = Vector2i(20, 40)
		await _wait(1.0)
	if Net.has_session():
		Net.leave_session()
	# Hauptmenue 0.2: die Regeln stehen jetzt unter "Partie einrichten"
	main.menu_view = "setup"
	main._show_lobby()
	await _wait(1.5)
	var lobby: Node = get_tree().root.find_child("Lobby", true, false)
	_check("Lobby sichtbar", lobby != null)
	if lobby == null:
		_finish()
		return
	var view := get_viewport().get_visible_rect().size
	print("T MESSUNG [%s] Fenster %s, sichtbare Flaeche %s" % [tag, str(get_window().size), str(view)])
	# Auswahlfelder: voller Text des laengsten Eintrags passt hinein
	var cut: Array = []
	var outside: Array = []
	var slot_cut: Array = []
	for option in lobby.find_children("*", "OptionButton", true, false):
		var ob := option as OptionButton
		if not ob.is_visible_in_tree():
			continue
		if not (ob.get_parent() is GridContainer):
			# Felder der Spielertabelle: nur als Hinweis (Volksnamen werden dort seit jeher gekuerzt)
			var f := ob.get_theme_font("font")
			if f.get_string_size(ob.get_item_text(ob.selected), HORIZONTAL_ALIGNMENT_LEFT, -1, ob.get_theme_font_size("font_size")).x + 30.0 > ob.size.x:
				slot_cut.append(ob.get_item_text(ob.selected))
			continue
		var font := ob.get_theme_font("font")
		var font_size := ob.get_theme_font_size("font_size")
		for i in ob.item_count:
			var need := font.get_string_size(ob.get_item_text(i), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			if need + 30.0 > ob.size.x:
				cut.append("%s (%.0f > %.0f)" % [ob.get_item_text(i), need + 30.0, ob.size.x])
		var r := ob.get_global_rect()
		if r.end.x > view.x + 1.0 or r.position.x < -1.0:
			outside.append(ob.get_item_text(ob.selected))
	_check("Auswahlfelder (Einstellungen) zeigen den vollen Text", cut.is_empty(), cut)
	print("T HINWEIS [%s] gekuerzte Anzeige in der Spielertabelle: %s" % [tag, str(slot_cut)])
	_check("Auswahlfelder liegen im Fenster", outside.is_empty(), outside)
	var drop: OptionButton = lobby.get("drop_option")
	if drop != null:
		drop.select(1)
		print("T MESSUNG [%s] Verbindungsverlust-Feld %.0f px breit, Text '%s'" % [tag, drop.size.x, drop.get_item_text(1)])
	# Hintergrund deckt das ganze Fenster
	var back: Control = null
	for node in lobby.get_parent().find_children("*", "Control", true, false):
		if node.get_script() != null and String(node.get_script().resource_path).ends_with("backdrop.gd"):
			back = node
			break
	if back != null:
		var pic: Control = back.get("picture")
		var shown := Rect2(pic.global_position, pic.size)
		_check("Titelbild deckt das Fenster", shown.encloses(Rect2(Vector2.ZERO, view).grow(-1.0)), [shown, view])
		var seen := Rect2(-shown.position / shown.size, view / shown.size)
		print("T MESSUNG [%s] Titelbild sichtbarer Ausschnitt (Anteil des Bildes) x %.2f-%.2f, y %.2f-%.2f" % [tag, seen.position.x, seen.end.x, seen.position.y, seen.end.y])
	await _shot("lobby")
	# Ladebildschirm
	var notice: CanvasLayer = load("res://scripts/ui/loading_screen.gd").new()
	add_child(notice)
	await _wait(0.3)
	notice.call("progress", 0.45, Loc.t("Karte wird aufgebaut …"))
	await _wait(0.5)
	var label: Label = notice.get("step_label")
	var lr := label.get_global_rect()
	_check("Ladetext liegt im Fenster", Rect2(Vector2.ZERO, view).encloses(lr), [lr, view])
	var lback: Control = null
	for node in notice.find_children("*", "Control", true, false):
		if node.get_script() != null and String(node.get_script().resource_path).ends_with("backdrop.gd"):
			lback = node
	if lback != null:
		var pic: Control = lback.get("picture")
		var shown := Rect2(pic.global_position, pic.size)
		var seen := Rect2(-shown.position / shown.size, view / shown.size)
		print("T MESSUNG [%s] Ladebild sichtbarer Ausschnitt x %.2f-%.2f, y %.2f-%.2f" % [tag, seen.position.x, seen.end.x, seen.position.y, seen.end.y])
	await _shot("laden")
	notice.queue_free()
	_finish()


func _finish() -> void:
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
