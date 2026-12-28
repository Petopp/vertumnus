extends Node3D

signal finished

var kind := "impact"
var effect_scale := 1.0
var effect_lifetime := 1.4


func setup(effect_kind: String, world_position: Vector3, scale_value: float = 1.0) -> void:
	kind = effect_kind
	effect_scale = scale_value
	position = world_position
	match kind:
		"nuke":
			effect_lifetime = 16.0
		"building":
			effect_lifetime = 4.0
		"unit":
			effect_lifetime = 2.4
		_:
			effect_lifetime = 1.5
	_build()
	if kind == "nuke":
		_play_nuke_sound()
	await get_tree().create_timer(effect_lifetime).timeout
	if is_inside_tree():
		finished.emit()
		queue_free()


func _build() -> void:
	match kind:
		"nuke":
			_build_nuke()
		"building":
			_build_building()
		"unit":
			_build_unit()
		_:
			_build_impact()


func _build_impact() -> void:
	_particles(14, 0.65, 4.0, 9.0, Vector3(0.0, -3.0, 0.0), 0.5, 1.3, "fire", 140.0)
	_particles(7, 1.6, 1.0, 3.0, Vector3(0.0, 0.6, 0.0), 0.8, 2.0, "smoke", 45.0)
	_particles(10, 0.8, 8.0, 16.0, Vector3(0.0, -12.0, 0.0), 0.04, 0.09, "spark", 70.0)
	_shockwave(2.0 * effect_scale, 0.45, Color(1.0, 0.55, 0.15, 0.8))
	_light(2.5 * effect_scale, 0.35)


func _build_unit() -> void:
	_particles(30, 0.9, 5.0, 13.0, Vector3(0.0, -4.0, 0.0), 0.8, 2.0, "fire", 170.0)
	_particles(18, 2.4, 1.4, 4.0, Vector3(0.0, 0.8, 0.0), 1.5, 3.5, "smoke", 55.0)
	_particles(18, 1.0, 9.0, 18.0, Vector3(0.0, -12.0, 0.0), 0.05, 0.12, "spark", 80.0)
	_particles(10, 1.8, 4.0, 10.0, Vector3(0.0, -14.0, 0.0), 0.12, 0.3, "debris", 60.0)
	_shockwave(3.5 * effect_scale, 0.55, Color(1.0, 0.55, 0.18, 0.85))
	_light(5.0 * effect_scale, 0.45)
	_scorch(2.2 * effect_scale)


func _build_building() -> void:
	_particles(55, 1.2, 6.0, 15.0, Vector3(0.0, -4.5, 0.0), 1.2, 3.0, "fire", 210.0)
	_particles(40, 3.5, 1.6, 5.0, Vector3(0.0, 1.0, 0.0), 2.5, 5.5, "smoke", 60.0)
	_particles(28, 1.2, 10.0, 22.0, Vector3(0.0, -13.0, 0.0), 0.06, 0.16, "spark", 90.0)
	_particles(26, 2.2, 5.0, 12.0, Vector3(0.0, -15.0, 0.0), 0.15, 0.45, "debris", 70.0)
	_particles(20, 3.0, 1.0, 3.0, Vector3(0.0, 0.2, 0.0), 3.0, 7.0, "dust", 60.0)
	_shockwave(6.0 * effect_scale, 0.8, Color(1.0, 0.50, 0.12, 0.9))
	_light(9.0 * effect_scale, 0.7)
	_flash(Color(1.0, 0.72, 0.35, 0.16), 0.35)
	_scorch(4.2 * effect_scale)


func _build_nuke() -> void:
	_particles(130, 2.0, 12.0, 30.0, Vector3(0.0, -4.0, 0.0), 1.2, 3.2, "fire", 350.0)
	_particles(90, 4.0, 4.0, 10.0, Vector3(0.0, 1.2, 0.0), 1.6, 4.2, "smoke", 90.0)
	_particles(70, 2.4, 18.0, 38.0, Vector3(0.0, -16.0, 0.0), 0.08, 0.22, "spark", 180.0)
	_particles(55, 4.0, 8.0, 20.0, Vector3(0.0, -18.0, 0.0), 0.2, 0.7, "debris", 120.0)
	_particles(50, 4.5, 1.5, 4.0, Vector3(0.0, 0.1, 0.0), 2.0, 5.0, "dust", 120.0)
	_shockwave(12.0, 1.0, Color(1.0, 0.76, 0.38, 0.42))
	_light(32.0, 1.4)
	_flash(Color(1.0, 0.98, 0.90, 0.70), 1.1)
	_scorch(13.0)
	_mushroom()


func _particles(amount: int, lifetime_value: float, velocity_min: float, velocity_max: float,
		gravity_vector: Vector3, size_min: float, size_max: float, material_kind: String,
		spread_degrees: float) -> void:
	var particles := CPUParticles3D.new()
	particles.amount = maxi(1, int(float(amount) * effect_scale))
	particles.lifetime = lifetime_value
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.randomness = 0.55
	particles.direction = Vector3.UP
	particles.spread = spread_degrees
	particles.gravity = gravity_vector
	particles.initial_velocity_min = velocity_min
	particles.initial_velocity_max = velocity_max
	particles.angular_velocity_min = -180.0
	particles.angular_velocity_max = 180.0
	particles.scale_amount_min = size_min
	particles.scale_amount_max = size_max
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.5 * effect_scale
	particles.visibility_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 80, 80))

	var mesh: Mesh
	var material := StandardMaterial3D.new()
	match material_kind:
		"smoke":
			var quad := QuadMesh.new()
			quad.size = Vector2(1.0, 1.0)
			mesh = quad
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.vertex_color_use_as_albedo = true
			material.albedo_texture = _soft_texture()
			material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			material.albedo_color = Color(0.35, 0.33, 0.30, 1.0)
			particles.color_ramp = _gradient(
				[Color(0.50, 0.49, 0.47, 0.80), Color(0.34, 0.33, 0.32, 0.50), Color(0.22, 0.21, 0.20, 0.0)],
				[0.0, 0.55, 1.0]
			)
		"spark":
			var box := BoxMesh.new()
			box.size = Vector3(0.12, 0.12, 0.12)
			mesh = box
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			material.vertex_color_use_as_albedo = true
			material.emission_enabled = true
			material.emission = Color(1.0, 0.72, 0.20)
			material.emission_energy_multiplier = 3.0
			particles.color_ramp = _gradient(
				[Color(1.0, 0.95, 0.55, 1.0), Color(1.0, 0.45, 0.08, 0.8), Color(1.0, 0.15, 0.02, 0.0)],
				[0.0, 0.55, 1.0]
			)
		"debris":
			var box := BoxMesh.new()
			box.size = Vector3(0.22, 0.22, 0.22)
			mesh = box
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_color = Color(0.16, 0.14, 0.12)
			particles.color_ramp = _gradient(
				[Color(0.30, 0.26, 0.22, 1.0), Color(0.12, 0.10, 0.08, 1.0), Color(0.08, 0.07, 0.06, 0.0)],
				[0.0, 0.7, 1.0]
			)
		"dust":
			var quad := QuadMesh.new()
			quad.size = Vector2(1.0, 1.0)
			mesh = quad
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.vertex_color_use_as_albedo = true
			material.albedo_texture = _soft_texture()
			material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			material.albedo_color = Color(0.48, 0.42, 0.33, 1.0)
			particles.color_ramp = _gradient(
				[Color(0.65, 0.57, 0.45, 0.55), Color(0.40, 0.36, 0.30, 0.30), Color(0.28, 0.26, 0.23, 0.0)],
				[0.0, 0.6, 1.0]
			)
		_:
			var quad := QuadMesh.new()
			quad.size = Vector2(1.0, 1.0)
			mesh = quad
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			material.vertex_color_use_as_albedo = true
			material.albedo_texture = _soft_texture()
			material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			material.emission_enabled = true
			material.emission = Color(1.0, 0.42, 0.08)
			material.emission_energy_multiplier = 3.2
			particles.color_ramp = _gradient(
				[Color(1.0, 0.92, 0.55, 1.0), Color(1.0, 0.40, 0.06, 0.85), Color(0.75, 0.10, 0.02, 0.0)],
				[0.0, 0.55, 1.0]
			)
	mesh.material = material
	particles.mesh = mesh
	add_child(particles)
	particles.restart()


static var _soft_texture_cache: Texture2D = null


func _soft_texture() -> Texture2D:
	if _soft_texture_cache != null:
		return _soft_texture_cache
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.65),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	_soft_texture_cache = texture
	return texture


func _gradient(colors: Array, offsets: Array) -> Gradient:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray(colors)
	gradient.offsets = PackedFloat32Array(offsets)
	return gradient


func _shockwave(radius: float, duration: float, color: Color) -> void:
	var mesh_instance := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	torus.rings = 4
	torus.ring_segments = 48
	mesh_instance.mesh = torus
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = color
	mesh_instance.material_override = material
	mesh_instance.position.y = 0.18
	mesh_instance.scale = Vector3(0.15, 1.0, 0.15)
	add_child(mesh_instance)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(mesh_instance, "scale", Vector3(radius, 1.0, radius), duration)
	tween.tween_property(material, "albedo_color", Color(color.r, color.g, color.b, 0.0), duration)


func _light(energy: float, duration: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.24)
	light.light_energy = energy
	light.omni_range = maxf(6.0, energy * 2.2)
	light.position.y = 2.0
	add_child(light)
	var tween := create_tween()
	tween.tween_property(light, "light_energy", 0.0, duration)


func _flash(color: Color, duration: float) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	var tween := create_tween()
	tween.tween_property(rect, "color", Color(color.r, color.g, color.b, 0.0), duration)


func _scorch(radius: float) -> void:
	var disk := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 0.02
	disk.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.045, 0.035, 0.025, 0.78)
	disk.material_override = material
	disk.position.y = 0.035
	disk.scale = Vector3(radius, 1.0, radius)
	add_child(disk)


func _mushroom() -> void:
	var texture := _soft_texture()

	for index in range(14):
		var sprite := Sprite3D.new()
		sprite.texture = texture
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.pixel_size = 0.025
		sprite.modulate = Color(0.36, 0.35, 0.34, 0.62)
		var angle := TAU * float(index) / 14.0
		var radius := randf_range(1.8, 4.8)
		var start := Vector3(cos(angle) * radius, randf_range(5.0, 8.0), sin(angle) * radius)
		sprite.position = start
		sprite.scale = Vector3.ONE * randf_range(1.8, 3.2)
		add_child(sprite)
		var tween := create_tween()
		tween.set_parallel(true)
		var end_position := start + Vector3(cos(angle) * randf_range(4.0, 8.0), randf_range(6.0, 11.0), sin(angle) * randf_range(4.0, 8.0))
		tween.tween_property(sprite, "position", end_position, randf_range(2.5, 3.8))
		tween.tween_property(sprite, "scale", Vector3.ONE * randf_range(2.5, 4.5), randf_range(2.5, 3.8))
		tween.tween_property(sprite, "modulate", Color(0.52, 0.47, 0.41, 0.0), randf_range(5.0, 7.5)).set_delay(2.5)

	for index in range(7):
		var sprite := Sprite3D.new()
		sprite.texture = texture
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.pixel_size = 0.025
		sprite.modulate = Color(0.34, 0.33, 0.32, 0.55)
		sprite.position = Vector3(randf_range(-1.5, 1.5), randf_range(0.8, 6.0), randf_range(-1.5, 1.5))
		sprite.scale = Vector3.ONE * randf_range(1.0, 2.0)
		add_child(sprite)
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(sprite, "position", sprite.position + Vector3(randf_range(-2.0, 2.0), randf_range(8.0, 12.0), randf_range(-2.0, 2.0)), randf_range(2.0, 3.2))
		tween.tween_property(sprite, "scale", Vector3.ONE * randf_range(2.0, 3.5), randf_range(2.0, 3.2))
		tween.tween_property(sprite, "modulate", Color(0.50, 0.45, 0.39, 0.0), randf_range(4.5, 6.5)).set_delay(2.0)

	var core := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	core.mesh = quad
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_texture = texture
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.emission_enabled = true
	material.emission = Color(1.0, 0.42, 0.07)
	material.emission_energy_multiplier = 4.0
	material.albedo_color = Color(1.0, 0.55, 0.12, 0.9)
	core.material_override = material
	core.position = Vector3(0.0, 3.0, 0.0)
	core.scale = Vector3.ONE * 0.6
	add_child(core)
	var core_tween := create_tween()
	core_tween.set_parallel(true)
	core_tween.tween_property(core, "position", Vector3(0.0, 8.0, 0.0), 2.2)
	core_tween.tween_property(core, "scale", Vector3.ONE * 4.5, 2.2)
	core_tween.tween_property(material, "albedo_color", Color(1.0, 0.45, 0.10, 0.0), 3.0)


func _play_nuke_sound() -> void:
	AudioManager.play_3d("nuke", position, 6.0)
