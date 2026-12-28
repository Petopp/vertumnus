extends CanvasLayer

## Meldungen zum Spielende: "Deine Streitkraefte wurden besiegt" (Team kaempft weiter oder ist raus)
## und die gemeinsame Ergebnisanzeige am Ende (fuer alle gleich, vom Gastgeber festgestellt).

const GameEnd := preload("res://scripts/game/game_end.gd")
const Teams := preload("res://scripts/game/teams.gd")

var world: Node


func _init(owner_world: Node) -> void:
	world = owner_world
	layer = 28


func show_out(team_fights: bool) -> void:
	var column := _frame()
	_title(column, Loc.t("Besiegt"), Color(1.0, 0.55, 0.3))
	_text(column, Loc.t("Deine Streitkräfte wurden besiegt. Dein Team kämpft weiter.") if team_fights
		else Loc.t("Deine Streitkräfte wurden besiegt. Dein Team ist ausgeschieden."))
	_text(column, Loc.t("Als Zuschauer siehst du weiter alles, was dein Team sieht. Steuern kannst du nichts mehr."))
	_button(column, Loc.t("Zuschauen"), queue_free)
	if Net.is_host:
		_button(column, Loc.t("Spielstand speichern"), func(): world._save_game())
	_button(column, Loc.t("Spiel verlassen"), func(): Net.leave_session())


func show_result(summary: Dictionary) -> void:
	var column := _frame()
	var state := String(summary.get("state", "draw"))
	var won := (summary.get("winners", []) as Array).has(world.local_id)
	if state == "draw":
		_title(column, Loc.t("Unentschieden"), Color(0.9, 0.85, 0.6))
		_text(column, Loc.t("Alle Parteien wurden gleichzeitig vernichtet."))
	elif won:
		_title(column, Loc.t("Sieg!"), Color(1.0, 0.85, 0.35))
		_text(column, Loc.t("Alle Gegner sind geschlagen."))
	else:
		_title(column, Loc.t("Niederlage"), Color(1.0, 0.4, 0.3))
		_text(column, Loc.t("Dein Volk ist untergegangen."))
	_text(column, Loc.t("Spieldauer: %s") % GameEnd.clock(float(summary.get("time", 0.0))))
	var table := GridContainer.new()
	table.columns = 6
	table.add_theme_constant_override("h_separation", 16)
	table.add_theme_constant_override("v_separation", 4)
	column.add_child(table)
	for head in [Loc.t("Spieler"), Loc.t("Team"), Loc.t("Ergebnis"), Loc.t("Epoche"), Loc.t("Einheiten"), Loc.t("Gebäude")]:
		var label := _cell(table, head)
		label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	for row in summary.get("rows", []):
		var verdict := Loc.t("Sieger") if bool(row["winner"]) else (Loc.t("Unentschieden") if state == "draw" else Loc.t("Verlierer"))
		if bool(row["out"]):
			verdict += " (" + Loc.t("ausgeschieden") + ")"
		_cell(table, String(row["name"]))
		_cell(table, Teams.label(int(row["team"])))
		_cell(table, verdict)
		_cell(table, GameData.epoch_name(int(row["epoch"])))
		_cell(table, str(int(row["units"])))
		_cell(table, str(int(row["buildings"])))
	_button(column, Loc.t("Weiterschauen"), queue_free)
	_button(column, Loc.t("Zum Hauptmenü"), func(): Net.leave_session())


func _frame() -> VBoxContainer:
	for child in get_children():
		child.queue_free()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	return column


func _title(column: VBoxContainer, text: String, color: Color) -> void:
	var title := Label.new()
	title.text = text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	preload("res://scripts/ui/ui_skin.gd").title(title)
	title.add_theme_color_override("font_color", color)
	column.add_child(title)


func _text(column: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)


func _cell(table: GridContainer, text: String) -> Label:
	var label := Label.new()
	label.text = text
	table.add_child(label)
	return label


func _button(column: VBoxContainer, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(280, 40)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	column.add_child(button)
