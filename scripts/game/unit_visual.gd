extends Node3D

var role := "infantry"
var weapon := ""
var owner_color := Color.WHITE
var is_citizen := false
var parts: Dictionary = {}
var base_body_y := 1.02
var base_head_y := 1.58
var anim_time := 0.0
var base_y := 0.0


func setup(type_id: String, def: Dictionary, color: Color) -> void:
	role = String(def.get("role", "infantry"))
	weapon = String(def.get("weapon", ""))
	owner_color = color
	is_citizen = role == "citizen"
	base_y = position.y
	match role:
		"cavalry":
			_build_cavalry()
		"siege", "armor":
			_build_vehicle()
		"air":
			_build_air()
		"naval":
			_build_naval()
		"cyber":
			_build_cyber()
		_:
			_build_humanoid(role == "support")


func _material(color: Color, metallic: float = 0.0, emission: Color = Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.82
	if emission.a > 0.0:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 1.8
	if color.a < 0.99:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _mesh(mesh: Mesh, material: Material, position: Vector3, rotation: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation_degrees = rotation
	instance.scale = scale
	if parent == null:
		add_child(instance)
	else:
		parent.add_child(instance)
	return instance


func _pivot(position: Vector3, parent: Node3D = null) -> Node3D:
	var node := Node3D.new()
	node.position = position
	if parent == null:
		add_child(node)
	else:
		parent.add_child(node)
	return node


func _build_humanoid(robust: bool) -> void:
	var skin := Color(0.86, 0.68, 0.52)
	var tunic := owner_color.darkened(0.18)
	var leather := Color(0.28, 0.19, 0.11)
	var metal := Color(0.70, 0.72, 0.76)
	var robe := Color(0.70, 0.66, 0.58) if robust else tunic

	var body_radius := 0.31 if robust else 0.27
	var body_height := 1.02 if robust else 0.88
	var body := _mesh(
		_make_capsule(body_radius, body_height),
		_material(robe),
		Vector3(0.0, 1.02, 0.0)
	)
	base_body_y = 1.02
	var head := _mesh(_make_sphere(0.17), _material(skin), Vector3(0.0, 1.58, 0.0))
	base_head_y = 1.58
	if role not in ["citizen", "support"]:
		_mesh(_make_sphere(0.185), _material(metal, 0.7), Vector3(0.0, 1.61, 0.0), Vector3.ZERO, Vector3(1.0, 0.65, 1.0))
	if robust:
		_mesh(_make_cylinder(0.025, 1.75), _material(Color(0.45, 0.30, 0.14)), Vector3(0.42, 1.05, 0.12))

	var arm_l := _pivot(Vector3(-0.34, 1.33, 0.0))
	_mesh(_make_capsule(0.065, 0.55), _material(skin), Vector3(0.0, -0.27, 0.0), Vector3.ZERO, Vector3.ONE, arm_l)
	var arm_r := _pivot(Vector3(0.34, 1.33, 0.0))
	_mesh(_make_capsule(0.065, 0.55), _material(skin), Vector3(0.0, -0.27, 0.0), Vector3.ZERO, Vector3.ONE, arm_r)

	var leg_l := _pivot(Vector3(-0.13, 0.58, 0.0))
	_mesh(_make_capsule(0.08, 0.58), _material(leather), Vector3(0.0, -0.29, 0.0), Vector3.ZERO, Vector3.ONE, leg_l)
	var leg_r := _pivot(Vector3(0.13, 0.58, 0.0))
	_mesh(_make_capsule(0.08, 0.58), _material(leather), Vector3(0.0, -0.29, 0.0), Vector3.ZERO, Vector3.ONE, leg_r)

	var tool := Node3D.new()
	tool.position = Vector3(0.0, -0.52, 0.06)
	arm_r.add_child(tool)
	_build_tool(tool)

	var carry := _mesh(
		_make_box(0.34, 0.30, 0.34),
		_material(Color(0.55, 0.40, 0.20)),
		Vector3(0.30, 1.02, 0.30)
	)
	carry.visible = false

	parts = {
		"body": body,
		"head": head,
		"arm_l": arm_l,
		"arm_r": arm_r,
		"leg_l": leg_l,
		"leg_r": leg_r,
		"tool": tool,
		"carry": carry,
	}


func _build_tool(parent: Node3D) -> void:
	var wood := _material(Color(0.42, 0.28, 0.14))
	var metal := _material(Color(0.72, 0.74, 0.78), 0.7)
	if is_citizen:
		var handle := _mesh(_make_cylinder(0.028, 0.62), wood, Vector3(0.0, -0.28, 0.0), Vector3.ZERO, Vector3.ONE, parent)
		handle.rotation_degrees = Vector3(0, 0, 0)
		_mesh(_make_box(0.06, 0.22, 0.10), metal, Vector3(0.0, -0.58, 0.0), Vector3(0, 0, 20), Vector3.ONE, parent)
	elif role == "support":
		_mesh(_make_cylinder(0.025, 1.55), wood, Vector3(0.0, -0.50, 0.0), Vector3.ZERO, Vector3.ONE, parent)
		_mesh(_make_sphere(0.12), _material(Color(0.95, 0.82, 0.30), 0.5, Color(0.6, 0.4, 0.1)), Vector3(0.0, -1.25, 0.0), Vector3.ZERO, Vector3.ONE, parent)
	elif weapon.to_upper() in ["ARROW", "BOW", "GUN", "LASER"]:
		_mesh(_make_box(0.05, 0.72, 0.06), metal, Vector3(0.0, -0.26, 0.0), Vector3(0, 0, 90), Vector3.ONE, parent)
		_mesh(_make_cylinder(0.012, 0.62), _material(Color(0.92, 0.90, 0.82)), Vector3(0.0, -0.26, 0.02), Vector3(0, 0, 90), Vector3.ONE, parent)
	else:
		_mesh(_make_box(0.055, 0.68, 0.055), metal, Vector3(0.0, -0.30, 0.0), Vector3.ZERO, Vector3.ONE, parent)


func _build_cavalry() -> void:
	var hide := _material(Color(0.43, 0.26, 0.14))
	var dark := _material(Color(0.22, 0.14, 0.08))
	var horse := _mesh(_make_box(0.62, 0.62, 1.52), hide, Vector3(0.0, 0.92, 0.0))
	_mesh(_make_box(0.42, 0.52, 0.55), hide, Vector3(0.0, 1.15, 0.82))
	_mesh(_make_box(0.30, 0.60, 0.28), hide, Vector3(0.0, 1.48, 0.98), Vector3(-15, 0, 0))
	var legs: Array = []
	for sx in [-0.22, 0.22]:
		for sz in [-0.52, 0.52]:
			var pivot := _pivot(Vector3(sx, 0.62, sz))
			_mesh(_make_capsule(0.09, 0.62), dark, Vector3(0.0, -0.31, 0.0), Vector3.ZERO, Vector3.ONE, pivot)
			legs.append(pivot)
	var rider := Node3D.new()
	rider.position = Vector3(0.0, 1.15, -0.08)
	add_child(rider)
	_build_rider(rider)
	parts = {"horse": horse, "horse_legs": legs, "rider": rider}


func _build_rider(parent: Node3D) -> void:
	var skin := _material(Color(0.86, 0.68, 0.52))
	var tunic := _material(owner_color.darkened(0.18))
	_mesh(_make_capsule(0.24, 0.78), tunic, Vector3(0.0, 0.50, 0.0), Vector3.ZERO, Vector3.ONE, parent)
	_mesh(_make_sphere(0.15), skin, Vector3(0.0, 1.02, 0.0), Vector3.ZERO, Vector3.ONE, parent)
	var arm_r := _pivot(Vector3(0.30, 0.80, 0.0), parent)
	_mesh(_make_capsule(0.06, 0.50), skin, Vector3(0.0, -0.25, 0.0), Vector3.ZERO, Vector3.ONE, arm_r)
	parts["arm_r"] = arm_r
	parts["body"] = parent.get_child(0)
	parts["head"] = parent.get_child(1)


func _build_vehicle() -> void:
	var metal := _material(Color(0.40, 0.44, 0.38), 0.6)
	var dark := _material(Color(0.18, 0.18, 0.16))
	var track := _material(Color(0.10, 0.10, 0.10))
	var body := _mesh(_make_box(2.25, 0.72, 1.35), metal, Vector3(0.0, 0.62, 0.0))
	_mesh(_make_box(1.25, 0.52, 0.95), metal, Vector3(0.0, 1.12, -0.04))
	_mesh(_make_cylinder(0.11, 1.45), dark, Vector3(0.0, 1.18, 0.55), Vector3(90, 0, 0))
	var wheels: Array = []
	for sx in [-0.86, 0.86]:
		for sz in [-0.44, 0.44]:
			var wheel := _mesh(_make_cylinder(0.33, 0.16), track, Vector3(sx, 0.34, sz), Vector3(0, 0, 90))
			wheels.append(wheel)
	parts = {"body": body, "wheels": wheels, "barrel": get_child(2)}


func _build_air() -> void:
	var metal := _material(owner_color.darkened(0.25), 0.5)
	var dark := _material(Color(0.16, 0.18, 0.20))
	var glass := _material(Color(0.20, 0.45, 0.60, 0.8), 0.3)
	_mesh(_make_box(0.62, 0.46, 2.10), metal, Vector3(0.0, 2.10, 0.0))
	_mesh(_make_box(2.75, 0.10, 0.62), metal, Vector3(0.0, 2.10, 0.05))
	_mesh(_make_box(0.95, 0.10, 0.35), metal, Vector3(0.0, 2.10, -1.0))
	_mesh(_make_sphere(0.18), glass, Vector3(0.0, 2.16, 0.68))
	var rotor := _mesh(_make_box(0.10, 0.10, 0.78), dark, Vector3(0.0, 2.16, 1.02))
	parts = {"rotor": rotor, "base_y": 2.10}


func _build_naval() -> void:
	var hull := _material(owner_color.darkened(0.30))
	var wood := _material(Color(0.34, 0.24, 0.14))
	var metal := _material(Color(0.45, 0.48, 0.50), 0.4)
	_mesh(_make_box(1.05, 0.55, 3.10), hull, Vector3(0.0, 0.45, 0.0))
	_mesh(_make_box(0.85, 0.18, 2.70), wood, Vector3(0.0, 0.76, 0.0))
	_mesh(_make_cylinder(0.045, 1.55), wood, Vector3(0.0, 1.48, 0.10))
	_mesh(_make_box(0.75, 0.10, 0.55), metal, Vector3(0.0, 1.35, 0.20))
	parts = {}


func _build_cyber() -> void:
	var glow := Color(0.20, 0.75, 0.95)
	var core := _mesh(
		_make_capsule(0.42, 1.30),
		_material(Color(0.25, 0.30, 0.38, 0.9), 0.8, glow),
		Vector3(0.0, 1.35, 0.0)
	)
	var ring := _mesh(
		_make_torus(0.62, 0.08),
		_material(Color(0.2, 0.8, 1.0, 0.7), 0.6, glow),
		Vector3(0.0, 1.35, 0.0),
		Vector3(90, 0, 0)
	)
	parts = {"body": core, "ring": ring}


func _make_capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return mesh


func _make_sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


func _make_box(x: float, y: float, z: float) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(x, y, z)
	return mesh


func _make_cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return mesh


func _make_torus(inner: float, outer: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	return mesh


func animate(delta: float, state: String, moving: bool, gather_type: String) -> void:
	anim_time += delta
	var t := anim_time
	if role in ["siege", "armor"]:
		if moving:
			var wheels: Array = parts.get("wheels", [])
			for wheel in wheels:
				wheel.rotation_degrees.x += delta * 180.0
		var barrel: Node3D = parts.get("barrel")
		if barrel != null and state == "attack":
			barrel.position.z = 0.55 + sin(t * 18.0) * 0.06
		return
	if role == "air":
		position.y = base_y + sin(t * 2.2) * 0.16
		var rotor: Node3D = parts.get("rotor")
		if rotor != null:
			rotor.rotation.y += delta * 30.0
		return
	if role == "naval":
		rotation.z = sin(t * 1.4) * 0.02
		return
	if role == "cyber":
		position.y = base_y + sin(t * 2.0) * 0.14
		var ring: Node3D = parts.get("ring")
		if ring != null:
			ring.rotation.y += delta * 1.6
		return
	if role == "cavalry":
		var horse_legs: Array = parts.get("horse_legs", [])
		if moving:
			var s := sin(t * 9.0)
			for index in range(horse_legs.size()):
				horse_legs[index].rotation.x = s * 0.55 * (1.0 if index % 2 == 0 else -1.0)
		var rider_arm: Node3D = parts.get("arm_r")
		if rider_arm != null:
			if state == "attack":
				rider_arm.rotation.x = -1.2 + sin(t * 10.0) * 1.0
			else:
				rider_arm.rotation.x = 0.0
		return

	var arm_l: Node3D = parts.get("arm_l")
	var arm_r: Node3D = parts.get("arm_r")
	var leg_l: Node3D = parts.get("leg_l")
	var leg_r: Node3D = parts.get("leg_r")
	var body: Node3D = parts.get("body")
	var head: Node3D = parts.get("head")
	var tool: Node3D = parts.get("tool")
	var carry: Node3D = parts.get("carry")
	var bob := 0.0
	if arm_r != null and arm_l != null:
		if state == "gather" or state == "build":
			var speed := 7.5 if state == "build" else 6.0
			arm_r.rotation.x = -1.1 + sin(t * speed) * 0.9
			arm_l.rotation.x = -0.2 + sin(t * speed + PI) * 0.3
			bob = absf(sin(t * speed)) * 0.03
		elif state == "attack":
			arm_r.rotation.x = -1.4 + sin(t * 10.0) * 1.0
			arm_l.rotation.x = -0.15
			bob = absf(sin(t * 10.0)) * 0.02
		elif moving:
			var s := sin(t * 8.0)
			arm_l.rotation.x = -s * 0.45
			arm_r.rotation.x = s * 0.45
			bob = absf(s) * 0.04
		else:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.0, minf(1.0, delta * 8.0))
			arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.0, minf(1.0, delta * 8.0))
	if leg_l != null and leg_r != null:
		if moving:
			var s2 := sin(t * 8.0)
			leg_l.rotation.x = s2 * 0.6
			leg_r.rotation.x = -s2 * 0.6
		else:
			leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, minf(1.0, delta * 8.0))
			leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, minf(1.0, delta * 8.0))
	if body != null:
		body.position.y = base_body_y + bob
	if head != null:
		head.position.y = base_head_y + bob
	if tool != null:
		tool.visible = (not is_citizen and role != "support") or state in ["gather", "build", "attack"]
	if carry != null:
		carry.visible = state == "to_drop"
