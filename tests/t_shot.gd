extends Node
# Prueft die Meldungen vom 03.12.: Starteinheit, Rohstoffe, Mauern/Tuerme/Tore, Zerstoeren, Sammelpunkt.

var main: Node
var world: Node
var bad := 0


func _ready() -> void:
	if get_tree().root.has_meta("neu"):
		queue_free()
		return
	get_tree().root.set_meta("neu", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _new_game(map: String, seed_value: int, foes: int, epoch: int = 1) -> void:
	Net.map_type = map
	Net.map_seed = seed_value
	Net.start_epoch = epoch
	Net.end_epoch = 15
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, foes, "normal")
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	for pid in world.players.keys():
		world.players[pid]["ai"] = false


func _rich(pid: int) -> void:
	for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
		world.players[pid][key] = 90000


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	for epoch in [8, 11, 4]:
		await _new_game("plains", 6, 1, epoch)
		var me: int = world.local_id
		_rich(me)
		world.fog_enabled = false
		world.fog.visible = false
		var at := _flat_spot(world._player_spawn(world._sorted_player_ids().find(me)))
		_clear_area(at, 30.0)
		_build_line(at + Vector3(-15, 0, 0), at + Vector3(15, 0, 0))
		var gate: Array = world._gate_snap(at + Vector3(0.3, 0, 0.5))
		world._place_building(me, "gate", gate[0], [], false, gate[1])
		print("T Tor ", gate)
		for side in [-1.0, 1.0]:
			var snap: Array = world._tower_snap(gate[0] + Vector3(6.8 * side, 0, 0.5), 0.0)
			world._place_building(me, "tower", snap[0], [], false, snap[1])
		var factory: int = world._create_building("factory" if epoch >= 10 else "barracks", me, at + Vector3(-9, 0, -13), true)
		world._set_rally(me, factory, at + Vector3(6, 0, -9), -1)
		for id in world.entities.keys():
			var e: Dictionary = world.entities[id]
			if e.get("type") in ["wall", "gate", "tower"]:
				e["build_progress"] = 1.0
				if world.entity_visuals.has(id):
					world.entity_visuals[id]["visual"].call("set_progress", 1.0)
		world.selected.assign([factory])
		world.camera_rig.position = at + Vector3(0, 0, -3)
		await _frames(60)
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTDIR") + "/gate%d.png" % epoch)
		print("T Bild ", epoch)
	QuitGuard.shutdown()


func _clear_area(center: Vector3, radius: float) -> void:
	for id in world._nodes_near(center.x, center.z, radius):
		if Vector2(world.nodes[id]["pos"].x - center.x, world.nodes[id]["pos"].z - center.z).length() < radius:
			world._remove_node(id)


func _flat_spot(spawn: Vector3) -> Vector3:
	for ring in [26.0, 34.0, 42.0, 50.0, 60.0]:
		for k in 32:
			var at: Vector3 = spawn + Vector3(ring, 0.0, 0.0).rotated(Vector3.UP, TAU * k / 32.0)
			var ok := true
			for dx in range(-18, 19, 4):
				for dz in range(-12, 13, 4):
					var h: float = world._terrain_height(at.x + dx, at.z + dz)
					if h < world.SEA_LEVEL + 0.5 or absf(h - world._terrain_height(at.x, at.z)) > 1.2:
						ok = false
			if ok:
				at.y = world._terrain_height(at.x, at.z)
				return at
	return Vector3.INF


func _build_line(from: Vector3, to: Vector3) -> Array:
	var segments: Array = world._wall_segments(from, to)
	var failed: Array = []
	for s in segments:
		if not world._place_building(world.local_id, "wall", s[0], [], true, s[1], s[2]):
			failed.append([s[0], world._placement_problem("wall", s[0], s[1])])
	return [segments.size(), failed]


