extends Control

## Kartenvorschau: zeigt Land und Wasser und wo jeder anfaengt. Plaetze lassen sich ziehen
## (auf einen anderen ziehen = tauschen), drehen, neu wuerfeln und zuruecksetzen.

signal closed

const UiSkin := preload("res://scripts/ui/ui_skin.gd")
const StartLayout := preload("res://scripts/game/start_layout.gd")
const MapShape := preload("res://scripts/game/map_shape.gd")
const VIEW := 560.0
const PIXELS := 150
const COLORS := [Color(0.85, 0.15, 0.1), Color(0.15, 0.35, 0.9), Color(0.1, 0.65, 0.2), Color(0.95, 0.85, 0.1),
	Color(0.6, 0.2, 0.75), Color(0.1, 0.75, 0.75), Color(0.95, 0.55, 0.1), Color(0.92, 0.92, 0.92)]

# Mitspieler: [{"name": ..., "color": Nummer}]
var slots: Array = []
var seed_value := 1
var turn := 0.0
var starts: Array = []
var custom := false
var shape: RefCounted
var picture: TextureRect
var canvas: Control
var info: Label
var legend: VBoxContainer
var dragged := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiSkin.make_theme(false)
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_STOP
	seed_value = Net.map_seed if Net.map_seed != 0 else randi() % 1000000 + 1
	turn = MapShape.turn_of(seed_value)
	if Net.custom_starts.size() == slots.size():
		starts = Net.custom_starts.duplicate()
		custom = true
	else:
		_default_positions()
	_build()
	_redraw_map()


func _default_positions() -> void:
	# Wie beim Start: nach Teams verteilt (zufaellige Reihenfolge wird erst beim Start ausgewuerfelt)
	if Net.peers.size() == slots.size():
		starts = StartLayout.arrange(Net.map_type, _size(), Net.peers, turn, Net.team_starts, false, seed_value)
	else:
		starts = MapShape.default_starts(Net.map_type, _size(), slots.size(), turn)
	custom = false


func _size() -> float:
	return 440.0 * Net.map_scale


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.03, 0.85)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiSkin.stone_panel_style())
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 16)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	margin.add_child(row)

	picture = TextureRect.new()
	picture.custom_minimum_size = Vector2(VIEW, VIEW)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	row.add_child(picture)
	canvas = Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_draw_markers)
	canvas.gui_input.connect(_on_map_input)
	picture.add_child(canvas)

	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(300, VIEW)
	column.add_theme_constant_override("separation", 8)
	row.add_child(column)
	var title := Label.new()
	title.text = Loc.t("Karte anpassen")
	title.add_theme_font_size_override("font_size", 26)
	UiSkin.title(title)
	title.add_theme_color_override("font_color", Color(1.0, 0.87, 0.52))
	column.add_child(title)

	var type_option := OptionButton.new()
	for id in MapShape.TYPES:
		type_option.add_item(Loc.t(MapShape.TITLES[id]))
	type_option.selected = maxi(0, MapShape.TYPES.find(Net.map_type))
	type_option.item_selected.connect(func(index):
		Net.map_type = MapShape.TYPES[index]
		_default_positions()
		_redraw_map())
	column.add_child(type_option)

	var size_option := OptionButton.new()
	var scales := [1.0, 1.5, 2.0]
	for size_title in [Loc.t("Normal"), Loc.t("Groß"), Loc.t("Riesig")]:
		size_option.add_item(size_title)
	size_option.selected = maxi(0, scales.find(Net.map_scale))
	size_option.item_selected.connect(func(index):
		Net.map_scale = scales[index]
		_default_positions()
		_redraw_map())
	column.add_child(size_option)

	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(300, 78)
	column.add_child(info)

	legend = VBoxContainer.new()
	column.add_child(legend)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	var help := Label.new()
	help.text = Loc.t("Marken ziehen verschiebt den Start; auf eine andere ziehen tauscht die Plätze.")
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(300, 0)
	help.add_theme_font_size_override("font_size", 15)
	column.add_child(help)

	for entry in [[Loc.t("Neue Karte würfeln"), _reroll], [Loc.t("Plätze drehen"), _rotate],
			[Loc.t("Gleichmäßig verteilen"), _reset], [Loc.t("Diese Karte verwenden"), _accept], [Loc.t("hud_cancel"), _cancel]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(0, 36)
		button.pressed.connect(entry[1])
		column.add_child(button)


func _reroll() -> void:
	seed_value = randi() % 1000000 + 1
	if not custom:
		turn = MapShape.turn_of(seed_value)
		_default_positions()
	_redraw_map()


func _rotate() -> void:
	turn = fposmod(turn + TAU / 16.0, TAU)
	if custom:
		for index in starts.size():
			starts[index] = (starts[index] as Vector2).rotated(TAU / 16.0)
	else:
		_default_positions()
	_redraw_map()


func _reset() -> void:
	_default_positions()
	_redraw_map()


func _accept() -> void:
	Net.map_seed = seed_value
	# Nur von Hand verschobene Plaetze festhalten; sonst verteilt der Start nach Teams
	Net.custom_starts = starts.duplicate() if custom else []
	Net.custom_key = Net.start_key() if custom else ""
	closed.emit()
	queue_free()


func _cancel() -> void:
	closed.emit()
	queue_free()


func _redraw_map() -> void:
	shape = MapShape.new()
	shape.setup(Net.map_type, seed_value, _size(), starts)
	var image := Image.create(PIXELS, PIXELS, false, Image.FORMAT_RGB8)
	var extent := _size()
	var land := 0
	var inside := 0
	for row in PIXELS:
		for column in PIXELS:
			var x := (float(column) + 0.5) / PIXELS * extent - extent * 0.5
			var z := (float(row) + 0.5) / PIXELS * extent - extent * 0.5
			var h: float = shape.height(x, z)
			var color := Color(0.08, 0.20, 0.38)
			if h > -1.35:
				land += 1
				color = Color(0.72, 0.66, 0.42) if h < -0.4 else Color(0.22, 0.40, 0.16).lerp(Color(0.55, 0.50, 0.34), clampf((h - 2.0) / 7.0, 0.0, 1.0))
				if h > 8.5:
					color = Color(0.45, 0.42, 0.38).lerp(Color(0.92, 0.94, 0.97), smoothstep(12.0, 20.0, h))
			elif h > -1.75:
				color = Color(0.20, 0.42, 0.58)
			inside += 1
			image.set_pixel(column, row, color)
	picture.texture = ImageTexture.create_from_image(image)
	info.text = "%s\n%s: %d %%" % [Loc.t(MapShape.HINTS[Net.map_type]), Loc.t("Landanteil"), int(round(100.0 * land / inside))]
	for child in legend.get_children():
		child.queue_free()
	for index in slots.size():
		var line := Label.new()
		line.text = "%d   %s" % [index + 1, slots[index]["name"]]
		line.add_theme_color_override("font_color", COLORS[int(slots[index]["color"]) % COLORS.size()])
		legend.add_child(line)
	canvas.queue_redraw()


func _to_view(point: Vector2) -> Vector2:
	return (point / _size() + Vector2(0.5, 0.5)) * VIEW


func _to_map(position_in_view: Vector2) -> Vector2:
	var limit := _size() * 0.43
	var point := (position_in_view / VIEW - Vector2(0.5, 0.5)) * _size()
	return point.clamp(Vector2(-limit, -limit), Vector2(limit, limit))


func _draw_markers() -> void:
	var font := get_theme_default_font()
	for index in starts.size():
		var at := _to_view(starts[index])
		var color: Color = COLORS[int(slots[index]["color"]) % COLORS.size()]
		canvas.draw_circle(at, 14.0, Color(0, 0, 0, 0.8))
		canvas.draw_circle(at, 11.5, color)
		canvas.draw_string(font, at + Vector2(-4.5, 5.5), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0, 0, 0))


func _marker_at(position_in_view: Vector2, skip: int = -1) -> int:
	for index in starts.size():
		if index != skip and _to_view(starts[index]).distance_to(position_in_view) < 18.0:
			return index
	return -1


func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragged = _marker_at(event.position)
			if dragged >= 0:
				set_meta("origin", starts[dragged])
		elif dragged >= 0:
			_drop(event.position)
			dragged = -1
	elif event is InputEventMouseMotion and dragged >= 0:
		starts[dragged] = _to_map(event.position)
		canvas.queue_redraw()


func _drop(position_in_view: Vector2) -> void:
	var origin: Vector2 = get_meta("origin")
	var other := _marker_at(position_in_view, dragged)
	if other >= 0:
		starts[dragged] = starts[other]
		starts[other] = origin
		custom = true
		_redraw_map()
		return
	var wanted := _to_map(position_in_view)
	if wanted.distance_to(origin) < 2.0:
		starts[dragged] = origin
		canvas.queue_redraw()
		return
	for index in starts.size():
		if index != dragged and wanted.distance_to(starts[index]) < 70.0:
			info.text = Loc.t("Zu nah an einem anderen Startplatz.")
			starts[dragged] = origin
			canvas.queue_redraw()
			return
	starts[dragged] = wanted
	custom = true
	# Um jeden Start entsteht festes Land (bzw. die Heimatinsel zieht mit)
	_redraw_map()
