extends Control

var world: Node = null
var cells := 48
# Gelaendefarben einmal berechnen, nicht bei jedem Neuzeichnen
var ground := PackedColorArray()
var ground_cells := PackedInt32Array()
# Untergrund als ein kleines Bild statt 2304 einzelner Kaestchen, die in jedem Bild neu gezeichnet wuerden
var ground_image: Image
var ground_texture: ImageTexture
# Unterlage mit Gelaende und Vorkommen; nur jedes BASE_EVERY-te Mal neu gezeichnet
const BASE_EVERY := 3
var base: Control
var base_wait := 0
# Vorkommen -> Punkt auf der Karte, siehe _spot()
var spots := {}
var spots_size := Vector2.ZERO


func setup(world_node: Node) -> void:
	world = world_node
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(190, 138)
	base = Control.new()
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.show_behind_parent = true
	base.draw.connect(_draw_base)
	add_child(base)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if world == null:
		draw_rect(rect, Color(0.03, 0.045, 0.04, 1.0), true)
		return
	var map_size: float = world.MAP_SIZE
	var fog_on := bool(world.fog_enabled)
	# Gelaende und Vorkommen aendern sich langsam: seltener zeichnen als Einheiten und Ausschnitt
	base_wait -= 1
	if base_wait <= 0 or base.size != size:
		base_wait = BASE_EVERY
		base.size = size
		base.queue_redraw()
	for raw_id in world.entities.keys():
		var entity: Dictionary = world.entities[raw_id]
		var position: Vector3 = entity["pos"]
		var owner := int(entity.get("owner", -1))
		if world._plane_off_field(entity) or world._is_hidden_from(world.local_id, entity):
			continue
		if fog_on and not world._is_ally(world.local_id, owner):
			if world.fog != null and not world.fog.is_cell_visible(position):
				continue
		var point := _map(position, map_size)
		var color: Color = world._player_color(owner)
		var is_building := String(entity.get("kind", "")) == "building"
		var radius := 3.0 if is_building else 2.0
		draw_rect(Rect2(point - Vector2(radius, radius), Vector2(radius * 2, radius * 2)), color, true)

	var camera: Vector3 = world.camera_rig.position
	var center := _map(camera, map_size)
	draw_rect(Rect2(center - Vector2(14, 10), Vector2(28, 20)), Color(1.0, 1.0, 1.0, 0.75), false, 1.0)
	draw_rect(rect, Color(0.72, 0.62, 0.35, 0.9), false, 2.0)


func _draw_base() -> void:
	if world == null:
		return
	var rect := Rect2(Vector2.ZERO, base.size)
	var map_size: float = world.MAP_SIZE
	var fog: Node3D = world.fog if bool(world.fog_enabled) else null
	if ground.size() != cells * cells:
		ground.resize(cells * cells)
		ground_cells.resize(cells * cells)
		for z in range(cells):
			for x in range(cells):
				var wx := (float(x) + 0.5) / float(cells) * map_size - map_size * 0.5
				var wz := (float(z) + 0.5) / float(cells) * map_size - map_size * 0.5
				var height: float = world._terrain_height(wx, wz)
				var shade := Color(0.16, 0.24, 0.12)
				if height < world.SEA_LEVEL + 0.35:
					shade = Color(0.10, 0.20, 0.34)
				elif height > world.SEA_LEVEL + 3.0:
					shade = Color(0.24, 0.31, 0.16)
				if world.map_shape != null and world.map_shape.relief(wx, wz) > world.map_shape.CLIMB:
					# Berge: Fels, oben Schnee
					shade = Color(0.33, 0.31, 0.28).lerp(Color(0.80, 0.82, 0.86), smoothstep(9.0, 17.0, world.map_shape.relief(wx, wz)))
				ground[z * cells + x] = shade
				ground_cells[z * cells + x] = world.fog.cell_index(Vector3(wx, 0.0, wz)) if world.fog != null else -1
	if ground_image == null:
		base.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ground_image = Image.create(cells, cells, false, Image.FORMAT_RGB8)
		ground_texture = ImageTexture.create_from_image(ground_image)
	# Direkt in den Feldern des Nebels nachsehen: ein Funktionsaufruf je Punkt kostete viermal je Sekunde einen Ruckler
	var explored: PackedByteArray = fog.explored if fog != null else PackedByteArray()
	var lit: PackedByteArray = fog.visible_cells if fog != null else PackedByteArray()
	for index in ground.size():
		var color := ground[index]
		if fog != null:
			var cell := ground_cells[index]
			if cell < 0 or explored[cell] == 0:
				color = color.darkened(0.80)
			elif lit[cell] == 1:
				color = color.lightened(0.12)
		ground_image.set_pixel(index % cells, index / cells, color)
	ground_texture.update(ground_image)
	base.draw_texture_rect(ground_texture, rect, false)

	if spots_size != base.size:
		spots.clear()
		spots_size = base.size
	var nodes: Dictionary = world.nodes
	for raw_id in nodes:
		var spot: Variant = spots.get(raw_id)
		if spot == null:
			spot = _spot(int(raw_id), nodes[raw_id], map_size)
			spots[raw_id] = spot
		if spot.is_empty():
			continue
		var cell: int = spot[0]
		var point: Vector2 = spot[1]
		if spot[3]:
			# Tiere laufen umher
			var node_pos: Vector3 = nodes[raw_id]["pos"]
			cell = world.fog.cell_index(node_pos) if world.fog != null else -1
			point = _map(node_pos, map_size)
		if fog != null and (cell < 0 or explored[cell] == 0):
			continue
		base.draw_rect(Rect2(point - Vector2(1, 1), Vector2(2, 2)), spot[2], true)


func _spot(id: int, node: Dictionary, map_size: float) -> Array:
	"""Punkt eines Vorkommens: [Nebelfeld, Ort, Farbe, laeuft umher]; leer, wenn es nicht gezeigt wird."""
	var kind := String(node.get("kind", ""))
	# Von den vielen Baeumen genuegt jeder dritte; Aecker bleiben aus
	if node.has("farm") or (kind == "wood" and id % maxi(1, roundi(3.0 * world.map_scale * world.map_scale)) != 0):
		return []
	if kind == "sign":
		# Funde des Geologen kennen nur der eigene Spieler und Verbuendete
		if not world._is_ally(world.local_id, int(node.get("owner", -1))):
			return []
		kind = String(node.get("ore", ""))
	var color := Color(0.25, 0.55, 0.25)
	match kind:
		"gold":
			color = Color(0.95, 0.78, 0.20)
		"stone":
			color = Color(0.65, 0.65, 0.62)
		"iron":
			color = Color(0.45, 0.50, 0.58)
		"oil":
			color = Color(0.45, 0.15, 0.5)
		"coal":
			color = Color(0.08, 0.08, 0.10)
		"food":
			color = Color(0.55, 0.80, 0.28)
	var cell: int = world.fog.cell_index(node["pos"]) if world.fog != null else -1
	return [cell, _map(node["pos"], map_size), color, node.has("animal")]


func _map(position: Vector3, map_size: float) -> Vector2:
	var x := (position.x / map_size + 0.5) * size.x
	var y := (position.z / map_size + 0.5) * size.y
	return Vector2(x, y)


func _gui_input(event: InputEvent) -> void:
	if world == null:
		return
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		_look_at_map(mouse.position)
		accept_event()
	elif mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_RIGHT:
		# Befehl an die Auswahl, ohne die Kamera zu bewegen
		world._minimap_order(_world_point(mouse.position), mouse.shift_pressed)
		accept_event()
	# Gedrueckt ziehen verschiebt die Ansicht mit
	var motion := event as InputEventMouseMotion
	if motion != null and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_look_at_map(motion.position)
		accept_event()


func _world_point(position: Vector2) -> Vector3:
	var map_size: float = world.MAP_SIZE
	var wx: float = clampf(position.x / size.x - 0.5, -0.5, 0.5) * map_size
	var wz: float = clampf(position.y / size.y - 0.5, -0.5, 0.5) * map_size
	return Vector3(wx, world._terrain_height(wx, wz), wz)


func _look_at_map(position: Vector2) -> void:
	world.camera_rig.position = _world_point(position)
