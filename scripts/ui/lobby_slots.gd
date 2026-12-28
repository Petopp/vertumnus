extends PanelContainer

## Spielertabelle der Lobby: bis zu 8 Plaetze mit Nummer, Name, Typ, Volk, Farbe, Team, KI-Stufe,
## Bereitschaft und Ping. Liest und aendert nur Net.slots (network_manager.gd); der Gastgeber
## entscheidet, die Tabelle baut sich bei jeder Lobby-Verteilung neu auf.

const UiSkin := preload("res://scripts/ui/ui_skin.gd")
const Teams := preload("res://scripts/game/teams.gd")
const CivBonus := preload("res://scripts/game/civ_bonus.gd")
const World := preload("res://scripts/game/world.gd")

# Wappenfarben der Teams (Index = Teamnummer, 0 = kein Team)
const TEAM_COLORS := [
	Color(0.45, 0.45, 0.45),
	Color(0.78, 0.18, 0.16), Color(0.18, 0.38, 0.80), Color(0.20, 0.60, 0.25), Color(0.82, 0.66, 0.15),
	Color(0.55, 0.25, 0.70), Color(0.12, 0.62, 0.62), Color(0.85, 0.45, 0.10), Color(0.75, 0.75, 0.72),
]
const STATES := ["open", "closed", "ai"]
# Spalten: Titel, Mindestbreite, dehnbar
const COLUMNS := [
	["Nr.", 30, false], ["Name", 112, true], ["Typ", 118, false], ["Volk", 164, false], ["Farbe", 108, false],
	["Team", 116, false], ["KI-Stufe", 90, false], ["Spielstil", 136, false], ["Bereit", 78, false], ["Ping", 52, false],
	["", 28, false],
]
# Spielstile der Computer (ai_player.gd STYLES), "random" = beim Start auswuerfeln
const STYLE_KEYS := ["random", "balanced", "aggressive", "defensive", "economic"]
const STYLE_TITLES := ["Zufällig", "Ausgewogen", "Angriffslustig", "Verteidigend", "Wirtschaftlich"]
const STYLE_HINTS := ["Der Spielstil wird beim Start ausgewürfelt.", "Baut, forscht und greift gleichmäßig an.",
	"Greift früh und oft an, baut mehr Kasernen.", "Baut Türme, hält viele Truppen daheim, greift selten an.",
	"Viele Bürger, schneller Aufstieg, greift später mit großer Armee an."]
const GOLD := Color(0.96, 0.89, 0.70)
const DIM := Color(0.62, 0.60, 0.55)

var rows_box: VBoxContainer
var add_ai_button: Button
var lock_check: CheckBox
var lock_label: Label
var address: Label
var copy_button: Button
var summary: RichTextLabel
var problem_label: Label
var team_tools: HBoxContainer
var team_count: OptionButton
var teams_lock_check: CheckBox
var ping_labels: Array = []
var civ_keys: Array = []
var swatches: Array = []
var color_names: Array = []


func _ready() -> void:
	add_theme_stylebox_override("panel", UiSkin.stone_panel_style())
	civ_keys = GameData.civs.keys()
	civ_keys.sort()
	color_names = [Loc.t("Rot"), Loc.t("Blau"), Loc.t("Grün"), Loc.t("Gelb"),
		Loc.t("Violett"), Loc.t("Türkis"), Loc.t("Orange"), Loc.t("Weiß")]
	for color in World.PLAYER_COLORS:
		swatches.append(_swatch(color))
	_build()
	Net.lobby_changed.connect(refresh)
	Net.pings_changed.connect(_update_pings)
	refresh()


func _build() -> void:
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	add_child(outer)

	# Umbrechende Zeilen: bei grosser Bedienoberflaeche (180 %) bleibt die Tabelle schmal genug fuer die Leiste daneben
	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 10)
	outer.add_child(top)
	var title := Label.new()
	title.text = Loc.t("lobby_players")
	title.add_theme_font_size_override("font_size", 24)
	UiSkin.title(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	lock_label = Label.new()
	lock_label.text = Loc.t("Einstellungen vom Gastgeber gesperrt")
	lock_label.modulate = Color(1.0, 0.75, 0.45)
	lock_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(lock_label)
	lock_check = CheckBox.new()
	lock_check.text = Loc.t("Einstellungen der Mitspieler sperren")
	lock_check.tooltip_text = Loc.t("Mitspieler können Volk, Farbe und Team dann nicht mehr selbst ändern.")
	lock_check.toggled.connect(func(on): Net.set_settings_locked(on))
	_small_style(lock_check)
	top.add_child(lock_check)
	add_ai_button = Button.new()
	add_ai_button.text = Loc.t("Computer hinzufügen")
	add_ai_button.tooltip_text = Loc.t("Setzt einen Computergegner auf den ersten offenen Platz.")
	add_ai_button.custom_minimum_size = Vector2(290, 36)
	UiSkin.plain_button(add_ai_button)
	add_ai_button.pressed.connect(_add_computer)
	top.add_child(add_ai_button)

	# Eigene Adresse, damit Mitspieler wissen, wohin sie sich verbinden
	address = Label.new()
	address.text = Net.address_text()
	address.modulate = Color(0.80, 0.86, 0.95)
	address.tooltip_text = Loc.t("Mitspieler tragen diese Adresse beim Beitreten als IP-Adresse ein.")
	address.mouse_filter = Control.MOUSE_FILTER_PASS
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	address.custom_minimum_size = Vector2(330, 0)
	var second := HFlowContainer.new()
	second.add_theme_constant_override("h_separation", 8)
	second.add_child(address)
	# Internetpartie: Code in die Zwischenablage
	copy_button = Button.new()
	copy_button.text = Loc.t("Code kopieren")
	copy_button.tooltip_text = Loc.t("Kopiert den Code, damit du ihn deinen Mitspielern schicken kannst.")
	copy_button.custom_minimum_size = Vector2(170, 34)
	for state in [["normal", 0.12], ["hover", 0.20], ["pressed", 0.08]]:
		copy_button.add_theme_stylebox_override(state[0], UiSkin.small_button_style(Color(state[1], state[1] + 0.04, state[1] + 0.08, 0.96)))
	copy_button.pressed.connect(func():
		AudioManager.play_ui("click")
		DisplayServer.clipboard_set(Net.show_code(Net.relay.code))
		Net.status.emit(Loc.t("Code kopiert.")))
	second.add_child(copy_button)
	outer.add_child(second)
	# Teams: zufaellig und ausgeglichen verteilen, Teamwahl der Mitspieler sperren (nur Gastgeber)
	team_tools = HBoxContainer.new()
	team_tools.add_theme_constant_override("separation", 6)
	second.add_child(team_tools)
	team_count = OptionButton.new()
	for count in range(2, 5):
		team_count.add_item(Loc.t("%d Teams") % count)
	team_count.tooltip_text = Loc.t("Anzahl der Teams für die zufällige Verteilung.")
	team_tools.add_child(team_count)
	var shuffle := Button.new()
	shuffle.text = Loc.t("Teams zufällig")
	shuffle.tooltip_text = Loc.t("Verteilt alle Spieler zufällig und möglichst gleich groß auf die Teams (Menschen zuerst gleichmäßig).")
	shuffle.custom_minimum_size = Vector2(170, 34)
	for state in [["normal", 0.12], ["hover", 0.20], ["pressed", 0.08]]:
		shuffle.add_theme_stylebox_override(state[0], UiSkin.small_button_style(Color(state[1], state[1] + 0.04, state[1] + 0.08, 0.96)))
	shuffle.pressed.connect(func():
		AudioManager.play_ui("click")
		Net.randomize_teams(team_count.selected + 2))
	team_tools.add_child(shuffle)
	teams_lock_check = CheckBox.new()
	teams_lock_check.text = Loc.t("Teams sperren")
	teams_lock_check.tooltip_text = Loc.t("Mitspieler können ihr Team dann nicht mehr selbst wechseln.")
	teams_lock_check.toggled.connect(func(on): Net.set_teams_locked(on))
	_small_style(teams_lock_check)
	second.add_child(teams_lock_check)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	outer.add_child(scroll)
	var table := VBoxContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("separation", 4)
	scroll.add_child(table)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	var header_margin := MarginContainer.new()
	header_margin.add_theme_constant_override("margin_left", 14)
	header_margin.add_theme_constant_override("margin_right", 8)
	header_margin.add_child(header)
	table.add_child(header_margin)
	for column in COLUMNS:
		var label := Label.new()
		label.text = Loc.t(String(column[0]))
		label.modulate = Color(0.85, 0.74, 0.50)
		_size_cell(label, column)
		header.add_child(label)
	var line := HSeparator.new()
	table.add_child(line)

	rows_box = VBoxContainer.new()
	rows_box.add_theme_constant_override("separation", 4)
	table.add_child(rows_box)

	table.add_child(HSeparator.new())
	summary = RichTextLabel.new()
	summary.bbcode_enabled = true
	summary.fit_content = true
	summary.scroll_active = false
	summary.add_theme_color_override("default_color", GOLD)
	table.add_child(summary)
	problem_label = Label.new()
	problem_label.modulate = Color(1.0, 0.78, 0.50)
	problem_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	table.add_child(problem_label)


func _small_style(control: Control) -> void:
	"""Haekchen-Felder im schlichten Stil der Auswahlfelder statt im grossen Knopfrahmen."""
	control.add_theme_stylebox_override("normal", UiSkin.small_button_style(Color(0.12, 0.16, 0.20, 0.96)))
	control.add_theme_stylebox_override("hover", UiSkin.small_button_style(Color(0.20, 0.26, 0.31, 0.98)))
	control.add_theme_stylebox_override("pressed", UiSkin.small_button_style(Color(0.16, 0.22, 0.16, 0.98)))
	control.add_theme_stylebox_override("hover_pressed", UiSkin.small_button_style(Color(0.20, 0.28, 0.20, 0.98)))
	control.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _size_cell(control: Control, column: Array) -> void:
	control.custom_minimum_size.x = float(column[1])
	if bool(column[2]):
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _swatch(color: Color) -> ImageTexture:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.08, 0.05))
	image.fill_rect(Rect2i(1, 1, 14, 14), color)
	return ImageTexture.create_from_image(image)


# ---------------------------------------------------------------- Aufbau der Zeilen

func refresh() -> void:
	if rows_box == null:
		return
	for child in rows_box.get_children():
		child.queue_free()
	ping_labels = []
	var host := Net.is_authority()
	var lan := Net.in_lan()
	var me := Net.my_id()
	if Net.slots.is_empty():
		var waiting := Label.new()
		waiting.text = Loc.t("Verbinde mit dem Gastgeber …") if lan else ""
		waiting.modulate = DIM
		rows_box.add_child(waiting)
	for i in Net.slots.size():
		rows_box.add_child(_row(i, Net.slots[i], host, me))
	lock_check.visible = lan and Net.is_host
	lock_check.set_pressed_no_signal(Net.settings_locked)
	lock_label.visible = lan and not Net.is_host and (Net.settings_locked or Net.teams_locked)
	lock_label.text = Loc.t("Einstellungen vom Gastgeber gesperrt") if Net.settings_locked else Loc.t("Teams vom Gastgeber gesperrt")
	# Nur wer eroeffnet hat, gibt seine Adresse weiter. Der Platzhalter haelt die Teamwerkzeuge rechts.
	address.text = Net.address_text() if lan and host else ""
	address.tooltip_text = Loc.t("Mitspieler wählen „Mit Code beitreten“ und geben diesen Code ein.") if Net.internet else Loc.t("Mitspieler tragen diese Adresse beim Beitreten als IP-Adresse ein.")
	copy_button.visible = lan and host and Net.internet and Net.relay.code != ""
	team_tools.visible = host
	teams_lock_check.visible = lan and Net.is_host
	teams_lock_check.set_pressed_no_signal(Net.teams_locked)
	add_ai_button.visible = host
	add_ai_button.disabled = _first_open() < 0
	summary.text = _team_summary()
	problem_label.text = Net.start_problem() if not Net.slots.is_empty() else ""


func _row(index: int, slot: Dictionary, host: bool, me: int) -> Control:
	var state := String(slot["state"])
	var taken := state in ["human", "ai"]
	var own := state == "human" and int(slot["id"]) == me
	var team := Teams.normalize(slot.get("team", 0)) if taken else 0

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.16, 0.92) if taken else (Color(0.05, 0.06, 0.07, 0.75) if state == "closed" else Color(0.08, 0.10, 0.12, 0.55))
	style.border_width_left = 6
	style.border_color = TEAM_COLORS[team] if taken else Color(0.25, 0.24, 0.22)
	if own:
		style.border_width_top = 1
		style.border_width_bottom = 1
		style.border_width_right = 1
		style.border_color = TEAM_COLORS[team] if team > 0 else Color(0.85, 0.70, 0.35)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	style.corner_radius_top_left = 3
	style.corner_radius_bottom_left = 3
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.y = 38

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)

	# Nr.
	var number := Label.new()
	number.text = str(index + 1)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_size_cell(number, COLUMNS[0])
	row.add_child(number)

	# Name
	var name_box := HBoxContainer.new()
	_size_cell(name_box, COLUMNS[1])
	var name_label := Label.new()
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match state:
		"open":
			name_label.text = Loc.t("Offen")
			name_label.modulate = DIM
		"closed":
			name_label.text = Loc.t("Geschlossen")
			name_label.modulate = Color(0.48, 0.46, 0.42)
			name_box.add_child(_icon("act_locked.png"))
		_:
			var tags := ""
			if state == "human" and int(slot["id"]) == 1 and Net.in_lan():
				tags += " " + Loc.t("lobby_host_tag")
			if own:
				tags += " " + Loc.t("lobby_you_tag")
			name_label.text = String(slot["name"]) + tags
			name_label.tooltip_text = name_label.text
			name_label.mouse_filter = Control.MOUSE_FILTER_PASS
			if own:
				name_label.modulate = Color(1.0, 0.93, 0.70)
	name_box.add_child(name_label)
	row.add_child(name_box)

	# Typ
	row.add_child(_type_cell(index, slot, host))

	# Volk, Farbe, Team: der Gastgeber immer, Mitspieler nur den eigenen Platz und nur ohne Sperre
	var may_edit := host or (own and not Net.settings_locked)
	if taken:
		row.add_child(_civ_cell(index, slot, may_edit and (state == "human" or host)))
		row.add_child(_color_cell(index, slot, may_edit and (state == "human" or host)))
		row.add_child(_team_cell(index, slot, (host or (own and not Net.settings_locked and not Net.teams_locked)) and (state == "human" or host)))
	else:
		for column in [COLUMNS[3], COLUMNS[4], COLUMNS[5]]:
			row.add_child(_blank(column))

	# KI-Stufe
	if state == "ai":
		var level := OptionButton.new()
		for key in ["difficulty_easy", "difficulty_normal", "difficulty_hard"]:
			level.add_item(Loc.t(key))
		level.selected = maxi(0, Net.DIFFICULTIES.find(String(slot.get("difficulty", "normal"))))
		level.disabled = not host
		level.item_selected.connect(func(choice): Net.request_slot(index, "difficulty", Net.DIFFICULTIES[choice]))
		_size_cell(level, COLUMNS[6])
		row.add_child(level)
	else:
		row.add_child(_blank(COLUMNS[6], "—" if taken else ""))

	# Spielstil (nur Computer)
	if state == "ai":
		var style_pick := OptionButton.new()
		style_pick.fit_to_longest_item = false
		style_pick.clip_text = true
		for k in STYLE_KEYS.size():
			style_pick.add_item(Loc.t(STYLE_TITLES[k]))
			style_pick.set_item_tooltip(k, Loc.t(STYLE_HINTS[k]))
		var chosen := maxi(0, STYLE_KEYS.find(String(slot.get("style", "random"))))
		style_pick.selected = chosen
		style_pick.tooltip_text = Loc.t(STYLE_HINTS[chosen])
		style_pick.disabled = not host
		style_pick.item_selected.connect(func(choice): Net.request_slot(index, "style", STYLE_KEYS[choice]))
		_size_cell(style_pick, COLUMNS[7])
		row.add_child(style_pick)
	else:
		row.add_child(_blank(COLUMNS[7], "—" if taken else ""))

	# Bereit
	row.add_child(_ready_cell(index, slot, own))

	# Ping
	var ping := Label.new()
	ping.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_size_cell(ping, COLUMNS[9])
	row.add_child(ping)
	ping_labels.append(ping)
	_show_ping(ping, slot)

	# Entfernen: Gastgeber wirft Mitspieler hinaus oder nimmt einen Computer heraus
	if host and taken and not (state == "human" and int(slot["id"]) == 1):
		var kick := Button.new()
		kick.text = "×"
		kick.tooltip_text = Loc.t("Spieler aus der Lobby entfernen (Platz wird wieder offen).")
		kick.add_theme_stylebox_override("normal", UiSkin.small_button_style(Color(0.30, 0.10, 0.08, 0.95)))
		kick.add_theme_stylebox_override("hover", UiSkin.small_button_style(Color(0.45, 0.14, 0.10, 0.98)))
		kick.add_theme_stylebox_override("pressed", UiSkin.small_button_style(Color(0.25, 0.08, 0.06, 0.98)))
		kick.pressed.connect(func():
			AudioManager.play_ui("click")
			Net.kick_slot(index))
		_size_cell(kick, COLUMNS[10])
		row.add_child(kick)
	else:
		row.add_child(_blank(COLUMNS[10]))
	return panel


func _type_cell(index: int, slot: Dictionary, host: bool) -> Control:
	var state := String(slot["state"])
	var is_host_slot := state == "human" and int(slot["id"]) == 1
	if not host or is_host_slot:
		var label := Label.new()
		label.text = _type_name(state)
		_size_cell(label, COLUMNS[2])
		return label
	var picker := OptionButton.new()
	var choices: Array = STATES.duplicate()
	if state == "human":
		choices.push_front("human")
	for choice in choices:
		picker.add_item(_type_name(choice))
	picker.selected = maxi(0, choices.find(state))
	if state == "human":
		picker.tooltip_text = Loc.t("„Offen“ oder „Geschlossen“ entfernt den Mitspieler aus der Lobby.")
	picker.item_selected.connect(func(choice):
		if String(choices[choice]) != state:
			Net.request_slot(index, "state", String(choices[choice])))
	_size_cell(picker, COLUMNS[2])
	return picker


func _type_name(state: String) -> String:
	match state:
		"human":
			return Loc.t("Mensch")
		"ai":
			return Loc.t("Computer")
		"closed":
			return Loc.t("Geschlossen")
	return Loc.t("Offen")


func _civ_cell(index: int, slot: Dictionary, editable: bool) -> Control:
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	picker.clip_text = true
	# Erster Eintrag: zufaelliges Volk (wird erst beim Start ausgewuerfelt)
	var keys: Array = [Net.RANDOM] + civ_keys
	picker.add_item(Loc.t("Zufälliges Volk"))
	picker.set_item_tooltip(0, Loc.t("Das Volk wird beim Start ausgewürfelt."))
	for key in civ_keys:
		picker.add_item(GameData.civ_name(key))
		picker.set_item_tooltip(picker.item_count - 1, CivBonus.describe(key))
	var civ := String(slot["civ"])
	picker.selected = maxi(0, keys.find(civ))
	picker.tooltip_text = Loc.t("Das Volk wird beim Start ausgewürfelt.") if civ == Net.RANDOM else CivBonus.describe(civ)
	picker.disabled = not editable
	picker.item_selected.connect(func(choice): Net.request_slot(index, "civ", String(keys[choice])))
	_size_cell(picker, COLUMNS[3])
	return picker


func _color_cell(index: int, slot: Dictionary, editable: bool) -> Control:
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	picker.clip_text = true
	for color in swatches.size():
		picker.add_icon_item(swatches[color], String(color_names[color]))
		# Farben anderer Spieler sind nicht waehlbar
		picker.set_item_disabled(color, Net.color_taken(color, index))
	picker.selected = clampi(int(slot["color"]), 0, swatches.size() - 1)
	picker.disabled = not editable
	picker.item_selected.connect(func(choice): Net.request_slot(index, "color", choice))
	_size_cell(picker, COLUMNS[4])
	return picker


func _team_cell(index: int, slot: Dictionary, editable: bool) -> Control:
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	for team in Teams.MAX_TEAM + 1:
		picker.add_icon_item(_team_badge(team), Teams.label(team))
	picker.selected = Teams.normalize(slot.get("team", 0))
	picker.disabled = not editable
	picker.tooltip_text = Loc.t("Spieler im selben Team sind verbündet. Ohne Team ist jeder gegen jeden.")
	picker.item_selected.connect(func(choice): Net.request_slot(index, "team", choice))
	_size_cell(picker, COLUMNS[5])
	return picker


func _team_badge(team: int) -> ImageTexture:
	"""Kleines Wappen in der Teamfarbe (kein Team: graues Feld)."""
	var image := Image.create(14, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var color: Color = TEAM_COLORS[team]
	for y in 16:
		var inset := 0 if y < 9 else (y - 8)
		for x in range(inset, 14 - inset):
			var edge := x == inset or x == 13 - inset or y == 0 or y == 15
			image.set_pixel(x, y, Color(0.12, 0.09, 0.05) if edge else color)
	return ImageTexture.create_from_image(image)


func _ready_cell(index: int, slot: Dictionary, own: bool) -> Control:
	var state := String(slot["state"])
	if own and state == "human" and Net.in_lan() and not Net.is_host:
		var check := CheckBox.new()
		check.text = Loc.t("Bereit")
		check.button_pressed = bool(slot.get("ready", false))
		check.toggled.connect(func(on): Net.request_slot(index, "ready", on))
		_small_style(check)
		_size_cell(check, COLUMNS[8])
		return check
	var label := Label.new()
	_size_cell(label, COLUMNS[8])
	if state == "ai":
		label.text = Loc.t("Bereit")
		label.modulate = Color(0.55, 0.85, 0.50)
	elif state == "human" and int(slot["id"]) == 1:
		label.text = Loc.t("Gastgeber") if Net.in_lan() else ""
		label.modulate = GOLD
	elif state == "human":
		var ready := bool(slot.get("ready", false))
		label.text = Loc.t("Bereit") if ready else Loc.t("Wartet")
		label.modulate = Color(0.55, 0.85, 0.50) if ready else DIM
	return label


func _blank(column: Array, text: String = "") -> Control:
	var label := Label.new()
	label.text = text
	label.modulate = DIM
	_size_cell(label, column)
	return label


func _icon(file: String) -> Control:
	var rect := TextureRect.new()
	var path := UiSkin.ICONS + file
	if ResourceLoader.exists(path):
		rect.texture = load(path)
	rect.custom_minimum_size = Vector2(22, 22)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return rect


func _show_ping(label: Label, slot: Dictionary) -> void:
	var ping := int(slot.get("ping", -1))
	label.text = "%d ms" % ping if ping >= 0 else "—"
	label.modulate = DIM if ping < 0 else (Color(0.55, 0.85, 0.50) if ping < 80 else (Color(0.95, 0.80, 0.35) if ping < 200 else Color(0.95, 0.45, 0.35)))


func _update_pings() -> void:
	for i in mini(ping_labels.size(), Net.slots.size()):
		if is_instance_valid(ping_labels[i]):
			_show_ping(ping_labels[i], Net.slots[i])


# ---------------------------------------------------------------- Uebersicht und Aktionen

func _team_summary() -> String:
	"""Teams mit ihren Mitgliedern in Wappenfarbe, danach alle ohne Team."""
	var teams := {}
	var alone: Array = []
	for slot in Net.slots:
		if not String(slot["state"]) in ["human", "ai"]:
			continue
		var team := Teams.normalize(slot.get("team", 0))
		if team == Teams.NONE:
			alone.append(String(slot["name"]))
		else:
			if not teams.has(team):
				teams[team] = []
			teams[team].append(String(slot["name"]))
	var parts: Array = []
	var keys := teams.keys()
	keys.sort()
	for team in keys:
		parts.append("[color=#%s][b]%s:[/b][/color] %s" % [TEAM_COLORS[team].lightened(0.25).to_html(false), Teams.label(team), ", ".join(teams[team])])
	if not alone.is_empty():
		parts.append("[color=#9a968c][b]%s:[/b][/color] %s" % [Loc.t("Ohne Team (jeder gegen jeden)"), ", ".join(alone)])
	return "   ·   ".join(parts)


func _first_open() -> int:
	for i in Net.slots.size():
		if String(Net.slots[i]["state"]) == "open":
			return i
	return -1


func _add_computer() -> void:
	AudioManager.play_ui("click")
	var index := _first_open()
	if index >= 0:
		Net.request_slot(index, "state", "ai")
