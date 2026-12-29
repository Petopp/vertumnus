extends Control

signal closed

const UiSkin := preload("res://scripts/ui/ui_skin.gd")

var language_option: OptionButton
var fullscreen_check: CheckButton
var resolution_option: OptionButton
var render_option: OptionButton
var vsync_check: CheckButton
var fps_spin: SpinBox
var shadows_check: CheckButton
var msaa_option: OptionButton
var fog_check: CheckButton
var ui_slider: HSlider
var ui_value: Label
var volume_sliders: Dictionary = {}
var volume_labels: Dictionary = {}
var mute_check: CheckButton
var device_option: OptionButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiSkin.make_theme(false)
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_refresh_controls()


func _on_language(index: int) -> void:
	var codes: Array = ["auto"] + Loc.LANGUAGES.keys()
	Loc.set_preference(String(codes[index]))
	# Die Einstellungen neu aufbauen, damit auch ihre Texte in der neuen Sprache stehen
	for child in get_children():
		child.queue_free()
	_build()
	_refresh_controls()


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.03, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 640)
	panel.add_theme_stylebox_override("panel", UiSkin.stone_panel_style())
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var title := Label.new()
	title.text = Loc.t("options_title")
	title.add_theme_font_size_override("font_size", 30)
	UiSkin.title(title)
	title.add_theme_color_override("font_color", Color(1.0, 0.87, 0.52))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(760, 480)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)

	var graphics := VBoxContainer.new()
	graphics.name = "Grafik"
	graphics.add_theme_constant_override("separation", 6)
	tabs.add_child(graphics)
	tabs.set_tab_title(tabs.get_tab_count() - 1, Loc.t("options_graphics"))

	var graphics_grid := GridContainer.new()
	graphics_grid.columns = 2
	graphics_grid.add_theme_constant_override("h_separation", 20)
	graphics_grid.add_theme_constant_override("v_separation", 8)
	graphics.add_child(graphics_grid)

	language_option = OptionButton.new()
	language_option.add_item(Loc.t("options_language_auto"))
	for code in Loc.LANGUAGES:
		language_option.add_item(String(Loc.LANGUAGES[code]))
	language_option.item_selected.connect(_on_language)
	_add_row(graphics_grid, "Sprache / Language", language_option)

	fullscreen_check = CheckButton.new()
	fullscreen_check.toggled.connect(_on_fullscreen)
	_add_row(graphics_grid, Loc.t("options_fullscreen"), fullscreen_check)

	resolution_option = OptionButton.new()
	for resolution in Settings.RESOLUTIONS:
		if resolution == "auto":
			var native := DisplayServer.screen_get_size(DisplayServer.get_primary_screen())
			resolution_option.add_item("%s (%dx%d)" % [Loc.t("Hauptmonitor"), native.x, native.y])
		else:
			resolution_option.add_item(resolution)
	resolution_option.item_selected.connect(_on_resolution)
	_add_row(graphics_grid, Loc.t("options_resolution"), resolution_option)

	render_option = OptionButton.new()
	for scale_value in Settings.RENDER_SCALES:
		render_option.add_item("%d %%" % roundi(float(scale_value) * 100.0))
	render_option.item_selected.connect(_on_render_scale)
	render_option.tooltip_text = Loc.t("Kleinere Werte laufen flüssiger, die 3D-Welt wird etwas weicher. Schrift und Knöpfe bleiben scharf.")
	_add_row(graphics_grid, Loc.t("3D-Auflösung"), render_option)

	vsync_check = CheckButton.new()
	vsync_check.toggled.connect(_on_vsync)
	_add_row(graphics_grid, Loc.t("options_vsync"), vsync_check)

	fps_spin = SpinBox.new()
	fps_spin.min_value = 30
	fps_spin.max_value = 240
	fps_spin.step = 10
	fps_spin.value_changed.connect(_on_fps)
	_add_row(graphics_grid, Loc.t("options_max_fps"), fps_spin)

	shadows_check = CheckButton.new()
	shadows_check.toggled.connect(_on_shadows)
	_add_row(graphics_grid, Loc.t("options_shadows"), shadows_check)

	msaa_option = OptionButton.new()
	msaa_option.add_item(Loc.t("options_msaa_off"))
	msaa_option.add_item("2x")
	msaa_option.add_item("4x")
	msaa_option.add_item("8x")
	msaa_option.item_selected.connect(_on_msaa)
	_add_row(graphics_grid, Loc.t("options_msaa"), msaa_option)

	fog_check = CheckButton.new()
	fog_check.toggled.connect(_on_fog)
	_add_row(graphics_grid, Loc.t("options_fog"), fog_check)

	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 8)
	ui_slider = HSlider.new()
	ui_slider.min_value = 0.75
	ui_slider.max_value = 1.8
	ui_slider.step = 0.05
	ui_slider.custom_minimum_size = Vector2(240, 0)
	ui_slider.value_changed.connect(_on_ui_scale)
	scale_row.add_child(ui_slider)
	ui_value = Label.new()
	scale_row.add_child(ui_value)
	_add_row(graphics_grid, Loc.t("options_ui_scale"), scale_row)

	var graphics_hint := Label.new()
	graphics_hint.text = Loc.t("options_graphics_hint")
	graphics_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	graphics_hint.modulate = Color(0.80, 0.82, 0.84)
	graphics_hint.add_theme_font_size_override("font_size", 15)
	graphics.add_child(graphics_hint)

	var sound := VBoxContainer.new()
	sound.name = "Sound"
	sound.add_theme_constant_override("separation", 6)
	tabs.add_child(sound)
	tabs.set_tab_title(tabs.get_tab_count() - 1, Loc.t("options_sound"))

	var sound_grid := GridContainer.new()
	sound_grid.columns = 2
	sound_grid.add_theme_constant_override("h_separation", 20)
	sound_grid.add_theme_constant_override("v_separation", 8)
	sound.add_child(sound_grid)

	_add_volume(sound_grid, "master", Loc.t("options_master"))
	_add_volume(sound_grid, "music", Loc.t("options_music"))
	_add_volume(sound_grid, "sfx", Loc.t("options_sfx"))
	_add_volume(sound_grid, "voice", Loc.t("options_voice"))

	device_option = OptionButton.new()
	device_option.custom_minimum_size = Vector2(300, 0)
	device_option.item_selected.connect(_on_device)
	_add_row(sound_grid, Loc.t("options_device"), device_option)

	mute_check = CheckButton.new()
	mute_check.toggled.connect(_on_mute)
	_add_row(sound_grid, Loc.t("options_muted"), mute_check)

	var test_button := Button.new()
	test_button.text = Loc.t("options_test_sound")
	test_button.custom_minimum_size = Vector2(180, 34)
	test_button.pressed.connect(AudioManager.test_sound)
	sound.add_child(test_button)

	var sound_hint := Label.new()
	sound_hint.text = Loc.t("options_sound_hint")
	sound_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sound_hint.modulate = Color(0.80, 0.82, 0.84)
	sound_hint.add_theme_font_size_override("font_size", 15)
	sound.add_child(sound_hint)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(buttons)

	var apply_button := Button.new()
	apply_button.text = Loc.t("options_apply")
	apply_button.custom_minimum_size = Vector2(160, 36)
	apply_button.pressed.connect(_apply_and_close)
	buttons.add_child(apply_button)

	var reset_button := Button.new()
	reset_button.text = Loc.t("options_reset")
	reset_button.custom_minimum_size = Vector2(160, 36)
	reset_button.pressed.connect(_on_reset)
	buttons.add_child(reset_button)

	var close_button := Button.new()
	close_button.text = Loc.t("options_close")
	close_button.custom_minimum_size = Vector2(160, 36)
	close_button.pressed.connect(_close)
	buttons.add_child(close_button)


func _add_row(grid: GridContainer, label_text: String, control: Control) -> void:
	var label := Label.new()
	label.text = label_text
	grid.add_child(label)
	grid.add_child(control)


func _add_volume(grid: GridContainer, key: String, label_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.custom_minimum_size = Vector2(240, 0)
	slider.value_changed.connect(_on_volume.bind(key))
	row.add_child(slider)
	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(50, 0)
	row.add_child(value_label)
	volume_sliders[key] = slider
	volume_labels[key] = value_label
	_add_row(grid, label_text, row)


func _refresh_controls() -> void:
	fullscreen_check.set_pressed_no_signal(bool(Settings.get_value("fullscreen")))
	var resolution := String(Settings.get_value("resolution"))
	# Im Vollbild gilt immer die Aufloesung des Hauptmonitors
	var resolution_index: int = Settings.RESOLUTIONS.find(resolution)
	if bool(Settings.get_value("fullscreen")):
		resolution_index = 0
	resolution_option.select(maxi(0, resolution_index))
	render_option.select(maxi(0, Settings.RENDER_SCALES.find(float(Settings.get_value("render_scale")))))
	vsync_check.set_pressed_no_signal(bool(Settings.get_value("vsync")))
	fps_spin.set_value_no_signal(int(Settings.get_value("max_fps")))
	shadows_check.set_pressed_no_signal(bool(Settings.get_value("shadows")))
	msaa_option.select(clampi(int(Settings.get_value("msaa")), 0, 3))
	fog_check.set_pressed_no_signal(bool(Settings.get_value("fog_of_war")))
	ui_slider.set_value_no_signal(float(Settings.get_value("ui_scale")))
	ui_value.text = "%d %%" % int(round(float(Settings.get_value("ui_scale")) * 100.0))
	for key in volume_sliders.keys():
		var value := int(round(float(Settings.get_value(key)) * 100.0))
		volume_sliders[key].set_value_no_signal(value)
		volume_labels[key].text = "%d %%" % value
	mute_check.set_pressed_no_signal(bool(Settings.get_value("muted")))
	if device_option != null:
		device_option.clear()
		var devices := AudioServer.get_output_device_list()
		for device in devices:
			device_option.add_item(device)
		var current_device := String(Settings.get_value("audio_device"))
		var device_index := devices.find(current_device)
		device_option.select(maxi(0, device_index))


func _on_fullscreen(enabled: bool) -> void:
	Settings.set_value("fullscreen", enabled)
	Settings.apply_graphics()
	_refresh_controls()


func _on_resolution(index: int) -> void:
	if index >= 0 and index < Settings.RESOLUTIONS.size():
		Settings.set_value("resolution", Settings.RESOLUTIONS[index])
		# Eine feste Aufloesung gibt es nur im Fenster
		if index > 0:
			Settings.set_value("fullscreen", false)
		Settings.apply_graphics()
		_refresh_controls()


func _on_render_scale(index: int) -> void:
	Settings.set_value("render_scale", Settings.RENDER_SCALES[index])
	Settings.apply_graphics()


func _on_vsync(enabled: bool) -> void:
	Settings.set_value("vsync", enabled)
	Settings.apply_graphics()


func _on_fps(value: float) -> void:
	Settings.set_value("max_fps", int(value))
	Settings.apply_graphics()


func _on_shadows(enabled: bool) -> void:
	Settings.set_value("shadows", enabled)


func _on_msaa(index: int) -> void:
	Settings.set_value("msaa", index)
	Settings.apply_graphics()


func _on_fog(enabled: bool) -> void:
	Settings.set_value("fog_of_war", enabled)


func _on_ui_scale(value: float) -> void:
	Settings.set_value("ui_scale", value)
	ui_value.text = "%d %%" % int(round(value * 100.0))
	Settings.apply_graphics()


func _on_volume(value: float, key: String) -> void:
	Settings.set_value(key, value / 100.0)
	volume_labels[key].text = "%d %%" % int(value)
	AudioManager.refresh_volumes()


func _on_device(index: int) -> void:
	if index < 0 or index >= device_option.item_count:
		return
	Settings.set_value("audio_device", device_option.get_item_text(index))
	Settings.apply_audio()
	AudioManager.replay_current()


func _on_mute(enabled: bool) -> void:
	Settings.set_value("muted", enabled)
	Settings.apply_audio()


func _on_reset() -> void:
	Settings.reset_defaults()
	_refresh_controls()
	AudioManager.refresh_volumes()


func _apply_and_close() -> void:
	Settings.apply_all()
	Settings.save()
	AudioManager.refresh_volumes()
	_close()


func _close() -> void:
	Settings.save()
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
