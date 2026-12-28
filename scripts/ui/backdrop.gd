extends Control

## Hintergrundbild, das den Bildschirm proportional ausfuellt.
## Bei abweichendem Seitenverhaeltnis wird mittig zugeschnitten.

var texture: Texture2D = null
var picture: TextureRect


func setup(image: Texture2D) -> void:
	texture = image


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	picture = TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	if picture == null or texture == null:
		return
	var original := texture.get_size()
	var factor := maxf(size.x / original.x, size.y / original.y)
	picture.size = original * factor
	picture.position = (size - picture.size) * 0.5
