extends RefCounted
# Ausgelagert aus world.gd (Version 0.1.5). Zugriff auf den Weltzustand ueber `w`.

var w: GameWorld


func _init(world: GameWorld) -> void:
	w = world


func _update_prop_visibility() -> void:
	"""Alles neu einordnen: beim Start und wenn der Nebel an- oder ausgeschaltet wird."""
	if w.fog == null:
		return
	w.fog_hidden.clear()
	w.fog.newly.clear()
	for prop in w.scenery_props:
		_fog_register(prop)
	for id in w.node_visuals.keys():
		_fog_register(w.node_visuals[id]["root"])


func _fog_register(root: Node3D) -> void:
	# Unerforschtes verbirgt auch Baeume, Felsen und Rohstoffe.
	if w.fog == null or not is_instance_valid(root):
		return
	# Schilder des Geologen bleiben immer sichtbar
	var seen: bool = not w.fog_enabled or root.has_meta("sign") or w.fog.is_explored(root.position)
	root.visible = seen
	if not seen:
		var cell: int = w.fog.cell_index(root.position)
		if not w.fog_hidden.has(cell):
			w.fog_hidden[cell] = []
		w.fog_hidden[cell].append(root)


func _reveal_props() -> void:
	# Einmal Erforschtes bleibt sichtbar
	for cell in w.fog.newly:
		var found: Variant = w.fog_hidden.get(cell)
		if found == null:
			continue
		for root in found:
			if is_instance_valid(root):
				root.visible = true
		w.fog_hidden.erase(cell)
	w.fog.newly.clear()


# Ab hier liegt der Boden ausserhalb der Schattenreichweite (100 Meter): Schatten waeren berechnet, aber unsichtbar
const SHADOW_HEIGHT := 78.0


func _apply_detail() -> void:
	"""Schatten nach Zoomstufe; Baeume und Gras regelt view/nature_batch.gd nach Entfernung."""
	var height := w.camera_base_position.y
	var wanted := bool(Settings.get_value("shadows"))
	var shadows := wanted and height < SHADOW_HEIGHT
	# Nicht shadow_enabled umschalten: Godot rechnet Licht ohne Schatten anders, das Bild wuerde beim Zoomen heller oder dunkler
	if w.sun_light.shadow_enabled != wanted:
		w.sun_light.shadow_enabled = wanted
		if w.nature_batch != null:
			w.nature_batch.retake()
	var reach := 100.0 if shadows else 1.0
	if w.sun_light.directional_shadow_max_distance != reach:
		w.sun_light.directional_shadow_max_distance = reach
	if w.nature_batch != null:
		w.nature_batch.set_shadows(shadows)


func _near_camera(position: Vector3) -> bool:
	var reach := w.camera_base_position.y * 1.8 + 30.0
	var away := position - w.camera_rig.position
	return away.x * away.x + away.z * away.z < reach * reach


func _cull_animations() -> void:
	"""Ferne oder verborgene Tiere und Einheiten nicht animieren."""
	for id in w.animal_ids.keys():
		if w.node_visuals.has(id):
			_set_awake(w.node_visuals[id]["root"])
	for id in w.entity_visuals.keys():
		if String(w.entities.get(id, {}).get("kind", "")) == "unit":
			_set_awake(w.entity_visuals[id]["root"])


func _set_awake(root: Node3D) -> void:
	var wanted := Node.PROCESS_MODE_INHERIT if root.visible and _near_camera(root.position) else Node.PROCESS_MODE_DISABLED
	if root.process_mode != wanted:
		root.process_mode = wanted


func _update_entity_visibility() -> void:
	for raw_id in w.entity_visuals.keys():
		var id := int(raw_id)
		var entity: Dictionary = w.entities.get(id, {})
		if not entity.is_empty():
			_apply_visibility(id, entity)


func _apply_visibility(id: int, entity: Dictionary) -> void:
	var root: Node3D = w.entity_visuals[id]["root"]
	if w._plane_off_field(entity) or w._is_hidden_from(w.local_id, entity):
		root.visible = false
	elif not w.fog_enabled or w._is_ally(w.local_id, int(entity.get("owner", -1))):
		root.visible = true
	elif String(entity.get("kind", "")) == "building":
		root.visible = _building_seen(id, entity)
	else:
		root.visible = w.fog.is_cell_visible(entity["pos"])


func _building_seen(id: int, entity: Dictionary) -> bool:
	"""Fremde Gebaeude erscheinen erst, wenn man sie wirklich gesehen hat, und bleiben dann bekannt."""
	if w.seen_buildings.has(id):
		return true
	var pos: Vector3 = entity["pos"]
	var half := w._extent(String(entity.get("type", "")), float(entity.get("yaw", 0.0)))
	for offset in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		if w.fog.is_cell_visible(pos + Vector3(offset.x * half.x, 0.0, offset.y * half.y)):
			w.seen_buildings[id] = true
			return true
	return false


func _update_animal_visibility() -> void:
	"""Tiere laufen: lebende sieht man nur in aktueller Sicht."""
	for id in w.animal_ids.keys():
		if not w.node_visuals.has(id) or not w.nodes.has(id):
			continue
		var node: Dictionary = w.nodes[id]
		var root: Node3D = w.node_visuals[id]["root"]
		root.visible = w.fog.is_explored(node["pos"]) if node.has("dead") else w.fog.is_cell_visible(node["pos"])


func _animate_visuals(delta: float) -> void:
	# Formschluessel-Animationen sind in der Engine teuer (je Figur etwa 0,3 ms im Fenster). Massgeblich ist
	# daher, wie viele Figuren nahe der Kamera animiert werden, nicht die Gesamtzahl der Objekte: ab
	# 3 * ANIM_BUDGET Figuren greift der Posen-Zwischenspeicher (model_visual._show_pose).
	w.anim_slices = clampi(ceili(float(w.anim_calls) / float(w.ANIM_BUDGET)), 1, 6)
	w.anim_calls = 0
	for raw_id in w.entity_visuals.keys():
		var id := int(raw_id)
		var entry: Dictionary = w.entity_visuals[id]
		var visual: Node3D = entry.get("visual")
		if visual == null:
			continue
		var entity: Dictionary = w.entities.get(id, {})
		if entity.is_empty():
			continue
		if w._is_plane(entity):
			continue
		if String(entity.get("kind", "")) == "unit":
			var state := String(entity.get("state", "idle"))
			# Gelaufen wird nur, wenn sich die Figur wirklich bewegt.
			var body: Node3D = entry["root"]
			if w.crowd_stride > 1:
				# Bei Massen rechnet die Figur seltener: sichtbar gleitet sie trotzdem
				var goal: Vector3 = entity["pos"]
				if body.position.distance_squared_to(goal) < 25.0:
					body.position = body.position.lerp(goal, 1.0 / float(w.crowd_stride))
				else:
					body.position = goal
			var at_work: Dictionary = w.workshop_view.pose(id, entity, entry, delta)
			if body.process_mode == Node.PROCESS_MODE_DISABLED or (w.crowd_stride > 1 and entity.get("role") not in ["air", "naval"] and not w.camera.is_position_in_frustum(body.position)):
				continue
			var step := delta
			if w.crowd_stride > 1:
				if (id + w.frame_count) % 2 == 0:
					continue
				step = delta * 2.0
			if String(entity.get("role", "")) == "naval":
				var sunk := bool(entity.get("submerged", false))
				visual.set("dive_goal", float(visual.get_meta("dive_depth", 0.0)) if sunk else 0.0)
				var marker: Node3D = body.get_node_or_null("SubMarker")
				if marker != null:
					marker.visible = sunk
				var wake: CPUParticles3D = body.get_node_or_null("Wake")
				var previous: Vector3 = entry.get("last_pos", body.position)
				if wake != null:
					wake.emitting = not sunk and Vector2(body.position.x - previous.x, body.position.z - previous.z).length() > step * 0.6
			var last: Vector3 = entry.get("last_pos", body.position)
			var moving := Vector2(body.position.x - last.x, body.position.z - last.z).length() > step * 0.6
			entry["last_pos"] = body.position
			if state == "attack" and bool(entity.get("engaged", false)):
				moving = false
			if int(entity.get("swing", 0)) != int(entry.get("swing", 0)):
				entry["swing"] = int(entity.get("swing", 0))
				if visual.has_method("restart_swing"):
					visual.call("restart_swing", w.ATTACK_PERIOD)
			if entity.role in ["naval", "armor", "siege"]:
				w.effect_sys._vehicle_damage(entry, entity)
			var turret: Node3D = visual.get_meta("turret") if visual.has_meta("turret") else null
			if turret != null:
				var aim: Dictionary = w.entities.get(entity.get("target_id", 0), {})
				var yaw := 0.0
				if state == "attack" and not aim.is_empty():
					var dir: Vector3 = aim.pos - body.position
					yaw = atan2(dir.x, dir.z) - body.rotation.y
				turret.rotation.y = rotate_toward(turret.rotation.y, yaw, step * 2.8)
			if turret == null and not moving and String(entity.get("role", "")) != "naval":
				if at_work.is_empty():
					w._face_task(body, entity, state)
			if entity["type"] == "geologist" and visual.has_node("Gepaeck"):
				visual.get_node("Gepaeck").visible = state != "survey"
			if at_work.is_empty():
				visual.call("animate", step, state, moving, String(entity.get("gather_type", "")))
			else:
				visual.call("animate", step, at_work["state"], at_work["moving"], at_work["task"])
			# Engine-Animation kostet je Figur etwa 0,1 ms: bei Massen nur jede n-te Runde
			w.anim_calls += 1
			visual.call("advance_animation", step, w.anim_slices)
		else:
			visual.call("set_progress", float(entity.get("build_progress", 1.0)))


func _animate_animals(delta: float) -> void:
	for id in w.animal_ids.keys():
		var node: Dictionary = w.nodes.get(id, {})
		if not node.has("animal") or not w.node_visuals.has(id):
			continue
		var body: Node3D = w.node_visuals[id]["root"]
		if node.has("dead"):
			# Erlegtes Tier liegt auf der Seite
			body.rotation.z = lerp_angle(body.rotation.z, PI * 0.48, minf(1.0, delta * 6.0))
			body.position = node["pos"] + Vector3.UP * 0.3
			continue
		if body.process_mode == Node.PROCESS_MODE_DISABLED or (w.crowd_stride > 1 and not w.camera.is_position_in_frustum(body.position)):
			body.position = node["pos"]
			continue
		var way: Vector3 = node["pos"] - body.position
		var moving := Vector2(way.x, way.z).length() > 0.005
		if moving:
			body.rotation.y = lerp_angle(body.rotation.y, atan2(way.x, way.z), minf(1.0, delta * 4.0))
			body.position = body.position.lerp(node["pos"], minf(1.0, delta * 12.0))
		body.call("animate", delta, "", moving, "")
		body.call("advance_animation", delta, 1)
