extends RefCounted
# Ausgelagert aus world.gd (Version 0.1.5). Zugriff auf den Weltzustand ueber `w`.

var w: GameWorld


func _init(world: GameWorld) -> void:
	w = world


func _move_entity(id: int, entity: Dictionary, target: Vector3, delta: float, stop: float) -> bool:
	var pos: Vector3 = entity["pos"]
	var speed := float(entity.get("speed", 0.0))
	if speed <= 0.0:
		return true
	if String(entity.get("role", "")) == "naval":
		entity["replan"] = maxf(0.0, float(entity.get("replan", 0.0)) - delta)
		return w.naval_sys._move_ship(id, entity, target, delta, stop)

	if entity.has("path_wait"):
		_start_path(entity, target)
		if entity.has("path_wait"):
			return false
	if entity.get("role") != "air":
		speed = _march_speed(entity) * _ground_pace(entity, delta)
	elif bool(entity.get("jammed", false)):
		speed *= 0.5
	# Nach einer Mauerberuehrung kurz warten und neu planen
	entity["replan"] = maxf(0.0, float(entity.get("replan", 0.0)) - delta)
	entity["slip"] = maxf(0.0, float(entity.get("slip", 0.0)) - delta)

	# Pfadverfolgung: naechsten Wegpunkt anlaufen, Hindernisse umgehen
	var path: Array = entity.get("path", [])
	if not path.is_empty():
		var waypoint: Vector3 = path[0]
		var flat_to_waypoint := Vector3(waypoint.x - pos.x, 0.0, waypoint.z - pos.z)
		if flat_to_waypoint.length() <= 0.6:
			path.remove_at(0)
			entity["path"] = path
			if path.is_empty():
				return Vector3(target.x - pos.x, 0.0, target.z - pos.z).length() <= stop
			waypoint = path[0]
			flat_to_waypoint = Vector3(waypoint.x - pos.x, 0.0, waypoint.z - pos.z)
		var step_distance := speed * delta
		var direction := flat_to_waypoint.normalized() * minf(step_distance, flat_to_waypoint.length())
		pos.x += direction.x
		pos.z += direction.z
		pos.y = w._surface_height(entity, pos.x, pos.z)
		if _is_blocked_step(entity, pos):
			_handle_blocked(entity, target, delta)
			return false
		entity["pos"] = pos
		var visual_entry: Dictionary = w.entity_visuals.get(id, {})
		if not visual_entry.is_empty():
			var root: Node3D = visual_entry["root"]
			if w.crowd_stride == 1:
				root.position = pos
			w._face_direction(root, flat_to_waypoint)
		return false

	var flat := Vector3(target.x - pos.x, 0.0, target.z - pos.z)
	if flat.length() <= stop:
		return true
	var step := speed * delta
	if step >= flat.length():
		pos.x = target.x
		pos.z = target.z
	else:
		var move := flat.normalized() * step
		pos.x += move.x
		pos.z += move.z
	pos.y = w._surface_height(entity, pos.x, pos.z)
	if _is_blocked_step(entity, pos):
		_handle_blocked(entity, target, delta)
		return false
	entity["pos"] = pos
	var visual: Dictionary = w.entity_visuals.get(id, {})
	if not visual.is_empty():
		var root2: Node3D = visual["root"]
		if w.crowd_stride == 1:
			root2.position = pos
		w._face_direction(root2, flat)
	return false


func _is_blocked_step(entity: Dictionary, next: Vector3) -> bool:
	"""Wasser fuer Landeinheiten, Land fuer Schiffe, fertige Mauern fuer alle."""
	var role := String(entity.get("role", ""))
	if role == "air":
		return false
	var current: Vector3 = entity["pos"]
	if role == "naval":
		return w._terrain_height(next.x, next.z) > w.SEA_LEVEL - 0.15 and w._terrain_height(current.x, current.z) <= w.SEA_LEVEL - 0.15
	# Bei Landeinheiten ist die Hoehe schon in den Positionen enthalten
	if w.navigation != null and w.navigation.terrain_blocks(next) and not w.navigation.terrain_blocks(current):
		return true
	if next.y < w.SEA_LEVEL + 0.15 and current.y >= w.SEA_LEVEL + 0.15:
		return true
	if w.barriers.is_empty():
		return false
	var owner := int(entity.get("owner", -1))
	var slipping := float(entity.get("slip", 0.0)) > 0.0
	return w._barrier_blocks(owner, next, slipping) and not w._barrier_blocks(owner, current, slipping)


func _handle_blocked(entity: Dictionary, target: Vector3, delta: float) -> void:
	entity["stuck"] = float(entity.get("stuck", 0.0)) + delta
	if float(entity["stuck"]) > 3.0:
		entity["slip"] = 2.5
		entity["stuck"] = 0.0
	if float(entity.get("replan", 0.0)) <= 0.0:
		entity["replan"] = 1.0
		_start_path(entity, target)


func _evict_units(building: Dictionary) -> void:
	"""Wer auf der neuen Grundflaeche steht, tritt an den naechsten Rand."""
	if String(building["type"]) == "farm":
		return
	var yaw := float(building.get("yaw", 0.0))
	var axis := Vector2(cos(yaw), -sin(yaw))
	var side := Vector2(sin(yaw), cos(yaw))
	var size: Array = GameData.buildings[building["type"]]["size"]
	var half := Vector2(float(size[0]), float(size[2])) * 0.5 + Vector2(0.7, 0.7)
	var center := Vector2(building["pos"].x, building["pos"].z)
	for entity in w.entities.values():
		if String(entity.get("kind", "")) != "unit" or String(entity.get("role", "")) in ["air", "naval"]:
			continue
		var offset := Vector2(entity["pos"].x, entity["pos"].z) - center
		var along := offset.dot(axis)
		var across := offset.dot(side)
		if absf(along) >= half.x or absf(across) >= half.y:
			continue
		if half.x - absf(along) < half.y - absf(across):
			along = half.x * (1.0 if along >= 0.0 else -1.0)
		else:
			across = half.y * (1.0 if across >= 0.0 else -1.0)
		var spot := center + axis * along + side * across
		entity["pos"] = Vector3(spot.x, w._terrain_height(spot.x, spot.y), spot.y)
		var visual: Dictionary = w.entity_visuals.get(int(entity["id"]), {})
		if not visual.is_empty():
			(visual["root"] as Node3D).position = entity["pos"]


func _separate_units(delta: float) -> void:
	"""Einheiten nehmen Platz ein: Ueberlappungen werden sofort aufgeloest."""
	const CELL := 2.0
	# Je Zelle: [Einheit, Radius, Nummer]
	var buckets := {}
	for id in w.entities:
		var entity: Dictionary = w.entities[id]
		if entity["kind"] != "unit" or entity.get("role", "") == "air":
			continue
		var pos: Vector3 = entity["pos"]
		var cell := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
		var item := [entity, _body_radius(entity), int(id)]
		var list: Variant = buckets.get(cell)
		if list == null:
			buckets[cell] = [item]
		else:
			list.append(item)
	# Nur die halbe Nachbarschaft: die andere Haelfte kommt von der Gegenseite
	var neighbours: Array[Vector2i] = [Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
	for cell in buckets:
		var here: Array = buckets[cell]
		for i in here.size():
			for j in range(i + 1, here.size()):
				_push_apart(here[i], here[j])
		for offset in neighbours:
			var there: Variant = buckets.get(cell + offset)
			if there == null:
				continue
			for a in here:
				for b in there:
					_push_apart(a, b)


func _push_apart(first: Array, second: Array) -> void:
	var a: Dictionary = first[0]
	var b: Dictionary = second[0]
	var pa: Vector3 = a["pos"]
	var pb: Vector3 = b["pos"]
	var diff := Vector2(pa.x - pb.x, pa.z - pb.z)
	var spacing: float = first[1] + second[1]
	var squared := diff.length_squared()
	var close := spacing - 0.08
	if squared >= close * close:
		return
	var distance := sqrt(squared)
	# Genau aufeinander: feste Richtung je Paar waehlen
	var normal := diff / distance if distance > 0.01 else Vector2.from_angle(float(first[2] * 31 + second[2] * 17) * 0.7)
	var overlap := (spacing - distance) * 0.9
	var a_weight := 0.25 if a.get("engaged", false) or a.get("state", "") == "gather" else 1.0
	var b_weight := 0.25 if b.get("engaged", false) or b.get("state", "") == "gather" else 1.0
	_nudge(a, normal * overlap * a_weight / (a_weight + b_weight))
	_nudge(b, -normal * overlap * b_weight / (a_weight + b_weight))


func _body_radius(entity: Dictionary) -> float:
	var role := String(entity.get("role", ""))
	if role == "naval":
		return clampf(w.naval_sys._ship_length(String(entity.get("type", ""))) * 0.26, 2.0, 14.0)
	if role == "armor":
		return 2.2
	if role in ["siege", "cyber"]:
		return 1.6
	return 0.9 if role == "cavalry" else 0.55


func _nudge(entity: Dictionary, offset: Vector2) -> void:
	var pos: Vector3 = entity["pos"] + Vector3(offset.x, 0.0, offset.y)
	pos.y = w._terrain_height(pos.x, pos.z)
	# Weder ins Wasser noch in Gebaeude schieben
	if String(entity.get("role", "")) == "naval":
		if pos.y > w.SEA_LEVEL - 0.15:
			return
		pos.y = w.SEA_LEVEL
	elif w._barrier_blocks(int(entity.get("owner", -1)), pos) or pos.y <= w.SEA_LEVEL + 0.2 or (w.navigation != null and not w.navigation.is_walkable(pos) and w.navigation.is_walkable(entity["pos"])):
		return
	entity["pos"] = pos
	var visual: Dictionary = w.entity_visuals.get(int(entity["id"]), {})
	if not visual.is_empty():
		(visual["root"] as Node3D).position = pos


func _march_slots(goal: Vector3, ids: Array, queued: bool = false) -> Array[Vector3]:
	var slots := _formation_slots(goal, ids.size())
	for sea in [false, true]:
		var rows := [[], [], []]
		var center := Vector3.ZERO
		var pace := INF
		var spacing := 1.9
		var count := 0
		for i in ids.size():
			var unit: Dictionary = w.entities[ids[i]]
			var role: String = unit["role"]
			if role == "air" or (role == "naval") != sea:
				continue
			if not queued or unit.state != "move":
				unit.erase("march")
				unit.erase("unload_on_arrival")
				unit.erase("beach")
			var rank := 0 if role == "armor" else (2 if role in ["siege", "support"] else 1)
			if sea:
				rank = 2 if unit.type in w.CARRIERS or w.TRANSPORTS.has(unit.type) else 0
			rows[rank].append(i)
			center += unit.pos
			count += 1
			pace = minf(pace, unit.speed)
			spacing = maxf(spacing, w.naval_sys._ship_length(unit.type) + 2.0 if sea else _body_radius(unit) * 2.7)
		if count < 2:
			if count == 1:
				for row in rows:
					if not row.is_empty():
						slots[row[0]] = goal
			continue
		var forward := (goal - center / count) * Vector3(1, 0, 1)
		forward = forward.normalized() if forward.length() > 0.1 else Vector3.FORWARD
		var side := Vector3(-forward.z, 0, forward.x)
		var width := ceili(sqrt(float(count)))
		var lines := []
		for row in rows:
			row.sort_custom(func(a, b): return side.dot(w.entities[ids[a]].pos) < side.dot(w.entities[ids[b]].pos))
			for j in range(0, row.size(), width):
				lines.append(row.slice(j, j + width))
		var leader: int = ids[lines[0][0]]
		for j in lines.size():
			var line: Array = lines[j]
			for k in line.size():
				var i: int = line[k]
				var offset := forward * ((lines.size() - 1) * 0.5 - j) + side * (k - (line.size() - 1) * 0.5)
				var point := goal + offset * spacing
				point.y = w.SEA_LEVEL if sea else w._terrain_height(point.x, point.z)
				if not sea and w.navigation != null and not w.navigation.is_walkable(point):
					point = w.navigation.walkable_goal(point)
				slots[i] = point
				w.entities[ids[i]]["march"] = {"pace": pace, "leader": leader}
	return slots


func _march_speed(unit: Dictionary) -> float:
	var speed: float = unit.speed
	var march: Dictionary = unit.get("march", {})
	if march.is_empty() or unit.state not in ["move", "attack_move", "patrol"]:
		return speed
	var lead: Dictionary = w.entities.get(march.leader, {})
	if lead.is_empty() or lead.get("march", {}).get("leader") != march.leader or lead.state != unit.state:
		return speed
	if lead.id == unit.id:
		return minf(speed, march.pace)
	# Die Reststrecke zum eigenen Platz regelt den Abstand zur Spitze.
	var gap: float = unit.pos.distance_to(unit.target) - lead.pos.distance_to(lead.target)
	return minf(speed, march.pace * clampf(1.0 + gap * 0.09, 0.32, 1.35))


func _ground_pace(unit: Dictionary, delta: float) -> float:
	unit["terrain_cd"] = float(unit.get("terrain_cd", 0.0)) - delta
	if unit.terrain_cd <= 0.0:
		unit.terrain_cd = 0.27
		var pos: Vector3 = unit.pos
		var path: Array = unit.get("path", [])
		var ahead: Vector3 = path[0] if not path.is_empty() else unit.target
		var dir := ((ahead - pos) * Vector3(1, 0, 1)).normalized()
		var probe := pos + dir * 2.0
		var slope := absf(w._terrain_height(probe.x, probe.z) - pos.y) / 2.0
		var heavy: bool = unit.role in ["armor", "siege"]
		var factor := clampf(1.0 - slope * (1.3 if heavy else 0.8), 0.45, 1.0)
		if pos.y < w.SEA_LEVEL + 0.85:
			factor *= 0.58 if heavy else 0.78
		# An gemeinsamen Zwischenzielen hinter dem Vordermann einfaedeln.
		if path.size() > 1 and unit.has("march"):
			for id in w._seek_candidates(pos, 6.0):
				var other: Dictionary = w.entities.get(id, {})
				if other.get("march", {}).get("leader") != unit.march.leader or other.get("id") == unit.id:
					continue
				var diff: Vector3 = other.pos - pos
				var along := diff.dot(dir)
				var gap := _body_radius(unit) + _body_radius(other)
				if along > 0.1 and along < gap + 1.0 and diff.cross(dir).length() < gap:
					factor *= 0.35
					break
		unit["terrain_factor"] = factor
	return unit.terrain_factor


func _formation_slots(center: Vector3, count: int) -> Array[Vector3]:
	"""Verteilt Ziele in einem Raster, damit Einheiten sich nicht stapeln."""
	var slots: Array[Vector3] = []
	if count <= 1:
		slots.append(center)
		return slots
	var columns := int(ceil(sqrt(float(count))))
	var spacing := 1.9
	var row := 0
	var column := 0
	for index in range(count):
		row = index / columns
		column = index % columns
		var offset_x := (float(column) - (float(columns) - 1.0) * 0.5) * spacing
		var rows := int(ceil(float(count) / float(columns)))
		var offset_z := (float(row) - (float(rows) - 1.0) * 0.5) * spacing
		var point := center + Vector3(offset_x, 0.0, offset_z)
		point.y = w._terrain_height(point.x, point.z)
		slots.append(point)
	return slots


# So viele Mikrosekunden je Bild duerfen neue Wege kosten
const PATH_TIME := 5000
var path_frame := -1
var path_used := 0


func _start_path(entity: Dictionary, goal: Vector3) -> void:
	"""Berechnet einen Pfad um Wasser und Gebaeude herum."""
	var empty: Array[Vector3] = []
	# Schiffe fahren geradeaus, Flugzeuge brauchen keinen Weg
	if w.navigation != null and String(entity.get("role", "")) == "naval":
		entity["path"] = w.navigation.find_water_path(entity["pos"], goal, w.naval_sys._clearance(entity))
		return
	if w.navigation == null or String(entity.get("role", "")) == "air":
		entity["path"] = empty
		return
	# Brechen viele zugleich auf, planen die letzten erst in den naechsten Bildern (_move_entity)
	if path_frame != w.frame_count:
		path_frame = w.frame_count
		path_used = 0
	if path_used > PATH_TIME:
		entity["path"] = empty
		entity["path_wait"] = true
		return
	entity.erase("path_wait")
	var began := Time.get_ticks_usec()
	entity["path"] = w.navigation.find_path(entity["pos"], goal)
	path_used += Time.get_ticks_usec() - began


func _wander_animals(delta: float) -> void:
	var hunted: Dictionary = w.hunted
	w.wander_slice = (w.wander_slice + 1) % 4
	delta *= 4.0
	for id in w.animal_ids.keys():
		if int(id) % 4 != w.wander_slice:
			continue
		var node: Dictionary = w.nodes.get(id, {})
		if not node.has("animal") or node.has("dead"):
			continue
		if not node.has("home"):
			node["home"] = node["pos"]
			node["rest"] = w.rng.randf_range(0.2, 2.5)
		var target: Vector3 = node.get("goal", node["pos"])
		var way := Vector3(target.x - node["pos"].x, 0.0, target.z - node["pos"].z)
		if hunted.has(id):
			node["goal"] = node["pos"]
		elif way.length() < 0.15:
			node["rest"] = float(node["rest"]) - delta
			if float(node["rest"]) <= 0.0:
				node["rest"] = w.rng.randf_range(0.5, 3.5)
				for attempt in range(14):
					# Erst weite Wege versuchen, im Dickicht immer kuerzere
					var reach := 5.0 if attempt < 6 else 2.0
					var from: Vector3 = node["home"] if attempt < 6 else node["pos"]
					var next: Vector3 = from + Vector3(w.rng.randf_range(-reach, reach), 0.0, w.rng.randf_range(-reach, reach))
					if _walk_clear(id, node["pos"], next):
						node["goal"] = next
						break
		else:
			var step := way.normalized() * minf(0.9 * delta, way.length())
			var pos: Vector3 = node["pos"] + step
			pos.y = w._terrain_height(pos.x, pos.z)
			# Inzwischen verbaut? Dann stehen bleiben und spaeter neu suchen
			if w.navigation != null and not w.navigation.is_walkable(pos):
				node["goal"] = node["pos"]
			else:
				node["pos"] = pos


func _walk_clear(animal_id: int, from: Vector3, to: Vector3) -> bool:
	"""Gerader Weg ohne Wasser, Gebaeude, Baeume, Felsen oder andere Tiere."""
	var start := Vector2(from.x, from.z)
	var goal := Vector2(to.x, to.z)
	var steps := int(ceil(start.distance_to(goal) / 0.8))
	for index in range(1, steps + 1):
		var point := start.lerp(goal, float(index) / float(steps))
		var height := w._terrain_height(point.x, point.y)
		if height < w.SEA_LEVEL + 0.4 or (w.navigation != null and not w.navigation.is_walkable(Vector3(point.x, height, point.y))):
			return false
	for other_id in w._nodes_near((from.x + to.x) * 0.5, (from.z + to.z) * 0.5, start.distance_to(goal) * 0.5 + 1.5):
		if other_id == animal_id:
			continue
		var other: Vector3 = w.nodes[other_id]["pos"]
		var spot := Vector2(other.x, other.z)
		var closest := Geometry2D.get_closest_point_to_segment(spot, start, goal)
		# Was direkt am Startpunkt liegt, darf verlassen werden
		if closest.distance_to(spot) < 1.2 and closest.distance_to(start) > 0.5:
			return false
	return true
