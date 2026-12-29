extends RefCounted
# Ausgelagert aus world.gd (Version 0.1.5). Zugriff auf den Weltzustand ueber `w`.

var w: GameWorld


func _init(world: GameWorld) -> void:
	w = world


func _turn_rate(entity: Dictionary) -> float:
	return float(w.TURN_RATES[w._air_class(String(entity["type"]))])


func _cruise_speed(entity: Dictionary) -> float:
	var type_id := String(entity["type"])
	var epoch := int(GameData.units[type_id].get("epoch", 11))
	var factor := clampf(1.0 + (epoch - 11) * 0.12, 0.85, 1.36)
	if w._air_class(type_id) != "fighter":
		factor *= 0.84
	elif type_id == "me_262":
		factor = 1.12
	return maxf(4.0, float(entity.get("speed", 8.0))) * w.PLANE_SPEED * factor


func _turn_radius(entity: Dictionary) -> float:
	return _cruise_speed(entity) / _turn_rate(entity)


func _flight_time(entity: Dictionary) -> float:
	var base := float(GameData.units.get(String(entity["type"]), {}).get("flight_time", 100.0))
	return base * (1.0 + w._civ_bonus(int(entity.get("owner", -1)), String(entity["type"]), "flight_time"))


func _slots(base: Dictionary) -> int:
	return w.CARRIER_SLOTS if String(base.get("type", "")) in w.CARRIERS else w.AIRPORT_SLOTS


func _based_at(base_id: int) -> int:
	"""Wie viele Flugzeuge diesem Flughafen oder Traeger gehoeren."""
	var count := 0
	for entity in w.entities.values():
		if int(entity.get("home", 0)) == base_id and w._is_plane(entity):
			count += 1
	return count


func _fits(plane_type: String, base: Dictionary) -> bool:
	return not String(base.get("type", "")) in w.CARRIERS or w._air_class(plane_type) == "fighter"


func _carrier_fighters(epoch: int) -> Array:
	var naval := w.CARRIER_PLANES.filter(func(i): return int(GameData.units[i].get("epoch", 1)) <= epoch and epoch <= int(GameData.units[i].get("last_epoch", 15)))
	if not naval.is_empty():
		return naval
	return GameData.units.keys().filter(func(i):
		var unit: Dictionary = GameData.units[i]
		return String(unit.get("role", "")) == "air" and float(unit.get("flight_time", 0.0)) > 0.0 and w._air_class(String(i)) == "fighter" and int(unit.get("epoch", 1)) <= epoch and epoch <= int(unit.get("last_epoch", 15)))


func _runway(airport: Dictionary) -> Dictionary:
	"""Bahnachse: der Hangar liegt am Ende in Richtung 'forward'."""
	var yaw := float(airport.get("yaw", 0.0))
	var size: Array = GameData.buildings.get("airport", {}).get("size", [10.0, 6.0, 26.0])
	if String(airport.get("type", "")) in w.CARRIERS:
		# Start und Landung in Fahrtrichtung ueber das Deck
		var heading := float(airport.get("heading", 0.0))
		var along := Vector3(sin(heading), 0.0, cos(heading))
		var length := w.naval_sys._ship_length(String(airport["type"]))
		return {"center": airport["pos"], "forward": along, "yaw": heading, "takeoff": along, "takeoff_yaw": heading,
			"half": length * 0.5, "deck": w.SEA_LEVEL + length * 0.09}
	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	return {"center": airport["pos"], "forward": forward, "yaw": yaw, "takeoff": -forward, "takeoff_yaw": yaw + PI,
		"half": float(size[2]) * 0.5, "deck": airport["pos"].y + 0.15}


func _hangared(airport_id: int) -> Array:
	return w.entities.keys().filter(func(i): return int(w.entities[i].get("home", 0)) == airport_id and String(w.entities[i].get("air_state", "")) == "hangar")


func _reserved_slots(base: Dictionary) -> int:
	var count := _based_at(int(base["id"]))
	for item in base.get("queue", []):
		if float(GameData.units.get(item, {}).get("flight_time", 0.0)) > 0.0:
			count += 1
	return count


func _free_airport(owner: int, from: Vector3, plane_type: String = "") -> int:
	var best := 0
	var best_distance := 1.0e9
	for id in w.entities.keys():
		var entity: Dictionary = w.entities[id]
		if not w._is_airbase(entity) or int(entity.get("owner", -1)) != owner:
			continue
		# Ausweichplatz nur auf Traegern, wenn es ein Jaeger sein darf
		if String(entity.get("type", "")) in w.CARRIERS and (plane_type.is_empty() or not _fits(plane_type, entity)):
			continue
		if _reserved_slots(entity) >= _slots(entity):
			continue
		var distance: float = entity["pos"].distance_to(from)
		if distance < best_distance:
			best_distance = distance
			best = id
	return best


func _park_plane(entity: Dictionary, airport_id: int) -> void:
	entity["home"] = airport_id
	entity["air_state"] = "hangar"
	entity["state"] = "idle"
	entity["pos"] = w.entities[airport_id]["pos"]
	entity["target_id"] = 0
	entity["lined"] = false
	entity["rally_patrol"] = false
	entity["speed_now"] = 0.0
	entity["turn_now"] = 0.0
	entity.erase("landing_pending")
	w._clear_wing(entity)
	entity.erase("hold")
	entity.erase("patrol_a")
	entity.erase("resume_move")


func _launch_active(home: int) -> bool:
	for plane in w.entities.values():
		if plane.get("home") == home and plane.get("air_state") == "takeoff" and float(plane.get("air_time", 0.0)) > 0.0:
			return true
	return false


func _landing_active(base: Dictionary) -> bool:
	var landing: Dictionary = w.entities.get(int(base.get("landing_id", 0)), {})
	return landing.get("air_state") == "land" and landing.get("home") == base.get("id")


func _launch(entity: Dictionary) -> void:
	if String(entity.get("air_state", "")) != "hangar":
		return
	var airport: Dictionary = w.entities.get(int(entity.get("home", 0)), {})
	if airport.is_empty() or float(entity.get("fuel", _flight_time(entity))) < _flight_time(entity) * 0.55:
		return
	# Starts erfolgen nacheinander, immer in Bahnrichtung aus dem Hangar heraus
	var wait := float(airport.get("runway_wait", 0.0))
	if _landing_active(airport):
		wait = maxf(wait, 0.1)
	airport["runway_wait"] = wait + 1.6
	var runway := _runway(airport)
	var start: Vector3 = runway["center"] - runway["takeoff"] * (float(runway["half"]) * 0.6)
	start.y = float(runway["deck"])
	entity["pos"] = start
	entity["heading"] = float(runway["takeoff_yaw"])
	entity["air_state"] = "takeoff"
	entity["air_time"] = -wait
	entity["roll_distance"] = 0.0
	entity["speed_now"] = 0.0
	entity["turn_now"] = 0.0
	entity["orbit"] = entity["pos"] + Vector3(sin(float(entity.get("heading", 0.0))), 0.0, cos(float(entity.get("heading", 0.0)))) * 40.0


func _air_rally(entity: Dictionary) -> Variant:
	"""Sammelpunkt des Heimatflughafens fuer diese Flugzeugklasse oder null."""
	var airport: Dictionary = w.entities.get(int(entity.get("home", 0)), {})
	return airport.get("air_rally", {}).get(w._air_class(String(entity["type"])))


func _simulate_plane(id: int, entity: Dictionary, delta: float) -> void:
	entity["attack_cd"] = maxf(0.0, float(entity.get("attack_cd", 0.0)) - delta)
	entity["nuke_cd"] = maxf(0.0, float(entity.get("nuke_cd", 0.0)) - delta)
	entity.erase("combat_lift")
	var mode := String(entity.get("air_state", ""))
	if mode == "":
		entity["fuel"] = _flight_time(entity)
		entity["air_state"] = "fly"
		entity["orbit"] = entity["pos"]
		mode = "fly"
	var full := _flight_time(entity)
	if mode == "hangar":
		# Im Hangar auftanken, neu bewaffnen und reparieren
		entity["fuel"] = minf(full, float(entity.get("fuel", full)) + full * delta / 10.0)
		var repair := float(entity.get("air_repair", 0.0)) + float(entity["max_hp"]) * delta / 12.0
		entity["hp"] = mini(int(entity["max_hp"]), int(entity["hp"]) + int(repair))
		entity["air_repair"] = fposmod(repair, 1.0)
		if w.entities.has(int(entity.get("home", 0))):
			entity["pos"] = w.entities[int(entity["home"])]["pos"]
		if not w.entities.has(int(entity.get("home", 0))):
			w._collect_dead([id], false)
		elif not bool(entity.get("grounded", false)) and float(entity["fuel"]) >= full and int(entity["hp"]) >= int(entity["max_hp"]):
			var rally = _air_rally(entity)
			if rally != null:
				_launch(entity)
				entity["state"] = "patrol"
				entity["target"] = rally
				entity["rally_patrol"] = true
		return

	var cruise := _cruise_speed(entity)
	var radius := _turn_radius(entity)
	var circle := maxf(w.ORBIT_RADIUS, radius * 1.3)
	var position: Vector3 = entity["pos"]
	if mode == "takeoff":
		var field: Dictionary = w.entities.get(int(entity.get("home", 0)), {})
		if field.is_empty():
			if float(entity.get("air_time", 0.0)) <= 0.0:
				w._collect_dead([id], false)
			else:
				entity["air_state"] = "fly"
			return
		var strip := _runway(field)
		if float(entity.get("air_time", 0.0)) <= 0.0 and _landing_active(field):
			entity["air_time"] = minf(-0.01, float(entity["air_time"]))
			return
		entity["air_time"] = float(entity.get("air_time", 0.0)) + delta
		var half := float(strip["half"])
		var roll := float(entity.get("roll_distance", maxf(0.0, (position - strip["center"]).dot(strip["takeoff"]) + half * 0.6)))
		var active_step := clampf(float(entity["air_time"]), 0.0, delta)
		var rolling := move_toward(float(entity.get("speed_now", 0.0)), cruise, cruise / 2.2 * active_step)
		roll += rolling * active_step
		entity["roll_distance"] = roll
		entity["speed_now"] = rolling
		var along := roll - half * 0.6
		var runway_pos: Vector3 = strip["center"] + strip["takeoff"] * along
		runway_pos.y = float(strip["deck"])
		entity["heading"] = strip["takeoff_yaw"]
		entity["pos"] = runway_pos
		_place_plane(id, entity)
		if along > float(strip["half"]) + 12.0:
			entity["air_state"] = "return" if bool(entity.get("landing_pending", false)) else "fly"
			entity.erase("landing_pending")
		return

	entity["fuel"] = float(entity.get("fuel", full)) - delta
	var home := int(entity.get("home", 0))
	if not w.entities.has(home):
		home = _free_airport(int(entity["owner"]), entity["pos"], String(entity["type"]))
		entity["home"] = home
		if mode == "land":
			entity["air_state"] = "return"
			mode = "return"
			entity["lined"] = false
	if mode != "return" and mode != "land" and home > 0:
		# Anflug mit Schleife einrechnen
		var needed: float = (entity["pos"].distance_to(w.entities[home]["pos"]) + w.APPROACH_LENGTH * 2.0 + radius * 9.0) / cruise + 9.0
		if float(entity["fuel"]) <= needed:
			entity["air_state"] = "return"
			mode = "return"
			entity["lined"] = false
			if int(entity["owner"]) == w.local_id and not bool(entity.get("rally_patrol", false)):
				w._show_message(Loc.t("%s: Treibstoff knapp, Rückflug") % GameData.unit_name(String(entity["type"])))
	if float(entity["fuel"]) <= 0.0:
		w._collect_dead([id])
		return

	var goal: Vector3
	var wanted_speed := cruise
	var agility := 1.0
	if mode in ["return", "land"] and home > 0:
		var runway := _runway(w.entities[home])
		var forward: Vector3 = runway["forward"]
		var half := float(runway["half"])
		var threshold: Vector3 = runway["center"] - forward * half
		# Abstand entlang der Bahnachse, negativ = noch vor dem Aufsetzpunkt
		var along: float = (entity["pos"] - threshold).dot(forward)
		var side: float = absf((entity["pos"] - threshold).dot(Vector3(forward.z, 0.0, -forward.x)))
		var facing := cos(float(entity.get("heading", 0.0)) - float(runway["yaw"]))
		var final_length := w.APPROACH_LENGTH + radius * 0.5
		if mode == "return":
			if not bool(entity.get("lined", false)):
				# Weit hinter den Anflugbeginn fliegen
				var far: Vector3 = threshold - forward * (final_length + radius * 2.0)
				goal = far
				wanted_speed = cruise * 0.7
				agility = 1.35
				if Vector2(far.x - position.x, far.z - position.z).length() < radius * 0.8:
					entity["lined"] = true
			else:
				goal = threshold + forward * (along + maxf(10.0, radius * 0.55))
				wanted_speed = cruise * 0.7
				agility = 1.6
				if along > -final_length and along < -8.0 and side < 4.0 and facing > 0.93:
					var base: Dictionary = w.entities[home]
					if not _landing_active(base) and not _launch_active(home):
						base["landing_id"] = id
						entity["air_state"] = "land"
					else:
						entity["lined"] = false
				elif along > -8.0:
					entity["lined"] = false
		else:
			# Auf der Mittellinie bleiben: ein Punkt voraus auf der Achse
			goal = threshold + forward * (along + 11.0)
			agility = clampf(1.0 / _turn_rate(entity), 1.8, 3.2)
			if along > -5.0 and (side > 6.0 or facing < 0.8):
				# Anflug verfehlt: durchstarten
				entity["air_state"] = "return"
				entity["lined"] = false
			elif along > half * 1.45:
				if _hangared(home).size() < _slots(w.entities[home]):
					_park_plane(entity, home)
					return
				entity["home"] = 0
				entity["air_state"] = "return"
				entity["lined"] = false
			wanted_speed = cruise * clampf(-along / w.APPROACH_LENGTH, 0.32, 0.75)
			if String(w.entities[home].get("type", "")) in w.CARRIERS:
				wanted_speed += maxf(0.0, float(w.entities[home].get("speed_now", 0.0)))
	else:
		var rally = _air_rally(entity) if bool(entity.get("rally_patrol", false)) else null
		if bool(entity.get("rally_patrol", false)):
			if rally == null:
				# Sammelpunkt entfernt: zurueck und im Flughafen parken
				entity["rally_patrol"] = false
				entity["air_state"] = "return"
				entity["lined"] = false
				return
			if String(entity.get("state", "idle")) != "attack":
				entity["state"] = "patrol"
				entity["target"] = rally
		var leader: Dictionary = w.entities.get(int(entity.get("wing_leader", 0)), {})
		if entity.has("wing_leader") and (leader.is_empty() or leader.get("air_state") in ["land", "return", "hangar"]):
			w._clear_wing(entity)
			leader = {}
		var escort := bool(entity.get("escort", false))
		var state := String(entity.get("state", "idle"))
		if state == "attack":
			var target: Dictionary = w.entities.get(int(entity.get("target_id", 0)), {})
			if escort and (target.get("role") != "air" or leader["pos"].distance_to(target["pos"]) > 36.0):
				entity["state"] = "idle"
				entity["target_id"] = 0
				state = "idle"
			if state == "attack" and (target.is_empty() or not w.combat_sys._can_attack_target(entity, target)):
				entity["pass_until"] = 0.0
				if escort:
					entity["state"] = "idle"
					entity["target_id"] = 0
				else:
					w.combat_sys._resume_patrol_or_idle(entity)
				state = String(entity["state"])
				if state == "idle" and rally != null:
					state = "patrol"
					entity["state"] = state
					entity["target"] = rally

		if state in ["idle", "patrol", "attack_move"] and not bool(entity.get("hold", false)) and w._scan_due(id, entity, delta):
			var near := w.combat_sys._find_enemy(entity, 22.0, [])
			if escort:
				var scout := entity.duplicate()
				scout["pos"] = leader["pos"]
				near = w.combat_sys._find_enemy(scout, 30.0, [])
				if near > 0 and w.entities[near].get("role") != "air":
					near = -1
			if near > 0:
				if state == "attack_move":
					entity["resume_move"] = entity["target"]
				entity["state"] = "attack"
				entity["target_id"] = near
				state = "attack"

		if state == "attack":
			var target: Dictionary = w.entities[int(entity["target_id"])]
			var offset: Vector3 = target["pos"] - position
			offset.y = 0.0
			var gap := offset.length()
			var heading := float(entity.get("heading", 0.0))
			var forward := Vector3(sin(heading), 0.0, cos(heading))
			var facing := forward.dot(offset.normalized())
			entity["orbit"] = target["pos"]
			if String(target.get("role", "")) == "air" and gap < 30.0:
				# Bei nahen Luftzielen auf unterschiedlichen Hoehen aneinander vorbeifliegen.
				var mutual: bool = target.get("air_state") == "fly" and target.get("state") == "attack" and int(target.get("target_id", 0)) == id
				var level := -5.0 if mutual and id > int(target["id"]) else 5.0
				entity["combat_lift"] = level * (1.0 - smoothstep(13.0, 30.0, gap))
			var passing := float(entity.get("pass_until", 0.0))
			if passing <= 0.0:
				var bombs := w.combat_sys._drops_bombs(entity, target)
				var reach := maxf(2.0, float(entity.get("range", 6.0)))
				if not bombs and String(target.get("role", "")) == "air":
					reach = maxf(reach, 5.0)
				elif String(target.get("kind", "")) == "building":
					reach += minf(w._footprint_radius(target), 4.0)
				if gap <= reach and facing >= (0.8 if bombs else 0.65) and float(entity["attack_cd"]) <= 0.0:
					w.combat_sys._queue_plane_shot(id, entity, target, gap, bombs)
					if bombs:
						passing = 1.1
				if gap < 2.0 or (facing < 0.0 and gap < radius * 0.6):
					passing = maxf(passing, 0.7)
			entity["pass_until"] = maxf(0.0, passing - delta)
			goal = position + forward * 20.0 if passing > 0.0 else target["pos"]
			if passing <= 0.0 and w._is_plane(target) and gap > 10.0:
				var course := float(target.get("heading", 0.0))
				goal += Vector3(sin(course), 0, cos(course)) * minf(gap * 0.35, float(target.get("speed_now", 0.0)) * 0.6)
			if not w.combat_sys._drops_bombs(entity, target) and facing < 0.7:
				wanted_speed *= 0.68
		else:
			var traveling := state in ["move", "attack_move"] or (state == "patrol" and rally == null)
			if traveling:
				var destination: Vector3 = entity["target"]
				var remaining := Vector2(destination.x - position.x, destination.z - position.z).length()
				if remaining < 3.0:
					var waypoints: Array = entity.get("waypoints", [])
					if state == "move" and not waypoints.is_empty():
						entity["target"] = waypoints.pop_front()
					elif state == "patrol" and entity.has("patrol_a"):
						var direction := -int(entity.get("patrol_dir", 1))
						entity["patrol_dir"] = direction
						entity["target"] = entity["patrol_b"] if direction > 0 else entity["patrol_a"]
					else:
						entity["orbit"] = destination
						entity["state"] = "idle"
						traveling = false
				goal = entity["target"]
			if not traveling:
				var center: Vector3 = rally if rally != null else entity.get("orbit", position)
				var away := Vector2(position.x - center.x, position.z - center.z)
				if away.length() < 0.5:
					var heading := float(entity.get("heading", 0.0))
					away = Vector2(sin(heading), cos(heading))
				var inward := clampf((away.length() - circle) / circle, -0.9, 1.0)
				var around := away.angle() + PI * 0.5 + inward * PI * 0.5
				goal = position + Vector3(cos(around), 0.0, sin(around)) * 12.0
			elif Vector2(goal.x - position.x, goal.z - position.z).length() < radius * 1.6:
				wanted_speed *= 0.58
				agility = 1.3

			if not leader.is_empty():
				var slot := w._wing_goal(entity, leader)
				var separation := Vector2(slot.x - position.x, slot.z - position.z).length()
				var pace := float(leader.get("speed_now", leader.get("speed", cruise)))
				if not w._is_plane(leader) and separation < 12.0:
					goal = slot + Vector3(cos(float(entity.get("heading", 0.0))), 0, -sin(float(entity.get("heading", 0.0)))) * 12.0
				else:
					goal = slot + Vector3(sin(float(leader.get("heading", 0.0))), 0, cos(float(leader.get("heading", 0.0)))) * 15.0
				var direction := Vector3(sin(float(leader.get("heading", 0.0))), 0, cos(float(leader.get("heading", 0.0))))
				var behind := (slot - position).dot(direction)
				wanted_speed = clampf(pace + behind * 0.8, cruise * 0.48, cruise * 1.35)
				agility = 1.8
				if not escort and leader.get("state") == "idle":
					entity["state"] = "idle"
					entity["waypoints"] = []
					entity["orbit"] = leader.get("orbit", slot)

	var way := Vector3(goal.x - entity["pos"].x, 0.0, goal.z - entity["pos"].z)
	var heading := float(entity.get("heading", atan2(way.x, way.z)))
	var error := wrapf(atan2(way.x, way.z) - heading, -PI, PI) if way.length() > 0.5 else 0.0
	# Drehrate weich aufbauen statt ruckartig umschalten
	var rate := _turn_rate(entity) * agility
	# Genau hinter der Maschine: eine Richtung beibehalten statt zu pendeln
	if absf(error) > 3.0 and absf(float(entity.get("turn_now", 0.0))) > 0.05:
		error = absf(error) * signf(float(entity["turn_now"]))
	var turn_now := move_toward(float(entity.get("turn_now", 0.0)), clampf(error * 1.4, -rate, rate), rate * 1.3 * delta)
	entity["turn_now"] = turn_now
	entity["speed_now"] = move_toward(float(entity.get("speed_now", cruise)), wanted_speed, cruise * 0.6 * delta)
	_move_plane(id, entity, heading + turn_now * delta, delta)


func _move_plane(id: int, entity: Dictionary, heading: float, delta: float) -> void:
	entity["heading"] = heading
	var pos: Vector3 = entity["pos"] + Vector3(sin(heading), 0.0, cos(heading)) * float(entity.get("speed_now", 0.0)) * delta
	var airport: Dictionary = w.entities.get(int(entity.get("home", 0)), {})
	var base := w.AIR_BASE
	if not airport.is_empty() and String(entity.get("air_state", "")) in ["takeoff", "land"]:
		base = float(_runway(airport)["deck"])
	pos.y = move_toward(float(entity["pos"].y), base, 3.0 * delta)
	entity["pos"] = pos
	_place_plane(id, entity)


func _place_plane(id: int, entity: Dictionary) -> void:
	var visual: Dictionary = w.entity_visuals.get(id, {})
	if visual.is_empty():
		return
	var root: Node3D = visual["root"]
	root.position = entity["pos"]
	root.rotation.y = float(entity.get("heading", 0.0))


func _animate_flight(delta: float) -> void:
	"""Hoehe und Nase aller Flugzeuge, auch beim Mitspieler."""
	w.drone_sys.hum(delta)
	for id in w.entity_visuals.keys():
		var entity: Dictionary = w.entities.get(id, {})
		if String(entity.get("role", "")) != "air":
			continue
		if w.drone_sys.is_drone(entity):
			w.drone_sys.animate(id, entity, delta)
			continue
		var figure: Node3D = w.entity_visuals[id].get("visual")
		if figure == null or not figure.has_method("set_flight"):
			continue
		var place: Vector3 = (w.entity_visuals[id]["root"] as Node3D).position
		var lift := w._air_lift(place.x, place.z)
		if not w._is_plane(entity):
			# Hubschrauber halten ihre Hoehe ueber dem Berg
			w.entity_visuals[id]["lift"] = lift
			if lift > 0.0 or float(figure.get("hover_shift")) != 0.0:
				figure.set("hover_shift", lift)
			continue
		var mode := String(entity.get("air_state", "fly"))
		var entry: Dictionary = w.entity_visuals[id]
		var current: float = entry.get("height", 0.4 if mode in ["hangar", "takeoff"] else w.CRUISE_HEIGHT)
		var goal := w.CRUISE_HEIGHT + float(entity.get("combat_lift", 0.0))
		var airport: Dictionary = w.entities.get(int(entity.get("home", 0)), {})
		var waiting := mode == "takeoff" and float(entity.get("air_time", 0.0)) <= 0.05
		if mode == "hangar" or waiting:
			goal = 0.4
			current = 0.4
			entry["pitch"] = 0.0
			var parked: Node3D = entry["root"]
			parked.position = entity.get("pos", parked.position)
			parked.rotation = Vector3(0.0, float(entity.get("heading", parked.rotation.y)), 0.0)
		elif mode in ["takeoff", "land"] and not airport.is_empty():
			var runway := _runway(airport)
			var offset: Vector3 = entity.get("pos", (entry["root"] as Node3D).position) - runway["center"]
			var half := float(runway["half"])
			if mode == "takeoff":
				# Am Boden rollen, erst gegen Bahnende abheben
				# Ab Bahnmitte steigen, kurz hinter dem Bahnende ueber den Daechern
				var beyond: float = offset.dot(runway["takeoff"])
				goal = 0.4 + (w.CRUISE_HEIGHT - 0.4) * clampf(beyond / (half + 10.0), 0.0, 1.0)
			else:
				# Gleitpfad: Hoehe sinkt gleichmaessig bis zum Aufsetzpunkt
				var before: float = -(offset.dot(runway["forward"]) + half * 0.5)
				goal = 0.4 + (w.CRUISE_HEIGHT - 0.4) * clampf(before / (half * 0.5 + 16.0), 0.0, 1.0)
		var next := lerpf(current, goal, minf(1.0, delta * 3.5)) if mode != "hangar" and not waiting else current
		next = move_toward(current, next, 11.0 * delta)
		entry["height"] = next
		# Nase folgt weich der Steig- oder Sinkrate
		lift *= clampf(next / w.CRUISE_HEIGHT, 0.0, 1.0)
		entry["lift"] = lift
		var ridge: float = lift + (w.map_shape.relief(place.x, place.z) if w.map_shape != null else 0.0)
		var climb: float = next - current + ridge - float(entry.get("ridge", ridge))
		entry["ridge"] = ridge
		var slope := clampf(climb / maxf(0.001, delta) * -0.06, -0.3, 0.22)
		var pitch := lerpf(float(entry.get("pitch", 0.0)), slope, minf(1.0, delta * 3.0))
		entry["pitch"] = pitch
		var turn := float(entity.get("turn_now", 0.0))
		var bank_goal := 0.0 if mode in ["takeoff", "hangar"] else clampf(-turn / _turn_rate(entity) * 0.42, -0.5, 0.5)
		var bank := lerpf(float(entry.get("bank", 0.0)), bank_goal, minf(1.0, delta * 3.0))
		entry["bank"] = bank
		figure.call("set_flight", next + lift, pitch, bank)
		var health_bar: Node3D = entry["health_root"]
		health_bar.position.y = 2.5 + next + lift
		w.effect_sys._damage_trail(entry, mode != "hangar" and float(entity["hp"]) < float(entity["max_hp"]) * 0.45)
		w.view_sys._apply_visibility(id, entity)


func _plane_order(entity: Dictionary) -> bool:
	"""False, wenn die Maschine gerade keine Befehle annimmt (Rueckflug mit wenig Treibstoff)."""
	if not w._is_plane(entity):
		return true
	var mode := String(entity.get("air_state", ""))
	if mode in ["return", "land"] and float(entity.get("fuel", 0.0)) < _flight_time(entity) * 0.3:
		return false
	_launch(entity)
	if entity.get("air_state") == "hangar":
		return false
	w._clear_wing(entity)
	if String(entity.get("air_state", "")) in ["land", "return"]:
		entity["air_state"] = "fly"
	entity["rally_patrol"] = false
	entity["grounded"] = false
	entity.erase("hold")
	entity["pass_until"] = 0.0
	entity.erase("landing_pending")
	entity.erase("resume_move")
	entity.erase("patrol_a")
	return true


func _land_planes(owner: int, ids: Array, airport_id: int) -> void:
	var base: Dictionary = w.entities.get(airport_id, {})
	if String(base.get("type", "")) == w.drone_sys.STATION and int(base.get("owner", -1)) == owner:
		w.drone_sys.recall(owner, ids, airport_id)
		return
	if not w._is_airbase(base) or int(base.get("owner", -1)) != owner:
		return
	for raw_id in ids:
		var entity: Dictionary = w.entities.get(int(raw_id), {})
		if int(entity.get("owner", -1)) != owner or not w._is_plane(entity) or entity.get("air_state") == "hangar":
			continue
		if not _fits(String(entity["type"]), base):
			continue
		var same_base := int(entity.get("home", 0)) == airport_id
		if not same_base and _reserved_slots(base) >= _slots(base):
			continue
		if entity.get("air_state") == "takeoff":
			# Erst die laufende Startsequenz abschliessen.
			if not same_base:
				continue
			entity["landing_pending"] = true
		else:
			entity["home"] = airport_id
			entity["air_state"] = "return"
		entity["lined"] = false
		entity["rally_patrol"] = false
		entity["grounded"] = true


func _set_air_rally(owner: int, airport_id: int, air_class: String, point: Variant) -> void:
	"""Sammelpunkt einer Flugzeugklasse setzen (point = null entfernt ihn)."""
	var airport: Dictionary = w.entities.get(airport_id, {})
	if not w._is_airbase(airport) or int(airport.get("owner", -1)) != owner:
		return
	var points: Dictionary = airport.get("air_rally", {}).duplicate()
	var classes: Array = w.AIR_CLASSES if air_class == "" else [air_class]
	for entry in classes:
		if point == null:
			points.erase(entry)
		else:
			points[entry] = point
	airport["air_rally"] = points
	for id in w.entities.keys():
		var plane: Dictionary = w.entities[id]
		if not w._is_plane(plane) or int(plane.get("home", 0)) != airport_id or not (w._air_class(String(plane["type"])) in classes):
			continue
		plane["grounded"] = false
		plane.erase("hold")
		# Maschinen in der Luft fliegen sofort zum neuen Punkt
		if point != null and String(plane.get("air_state", "")) == "fly":
			plane["rally_patrol"] = true


func _start_air_rally(air_class: String) -> void:
	w.air_rally_mode = air_class
	w._show_message(Loc.t("Sammelpunkt %s: Ziel anklicken (Klick auf den Flughafen entfernt ihn)") % Loc.t(w.AIR_CLASS_NAMES[air_class]))


func _place_air_rally(screen_pos: Vector2) -> void:
	var air_class := w.air_rally_mode
	w.air_rally_mode = ""
	var airports := w._selected_airbases()
	if airports.is_empty():
		return
	var clicked := w._entity_at(screen_pos)
	for airport in airports:
		if clicked == airport:
			w._order_air_rally(airport, air_class, null)
		else:
			w._order_air_rally(airport, air_class, w._ground_point(screen_pos))
	if airports.has(clicked):
		w._show_message(Loc.t("Sammelpunkt %s entfernt") % Loc.t(w.AIR_CLASS_NAMES[air_class]))
	else:
		w._show_message(Loc.t("Sammelpunkt %s gesetzt") % Loc.t(w.AIR_CLASS_NAMES[air_class]))


func _clear_air_rallies() -> void:
	for airport in w._selected_airbases():
		w._order_air_rally(airport, "", null)
	w._show_message(Loc.t("Alle Sammelpunkte entfernt: Flugzeuge kehren zurück und parken"))


func _launch_all(owner: int, airport_id: int) -> void:
	for id in _hangared(airport_id):
		if int(w.entities[id]["owner"]) == owner:
			w.entities[id]["grounded"] = false
			_launch(w.entities[id])
