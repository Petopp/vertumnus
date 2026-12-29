extends RefCounted
# Ausgelagert aus world.gd (Version 0.1.5). Zugriff auf den Weltzustand ueber `w`.

var w: GameWorld

const CombatRules := preload("res://scripts/game/combat_rules.gd")
const Teams := preload("res://scripts/game/teams.gd")


func _init(world: GameWorld) -> void:
	w = world


func _attack_state(id: int, entity: Dictionary, delta: float) -> void:
	var target_id := int(entity.get("target_id", 0))
	if not w.entities.has(target_id):
		_resume_patrol_or_idle(entity)
		return
	var target: Dictionary = w.entities[target_id]
	if not _can_attack_target(entity, target):
		_resume_patrol_or_idle(entity)
		return
	if String(target.get("kind", "")) == "building" and String(entity.get("role", "")) not in ["citizen", "support"] and float(entity.get("attack", 0)) > 0:
		entity["retarget_cd"] = float(entity.get("retarget_cd", 0.0)) - delta
		if float(entity["retarget_cd"]) <= 0.0:
			entity["retarget_cd"] = 0.4
			var threat := _find_enemy(entity, maxf(_acquire_range(entity), 10.0), [], true)
			if threat > 0:
				entity["target_id"] = threat
				entity["engaged"] = false
				return
	var distance: float = Vector2(entity["pos"].x - target["pos"].x, entity["pos"].z - target["pos"].z).length()
	var reach := float(entity.get("range", 1.5))
	var torpedo: bool = entity.type in w.SUBMARINES and target.get("role") == "naval"
	if torpedo:
		reach = maxf(reach, 13.0)
	var melee: bool = reach <= 2.5 and entity.get("role") != "naval"
	var body := w._footprint_radius(target) if String(target.get("kind", "")) == "building" else 0.0
	# Grosse Koerper (Rammbock, Panzer, Schiffsrumpf) halten Abstand: naeher als Rumpf an Rumpf kommt niemand heran
	var contact := 0.0
	if body <= 0.0 and entity.get("role") != "air" and target.get("role") != "air":
		contact = w.move_sys._body_radius(entity) + w.move_sys._body_radius(target)
	var strike := body + maxf(1.5 if melee else reach + 0.6, contact + 0.3)
	# Wer schon kaempft, laeuft nicht wegen jedes Schubsers wieder los
	if bool(entity.get("engaged", false)):
		strike += 0.7
	# Steht ein Berg dazwischen, muss der Angreifer erst herumgehen
	var hidden: bool = distance <= strike and w._mountain_between(entity, target)
	entity["engaged"] = distance <= strike and not hidden
	if entity["engaged"]:
		entity["path"] = []
		if float(entity.get("attack_cd", 0.0)) <= 0.0:
			entity["attack_cd"] = w._attack_period(entity)
			entity["swing"] = int(entity.get("swing", 0)) + 1
			var flight := 0.0 if melee else distance / w.PROJECTILE_SPEED
			if torpedo:
				flight = maxf(0.85, distance / 9.0)
			elif entity["type"] == w.drone_sys.ATTACK:
				flight = maxf(0.5, distance / 15.0)
			elif entity.get("role") == "siege" and not melee:
				flight = maxf(0.85, distance / 15.0)
			w.pending_hits.append({"time": w.WINDUP + flight, "release": w.WINDUP, "flight": flight, "attacker": id, "target": target_id, "shot": not melee})
	elif bool(entity.get("hold", false)) or (hidden and entity.get("role") == "naval"):
		entity["state"] = "idle"
		entity["target_id"] = 0
	elif hidden:
		if (entity.get("path", []) as Array).is_empty() and float(entity.get("replan", 0.0)) <= 0.0:
			entity["replan"] = 1.0
			w.move_sys._start_path(entity, target["pos"])
		w.move_sys._move_entity(id, entity, target["pos"], delta, body + contact + 0.5)
	else:
		# Mehrere Angreifer verteilen sich um das Ziel
		var away: Vector3 = entity["pos"] - target["pos"]
		away.y = 0.0
		var gap := body + maxf(1.1 if melee else reach * 0.8, contact)
		if entity.get("role") == "naval":
			# Schiffe halten schon vor dem Zielpunkt an (naval_system.gd): so weit naeher zielen, dass sie danach auch treffen
			gap = clampf(gap, 0.5, maxf(0.5, strike - maxf(2.5, w.naval_sys._ship_length(String(entity["type"])) * 0.3) - 0.4))
		var spot: Vector3 = target["pos"] + away.normalized().rotated(Vector3.UP, float(id % 5 - 2) * 0.35) * gap
		w.move_sys._move_entity(id, entity, spot, delta, 0.2)


func _drops_bombs(attacker: Dictionary, target: Dictionary) -> bool:
	if String(target.get("role", "")) == "air":
		return false
	var weapon := String(w._def_of(attacker).get("weapon", "")).to_upper()
	return weapon in ["B", "AB", "F/B"]


func _queue_plane_shot(id: int, entity: Dictionary, target: Dictionary, gap: float, bombs: bool) -> void:
	if bombs and w._air_class(String(entity["type"])) == "atom":
		if float(entity.get("nuke_cd", 0.0)) > 0.0:
			return
		entity["nuke_cd"] = 30.0
	entity["attack_cd"] = w._attack_period(entity)
	var flight := w.BOMB_DROP_TIME if bombs else clampf(gap / w.PROJECTILE_SPEED, 0.18, 0.5)
	w.pending_hits.append({
		"time": flight, "release": 0.0, "flight": flight, "attacker": id,
		"target": int(target["id"]), "shot": true, "bomb": bombs,
	})


func _combat_position(entity: Dictionary) -> Vector3:
	var position: Vector3 = entity["pos"]
	if String(entity.get("role", "")) == "air":
		var visual: Dictionary = w.entity_visuals.get(int(entity["id"]), {})
		if w._is_plane(entity):
			position.y += float(visual.get("height", w.CRUISE_HEIGHT + float(entity.get("combat_lift", 0.0)))) + float(visual.get("lift", 0.0))
		else:
			position.y += w.drone_sys.height(entity) if w.drone_sys.is_drone(entity) else w.HELICOPTER_HEIGHT + float(visual.get("lift", 0.0))
	else:
		position.y += 1.0
	return position


func _bomb_impact(source: Dictionary, point: Vector3, dead: Array) -> void:
	var owner := int(source["owner"])
	if w._air_class(String(source["type"])) == "atom":
		w.effect_sys._nuclear_strike(point, owner, int(source["id"]))
		return
	var def := w._def_of(source)
	var radius := maxf(3.0, float(def.get("splash_radius", 0.0)))
	radius *= 1.0 + w._civ_bonus(owner, String(source["type"]), "area")
	for id in w._seek_candidates(point, radius + 12.0):
		var victim: Dictionary = w.entities.get(id, {})
		if victim.is_empty() or dead.has(id) or String(victim.get("role", "")) == "air" or bool(victim.get("submerged", false)):
			continue
		var pos: Vector3 = victim["pos"]
		var distance := Vector2(pos.x - point.x, pos.z - point.z).length()
		if victim.get("kind") == "building":
			distance -= w._footprint_radius(victim)
		if distance > radius:
			continue
		var falloff := lerpf(1.0, 0.38, clampf(distance / radius, 0.0, 1.0))
		falloff *= _friendly_share(owner, victim, float(def.get("splash_friendly", 0.5)), false)
		if falloff <= 0.0:
			continue
		_apply_hit(source, victim, falloff, dead)
		if w._is_enemy(owner, int(victim["owner"])):
			_warn_of_attack(victim)
			_retaliate(source, victim)
	w.effect_sys._spawn_effect("impact", point, clampf(0.8 + radius * 0.22, 0.8, 2.4))
	if owner == w.local_id or (w.fog != null and w.fog.is_cell_visible(point)):
		AudioManager.play_3d("bomb", point, -6.0)


func _resolve_hits(delta: float) -> void:
	var waiting: Array = []
	var dead: Array = []
	for hit in w.pending_hits:
		var attacker: Dictionary = w.entities.get(int(hit["attacker"]), {})
		var target: Dictionary = w.entities.get(int(hit["target"]), {})
		hit["time"] = float(hit["time"]) - delta
		hit["release"] = float(hit["release"]) - delta
		if hit.erase("redraw") and float(hit["time"]) > 0.0:
			_draw_hit(hit, float(hit["time"]))
		if bool(hit["shot"]) and float(hit["release"]) <= 0.0:
			# Abschuss: auch wenn der Schuetze danach faellt, fliegt das Geschoss weiter
			if attacker.is_empty() or target.is_empty() or not _can_attack_target(attacker, target):
				continue
			hit["shot"] = false
			hit["source"] = attacker.duplicate()
			var bomb := bool(hit.get("bomb", false))
			var weapon := String(w._def_of(attacker).get("weapon", "")).to_upper()
			var from := _combat_position(attacker)
			var to := _combat_position(target)
			var track := 0
			if bomb:
				to = target["pos"]
				to.y = maxf(w.SEA_LEVEL, w._terrain_height(to.x, to.z))
				hit["impact"] = to
				weapon = "BOMB"
			elif String(target.get("role", "")) == "air":
				track = int(target["id"])
			if bomb and w._air_class(String(attacker["type"])) != "atom":
				weapon = "SALVO"
			elif not bomb and w._fighter(attacker):
				weapon = "BURST"
			elif attacker.type in w.SUBMARINES and target.get("role") == "naval":
				weapon = "TORPEDO"
				track = target.id
				from.y = w.SEA_LEVEL + 0.18
			elif attacker.type == w.drone_sys.ATTACK:
				weapon = "ROCKET"
				track = target.id
			elif attacker.get("role") == "siege":
				weapon = "SHELL"
				track = target.id
			hit["origin"] = from
			hit["end"] = to
			hit["weapon"] = weapon
			hit["track"] = track
			_draw_hit(hit, float(hit["time"]))
		if float(hit["time"]) > 0.0:
			waiting.append(hit)
			continue
		var source: Dictionary = hit.get("source", attacker)
		if source.is_empty():
			continue
		if hit.has("impact"):
			_bomb_impact(source, hit["impact"], dead)
		elif not target.is_empty() and not dead.has(int(hit["target"])) and _can_attack_target(source, target):
			_damage(source, target, dead)
	w.pending_hits = waiting
	w._collect_dead(dead)


func _draw_hit(hit: Dictionary, remaining: float) -> void:
	var start: Vector3 = hit["origin"]
	var end: Vector3 = hit["end"]
	var progress := clampf(1.0 - remaining / float(hit["flight"]), 0.0, 1.0)
	var from := start.lerp(end, progress)
	if hit.has("impact"):
		from.y = lerpf(start.y, end.y, progress * progress)
	_spawn_projectile(from, end, remaining, hit["weapon"], hit["track"])
	if Net.in_lan():
		for recipient in w.world_clients:
			w._spawn_projectile_rpc.rpc_id(int(recipient), from, end, remaining, hit["weapon"], hit["track"])


func shoot_beam(attacker: Dictionary, target: Dictionary) -> void:
	"""Laserabwehr: sichtbarer Strahl vom Strahlkopf zum Ziel, auch beim Mitspieler."""
	var end := _combat_position(target)
	var toward := Vector3(end.x - attacker["pos"].x, 0.0, end.z - attacker["pos"].z).normalized()
	var start: Vector3 = attacker["pos"] + Vector3.UP * 2.9 + toward * 0.9
	_spawn_projectile(start, end, 0.22, "BEAM")
	if Net.in_lan():
		for recipient in w.world_clients:
			w._spawn_projectile_rpc.rpc_id(int(recipient), start, end, 0.22, "BEAM", 0)


func _draw_beam(from: Vector3, to: Vector3, duration: float) -> void:
	var beam := MeshInstance3D.new()
	beam.mesh = _shot_mesh("beam")
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.flying_shots += 1
	beam.tree_exited.connect(func(): w.flying_shots -= 1)
	w.visual_root.add_child(beam)
	var length := maxf(0.1, from.distance_to(to))
	var up := Vector3.RIGHT if absf(from.direction_to(to).y) > 0.99 else Vector3.UP
	beam.look_at_from_position((from + to) * 0.5, to, up)
	beam.scale = Vector3(1.0, 1.0, length)
	w.effect_sys._spawn_effect_local("sparks", to, 1.0)
	var tween := beam.create_tween()
	tween.tween_property(beam, "scale", Vector3(0.05, 0.05, length), duration)
	tween.tween_callback(beam.queue_free)


func _shot_mesh(look: String) -> Mesh:
	if w.shot_meshes.has(look):
		return w.shot_meshes[look]
	var mesh: PrimitiveMesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match look:
		"tracer", "laser":
			var tracer := BoxMesh.new()
			tracer.size = Vector3(0.07, 0.07, 0.7)
			mesh = tracer
			material.albedo_color = Color(0.4, 0.9, 1.0) if look == "laser" else Color(1.0, 0.85, 0.35)
		"arrow":
			var arrow := BoxMesh.new()
			arrow.size = Vector3(0.05, 0.05, 0.85)
			mesh = arrow
			material.albedo_color = Color(0.35, 0.22, 0.1)
		"beam":
			var ray := BoxMesh.new()
			ray.size = Vector3(0.16, 0.16, 1.0)
			mesh = ray
			material.albedo_color = Color(0.55, 1.0, 0.95)
		"bomb":
			var bomb := CapsuleMesh.new()
			bomb.radius = 0.23
			bomb.height = 0.95
			mesh = bomb
			material.albedo_color = Color(0.23, 0.25, 0.22)
		_:
			var stone := SphereMesh.new()
			stone.radius = 0.16
			stone.height = 0.32
			mesh = stone
			material.albedo_color = Color(0.3, 0.28, 0.26)
	mesh.material = material
	w.shot_meshes[look] = mesh
	return mesh


func _spawn_projectile(from: Vector3, to: Vector3, duration: float, weapon: String, track: int = 0) -> void:
	if DisplayServer.get_name() == "headless" or duration <= 0.0 or (w._in_fog(from) and w._in_fog(to)):
		return
	if w.flying_shots >= w.MAX_SHOTS or not w.view_sys._near_camera(from) and not w.view_sys._near_camera(to):
		return
	if weapon == "BEAM":
		_draw_beam(from, to, duration)
		return
	if weapon in ["BURST", "SALVO"]:
		# Drei sichtbare Geschosse teilen sich den Schaden eines Angriffs.
		var salvo := weapon == "SALVO"
		var along := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
		var lateral := Vector3(along.z, 0, -along.x)
		for index in 3:
			var side := float(index - 1)
			var origin := from + lateral * side * (0.85 if salvo else 1.4)
			var end := to + along * side * 1.7 if salvo else to
			var delay := duration * index * 0.11
			var start := origin + along * (delay * 8.0 if salvo else 2.4)
			var launch := w.create_tween()
			launch.tween_interval(delay)
			if not salvo:
				launch.tween_callback(w.effect_sys._puff.bind("sparks", start))
			launch.tween_callback(_spawn_projectile.bind(start, end, duration - delay, "BOMB" if salvo else "GUN", track))
		return
	var bullet := MeshInstance3D.new()
	var arc := 0.0
	var look := "stone"
	if weapon == "BOMB":
		look = "bomb"
	elif weapon in ["GUN", "LASER", "AP", "AT", "AA", "F", "F/B", "H"]:
		look = "laser" if weapon == "LASER" else "tracer"
	elif weapon == "ROCKET":
		look = "tracer"
		arc = 0.04
	elif weapon == "SHELL":
		look = "tracer"
		arc = 0.45
	elif weapon == "TORPEDO":
		look = "laser"
	elif weapon in ["ARROW", "PIERCE"]:
		look = "arrow"
		arc = 0.12
	else:
		arc = 0.2
	bullet.mesh = _shot_mesh(look)
	if weapon in ["TORPEDO", "SHELL", "ROCKET"]:
		bullet.scale = Vector3(4, 3, 3 if weapon == "TORPEDO" else 1)
	w.flying_shots += 1
	bullet.tree_exited.connect(func(): w.flying_shots -= 1)
	w.visual_root.add_child(bullet)
	var height := from.distance_to(to) * arc
	var fly := func(progress: float):
		var target: Dictionary = w.entities.get(track, {})
		var goal := _combat_position(target) if not target.is_empty() and not w._plane_off_field(target) else to
		if weapon == "TORPEDO":
			goal.y = w.SEA_LEVEL + 0.18
		var point := from.lerp(goal, progress) + Vector3.UP * sin(progress * PI) * height
		if look == "bomb":
			point.y = lerpf(from.y, goal.y, progress * progress)
		if bullet.has_meta("trail"):
			(bullet.get_meta("trail") as Node3D).global_position = point
		if point.distance_squared_to(bullet.position) > 0.0001 and progress > 0.0:
			var direction := (point - bullet.position).normalized()
			var up := Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP
			bullet.look_at_from_position(point, point + direction, up)
			if look == "bomb":
				bullet.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		else:
			bullet.position = point
	bullet.position = from
	if weapon in ["TORPEDO", "SHELL", "ROCKET"]:
		var trail := CPUParticles3D.new()
		trail.local_coords = false
		trail.amount = 18
		trail.lifetime = 0.32
		trail.gravity = Vector3.ZERO
		trail.scale_amount_min = 0.45
		var dot := SphereMesh.new()
		dot.radial_segments = 5
		dot.rings = 2
		dot.radius = 0.12
		dot.height = 0.24
		var tint := StandardMaterial3D.new()
		tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tint.albedo_color = Color(0.75, 0.95, 1.0) if weapon == "TORPEDO" else Color(1.0, 0.62, 0.2)
		dot.material = tint
		trail.mesh = dot
		bullet.add_child(trail)
		trail.set_as_top_level(true)
		trail.global_position = from
		bullet.set_meta("trail", trail)
	var tween := bullet.create_tween()
	tween.tween_method(fly, 0.0, 1.0, duration)
	tween.tween_callback(bullet.queue_free)


func _resume_patrol_or_idle(entity: Dictionary) -> void:
	"""Naechsten Feind angreifen, sonst Weg fortsetzen oder stillstehen."""
	entity["target_id"] = 0
	entity["engaged"] = false
	if String(entity.get("role", "")) not in ["citizen", "support"] and float(entity.get("attack", 0)) > 0:
		var next := _find_enemy(entity, _acquire_range(entity) + 4.0, [])
		if next > 0:
			entity["state"] = "attack"
			entity["target_id"] = next
			return
	if entity.has("resume_move"):
		entity["state"] = "attack_move"
		entity["target"] = entity["resume_move"]
		entity.erase("resume_move")
		w.move_sys._start_path(entity, entity["target"])
		return
	if entity.has("patrol_a"):
		entity["state"] = "patrol"
		var direction := int(entity.get("patrol_dir", 1))
		entity["target"] = entity["patrol_b"] if direction > 0 else entity["patrol_a"]
		w.move_sys._start_path(entity, entity["target"])
	else:
		entity["state"] = "idle"


func _acquire_range(entity: Dictionary) -> float:
	if entity.get("type") in w.SUBMARINES:
		return maxf(14.0, entity.range + 1.0)
	return maxf(float(entity.get("range", 1.5)) + 1.0, 9.0)


func _auto_attack(id: int, entity: Dictionary) -> void:
	if float(entity.get("attack", 0)) <= 0:
		return
	var scan := maxf(float(entity.get("range", 1.5)), 1.5) + 0.5 if bool(entity.get("hold", false)) else _acquire_range(entity)
	var target := _find_enemy(entity, scan, [])
	if target > 0:
		entity["state"] = "attack"
		entity["target_id"] = target


func _find_enemy(entity: Dictionary, max_range: float, dead: Array, units_only: bool = false) -> int:
	var best := -1
	var best_distance := 1.0e9
	# Eine Kamikazedrohne opfert sich nicht von selbst fuer einzelne Fussgaenger; auf Befehl schon
	# Soldaten schiessen Drohnen ab, lassen dafuer aber keine naeheren Gegner stehen
	var rifle: bool = w.drone_sys.can_shoot_down(entity)
	var picky: bool = entity.get("type", "") == w.drone_sys.KAMIKAZE
	for id in w._seek_candidates(entity["pos"], max_range, entity["owner"]):
		if not w.entities.has(id):
			continue
		var other: Dictionary = w.entities[id]
		if dead.has(id):
			continue
		if units_only and String(other.get("kind", "")) != "unit":
			continue
		if picky and String(other.get("role", "")) in ["infantry", "ranged", "cavalry", "citizen", "support"]:
			continue
		if not _can_attack_target(entity, other):
			continue
		var distance: float = entity["pos"].distance_to(other["pos"])
		if String(entity.get("role", "")) == "air" or String(other.get("role", "")) == "air":
			distance = Vector2(entity["pos"].x - other["pos"].x, entity["pos"].z - other["pos"].z).length()
		if distance > max_range:
			continue
		# Einheiten gehen vor Gebaeuden
		var score := distance + (6.0 if String(other.get("kind", "")) == "building" else 0.0)
		if other.get("role") == "air" and not rifle:
			score -= max_range + 7.0
		if score < best_distance and not w._mountain_between(entity, other):
			best_distance = score
			best = id
	return best


func _damage(attacker: Dictionary, target: Dictionary, dead: Array) -> void:
	var attack := int(attacker.get("attack", 0))
	if attack <= 0:
		return
	if w.effect_sys._is_nuclear_attacker(attacker) and float(attacker.get("nuke_cd", 0.0)) <= 0.0:
		attacker["nuke_cd"] = 30.0
		w.effect_sys._nuclear_strike(target["pos"], int(attacker.get("owner", -1)), int(attacker.get("id", 0)))
		return
	_warn_of_attack(target)
	_retaliate(attacker, target)
	var weapon := String(w._def_of(attacker).get("weapon", ""))
	var splash := float(w._def_of(attacker).get("splash_radius", 0.0))
	if splash > 0.0:
		splash *= 1.0 + w._civ_bonus(int(attacker.get("owner", -1)), String(attacker.get("type", "")), "area")
		_apply_splash_damage(attacker, target, splash, dead)
	else:
		_apply_hit(attacker, target, 1.0, dead)
	var event := "sword"
	var weapon_upper := weapon.to_upper()
	if weapon_upper in ["ARROW"]:
		event = "arrow"
	elif weapon_upper in ["GUN", "LASER", "F", "F/B", "H"]:
		event = "gun"
	elif weapon_upper in ["SW", "FW", "CANNON", "S", "B"]:
		event = "cannon"
	elif weapon_upper in ["AT", "AA", "AP", "HE"]:
		event = "explosion"
	elif String(attacker.get("kind", "")) == "building":
		event = "cannon"
	if (int(attacker.get("owner", -1)) == w.local_id or (w.fog != null and w.fog.is_cell_visible(target["pos"]))) and w.rng.randf() < 0.75:
		AudioManager.play_3d(weapon_sound(attacker, target), target["pos"], -4.0)
	if event in ["sword", "arrow"] and String(target.get("kind", "")) == "unit":
		w.effect_sys._spawn_effect("hit", target["pos"], 1.0)
	if target.get("role") == "naval":
		var side: Vector3 = (attacker.pos - target.pos) * Vector3(1, 0, 1)
		w.effect_sys._spawn_effect("splash", target.pos + side.normalized() * w.move_sys._body_radius(target) * 0.8)
	elif attacker.get("role") == "siege":
		w.effect_sys._spawn_effect("impact", target.pos, 1.5)
	elif target.get("role") == "air":
		w.effect_sys._spawn_effect("sparks", _combat_position(target), 1.0)
	elif event in ["cannon", "explosion"] and w.rng.randf() < 0.35:
		var effect_scale := clampf(0.8 + splash * 0.22, 0.8, 2.4)
		w.effect_sys._spawn_effect("impact", target["pos"], effect_scale)


# Einheiten, deren Waffe anders klingt als ihre Waffenart vermuten laesst
const UNIT_SOUNDS := {
	"sharpshooter": "rifle", "sniper": "rifle", "doughboy": "rifle", "flame_thrower": "flame",
	"trench_mortar": "mortar", "heavy_mortar": "mortar", "grenade_launcher": "mortar",
	"bazooka": "rocket", "stinger_soldier": "rocket", "anti_aircraft_tank": "rocket", "air_defense_cruiser": "rocket",
	"helicopter_at": "rocket", "tank_hunter_helicopter": "rocket", "kamikaze_drone": "rocket", "interceptor_drone": "machinegun",
	"attack_drone": "drone_rocket", "swarm_drone": "drone_pop",
}


func weapon_sound(attacker: Dictionary, target: Dictionary) -> String:
	"""Ereignisname in data/sounds.json; nur der Klang, Effekte und Schaden haengen nicht daran."""
	var type := String(attacker.get("type", ""))
	if UNIT_SOUNDS.has(type):
		return UNIT_SOUNDS[type]
	if String(attacker.get("kind", "")) == "building":
		var age := int(w.players.get(int(attacker.get("owner", -1)), {}).get("epoch", 1))
		if type == "aa_gun":
			return "flak"
		if type == w.drone_sys.LASER:
			return "laser_beam"
		if type == "space_turret":
			return "laser_heavy"
		if age >= 13:
			return "laser"
		if age <= 6:
			return "arrow"
		return "cannon" if age <= 9 else "tank_gun"
	if type in w.SUBMARINES:
		return "torpedo" if target.get("role") == "naval" else "rocket"
	var def := w._def_of(attacker)
	var epoch := int(def.get("epoch", 1))
	var weapon := String(def.get("weapon", "")).to_upper()
	if String(def.get("role", "")) == "naval":
		var heavy := weapon in ["B", "G"]
		if epoch <= 6:
			return "siege" if heavy else "arrow"
		if epoch <= 9:
			return "cannon"
		if epoch <= 12:
			return "artillery" if heavy else "tank_gun"
		return "plasma" if heavy else "laser_heavy"
	match weapon:
		"ARROW":
			return "arrow"
		"GUN":
			return "gun" if epoch <= 9 else "machinegun"
		"LASER", "COMBAT":
			return "laser_heavy" if String(def.get("role", "")) == "armor" else "laser"
		"ULTRA":
			return "plasma"
		"F", "F/B", "H", "B", "AB":
			return "machinegun" if epoch <= 12 else "laser"
		"FW", "SW":
			if epoch <= 6:
				return "siege"
			if epoch <= 9:
				return "cannon"
			return "artillery" if epoch <= 12 else "plasma"
		"AT", "AP", "HE":
			return "tank_gun" if epoch <= 12 else "plasma"
		"AA":
			return "flak"
	return "sword"


func _warn_of_attack(target: Dictionary) -> void:
	if int(target.get("owner", -1)) == w.local_id and Time.get_ticks_msec() - w.last_alarm > 20000:
		w.last_alarm = Time.get_ticks_msec()
		w.last_alarm_pos = target["pos"]
		AudioManager.play_ui("alarm_attack")
		w._show_message(Loc.t("Wir werden angegriffen!  (Rücktaste: hinschauen)"))


func _retaliate(attacker: Dictionary, victim: Dictionary) -> void:
	"""Ein getroffener Kaempfer wendet sich dem Angreifer zu, wenn er nichts Wichtigeres tut."""
	if String(victim.get("kind", "")) != "unit" or String(attacker.get("kind", "")) != "unit":
		return
	if String(victim.get("role", "")) in ["citizen", "support"] or float(victim.get("attack", 0)) <= 0.0 or victim.get("type", "") == w.drone_sys.KAMIKAZE:
		return
	var source: Dictionary = w.entities.get(int(attacker.get("id", 0)), {})
	if source.is_empty() or not _can_attack_target(victim, source) or (victim.get("escort", false) and source.get("role") != "air"):
		return
	var state := String(victim.get("state", "idle"))
	var busy_with_unit := false
	if state == "attack":
		busy_with_unit = String(w.entities.get(int(victim.get("target_id", 0)), {}).get("kind", "")) == "unit"
	if state in ["idle", "attack", "attack_move", "patrol"] and not busy_with_unit and not bool(victim.get("hold", false)):
		if state == "attack_move":
			victim["resume_move"] = victim["target"]
		victim["state"] = "attack"
		victim["target_id"] = int(attacker.get("id", 0))
		victim["engaged"] = false


func _apply_hit(attacker: Dictionary, target: Dictionary, falloff: float, dead: Array) -> void:
	var attack := int(attacker.get("attack", 0))
	if attack <= 0:
		return
	var weapon := String(w._def_of(attacker).get("weapon", ""))
	var target_role := String(target.get("role", "building"))
	var multiplier := _damage_multiplier(weapon, target_role)
	if String(attacker.get("type", "")) == w.drone_sys.INTERCEPTOR and not w.drone_sys.is_drone(target):
		multiplier *= 0.35  # leichte Waffe: gegen Drohnen stark, gegen Flugzeuge schwach
	if w.drone_sys.is_drone(target) and w.drone_sys.can_shoot_down(attacker):
		multiplier = 0.5  # kleines, schnelles Ziel: mehrere Treffer noetig
	match String(attacker.get("type", "")):
		"flame_thrower":
			if target_role in FOOT:
				multiplier = 1.4
		"howitzer_cannon", "siege_howitzer":
			if target_role in FOOT or target_role == "cavalry":
				multiplier = 0.5  # Sprenggranaten: anders als Stein- und Eisenkugeln auch gegen Truppen brauchbar
		w.drone_sys.LASER:
			multiplier = 1.6 if w.drone_sys.is_drone(target) else 0.4
		w.drone_sys.ATTACK:
			if target_role == "siege":
				multiplier = 1.6
		w.drone_sys.SWARM:
			multiplier *= float(w.drone_sys.swarm_count(attacker)) / w.drone_sys.SWARM_SIZE
	if bool(attacker.get("jammed", false)):
		multiplier *= 0.5
	var armor := w._civ_bonus(int(target.get("owner", -1)), String(target.get("type", "")), "armor")
	if falloff <= 0.0:
		return
	var amount := maxi(1, int(round(float(attack) * multiplier * falloff * (1.0 - armor))))
	if String(target.get("type", "")) == w.drone_sys.SWARM:
		amount = w.drone_sys.swarm_damage(attacker, target, amount)
	target["hp"] = int(target.get("hp", 0)) - amount
	if int(target["hp"]) <= 0 and not dead.has(int(target.get("id", -1))):
		dead.append(int(target.get("id", -1)))


func _apply_splash_damage(attacker: Dictionary, primary: Dictionary, radius: float, dead: Array) -> void:
	_apply_hit(attacker, primary, 1.0, dead)
	var center := _combat_position(primary)
	var owner := int(attacker.get("owner", -1))
	var attacker_id := int(attacker.get("id", -1))
	var primary_id := int(primary.get("id", -1))
	var friendly_factor := float(w._def_of(attacker).get("splash_friendly", 0.5))
	for id in w.entities.keys():
		var other_id := int(id)
		if other_id == attacker_id or other_id == primary_id:
			continue
		if dead.has(other_id):
			continue
		var other: Dictionary = w.entities[id]
		if w._plane_off_field(other):
			continue
		var distance := center.distance_to(_combat_position(other))
		if distance > radius:
			continue
		var falloff := clampf(1.0 - 0.62 * pow(distance / radius, 1.5), 0.38, 1.0)
		falloff *= _friendly_share(owner, other, friendly_factor, false)
		if falloff <= 0.0:
			continue
		_apply_hit(attacker, other, falloff, dead)
		if other.get("owner") != owner and w._is_enemy(owner, int(other.get("owner", -1))):
			_warn_of_attack(other)


# Waffe gegen Ziel. Fehlt ein Ziel, gilt "sonst". Leitlinie: Pfeile, Klingen und Gewehrkugeln richten gegen Panzer, Laeufer
# und Mauern fast nichts aus; dafuer gibt es Panzerabwehr und Belagerungswaffen. Bauern sind so verwundbar wie Fussvolk.
const FOOT := ["infantry", "ranged", "citizen", "support"]
const DAMAGE := {
	"SHOCK": {"foot": 1.25, "cavalry": 0.8, "siege": 1.0, "armor": 0.08, "cyber": 0.08, "naval": 0.3, "sonst": 0.4},
	"PIERCE": {"foot": 1.0, "cavalry": 1.5, "siege": 0.9, "armor": 0.08, "cyber": 0.08, "naval": 0.3, "sonst": 0.3},
	"ARROW": {"foot": 1.2, "cavalry": 1.0, "siege": 0.5, "armor": 0.05, "cyber": 0.05, "naval": 0.3, "sonst": 0.15},
	"GUN": {"foot": 1.3, "cavalry": 1.2, "siege": 0.7, "armor": 0.12, "cyber": 0.12, "naval": 0.15, "air": 0.5, "sonst": 0.25},
	"LASER": {"sonst": 1.5},
	"COMBAT": {"sonst": 1.6}, "ULTRA": {"sonst": 1.6},
	"AT": {"foot": 0.35, "cavalry": 0.5, "armor": 2.2, "cyber": 1.3, "air": 0.35, "building": 0.5, "sonst": 0.8},
	"AP": {"foot": 0.5, "cavalry": 0.6, "armor": 1.8, "cyber": 1.2, "building": 0.5, "sonst": 0.8},
	"HE": {"foot": 1.6, "cavalry": 1.6, "building": 0.8, "armor": 0.7, "cyber": 0.6, "air": 0.4, "sonst": 0.6},
	"AA": {"air": 2.6, "sonst": 0.35},
	"SW": {"building": 2.0, "foot": 0.2, "cavalry": 0.2, "naval": 1.0, "siege": 0.8, "armor": 0.8, "sonst": 0.5},
	"FW": {"foot": 1.5, "cavalry": 1.5, "armor": 0.35, "building": 0.4, "sonst": 0.5},
	"AB": {"building": 1.5, "sonst": 1.2}, "B": {"building": 1.5, "sonst": 1.2}, "BOMB": {"building": 1.5, "sonst": 1.2},
}


func _damage_multiplier(weapon: String, target_role: String) -> float:
	var row: Dictionary = DAMAGE.get(weapon.to_upper(), {})
	return float(row.get("foot" if target_role in FOOT else target_role, row.get("sonst", 1.0)))


func _can_attack_target(attacker: Dictionary, target: Dictionary) -> bool:
	if float(attacker.get("attack", 0)) <= 0.0 or int(target.get("hp", 1)) <= 0 or attacker.get("owner") == target.get("owner") or w._is_ally(int(attacker.get("owner", -1)), int(target.get("owner", -1))) or w._plane_off_field(target):
		return false
	if bool(target.get("submerged", false)) and (String(attacker.get("type", "")) not in w.SUB_HUNTERS or w._is_hidden_from(int(attacker.get("owner", -1)), target)):
		return false
	if String(attacker.get("type", "")) in [w.drone_sys.INTERCEPTOR, w.drone_sys.LASER]:
		return String(target.get("role", "")) == "air"
	# Gelandete Drohnen sind auch fuer Bodentruppen erreichbar
	if String(target.get("role", "")) == "air" and not w.drone_sys.is_docked(target):
		if w._is_plane(attacker):
			return w._air_class(String(attacker["type"])) == "fighter"
		if w.drone_sys.is_drone(target) and w.drone_sys.can_shoot_down(attacker):
			return true
		var kind := String(attacker.get("type", ""))
		return kind in ["aa_gun", "space_turret", "antimatter_walker", "gunboat_cruiser", "dardo_cruiser", "air_defense_cruiser"] or w._def_of(attacker).get("weapon") == "AA"
	return true


func _friendly_share(shooter: int, victim: Dictionary, weapon_friendly: float, nuclear: bool) -> float:
	"""Anteil des Flaechenschadens fuer 'victim' (Regeln und Reihenfolge: combat_rules.gd)."""
	var relation := Teams.relation(w.players, shooter, int(victim.get("owner", -1)))
	return CombatRules.share(relation, w.config, weapon_friendly, nuclear)
