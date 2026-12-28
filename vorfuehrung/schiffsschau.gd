extends SceneTree
# Schiffsschau im Spiel: alle Schiffe in einer Reihe auf offener See, nach Epochen.
# Start (im Projektordner):  Godot --path . -s vorfuehrung/schiffsschau.gd
# Steuerung wie im Spiel: A/D entlangfahren, Mausrad zoomen, Q/E drehen.
# Reine Ansicht: die Schiffe sind danach keine Einheiten mehr. Es wird nichts gespeichert.

const MAP := "tournament_islands"
const SCALE := 2.0
const TURN := 0.8  # Schraegstellung zur Kamera
const GAP := 3.5
const HALF_ROW := 410.0

var started := false


func _process(_delta: float) -> bool:
	if not started:
		started = true
		_run()
	return false


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _open_water(starts: Array) -> Array:
	"""Sucht Karte und Breitengrad mit durchgehend offener See."""
	var shape_script: Script = load("res://scripts/game/map_shape.gd")
	for seed_value in range(1, 60):
		var shape = shape_script.new()
		shape.setup(MAP, seed_value, 440.0 * SCALE, starts)
		for z in range(330, -80, -20):
			var free := true
			for x in range(-int(HALF_ROW), int(HALF_ROW) + 1, 8):
				for dz in [-30, -15, 0, 15, 30]:
					if shape.height(x, z + dz) > -1.9:
						free = false
						break
				if not free:
					break
			if free:
				return [seed_value, float(z)]
	return []


func _run() -> void:
	await _wait(3)
	var net: Node = root.get_node("Net")
	var data: Node = root.get_node("GameData")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(3)
	var starts := [Vector2(-300, -300), Vector2(300, -300)]
	var spot := _open_water(starts)
	if spot.is_empty():
		push_error("Keine freie See gefunden")
		quit(1)
		return
	net.map_type = MAP
	net.map_scale = SCALE
	net.map_seed = spot[0]
	net.custom_starts = starts.duplicate()
	net.start_epoch = 15
	net.end_epoch = 15
	net.start_skirmish("Schiffsschau", "germany", 0, 1, "easy")
	while main.world == null or not main.world.setup_done:
		await process_frame
	var world = main.world
	for pid in world.players.keys():
		world.players[pid]["ai"] = false
	world.fog_enabled = false
	world.fog.visible = false

	var ids: Array = data.units.keys().filter(func(u): return String(data.units[u].get("role", "")) == "naval")
	var order: Array = ids.duplicate()
	ids.sort_custom(func(a, b):
		var ea := int(data.units[a].get("epoch", 1))
		var eb := int(data.units[b].get("epoch", 1))
		return ea < eb if ea != eb else order.find(a) < order.find(b))

	var z: float = spot[1]
	var ships: Array = []
	for id in ids:
		var unit: int = world._create_unit(id, world.local_id, Vector3(0.0, 0.0, z))
		if unit == 0 or not world.entity_visuals.has(unit):
			continue
		# Darstellung aus dem Spiel uebernehmen, die Einheit selbst entfernen:
		# sonst schieben sich die Schiffe gegenseitig weg
		var node: Node3D = world.entity_visuals[unit]["root"]
		world.entity_visuals.erase(unit)
		world.entities.erase(unit)
		var width := 4.0
		node.rotation = Vector3.ZERO
		for mesh in node.get("model_root").find_children("*", "MeshInstance3D", true, false):
			var box: AABB = node.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
			width = maxf(width, box.size.x)
		ships.append([id, node, width])

	var offsets: Array = [0.0]
	for i in range(1, ships.size()):
		offsets.append(offsets[i - 1] + ((ships[i - 1][2] + ships[i][2]) * 0.5 + GAP) / cos(TURN))
	var total: float = offsets[-1]
	var squeeze := minf(1.0, HALF_ROW * 2.0 / total)
	var first := -total * squeeze * 0.5
	for i in ships.size():
		var id: String = ships[i][0]
		var node: Node3D = ships[i][1]
		node.position = Vector3(first + offsets[i] * squeeze, world.SEA_LEVEL, z)
		node.rotation.y = TURN
		var label := Label3D.new()
		label.text = "%s\nEpoche %d" % [data.unit_name(id), int(data.units[id].get("epoch", 0))]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = true
		label.pixel_size = 0.0007
		label.font_size = 28
		label.outline_size = 8
		world.add_child(label)
		# abwechselnd hoeher, damit sich die Namen nicht ueberdecken
		label.position = node.position + Vector3(0.0, 1.5 if i % 2 == 0 else 4.5, 24.0 if i % 2 == 0 else 29.0)

	world.camera_rig.position = Vector3(first + 40.0, 0.0, z + 6.0)
	world.camera_base_position = Vector3(0.0, 48.0, 56.0)
	world._show_message("Schiffsschau: %d Schiffe. A/D entlangfahren, Mausrad zoomen, Q/E drehen." % ships.size())
	print("T Schiffe: ", ships.size(), " Saat ", spot[0], " z ", z, " Reihe ", int(total), " Stauchung ", snappedf(squeeze, 0.01))

	var shot := OS.get_environment("SHOT")
	if shot != "":
		var stops := {"anfang": first + 50.0, "mitte": 0.0, "ende": -first - 50.0}
		for key in stops:
			world.camera_rig.position = Vector3(stops[key], 0.0, z + 6.0)
			await create_timer(2.0).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s_%s.png" % [shot, key])
		quit()
