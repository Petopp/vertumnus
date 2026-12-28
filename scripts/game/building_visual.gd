extends Node3D

var building_group: Node3D
var scaffold_group: Node3D
var def: Dictionary = {}
var owner_color := Color.WHITE
var palette: Dictionary = {}
var progress := 1.0
var wall_texture: Texture2D = null


func setup(type_id: String, definition: Dictionary, color: Color, colors: Dictionary) -> void:
	def = definition
	owner_color = color
	palette = colors
	building_group = Node3D.new()
	building_group.name = "Building"
	add_child(building_group)
	scaffold_group = Node3D.new()
	scaffold_group.name = "Scaffolding"
	add_child(scaffold_group)
	_build(type_id)
	_build_scaffolding()
	set_progress(1.0)


func _color(key: String, fallback: Color) -> Color:
	if palette.has(key):
		return Color.html(String(palette[key]))
	return fallback


func _material(color: Color, metallic: float = 0.0, emission: Color = Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.85
	if emission.a > 0.0:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 1.8
	if color.a < 0.99:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _box(size: Vector3, material: Material, position: Vector3, rotation: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, material, position, rotation, parent)


func _cylinder(top: float, bottom: float, height: float, material: Material, position: Vector3, rotation: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return _add(mesh, material, position, rotation, parent)


func _sphere(radius: float, material: Material, position: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return _add(mesh, material, position, Vector3.ZERO, parent)


func _prism(size: Vector3, material: Material, position: Vector3, rotation: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mesh := PrismMesh.new()
	mesh.size = size
	return _add(mesh, material, position, rotation, parent)


func _add(mesh: Mesh, material: Material, position: Vector3, rotation: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation_degrees = rotation
	if parent == null:
		building_group.add_child(instance)
	else:
		parent.add_child(instance)
	return instance


func _build(type_id: String) -> void:
	var size: Array = def.get("size", [4.0, 3.0, 4.0])
	var sx := float(size[0])
	var sy := float(size[1])
	var sz := float(size[2])
	var wall_color := _color("wall", Color(0.55, 0.50, 0.42))
	var roof_color := _color("roof", Color(0.35, 0.30, 0.26))
	var accent_color := _color("accent", Color(0.62, 0.55, 0.42))
	var stone := _material(wall_color)
	var roof := _material(roof_color)
	var accent := _material(accent_color)
	var trim := _material(owner_color.darkened(0.15), 0.2)
	var wood := _material(Color(0.34, 0.22, 0.12))
	var dark := _material(Color(0.12, 0.12, 0.12))
	var glass := _material(Color(0.95, 0.78, 0.35), 0.1, Color(0.9, 0.6, 0.15))

	_box(Vector3(sx * 1.06, 0.30, sz * 1.06), dark, Vector3(0.0, 0.15, 0.0))
	if type_id in ["wall"]:
		_box(Vector3(sx, sy * 0.68, sz * 0.5), stone, Vector3(0.0, sy * 0.34, 0.0))
		for index in range(4):
			var x := -sx * 0.36 + index * sx * 0.24
			_box(Vector3(sx * 0.14, sy * 0.28, sz * 0.55), stone, Vector3(x, sy * 0.68, 0.0))
		return
	if type_id in ["gate"]:
		_box(Vector3(sx * 0.28, sy * 0.85, sz * 0.8), stone, Vector3(-sx * 0.34, sy * 0.42, 0.0))
		_box(Vector3(sx * 0.28, sy * 0.85, sz * 0.8), stone, Vector3(sx * 0.34, sy * 0.42, 0.0))
		_box(Vector3(sx * 0.55, sy * 0.35, sz * 0.6), stone, Vector3(0.0, sy * 0.82, 0.0))
		_box(Vector3(sx * 0.60, sy * 0.16, sz * 0.6), roof, Vector3(0.0, sy * 0.98, 0.0))
		return
	if type_id in ["tower", "aa_gun", "space_turret", "laser_defense"]:
		_cylinder(sx * 0.36, sx * 0.44, sy * 0.82, stone, Vector3(0.0, sy * 0.41, 0.0))
		_cylinder(sx * 0.44, sx * 0.44, 0.18, accent, Vector3(0.0, sy * 0.84, 0.0))
		_cylinder(0.03, sx * 0.48, sy * 0.36, roof, Vector3(0.0, sy * 1.02, 0.0))
		if type_id == "aa_gun":
			for angle in [-25.0, 25.0]:
				_cylinder(0.07, 0.07, 1.15, dark, Vector3(0.0, sy * 0.92, 0.2), Vector3(90, 0, angle))
		elif type_id in ["space_turret", "laser_defense"]:
			_sphere(sx * 0.22, _material(Color(0.2, 0.8, 1.0), 0.7, Color(0.1, 0.6, 1.0)), Vector3(0.0, sy * 1.02, 0.0))
		return

	_box(Vector3(sx, sy * 0.62, sz), stone, Vector3(0.0, sy * 0.31, 0.0))
	_box(Vector3(sx * 1.02, 0.12, sz * 1.02), trim, Vector3(0.0, sy * 0.62, 0.0))
	_prism(Vector3(sx * 1.16, sy * 0.38, sz * 1.16), roof, Vector3(0.0, sy * 0.80, 0.0))
	_box(Vector3(sx * 0.24, sy * 0.34, 0.10), wood, Vector3(0.0, sy * 0.22, sz * 0.5 + 0.04))
	_box(Vector3(sx * 0.10, sy * 0.14, 0.06), glass, Vector3(-sx * 0.32, sy * 0.40, sz * 0.5 + 0.03))
	_box(Vector3(sx * 0.10, sy * 0.14, 0.06), glass, Vector3(sx * 0.32, sy * 0.40, sz * 0.5 + 0.03))
	_box(Vector3(sx * 0.10, sy * 0.14, 0.06), glass, Vector3(-sx * 0.5 - 0.03, sy * 0.40, 0.0), Vector3(0, 90, 0))
	_box(Vector3(sx * 0.10, sy * 0.14, 0.06), glass, Vector3(sx * 0.5 + 0.03, sy * 0.40, 0.0), Vector3(0, 90, 0))
	_cylinder(0.035, 0.035, 1.05, wood, Vector3(sx * 0.38, sy * 1.02, 0.0))
	_box(Vector3(0.58, 0.34, 0.04), _material(owner_color), Vector3(sx * 0.38 + 0.29, sy * 1.42, 0.0))

	for level in [0.22, 0.48]:
		_box(Vector3(sx * 1.02, 0.06, 0.06), wood, Vector3(0.0, sy * level, sz * 0.5 + 0.03))
		_box(Vector3(sx * 1.02, 0.06, 0.06), wood, Vector3(0.0, sy * level, -sz * 0.5 - 0.03))
		_box(Vector3(0.06, 0.06, sz * 1.02), wood, Vector3(-sx * 0.5 - 0.03, sy * level, 0.0))
		_box(Vector3(0.06, 0.06, sz * 1.02), wood, Vector3(sx * 0.5 + 0.03, sy * level, 0.0))
	for sx_sign in [-1.0, 1.0]:
		for sz_sign in [-1.0, 1.0]:
			_box(Vector3(0.10, sy * 0.62, 0.10), wood, Vector3(sx_sign * sx * 0.48, sy * 0.31, sz_sign * sz * 0.48))
	_box(Vector3(sx * 1.18, 0.08, 0.12), accent, Vector3(0.0, sy * 0.995, 0.0))
	_box(Vector3(sx * 0.32, 0.08, 0.35), stone, Vector3(0.0, 0.04, sz * 0.5 + 0.18))
	_box(Vector3(sx * 0.24, 0.08, 0.20), stone, Vector3(0.0, 0.12, sz * 0.5 + 0.12))
	if type_id in ["house", "barracks", "factory"]:
		_box(Vector3(0.25, 0.45, 0.25), stone, Vector3(sx * 0.25, sy * 0.98, -sz * 0.2))
	if type_id == "settlement":
		for index in range(12):
			var angle: float = TAU * float(index) / 12.0
			_cylinder(0.055, 0.055, 0.75, wood, Vector3(cos(angle) * sx * 0.72, 0.38, sin(angle) * sz * 0.72))
	if type_id in ["town_center", "capitol"]:
		_box(Vector3(0.05, 0.55, 0.32), trim, Vector3(-sx * 0.42, sy * 0.84, sz * 0.42))
		_box(Vector3(0.05, 0.55, 0.32), trim, Vector3(sx * 0.42, sy * 0.84, -sz * 0.42))

	if type_id in ["town_center", "capitol", "settlement", "fortress"]:
		for sx_sign in [-1.0, 1.0]:
			for sz_sign in [-1.0, 1.0]:
				var px: float = sx_sign * sx * 0.42
				var pz: float = sz_sign * sz * 0.42
				_cylinder(sx * 0.16, sx * 0.20, sy * 0.74, stone, Vector3(px, sy * 0.37, pz))
				_cylinder(0.02, sx * 0.24, sy * 0.28, roof, Vector3(px, sy * 0.88, pz))
		_box(Vector3(sx * 0.55, sy * 0.30, sz * 0.55), accent, Vector3(0.0, sy * 0.76, 0.0))
	if type_id in ["temple"]:
		for index in range(4):
			var px := -sx * 0.34 + index * sx * 0.22
			_cylinder(sx * 0.07, sx * 0.09, sy * 0.72, stone, Vector3(px, sy * 0.36, sz * 0.46))
			_cylinder(sx * 0.07, sx * 0.09, sy * 0.72, stone, Vector3(px, sy * 0.36, -sz * 0.46))
		_prism(Vector3(sx * 1.20, sy * 0.34, sz * 1.20), roof, Vector3(0.0, sy * 0.88, 0.0))
	if type_id in ["university", "barracks", "stable"]:
		_box(Vector3(sx * 0.35, sy * 0.56, sz * 1.05), stone, Vector3(-sx * 0.55, sy * 0.28, 0.0))
		_box(Vector3(sx * 0.35, sy * 0.56, sz * 1.05), stone, Vector3(sx * 0.55, sy * 0.28, 0.0))
		_prism(Vector3(sx * 0.40, sy * 0.28, sz * 1.08), roof, Vector3(-sx * 0.55, sy * 0.70, 0.0))
		_prism(Vector3(sx * 0.40, sy * 0.28, sz * 1.08), roof, Vector3(sx * 0.55, sy * 0.70, 0.0))
	if type_id in ["farm"]:
		_box(Vector3(sx * 0.7, sy * 0.6, sz * 0.7), stone, Vector3(-sx * 0.25, sy * 0.30, 0.0))
		for index in range(5):
			_box(Vector3(sx * 0.6, 0.08, 0.16), _material(Color(0.30, 0.55, 0.18)), Vector3(sx * 0.25, 0.08, -sz * 0.4 + index * sz * 0.18))
	if type_id in ["dock", "naval_yard"]:
		_box(Vector3(sx * 1.2, 0.25, sz * 1.2), wood, Vector3(0.0, 0.15, 0.0))
		for sx_sign in [-1.0, 1.0]:
			_cylinder(0.10, 0.10, 1.2, wood, Vector3(sx_sign * sx * 0.5, 0.6, -sz * 0.45))
		_box(Vector3(sx * 0.5, sy * 0.3, sz * 0.5), stone, Vector3(0.0, sy * 0.30, 0.0))
		_cylinder(0.08, 0.08, 1.8, wood, Vector3(sx * 0.4, 1.0, 0.0))
		_box(Vector3(1.1, 0.10, 0.10), wood, Vector3(sx * 0.1, 1.8, 0.0))
	if type_id in ["factory", "cyber_factory", "space_dock"]:
		var glow := _material(Color(0.18, 0.65, 0.85), 0.7, Color(0.1, 0.5, 0.9))
		_box(Vector3(sx * 1.1, sy * 0.7, sz * 1.1), _material(Color(0.30, 0.34, 0.38), 0.4), Vector3(0.0, sy * 0.35, 0.0))
		for index in range(3):
			_cylinder(0.16, 0.20, sy * 0.6, glow, Vector3(-sx * 0.32 + index * sx * 0.32, sy * 0.90, -sz * 0.2))
		if type_id != "factory":
			_sphere(sx * 0.25, glow, Vector3(0.0, sy * 0.78, sz * 0.35))


func _build_scaffolding() -> void:
	var size: Array = def.get("size", [4.0, 3.0, 4.0])
	var sx := float(size[0])
	var sy := float(size[1])
	var sz := float(size[2])
	var wood := _material(Color(0.38, 0.26, 0.14))
	for sx_sign in [-1.0, 1.0]:
		for sz_sign in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.055
			mesh.bottom_radius = 0.07
			mesh.height = sy * 1.02
			post.mesh = mesh
			post.material_override = wood
			post.position = Vector3(sx_sign * sx * 0.55, sy * 0.51, sz_sign * sz * 0.55)
			scaffold_group.add_child(post)
	for level in [0.35, 0.70]:
		var beam := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(sx * 1.12, 0.08, 0.08)
		beam.mesh = mesh
		beam.material_override = wood
		beam.position = Vector3(0.0, sy * level, -sz * 0.55)
		scaffold_group.add_child(beam)
		var beam2 := MeshInstance3D.new()
		beam2.mesh = mesh
		beam2.material_override = wood
		beam2.position = Vector3(0.0, sy * level, sz * 0.55)
		scaffold_group.add_child(beam2)


func set_progress(value: float) -> void:
	progress = value
	if building_group != null:
		building_group.scale = Vector3(1.0, maxf(0.15, value), 1.0)
	if scaffold_group != null:
		scaffold_group.visible = value < 0.999
