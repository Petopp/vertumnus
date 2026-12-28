extends Control

## Ausfuehrliche Ansicht mit Spielertabelle und Spielregeln. Drei Rollen:
## Einzelspiel ("Partie einrichten"), Gastgeber und Gast im LAN. Die Startseite steht in main_menu.gd.

const UiSkin := preload("res://scripts/ui/ui_skin.gd")
const OptionsMenuScript := preload("res://scripts/ui/options_menu.gd")
const BackdropScript := preload("res://scripts/ui/backdrop.gd")
const LoadMenuScript := preload("res://scripts/ui/load_menu.gd")
const MapPreviewScript := preload("res://scripts/ui/map_preview.gd")
const MapShape := preload("res://scripts/game/map_shape.gd")
const Teams := preload("res://scripts/game/teams.gd")
const LobbySlotsScript := preload("res://scripts/ui/lobby_slots.gd")

var name_edit: LineEdit
var ip_edit: LineEdit
var start_button: Button
var skirmish_button: Button
var load_button: Button
var preview_button: Button
var back_button: Button
var title_label: Label
# Nur vor dem Beitritt bzw. im Einzelspiel sichtbar
var name_row: Array = []
# Spielertabelle (lobby_slots.gd) links neben den Einstellungen
var slot_table: PanelContainer
var ready_button: Button
var map_option: OptionButton
var size_option: OptionButton
var first_epoch: OptionButton
var last_epoch: OptionButton
var supply_option: OptionButton
var stock_option: OptionButton
var pop_option: OptionButton
var team_start_option: OptionButton
var random_start_option: OptionButton
var friendly_option: OptionButton
var starts_hint: VBoxContainer
var nuke_option: OptionButton
var drop_option: OptionButton
const CombatRules := preload("res://scripts/game/combat_rules.gd")
# Version 0.2: kurze Anzeigetexte, damit sie bei 4:3 in das 210 px breite Feld passen (Erklaerung im Tooltip)
const DROP_TITLES := ["KI sofort", "KI nach 60 s", "Gastgeber wählt", "Partie pausieren"]
const SCALES := [1.0, 1.5, 2.0]
const STOCKS := ["low", "standard", "high", "very_high"]
var status_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiSkin.make_theme(true)
	if not Net.in_lan():
		Net.prepare_single()
	AudioManager.stop_ambient()
	AudioManager.play_music("morgen_ueber_dem_tal.mp3", -6.0)
	_build()
	# Zurueck aus einer Partie oder frisch gestartet: eigene Tabelle fuers Einzelspiel bzw. zum Eroeffnen
	if not Net.has_session() or not Net.in_lan():
		Net.in_game = false
		Net.local_name = name_edit.text.strip_edges()
		if Net.slots.size() != Net.MAX_PLAYERS:
			Net.setup_local_slots()
		else:
			Net.update_local_player(Net.local_name)
	if OS.get_cmdline_user_args().has("--lobby-screenshot"):
		_capture_lobby_later()
	if OS.get_cmdline_user_args().has("--options-screenshot"):
		_capture_options_later()
	_set_status("")
	Net.lobby_changed.connect(_refresh)
	Net.countdown_changed.connect(func(_seconds): _refresh())
	Net.status.connect(_set_status)
	_show_pending_notice.call_deferred()
	# Zurueck aus der Kartenvorschau: geaenderte Karte an alle verteilen
	Net.share_options()
	Net.session_ended.connect(_refresh)
	Loc.language_changed.connect(_on_language_changed)
	_refresh()


func _on_language_changed() -> void:
	# Das Menue komplett neu aufbauen, die Einstellungen danach wieder oeffnen
	get_parent().call_deferred("reload_lobby")


func open_options() -> void:
	_on_options_pressed()


func _build() -> void:
	var bg = BackdropScript.new()
	bg.setup(preload("res://assets/ui/backgrounds/flusstal_titel.png"))
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.22)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	slot_table = LobbySlotsScript.new()
	slot_table.anchor_left = 0.0
	slot_table.anchor_right = 1.0
	slot_table.anchor_top = 0.0
	slot_table.anchor_bottom = 1.0
	slot_table.offset_left = 24.0
	slot_table.offset_right = -480.0
	slot_table.offset_top = 24.0
	slot_table.offset_bottom = -24.0
	add_child(slot_table)

	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -440.0
	# Braucht der Inhalt mehr Breite, waechst die Leiste nach links statt ueber den Fensterrand
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.name = "Leiste"
	# Die Tabelle endet immer 16 px davor, auch bei laengeren Texten anderer Sprachen
	panel.resized.connect(func(): slot_table.offset_right = panel.offset_right - panel.size.x - 16.0)
	panel.offset_right = -24.0
	panel.offset_top = 24.0
	panel.offset_bottom = -24.0
	panel.add_theme_stylebox_override("panel", UiSkin.stone_panel_style())
	add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 4)
	panel.add_child(outer)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	# Start, Bereit und Rueckweg stehen fest unter den Einstellungen, damit sie nie weggescrollt sind
	var footer := MarginContainer.new()
	footer.add_theme_constant_override("margin_left", 18)
	footer.add_theme_constant_override("margin_right", 18)
	footer.add_theme_constant_override("margin_bottom", 12)
	outer.add_child(footer)
	_build_footer(footer)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	scroll.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 24)
	UiSkin.title(title_label)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.87, 0.52))
	root.add_child(title_label)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	root.add_child(grid)

	name_row = [_label(Loc.t("lobby_name"))]
	grid.add_child(name_row[0])
	name_edit = LineEdit.new()
	name_edit.text = Net.local_name if not Net.local_name in ["", "Spieler"] else Net.default_name()
	name_edit.custom_minimum_size = Vector2(210, 0)
	name_edit.text_changed.connect(func(text): Net.update_local_player(text.strip_edges()))
	grid.add_child(name_edit)
	name_row.append(name_edit)

	# Die Adresse gibt man auf der Seite "Spiel beitreten" ein; das Feld haelt sie nur fuer _on_join_pressed
	ip_edit = LineEdit.new()
	ip_edit.text = Net.saved_ip
	ip_edit.visible = false
	add_child(ip_edit)

	# Spieloptionen: im LAN bestimmt der Gastgeber, Mitspieler sehen seine Wahl (Net.set_option verteilt sofort)
	map_option = _option_row(grid, Loc.t("Karte"), MapShape.TYPES.map(func(id): return Loc.t(MapShape.TITLES[id])),
		func(index): Net.set_option("map", MapShape.TYPES[index]))
	for index in MapShape.TYPES.size():
		map_option.set_item_tooltip(index, Loc.t(MapShape.HINTS[MapShape.TYPES[index]]))
	size_option = _option_row(grid, Loc.t("Kartengröße"), [Loc.t("Normal"), Loc.t("Groß"), Loc.t("Riesig")],
		func(index): Net.set_option("scale", SCALES[index]))
	size_option.tooltip_text = Loc.t("Beim Mehrspielerspiel gilt die Wahl des Gastgebers.\nGrößere Karten laden länger.")
	var epochs: Array = []
	for number in range(1, 16):
		epochs.append(GameData.epoch_name(number))
	first_epoch = _option_row(grid, Loc.t("Start-Epoche"), epochs, func(index): Net.set_option("start_epoch", index + 1))
	last_epoch = _option_row(grid, Loc.t("End-Epoche"), epochs, func(index): Net.set_option("end_epoch", index + 1))
	supply_option = _option_row(grid, Loc.t("Rohstoffe"), [Loc.t("Begrenzt"), Loc.t("Unbegrenzt")],
		func(index): Net.set_option("infinite", index == 1))
	supply_option.tooltip_text = Loc.t("Begrenzt: Bäume, Minen und Beeren gehen zur Neige.\nUnbegrenzt: Vorkommen versiegen nie. Beim Mehrspielerspiel gilt die Wahl des Gastgebers.")
	stock_option = _option_row(grid, Loc.t("Startvorrat"), [Loc.t("Niedrig"), Loc.t("Normal"), Loc.t("Hoch"), Loc.t("Sehr hoch")],
		func(index): Net.set_option("start_resources", STOCKS[index]))
	stock_option.tooltip_text = Loc.t("Rohstoffe zu Beginn: Niedrig halb so viel, Hoch doppelt, Sehr hoch fünfmal so viel.")
	var limits: Array = [Loc.t("Keine")]
	for limit in Net.POP_LIMITS.slice(1):
		limits.append(str(limit))
	pop_option = _option_row(grid, Loc.t("Bevölkerung"), limits, func(index): Net.set_option("pop_limit", Net.POP_LIMITS[index]))
	pop_option.tooltip_text = Loc.t("Höchstzahl an Einheiten je Spieler (Häuser zählen nur bis zu dieser Grenze).")
	team_start_option = _option_row(grid, Loc.t("Teamstart"), [Loc.t("Zusammen"), Loc.t("Verteilt")],
		func(index): Net.set_option("team_starts", index == 0))
	team_start_option.tooltip_text = Loc.t("Zusammen: Verbündete beginnen nebeneinander, zwischen den Teams bleibt mehr Abstand.")
	random_start_option = _option_row(grid, Loc.t("Startplätze"), [Loc.t("Nach Platz"), Loc.t("Zufällig")],
		func(index): Net.set_option("random_starts", index == 1))
	random_start_option.tooltip_text = Loc.t("Zufällig: Die Reihenfolge der Startplätze wird beim Start ausgewürfelt.")
	friendly_option = _option_row(grid, Loc.t("Verbündetenschaden"), CombatRules.FRIENDLY_FIRE.map(func(key): return Loc.t(CombatRules.TITLES[key])),
		func(index): Net.set_option("friendly_fire", CombatRules.FRIENDLY_FIRE[index]))
	friendly_option.tooltip_text = Loc.t("Wie viel Flächenschaden (Artillerie, Bomben, Torpedos ...) Verbündete von deinen Waffen bekommen.\nEigene Einheiten bekommen wie bisher den halben Flächenschaden.")
	nuke_option = _option_row(grid, Loc.t("Atomwaffen"), CombatRules.NUKE_MODES.map(func(key): return Loc.t(CombatRules.NUKE_TITLES[key])),
		func(index): Net.set_option("nuke_friendly", CombatRules.NUKE_MODES[index]))
	nuke_option.tooltip_text = Loc.t("Schaden einer Atomexplosion an Verbündeten. Eigene Einheiten trifft sie immer voll.")
	drop_option = _option_row(grid, Loc.t("Verbindungsverlust"), DROP_TITLES.map(func(text): return Loc.t(text)),
		func(index): Net.set_option("drop_rule", Net.DROP_RULES[index]))
	drop_option.tooltip_text = Loc.t("Was mit dem Volk eines Mitspielers geschieht, dessen Verbindung während der Partie abbricht.")

	preview_button = Button.new()
	preview_button.text = Loc.t("Karte anpassen")
	preview_button.custom_minimum_size = Vector2(0, 36)
	UiSkin.plain_button(preview_button)
	preview_button.pressed.connect(_open_preview)
	preview_button.tooltip_text = Loc.t("Karte ansehen, neu würfeln und die Startplätze verschieben.")
	root.add_child(preview_button)
	# Hinweis, wenn von Hand gesetzte Startplaetze nicht mehr zur Aufstellung passen
	starts_hint = VBoxContainer.new()
	starts_hint.add_theme_constant_override("separation", 4)
	root.add_child(starts_hint)
	var hint_label := Label.new()
	hint_label.text = Loc.t("Spieler, Teams oder Karte haben sich geändert: Die von Hand gesetzten Startplätze passen nicht mehr.")
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_color_override("font_color", Color(1.0, 0.7, 0.35))
	starts_hint.add_child(hint_label)
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 6)
	starts_hint.add_child(hint_row)
	var keep_button := Button.new()
	keep_button.text = Loc.t("Behalten")
	keep_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keep_button.pressed.connect(func(): Net.keep_custom_starts())
	UiSkin.plain_button(keep_button)
	hint_row.add_child(keep_button)
	var redo_button := Button.new()
	redo_button.text = Loc.t("Neu verteilen")
	redo_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	redo_button.pressed.connect(func(): Net.drop_custom_starts())
	UiSkin.plain_button(redo_button)
	hint_row.add_child(redo_button)
	starts_hint.visible = false

func _build_footer(footer: Container) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	footer.add_child(column)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.modulate = Color(0.95, 0.88, 0.72)
	column.add_child(status_label)

	skirmish_button = _footer_button(column, Loc.t("Partie starten"), 46, _on_skirmish_pressed)
	skirmish_button.tooltip_text = Loc.t("Einzelspiel mit den Computergegnern aus der Tabelle.")
	start_button = _footer_button(column, Loc.t("Partie starten"), 46, _on_start_pressed)

	# Mitspieler melden sich bereit (der Gastgeber startet, wenn alle bereit sind)
	ready_button = Button.new()
	ready_button.toggle_mode = true
	ready_button.text = Loc.t("Bereit")
	ready_button.custom_minimum_size = Vector2(0, 46)
	ready_button.tooltip_text = Loc.t("Meldet dem Gastgeber, dass du startbereit bist. Jede Änderung an deinem Platz nimmt das zurück.")
	ready_button.toggled.connect(func(on):
		AudioManager.play_ui("click")
		var index := Net.my_slot()
		if index >= 0:
			Net.request_slot(index, "ready", on))
	UiSkin.plain_button(ready_button, 0.22)
	column.add_child(ready_button)

	load_button = _footer_button(column, Loc.t("Spiel laden"), 36, func():
		AudioManager.play_ui("click")
		add_child(LoadMenuScript.new()))
	load_button.tooltip_text = Loc.t("Gespeicherte Partie fortsetzen. Im LAN lädt der Gastgeber, nachdem alle beigetreten sind.")
	back_button = _footer_button(column, Loc.t("Zurück"), 36, _on_back_pressed)


func _footer_button(parent: Container, text: String, height: int, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, height)
	button.pressed.connect(action)
	UiSkin.plain_button(button, 0.13 if height < 40 else 0.22)
	parent.add_child(button)
	return button


func _on_back_pressed() -> void:
	AudioManager.play_ui("click")
	if Net.in_lan():
		# Zurueck zur Auswahl Spiel erstellen/beitreten (main.gd baut sie nach session_ended auf)
		get_parent().menu_view = "mp"
		Net.leave_session()
	else:
		get_parent().show_view("start")


func _unhandled_key_input(event: InputEvent) -> void:
	# Esc fuehrt nur aus der Einzelspiel-Einrichtung zurueck; eine LAN-Lobby verlaesst man bewusst ueber den Knopf
	if event.is_action_pressed("ui_cancel") and not Net.in_lan() and not Net.in_game and not _overlay_open():
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _overlay_open() -> bool:
	return get_children().any(func(child): return child is Control and child.z_index >= 50 and child.visible)


func _open_preview() -> void:
	AudioManager.play_ui("click")
	# Mitspieler in der Reihenfolge, in der sie auf die Startplaetze kommen
	var slots: Array = []
	var ids := Net.peers.keys()
	ids.sort()
	for id in ids:
		slots.append({"name": String(Net.peers[id].get("name", "?")), "color": int(Net.peers[id].get("color", 0))})
	var preview = MapPreviewScript.new()
	preview.slots = slots
	preview.closed.connect(func(): get_parent().call_deferred("reload_lobby", false))
	add_child(preview)


func _option_row(grid: GridContainer, title: String, items: Array, chosen: Callable) -> OptionButton:
	grid.add_child(_label(title))
	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(210, 0)
	option.fit_to_longest_item = false
	option.clip_text = true
	for item in items:
		option.add_item(String(item))
	option.item_selected.connect(chosen)
	grid.add_child(option)
	return option


func _show_options() -> void:
	"""Auswahlfelder auf den Stand von Net bringen; nur Gastgeber bzw. Einzelspieler duerfen aendern."""
	var values := [
		[map_option, MapShape.TYPES.find(Net.map_type)], [size_option, SCALES.find(Net.map_scale)],
		[first_epoch, Net.start_epoch - 1], [last_epoch, Net.end_epoch - 1], [supply_option, 1 if Net.infinite_resources else 0],
		[stock_option, STOCKS.find(Net.start_resources)], [pop_option, Net.POP_LIMITS.find(Net.pop_limit)],
		[team_start_option, 0 if Net.team_starts else 1], [random_start_option, 1 if Net.random_starts else 0],
		[friendly_option, CombatRules.FRIENDLY_FIRE.find(Net.friendly_fire)], [nuke_option, CombatRules.NUKE_MODES.find(Net.nuke_friendly)],
		[drop_option, Net.DROP_RULES.find(Net.drop_rule)],
	]
	for entry in values:
		var option: OptionButton = entry[0]
		option.select(maxi(0, int(entry[1])))
		option.disabled = not Net.is_authority()
	if starts_hint != null:
		starts_hint.visible = Net.is_authority() and Net.custom_state() == "stale"


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(110, 0)
	return label


func _own_slot() -> Dictionary:
	"""Eigener Platz aus der Tabelle (Volk, Farbe, Team fuers Eroeffnen oder Beitreten)."""
	var index := Net.my_slot()
	if index < 0:
		return {"civ": "germany", "color": 0, "team": 0}
	return Net.slots[index]


func _on_host_pressed() -> void:
	AudioManager.play_ui("click")
	var own := _own_slot()
	var err := Net.host_game(name_edit.text.strip_edges(), String(own["civ"]), int(own["color"]), int(own["team"]))
	if err != OK:
		_set_status(Loc.tf("lobby_host_error", [err]))
	_refresh()


func _on_join_pressed() -> void:
	AudioManager.play_ui("click")
	var address := ip_edit.text.strip_edges()
	if address.is_empty():
		address = "127.0.0.1"
	var own := _own_slot()
	Net.local_name = name_edit.text.strip_edges()
	Net.store_settings(address)
	var err := Net.join_game(address, name_edit.text.strip_edges(), String(own["civ"]), int(own["color"]), int(own["team"]))
	if err != OK:
		_set_status(Loc.tf("lobby_join_error", [err]))
	_refresh()


func _on_start_pressed() -> void:
	AudioManager.play_ui("click")
	if Net.countdown >= 0.0:
		Net.cancel_countdown()
		return
	var problem := Net.start_problem()
	if problem != "":
		_set_status(problem)
		return
	Net.start_game()


func _on_options_pressed() -> void:
	AudioManager.play_ui("click")
	var menu = OptionsMenuScript.new()
	add_child(menu)


func _on_skirmish_pressed() -> void:
	if Net.in_game:
		return
	AudioManager.play_ui("click")
	var problem := Net.start_problem()
	if problem != "":
		_set_status(problem)
		return
	Net.update_local_player(name_edit.text.strip_edges())
	Net.start_local()


func _show_pending_notice() -> void:
	if Net.pending_notice != "":
		_set_status(Net.pending_notice)
		Net.pending_notice = ""


func _set_status(text: String) -> void:
	if status_label != null:
		status_label.text = text
		status_label.visible = text != ""


func _capture_options_later() -> void:
	await get_tree().create_timer(0.6).timeout
	_on_options_pressed()
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://options.png"))
	print("OPTIONS SCREENSHOT")


func _capture_lobby_later() -> void:
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://lobby.png"))
	print("LOBBY SCREENSHOT")


func _refresh() -> void:
	"""Knoepfe passend zur Lage: im Menue, als Gastgeber oder als Mitspieler. Die Tabelle aktualisiert sich selbst."""
	if start_button == null:
		return
	var lan := Net.in_lan()
	if not lan and Net.slots.size() != Net.MAX_PLAYERS:
		Net.setup_local_slots()
	_show_options()
	var guest := lan and not Net.is_host
	title_label.text = Loc.t("Partie einrichten") if not lan else (Loc.t("Lobby (Gast)") if guest else Loc.t("Lobby (Gastgeber)"))
	for part in name_row:
		part.visible = not lan
	skirmish_button.visible = not lan
	preview_button.visible = not guest
	load_button.visible = lan and Net.is_host
	back_button.text = Loc.t("Lobby verlassen") if lan else Loc.t("Zurück")
	var counting := Net.countdown >= 0.0
	start_button.visible = lan and Net.is_host
	start_button.disabled = Net.start_problem() != "" and not counting
	start_button.text = (Loc.t("Start in %d … (abbrechen)") % ceili(Net.countdown)) if counting else Loc.t("Partie starten")
	start_button.tooltip_text = Net.start_problem()
	var mine := Net.my_slot()
	ready_button.visible = guest and mine >= 0
	if mine >= 0:
		ready_button.set_pressed_no_signal(bool(Net.slots[mine].get("ready", false)))
	ready_button.text = Loc.t("Bereit gemeldet") if ready_button.button_pressed else Loc.t("Bereit")
	if counting and guest:
		_set_status(Loc.t("Start in %d …") % ceili(Net.countdown))
