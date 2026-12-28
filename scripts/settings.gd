extends Node

signal changed

const PATH := "user://settings.cfg"
const DEFAULTS := {
	"master": 0.80,
	"music": 0.55,
	"sfx": 0.80,
	"voice": 0.80,
	"ambient": 0.50,
	"muted": false,
	"audio_device": "Default",
	"fullscreen": false,

	"resolution": "auto",
	"vsync": true,
	"max_fps": 60,
	"shadows": true,
	"msaa": 0,
	"fog_of_war": true,
	"ui_scale": 1.0,
	# "auto" = Sprache des Betriebssystems, sonst en, fr, de oder es
	"language": "auto",
}

# "auto" = an den Hauptmonitor anpassen
const RESOLUTIONS := ["auto", "1280x720", "1600x900", "1920x1080", "2560x1440", "3200x1800", "3840x2160"]

var values: Dictionary = {}
# Zuletzt angewandte Fenster-Einstellung: andere Optionen sollen das Fenster nicht verschieben
var _window_state := ""


func _ready() -> void:
	# Auch Schilder in der Spielwelt und Fenster ohne eigenes Theme nutzen die mitgelieferte Schrift
	ThemeDB.get_default_theme().default_font = load("res://assets/fonts/text.tres")
	values = DEFAULTS.duplicate(true)
	_load()
	call_deferred("apply_all")


func _load() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) != OK:
		return
	for key in DEFAULTS.keys():
		values[key] = config.get_value("settings", key, DEFAULTS[key])


func save() -> void:
	var config := ConfigFile.new()
	for key in values.keys():
		config.set_value("settings", key, values[key])
	config.save(PATH)


func get_value(key: String):
	return values.get(key, DEFAULTS.get(key))


func set_value(key: String, value) -> void:
	values[key] = value
	changed.emit()


func volume_db(key: String) -> float:
	var linear := clampf(float(values.get(key, 1.0)), 0.0, 1.0)
	if linear <= 0.001:
		return -80.0
	return linear_to_db(linear)


func apply_all() -> void:
	apply_audio()
	apply_graphics()


func toggle_fullscreen() -> void:
	set_value("fullscreen", not bool(values.get("fullscreen", false)))
	apply_graphics()
	save()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed):
			toggle_fullscreen()
			get_viewport().set_input_as_handled()


func apply_audio() -> void:
	var devices := AudioServer.get_output_device_list()
	var device := String(values.get("audio_device", "Default"))
	if not devices.has(device):
		device = "Default"
	AudioServer.set_output_device(device)
	AudioServer.set_bus_mute(0, bool(values.get("muted", false)))


func apply_graphics() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_apply_window()
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if bool(values.get("vsync", true)) else DisplayServer.VSYNC_DISABLED
	)
	Engine.max_fps = clampi(int(values.get("max_fps", 60)), 15, 500)
	var root := get_tree().root
	var msaa_values := [
		Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X,
	]
	root.msaa_3d = msaa_values[clampi(int(values.get("msaa", 0)), 0, 3)]
	root.content_scale_factor = clampf(float(values.get("ui_scale", 1.0)), 0.75, 1.8)


func _apply_window() -> void:
	"""Fenster auf den Hauptmonitor legen. Vollbild nutzt immer dessen volle Aufloesung."""
	var fullscreen := bool(values.get("fullscreen", false))
	var resolution := String(values.get("resolution", "auto"))
	var state := "full" if fullscreen else resolution
	if state == _window_state:
		return
	_window_state = state
	var screen := DisplayServer.get_primary_screen()
	var mode := DisplayServer.window_get_mode()
	var was_fullscreen := mode == DisplayServer.WINDOW_MODE_FULLSCREEN \
			or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen and was_fullscreen and DisplayServer.window_get_current_screen() == screen:
		return
	if was_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		# macOS verlaesst das Vollbild mit einer Animation; vorher greifen keine Groessen
		await get_tree().create_timer(1.0).timeout
		if state != _window_state:
			return
	elif mode == DisplayServer.WINDOW_MODE_MAXIMIZED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_current_screen(screen)
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var parts := resolution.split("x")
	if parts.size() == 2:
		var size := Vector2i(int(parts[0]), int(parts[1]))
		if size.x <= usable.size.x and size.y < usable.size.y:
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(usable.position + (usable.size - size) / 2)
			return
	# "auto" oder groesser als der Monitor: Fenster so gross wie moeglich
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)


func reset_defaults() -> void:
	values = DEFAULTS.duplicate(true)
	apply_all()
	save()
	changed.emit()
