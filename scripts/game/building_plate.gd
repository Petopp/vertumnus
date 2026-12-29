extends RefCounted
# Kleine Bodenplatte unter Gebaeuden, passend zur Epoche.

# Oberkante ueber dem Boden; das Modell wird um denselben Wert angehoben
const TOP := 0.12
const MARGIN := 0.45
# Ohne Platte: Mauern und Tore folgen dem Gelaende, Haefen stehen im Wasser, Felder sind selbst Boden
const WITHOUT := ["wall", "gate", "dock", "naval_yard", "farm", "oil_rig"]

static var _materials := {}


static func add(visual: Node3D, type_id: String, epoch: int) -> void:
	if type_id in WITHOUT or visual.get("model_root") == null:
		return
	var bounds := _footprint(visual, visual.get("model_root"))
	if bounds.size.x <= 0.0:
		return
	var center := bounds.get_center()
	var size := Vector2(bounds.size.x, bounds.size.z) + Vector2.ONE * MARGIN * 2.0
	var era := 0 if epoch <= 3 else (1 if epoch <= 9 else 2)
	# Platte und etwas breiterer, tieferer Rand
	_slab(visual, Vector3(size.x, TOP + 0.5, size.y), Vector3(center.x, TOP - (TOP + 0.5) * 0.5, center.z), _material(era, false))
	_slab(visual, Vector3(size.x + 0.5, 0.55, size.y + 0.5), Vector3(center.x, TOP * 0.45 - 0.275, center.z), _material(era, true))
	# Minimal hoeher als die Platte, damit flache Boeden des Modells nicht flimmern
	visual.call("set_altitude", TOP + 0.05)


static func _slab(parent: Node3D, size: Vector3, position: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	var slab := MeshInstance3D.new()
	slab.mesh = box
	slab.material_override = material
	slab.position = position
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(slab)


static func _footprint(visual: Node3D, model: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	for node in meshes:
		var mesh := node as MeshInstance3D
		var transform := mesh.transform
		var parent := mesh.get_parent()
		while parent != visual and parent is Node3D:
			transform = (parent as Node3D).transform * transform
			parent = parent.get_parent()
		var box: AABB = transform * mesh.mesh.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


static func _material(era: int, rim: bool) -> StandardMaterial3D:
	var key := "%d%s" % [era, rim]
	if not _materials.has(key):
		# Fruehzeit gestampfte Erde, dann Naturstein, ab Epoche 10 Beton
		var texture := "sand"
		var color: Color = [Color(0.60, 0.48, 0.34), Color(0.55, 0.52, 0.46), Color(0.50, 0.50, 0.50)][era]
		var material := StandardMaterial3D.new()
		var path := "res://assets/terrain/%s.png" % texture
		if ResourceLoader.exists(path):
			material.albedo_texture = load(path)
		material.albedo_color = color.darkened(0.35) if rim else color
		material.roughness = 1.0
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE * 0.2
		_materials[key] = material
	return _materials[key]
