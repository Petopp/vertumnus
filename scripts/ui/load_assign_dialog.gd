extends Control

## Vor dem Laden einer LAN-Partie: der Gastgeber legt fest, welcher verbundene Mitspieler welches gespeicherte
## Volk uebernimmt. Vorauswahl: Spielerkennung, dann eindeutiger Name, sonst Beitrittsreihenfolge (dann "bitte pruefen").
## Nicht besetzte Voelker spielt nach dem Laden der Computer mit dem gespeicherten Stand weiter (keine neue Basis).

const UiSkin := preload("res://scripts/ui/ui_skin.gd")
const SaveGame := preload("res://scripts/game/save_game.gd")
const Teams := preload("res://scripts/game/teams.gd")
const World := preload("res://scripts/game/world.gd")

var path := ""
var data: Dictionary = {}
var present: Dictionary = {}
var rows: Array = []
var pickers: Dictionary = {}
var how: Dictionary = {}
var summary: Label
var problem_label: Label
var confirm: Button
var finished: Callable


func _init(save_path: String, done: Callable) -> void:
	path = save_path
	finished = done


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiSkin.make_theme(false)
	z_index = 110
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.03, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 0)
	panel.add_theme_stylebox_override("panel", UiSkin.stone_panel_style())
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 18)
	panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	var title := Label.new()
	title.text = Loc.t("Spieler zuordnen")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	UiSkin.title(title)
	title.add_theme_color_override("font_color", Color(1.0, 0.87, 0.52))
	root.add_child(title)

	var read := SaveGame.read_checked(path)
	if String(read["error"]) != "":
		_note(root, String(read["error"]))
		_close_button(root)
		return
	data = read["data"]
	present = Net.load_present()
	rows = SaveGame.saved_players(data)
	var auto := SaveGame.auto_assign(data, present)
	how = auto["how"]
	_note(root, Loc.t("Wer übernimmt welches gespeicherte Volk? Nicht besetzte Völker spielt der Computer mit dem gespeicherten Stand weiter."))

	var table := GridContainer.new()
	table.columns = 7
	table.add_theme_constant_override("h_separation", 14)
	table.add_theme_constant_override("v_separation", 6)
	root.add_child(table)
	for head in [Loc.t("Gespeicherter Spieler"), Loc.t("Volk"), Loc.t("Farbe"), Loc.t("Team"), Loc.t("Art"), Loc.t("Zustand"), Loc.t("Übernimmt")]:
		var label := Label.new()
		label.text = head
		label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
		table.add_child(label)
	var humans: Array = present.keys().map(func(id): return int(id))
	humans.sort()
	for row in rows:
		var old := int(row["id"])
		_cell(table, String(row["name"]))
		_cell(table, GameData.civ_name(String(row["civ"])))
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(36, 18)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.color = World.PLAYER_COLORS[clampi(int(row["color"]), 0, World.PLAYER_COLORS.size() - 1)]
		table.add_child(swatch)
		_cell(table, Teams.label(int(row["team"])))
		_cell(table, Loc.t("Computer") if bool(row["ai"]) else Loc.t("Mensch"))
		var state := Loc.t("ausgeschieden") if bool(row["out"]) else Loc.t("im Spiel")
		match String(how.get(old, "")):
			"uid":
				state += ", " + Loc.t("erkannt")
			"name":
				state += ", " + Loc.t("Name gleich")
			"order":
				state += ", " + Loc.t("bitte prüfen")
		_cell(table, state)
		var picker := OptionButton.new()
		picker.custom_minimum_size = Vector2(200, 30)
		picker.add_item(Loc.t("Computer (KI)"), 0)
		for index in humans.size():
			picker.add_item(String(present[humans[index]].get("name", "?")), index + 1)
			picker.set_item_metadata(index + 1, int(humans[index]))
		picker.set_item_metadata(0, 0)
		var chosen := int(auto["moved"].get(old, 0))
		picker.select(maxi(0, humans.find(chosen) + 1) if chosen != 0 else 0)
		picker.item_selected.connect(_picked.bind(old))
		pickers[old] = picker
		table.add_child(picker)

	summary = Label.new()
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(summary)
	problem_label = Label.new()
	problem_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	problem_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.4))
	root.add_child(problem_label)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	root.add_child(buttons)
	confirm = Button.new()
	confirm.text = Loc.t("So laden")
	confirm.custom_minimum_size = Vector2(220, 38)
	confirm.pressed.connect(_confirm)
	buttons.add_child(confirm)
	var cancel := Button.new()
	cancel.text = Loc.t("Abbrechen")
	cancel.custom_minimum_size = Vector2(160, 38)
	cancel.pressed.connect(queue_free)
	buttons.add_child(cancel)
	_update()


func assignment() -> Dictionary:
	"""Gespeicherte Spielernummer -> verbundener Mensch (nur besetzte)."""
	var result := {}
	for old in pickers:
		var picker: OptionButton = pickers[old]
		var who := int(picker.get_item_metadata(picker.selected))
		if who != 0:
			result[int(old)] = who
	return result


func choose(old: int, who: int) -> void:
	"""Fuer Tests und Tastatur: Volk 'old' an Mitspieler 'who' (0 = Computer) geben."""
	var picker: OptionButton = pickers.get(old)
	if picker == null:
		return
	for index in picker.item_count:
		if int(picker.get_item_metadata(index)) == who:
			picker.select(index)
			_picked(index, old)
			return


func _picked(index: int, old: int) -> void:
	# Ein Mensch kann nur ein Volk uebernehmen: anderswo gewaehlt -> dort wieder Computer
	var who := int(pickers[old].get_item_metadata(index))
	if who != 0:
		for other in pickers:
			if int(other) != old and int(pickers[other].get_item_metadata(pickers[other].selected)) == who:
				pickers[other].select(0)
	_update()


func _update() -> void:
	var moved := assignment()
	var lines: Array = []
	for row in rows:
		var old := int(row["id"])
		var who := int(moved.get(old, 0))
		var by := String(present.get(who, {}).get("name", "")) if who != 0 else Loc.t("Computer")
		lines.append("%s (%s) → %s" % [String(row["name"]), GameData.civ_name(String(row["civ"])), by])
	summary.text = Loc.t("Zusammenfassung:") + "\n" + "\n".join(lines)
	var problem := SaveGame.check_assignment(data, moved, present)
	problem_label.text = problem
	confirm.disabled = problem != ""


func _confirm() -> void:
	var moved := assignment()
	if SaveGame.check_assignment(data, moved, present) != "":
		return
	var problem := Net.load_game(path, moved)
	if problem != "":
		problem_label.text = problem
		return
	if finished.is_valid():
		finished.call()
	queue_free()


func _note(root: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(label)


func _cell(table: GridContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	table.add_child(label)


func _close_button(root: VBoxContainer) -> void:
	var close := Button.new()
	close.text = Loc.t("options_close")
	close.custom_minimum_size = Vector2(0, 38)
	close.pressed.connect(queue_free)
	root.add_child(close)
