extends RefCounted
# Ausgelagert aus world.gd (Version 0.1.5). Zugriff auf den Weltzustand ueber `w`.

var w: GameWorld

const NatureBatchScript := preload("res://scripts/game/view/nature_batch.gd")
const MinimapScript := preload("res://scripts/ui/minimap.gd")
const ModelVisualScript := preload("res://scripts/game/model_visual.gd")
const NatureAssets := preload("res://scripts/game/nature_assets.gd")
const SelectionBoxScript := preload("res://scripts/ui/selection_box.gd")
const Teams := preload("res://scripts/game/teams.gd")
# Eingeebneter Boden unter Gebaeuden
const TerrainPadsScript := preload("res://scripts/game/terrain_pads.gd")
const UiSkinScript := preload("res://scripts/ui/ui_skin.gd")


# Laenge der Tiere in Spieleinheiten (Mensch = 1,8)
const ANIMAL_SIZES := {"deer": 1.7, "elephant": 3.8}


func _init(world: GameWorld) -> void:
	w = world


func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.30, 0.46, 0.66)
	sky_material.sky_horizon_color = Color(0.72, 0.78, 0.84)
	sky_material.ground_bottom_color = Color(0.18, 0.20, 0.16)
	sky_material.ground_horizon_color = Color(0.55, 0.60, 0.55)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.9
	env_node.environment = environment
	w.sky_environment = environment
	w.add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	# Die Kamera ist nie naeher als 24 Meter am Boden: die ueblichen Schattenstufen bis 20 Meter blieben immer leer
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.5
	w.sun_light = sun
	w.add_child(sun)

	_build_terrain()
	_build_water()

	w.visual_root = Node3D.new()
	w.visual_root.name = "Visuals"
	w.add_child(w.visual_root)
	w.nature_batch = NatureBatchScript.new()
	w.nature_batch.name = "NatureBatch"
	w.add_child(w.nature_batch)


func _build_terrain() -> void:
	var resolution := w.terrain_resolution
	var step := w.TERRAIN_EXTENT / float(resolution)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	for z in range(resolution + 1):
		for x in range(resolution + 1):
			var px := -w.TERRAIN_EXTENT * 0.5 + x * step
			var pz := -w.TERRAIN_EXTENT * 0.5 + z * step
			var height := w._terrain_height(px, pz)
			vertices.append(Vector3(px, height, pz))
			var left := w._terrain_height(px - step, pz)
			var right := w._terrain_height(px + step, pz)
			var back := w._terrain_height(px, pz - step)
			var front := w._terrain_height(px, pz + step)
			normals.append(Vector3(left - right, 2.0 * step, back - front).normalized())
			uvs.append(Vector2(float(x) / resolution, float(z) / resolution))
			# R: Festlandanteil (0 = Meer, 1 = Landesinneres)
			# G: Hangneigung, B: Feuchte
			var inland := w._inland_factor(px, pz)
			var gradient := Vector2(right - left, front - back).length() / (2.0 * step)
			var slope := clampf(gradient * 0.9, 0.0, 1.0)
			colors.append(Color(inland, slope, _wetness(px, pz), 1.0))

	for z in range(resolution):
		for x in range(resolution):
			var i := z * (resolution + 1) + x
			indices.append_array([
				i, i + 1, i + resolution + 1,
				i + 1, i + resolution + 2, i + resolution + 1,
			])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/terrain.gdshader")
	material.set_shader_parameter("grass_texture", load("res://assets/terrain/gras.png"))
	material.set_shader_parameter("patch_texture", load("res://assets/terrain/wiese.png"))
	material.set_shader_parameter("rock_texture", load("res://assets/terrain/fels.png"))
	material.set_shader_parameter("sand_texture", load("res://assets/terrain/sand.png"))
	material.set_shader_parameter("detail_texture", load("res://assets/terrain/bewuchs.png"))
	material.set_shader_parameter("noise_texture", load("res://assets/terrain/rauschen.png"))
	material.set_shader_parameter("uv_scale", 0.14)
	material.set_shader_parameter("sea_level", w.SEA_LEVEL)

	var terrain := MeshInstance3D.new()
	terrain.name = "Terrain"
	terrain.mesh = mesh
	terrain.material_override = material
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(terrain)
	w.terrain_node = terrain
	w.terrain_arrays = arrays


func _refresh_terrain() -> void:
	"""Netz in den geaenderten Bereichen an die eingeebneten Flaechen anpassen."""
	if w.terrain_node == null or w.terrain_dirty.is_empty():
		return
	var resolution := w.terrain_resolution
	var step := w.TERRAIN_EXTENT / float(resolution)
	var vertices: PackedVector3Array = w.terrain_arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = w.terrain_arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = w.terrain_arrays[Mesh.ARRAY_COLOR]
	for area in w.terrain_dirty:
		var first_x := clampi(floori((area.position.x + w.TERRAIN_EXTENT * 0.5) / step) - 1, 0, resolution)
		var last_x := clampi(ceili((area.end.x + w.TERRAIN_EXTENT * 0.5) / step) + 1, 0, resolution)
		var first_z := clampi(floori((area.position.y + w.TERRAIN_EXTENT * 0.5) / step) - 1, 0, resolution)
		var last_z := clampi(ceili((area.end.y + w.TERRAIN_EXTENT * 0.5) / step) + 1, 0, resolution)
		for z in range(first_z, last_z + 1):
			for x in range(first_x, last_x + 1):
				var i := z * (resolution + 1) + x
				var px := vertices[i].x
				var pz := vertices[i].z
				vertices[i] = Vector3(px, w._terrain_height(px, pz), pz)
				var left := w._terrain_height(px - step, pz)
				var right := w._terrain_height(px + step, pz)
				var back := w._terrain_height(px, pz - step)
				var front := w._terrain_height(px, pz + step)
				normals[i] = Vector3(left - right, 2.0 * step, back - front).normalized()
				var gradient := Vector2(right - left, front - back).length() / (2.0 * step)
				colors[i].g = clampf(gradient * 0.9, 0.0, 1.0)
	if w.fog != null:
		pass
	w.terrain_dirty.clear()
	w.terrain_arrays[Mesh.ARRAY_VERTEX] = vertices
	w.terrain_arrays[Mesh.ARRAY_NORMAL] = normals
	w.terrain_arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, w.terrain_arrays)
	w.terrain_node.mesh = mesh


func _level_height(type_id: String, position: Vector3, half: Vector2) -> float:
	"""Hoehe, auf der ein Gebaeude stehen wird."""
	if type_id in ["wall", "gate"]:
		# Mauern eher leicht einsinken lassen als schweben
		return maxf(w._footprint_lowest(position, half.x * 2.0, half.y * 2.0), w.SEA_LEVEL + 0.2)
	if type_id in ["dock", "naval_yard"]:
		return w.SEA_LEVEL + 0.3
	if type_id == "oil_rig":
		return w.SEA_LEVEL
	var neighbour: float = w.terrain_pads.level_at_overlap(Vector2(position.x, position.z), half)
	if not is_nan(neighbour):
		return neighbour
	var total := 0.0
	for dx in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for dz in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			total += w._terrain_height(position.x + half.x * dx, position.z + half.y * dz)
	return maxf(total / 25.0, w.SEA_LEVEL + 0.3)


func _level_ground(id: int, entity: Dictionary) -> void:
	"""Boden unter einem Gebaeude einebnen (laeuft bei Gastgeber und Mitspielern)."""
	var type_id := String(entity.get("type", ""))
	if type_id in ["wall", "gate", "oil_rig"] or w.terrain_pads.has(id):
		return
	var pos: Vector3 = entity.get("pos", Vector3.ZERO)
	var harbor := type_id in ["dock", "naval_yard"]
	var area: Rect2 = w.terrain_pads.add(id, Vector2(pos.x, pos.z), w._extent(type_id, float(entity.get("yaw", 0.0))), w.SEA_LEVEL - 0.35 if harbor else pos.y, harbor)
	if w.terrain_dirty.is_empty():
		_refresh_terrain.call_deferred()
	w.terrain_dirty.append(area)
	_settle_on_ground.call_deferred(area)


func _settle_on_ground(area: Rect2) -> void:
	"""Was neben dem Gebaeude steht, folgt dem neuen Boden; Zierpflanzen darunter verschwinden."""
	for id in w.entities:
		var other: Dictionary = w.entities[id]
		if other.get("kind") == "building" or String(other.get("role", "")) in ["air", "naval"]:
			continue
		var spot: Vector3 = other["pos"]
		if not area.has_point(Vector2(spot.x, spot.z)):
			continue
		spot.y = w._terrain_height(spot.x, spot.z)
		other["pos"] = spot
		if w.entity_visuals.has(id):
			(w.entity_visuals[id]["root"] as Node3D).position.y = spot.y
	for id in w._nodes_near(area.get_center().x, area.get_center().y, maxf(area.size.x, area.size.y) * 0.5 + 2.0):
		var node: Dictionary = w.nodes[id]
		var spot: Vector3 = node["pos"]
		if not area.has_point(Vector2(spot.x, spot.z)):
			continue
		var lift := w._terrain_height(spot.x, spot.z) - spot.y
		spot.y += lift
		node["pos"] = spot
		if w.node_visuals.has(id):
			(w.node_visuals[id]["root"] as Node3D).position.y += lift
			w.nature_batch.touch(w.node_visuals[id]["root"])
	var inner := area.grow(-(TerrainPadsScript.BLEND + TerrainPadsScript.APRON - 0.6))
	for prop in w.scenery_props:
		if not is_instance_valid(prop):
			continue
		var flat := Vector2(prop.position.x, prop.position.z)
		if inner.has_point(flat):
			prop.visible = false
		elif area.has_point(flat):
			prop.position.y = w._terrain_height(flat.x, flat.y)


func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(w.TERRAIN_EXTENT * 4.0, w.TERRAIN_EXTENT * 4.0)
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/water.gdshader")
	material.set_shader_parameter("water_texture", load("res://assets/terrain/wasser.png"))
	material.set_shader_parameter("detail_texture", load("res://assets/terrain/bewuchs.png"))
	material.set_shader_parameter("uv_scale", 0.055)
	material.set_shader_parameter("wave_speed", 0.045)
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = plane
	water.material_override = material
	water.position.y = w.SEA_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(water)


func _build_camera() -> void:
	w.camera_rig = Node3D.new()
	w.camera_rig.name = "CameraRig"
	w.add_child(w.camera_rig)

	w.camera = Camera3D.new()
	w.camera.name = "Camera3D"
	w.camera.position = w.camera_base_position
	w.camera.rotation_degrees = Vector3(-48, 0, 0)
	w.camera.fov = 55.0
	w.camera.current = true
	w.camera_rig.add_child(w.camera)


func _build_selection_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	w.add_child(layer)
	w.selection_box = SelectionBoxScript.new()
	w.selection_box.name = "SelectionBox"
	layer.add_child(w.selection_box)


func _build_ghost() -> void:
	w.ghost = MeshInstance3D.new()
	w.ghost.name = "BuildGhost"
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	w.ghost.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 1.0, 0.4, 0.28)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	w.ghost.material_override = material
	w.ghost.visible = false
	w.add_child(w.ghost)

	# Gebaeudemodell als Vorschau in der Planphase
	w.ghost_model = Node3D.new()
	w.ghost_model.name = "BuildGhostModel"
	w.ghost_model.visible = false
	w.add_child(w.ghost_model)

	# Symbol und Tooltip, die dem Cursor im Bauplan folgen
	w.ghost_panel = PanelContainer.new()
	w.ghost_panel.name = "BuildGhostInfo"
	w.ghost_panel.add_theme_stylebox_override("panel", UiSkinScript.stone_panel_style())
	w.ghost_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.ghost_panel.visible = false
	w.hud.add_child(w.ghost_panel)
	var ghost_row := HBoxContainer.new()
	ghost_row.add_theme_constant_override("separation", 8)
	w.ghost_panel.add_child(ghost_row)
	w.ghost_icon = TextureRect.new()
	w.ghost_icon.custom_minimum_size = Vector2(42, 42)
	w.ghost_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	w.ghost_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ghost_row.add_child(w.ghost_icon)
	w.ghost_label = Label.new()
	w.ghost_label.add_theme_font_size_override("font_size", 16)
	w.ghost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	w.ghost_label.custom_minimum_size = Vector2(150, 0)
	var ghost_text := VBoxContainer.new()
	ghost_text.add_theme_constant_override("separation", 0)
	ghost_row.add_child(ghost_text)
	ghost_text.add_child(w.ghost_label)
	w.ghost_lack = Label.new()
	w.ghost_lack.add_theme_font_size_override("font_size", 16)
	w.ghost_lack.add_theme_color_override("font_color", Color(1.0, 0.36, 0.3))
	w.ghost_lack.visible = false
	ghost_text.add_child(w.ghost_lack)


func _build_hud() -> void:
	w.hud = CanvasLayer.new()
	w.hud.layer = 5
	w.add_child(w.hud)
	w.hud_root = Control.new()
	w.hud.add_child(w.hud_root)
	w.hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	w.hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.hud_root.theme = UiSkinScript.make_theme(false)

	var top := PanelContainer.new()
	w.hud_root.add_child(top)
	top.anchor_left = 0.0
	top.anchor_right = 1.0
	top.anchor_top = 0.0
	top.anchor_bottom = 0.0
	top.offset_left = 0.0
	top.offset_right = 0.0
	top.offset_top = 0.0
	top.offset_bottom = 46.0
	top.add_theme_stylebox_override("panel", UiSkinScript.stone_panel_style())
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 14)
	top_margin.add_theme_constant_override("margin_right", 14)
	top_margin.add_theme_constant_override("margin_top", 1)
	top_margin.add_theme_constant_override("margin_bottom", 1)
	top.add_child(top_margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	top_margin.add_child(row)

	var icons := {
		"food": "button_fish.png", "wood": "button_tree.png", "gold": "button_gold.png",
		"stone": "button_stone.png", "iron": "button_iron.png", "planks": "button_planks.png",
		"coal": "button_coal.png", "metal": "button_metal.png",
		"weapons": "button_weapons.png", "bricks": "button_bricks.png", "oil": "button_oil.png", "fuel": "button_fuel.png",
		"bread": "button_bread.png", "concrete": "button_concrete.png", "electronics": "button_electronics.png",
	}
	# Die Waren stehen in einer Reihe, bei wenig Platz in zweien, siehe hud_system._fit_bar
	w.goods_lines = VBoxContainer.new()
	w.goods_lines.add_theme_constant_override("separation", 0)
	w.goods_lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	w.goods_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(w.goods_lines)
	for number in 2:
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.goods_lines.add_child(line)
	for key in w.RESOURCE_KEYS:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		item.tooltip_text = Loc.t("%s: Im Lager ist Platz für %d") % [Loc.t("res_" + key), w.economy_sys.MOST]
		var icon := TextureRect.new()
		icon.texture = UiSkinScript.texture(String(icons[key]))
		icon.custom_minimum_size = Vector2(26, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		item.add_child(icon)
		var label := Label.new()
		label.text = Loc.t("res_" + key)
		label.add_theme_font_size_override("font_size", 18)
		item.add_child(label)
		w.goods_lines.get_child(0).add_child(item)
		w.hud_labels[key] = label

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	for key in ["pop", "epoch"]:
		var label := Label.new()
		label.text = Loc.t("res_" + key)
		label.add_theme_font_size_override("font_size", 18)
		row.add_child(label)
		w.hud_labels[key] = label

	var options_button := Button.new()
	options_button.text = Loc.t("options_title")
	w.hud_options_button = options_button
	options_button.add_theme_font_size_override("font_size", 16)
	options_button.pressed.connect(w._open_options)
	UiSkinScript.add_icon(options_button, "university", "building")
	row.add_child(options_button)

	# Drei schwebende Felder statt einer durchgehenden Leiste
	var minimap_panel := _hud_panel(Control.PRESET_BOTTOM_LEFT, Vector2(8, -8))
	w.minimap = MinimapScript.new()
	w.minimap.setup(w)
	w.minimap.custom_minimum_size = Vector2(172, 172)
	minimap_panel.add_child(w.minimap)

	w.group_bar = VBoxContainer.new()
	w.group_bar.add_theme_constant_override("separation", 3)
	w.group_bar.position = Vector2(8, 56)
	w.hud_root.add_child(w.group_bar)

	w.command_panel = _hud_panel(Control.PRESET_CENTER_BOTTOM, Vector2(0, -8))
	var command := VBoxContainer.new()
	command.add_theme_constant_override("separation", 4)
	w.command_panel.add_child(command)

	w.selected_label = Label.new()
	w.selected_label.text = Loc.t("hud_nothing_selected")
	w.selected_label.add_theme_font_size_override("font_size", 17)
	w.selected_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	command.add_child(w.selected_label)

	w.buttons_box = GridContainer.new()
	w.buttons_box.columns = 10
	w.buttons_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	w.buttons_box.add_theme_constant_override("h_separation", 4)
	w.buttons_box.add_theme_constant_override("v_separation", 4)
	command.add_child(w.buttons_box)

	w.queue_box = GridContainer.new()
	w.queue_box.columns = 11
	w.queue_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	w.queue_box.add_theme_constant_override("h_separation", 3)
	w.queue_box.add_theme_constant_override("v_separation", 3)
	command.add_child(w.queue_box)
	command.move_child(w.queue_box, 1)

	w.message_label = Label.new()
	w.message_label.add_theme_font_size_override("font_size", 18)
	w.message_label.add_theme_color_override("font_outline_color", Color.BLACK)
	w.message_label.add_theme_constant_override("outline_size", 6)
	w.message_label.modulate = Color(1.0, 0.85, 0.45)
	w.message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w.message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.hud_root.add_child(w.message_label)
	w.message_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	w.message_label.offset_top = 66.0
	w.message_label.offset_bottom = 90.0

	var info_panel := _hud_panel(Control.PRESET_BOTTOM_RIGHT, Vector2(-8, -8))
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 8)
	info_panel.add_child(info_row)

	w.info_icon = TextureRect.new()
	w.info_icon.custom_minimum_size = Vector2(52, 52)
	w.info_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	w.info_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	w.info_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	info_row.add_child(w.info_icon)

	w.info_label = Label.new()
	w.info_label.custom_minimum_size = Vector2(230, 0)
	w.info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w.info_label.add_theme_font_size_override("font_size", 15)
	info_row.add_child(w.info_label)


func _hud_panel(preset: int, offset: Vector2) -> PanelContainer:
	"""Halbtransparentes Feld, das mit seinem Inhalt nach oben waechst."""
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.065, 0.085, 0.84)
	style.set_corner_radius_all(10)
	style.set_border_width_all(1)
	style.border_color = Color(0.62, 0.52, 0.32, 0.55)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	# Der Halter fuellt den Bildschirm; das Feld bleibt immer unten innerhalb davon
	var holder := MarginContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		holder.add_theme_constant_override(side, 8)
	w.hud_root.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.size_flags_vertical = Control.SIZE_SHRINK_END
	if preset == Control.PRESET_BOTTOM_LEFT:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	elif preset == Control.PRESET_BOTTOM_RIGHT:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.add_child(panel)
	return panel


func _build_resource_nodes() -> void:
	var spawn_points := w._spawn_points()
	var attempts := 0
	var stones := 0
	var stone_limit := int(45 * w.map_scale * w.map_scale)
	var tries := int(6000 * w.map_scale * w.map_scale)
	var has_mountains: bool = w.map_shape != null and not w.map_shape.massifs.is_empty()
	while w.nodes.size() < int(130 * w.map_scale * w.map_scale) and attempts < tries:
		attempts += 1
		var px := w.rng.randf_range(-w.MAP_SIZE * 0.46, w.MAP_SIZE * 0.46)
		var pz := w.rng.randf_range(-w.MAP_SIZE * 0.46, w.MAP_SIZE * 0.46)
		var height := w._terrain_height(px, pz)
		if height < w.SEA_LEVEL + 0.6:
			continue
		var too_close := false
		for sp in spawn_points:
			if Vector2(px - sp.x, pz - sp.z).length() < 13.0:
				too_close = true
				break
		# Gold, Eisen und Kohle liegen offen nur am Bergfuss, Stein ueberall
		var foot: bool = has_mountains and w.map_shape.at_foot(px, pz)
		if w._too_steep(px, pz) or (not foot and stones >= stone_limit):
			continue
		if too_close or not _node_gap(px, pz, w.MINERAL_GAP, true):
			continue
		var kind: String = ["gold", "iron", "coal", "iron", "gold", "coal", "stone"][w.rng.randi() % 7] if foot else "stone"
		stones += int(kind == "stone")
		_create_node(kind, Vector3(px, height, pz))
	if w.map_shape != null:
		_build_home_deposits(spawn_points)


func _build_home_deposits(spawn_points: Array) -> void:
	"""Jeder Spieler findet nahe dem Start gleich viel Stein; Gold, Eisen und Kohle liegen dort im Boden (geology_system.gd)."""
	for spawn in spawn_points:
		var base := w.rng.randf_range(0.0, TAU)
		var step := 0
		for kind in ["stone", "stone", "stone"]:
			for attempt in 40:
				var angle := base + step * 2.1 + w.rng.randf_range(-0.3, 0.3) + attempt * 0.41
				var distance := w.rng.randf_range(15.0, 28.0)
				var px: float = spawn.x + cos(angle) * distance
				var pz: float = spawn.z + sin(angle) * distance
				var height := w._terrain_height(px, pz)
				if height < w.SEA_LEVEL + 0.8 or w._too_steep(px, pz) or not _node_gap(px, pz, 6.5 if attempt < 30 else 3.5):
					continue
				_create_node(kind, Vector3(px, height, pz))
				break
			step += 1


func _node_gap(x: float, z: float, gap: float, minerals_only: bool = false) -> bool:
	"""Ist im Umkreis noch kein anderes Vorkommen?"""
	for id in w._nodes_near(x, z, gap):
		var node: Dictionary = w.nodes[id]
		if minerals_only and not w.MINERALS.has(String(node["kind"])):
			continue
		if Vector2(node["pos"].x - x, node["pos"].z - z).length() < gap:
			return false
	return true


func _setup_nature(visual: Node3D, model: String, fallback_kind: String, size: float, position: Vector3) -> void:
	"""Neues Naturmodell laden; die Variante haengt nur vom Standort ab."""
	if NatureAssets.TABLE.has(model):
		var entry: Array = NatureAssets.TABLE[model]
		var variants: Array = entry[0]
		var pick: String = variants[absi(hash(Vector2i(int(position.x * 10.0), int(position.z * 10.0)))) % variants.size()]
		visual.call("setup", "res://assets/nature/%s.gltf" % pick, "nature", size * float(entry[1]), entry[2], 0.0)
	else:
		push_error("Kein Naturmodell zugeordnet: " + model)


func _build_forests() -> void:
	"""Dichte Waelder aus abbaubaren Baeumen; nur der Host legt sie an."""
	var settings: Dictionary = w.MAP_TYPES.get(String(w.config.get("map", "continental")), w.MAP_TYPES["continental"])
	var forest_rng := RandomNumberGenerator.new()
	forest_rng.seed = int(w.config.get("seed", 123456)) + 5501
	var centers: Array[Vector2] = []
	var limit := w.MAP_SIZE * 0.39
	_build_food(forest_rng, limit)
	for player in range(maxi(1, w._sorted_player_ids().size())):
		var spawn := w._player_spawn(player)
		var placed := 0
		for attempt in range(60):
			if placed >= int(settings["per_player"]):
				break
			var angle := forest_rng.randf() * TAU
			var center := Vector2(spawn.x, spawn.z) + Vector2.from_angle(angle) * forest_rng.randf_range(16.0, 22.0)
			if _grow_forest(forest_rng, center, forest_rng.randf_range(5.5, 7.5), centers, limit):
				placed += 1
	var neutral := 0
	for attempt in range(int(4000 * w.map_scale * w.map_scale)):
		if neutral >= int(int(settings["neutral"]) * w.map_scale * w.map_scale):
			break
		var center := Vector2(forest_rng.randf_range(-limit, limit), forest_rng.randf_range(-limit, limit))
		var far_from_starts := true
		for player in range(maxi(1, w._sorted_player_ids().size())):
			var spawn := w._player_spawn(player)
			if center.distance_to(Vector2(spawn.x, spawn.z)) < 22.0:
				far_from_starts = false
		if far_from_starts and _grow_forest(forest_rng, center, forest_rng.randf_range(6.0, 10.0), centers, limit):
			neutral += 1


func _build_food(food_rng: RandomNumberGenerator, limit: float) -> void:
	"""Beerenfelder und Wildherden: nahe jedem Start und verstreut."""
	for player in range(maxi(1, w._sorted_player_ids().size())):
		var spawn := w._player_spawn(player)
		var start := Vector2(spawn.x, spawn.z)
		var angle := food_rng.randf() * TAU
		_food_group(food_rng, start + Vector2.from_angle(angle) * 11.0, "", 7, 1.6)
		_food_group(food_rng, start + Vector2.from_angle(angle + 2.4) * 18.0, "deer", 4, 3.0)
	for entry in [["", 24, 5], ["deer", 26, 4], ["elephant", 9, 3]]:
		for group in range(int(int(entry[1]) * w.map_scale * w.map_scale)):
			var center := Vector2(food_rng.randf_range(-limit, limit), food_rng.randf_range(-limit, limit))
			_food_group(food_rng, center, String(entry[0]), int(entry[2]), 3.0)


func _food_group(food_rng: RandomNumberGenerator, center: Vector2, animal: String, count: int, spread: float) -> void:
	var placed := 0
	for attempt in range(count * 8):
		if placed >= count:
			return
		var spot := center + Vector2(food_rng.randf_range(-spread, spread), food_rng.randf_range(-spread, spread)) * 1.4
		var ground := w._terrain_height(spot.x, spot.y)
		if ground < w.SEA_LEVEL + 0.4 or w._too_steep(spot.x, spot.y) or absf(spot.x) > w.MAP_SIZE * 0.47 or absf(spot.y) > w.MAP_SIZE * 0.47:
			continue
		var blocked := false
		for node_id in w._nodes_near(spot.x, spot.y, 1.6):
			var node: Dictionary = w.nodes[node_id]
			if Vector2(node["pos"].x, node["pos"].z).distance_to(spot) < 1.5:
				blocked = true
				break
		if blocked:
			continue
		var look := {} if animal.is_empty() else {"animal": animal, "yaw": food_rng.randf() * TAU}
		_create_node("food", Vector3(spot.x, ground, spot.y), look)
		placed += 1


func _add_berries(bush: Node3D) -> void:
	"""Rote Fruechte machen Beerenstraeucher auf einen Blick erkennbar."""
	var mesh := SphereMesh.new()
	mesh.radius = 0.11
	mesh.height = 0.22
	mesh.radial_segments = 6
	mesh.rings = 3
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.85, 0.05, 0.12)
	material.roughness = 0.35
	material.emission_enabled = true
	material.emission = Color(0.25, 0.0, 0.02)
	mesh.material = material
	var berries := MultiMesh.new()
	berries.transform_format = MultiMesh.TRANSFORM_3D
	berries.mesh = mesh
	berries.instance_count = 26
	var berry_rng := RandomNumberGenerator.new()
	berry_rng.seed = hash(bush.position)
	for index in range(berries.instance_count):
		var direction := Vector3(berry_rng.randf_range(-1.0, 1.0), berry_rng.randf_range(0.0, 1.0), berry_rng.randf_range(-1.0, 1.0)).normalized()
		berries.set_instance_transform(index, Transform3D(Basis(), direction * Vector3(0.85, 1.0, 0.85) + Vector3(0.0, 0.35, 0.0)))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = berries
	instance.visibility_range_end = 130.0
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bush.add_child(instance)


func _grow_forest(forest_rng: RandomNumberGenerator, center: Vector2, radius: float, centers: Array[Vector2], limit: float) -> bool:
	if absf(center.x) > limit or absf(center.y) > limit or w._terrain_height(center.x, center.y) < w.SEA_LEVEL + 0.5:
		return false
	for other in centers:
		if center.distance_to(other) < radius + 11.0:
			return false
	centers.append(center)
	var species: Array = w.FOREST_SPECIES[forest_rng.randi() % w.FOREST_SPECIES.size()]
	const SPACING := 2.1
	var steps := int(ceil(radius * 1.3 / SPACING))
	var outline := forest_rng.randf() * TAU
	for gx in range(-steps, steps + 1):
		for gz in range(-steps, steps + 1):
			var spot := center + Vector2(gx, gz) * SPACING + Vector2(forest_rng.randf_range(-0.6, 0.6), forest_rng.randf_range(-0.6, 0.6))
			var offset := spot - center
			# Unregelmaessiger Rand statt Kreis
			var edge := radius * (1.0 + 0.28 * sin(offset.angle() * 3.0 + outline))
			if offset.length() > edge or _near_spawn(spot.x, spot.y):
				continue
			var ground := w._terrain_height(spot.x, spot.y)
			if ground < w.SEA_LEVEL + 0.3 or w._too_steep(spot.x, spot.y) or absf(spot.x) > limit or absf(spot.y) > limit:
				continue
			var blocked := false
			for node_id in w._nodes_near(spot.x, spot.y, 2.6):
				var node: Dictionary = w.nodes[node_id]
				if String(node["kind"]) != "wood" and Vector2(node["pos"].x, node["pos"].z).distance_to(spot) < 5.0:
					blocked = true
					break
			if blocked:
				continue
			var model: String = species[forest_rng.randi() % species.size()]
			_create_node("wood", Vector3(spot.x, ground, spot.y), {"model": model, "size": forest_rng.randf_range(2.8, 3.9), "yaw": forest_rng.randf() * TAU})
	return true


func _harvest_kind(model: String) -> String:
	if model.begins_with("tree_"):
		return "wood"
	if model in ["prop_rock", "prop_rocks"]:
		return "stone"
	if model in ["node_stone", "node_iron", "node_gold"]:
		return model.trim_prefix("node_")
	return ""


func _near_spawn(x: float, z: float) -> bool:
	for index in range(maxi(1, w._sorted_player_ids().size())):
		var spawn := w._player_spawn(index)
		if Vector2(x - spawn.x, z - spawn.z).length() < 12.0:
			return true
	return false


func _build_scenery() -> void:
	var scenery_rng := RandomNumberGenerator.new()
	scenery_rng.seed = int(w.config.get("seed", 123456)) + 8123
	for group in w.SCENERY_GROUPS:
		if not NatureAssets.TABLE.has(group["model"]):
			continue
		var placed := 0
		var attempts := 0
		var cluster := maxi(1, int(group.get("cluster", 1)))
		var wanted := roundi(int(group["count"]) * 5 * w.map_scale * w.map_scale)
		if _harvest_kind(String(group["model"])) == "wood":
			wanted = maxi(1, wanted / 6)
			cluster = 1
		elif _harvest_kind(String(group["model"])) != "":
			wanted = maxi(1, wanted / 6)
			cluster = 1
		while placed < wanted and attempts < wanted * 26:
			attempts += 1
			var px := scenery_rng.randf_range(-w.MAP_SIZE * 0.55, w.MAP_SIZE * 0.55)
			var pz := scenery_rng.randf_range(-w.MAP_SIZE * 0.55, w.MAP_SIZE * 0.55)
			var height := w._terrain_height(px, pz)
			if height < w.SEA_LEVEL + 0.35:
				continue
			if w._shore_factor(px, pz) > 0.55:
				continue
			var wetness := _wetness(px, pz)
			if wetness > float(group["wet"]) and scenery_rng.randf() < 0.5:
				continue
			if wetness < float(group["dry"]) and scenery_rng.randf() < 0.45:
				continue
			# Gruppen: mehrere Exemplare dicht beieinander streuen
			for instance in range(cluster):
				var offset_x := scenery_rng.randf_range(-2.6, 2.6)
				var offset_z := scenery_rng.randf_range(-2.6, 2.6)
				var ix := px + offset_x
				var iz := pz + offset_z
				var ground := w._terrain_height(ix, iz)
				# Am Fels waechst nichts mehr
				if ground < w.SEA_LEVEL + 0.3 or w._too_steep(ix, iz) or w.terrain_pads.covers(ix, iz):
					continue
				var harvest := _harvest_kind(String(group["model"]))
				if harvest != "":
					var size := float(group["scale"]) * scenery_rng.randf_range(0.82, 1.22)
					var yaw := scenery_rng.randf() * TAU
					# Nur der Host legt Knoten an, Clients erhalten sie mit dem Spielstand.
					if Net.is_host and not _near_spawn(ix, iz) and (harvest == "wood" or _node_gap(ix, iz, w.MINERAL_GAP, true)):
						_create_node(harvest, Vector3(ix, ground, iz), {"model": String(group["model"]), "size": size, "yaw": yaw})
					continue
				var visual := ModelVisualScript.new()
				var prop_kind := "resource" if String(group["model"]).begins_with("prop_grass") or String(group["model"]) in ["prop_crabgrass", "prop_cattails", "prop_fern", "prop_roses", "prop_daisies", "prop_thistles", "prop_violets"] else "tree"
				if String(group["model"]).begins_with("prop_rock") or String(group["model"]) in ["node_stone", "node_iron", "node_gold", "prop_rock", "prop_rocks"]:
					prop_kind = "rock"
				_setup_nature(visual, String(group["model"]), prop_kind, float(group["scale"]) * scenery_rng.randf_range(0.82, 1.22), Vector3(ix, ground, iz))
				visual.position = Vector3(ix, ground, iz)
				visual.rotation.y = scenery_rng.randf() * TAU
				w.visual_root.add_child(visual)
				w.scenery_props.append(visual)
				w.view_sys._fog_register(visual)
				w.nature_batch.adopt(visual)
			placed += 1


func _wetness(x: float, z: float) -> float:
	# Feuchte steigt zur Kueste hin an, zusaetzlich_noisegesteuert
	var coast := 1.0 - clampf((maxf(absf(x), absf(z)) - w.COAST_START * 0.55) / (w.COAST_START * 0.45), 0.0, 1.0)
	var noise_value := (w.wetness_noise.get_noise_2d(x, z) + 1.0) * 0.5
	return clampf(coast * 0.65 + noise_value * 0.35, 0.0, 1.0)


func _create_node(kind: String, position: Vector3, look: Dictionary = {}) -> void:
	var amount := 400
	var resource := "wood"
	match kind:
		"food":
			amount = 800
			resource = "food"
		"gold":
			amount = 2600
			resource = "gold"
		"stone":
			amount = 2600
			resource = "stone"
		"iron":
			amount = 2100
			resource = "iron"
		"coal":
			amount = 2100
			resource = "coal"
		"sign":
			resource = "sign"
	var id := w.next_node_id
	w.next_node_id += 1
	w.nodes[id] = {
		"id": id,
		"kind": kind,
		"resource": resource,
		"pos": position,
		"amount": amount,
		"max_amount": amount,
	}
	if look.has("animal"):
		w.nodes[id].merge(look)
		amount = 1200 if look["animal"] == "elephant" else 420
		w.nodes[id]["amount"] = amount
		w.nodes[id]["max_amount"] = amount
	elif not look.is_empty():
		w.nodes[id].merge(look)
		if kind == "wood":
			w.nodes[id]["amount"] = 260
			w.nodes[id]["max_amount"] = 260
		elif String(look.get("model", "")).begins_with("prop_rock"):
			w.nodes[id]["amount"] = 900
			w.nodes[id]["max_amount"] = 900
	_create_node_visual(id, w.nodes[id])


func _create_node_visual(id: int, node: Dictionary) -> void:
	if w.node_visuals.has(id):
		return
	_build_node_visual(id, node)
	if w.node_visuals.has(id):
		w.workshop_sys.watch(id, node)
		w.view_sys._fog_register(w.node_visuals[id]["root"])
		w.nature_batch.adopt(w.node_visuals[id]["root"])


func _build_node_visual(id: int, node: Dictionary) -> void:
	var cell := w._node_cell(node["pos"].x, node["pos"].z)
	if not w.node_grid.has(cell):
		w.node_grid[cell] = []
	if not w.node_grid[cell].has(id):
		w.node_grid[cell].append(id)
	if node.has("animal"):
		w.animal_ids[id] = true
	if node.has("farm"):
		# Der Acker selbst ist das Gebaeude; hier nur ein Anker
		var anchor := Node3D.new()
		anchor.position = node["pos"]
		w.visual_root.add_child(anchor)
		w.node_visuals[id] = {"root": anchor}
		return
	var kind := String(node["kind"])
	if kind == "sign":
		# Nur der eigene Spieler und Verbuendete sehen, was der Geologe gefunden hat
		if w._is_ally(w.local_id, int(node["owner"])):
			var board := ModelVisualScript.new()
			board.setup("res://assets/vehicles/schild_%s.glb" % node["ore"], "cargo", 11.0, Color.WHITE, 0.0)
			board.position = node["pos"]
			board.rotation.y = 0.35
			board.set_meta("sign", true)
			w.sign_ids[id] = true
			w.visual_root.add_child(board)
			w.node_visuals[id] = {"root": board}
		return
	if kind == "fish":
		w.naval_sys._fish_visual(id, node)
		return
	if node.has("animal"):
		var animal := ModelVisualScript.new()
		animal.call("setup", "res://assets/vehicles/tier_%s.glb" % node["animal"], "vehicle", ANIMAL_SIZES.get(node["animal"], 2.4), Color.WHITE, 0.0)
		animal.position = node["pos"]
		animal.rotation.y = float(node["yaw"])
		w.visual_root.add_child(animal)
		w.node_visuals[id] = {"root": animal}
		return
	if kind == "food":
		var bush := Node3D.new()
		bush.position = node["pos"]
		w.visual_root.add_child(bush)
		var leaves := ModelVisualScript.new()
		leaves.call("setup", "res://assets/nature/Bush_Common_Flowers.gltf", "nature", 1.4, Color.WHITE, 0.0)
		bush.add_child(leaves)
		_add_berries(bush)
		w.node_visuals[id] = {"root": bush}
		return
	if node.has("model"):
		var scenery := ModelVisualScript.new()
		_setup_nature(scenery, String(node["model"]), "tree" if kind == "wood" else "rock", float(node["size"]), node["pos"])
		scenery.position = node["pos"]
		scenery.rotation.y = float(node["yaw"])
		w.visual_root.add_child(scenery)
		w.node_visuals[id] = {"root": scenery}
		return
	var candidates: Array[String] = []
	var target := 4.2
	var node_kind := "tree"
	match kind:
		"wood":
			candidates = ["node_wood_a", "node_wood_b", "node_wood_c"]
			target = 4.6
		"food":
			candidates = ["node_food"]
			target = 1.7
		"gold":
			candidates = ["node_gold"]
			target = 1.6
			node_kind = "rock"
		"stone":
			candidates = ["node_stone"]
			target = 1.6
			node_kind = "rock"
		"iron":
			candidates = ["node_iron"]
			target = 1.6
			node_kind = "rock"
		"coal":
			candidates = ["node_coal"]
			target = 1.6
			node_kind = "rock"
	if not candidates.is_empty():
		var pick := candidates[w.rng.randi() % candidates.size()]
		if NatureAssets.TABLE.has(pick):
			var visual := ModelVisualScript.new()
			_setup_nature(visual, pick, node_kind, target * w.rng.randf_range(0.9, 1.15), node["pos"])
			visual.position = node["pos"]
			visual.rotation.y = w.rng.randf() * TAU
			w.visual_root.add_child(visual)
			w.node_visuals[id] = {"root": visual}
			return
	var root := Node3D.new()
	root.name = "Node_%d" % id
	root.position = node["pos"]
	if kind == "wood":
		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.2
		trunk_mesh.bottom_radius = 0.3
		trunk_mesh.height = 2.4
		trunk.mesh = trunk_mesh
		var trunk_mat := StandardMaterial3D.new()
		trunk_mat.albedo_color = Color(0.28, 0.20, 0.12)
		trunk.material_override = trunk_mat
		trunk.position.y = 1.2
		root.add_child(trunk)
		var leaves := MeshInstance3D.new()
		var leaf_mesh := SphereMesh.new()
		leaf_mesh.radius = 1.3
		leaf_mesh.height = 2.6
		leaves.mesh = leaf_mesh
		var leaf_mat := StandardMaterial3D.new()
		leaf_mat.albedo_color = Color(0.16, 0.34, 0.16)
		leaves.material_override = leaf_mat
		leaves.position.y = 3.2
		root.add_child(leaves)
	else:
		var rock := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.1
		sphere.height = 1.8
		rock.mesh = sphere
		var material := StandardMaterial3D.new()
		match kind:
			"gold":
				material.albedo_color = Color(0.95, 0.78, 0.20)
				material.metallic = 0.6
			"stone":
				material.albedo_color = Color(0.55, 0.55, 0.52)
			"iron":
				material.albedo_color = Color(0.38, 0.40, 0.44)
				material.metallic = 0.5
			_:
				material.albedo_color = Color(0.30, 0.65, 0.28)
		rock.material_override = material
		rock.position.y = 0.9
		root.add_child(rock)
	w.visual_root.add_child(root)
	w.node_visuals[id] = {"root": root}


func _setup_ww2_scenario() -> void:
	"""Testpartie: beide Seiten mit ausgebauter Basis und Armee im Zweiten Weltkrieg."""
	var layout := [["town_center", -14, -14], ["airport", 30, 10], ["house", -26, -4], ["house", -26, 6], ["house", -26, 16], ["barracks", 4, -18],
		["factory", 20, -16], ["siege_factory", 30, -30], ["stable", -14, 18], ["university", 2, 18], ["farm", -28, -18],
		["farm", -18, -28], ["aa_gun", 14, 18], ["tower", 30, -4], ["tower", -4, 30]]
	var army := [["marine", 12], ["bazooka", 4], ["machine_gun", 4], ["flame_thrower", 2], ["sherman", 4], ["panzer", 2],
		["artillery", 2], ["57mm_at_gun", 2], ["spitfire", 3], ["b_17", 2], ["citizen", 8]]
	var center := Vector3.ZERO
	for index in range(w._sorted_player_ids().size()):
		var pid := int(w._sorted_player_ids()[index])
		var player: Dictionary = w.players[pid]
		player["epoch"] = 11
		for key in w.RESOURCE_KEYS:
			player[key] = 20000
		player["effects"] = GameData.merge_effects(player.get("effects", {}), {"pop_cap": 150})
		var base := w._player_spawn(index)
		if pid == w.local_id:
			center = base
		for node_id in w._nodes_near(base.x, base.z, 66.0):
			var spot: Vector3 = w.nodes[node_id]["pos"]
			if spot.distance_to(base) < 62.0 and String(w.nodes[node_id]["kind"]) == "wood":
				w.economy_sys._remove_node(node_id)
		for entry in layout:
			var place := base + Vector3(float(entry[1]), 0.0, float(entry[2]))
			for node_id in w._nodes_near(place.x, place.z, 8.0):
				if w.nodes[node_id]["pos"].distance_to(place) < 6.0:
					w.economy_sys._remove_node(node_id)
			if not GameData.buildings.has(entry[0]):
				continue
			# Passt der Platz nicht, ringsum weitersuchen
			var found := false
			for ring in range(0, 40, 4):
				for k in range(1 if ring == 0 else 16):
					var spot := place + Vector3(cos(TAU * k / 16.0), 0.0, sin(TAU * k / 16.0)) * float(ring)
					for node_id in w._nodes_near(spot.x, spot.z, 12.0):
						if w.nodes[node_id]["pos"].distance_to(spot) < 10.0 and String(w.nodes[node_id]["kind"]) == "wood":
							w.economy_sys._remove_node(node_id)
					if not found and w._placement_problem(entry[0], spot) == "":
						w._create_building(entry[0], pid, spot, true)
						found = true
				if found:
					break
		# Aufstellung vor der Basis in Richtung Kartenmitte
		var forward := Vector3(-base.x, 0.0, -base.z).normalized()
		var right := forward.cross(Vector3.UP)
		var slot := 0
		for group in army:
			for n in range(int(group[1])):
				if not GameData.units.has(group[0]):
					continue
				var place := base + forward * (46.0 + 3.6 * float(slot / 9)) + right * (float(slot % 9) - 4.0) * 3.2
				if String(group[0]) == "citizen":
					place = base + Vector3(float(n) * 1.6 - 6.0, 0.0, 9.0)
				w._create_unit(group[0], pid, place)
				slot += 1
		for unit_id in w.entities.keys():
			if int(w.entities[unit_id]["owner"]) == pid and w._is_plane(w.entities[unit_id]):
				var home := w.flight_sys._free_airport(pid, base)
				if home > 0:
					w.entities[unit_id]["fuel"] = w.flight_sys._flight_time(w.entities[unit_id])
					w.flight_sys._park_plane(w.entities[unit_id], home)
		w.economy_sys._recalc_player(pid)
		if w.ai_state.has(pid):
			w.ai_state[pid]["attack"] = 90.0
	w.camera_rig.position = center
	w.camera_base_position = Vector3(0.0, 54.0, 50.0)
	w.hud_sys._refresh_hud()
	w._show_message(Loc.t("Zweiter Weltkrieg: Der Gegner greift in 90 Sekunden an."))


func _spawn_initial() -> void:
	var ids := w._sorted_player_ids()
	for index in range(ids.size()):
		var pid := int(ids[index])
		var center := w._player_spawn(index)
		var peer: Dictionary = w.config.get("peers", {}).get(pid, {})
		w.players[pid] = {
			"name": String(peer.get("name", Loc.t("Spieler"))),
			"civ": String(peer.get("civ", "germany")),
			"ai": bool(peer.get("ai", false)),
			# Teamregeln und Pruefungen in teams.gd (Teams.are_allies / are_enemies)
			"team": Teams.normalize(peer.get("team", Teams.NONE)),
			"pop": 0, "pop_cap": 10, "epoch": w._start_epoch(),
			"techs": [], "effects": {}, "research": {}, "advancing": 0.0,
		}
		# Startvorrat, in der Lobby einstellbar (Faktor 1 = wie bisher)
		var plenty := float(w.config.get("start_resources", 1.0))
		for key in w.START_STOCK:
			w.players[pid][key] = int(round(float(w.START_STOCK[key]) * plenty))
		# Wer nach der Jungsteinzeit beginnt, hat schon Bretter
		if w._start_epoch() >= 3:
			w.players[pid]["planks"] = int(round(200.0 * plenty))
		if w._start_epoch() >= 5:
			w.players[pid]["metal"] = int(round(250.0 * plenty))
			w.players[pid]["coal"] = int(round(100.0 * plenty))
		if w._start_epoch() >= 10:
			w.players[pid]["fuel"] = int(round(200.0 * plenty))
			w.players[pid]["concrete"] = int(round(80.0 * plenty))
		if w._start_epoch() >= 12:
			w.players[pid]["electronics"] = int(round(45.0 * plenty))
		w._create_building("settlement", pid, center, true)
		for k in range(4):
			var angle := TAU * float(k) / 4.0
			var offset := Vector3(cos(angle), 0.0, sin(angle)) * 6.5
			w._create_unit("citizen", pid, center + offset)
		var fighter := String(w.START_FIGHTERS[w._start_epoch() - 1])
		if not GameData.units.has(fighter):
			fighter = w._first_unit_for_role("infantry", 1)
		if not fighter.is_empty():
			w._create_unit(fighter, pid, center + Vector3(9.0, 0.0, 0.0))
	for pid in w.players.keys():
		w.economy_sys._recalc_player(pid)


func _build_fish() -> void:
	"""Fischschwaerme rund um die Kueste; ueberall gleich, daher ohne Netzabgleich."""
	var fish_rng := RandomNumberGenerator.new()
	fish_rng.seed = 7777
	var placed: Array = []
	var attempts := 0
	while placed.size() < int(w.FISH_SPOTS * w.map_scale * w.map_scale) and attempts < int(4000 * w.map_scale * w.map_scale):
		attempts += 1
		var px := fish_rng.randf_range(-w.COAST_END - 22.0, w.COAST_END + 22.0)
		var pz := fish_rng.randf_range(-w.COAST_END - 22.0, w.COAST_END + 22.0)
		if w._terrain_height(px, pz) > w.SEA_LEVEL - 0.5 or maxf(absf(px), absf(pz)) > w.COAST_END + 22.0:
			continue
		var spot := Vector3(px, w.SEA_LEVEL, pz)
		if placed.any(func(other): return other.distance_to(spot) < 16.0):
			continue
		placed.append(spot)
		# Feste Nummern oberhalb aller anderen Vorkommen
		var id := 900000 + placed.size()
		w.nodes[id] = {"id": id, "kind": "fish", "resource": "food", "pos": spot, "amount": 700, "max_amount": 700}
		w.fish_ids[id] = true
		_create_node_visual(id, w.nodes[id])


func _setup_navy_scenario() -> void:
	"""Marine-Testspiel (--navy): Hafen, Werft und eine kleine Flotte an der naechsten Kueste."""
	var base := w._player_spawn(w._sorted_player_ids().find(w.local_id))
	var out := Vector3(base.x, 0.0, base.z).normalized()
	var side := Vector3(-out.z, 0.0, out.x)
	var shore := base
	while w._terrain_height(shore.x, shore.z) > w.SEA_LEVEL + 0.3 and shore.length() < w.MAP_SIZE:
		shore += out
	var places := {"dock": -14.0, "naval_yard": 16.0}
	for type_id in places:
		var done := false
		for back in range(0, 24):
			for shift in [0.0, 8.0, -8.0, 16.0, -16.0]:
				var spot: Vector3 = shore - out * float(back) * 0.5 + side * (float(places[type_id]) + shift)
				if not done and w._placement_problem(type_id, spot) == "":
					w._create_building(type_id, w.local_id, spot, true, w._harbor_yaw(spot))
					done = true
	var fleet := ["fishing_boat_trawler", "transport_atomic", "frigate_world_war", "dreadnought", "bismarck", "enterprise_carrier", "u_boat", "u_boat"]
	for index in range(fleet.size()):
		var spot := shore + out * (22.0 + (index % 2) * 16.0) + side * ((index - fleet.size() * 0.5) * 13.0)
		w._create_unit(fleet[index], w.local_id, spot)
	for index in range(8):
		var place := shore - out * (30.0 + (index / 4) * 2.0) + side * (index % 4 * 2.0 - 3.0)
		w._create_unit("marine", w.local_id, place)
	w.camera_rig.position = shore + out * 10.0
