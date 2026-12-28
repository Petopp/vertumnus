extends Node
# Lobby im sichtbaren Fenster: Gastgeber und Mitspieler als zwei Prozesse (python3 tests/run.py lobby).
# Gastgeber: Tabelle im Menue einrichten, eroeffnen, Mitspieler abwarten, sperren, starten.
# Mitspieler: beitreten, doppelte Farbe versuchen, Farbe/Team waehlen, bereit, gesperrte Aenderung versuchen.

const Teams := preload("res://scripts/game/teams.gd")

var role := "host"
var bad := 0
var shots := ""
var _guest_id := 0


func _ready() -> void:
	if get_tree().root.has_meta("lobby_test"):
		queue_free()
		return
	get_tree().root.set_meta("lobby_test", true)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lobby-test="):
			role = arg.get_slice("=", 1)
	shots = ProjectSettings.globalize_path("res://").path_join("../ergebnisse")
	DirAccess.make_dir_recursive_absolute(shots)
	_start.call_deferred()


func _start() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	if role == "host":
		await _host()
	else:
		await _client()
	print("T Fehler gesamt ", bad)
	await _wait(1.0)
	QuitGuard.shutdown()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " [", role, "] ", label, " ", extra)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(test: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		if test.call():
			return true
		await _wait(0.2)
		left -= 0.2
	return test.call()


func _shot(file: String) -> void:
	get_window().grab_focus()
	for attempt in 4:
		await _wait(0.25)
		await get_tree().process_frame
		var image := get_viewport().get_texture().get_image()
		if image == null or image.is_empty():
			continue
		var sample := image.duplicate() as Image
		sample.resize(32, 18)
		var darkest := 1.0
		var brightest := 0.0
		for y in sample.get_height():
			for x in sample.get_width():
				var light := sample.get_pixel(x, y).get_luminance()
				darkest = minf(darkest, light)
				brightest = maxf(brightest, light)
		if brightest - darkest < 0.08:
			continue
		_check("Bild " + file, image.save_png(shots.path_join(file)) == OK, str(image.get_size()))
		return
	_check("Kein auswertbares Bild " + file, false)


func _lobby() -> Node:
	return get_tree().root.get_node("Main/Lobby") if get_tree().root.has_node("Main/Lobby") else get_tree().root.find_child("Lobby", true, false)


func _main() -> Node:
	return get_tree().root.get_child(get_tree().root.get_child_count() - 2) if false else get_tree().current_scene


func _human_slot(not_id: int) -> int:
	for i in Net.slots.size():
		if String(Net.slots[i]["state"]) == "human" and int(Net.slots[i]["id"]) != not_id:
			return i
	return -1


# ---------------------------------------------------------------- Gastgeber

func _host() -> void:
	await _until(func(): return _lobby() != null and Net.slots.size() == 8, 15.0)
	var lobby := _lobby()
	lobby.name_edit.text = "Gastgeber"
	Net.update_local_player("Gastgeber")
	await _wait(0.5)
	_check("Menue: 8 Plaetze", Net.slots.size() == 8)
	_check("Menue: Platz 1 ich, Platz 2 Computer", String(Net.slots[0]["state"]) == "human" and String(Net.slots[1]["state"]) == "ai")

	# Doppelte Farbe wird abgelehnt
	var mine := int(Net.slots[0]["color"])
	Net.request_slot(1, "color", mine)
	_check("doppelte Farbe abgelehnt", int(Net.slots[1]["color"]) != mine, str(Net.slots[1]["color"]))
	Net.request_slot(0, "team", 1)
	Net.request_slot(1, "team", 1)
	Net.request_slot(2, "state", "closed")
	lobby.slot_table._add_computer()
	_check("Computer auf erstem offenen Platz (4)", String(Net.slots[3]["state"]) == "ai" and String(Net.slots[2]["state"]) == "closed")
	Net.request_slot(3, "difficulty", "hard")
	Net.request_slot(3, "team", 2)
	_check("KI-Stufe gesetzt", String(Net.slots[3]["difficulty"]) == "hard")
	var colors := {}
	for slot in Net.slots:
		if String(slot["state"]) in ["human", "ai"]:
			colors[int(slot["color"])] = true
	_check("alle Farben verschieden", colors.size() == 3, str(colors.keys()))
	await _wait(0.6)
	await _shot("lobby_menue.png")

	# Eroeffnen: Einrichtung bleibt erhalten
	lobby._on_host_pressed()
	await _wait(0.5)
	_check("LAN eroeffnet", Net.in_lan() and Net.is_host)
	_check("Einrichtung bleibt", String(Net.slots[1]["state"]) == "ai" and String(Net.slots[2]["state"]) == "closed" and String(Net.slots[3]["state"]) == "ai" and int(Net.slots[0]["id"]) == 1)

	var joined := await _until(func(): return _human_slot(1) >= 0, 40.0)
	_check("Mitspieler beigetreten", joined)
	if not joined:
		return
	var guest := _human_slot(1)
	_guest_id = int(Net.slots[guest]["id"])
	_check("Mitspieler auf erstem offenen Platz (5)", guest == 4, str(guest))
	var ready := await _until(func(): return bool(Net.slots[guest]["ready"]), 40.0)
	_check("Mitspieler bereit", ready)
	_check("Mitspieler: eigene Farbe, Team 1", not Net.color_taken(int(Net.slots[guest]["color"]), guest) and int(Net.slots[guest]["team"]) == 1)
	var pinged := await _until(func(): return int(Net.slots[guest]["ping"]) >= 0, 8.0)
	_check("Ping gemessen", pinged, str(Net.slots[guest]["ping"]))
	await _wait(0.5)
	await _shot("lobby_gastgeber.png")

	# Nur Groessen pruefen, die auf dem aktuellen Bildschirm Platz finden.
	get_window().mode = Window.MODE_WINDOWED
	await _wait(0.5)
	var available := DisplayServer.screen_get_size(get_window().current_screen)
	for size in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		if size.x > available.x or size.y > available.y:
			print("T Nicht verfuegbar ", size, " Bildschirm ", available)
			continue
		# Der Wechsel aus dem Vollbild braucht unter macOS etwas Zeit: Groesse bis zu 5 s lang erneut setzen
		var fits := false
		for _try in 10:
			get_window().mode = Window.MODE_WINDOWED
			get_window().size = size
			get_window().move_to_center()
			await _wait(0.5)
			if get_window().size == size:
				fits = true
				break
		_check("Fenstergroesse " + str(size), fits, str(get_window().size))
		await _shot("lobby_gastgeber_%dx%d.png" % [size.x, size.y])
	get_window().size = Vector2i(1600, 900)

	Net.set_settings_locked(true)
	# Mitspieler versucht jetzt, sein Volk zu aendern; danach meldet er sich mit Team 1 -> Team 1 bleibt
	await _wait(6.0)
	_check("gesperrt: Volk des Mitspielers unveraendert, weiter bereit", bool(Net.slots[guest]["ready"]))
	_check("Start moeglich", Net.start_problem() == "", Net.start_problem())
	lobby._on_start_pressed()
	var started := await _until(func(): return _main() != null and _main().get("world") != null and _main().world.setup_done, 120.0)
	_check("Partie gestartet", started)
	if not started:
		return
	var world: Node = _main().world
	_check("4 Spieler im Spiel", world.players.size() == 4, str(world.players.keys()))
	var ai_hard := int(Net.slots[3]["id"])
	_check("KI-Stufe im Spiel", world._ai_difficulty(ai_hard) == "hard", world._ai_difficulty(ai_hard))
	_check("Team 1: Gastgeber, KI 1, Mitspieler", Teams.members(world.players, 1).size() == 3, str(Teams.members(world.players, 1)))
	_check("Computer im LAN hat KI-Zustand", world.ai_state.has(ai_hard))
	# Offen lassen, bis der Mitspieler seine Pruefungen beendet hat und geht
	await _until(func(): return not world.players.has(_guest_id) or not multiplayer.get_peers().has(_guest_id), 150.0)


# ---------------------------------------------------------------- Mitspieler

func _client() -> void:
	await _until(func(): return _lobby() != null, 15.0)
	var lobby := _lobby()
	await _wait(2.5)
	lobby.name_edit.text = "Mitspieler"
	Net.update_local_player("Mitspieler")
	lobby._on_join_pressed()
	var seated := await _until(func(): return Net.my_slot() >= 0, 30.0)
	_check("Platz erhalten", seated)
	if not seated:
		return
	var me := Net.my_slot()
	var host_color := int(Net.slots[0]["color"])
	Net.request_slot(me, "color", host_color)
	await _wait(1.5)
	_check("Farbe des Gastgebers abgelehnt", int(Net.slots[me]["color"]) != host_color)
	var free := -1
	for color in 8:
		if not Net.color_taken(color):
			free = color
			break
	Net.request_slot(me, "color", free)
	await _until(func(): return int(Net.slots[me]["color"]) == free, 5.0)
	_check("freie Farbe angenommen", int(Net.slots[me]["color"]) == free)
	Net.request_slot(me, "team", 1)
	await _until(func(): return int(Net.slots[me]["team"]) == 1, 5.0)
	_check("Team 1 angenommen", int(Net.slots[me]["team"]) == 1)
	Net.request_slot(0, "team", 5)
	await _wait(1.0)
	_check("fremden Platz nicht aenderbar", int(Net.slots[0]["team"]) == 1)
	Net.request_slot(me, "ready", true)
	await _until(func(): return bool(Net.slots[me]["ready"]), 5.0)
	_check("bereit gemeldet", bool(Net.slots[me]["ready"]))
	await _shot("lobby_mitspieler.png")
	var locked := await _until(func(): return Net.settings_locked, 60.0)
	_check("Sperre kommt an", locked)
	var civ := String(Net.slots[me]["civ"])
	var other := "germany" if civ != "germany" else "france"
	Net.request_slot(me, "civ", other)
	await _wait(1.5)
	_check("gesperrt: Volk nicht aenderbar", String(Net.slots[me]["civ"]) == civ)
	await _shot("lobby_mitspieler_gesperrt.png")
	var started := await _until(func(): return _main() != null and _main().get("world") != null and _main().world.setup_done, 150.0)
	_check("Partie beim Mitspieler gestartet", started)
	if started:
		await _wait(3.0)
		_check("Mitspieler kennt 4 Spieler und Teams", _main().world.players.size() == 4 and Teams.members(_main().world.players, 1).size() == 3)
