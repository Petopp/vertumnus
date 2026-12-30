extends Node3D
# Zeichnet Baeume, Felsen, Straeucher und Gras feldweise gemeinsam (MultiMesh) statt einzeln.
# Die Einzelobjekte bleiben als leere Anker bestehen: Klicken, Nebel und Abbau arbeiten weiter mit ihnen;
# wird ein Anker sichtbar, unsichtbar oder entfernt, baut sich nur sein Feld neu auf.

# Aus der Ferne tritt an die Stelle der Modelle je ein Bild davon ("Fernbild"), feines Gras entfaellt ganz.

const CELL := 48.0
# Entfernung Kamera-Feldmitte, ab der das Fernbild uebernimmt; feines Gras entfaellt etwas dahinter
const NEAR := 62.0
const GRASS := 84.0
# Schatten zeigt die Sonne nur bis 100 Meter
const SHADOW := 100.0 + CELL * 0.7
const PICTURE_SIZE := 256
# Neigung der Spielkamera (world_builder._build_camera): aus dieser Richtung werden die Fernbilder aufgenommen
const CAMERA_TILT := -48.0

# Ab so vielen Dreiecken wirft statt des Modells sein Umriss den Schatten (Baeume, Straeucher)
const HEAVY := 400
# Lage der Umrissflaeche hinter der Mitte, siehe schattenbild.gdshader
const SHADE_BACK := 0.0
# Der Umriss wirft keine feinen Schatten zwischen die Zweige; ohne Ausgleich wirken Nadelbaeume zu hell
const NEEDLES := "Leaves_Pine"
const NEEDLE_SHADE := 0.84

var groups := {}
# Kennung des Netzes -> Material mit dem Umriss aus Sicht der Sonne
var outlines := {}
var changed := {}
# Kennung des Netzes -> Rechteck mit dem Fernbild; null, solange es noch nicht aufgenommen ist
var pictures := {}
var wanted := []
# Laufende Aufnahmen und Bilder, die sie noch zum Fertigzeichnen brauchen
var studios := []
var studio_wait := 0
var shadows := true


func adopt(root: Node3D) -> void:
	"""Netze eines Naturobjekts uebernehmen. Muss im Baum stehen und seine endgueltige Lage haben."""
	if root.has_meta("batched"):
		return
	var parts: Array[MeshInstance3D] = []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).has_meta("nature"):
			parts.append(node)
	if parts.is_empty():
		return
	var cell := Vector2i(floori(root.position.x / CELL), floori(root.position.z / CELL))
	var keys: Array[String] = []
	for part in parts:
		var tint := part.get_surface_override_material(0)
		var shadow := part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var key := "%s|%d|%d|%s" % [cell, part.mesh.get_instance_id(), tint.get_instance_id() if tint != null else 0, shadow]
		if not groups.has(key):
			groups[key] = {"mesh": part.mesh, "tint": tint, "shadow": shadow, "reach": part.visibility_range_end, "items": {}, "view": null, "distant": null, "caster": null}
			if shadow and tint == null and not pictures.has(part.mesh.get_instance_id()):
				pictures[part.mesh.get_instance_id()] = null
				wanted.append(part.mesh)
		var items: Dictionary = groups[key]["items"]
		if not items.has(root):
			items[root] = []
		items[root].append(_relative(root, part))
		if key not in keys:
			keys.append(key)
		part.free()
	root.set_meta("batched", keys)
	root.visibility_changed.connect(touch.bind(root))
	root.tree_exiting.connect(_drop.bind(root))
	touch(root)


func touch(root: Node3D) -> void:
	"""Lage oder Sichtbarkeit hat sich geaendert."""
	for key in root.get_meta("batched", []):
		changed[key] = true


func _drop(root: Node3D) -> void:
	for key in root.get_meta("batched", []):
		groups[key]["items"].erase(root)
		changed[key] = true


func _relative(root: Node3D, part: Node3D) -> Transform3D:
	var result := part.transform
	var above := part.get_parent() as Node3D
	while above != root:
		result = above.transform * result
		above = above.get_parent() as Node3D
	return result


func _process(_delta: float) -> void:
	for key in changed:
		_rebuild(groups[key])
	changed.clear()
	if not studios.is_empty():
		# Gezaehlt statt mit await: das liess in Godot 4.3 alle Baummodelle beim Beenden haengen
		studio_wait -= 1
		if studio_wait <= 0:
			_develop_pictures()
	elif not wanted.is_empty() and DisplayServer.get_name() != "headless":
		# Jedes Modell einmal aus Sicht der Spielkamera aufnehmen, im Licht des Spiels
		for mesh: Mesh in wanted:
			if _triangles(mesh) >= HEAVY:
				_shade_needles(mesh)
			studios.append(_studio(mesh))
			if not outlines.has(mesh.get_instance_id()) and _triangles(mesh) >= HEAVY and not _is_rock(mesh):
				studios.append(_studio(mesh, true))
		wanted.clear()
		studio_wait = 4


func retake() -> void:
	"""Fernbilder neu aufnehmen, weil sich das Licht geaendert hat."""
	for key in groups:
		var mesh: Mesh = groups[key]["mesh"]
		if pictures.has(mesh.get_instance_id()) and not wanted.has(mesh):
			wanted.append(mesh)


func set_shadows(on: bool) -> void:
	if on == shadows:
		return
	shadows = on
	for key in groups:
		_show(groups[key])


func _show(group: Dictionary) -> void:
	"""Nahe Felder zeigen das Modell, ferne das Bild; die Entfernung prueft die Engine selbst."""
	var view: MultiMeshInstance3D = group["view"]
	if view == null:
		return
	var filled := view.multimesh.instance_count > 0
	view.visible = filled
	if not group["shadow"]:
		return
	var quad: Mesh = pictures.get(group["mesh"].get_instance_id()) if group["tint"] == null else null
	if quad != null and group["distant"] == null:
		var distant := _layer(MultiMesh.new(), quad, null, float(group["reach"]) + CELL * 0.5)
		distant.visibility_range_begin = NEAR
		view.visibility_range_end = NEAR
		group["distant"] = distant
		_copy_places(group)
	if group["distant"] != null:
		if quad != null and group["distant"].multimesh.mesh != quad:
			group["distant"].multimesh.mesh = quad
		group["distant"].visible = filled
		var outline: Material = outlines.get(group["mesh"].get_instance_id())
		if outline != null and group["caster"].material_override == null:
			# Gleiche Plaetze wie das Fernbild, aber der Umriss zur Sonne statt des ganzen Modells
			group["caster"].multimesh = group["distant"].multimesh
			group["caster"].material_override = outline
	group["caster"].visible = filled and shadows


func _layer(places: MultiMesh, mesh: Mesh, tint: Material, reach: float) -> MultiMeshInstance3D:
	if places.mesh == null:
		places.transform_format = MultiMesh.TRANSFORM_3D
		places.mesh = mesh
	var layer := MultiMeshInstance3D.new()
	layer.multimesh = places
	layer.material_override = tint
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.visibility_range_end = reach
	add_child(layer)
	return layer


func _copy_places(group: Dictionary) -> void:
	var from: MultiMesh = (group["view"] as MultiMeshInstance3D).multimesh
	var to: MultiMesh = (group["distant"] as MultiMeshInstance3D).multimesh
	to.instance_count = from.instance_count
	for index in from.instance_count:
		to.set_instance_transform(index, from.get_instance_transform(index))


func _develop_pictures() -> void:
	for studio: SubViewport in studios:
		var image := studio.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.fix_alpha_edges()
		image.generate_mipmaps()
		if studio.get_meta("sunward"):
			var shade := ShaderMaterial.new()
			shade.shader = preload("res://assets/shaders/schattenbild.gdshader")
			shade.set_shader_parameter("outline", ImageTexture.create_from_image(image))
			shade.set_shader_parameter("middle", studio.get_meta("middle"))
			shade.set_shader_parameter("reach", studio.get_meta("reach"))
			shade.set_shader_parameter("back", SHADE_BACK)
			outlines[studio.get_meta("mesh_id")] = shade
			studio.queue_free()
			continue
		var material := ShaderMaterial.new()
		material.shader = preload("res://assets/shaders/fernbild.gdshader")
		material.set_shader_parameter("picture", ImageTexture.create_from_image(image))
		material.set_shader_parameter("middle", studio.get_meta("middle"))
		material.set_shader_parameter("reach", studio.get_meta("reach"))
		var quad := QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		quad.material = material
		quad.custom_aabb = (studio.get_meta("box") as AABB).grow(1.0)
		pictures[studio.get_meta("mesh_id")] = quad
		studio.queue_free()
	studios.clear()
	for key in groups:
		_show(groups[key])


func _shade_needles(mesh: Mesh) -> void:
	for surface in mesh.get_surface_count():
		var plain := mesh.surface_get_material(surface) as BaseMaterial3D
		if plain == null or plain.resource_name != NEEDLES or plain.has_meta("plain"):
			continue
		var darker := plain.duplicate() as BaseMaterial3D
		darker.albedo_color = Color(plain.albedo_color.r * NEEDLE_SHADE, plain.albedo_color.g * NEEDLE_SHADE, plain.albedo_color.b * NEEDLE_SHADE, plain.albedo_color.a)
		darker.set_meta("plain", plain)
		mesh.surface_set_material(surface, darker)


func _is_rock(mesh: Mesh) -> bool:
	"""Felsen: dicht und flach. Sie werfen den Schatten selbst; eine Flaeche in der Mitte passt nicht zu ihrem breiten Fuss."""
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface) as BaseMaterial3D
		if material == null or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return false
	var size := mesh.get_aabb().size
	return size.y < maxf(size.x, size.z) * 1.4


func _triangles(mesh: Mesh) -> int:
	var count := 0
	for surface in mesh.get_surface_count():
		var corners: int = mesh.surface_get_array_index_len(surface) if mesh is ArrayMesh else 0
		if mesh is ArrayMesh and corners == 0:
			corners = mesh.surface_get_array_len(surface)
		count += corners / 3
	return count


func _studio(mesh: Mesh, sunward: bool = false) -> SubViewport:
	"""Modell aufnehmen: aus Sicht der Spielkamera oder (sunward) aus Sicht der Sonne fuer den Schatten."""
	var w := get_parent()
	var box := mesh.get_aabb()
	var wide := maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))
	if sunward:
		# Die Sonne steht schraeg zur Karte
		wide *= sqrt(2.0)
	var tilt: float = -w.sun_light.rotation.x if sunward else deg_to_rad(-CAMERA_TILT)
	var middle := box.get_center().y
	var reach := maxf(wide, box.size.y * 0.5 * cos(tilt) + wide * sin(tilt)) * 1.02
	var studio := SubViewport.new()
	studio.size = Vector2i(PICTURE_SIZE, PICTURE_SIZE)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	studio.set_meta("mesh_id", mesh.get_instance_id())
	studio.set_meta("box", box)
	studio.set_meta("sunward", sunward)
	studio.set_meta("middle", middle)
	studio.set_meta("reach", reach)
	var model := MeshInstance3D.new()
	model.mesh = mesh
	# Nadelbaeume zeigen auch nah keine feinen Schatten: im Fernbild ebenso, sonst springt beim Zoomen die Farbe
	for surface in mesh.get_surface_count():
		var used := mesh.surface_get_material(surface)
		if used != null and used.has_meta("plain"):
			model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	studio.add_child(model)
	var sun := DirectionalLight3D.new()
	sun.rotation = w.sun_light.rotation
	sun.light_energy = w.sun_light.light_energy
	# Wie im Spiel, sonst stimmt die Helligkeit nicht
	sun.shadow_enabled = w.sun_light.shadow_enabled
	sun.directional_shadow_max_distance = reach * 8.0
	studio.add_child(sun)
	var air := WorldEnvironment.new()
	air.environment = w.sky_environment.duplicate()
	air.environment.background_mode = Environment.BG_CLEAR_COLOR
	studio.add_child(air)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = reach * 2.0
	eye.rotation = w.sun_light.rotation if sunward else Vector3(-tilt, 0.0, 0.0)
	eye.position = Vector3(0.0, middle, 0.0) + Basis.from_euler(eye.rotation).z * reach * 4.0
	eye.far = reach * 10.0
	eye.current = true
	studio.add_child(eye)
	add_child(studio)
	return studio


func _rebuild(group: Dictionary) -> void:
	var places: Array[Transform3D] = []
	for root: Node3D in group["items"]:
		if root.visible:
			for local: Transform3D in group["items"][root]:
				places.append(root.transform * local)
	var view: MultiMeshInstance3D = group["view"]
	if view == null:
		if places.is_empty():
			return
		view = _layer(MultiMesh.new(), group["mesh"], group["tint"], float(group["reach"]) + CELL * 0.5 if group["shadow"] else GRASS)
		if group["shadow"]:
			# Eigene Ebene nur fuer den Schatten: er bleibt auch unter dem Fernbild
			var caster := _layer(view.multimesh, null, null, SHADOW)
			caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			# Im Schatten genuegt ein grobes Modell
			caster.lod_bias = 1.0 if _is_rock(group["mesh"]) else 0.25
			group["caster"] = caster
		group["view"] = view
	view.multimesh.instance_count = places.size()
	for index in places.size():
		view.multimesh.set_instance_transform(index, places[index])
	if group["distant"] != null:
		_copy_places(group)
	_show(group)
