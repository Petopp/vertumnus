extends Node
# Hauptmenue im sichtbaren Fenster (python3 tests/run.py menue).
# Bedienung ueber regulaere Godot-Eingabeereignisse: Mausklicks auf die Bildschirmposition des Knopfs und Tasten,
# beides ueber Viewport.push_input. Keine direkten Aufrufe der Knopf-Funktionen (Ausnahmen stehen als "T HINWEIS" da).
# EE_MENUE: erst | neustart | groessen | host | gast. Zwei Fenster stimmen sich ueber Dateien in EE_MENUE_SIGNALE ab.

const SaveGame := preload("res://scripts/game/save_game.gd")
const SAVE_SINGLE := "ee_test_menue_einzel"
const SAVE_LAN := "ee_test_menue_lan"

var part := ""
var bad := 0
var shots := ""
var signals := ""
var main: Node


func _ready() -> void:
	part = OS.get_environment("EE_MENUE")
	shots = OS.get_environment("SHOTDIR")
	signals = OS.get_environment("EE_MENUE_SIGNALE")
	main = get_parent()
	_start.call_deferred()


func _start() -> void:
	await _resize(OS.get_environment("EE_AUFLOESUNG") if OS.has_environment("EE_AUFLOESUNG") else "1280x720")
	match part:
		"erst": await _first()
		"neustart": await _restart()
		"groessen": await _sizes()
		"host": await _host()
		"gast": await _guest()
	print("T Fehler gesamt ", bad)
	await _wait(0.5)
	QuitGuard.shutdown()


# ---------------------------------------------------------------- Werkzeuge

func _check(label: String, ok: bool, extra: Variant = "") -> bool:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " [", part, "] ", label, " ", extra)
	return ok


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if test.call():
			return true
		await get_tree().process_frame
	return test.call()


func _resize(text: String) -> void:
	var parts := text.split("x")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	for attempt in 8:
		await _wait(0.4)
		get_window().size = Vector2i(int(parts[0]), int(parts[1]))
		get_window().position = {"erst": Vector2i(20, 40), "neustart": Vector2i(20, 40), "host": Vector2i(160, 130), "gast": Vector2i(300, 220)}.get(part, Vector2i(440, 60))
		await _wait(0.2)
		if get_window().size == Vector2i(int(parts[0]), int(parts[1])):
			break


func _shot(name: String) -> void:
	# Selbst zeichnen lassen: ein verdecktes oder minimiertes Fenster liefert sonst nie ein frame_post_draw
	for i in 3:
		await get_tree().process_frame
		RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(shots.path_join("menue_" + name + ".png"))


func _mouse(point: Vector2, times: int = 1) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	get_viewport().push_input(move, true)
	for i in times:
		for down in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.double_click = down and i > 0
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			event.position = point
			event.global_position = point
			get_viewport().push_input(event, true)


func _click(control: Control, times: int = 1) -> void:
	if control == null or not control.is_visible_in_tree():
		_check("Klickziel sichtbar", false, str(control))
		return
	var up: Node = control.get_parent()
	while up != null:
		if up is ScrollContainer:
			up.ensure_control_visible(control)
			await get_tree().process_frame
			await get_tree().process_frame
		up = up.get_parent()
	var point := control.get_global_rect().get_center()
	# Knoepfe in Dialogen: Lage des eingebetteten Fensters dazurechnen
	var window := control.get_window()
	if window != get_window():
		point += Vector2(window.position)
	_mouse(point, times)
	await get_tree().process_frame
	await get_tree().process_frame


func _key(code: Key, unicode: int = 0) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.unicode = unicode
		event.pressed = down
		get_viewport().push_input(event, true)
	await get_tree().process_frame
	await get_tree().process_frame


func _type(edit: LineEdit, text: String) -> void:
	await _click(edit)
	await _key(KEY_END)
	for i in edit.text.length():
		await _key(KEY_BACKSPACE)
	for i in text.length():
		await _key(KEY_NONE, text.unicode_at(i))


func _pick(option: OptionButton, index: int) -> void:
	"""Auswahlfeld mit Klick oeffnen und mit Pfeiltasten und Enter waehlen."""
	await _click(option)
	await _wait(0.2)
	var popup := option.get_popup()
	_check("Auswahlliste offen", popup.visible)
	for i in 40:
		if popup.get_focused_item() == index:
			break
		await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _wait(0.2)


func _find(text: String, root: Node = null) -> Button:
	for node in (root if root != null else main).find_children("*", "Button", true, false):
		if node.is_visible_in_tree() and node.text == Loc.t(text):
			return node
	return null


func _menu_on(page: String) -> bool:
	return main.menu != null and main.menu.page == page and main.lobby == null and main.world == null


func _worlds() -> int:
	var count := 0
	for child in main.get_children():
		if child.get_script() == main.WorldScript and not child.is_queued_for_deletion():
			count += 1
	return count


func _loading() -> bool:
	return main.get_children().any(func(c): return c.get_script() == main.LoadingScript and not c.is_queued_for_deletion())


func _world_ready(seconds: float = 150.0) -> bool:
	return await _until(func(): return main.world != null and is_instance_valid(main.world) and main.world.setup_done and not _loading(), seconds)


func _leave_world() -> void:
	"""Wie ein Spieler: Esc-Menue oeffnen und "Zum Hauptmenue" anklicken."""
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	var button := _find("Zum Hauptmenü")
	if button == null:
		await _key(KEY_ESCAPE)
		await _wait(0.4)
		button = _find("Zum Hauptmenü")
	if _check("Spielmenue mit 'Zum Hauptmenue'", button != null):
		await _click(button)
	await _until(func(): return main.world == null and (main.menu != null or main.lobby != null), 10.0)


func _computers() -> int:
	return Net.slots.filter(func(s): return String(s["state"]) == "ai").size()


func _load_row(title: String) -> Button:
	"""Knopf "Laden" in der Zeile des eigenen Testspielstands."""
	for label in main.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text.begins_with(title + "   |"):
			return _find("Laden", label.get_parent())
	return null


func _drop_saves(title: String) -> void:
	for entry in SaveGame.list():
		if String(entry.get("name", "")) == title:
			SaveGame.remove(String(entry["path"]))


func _flag(name: String) -> void:
	FileAccess.open(signals.path_join(name), FileAccess.WRITE).store_string("1")


func _await_flag(name: String, seconds: float = 180.0) -> bool:
	return _check("Signal '%s' vom anderen Fenster" % name,
		await _until(func(): return FileAccess.file_exists(signals.path_join(name)), seconds))


func _overflow(root: Node) -> Array:
	"""Sichtbare Bedienelemente ausserhalb des Fensters oder mit abgeschnittenem Text."""
	var view := get_viewport().get_visible_rect().grow(1.0)
	var wrong: Array = []
	for node in root.find_children("*", "Control", true, false):
		if not node.is_visible_in_tree() or not (node is BaseButton or node is LineEdit or node is Label):
			continue
		var rolls := false
		var sideways := false
		var up: Node = node.get_parent()
		while up != null:
			if up is ScrollContainer:
				rolls = true
				sideways = sideways or up.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
			up = up.get_parent()
		var rect: Rect2 = node.get_global_rect()
		if (not sideways and (rect.position.x < view.position.x or rect.end.x > view.end.x)) or (not rolls and not view.encloses(rect)):
			wrong.append("ausserhalb: %s %s" % [node.get("text"), rect])
		if node is Button and not node is OptionButton and node.size.x + 0.5 < node.get_combined_minimum_size().x:
			wrong.append("Text zu lang: " + node.text)
	return wrong


# ---------------------------------------------------------------- Erster Start, Einrichten, Laden, Nebenaktionen

func _first() -> void:
	await _wait(1.0)
	var menu: Control = main.menu
	if not _check("Programmstart zeigt die Startseite", _menu_on("start")):
		return
	var names: Array = []
	for key in ["quick", "setup", "mp", "load"]:
		names.append(menu.buttons[key].text)
	_check("vier Hauptaktionen", names == ["Schnellspiel", "Partie einrichten", "Mehrspieler", "Spiel laden"], names)
	_check("keine IP-Eingabe auf der Startseite", menu.ip_edit == null)
	print("T MESSUNG Zusammenfassung erster Start: ", menu.summary_label.text.replace("\n", " // "))
	_check("Standard: Kontinental, 1 KI, Normal", menu.summary_label.text.begins_with("Kontinental · 1 KI · Normal"))
	await _shot("startseite_1280x720")

	# Nebenaktionen
	await _click(menu.buttons["options"])
	await _wait(0.3)
	var options := menu.get_children().filter(func(c): return c.get_script() == menu.OptionsMenuScript)
	_check("Optionen offen", options.size() == 1)
	await _key(KEY_ESCAPE)
	await _wait(0.3)
	_check("Optionen mit Esc zu, Startseite bleibt", _menu_on("start") and not menu.get_children().any(func(c): return c.get_script() == menu.OptionsMenuScript))
	await _click(menu.buttons["extras"])
	_check("Extras offen", _menu_on("extras"))
	await _click(menu.buttons["back"])
	_check("Extras zurueck", _menu_on("start"))
	await _click(menu.buttons["extras"])
	await _click(menu.buttons["gallery"])
	await _wait(1.5)
	_check("Gebaeude-Schau offen", main.gallery != null and main.menu == null)
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check("Gebaeude-Schau zurueck zur Startseite", main.gallery == null and _menu_on("start"))
	menu = main.menu
	await _click(menu.buttons["extras"])
	await _click(menu.buttons["citizens"])
	await _wait(1.5)
	_check("Buerger-Schau offen, 15 Epochen mit Mann und Frau", main.gallery != null and main.menu == null and main.gallery.entries[-1]["row"] == 29)
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check("Buerger-Schau zurueck zur Startseite", main.gallery == null and _menu_on("start"))
	menu = main.menu
	await _click(menu.buttons["extras"])
	await _click(menu.buttons["soldiers"])
	await _wait(1.5)
	_check("Soldaten-Schau offen, 49 Einheiten und 7 Soldatinnen", main.gallery != null and main.gallery.entries.size() == 56 * 4
		and main.gallery.entries.all(func(e): return String(e["path"]).contains("soldier_") and e["visual"].animation_player != null))
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check("Soldaten-Schau zurueck zur Startseite", main.gallery == null and _menu_on("start"))
	menu = main.menu
	await _click(menu.buttons["quit"])
	await _wait(0.3)
	var dialog: ConfirmationDialog = QuitGuard._dialog
	if _check("Beenden fragt nach", dialog != null and dialog.visible):
		await _click(dialog.get_cancel_button())
		await _wait(0.3)
		_check("Beenden abgebrochen, Spiel laeuft weiter", QuitGuard._dialog == null and _menu_on("start"))

	# Schnellspiel: Doppelklick
	var starts := [0]
	var count := func(_config): starts[0] += 1
	Net.game_started.connect(count)
	await _click(menu.buttons["quick"], 2)
	var most := 0
	var end := Time.get_ticks_msec() + 150000
	while Time.get_ticks_msec() < end and not (main.world != null and main.world.setup_done and not _loading()):
		most = maxi(most, _worlds())
		await get_tree().process_frame
	await _wait(1.0)
	_check("Doppelklick: genau ein Start, eine Welt", starts[0] == 1 and maxi(most, _worlds()) == 1, [starts[0], most, _worlds()])
	_check("Ladebildschirm verschwunden", not _loading())
	if not _check("Schnellspiel laeuft: ich und 1 KI", main.world != null and main.world.setup_done and main.world.players.size() == 2):
		return
	var before: float = main.world.game_time if "game_time" in main.world else 0.0
	await _wait(3.0)
	print("T MESSUNG Objekte nach 3 s: ", main.world.entities.size(), ", Spielzeit ", before, " -> ", main.world.game_time if "game_time" in main.world else 0.0)
	_check("Startbevoelkerung vorhanden", main.world.entities.size() >= 4)
	await _shot("schnellspiel_1280x720")
	await _leave_world()
	_check("nach lokaler Partie Startseite", _menu_on("start"))

	# Partie einrichten: Karte, Epoche, zweite KI
	await _click(main.menu.buttons["setup"])
	await _wait(0.5)
	var lobby: Control = main.lobby
	if not _check("Partie einrichten offen", lobby != null and main.menu == null):
		return
	_check("Einrichtung ohne LAN-Aktionen", not lobby.start_button.visible and not lobby.ready_button.visible and not lobby.load_button.visible and not lobby.ip_edit.visible and lobby.skirmish_button.visible)
	await _pick(lobby.map_option, lobby.MapShape.TYPES.find("plains"))
	_check("Karte mit Tastatur gewaehlt", Net.map_type == "plains", Net.map_type)
	await _pick(lobby.first_epoch, 2)
	_check("Startepoche gewaehlt", Net.start_epoch == 3, Net.start_epoch)
	await _pick(lobby.stock_option, 2)
	await _click(lobby.slot_table.add_ai_button)
	await _wait(0.3)
	_check("zweite KI per Knopf", _computers() == 2)
	await _shot("partie_einrichten_1280x720")
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	_check("Esc fuehrt zurueck zur Startseite", _menu_on("start"))
	_check("Zusammenfassung zeigt die eigene Einrichtung", main.menu.summary_label.text.begins_with("Ebenen · 2 KI · Normal") or main.menu.summary_label.text.begins_with(Loc.t(MapTitle()) + " · 2 KI · Normal"), main.menu.summary_label.text.replace("\n", " // "))
	await _click(main.menu.buttons["setup"])
	await _wait(0.4)
	_check("Einrichtung unveraendert", main.lobby.map_option.selected == main.lobby.MapShape.TYPES.find("plains") and _computers() == 2)
	await _click(main.lobby.back_button)
	await _wait(0.4)
	_check("Zurueck-Knopf", _menu_on("start"))
	await _click(main.menu.buttons["setup"])
	await _wait(0.4)
	await _click(main.lobby.skirmish_button, 2)
	if not _check("Start aus Partie einrichten", await _world_ready()):
		return
	await _wait(0.5)
	_check("Welt wie eingerichtet", String(main.world.config.get("map", "")) == "plains" and main.world.players.size() == 3 and int(main.world.config.get("start_epoch", 0)) == 3 and float(main.world.config.get("start_resources", 0)) == 2.0 and _worlds() == 1,
		[main.world.config.get("map"), main.world.players.size(), main.world.config.get("start_epoch"), main.world.config.get("start_resources")])
	_drop_saves(SAVE_SINGLE)
	_check("eigener Testspielstand geschrieben", main.world._write_save(SAVE_SINGLE, ""))
	var objects: int = main.world.entities.size()
	await _leave_world()
	_check("nach eingerichteter Partie Startseite", _menu_on("start"))

	# Spiel laden ueber die Startseite
	await _click(main.menu.buttons["load"])
	await _wait(0.4)
	await _shot("spiel_laden_1280x720")
	await _click(_find("options_close"))
	await _wait(0.3)
	_check("Laden schliessen: Startseite", _menu_on("start"))
	await _click(main.menu.buttons["load"])
	await _wait(0.4)
	var row := _load_row(SAVE_SINGLE)
	if _check("Testspielstand in der Liste", row != null):
		await _click(row)
		_check("Testspielstand geladen", await _world_ready())
		await _wait(0.5)
		_check("geladene Partie wie gespeichert", main.world.players.size() == 3 and String(main.world.config.get("map", "")) == "plains", [objects, main.world.entities.size()])
		_check("Ladebildschirm nach Laden weg", not _loading())
		await _leave_world()
	_drop_saves(SAVE_SINGLE)
	_check("nach geladener Partie Startseite, Einstellungen erhalten", _menu_on("start") and Net.map_type == "plains" and _computers() == 2)


func MapTitle() -> String:
	return preload("res://scripts/game/map_shape.gd").TITLES["plains"]


# ---------------------------------------------------------------- Neuer Programmstart

func _restart() -> void:
	await _wait(1.0)
	var text: String = main.menu.summary_label.text
	_check("Zusammenfassung nach Neustart", text.begins_with(Loc.t(MapTitle()) + " · 2 KI · Normal") and text.contains(GameData.epoch_name(3)), text.replace("\n", " // "))
	# Tastatur: Schnellspiel hat den Fokus, Enter startet
	_check("Schnellspiel hat den Tastaturfokus", main.menu.buttons["quick"].has_focus())
	await _key(KEY_ENTER)
	if _check("Schnellspiel mit Enter", await _world_ready()):
		_check("Partie wie Zusammenfassung", String(main.world.config.get("map", "")) == "plains" and main.world.players.size() == 3 and int(main.world.config.get("start_epoch", 0)) == 3)
		await _leave_world()
	# Nicht startbare Aufstellung: alle Computerplaetze ueber die Einrichtung schliessen
	await _click(main.menu.buttons["setup"])
	await _wait(0.4)
	for index in 8:
		if String(Net.slots[index]["state"]) == "ai":
			Net.request_slot(index, "state", "closed")
	print("T HINWEIS Computerplaetze ueber Net.request_slot geschlossen (wie die Auswahl in der Tabelle)")
	await _wait(0.2)
	await _click(main.lobby.back_button)
	await _wait(0.4)
	await _click(main.menu.buttons["quick"])
	await _wait(0.6)
	_check("Schnellspiel ohne Gegner oeffnet Partie einrichten mit Meldung", main.lobby != null and main.world == null and main.lobby.status_label.text.contains("mindestens zwei Spieler"), main.lobby.status_label.text if main.lobby != null else "")
	await _shot("schnellspiel_nicht_moeglich")


# ---------------------------------------------------------------- Fenstergroessen

func _sizes() -> void:
	for res in ["1280x720", "1920x1080", "1024x768", "2560x1080", "800x1000"]:
		await _resize(res)
		await _wait(0.5)
		_check(res + ": Fenstergroesse gesetzt", "%dx%d" % [get_window().size.x, get_window().size.y] == res, get_window().size)
		await _views(res)
	# Groesste Bedienoberflaeche (Optionen erlauben bis 1,8)
	await _resize("1280x720")
	get_tree().root.content_scale_factor = 1.8
	await _wait(0.4)
	await _views("1280x720_groesse180")
	get_tree().root.content_scale_factor = 1.0
	# Andere Sprachen (nur im Speicher, die gespeicherte Wahl bleibt)
	for code in ["en", "fr", "es"]:
		_language(code)
		await _wait(0.3)
		await _views("1280x720_" + code, false)


func _language(code: String) -> void:
	Loc.load_language(code)
	_check("Sprache " + code, Loc.t("Schnellspiel") != "Schnellspiel", Loc.t("Schnellspiel"))


func _views(tag: String, pictures: bool = true) -> void:
	var view := get_viewport().get_visible_rect().size
	for page in ["start", "mp", "join", "join_net", "relay", "extras"]:
		main.show_view(page)
		await _wait(0.35)
		var menu: Control = main.menu
		var wrong := _overflow(menu)
		_check("%s %s: alles im Fenster, Texte ganz" % [tag, page], wrong.is_empty(), wrong)
		_check("%s: Seite %s offen" % [tag, page], menu.page == page)
		var rect: Rect2 = menu.panel.get_global_rect()
		_check("%s %s: Feld im Fenster" % [tag, page], Rect2(Vector2.ZERO, view).grow(1.0).encloses(rect), rect)
		if page == "start":
			for node in menu.get_children():
				if node.get_script() == menu.BackdropScript:
					var pic: Control = node.picture
					var ratio: float = pic.texture.get_size().aspect()
					_check(tag + ": Hintergrund proportional und deckend", absf(pic.size.aspect() - ratio) < 0.01 and Rect2(pic.global_position, pic.size).grow(1.0).encloses(Rect2(Vector2.ZERO, view)))
			var pixel: float = menu.summary_label.get_theme_font_size("font_size") * get_window().size.x / view.x
			_check(tag + ": kleinste Schrift lesbar (ab 11 Bildpunkte)", pixel >= 11.0, "%.1f" % pixel)
			print("T MESSUNG %s Menuefeld ab %.0f %% der Breite, rollbar: %s" % [tag, 100.0 * rect.position.x / view.x, menu.column.size.y > menu.scroll.size.y + 1.0])
		if pictures and page in ["start", "mp", "join_net", "relay"]:
			await _shot("groesse_%s_%s" % [tag, page])
	main.show_view("setup")
	await _wait(0.4)
	var wrong := _overflow(main.lobby)
	_check(tag + " Partie einrichten: alles im Fenster, Texte ganz", wrong.is_empty(), wrong)
	var bar: Rect2 = main.lobby.get_node("Leiste").get_global_rect()
	_check(tag + " Partie einrichten: Leiste ganz im Fenster, neben der Tabelle", bar.end.x <= view.x - 20.0 and bar.position.x >= main.lobby.slot_table.get_global_rect().end.x - 1.0, [bar, main.lobby.slot_table.get_global_rect()])
	if pictures:
		await _shot("groesse_%s_einrichten" % tag)
	# Lobby einer Internetpartie: Code und Kopierknopf (ohne Vermittler, der Code ist gesetzt)
	# Eigener Port: der Teil "lan" laeuft gleichzeitig und braucht 27100
	var peer := ENetMultiplayerPeer.new()
	_check(tag + " Internet-Lobby eroeffnet", peer.create_server(27190, 7) == OK)
	multiplayer.multiplayer_peer = peer
	Net.is_host = true
	Net.internet = true
	Net.relay.code = "ABCDEF"
	for up in [false, true]:
		Net.relay_up = up
		main.show_view("mp")
		await _wait(0.4)
		wrong = _overflow(main.lobby)
		_check("%s Internet-Lobby (Vermittler verbunden: %s): alles im Fenster, Texte ganz" % [tag, up], wrong.is_empty(), wrong)
	_check(tag + " Internet-Lobby: Code und Kopierknopf", main.lobby.slot_table.copy_button.visible and main.lobby.slot_table.address.text.contains("ABC-DEF"))
	if pictures:
		await _shot("groesse_%s_internet" % tag)
	Net.leave_session()
	await _wait(0.3)


# ---------------------------------------------------------------- Zwei Fenster

func _host() -> void:
	await _await_flag("gast_fehlversuch", 120.0)
	await _click(main.menu.buttons["mp"])
	_check("Mehrspielerauswahl", _menu_on("mp") and main.menu.ip_edit == null and _find("Spiel erstellen") != null and _find("Spiel beitreten") != null)
	await _shot("mehrspieler_1280x720")
	await _type(main.menu.name_edit, "Anna")
	await _click(main.menu.buttons["host"])
	await _wait(0.6)
	var lobby: Control = main.lobby
	if not _check("Gastgeber-Lobby offen", lobby != null and Net.in_lan() and Net.is_host):
		return
	_check("Name uebernommen", String(Net.slots[0]["name"]) == "Anna", Net.slots[0]["name"])
	_check("Gastgeber sieht Starten, Laden, Verlassen", lobby.start_button.visible and lobby.load_button.visible and lobby.back_button.text == "Lobby verlassen" and not lobby.ready_button.visible and not lobby.skirmish_button.visible and not lobby.name_edit.visible)
	_check("eigene IP-Adresse sichtbar", lobby.slot_table.address.text != "")
	_check("Regeln aenderbar", not lobby.map_option.disabled)
	_flag("offen")
	_check("Gast in der Lobby", await _until(func(): return _guest_slot() >= 0, 60.0))
	await _wait(0.4)
	_check("ohne Bereitmeldung kein Start", lobby.start_button.disabled)
	await _await_flag("gast_verlassen")
	_check("Platz nach Verlassen frei", await _until(func(): return _guest_slot() < 0, 10.0))
	_flag("wieder_offen")
	_check("Gast wieder da", await _until(func(): return _guest_slot() >= 0, 60.0))
	await _pick(lobby.map_option, lobby.MapShape.TYPES.find("highlands"))
	_flag("karte")
	_check("Gast bereit", await _until(func(): return _guest_slot() >= 0 and bool(Net.slots[_guest_slot()]["ready"]), 60.0))
	await _wait(0.3)
	await _shot("lobby_gastgeber_1280x720")
	await _click(lobby.start_button)
	await _wait(1.2)
	_check("Countdown laeuft", Net.countdown > 0.0 and lobby.start_button.text.begins_with("Start in"), lobby.start_button.text)
	await _click(lobby.start_button)
	await _wait(0.3)
	_check("Countdown abgebrochen", Net.countdown < 0.0 and main.world == null)
	_flag("abgebrochen")
	await _wait(1.0)
	await _click(lobby.start_button)
	if not _check("Partie beim Gastgeber gestartet", await _world_ready()):
		return
	_check("Karte wie gewaehlt", String(main.world.config.get("map", "")) == "highlands")
	await _await_flag("gast_im_spiel")
	_drop_saves(SAVE_LAN)
	_check("LAN-Testspielstand geschrieben", main.world._write_save(SAVE_LAN, ""))
	await _leave_world()
	_check("nach LAN-Partie Mehrspielerauswahl", _menu_on("mp"))
	await _wait(1.0)
	await _click(main.menu.buttons["host"])
	await _wait(0.6)
	lobby = main.lobby
	if not _check("Lobby erneut eroeffnet", lobby != null and Net.is_host):
		return
	_check("LAN-Lobby gemerkt (Hochland)", Net.map_type == "highlands", Net.map_type)
	_flag("zweite_lobby")
	_check("Gast fuer Laden da", await _until(func(): return _guest_slot() >= 0, 60.0))
	await _wait(0.5)
	await _click(lobby.load_button)
	await _wait(0.4)
	var row := _load_row(SAVE_LAN)
	if _check("LAN-Spielstand in der Liste", row != null):
		await _click(row)
		await _wait(0.5)
		var confirm := _find("So laden")
		if _check("Zuordnung der Voelker", confirm != null and not confirm.disabled):
			await _click(confirm)
			_check("LAN-Spielstand beim Gastgeber geladen", await _world_ready())
			await _await_flag("gast_geladen")
			await _leave_world()
	_drop_saves(SAVE_LAN)
	await _wait(0.5)
	_check("wieder Mehrspielerauswahl", _menu_on("mp"))
	await _click(main.menu.buttons["host"])
	await _wait(0.6)
	_flag("dritte_lobby")
	_check("Gast in dritter Lobby", await _until(func(): return _guest_slot() >= 0, 60.0))
	await _wait(0.5)
	get_tree().root.content_scale_factor = 1.8
	await _wait(0.4)
	var bar: Rect2 = main.lobby.get_node("Leiste").get_global_rect()
	var table: Rect2 = main.lobby.slot_table.get_global_rect()
	_check("Gastgeber-Lobby bei 180 %: nichts ueberlappt", bar.end.x <= get_viewport().get_visible_rect().size.x and bar.position.x >= table.end.x - 1.0, [bar, table])
	await _shot("lobby_gastgeber_groesse180")
	get_tree().root.content_scale_factor = 1.0
	await _wait(0.3)
	await _click(main.lobby.back_button)
	await _wait(0.5)
	_check("Gastgeber verlaesst: Mehrspielerauswahl", _menu_on("mp") and not Net.in_lan())
	await _click(main.menu.buttons["back"])
	_check("Einzelspiel des Gastgebers unveraendert", _menu_on("start") and main.menu.summary_label.text.begins_with("Kontinental · 1 KI · Normal"), main.menu.summary_label.text.replace("\n", " // "))
	await _await_flag("gast_fertig", 60.0)


func _guest_slot() -> int:
	for i in range(1, Net.slots.size()):
		if String(Net.slots[i]["state"]) == "human":
			return i
	return -1


func _join() -> bool:
	if main.menu.page == "mp":
		await _click(main.menu.buttons["join"])
	await _click(main.menu.buttons["connect"])
	return await _until(func(): return main.lobby != null and Net.my_slot() >= 0, 30.0)


func _guest() -> void:
	await _wait(0.5)
	# Eigene Einzelspiel-Einrichtung, die das Beitreten ueberstehen muss
	await _click(main.menu.buttons["setup"])
	await _wait(0.4)
	await _pick(main.lobby.map_option, main.lobby.MapShape.TYPES.find("forest"))
	await _click(main.lobby.slot_table.add_ai_button)
	await _wait(0.2)
	await _click(main.lobby.back_button)
	await _wait(0.4)
	var own: String = main.menu.summary_label.text
	print("T MESSUNG Einzelspiel des Gasts: ", own.replace("\n", " // "))
	await _click(main.menu.buttons["mp"])
	await _type(main.menu.name_edit, "Ben")
	_check("vor dem Beitreten keine IP-Abfrage", main.menu.ip_edit == null)
	await _click(main.menu.buttons["join"])
	_check("IP-Abfrage beim Beitreten", _menu_on("join") and main.menu.ip_edit != null and main.menu.ip_edit.is_visible_in_tree())
	await _type(main.menu.ip_edit, "")
	await _click(main.menu.buttons["connect"])
	_check("leere Adresse: Hinweis", _menu_on("join") and main.menu.status_label.text != "", main.menu.status_label.text)
	await _type(main.menu.ip_edit, "127.0.0.1")
	var since := Time.get_ticks_msec()
	await _click(main.menu.buttons["connect"])
	await _wait(0.4)
	_check("Verbindungsaufbau sichtbar, abbrechbar", main.lobby != null and main.lobby.back_button.visible and not main.lobby.ready_button.visible)
	_check("kein Gastgeber: zurueck beim Beitreten mit Meldung", await _until(func(): return _menu_on("join"), 70.0) and main.menu.status_label.text.contains("127.0.0.1"), main.menu.status_label.text if main.menu != null else "")
	print("T MESSUNG Meldung nach %.1f s" % ((Time.get_ticks_msec() - since) / 1000.0))
	await _shot("beitreten_fehler")
	_flag("gast_fehlversuch")
	await _await_flag("offen")
	if not _check("beigetreten", await _join()):
		return
	await _wait(0.4)
	var lobby: Control = main.lobby
	_check("Gast sieht Bereit und Verlassen, nicht Starten oder Laden", lobby.ready_button.visible and lobby.back_button.text == "Lobby verlassen" and not lobby.start_button.visible and not lobby.load_button.visible and not lobby.preview_button.visible and not lobby.skirmish_button.visible and not lobby.name_edit.visible)
	_check("Regeln sichtbar, nicht aenderbar", lobby.map_option.is_visible_in_tree() and lobby.map_option.disabled)
	await _key(KEY_ESCAPE)
	_check("Esc verlaesst die Lobby nicht", Net.in_lan() and main.lobby != null)
	await _click(lobby.back_button)
	await _wait(0.4)
	_check("Lobby verlassen: Mehrspielerauswahl", _menu_on("mp") and not Net.in_lan())
	_flag("gast_verlassen")
	await _await_flag("wieder_offen")
	_check("erneut beigetreten", await _join())
	lobby = main.lobby
	await _await_flag("karte")
	_check("neue Karte kommt an", await _until(func(): return lobby.map_option.selected == lobby.MapShape.TYPES.find("highlands"), 5.0))
	await _click(lobby.ready_button)
	_check("Bereit gemeldet", await _until(func(): return Net.my_slot() >= 0 and bool(Net.slots[Net.my_slot()]["ready"]) and lobby.ready_button.text == "Bereit gemeldet", 5.0))
	await _shot("lobby_gast_1280x720")
	_check("Countdown beim Gast sichtbar", await _until(func(): return lobby.status_label.text.begins_with("Start in"), 20.0), lobby.status_label.text)
	await _await_flag("abgebrochen")
	_check("Abbruch beim Gast sichtbar", await _until(func(): return lobby.status_label.text.contains("abgebrochen"), 5.0), lobby.status_label.text)
	if not _check("Partie beim Gast gestartet", await _world_ready()):
		return
	_check("eine Welt, kein Ladebildschirm", _worlds() == 1 and not _loading())
	_flag("gast_im_spiel")
	_check("Gastgeber beendet: Menue mit Meldung", await _until(func(): return _menu_on("mp"), 60.0) and main.menu.status_label.text != "", main.menu.status_label.text if main.menu != null else "")
	await _await_flag("zweite_lobby")
	_check("fuer Laden beigetreten", await _join())
	_check("LAN-Spielstand beim Gast geladen", await _world_ready())
	await _wait(0.5)
	_check("nach Laden eine Welt, kein Ladebildschirm", _worlds() == 1 and not _loading())
	_flag("gast_geladen")
	_check("wieder Menue", await _until(func(): return _menu_on("mp"), 60.0))
	await _await_flag("dritte_lobby")
	_check("dritter Beitritt", await _join())
	_check("Gastgeber schliesst Lobby: Meldung beim Gast", await _until(func(): return main.menu != null, 30.0) and main.menu.status_label.text.contains("Lobby"), main.menu.status_label.text if main.menu != null else "")
	while main.menu != null and main.menu.page != "start":
		await _click(main.menu.buttons["back"])
	_check("eigenes Einzelspiel nach Mehrspieler unveraendert", main.menu.summary_label.text == own, main.menu.summary_label.text.replace("\n", " // "))
	_flag("gast_fertig")
