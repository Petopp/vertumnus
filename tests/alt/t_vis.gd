extends Node

var world: Node


func _ready() -> void:
	world = get_parent()
	_run.call_deferred()


func _run() -> void:
	for i in 20:
		await get_tree().process_frame
	var me: int = world.local_id
	var spot: Vector3 = world._player_spawn(0) + Vector3(20, 0, 0)
	var site: int = world._create_building("tower", me, spot, false)
	var done: int = world._create_building("tower", me, spot + Vector3(0, 0, 20), true)
	print("T Baustelle sieht %.1f, fertiger Turm sieht %.1f" % [world._vision_of(world.entities[site]), world._vision_of(world.entities[done])])
	world.entities[site]["build_progress"] = 1.0
	print("T Nach Fertigstellung %.1f" % world._vision_of(world.entities[site]))
	print("T ENDE")
	get_tree().quit()
