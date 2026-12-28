extends Control

var drag_rect := Rect2()
var active := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_drag(a: Vector2, b: Vector2) -> void:
	drag_rect = Rect2(a, Vector2.ZERO).expand(b)
	active = true
	queue_redraw()


func clear_drag() -> void:
	active = false
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	draw_rect(drag_rect, Color(0.30, 0.90, 0.40, 0.15), true)
	draw_rect(drag_rect, Color(0.45, 1.00, 0.55, 0.90), false, 2.0)
