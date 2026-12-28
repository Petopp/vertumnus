extends Node
# Vorschau bedienen: tauschen, verschieben, uebernehmen; die Partie muss genau so beginnen.

const Preview := preload("res://scripts/ui/map_preview.gd")

var main: Node
var bad := 0


func _ready() -> void:
	if get_tree().root.has_meta("preview"):
		queue_free()
		return
	get_tree().root.set_meta("preview", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _drag(view: Control, from: Vector2, to: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = from
	view._on_map_input(down)
	var move := InputEventMouseMotion.new()
	move.position = to
	view._on_map_input(move)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = to
	view._on_map_input(up)


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	Net.map_type = "large_islands"
	Net.map_scale = 1.0
	Net.map_seed = 0
	Net.custom_starts = []
	var view = Preview.new()
	view.slots = [{"name": "A", "color": 0}, {"name": "B", "color": 1}, {"name": "C", "color": 2}]
	get_tree().root.add_child(view)
	await get_tree().process_frame
	var a: Vector2 = view.starts[0]
	var b: Vector2 = view.starts[1]
	_drag(view, view._to_view(a), view._to_view(b))
	_check("Plaetze getauscht", view.starts[0].distance_to(b) < 1.0 and view.starts[1].distance_to(a) < 1.0)
	var c: Vector2 = view.starts[2]
	var wanted := c * 0.55
	_drag(view, view._to_view(c), view._to_view(wanted))
	_check("Platz verschoben", view.starts[2].distance_to(wanted) < 2.0, str(view.starts[2].round()))
	_drag(view, view._to_view(view.starts[2]), view._to_view(view.starts[0] * 0.7))
	_check("zu nah wird abgelehnt", view.starts[2].distance_to(wanted) < 2.0, "%s Abstand Ziel %.0f" % [str(view.starts[2].round()), (view.starts[0] * 0.3).length()])
	var chosen: Array = view.starts.duplicate()
	var map_seed: int = view.seed_value
	view._accept()
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 2, "normal")
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	var world: Node = main.world
	_check("gleicher Seed", int(world.config["seed"]) == map_seed)
	var ids: Array = world._sorted_player_ids()
	var all_there := true
	for index in ids.size():
		var home: Vector3 = Vector3.ZERO
		for id in world.entities:
			if int(world.entities[id]["owner"]) == int(ids[index]) and world.entities[id]["type"] == "settlement":
				home = world.entities[id]["pos"]
		if Vector2(home.x, home.z).distance_to(chosen[index]) > 2.0:
			all_there = false
	_check("Siedlungen an den gewaehlten Plaetzen", all_there)
	print("T Fehler gesamt ", bad)
	get_tree().quit()
