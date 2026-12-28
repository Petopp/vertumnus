extends Control

signal completed

const UiSkin := preload("res://scripts/ui/ui_skin.gd")
const MAX_PLAYBACK_SECONDS := 35.0

var stream: VideoStream
# Ausgleich in dB, damit alle Sprachfassungen gleich laut sind
var gain_db := 0.0
var player: VideoStreamPlayer
var skip_button: Button
var _completed := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiSkin.make_theme(true)

	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var frame := AspectRatioContainer.new()
	frame.ratio = 16.0 / 9.0
	frame.stretch_mode = AspectRatioContainer.STRETCH_FIT
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)

	player = VideoStreamPlayer.new()
	player.stream = stream
	player.expand = true
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(player)
	player.finished.connect(_complete)
	Settings.changed.connect(_refresh_volume)
	_refresh_volume()

	skip_button = Button.new()
	skip_button.text = Loc.t("intro_skip")
	skip_button.custom_minimum_size = Vector2(170, 42)
	UiSkin.plain_button(skip_button)
	skip_button.pressed.connect(_complete)
	var controls := MarginContainer.new()
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls.add_theme_constant_override("margin_right", 24)
	controls.add_theme_constant_override("margin_bottom", 20)
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(controls)
	skip_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	skip_button.size_flags_vertical = Control.SIZE_SHRINK_END
	controls.add_child(skip_button)

	player.play()
	if not player.is_playing():
		_complete.call_deferred()
		return
	# Bei einem Decoderfehler soll das Hauptmenü trotzdem erreichbar bleiben.
	var timeout := Timer.new()
	timeout.one_shot = true
	timeout.timeout.connect(_complete)
	add_child(timeout)
	timeout.start(MAX_PLAYBACK_SECONDS)


func _refresh_volume() -> void:
	player.volume_db = Settings.volume_db("master") + gain_db


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_complete()


func _complete() -> void:
	if _completed:
		return
	_completed = true
	player.stop()
	completed.emit()
