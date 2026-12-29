extends RefCounted
# Ausgelagert aus world.gd (Version 0.1.5). Zugriff auf den Weltzustand ueber `w`.

var w: GameWorld

const ExplosionScript := preload("res://scripts/game/explosion_effect.gd")


func _init(world: GameWorld) -> void:
	w = world


func _is_nuclear_attacker(attacker: Dictionary) -> bool:
	return String(w._def_of(attacker).get("weapon", "")) == "AB"


func _add_camera_shake(strength: float, duration: float) -> void:
	w.shake_strength = maxf(w.shake_strength, strength)
	w.shake_duration = maxf(w.shake_duration, duration)
	w.shake_time = maxf(w.shake_time, duration)


func _spawn_effect(effect_kind: String, effect_position: Vector3, effect_scale: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_spawn_effect_local(effect_kind, effect_position, effect_scale)
	if w.multiplayer.multiplayer_peer != null:
		for recipient in w.world_clients:
			w._effect_rpc.rpc_id(int(recipient), effect_kind, effect_position, effect_scale)


func _spawn_effect_local(effect_kind: String, effect_position: Vector3, effect_scale: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if effect_kind != "nuke" and w._in_fog(effect_position):
		return
	if effect_kind in ["hit", "dust", "chips", "sparks"]:
		_puff(effect_kind, effect_position)
		return
	if w.active_effects >= 28 and effect_kind != "nuke":
		return
	if effect_kind == "splash":
		var spray := CPUParticles3D.new()
		spray.amount = 52
		spray.one_shot = true
		spray.explosiveness = 0.93
		spray.direction = Vector3.UP
		spray.spread = 32
		spray.initial_velocity_min = 6
		spray.initial_velocity_max = 13
		spray.gravity = Vector3.DOWN * 24
		var drop := SphereMesh.new()
		drop.radial_segments = 6
		drop.rings = 3
		drop.radius = 0.14
		drop.height = 0.43
		var foam := StandardMaterial3D.new()
		foam.albedo_color = Color(0.7, 0.94, 1)
		drop.material = foam
		spray.mesh = drop
		w.visual_root.add_child(spray)
		spray.position = effect_position
		w.active_effects += 1
		spray.finished.connect(spray.queue_free)
		spray.tree_exited.connect(func(): w.active_effects -= 1)
		return
	var effect = ExplosionScript.new()
	w.visual_root.add_child(effect)
	w.active_effects += 1
	effect.finished.connect(func(): w.active_effects = maxi(0, w.active_effects - 1))
	if effect_kind == "nuke":
		_add_camera_shake(1.8, 1.4)
	elif effect_kind == "building":
		_add_camera_shake(0.30, 0.40)
	effect.setup(effect_kind, effect_position, effect_scale)


func _nuclear_strike(strike_position: Vector3, owner: int, source_id: int) -> void:
	var point := Vector3(strike_position.x, w._terrain_height(strike_position.x, strike_position.z), strike_position.z)
	_spawn_effect("nuke", point, 1.0)
	_add_camera_shake(1.9, 1.5)
	var radius := 18.0
	var dead: Array = []
	for id in w.entities.keys():
		if int(id) == source_id:
			continue
		var entity: Dictionary = w.entities[id]
		if w._plane_off_field(entity):
			continue
		var center: Vector3 = w.combat_sys._combat_position(entity) if entity.get("role") == "air" else entity["pos"]
		var distance := center.distance_to(point)
		if distance > radius:
			continue
		var share := w.combat_sys._friendly_share(owner, entity, 1.0, true)
		if share <= 0.0:
			continue
		var amount := int((1500.0 * (1.0 - distance / radius) + 250.0) * share)
		entity["hp"] = int(entity.get("hp", 0)) - amount
		if int(entity["hp"]) <= 0 and not dead.has(id):
			dead.append(int(id))
	w._collect_dead(dead, false)
	for node_id in w.nodes.keys():
		if w.nodes[node_id]["pos"].distance_to(point) <= radius * 0.8:
			w.economy_sys._remove_node(int(node_id))
	if owner == w.local_id:
		w._show_message(Loc.t("msg_nuke"))


func _puff(kind: String, position: Vector3) -> void:
	"""Kleine Partikelwolke fuer Treffer und Bauarbeiten."""
	var particles := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * (0.16 if kind == "dust" else 0.09)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = {"hit": Color(0.65, 0.08, 0.05), "chips": Color(0.55, 0.36, 0.16), "sparks": Color(1.0, 0.8, 0.3)}.get(kind, Color(0.72, 0.62, 0.45))
	mesh.material = material
	particles.mesh = mesh
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.amount = 10 if kind == "hit" else 14
	particles.lifetime = 0.55
	particles.direction = Vector3.UP
	particles.spread = 70.0
	particles.initial_velocity_min = 1.2
	particles.initial_velocity_max = 3.0
	particles.gravity = Vector3(0.0, -8.0, 0.0)
	particles.position = position + Vector3.UP * (1.1 if kind == "hit" else 0.4)
	w.visual_root.add_child(particles)
	particles.emitting = true
	w.get_tree().create_timer(1.0).timeout.connect(particles.queue_free)


func _damage_trail(entry: Dictionary, damaged: bool) -> void:
	var smoke: CPUParticles3D = entry.get("smoke")
	if smoke == null and damaged:
		smoke = CPUParticles3D.new()
		smoke.local_coords = false
		smoke.amount = 32
		smoke.lifetime = 1.3
		smoke.gravity = Vector3.UP * 1.3
		smoke.scale_amount_min = 0.4
		smoke.scale_amount_max = 1.2
		var cloud := QuadMesh.new()
		var material := StandardMaterial3D.new()
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var texture := GradientTexture2D.new()
		texture.gradient = Gradient.new()
		texture.gradient.colors = PackedColorArray([Color.WHITE, Color.TRANSPARENT])
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		material.albedo_texture = texture
		material.vertex_color_use_as_albedo = true
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color(0.13, 0.12, 0.11, 0.86), Color(0.4, 0.4, 0.4, 0)])
		smoke.color_ramp = gradient
		cloud.material = material
		smoke.mesh = cloud
		entry["root"].add_child(smoke)
		entry["smoke"] = smoke
	if smoke != null:
		smoke.position = Vector3(0, float(entry.get("height", w.CRUISE_HEIGHT)) + float(entry.get("lift", 0.0)), -1.6)
		smoke.emitting = damaged


func _leave_corpse(id: int) -> bool:
	"""Gefallene bleiben kurz liegen und versinken dann im Boden."""
	var entry: Dictionary = w.entity_visuals.get(id, {})
	var figure: Node3D = entry.get("visual")
	if figure == null or not figure.has_method("die") or not figure.call("die"):
		return false
	var root: Node3D = entry["root"]
	for key in ["ring", "health_bg", "health_fg"]:
		var part: Node3D = entry.get(key)
		if part != null:
			part.visible = false
	w.entity_visuals.erase(id)
	# Nach dem Entfernen aus entity_visuals weckt die Kamera diesen Knoten nie wieder.
	# Auch ausserhalb des Bildes muss der Tween bis zur Freigabe laufen.
	root.process_mode = Node.PROCESS_MODE_INHERIT
	var tween := root.create_tween()
	tween.tween_interval(8.0)
	tween.tween_property(root, "position:y", root.position.y - 1.2, 2.5)
	tween.tween_callback(root.queue_free)
	return true


func _sink_ship(id: int) -> void:
	var entry: Dictionary = w.entity_visuals.get(id, {})
	if entry.is_empty() or DisplayServer.get_name() == "headless":
		return
	var root: Node3D = entry.root
	if not root.visible or not w.view_sys._near_camera(root.position):
		return
	w.entity_visuals.erase(id)
	entry.ring.hide()
	entry.health_root.hide()
	for child in root.get_children():
		if child.name in ["Wake", "SubMarker"]:
			child.hide()
	var sink := root.create_tween().set_parallel()
	sink.tween_property(root, "rotation:z", 1.15 if id % 2 else -1.15, 3.1)
	sink.tween_property(root, "rotation:x", 0.46, 3.5)
	sink.tween_property(root, "position:y", w.SEA_LEVEL - 16.0, 4.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sink.chain().tween_callback(root.queue_free)


func _vehicle_damage(entry: Dictionary, unit: Dictionary) -> void:
	var fraction := float(unit.hp) / maxf(1, unit.max_hp)
	var burning: bool = fraction < 0.23 and not unit.get("submerged", false)
	var damaged: bool = fraction < 0.5 and not unit.get("submerged", false)
	if not damaged and not entry.has("smoke"):
		return
	entry["height"] = 1.6 if unit.role == "naval" else 1.0
	_damage_trail(entry, damaged)
	if burning and not entry.has("fire"):
		var flame := (entry.smoke as CPUParticles3D).duplicate() as CPUParticles3D
		flame.lifetime = 0.55
		flame.initial_velocity_min = 1.5
		flame.initial_velocity_max = 3.5
		flame.direction = Vector3.UP
		flame.color_ramp = Gradient.new()
		flame.color_ramp.colors = PackedColorArray([Color(3, 2, 0.1), Color(2, 0.22, 0.01), Color(1, 0, 0, 0)])
		entry.root.add_child(flame)
		entry["fire"] = flame
	if entry.has("fire"):
		entry.fire.emitting = burning


func _falling_plane(id: int, entity: Dictionary) -> bool:
	var entry: Dictionary = w.entity_visuals.get(id, {})
	if entry.is_empty() or w._plane_off_field(entity) or DisplayServer.get_name() == "headless":
		return false
	var body: Node3D = entry["root"]
	if not body.visible or not w.view_sys._near_camera(body.position):
		return false
	var figure: Node3D = entry["visual"]
	if not figure.has_method("set_flight"):
		return false
	w.entity_visuals.erase(id)
	entry["ring"].hide()
	entry["health_root"].hide()
	_damage_trail(entry, true)
	var start := body.position
	var height := float(entry.get("height", w.CRUISE_HEIGHT)) + float(entry.get("lift", 0.0))
	var end := start + body.basis.z * height * 0.85
	end.y = maxf(w.SEA_LEVEL, w._terrain_height(end.x, end.z))
	var fall := body.create_tween()
	fall.tween_method(func(t: float):
		body.position = start.lerp(end, t)
		var altitude := height * (1.0 - t * t)
		figure.call("set_flight", altitude, t * 1.1, float(entry.get("bank", 0.0)) + t * 2.5)
		entry["smoke"].position.y = altitude
	, 0.0, 1.0, maxf(0.2, height * 0.095))
	fall.tween_callback(_spawn_effect_local.bind("unit", end, 1.0))
	fall.tween_callback(body.queue_free)
	return true


func _add_wake(visual: Node3D, length: float) -> void:
	var wake := CPUParticles3D.new()
	wake.name = "Wake"
	wake.emitting = false
	wake.local_coords = false
	wake.amount = 40
	wake.lifetime = 2.6
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * clampf(length * 0.12, 0.7, 2.6)
	quad.orientation = PlaneMesh.FACE_Y
	var foam := StandardMaterial3D.new()
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam.vertex_color_use_as_albedo = true
	foam.albedo_color = Color(1.0, 1.0, 1.0, 0.45)
	quad.material = foam
	wake.mesh = quad
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	wake.color_ramp = fade
	wake.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wake.emission_box_extents = Vector3(length * 0.08, 0.0, 0.3)
	wake.gravity = Vector3.ZERO
	wake.initial_velocity_min = 0.0
	wake.initial_velocity_max = 0.4
	wake.direction = Vector3(1, 0, 0)
	wake.spread = 180.0
	wake.flatness = 1.0
	wake.scale_amount_min = 0.7
	wake.scale_amount_max = 1.5
	wake.position = Vector3(0.0, 0.12, -length * 0.45)
	visual.add_child(wake)


func _add_sub_marker(visual: Node3D, length: float, color: Color) -> void:
	"""Umriss auf dem Wasser, damit ein getauchtes Boot zu finden ist."""
	var marker := MeshInstance3D.new()
	marker.name = "SubMarker"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	marker.mesh = torus
	marker.scale = Vector3(length * 0.17, 0.12, length * 0.56)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(color.r, color.g, color.b, 0.75)
	paint.no_depth_test = true
	marker.material_override = paint
	marker.position.y = 0.15
	marker.visible = false
	visual.add_child(marker)
