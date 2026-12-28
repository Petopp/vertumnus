extends Control

## Liste der Spielstaende mit Laden und Loeschen.

const UiSkin := preload("res://scripts/ui/ui_skin.gd")
const SaveGame := preload("res://scripts/game/save_game.gd")
const MapShape := preload("res://scripts/game/map_shape.gd")
const AssignDialog := preload("res://scripts/ui/load_assign_dialog.gd")

# Gesetzt: das Fenster speichert diese Partie, sonst laedt es
var save_world: Node = null
var name_edit: LineEdit
var list_box: VBoxContainer
var status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiSkin.make_theme(false)
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.03, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 560)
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
	title.text = Loc.t("Spiel laden" if save_world == null else "Spiel speichern")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	UiSkin.title(title)
	title.add_theme_color_override("font_color", Color(1.0, 0.87, 0.52))
	root.add_child(title)
	if save_world != null:
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		name_edit = LineEdit.new()
		name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_edit.max_length = 48
		name_edit.placeholder_text = Loc.t("Name des Spielstands")
		name_edit.text = save_world.save_name if save_world.save_name != "" else save_world._default_save_name()
		name_edit.text_submitted.connect(func(_text): _save(""))
		top.add_child(name_edit)
		var fresh := Button.new()
		fresh.text = Loc.t("Neu speichern")
		fresh.custom_minimum_size = Vector2(200, 36)
		fresh.pressed.connect(_save.bind(""))
		top.add_child(fresh)
		root.add_child(top)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(list_box)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Net.in_lan() and save_world == null:
		status.text = Loc.t("LAN: Mitspieler müssen vorher beigetreten sein. Vor dem Laden legst du fest, wer welches Volk übernimmt.")
	root.add_child(status)
	var close := Button.new()
	close.text = Loc.t("options_close")
	close.custom_minimum_size = Vector2(0, 38)
	close.pressed.connect(queue_free)
	root.add_child(close)
	_fill()


func _fill() -> void:
	for child in list_box.get_children():
		child.queue_free()
	var saves := SaveGame.list()
	if saves.is_empty():
		var empty := Label.new()
		empty.text = Loc.t("Noch keine Spielstände. Speichern geht im Spiel über das Menü (Esc) oder F5.")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_box.add_child(empty)
		return
	var sizes := {1.0: "Normal", 1.5: "Groß", 2.0: "Riesig"}
	for entry in saves:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if entry.has("error"):
			# Beschaedigter oder unbekannter Spielstand: Grund zeigen, nur Loeschen anbieten
			label.text = "%s   |   %s" % [String(entry["name"]), String(entry["error"])]
			label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.4))
			label.clip_text = true
			label.tooltip_text = label.text
			label.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_child(label)
			var remove_button := Button.new()
			remove_button.text = Loc.t("Löschen")
			remove_button.custom_minimum_size = Vector2(110, 34)
			remove_button.pressed.connect(_delete.bind(String(entry["path"]), remove_button))
			row.add_child(remove_button)
			list_box.add_child(row)
			continue
		var shown: String = entry["name"] if entry["name"] != "" else Loc.t("Spielstand")
		label.text = "%s   |   %s   %s, %s   %s   %s: %d" % [shown, entry["saved"], Loc.t(MapShape.TITLES.get(entry["map"], "Kontinental")),
			Loc.t(sizes.get(entry["scale"], "Normal")), GameData.epoch_name(entry["epoch"]), Loc.t("lobby_players"), entry["players"]]
		label.clip_text = true
		label.tooltip_text = label.text
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(label)
		var load_button := Button.new()
		load_button.custom_minimum_size = Vector2(130, 34)
		if save_world == null:
			load_button.text = Loc.t("Laden")
			load_button.pressed.connect(_load.bind(String(entry["path"])))
		else:
			load_button.text = Loc.t("Überschreiben")
			load_button.pressed.connect(_overwrite.bind(String(entry["path"]), load_button))
		row.add_child(load_button)
		var delete_button := Button.new()
		delete_button.text = Loc.t("Löschen")
		delete_button.custom_minimum_size = Vector2(110, 34)
		delete_button.pressed.connect(_delete.bind(String(entry["path"]), delete_button))
		row.add_child(delete_button)
		list_box.add_child(row)


func _load(path: String) -> void:
	AudioManager.play_ui("click")
	if Net.in_lan() and Net.is_host:
		# Erst zuordnen, wer welches Volk uebernimmt
		add_child(AssignDialog.new(path, queue_free))
		return
	var problem := Net.load_game(path)
	if problem != "":
		status.text = problem


func _save(path: String) -> void:
	var wanted := name_edit.text.strip_edges()
	if wanted == "":
		wanted = save_world._default_save_name()
	if save_world._write_save(wanted, path):
		save_world._toggle_pause_menu()
	else:
		status.text = Loc.t("Speichern fehlgeschlagen.")


func _overwrite(path: String, button: Button) -> void:
	if not button.has_meta("sicher"):
		button.set_meta("sicher", true)
		button.text = Loc.t("Wirklich?")
		return
	_save(path)


func _delete(path: String, button: Button) -> void:
	# Erst der zweite Klick loescht wirklich
	if not button.has_meta("sicher"):
		button.set_meta("sicher", true)
		button.text = Loc.t("Wirklich?")
		return
	SaveGame.remove(path)
	if save_world != null and save_world.save_path == path:
		save_world.save_path = ""
	_fill()
