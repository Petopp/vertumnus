extends Node
# Sammelpunkte: Steht die Fahne dort, wohin geklickt wurde? Auch wenn der alte Punkt weit ausserhalb des Bildes liegt.

var world: Node
var bad := 0


func _ready() -> void:
	world = get_parent()
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _run() -> void:
	while not world.setup_done:
		await get_tree().process_frame
	await _frames(10)
	var me: int = world.local_id
	var hall := -1
	for id in world.entities:
		if int(world.entities[id].get("owner", -1)) == me and String(world.entities[id]["type"]) == "settlement":
			hall = id
	var home: Vector3 = world.entities[hall]["pos"]
	var barracks: int = world._create_building("barracks", me, world.navigation.walkable_goal(home + Vector3(18, 0, 6)), true)
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var view: Vector2 = get_viewport().get_visible_rect().size
	var trees: Array = world.nodes.keys().filter(func(id): return world.nodes[id]["kind"] in ["wood", "food"] and not world.nodes[id].has("farm") and not world.nodes[id].has("animal") and world.nodes[id]["pos"].distance_to(home) < 70.0)
	var near := trees.size()
	var waited := 0.0
	while waited < 3.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	# Unentdeckte Vorkommen sind unsichtbar und nicht anklickbar
	trees = trees.filter(func(id): return world.node_visuals.has(id) and world.node_visuals[id]["root"].visible)
	print("T        %d von %d Vorkommen sind aufgedeckt" % [trees.size(), near])
	_check("Aufgedeckte Vorkommen in der Naehe", trees.size() >= 5)
	if trees.is_empty():
		print("T Fehler gesamt ", bad)
		QuitGuard.shutdown()
		return
	for test in [[hall, "Siedlung"], [barracks, "Kaserne"]]:
		var building: Dictionary = world.entities[test[0]]
		for far in [false, true]:
			for on_trees in [false, true]:
				var worst := 0.0
				var marker := 0.0
				var linked := 0
				for click in 60:
					world.selected.assign([test[0]])
					building["rally"] = home + (Vector3(150, 0, 120) if far else Vector3(4, 0, 4))
					building["rally_set"] = true
					var tree: Vector3 = world.nodes[trees[dice.randi() % trees.size()]]["pos"]
					world.camera_rig.position = tree if on_trees else home + Vector3(dice.randf_range(-40, 40), 0, dice.randf_range(-40, 40))
					await _frames(2)
					var screen := Vector2(dice.randf_range(0.1, 0.9) * view.x, dice.randf_range(0.15, 0.75) * view.y)
					if on_trees:
						screen = world.camera.unproject_position(tree + Vector3.UP * dice.randf_range(0.0, 1.5))
					var wanted: Vector3 = world._ground_point(screen)
					world._context_order(screen)
					worst = maxf(worst, Vector2(building["rally"].x - wanted.x, building["rally"].z - wanted.z).length())
					linked += int(world.nodes.has(int(building["rally_node"])))
					world.hud_sys._update_rally_marker()
					marker = maxf(marker, world.camera.unproject_position(world.rally_marker.global_position).distance_to(screen))
				var label := "%s, alter Punkt %s, %s" % [test[1], "weit weg" if far else "nah", "auf Baeume geklickt" if on_trees else "irgendwohin geklickt"]
				_check(label + ": Fahne steht unter dem Mauszeiger", worst < 0.05 and marker < 3.0, "%.2f m, %.1f Bildpunkte" % [worst, marker])
				if test[1] == "Kaserne":
					_check(label + ": kein Sammelauftrag", linked == 0, str(linked))
				elif on_trees:
					_check(label + ": neue Buerger sammeln dort", linked >= 55, "%d von 60" % linked)
	# Die Linie reicht auch zu einer fernen Fahne
	world.selected.assign([hall])
	world.entities[hall]["rally"] = home + Vector3(150, 0, 120)
	world.hud_sys._update_rally_marker()
	var last := world.rally_marker.get_node("dot%d" % (world.RALLY_DOTS - 1)) as Node3D
	_check("Linie reicht bis zur fernen Fahne", last.visible and Vector2(last.position.x, last.position.z).length() < 8.0, "%.1f m" % Vector2(last.position.x, last.position.z).length())
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
