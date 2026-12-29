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
	# Anteil der Fensteraufloesung, mit dem die 3D-Welt gerechnet wird; Schrift und Knoepfe bleiben scharf
	"render_scale": 1.0,
	"fog_of_war": true,
	"ui_scale": 1.0,
	# "auto" = Sprache des Betriebssystems, sonst en, fr, de oder es
	"language": "auto",
}

# "auto" = an den Hauptmonitor anpassen
const RESOLUTIONS := ["auto", "1280x720", "1600x900", "1920x1080", "2560x1440", "3200x1800", "3840x2160"]

const RENDER_SCALES := [1.0, 0.75, 0.67, 0.5]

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
	# Vereinfachte Modelle etwas frueher nehmen: bei hoher Aufloesung nicht zu sehen
	root.mesh_lod_threshold = 3.0
	# Einfaches Hochskalieren; FSR braucht Forward+, das Spiel laeuft im Kompatibilitaetsmodus
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = clampf(float(values.get("render_scale", 1.0)), 0.5, 1.0)
	root.content_scale_factor = clampf(float(values.get("ui_scale", 1.0)), 0.75, 1.8)


func _hold_mouse() -> void:
	"""Im Vollbild bleibt die Maus im Spiel; wer mit Alt+Tab bzw. Cmd+Tab wechselt, bekommt sie frei."""
	var hold := bool(values.get("fullscreen", false)) and get_window().has_focus()
	# Auf dem Mac fuehrt Godot den Zeiger in diesem Modus selbst nach, das wirkt zaeh: dort nur am Rand zurueckholen
	var mac := OS.get_name() == "macOS"
	set_process(hold and mac)
	var wanted := Input.MOUSE_MODE_CONFINED if hold and not mac else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != wanted:
		Input.mouse_mode = wanted


func _process(_delta: float) -> void:
	"""Nur Mac im Vollbild: Zeiger, der auf einen anderen Bildschirm rutscht, an den Rand zuruecksetzen."""
	var window := get_window()
	if OS.get_name() != "macOS" or DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN or not window.has_focus():
		return
	var at := DisplayServer.mouse_get_position() - window.position
	var inside := at.clamp(Vector2i.ZERO, window.size - Vector2i.ONE)
	if at != inside:
		DisplayServer.warp_mouse(inside)


func _notification(what: int) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_hold_mouse.call_deferred()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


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
	_hold_mouse()
	if fullscreen and mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN and DisplayServer.window_get_current_screen() == screen:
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
		# Exklusiv: auf dem Mac bleiben Menueleiste und Dock weg, auch wenn die Maus oben anstoesst
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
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
