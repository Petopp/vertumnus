extends RefCounted
# Ausgelagert aus world.gd (Version 0.1.5). Zugriff auf den Weltzustand ueber `w`.

var w: GameWorld

const CivBonus := preload("res://scripts/game/civ_bonus.gd")


func _init(world: GameWorld) -> void:
	w = world


func _fish_visual(id: int, node: Dictionary) -> void:
	"""Kleiner Schwarm, der dicht unter der Oberflaeche kreist, mit Wellenring."""
	var school := Node3D.new()
	school.position = node["pos"]
	var body := SphereMesh.new()
	body.radius = 0.5
	body.height = 1.0
	body.radial_segments = 8
	body.rings = 4
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.72, 0.80, 0.86)
	skin.metallic = 0.5
	skin.roughness = 0.35
	var circle := Node3D.new()
	circle.name = "Circle"
	school.add_child(circle)
	for index in range(7):
		var angle := TAU * index / 7.0
		var fish := MeshInstance3D.new()
		fish.mesh = body
		fish.material_override = skin
		fish.scale = Vector3(0.28, 0.2, 0.95)
		fish.position = Vector3(cos(angle), 0.06, sin(angle)) * Vector3(1.4 + index % 3 * 0.5, 1.0, 1.4 + index % 3 * 0.5)
		fish.rotation.y = -angle
		circle.add_child(fish)
		var tail := MeshInstance3D.new()
		var fin := BoxMesh.new()
		fin.size = Vector3(0.9, 0.12, 0.3)
		tail.mesh = fin
		tail.material_override = skin
		tail.position = Vector3(0.0, 0.0, -0.58)
		fish.add_child(tail)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.6
	torus.outer_radius = 2.8
	ring.mesh = torus
	ring.scale.y = 0.1
	var foam := StandardMaterial3D.new()
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam.albedo_color = Color(1.0, 1.0, 1.0, 0.35)
	ring.material_override = foam
	ring.position.y = 0.06
	school.add_child(ring)
	w.visual_root.add_child(school)
	w.node_visuals[id] = {"root": school}


func _animate_fish(delta: float) -> void:
	var swell := sin(Time.get_ticks_msec() * 0.002)
	for id in w.fish_ids.keys():
		if not w.node_visuals.has(id):
			w.fish_ids.erase(id)
			continue
		var school: Node3D = w.node_visuals[id]["root"]
		if not school.visible:
			continue
		var circle: Node3D = school.get_node("Circle")
		circle.rotation.y += delta * 0.9
		circle.position.y = swell * 0.07


func _is_fishing_boat(entity: Dictionary) -> bool:
	return String(entity.get("role", "")) == "naval" and String(entity.get("type", "")).contains("fishing")


func _nearest_fish(entity: Dictionary, limit: float) -> int:
	var from: Vector3 = entity["pos"]
	var best := 0
	var best_distance := limit
	for id in w.fish_ids.keys():
		if w.nodes.has(id) and float(w.nodes[id]["amount"]) > 0.0 and from.distance_to(w.nodes[id]["pos"]) < best_distance \
				and w.navigation.same_water(from, w.nodes[id]["pos"], _clearance(entity)):
			best_distance = from.distance_to(w.nodes[id]["pos"])
			best = id
	return best


func _start_fishing(entity: Dictionary, node_id: int) -> void:
	entity["state"] = "fish"
	entity["gather_node"] = node_id
	entity["target"] = w.nodes[node_id]["pos"]
	w.move_sys._start_path(entity, entity["target"])


func _simulate_fishing(id: int, entity: Dictionary, delta: float) -> void:
	var node_id := int(entity.get("gather_node", 0))
	if String(entity["state"]) == "fish":
		if not w.nodes.has(node_id):
			var next := _nearest_fish(entity, 90.0)
			if next > 0:
				_start_fishing(entity, next)
			elif float(entity.get("carry", 0.0)) > 0.0:
				_return_catch(entity)
			else:
				entity["state"] = "idle"
			return
		if entity["pos"].distance_to(w.nodes[node_id]["pos"]) > _ship_length(String(entity["type"])) * 0.5 + 4.0:
			# Naeher geht es nicht heran: vom Ufer aus reicht das Netz noch etwas weiter, sonst ist der Schwarm unerreichbar
			if not w.move_sys._move_entity(id, entity, entity["target"], delta, 3.0):
				return
			if entity["pos"].distance_to(w.nodes[node_id]["pos"]) > _ship_length(String(entity["type"])) * 0.5 + 14.0:
				entity["state"] = "idle"
				entity["gather_node"] = 0
				return
		var node: Dictionary = w.nodes[node_id]
		var take := minf(delta * 3.5 * (1.0 + CivBonus.value(w._civ_of(int(entity["owner"])), "economy", "fish")), float(node["amount"]))
		if not w.infinite_resources:
			node["amount"] = float(node["amount"]) - take
		entity["carry"] = float(entity.get("carry", 0.0)) + take
		if float(node["amount"]) <= 0.0:
			w.economy_sys._remove_node(node_id)
		if float(entity["carry"]) >= 40.0:
			_return_catch(entity)
		return
	var harbor: Dictionary = w.entities.get(int(entity.get("harbor", 0)), {})
	if harbor.is_empty():
		_return_catch(entity)
		return
	if entity["pos"].distance_to(harbor["pos"]) > _ship_length(String(entity["type"])) * 0.5 + 14.0:
		if not w.move_sys._move_entity(id, entity, entity["target"], delta, 2.0):
			return
	var owner := int(entity["owner"])
	if w.players.has(owner):
		w.economy_sys.credit(owner, "food", int(entity.get("carry", 0.0)))
	entity["carry"] = 0.0
	var next := node_id if w.nodes.has(node_id) else _nearest_fish(entity, 90.0)
	if next > 0:
		_start_fishing(entity, next)
	else:
		entity["state"] = "idle"


func _home_harbor(entity: Dictionary) -> int:
	"""Naechster eigener Hafen oder Werft, sonst 0."""
	var best := 0
	var best_distance := 1.0e9
	for id in w.entities.keys():
		var other: Dictionary = w.entities[id]
		if String(other.get("type", "")) in ["dock", "naval_yard"] and int(other.get("owner", -1)) == int(entity["owner"]) and float(other.get("build_progress", 1.0)) >= 1.0:
			var distance: float = entity["pos"].distance_to(other["pos"])
			if distance < best_distance:
				best_distance = distance
				best = id
	return best


func _return_catch(entity: Dictionary) -> void:
	"""Zum naechsten eigenen Hafen oder zur Werft fahren."""
	var best := _home_harbor(entity)
	if best == 0:
		entity["state"] = "idle"
		if int(entity["owner"]) == w.local_id:
			w._show_message(Loc.t("Zum Abliefern wird ein Hafen gebraucht"))
		return
	entity["state"] = "fish_return"
	entity["harbor"] = best
	entity["target"] = w.navigation.nearest_water(w.entities[best]["pos"], _clearance(entity), entity["pos"])
	w.move_sys._start_path(entity, entity["target"])


func _is_air_transport(entity: Dictionary) -> bool:
	return String(entity.get("type", "")) in w.AIR_TRANSPORTS


func _boarding_spot(ship: Dictionary, from: Vector3) -> Vector3:
	"""Wohin Fahrgaeste laufen: ans Ufer beim Schiff bzw. unter den Hubschrauber."""
	if not _is_air_transport(ship):
		return _shore_towards(ship["pos"], from)
	var under := Vector3(ship["pos"].x, 0.0, ship["pos"].z)
	under.y = w._terrain_height(under.x, under.z)
	if under.y > w.SEA_LEVEL + 0.4 and w.navigation.is_walkable(under):
		return under
	return from


func _meeting_point(ship: Dictionary, near: Vector3) -> Vector3:
	if _is_air_transport(ship):
		return Vector3(near.x, w._terrain_height(near.x, near.z), near.z)
	return w.navigation.nearest_water(near, _clearance(ship), ship["pos"])


func _can_board(entity: Dictionary) -> bool:
	return String(entity.get("kind", "")) == "unit" and not String(entity.get("role", "")) in ["naval", "air"]


func _shore_towards(ship: Vector3, from: Vector3) -> Vector3:
	"""Erste begehbare Stelle vom Schiff aus in Richtung 'from'."""
	var way := Vector3(from.x - ship.x, 0.0, from.z - ship.z)
	var direction := way.normalized()
	for step in range(1, int(way.length()) + 1):
		var probe := ship + direction * float(step)
		if w._terrain_height(probe.x, probe.z) > w.SEA_LEVEL + 0.35:
			probe = ship + direction * float(step + 1)
			return Vector3(probe.x, w._terrain_height(probe.x, probe.z), probe.z)
	return from


func _apply_board(owner: int, ids: Array, ship_id: int) -> void:
	var ship: Dictionary = w.entities.get(ship_id, {})
	if int(ship.get("owner", -1)) != owner or not w.TRANSPORTS.has(String(ship.get("type", ""))):
		return
	var center := Vector3.ZERO
	var count := 0
	for raw_id in w.workshop_sys.release(owner, ids):
		var entity: Dictionary = w.entities.get(int(raw_id), {})
		if int(entity.get("owner", -1)) != owner or not _can_board(entity):
			continue
		center += entity["pos"]
		count += 1
		entity["state"] = "board"
		entity["target_id"] = ship_id
		var spot := _boarding_spot(ship, entity["pos"])
		entity["target"] = spot
		w.move_sys._start_path(entity, spot)
	if count == 0:
		return
	# Das Schiff kommt den Wartenden entgegen
	center /= float(count)
	if _is_air_transport(ship) or ship["pos"].distance_to(center) > _ship_length(String(ship["type"])) * 0.5 + 12.0:
		ship["state"] = "move"
		ship["target"] = _meeting_point(ship, center)
		w.move_sys._start_path(ship, ship["target"])


func _simulate_boarding(id: int, entity: Dictionary, delta: float) -> void:
	var ship: Dictionary = w.entities.get(int(entity.get("target_id", 0)), {})
	if ship.is_empty():
		entity["state"] = "idle"
		return
	var reach := 5.0 if _is_air_transport(ship) else _ship_length(String(ship["type"])) * 0.5 + 22.0
	var flat := Vector2(entity["pos"].x - ship["pos"].x, entity["pos"].z - ship["pos"].z).length()
	if flat <= reach:
		var cargo: Array = ship.get("cargo", [])
		if cargo.size() >= int(w.TRANSPORTS[String(ship["type"])]):
			entity["state"] = "idle"
			if int(entity["owner"]) == w.local_id:
				w._show_message(Loc.t("Transportschiff ist voll"))
			return
		entity["state"] = "idle"
		entity["target_id"] = 0
		cargo.append(entity)
		ship["cargo"] = cargo
		w.entities.erase(id)
		if w.entity_visuals.has(id):
			(w.entity_visuals[id]["root"] as Node3D).queue_free()
			w.entity_visuals.erase(id)
		w.selected.erase(id)
		if int(ship["owner"]) == w.local_id:
			w._show_message(Loc.t("%d von %d an Bord") % [cargo.size(), int(w.TRANSPORTS[String(ship["type"])])])
		return
	if w.move_sys._move_entity(id, entity, entity["target"], delta, 0.6):
		# Am Ufer: auf das Schiff warten und naeher heran, falls es sich bewegt hat
		if String(ship.get("state", "idle")) == "idle":
			ship["state"] = "move"
			ship["target"] = _meeting_point(ship, entity["pos"])
			w.move_sys._start_path(ship, ship["target"])
		var spot := _boarding_spot(ship, entity["pos"])
		if spot.distance_to(entity["target"]) > 2.0:
			entity["target"] = spot
			w.move_sys._start_path(entity, spot)


func _landing_spot(ship: Dictionary) -> Variant:
	if _is_air_transport(ship):
		var below: Vector3 = ship["pos"]
		below.y = w._terrain_height(below.x, below.z)
		if below.y > w.SEA_LEVEL + 0.45 and w.navigation.is_walkable(below):
			return below
	var reach := _ship_length(String(ship["type"])) * 0.5 + 24.0
	var distance := 3.0
	var best: Variant = null
	var cost := INF
	var goal: Vector3 = ship.get("beach", ship.pos)
	var region: int = w.navigation.land_region(goal)
	while distance <= reach:
		for k in range(32):
			var probe: Vector3 = ship["pos"] + Vector3(cos(TAU * k / 32.0), 0.0, sin(TAU * k / 32.0)) * distance
			if w._terrain_height(probe.x, probe.z) > w.SEA_LEVEL + 0.45 and w.navigation.is_walkable(probe):
				if region > 0 and w.navigation.land_region(probe) != region:
					continue
				var score := distance + probe.distance_to(goal) * 0.92
				if score < cost:
					cost = score
					best = Vector3(probe.x, w._terrain_height(probe.x, probe.z), probe.z)
		distance += 2.0
	return best


func _unload(owner: int, ship_id: int) -> void:
	var ship: Dictionary = w.entities.get(ship_id, {})
	var cargo: Array = ship.get("cargo", [])
	if int(ship.get("owner", -1)) != owner or cargo.is_empty():
		return
	var spot = _landing_spot(ship)
	ship.erase("beach")
	if spot == null:
		if owner == w.local_id:
			w._show_message(Loc.t("Hier kann nicht abgesetzt werden") if _is_air_transport(ship) else Loc.t("Näher an die Küste fahren"))
		return
	var inland: Vector3 = (spot - ship["pos"]) * Vector3(1.0, 0.0, 1.0)
	inland = inland.normalized() if inland.length() > 0.5 else Vector3.RIGHT
	var side := Vector3(-inland.z, 0.0, inland.x)
	var remaining := []
	var landed := []
	# Auch Truppen beruecksichtigen, die ein anderer Transporter gerade abgesetzt hat.
	for nearby in w.entities.values():
		if nearby.get("kind") == "unit" and nearby.get("role") not in ["naval", "air"] and nearby.pos.distance_squared_to(spot) < 900.0:
			landed.append(nearby)
	var region: int = w.navigation.land_region(spot)
	for entity in cargo:
		var place: Vector3 = spot
		var found := false
		for i in 100:
			var lane := (i % 9 + 1) / 2 * (-1 if (i % 9) % 2 else 1)
			place = spot + inland * (1.0 + (i / 9) * 2.0) + side * lane * 1.9
			if not w.navigation.is_walkable(place) or w.navigation.land_region(place) != region or w._terrain_height(place.x, place.z) <= w.SEA_LEVEL + 0.4:
				continue
			found = true
			for other in landed:
				if Vector2(other.pos.x - place.x, other.pos.z - place.z).length() < w.move_sys._body_radius(entity) + w.move_sys._body_radius(other) + 0.3:
					found = false
					break
			if found:
				break
		if not found:
			remaining.append(entity)
			continue
		landed.append(entity)
		place.y = w._terrain_height(place.x, place.z)
		entity["pos"] = place
		entity["target"] = place
		entity["state"] = "idle"
		entity["path"] = []
		var id := int(entity["id"])
		w.entities[id] = entity
		w._create_entity_visual(id, entity)
	ship["cargo"] = remaining
	if owner == w.local_id:
		w._show_message(Loc.t("Ausgeladen") if remaining.is_empty() else Loc.t("Kein Platz am Ufer"))


func _apply_unload(owner: int, ids: Array, point: Variant) -> void:
	var berth := 0
	for raw_id in ids:
		var ship: Dictionary = w.entities.get(int(raw_id), {})
		if int(ship.get("owner", -1)) != owner or not w.TRANSPORTS.has(String(ship.get("type", ""))):
			continue
		if point == null:
			_unload(owner, int(raw_id))
		else:
			# Erst an die Kueste fahren, dann ausladen
			ship["state"] = "move"
			ship["beach"] = point
			ship["waypoints"] = []
			ship.erase("march")
			var coast := w._nearest_water(point) if not _is_air_transport(ship) else Vector3.ZERO
			var normal := ((coast - (point as Vector3)) * Vector3(1, 0, 1)).normalized()
			if normal.is_zero_approx():
				normal = Vector3.RIGHT
			var lane := ((berth + 1) / 2) * (1 if berth % 2 else -1)
			coast += Vector3(-normal.z, 0, normal.x) * lane * (_ship_length(ship.type) + 1.0)
			ship["target"] = _meeting_point(ship, point) if _is_air_transport(ship) else w.navigation.nearest_water(coast, _clearance(ship), ship["pos"])
			berth += 1
			ship["unload_on_arrival"] = true
			w.move_sys._start_path(ship, ship["target"])


func _ship_length(type_id: String) -> float:
	return w._vehicle_length(type_id, String(GameData.unit_models.get(type_id, ["nav_"])[0]))


func _guard_fleet(owner: int, ids: Array, flagship: int) -> void:
	var ship: Dictionary = w.entities.get(flagship, {})
	if ship.get("owner") != owner or ship.get("role") != "naval":
		return
	var index := 0
	for id in ids:
		var guard: Dictionary = w.entities.get(id, {})
		if id == flagship or guard.get("owner") != owner or guard.get("role") != "naval" or guard.attack <= 0:
			continue
		var gap := _clearance(ship) + _clearance(guard) + 2.0
		guard["guard_offset"] = Vector3((-1 if index % 2 else 1) * gap * 0.75, 0, gap * (0.65 - floorf(index / 2.0)))
		guard["flagship"] = flagship
		guard.state = "guard"
		guard.erase("march")
		guard.erase("reach_for")
		guard.target_id = 0
		guard.path = []
		guard.erase("hold")
		index += 1


func _guard_step(unit: Dictionary, delta: float) -> void:
	var ship: Dictionary = w.entities.get(unit.flagship, {})
	if ship.is_empty():
		unit.state = "idle"
		return
	var offset: Vector3 = unit.guard_offset.rotated(Vector3.UP, ship.get("heading", 0.0))
	var station: Vector3 = ship.pos + offset
	if _hull_on_land(station, ship.get("heading", 0.0), _ship_length(unit.type)) > 0:
		station = ship.pos - offset
	if w._scan_due(unit.id, unit, delta):
		var foe := w.combat_sys._find_enemy(unit, maxf(unit.range, 12.0), [])
		unit.target_id = foe if unit.pos.distance_to(station) < 18.0 else 0
	var threat: Dictionary = w.entities.get(unit.target_id, {})
	if not threat.is_empty() and w.combat_sys._can_attack_target(unit, threat) and unit.pos.distance_to(threat.pos) <= unit.range + 0.5:
		w.combat_sys._attack_state(unit.id, unit, delta)
		return
	unit.engaged = false
	if unit.target.distance_to(station) > 3.0 or not unit.has("reach_for"):
		unit.target = station
		w.move_sys._start_path(unit, station)
	w.move_sys._move_entity(unit.id, unit, unit.target, delta, 3.0)


func _move_ship(id: int, entity: Dictionary, target: Vector3, delta: float, stop: float) -> bool:
	"""Schiffe folgen dem Seeweg, drehen traege und nehmen nur langsam Fahrt auf."""
	var type_id := String(entity.get("type", ""))
	var length := _ship_length(type_id)
	var pos: Vector3 = entity["pos"]
	var path: Array = entity.get("path", [])
	while not path.is_empty() and Vector2(path[0].x - pos.x, path[0].z - pos.z).length() < maxf(3.5, length * 0.4):
		path.remove_at(0)
	entity["path"] = path
	var goal: Vector3 = path[0] if not path.is_empty() else target
	var rest := Vector2(target.x - pos.x, target.z - pos.z).length()
	# Ziel zu nah am Land: an der naechsten Stelle mit genug Platz halten
	if entity.get("reach_for") != target:
		entity["reach_for"] = target
		entity["reach_at"] = w.navigation.nearest_water(target, _clearance(entity), pos)
	var reachable: Vector3 = entity["reach_at"]
	if reachable != target:
		rest = Vector2(reachable.x - pos.x, reachable.z - pos.z).length()
		if path.is_empty():
			goal = reachable
	if rest <= maxf(stop, maxf(2.5, length * 0.3)):
		entity["speed_now"] = 0.0
		entity["turn_now"] = 0.0
		return true
	var visual: Dictionary = w.entity_visuals.get(id, {})
	var heading := float(entity.get("heading", (visual["root"] as Node3D).rotation.y if not visual.is_empty() else 0.0))
	var error := wrapf(atan2(goal.x - pos.x, goal.z - pos.z) - heading, -PI, PI)
	var rate := clampf(10.0 / length, 0.28, 1.2)
	var turn := move_toward(float(entity.get("turn_now", 0.0)), clampf(error * 1.5, -rate, rate), rate * delta * 1.6)
	heading += turn * delta
	var wanted := w.move_sys._march_speed(entity) * clampf(cos(error), 0.04, 1.0)
	var accel := clampf(29.0 / length, 0.65, 3.5)
	var brake := accel * 1.45
	if path.size() <= 1:
		var runout := maxf(0.0, rest - maxf(stop, maxf(2.5, length * 0.3)))
		wanted = minf(wanted, sqrt(2.0 * brake * runout) + 0.15)
	var speed := move_toward(float(entity.get("speed_now", 0.0)), wanted, delta * (brake if wanted < float(entity.get("speed_now", 0.0)) else accel))
	var next := pos + Vector3(sin(heading), 0.0, cos(heading)) * speed * delta
	next.y = w.SEA_LEVEL
	var ahead := _hull_on_land(next, heading, length)
	if ahead > 0 and ahead > _hull_on_land(pos, heading, length):
		# Land voraus: auf der Stelle drehen und den Weg neu suchen
		speed = 0.0
		heading += clampf(error, -rate, rate) * delta
		next = pos
		if float(entity.get("replan", 0.0)) <= 0.0:
			entity["replan"] = 1.0
			w.move_sys._start_path(entity, target)
	entity["heading"] = heading
	entity["turn_now"] = turn
	entity["speed_now"] = speed
	entity["pos"] = next
	if not visual.is_empty():
		var node: Node3D = visual["root"]
		node.position = next
		node.rotation.y = heading
	return false


func _clearance(entity: Dictionary) -> float:
	return _ship_length(String(entity.get("type", ""))) * 0.5 + 1.0


func _hull_on_land(center: Vector3, heading: float, length: float) -> int:
	"""Wie viele Punkte des Rumpfs (Bug, Mitte, Heck) auf Land laegen."""
	# Weit draussen ist nur Wasser
	if maxf(absf(center.x), absf(center.z)) - length * 0.5 > w.COAST_END:
		return 0
	var along := Vector3(sin(heading), 0.0, cos(heading))
	var count := 0
	for share in [-0.46, -0.23, 0.0, 0.23, 0.46]:
		var probe: Vector3 = center + along * length * float(share)
		if w._terrain_height(probe.x, probe.z) > w.SEA_LEVEL - 0.2:
			count += 1
	return count


func _toggle_dive(owner: int, ids: Array) -> void:
	var any_up := ids.any(func(i): return String(w.entities.get(i, {}).get("type", "")) in w.SUBMARINES and not bool(w.entities[i].get("submerged", false)))
	for raw_id in ids:
		var entity: Dictionary = w.entities.get(int(raw_id), {})
		if int(entity.get("owner", -1)) == owner and String(entity.get("type", "")) in w.SUBMARINES:
			entity["submerged"] = any_up
