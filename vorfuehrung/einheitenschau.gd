extends SceneTree
# Einheitenschau im Spiel: alle Landeinheiten und Flugzeuge in Reihen auf ebenem Land.
# Start (im Projektordner):  Godot --path . -s vorfuehrung/einheitenschau.gd
# Tasten 1 bis 6 springen an den Anfang einer Reihe; A/D, Mausrad, Q/E wie im Spiel.
# Reine Ansicht: die Figuren sind danach keine Einheiten mehr. Es wird nichts gespeichert.

const ROWS := [
	["Fußtruppen", ["citizen", "infantry", "ranged"]],
	["Reiter", ["cavalry"]],
	["Belagerung und Geschütze", ["siege"]],
	["Panzer", ["armor"]],
	["Kampfroboter", ["cyber"]],
	["Flugzeuge und Hubschrauber", ["air"]],
]
const ROW_GAP := 34.0
const TURN := 0.9

var started := false
var world: Node = null
var row_views: Array = []
var held := {}


func _process(_delta: float) -> bool:
	if not started:
		started = true
		_run()
	if world != null:
		for i in row_views.size():
			var down := Input.is_physical_key_pressed(KEY_1 + i)
			if down and not held.get(i, false):
				_show_row(i)
			held[i] = down
	return false


func _show_row(i: int) -> void:
	world.camera_rig.rotation.y = 0.0
	world.camera_rig.position = row_views[i][0]
	world._show_message("%d: %s" % [i + 1, row_views[i][1]])


func _run() -> void:
	for i in 3:
		await process_frame
	var net: Node = root.get_node("Net")
	var data: Node = root.get_node("GameData")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	net.map_type = "plains"
	net.map_scale = 2.0
	net.map_seed = 6
	net.start_epoch = 15
	net.end_epoch = 15
	net.start_skirmish("Einheitenschau", "germany", 0, 1, "easy")
	while main.world == null or not main.world.setup_done:
		await process_frame
	var game = main.world
	for pid in game.players.keys():
		game.players[pid]["ai"] = false
	game.fog_enabled = false
	game.fog.visible = false
	for prop in game.scenery_props:
		if is_instance_valid(prop):
			prop.visible = false

	var count := 0
	for r in ROWS.size():
		var roles: Array = ROWS[r][1]
		var ids: Array = data.units.keys().filter(func(u): return String(data.units[u].get("role", "")) in roles)
		var order: Array = ids.duplicate()
		ids.sort_custom(func(a, b):
			var ea := int(data.units[a].get("epoch", 1))
			var eb := int(data.units[b].get("epoch", 1))
			return ea < eb if ea != eb else order.find(a) < order.find(b))
		var z := -90.0 + r * ROW_GAP
		var shown: Array = []
		for id in ids:
			var unit: int = game._create_unit(id, game.local_id, Vector3(0.0, 0.0, z))
			if unit == 0 or not game.entity_visuals.has(unit):
				continue
			var node: Node3D = game.entity_visuals[unit]["root"]
			game.entity_visuals.erase(unit)
			game.entities.erase(unit)
			var size = data.unit_sizes.get(id)
			var width := float(size) * 0.8 if size != null else 3.2
			if String(data.units[id].get("role", "")) == "cavalry":
				width = 5.5 if String(id).contains("elephant") or String(id).contains("chariot") else 3.8
			var lift = node.get("altitude")
			if lift != null and float(lift) != 0.0:
				node.call("set_altitude", -float(lift) + 0.2)
			shown.append([id, node, width])
		if shown.is_empty():
			continue
		var total := 0.0
		for s in shown:
			total += s[2] + 1.5
		var x := -total * 0.5
		var left := x
		for i in shown.size():
			var id: String = shown[i][0]
			var node: Node3D = shown[i][1]
			x += (shown[i][2] + 1.5) * 0.5
			node.position = Vector3(x, game._terrain_height(x, z), z)
			node.rotation = Vector3(0.0, TURN, 0.0)
			for near in game._nodes_near(x, z, 14.0):
				game._remove_node(near)
			var label := Label3D.new()
			label.text = "%s\nEpoche %d" % [data.unit_name(id), int(data.units[id].get("epoch", 0))]
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			label.fixed_size = true
			label.pixel_size = 0.0006
			label.font_size = 24
			label.outline_size = 8
			label.visibility_range_end = 75.0
			game.add_child(label)
			var down := 5.0 if i % 2 == 0 else 8.0
			label.position = Vector3(x, game._terrain_height(x, z + down) + 0.3, z + down)
			x += (shown[i][2] + 1.5) * 0.5
			count += 1
		row_views.append([Vector3(left + 16.0, 0.0, z + 2.0), ROWS[r][0]])

	game.camera_base_position = Vector3(0.0, 30.0, 32.0)
	world = game
	_show_row(0)
	world._show_message("Einheitenschau: Tasten 1-6 wählen die Reihe, A/D entlangfahren, Mausrad zoomen, Q/E drehen.")
	print("T Einheiten: ", count)

	var shot := OS.get_environment("SHOT")
	if shot != "":
		for i in row_views.size():
			_show_row(i)
			await create_timer(2.0).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s_%d.png" % [shot, i + 1])
		quit()
