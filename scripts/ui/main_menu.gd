extends Control

## Startseite: vier Hauptaktionen rechts, das Flusstal bleibt links frei. Unterseiten im selben Fenster:
## "mp" (Spiel erstellen/beitreten), "join" (IP-Eingabe), "join_net" (Code), "relay" (Adresse des Vermittlers), "extras" und "credits" (Quellen und Lizenzen). Partie einrichten und die LAN-Lobby
## sind die ausfuehrliche Ansicht in lobby.gd; gewechselt wird ueber main.gd show_view().

signal gallery_requested(which: String)

const UiSkin := preload("res://scripts/ui/ui_skin.gd")
const BackdropScript := preload("res://scripts/ui/backdrop.gd")
const OptionsMenuScript := preload("res://scripts/ui/options_menu.gd")
const LoadMenuScript := preload("res://scripts/ui/load_menu.gd")
const MapShape := preload("res://scripts/game/map_shape.gd")
const Credits := preload("res://scripts/ui/credits.gd")
const WIDTH := 430.0
const EDGE := 24.0

var page := "start"
var panel: PanelContainer
var scroll: ScrollContainer
var column: VBoxContainer
var status_label: Label
var ai_note: Label
# Knoepfe der aktuellen Seite nach Namen (quick, setup, mp, load, options, extras, quit, host, join, connect, host_net, join_net, connect_net, relay, save_relay, gallery, credits, back)
var buttons := {}
var summary_label: Label
var name_edit: LineEdit
var ip_edit: LineEdit
var code_edit: LineEdit
var relay_edit: LineEdit
var credits_text: RichTextLabel
var _busy := false
# In schmalen oder hohen Fenstern verkleinert die Bildschirmskalierung alles; das Menue gleicht das aus
var _zoom := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiSkin.make_theme(true)
	Net.prepare_single()
	AudioManager.stop_ambient()
	AudioManager.play_music("morgen_ueber_dem_tal.mp3", -6.0)
	_build_frame()
	resized.connect(_layout)
	Loc.language_changed.connect(_on_language_changed)
	# Internetpartie: solange der Vermittler sucht, bleibt diese Ansicht stehen; mit der Verbindung kommt die Lobby.
	# Nur solange sichtbar: das abgeloeste Menue lebt noch kurz und wuerde die Lobby sonst endlos neu aufbauen.
	Net.lobby_changed.connect(func():
		if visible and _busy and page == "join_net" and Net.in_lan():
			get_parent().show_view("join_net"))
	var notice := Net.pending_notice
	Net.pending_notice = ""
	show_page(page, notice)


func _on_language_changed() -> void:
	get_parent().call_deferred("reload_lobby")


func open_options() -> void:
	AudioManager.play_ui("click")
	add_child(OptionsMenuScript.new())


func _build_frame() -> void:
	var back = BackdropScript.new()
	back.setup(preload("res://assets/ui/backgrounds/flusstal_titel.png"))
	add_child(back)
	# Nur die rechte Seite abdunkeln, damit die Schrift lesbar ist und das Motiv links unveraendert bleibt
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.01, 0.02, 0.03, 0.0))
	gradient.set_color(1, Color(0.01, 0.02, 0.03, 0.72))
	var fade := GradientTexture2D.new()
	fade.gradient = gradient
	var shade := TextureRect.new()
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.anchor_left = 0.5
	add_child(shade)

	ai_note = Label.new()
	ai_note.text = Loc.t("Mit Unterstützung von KI erstellt")
	ai_note.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82, 0.9))
	ai_note.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.75))
	ai_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ai_note)

	panel = PanelContainer.new()
	var style := UiSkin.stone_panel_style()
	style.bg_color.a = 0.66
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	column.minimum_size_changed.connect(func(): _layout.call_deferred())
	scroll.add_child(column)


func _layout() -> void:
	"""Feld rechts, etwas unter der Mitte (dort ist das Bild dunkel) und nie hoeher als das Fenster (dann laesst es sich rollen)."""
	if panel == null:
		return
	var zoom := _wanted_zoom()
	if not is_equal_approx(zoom, _zoom) and not buttons.is_empty():
		_rebuild()
		return
	ai_note.add_theme_font_size_override("font_size", roundi(16 * _zoom))
	ai_note.add_theme_constant_override("outline_size", roundi(5 * _zoom))
	ai_note.size = ai_note.get_combined_minimum_size()
	ai_note.position = Vector2(EDGE, size.y - ai_note.size.y - EDGE * 0.6)
	var width := minf(WIDTH * _zoom, size.x - 2.0 * EDGE)
	var frame := panel.get_theme_stylebox("panel").get_minimum_size()
	scroll.custom_minimum_size = Vector2(0, minf(column.get_combined_minimum_size().y, size.y - 2.0 * EDGE - frame.y))
	panel.size = Vector2(width, 0)
	var height := scroll.custom_minimum_size.y + frame.y
	panel.size = Vector2(width, height)
	panel.position = Vector2(size.x - width - minf(EDGE * 2.0, (size.x - width) * 0.5), (size.y - height) * 0.7)


func _wanted_zoom() -> float:
	return snappedf(clampf(minf(size.y / 900.0, size.x * 0.5 / WIDTH), 1.0, 1.8), 0.05)


func _rebuild() -> void:
	"""Seite in neuer Schriftgroesse aufbauen; Eingaben und Meldung bleiben stehen."""
	var typed_name: Variant = name_edit.text if name_edit != null else null
	var typed_ip: Variant = ip_edit.text if ip_edit != null else null
	var typed_code: Variant = code_edit.text if code_edit != null else null
	var typed_relay: Variant = relay_edit.text if relay_edit != null else null
	show_page(page, status_label.text)
	if typed_name != null:
		name_edit.text = typed_name
	if typed_ip != null:
		ip_edit.text = typed_ip
	if typed_code != null:
		code_edit.text = typed_code
	if typed_relay != null:
		relay_edit.text = typed_relay


func show_page(wanted: String, notice: String = "") -> void:
	page = wanted
	_zoom = _wanted_zoom()
	# Auch die Ansicht nach einer Sprachumstellung oder der Gebaeude-Schau soll dieselbe bleiben
	get_parent().menu_view = wanted
	buttons.clear()
	summary_label = null
	name_edit = null
	ip_edit = null
	code_edit = null
	relay_edit = null
	credits_text = null
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	match page:
		"mp":
			_build_multiplayer()
		"join":
			_build_join()
		"join_net":
			_build_join_net()
		"relay":
			_build_relay()
		"extras":
			_build_extras()
		"credits":
			_build_credits()
		_:
			_build_start()
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.45))
	status_label.add_theme_font_size_override("font_size", roundi(18 * _zoom))
	column.add_child(status_label)
	_set_status(notice)
	if page != "start":
		_button("back", Loc.t("Zurück"), 42, 18, _go_back)
	_layout()
	_layout.call_deferred()
	_focus_first.call_deferred()


func _focus_first() -> void:
	# Erst jetzt nachsehen: die Seite kann inzwischen (Fenstergroesse) neu aufgebaut worden sein
	if page == "join":
		ip_edit.grab_focus()
	elif page == "join_net":
		code_edit.grab_focus()
	elif page == "relay":
		relay_edit.grab_focus()
	elif page == "credits":
		# Pfeil- und Bildtasten rollen den Text
		credits_text.grab_focus()
	else:
		buttons[{"mp": "host", "extras": "gallery"}.get(page, "quick")].grab_focus()


func _build_start() -> void:
	_button("quick", Loc.t("Schnellspiel"), 64, 26, _on_quick)
	summary_label = Label.new()
	summary_label.text = summary()
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_label.add_theme_font_size_override("font_size", roundi(18 * _zoom))
	column.add_child(summary_label)
	_button("setup", Loc.t("Partie einrichten"), 60, 24, func(): _switch("setup"))
	_button("mp", Loc.t("Mehrspieler"), 60, 24, func(): _turn("mp"))
	_button("load", Loc.t("Spiel laden"), 60, 24, func():
		AudioManager.play_ui("click")
		add_child(LoadMenuScript.new()))
	column.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	for entry in [["options", Loc.t("options_title"), open_options], ["extras", Loc.t("Extras"), func(): _turn("extras")],
			["quit", Loc.t("Beenden"), func():
				AudioManager.play_ui("click")
				QuitGuard.ask()]]:
		var small := _button(entry[0], entry[1], 38, 17, entry[2], row)
		small.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_multiplayer() -> void:
	_heading(Loc.t("Mehrspieler"))
	_name_field()
	column.add_child(_caption(Loc.t("Im eigenen Netzwerk")))
	_button("host", Loc.t("Spiel erstellen"), 54, 24, _on_host)
	_button("join", Loc.t("Spiel beitreten"), 54, 24, func(): _turn("join"))
	column.add_child(_caption(Loc.t("Über das Internet")))
	_button("host_net", Loc.t("Internetspiel erstellen"), 54, 24, _on_host_net)
	_button("join_net", Loc.t("Mit Code beitreten"), 54, 24, func(): _turn("join_net"))
	_button("relay", Loc.t("Vermittler einstellen"), 38, 17, func(): _turn("relay"))


func _build_join() -> void:
	_heading(Loc.t("Spiel beitreten"))
	column.add_child(_caption(Loc.t("IP-Adresse des Gastgebers")))
	ip_edit = _field(Net.saved_ip)
	ip_edit.text_submitted.connect(func(_text): _on_join())
	_button("connect", Loc.t("Beitreten"), 60, 24, _on_join)


func _build_join_net() -> void:
	_heading(Loc.t("Mit Code beitreten"))
	column.add_child(_caption(Loc.t("Code des Gastgebers")))
	code_edit = _field(Net.show_code(Net.saved_code))
	code_edit.placeholder_text = "ABC-DEF"
	code_edit.max_length = 16
	code_edit.text_submitted.connect(func(_text): _on_join_net())
	_button("connect_net", Loc.t("Beitreten"), 60, 24, _on_join_net)


func _build_relay() -> void:
	_heading(Loc.t("Vermittler einstellen"))
	var text := _caption(Loc.t("Der Vermittler bringt Spieler über das Internet zusammen. Alle Mitspieler brauchen denselben. Leer lassen für den voreingestellten."))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(text)
	column.add_child(_caption(Loc.t("Adresse, wenn nötig mit Port")))
	relay_edit = _field("" if Net.relay_address == Net.DEFAULT_RELAY else Net.relay_address)
	relay_edit.placeholder_text = Net.DEFAULT_RELAY
	relay_edit.text_submitted.connect(func(_text): _on_save_relay())
	_button("save_relay", Loc.t("Übernehmen"), 54, 22, _on_save_relay)


func _build_extras() -> void:
	_heading(Loc.t("Extras"))
	_button("gallery", Loc.t("Gebäude-Schau"), 60, 24, func():
		get_parent().menu_view = "start"
		gallery_requested.emit("buildings")).tooltip_text = Loc.t("Alle Gebäudemodelle ansehen und schlechte markieren.")
	_button("citizens", Loc.t("Bürger-Schau"), 60, 24, func():
		get_parent().menu_view = "start"
		gallery_requested.emit("citizens")).tooltip_text = Loc.t("Die Bürger aller Epochen bei allen Tätigkeiten ansehen.")
	_button("soldiers", Loc.t("Soldaten-Schau"), 60, 24, func():
		get_parent().menu_view = "start"
		gallery_requested.emit("soldiers")).tooltip_text = Loc.t("Die neuen Fußsoldaten beim Stehen, Gehen und Kämpfen ansehen.")
	_button("credits", Loc.t("Quellen und Lizenzen"), 60, 24, func(): _turn("credits"))


func _build_credits() -> void:
	_heading(Loc.t("Quellen und Lizenzen"))
	credits_text = Credits.make_label(roundi(16 * _zoom))
	credits_text.custom_minimum_size = Vector2(0, minf(460 * _zoom, size.y * 0.6))
	column.add_child(credits_text)


func summary() -> String:
	"""Was Schnellspiel wirklich startet: Karte, Zahl und Staerke der Computer, darunter Groesse und Epochen."""
	var levels: Array = []
	var computers := 0
	for slot in Net.slots:
		if String(slot["state"]) == "ai":
			computers += 1
			levels.append(String(slot["difficulty"]))
	var strength: Array = []
	for level in Net.DIFFICULTIES:
		if level in levels:
			strength.append(Loc.t({"easy": "difficulty_easy", "normal": "difficulty_normal", "hard": "difficulty_hard"}[level]))
	var first := "%s · %s" % [Loc.t(MapShape.TITLES[Net.map_type]), Loc.t("%d KI") % computers]
	if not strength.is_empty():
		first += " · " + "/".join(strength)
	var sizes := {1.0: Loc.t("Normal"), 1.5: Loc.t("Groß"), 2.0: Loc.t("Riesig")}
	var epochs := GameData.epoch_name(Net.start_epoch)
	if Net.end_epoch != Net.start_epoch:
		epochs += " – " + GameData.epoch_name(Net.end_epoch)
	return "%s\n%s: %s\n%s" % [first, Loc.t("Kartengröße"), sizes[Net.map_scale], epochs]


func _on_quick() -> void:
	# Ein zweiter Klick, waehrend die Partie schon aufgebaut wird, darf nichts mehr ausloesen
	if _busy or Net.in_game:
		return
	_busy = true
	AudioManager.play_ui("click")
	var problem := Net.start_problem()
	if problem != "":
		get_parent().show_view("setup", Loc.t("Schnellspiel ist mit dieser Aufstellung nicht möglich: %s") % problem)
		return
	Net.start_local()


func _on_host() -> void:
	if _busy:
		return
	AudioManager.play_ui("click")
	_keep_name()
	Net.store_settings()
	Net.prepare_lan()
	var own: Dictionary = Net.slots[0]
	var err := Net.host_game(Net.local_name, String(own["civ"]), int(own["color"]), int(own["team"]))
	if err != OK:
		Net.prepare_single()
		_set_status(Loc.t("Das Spiel konnte nicht erstellt werden. Läuft auf diesem Rechner schon eine Partie als Gastgeber? (Fehler %d)") % err)
		return
	_busy = true
	get_parent().show_view("mp", Loc.tf("lobby_hosting", [Net.PORT]))


func _on_host_net() -> void:
	if _busy:
		return
	AudioManager.play_ui("click")
	_keep_name()
	Net.store_settings()
	Net.prepare_lan()
	var own: Dictionary = Net.slots[0]
	var err := Net.host_internet(Net.local_name, String(own["civ"]), int(own["color"]), int(own["team"]))
	if err != OK:
		Net.prepare_single()
		_set_status(Loc.t("Das Spiel konnte nicht erstellt werden. Läuft auf diesem Rechner schon eine Partie als Gastgeber? (Fehler %d)") % err)
		return
	_busy = true
	get_parent().show_view("mp", Loc.t("Der Vermittler wird nach einem Code gefragt …"))


func _on_join_net() -> void:
	if _busy:
		return
	AudioManager.play_ui("click")
	var code := Net.clean_code(code_edit.text)
	if code.length() != 6:
		_set_status(Loc.t("Bitte den Code des Gastgebers eingeben. Er hat sechs Zeichen."))
		code_edit.grab_focus()
		return
	Net.saved_code = code
	Net.store_settings()
	var own: Dictionary = Net.slots[0]
	if Net.join_internet(code, Net.local_name, String(own["civ"]), int(own["color"]), int(own["team"])) != OK:
		_set_status(Net.relay_problem("unreachable"))
		return
	_busy = true
	buttons["connect_net"].disabled = true
	_set_status(Loc.t("Der Vermittler sucht die Partie …"))


func _on_save_relay() -> void:
	AudioManager.play_ui("click")
	if not Net.set_relay_address(relay_edit.text):
		_set_status(Loc.t("Diese Adresse ist nicht erreichbar oder ungültig: %s") % relay_edit.text.strip_edges())
		relay_edit.grab_focus()
		return
	show_page("mp", Loc.t("Vermittler: %s") % Net.relay_address)


func _on_join() -> void:
	if _busy:
		return
	AudioManager.play_ui("click")
	var address := ip_edit.text.strip_edges()
	if address.is_empty():
		_set_status(Loc.t("Bitte die IP-Adresse des Gastgebers eingeben."))
		ip_edit.grab_focus()
		return
	Net.store_settings(address)
	var own: Dictionary = Net.slots[0]
	var err := Net.join_game(address, Net.local_name, String(own["civ"]), int(own["color"]), int(own["team"]))
	if err != OK:
		Net.prepare_single()
		_set_status(Loc.t("Diese Adresse ist nicht erreichbar oder ungültig: %s") % address)
		return
	_busy = true
	get_parent().show_view("join", Loc.t("lobby_connecting"))


func _turn(wanted: String) -> void:
	AudioManager.play_ui("click")
	_keep_name()
	show_page(wanted)


func _switch(view: String) -> void:
	if _busy:
		return
	_busy = true
	AudioManager.play_ui("click")
	get_parent().show_view(view)


func _go_back() -> void:
	if _busy and page == "join_net":
		# Der Vermittler sucht noch: Beitritt abbrechen und die eigene Aufstellung wiederherstellen
		if Net.in_lan():
			return
		Net.cancel_internet()
		Net.prepare_single()
		_busy = false
	_turn({"join": "mp", "join_net": "mp", "relay": "mp", "credits": "extras"}.get(page, "start"))


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or page == "start" or (_busy and page != "join_net"):
		return
	if get_children().any(func(child): return child is Control and child.z_index >= 50):
		return
	get_viewport().set_input_as_handled()
	_go_back()


func _keep_name() -> void:
	if name_edit != null and name_edit.text.strip_edges() != "":
		Net.update_local_player(name_edit.text.strip_edges())


func _name_field() -> void:
	column.add_child(_caption(Loc.t("lobby_name")))
	name_edit = _field(Net.local_name)


func _field(text: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = text
	edit.custom_minimum_size = Vector2(0, 42 * _zoom)
	edit.add_theme_font_size_override("font_size", roundi(20 * _zoom))
	column.add_child(edit)
	return edit


func _caption(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", roundi(18 * _zoom))
	return label


func _heading(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", roundi(30 * _zoom))
	label.add_theme_color_override("font_color", Color(1.0, 0.87, 0.52))
	column.add_child(label)


func _button(key: String, text: String, height: int, font_size: int, action: Callable, parent: Container = null) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, height * _zoom)
	button.add_theme_font_size_override("font_size", roundi(font_size * _zoom))
	button.pressed.connect(action)
	# Schnellspiel etwas heller, damit die wichtigste Aktion auffaellt
	UiSkin.plain_button(button, 0.22 if key == "quick" else 0.13)
	(parent if parent != null else column).add_child(button)
	buttons[key] = button
	return button


func _set_status(text: String) -> void:
	status_label.text = text
	status_label.visible = text != ""
