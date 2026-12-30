extends RefCounted
# Drohnen: Akku, Landen und Laden an der Drohnenstation, Stoersender, Kamikazeangriff.
# Zugriff auf den Weltzustand ueber `w`. Akku = "fuel", Flugzustand = "air_state" (fly, return, docked), Station = "home":
# diese Felder werden im Mehrspieler und im Spielstand schon uebertragen.

var w: GameWorld

const STATION := "drone_station"
const CHARGER := "charging_pad"
const BASES := [STATION, CHARGER]
const JAMMER := "jammer"
const KAMIKAZE := "kamikaze_drone"
const INTERCEPTOR := "interceptor_drone"
const ATTACK := "attack_drone"
const SWARM := "swarm_drone"
const LASER := "laser_defense"
# Ein Schwarm ist eine Einheit aus so vielen kleinen Drohnen; jede traegt gleich viele Lebenspunkte
const SWARM_SIZE := 7
# Je fertige Station so viele Drohnen, insgesamt hoechstens MAX_DRONES je Spieler
const SLOTS := 6
const MAX_DRONES := 18
const CHARGE_TIME := 18.0
const FLY_HEIGHT := 14.0
const JAM_RADIUS := 14.0
# So lange haelt eine Kamikazedrohne die Stoerung aus
const JAM_CRASH := 1.3
# Reserve in Sekunden zusaetzlich zum Heimweg
const RESERVE := 5.0
const GUARD_RANGE := 24.0
# Landeplaetze vor der Station (Eingang +Z): drei auf dem Startdeck, drei davor am Boden
const PADS := [Vector3(-2.8, 0.55, 2.2), Vector3(0.0, 0.55, 2.2), Vector3(2.8, 0.55, 2.2),
	Vector3(-2.8, 0.05, 6.2), Vector3(0.0, 0.05, 6.2), Vector3(2.8, 0.05, 6.2)]
const CHARGER_PADS := [Vector3(-1.25, 0.2, 0.2), Vector3(1.25, 0.2, 0.2)]

# Je Simulationsschritt neu gesammelt (world.gd, _simulate)
var jammers: Array = []
var stations: Array = []
# Summen der Drohnen: hoechstens HUMS hoerbare Drohnen gleichzeitig, die naechsten zur Kamera
const HUMS := 4
const HUM_RANGE := 110.0
var hums: Dictionary = {}
var hum_wait := 0.0


func _init(world: GameWorld) -> void:
	w = world


func begin() -> void:
	jammers.clear()
	stations.clear()


func note(entity: Dictionary) -> void:
	if float(entity.get("build_progress", 1.0)) < 1.0:
		return
	if String(entity.get("type", "")) == JAMMER:
		jammers.append(entity)
	else:
		stations.append(entity)


func battery(type_id: String) -> float:
	"""Flugzeit in Sekunden; 0 = keine Drohne."""
	return float(GameData.units.get(type_id, {}).get("battery", 0.0))


func is_drone(entity: Dictionary) -> bool:
	return battery(String(entity.get("type", ""))) > 0.0


func is_docked(entity: Dictionary) -> bool:
	return String(entity.get("air_state", "")) == "docked" and is_drone(entity)


func swarm_count(entity: Dictionary) -> int:
	"""Wie viele kleine Drohnen des Schwarms noch fliegen."""
	return clampi(ceili(float(entity.get("hp", 0)) * SWARM_SIZE / maxf(1.0, float(entity.get("max_hp", 1)))), 0, SWARM_SIZE)


func swarm_damage(attacker: Dictionary, target: Dictionary, amount: int) -> int:
	"""Ein Einzelschuss holt nur eine kleine Drohne herunter, ein Laser zwei, Flaechenwaffen drei."""
	var each := float(target.get("max_hp", 1)) / SWARM_SIZE
	var hits := 1
	if String(attacker.get("type", "")) == LASER:
		hits = 2
	elif float(w._def_of(attacker).get("splash_radius", 0.0)) > 0.0:
		hits = 3
	return mini(amount, ceili(each * hits))


func can_shoot_down(attacker: Dictionary) -> bool:
	"""Fusssoldaten mit Gewehr, Maschinengewehr oder Laser treffen tief fliegende Drohnen, aber keine Flugzeuge."""
	return String(attacker.get("role", "")) in ["infantry", "ranged"] and String(w._def_of(attacker).get("weapon", "")).to_upper() in ["GUN", "LASER"]


func count(owner: int) -> int:
	"""Eigene Drohnen einschliesslich der bestellten."""
	var total := 0
	for entity in w.entities.values():
		if int(entity.get("owner", -1)) != owner:
			continue
		if is_drone(entity) and not w.courier_sys.is_courier(entity):
			total += 1
		elif String(entity.get("type", "")) == STATION:
			total += entity.get("queue", []).filter(func(item): return battery(String(item)) > 0.0 and String(item) != w.courier_sys.TYPE).size()
	return total


func limit(owner: int) -> int:
	return mini(MAX_DRONES, stations_of(owner) * SLOTS)


func stations_of(owner: int) -> int:
	var built := 0
	for entity in w.entities.values():
		if int(entity.get("owner", -1)) == owner and String(entity.get("type", "")) == STATION and float(entity.get("build_progress", 1.0)) >= 1.0:
			built += 1
	return built


func landed_at(station_id: int) -> int:
	return w.entities.values().filter(func(e): return int(e.get("home", 0)) == station_id and is_docked(e)).size()


# --- Simulation (nur beim Gastgeber) ---

func step(id: int, entity: Dictionary, delta: float) -> bool:
	"""True, wenn die Drohne diesen Schritt schon erledigt hat; sonst gilt der normale Ablauf einer Einheit."""
	var full := battery(String(entity["type"]))
	var mode := String(entity.get("air_state", ""))
	if mode == "":
		entity["fuel"] = full
		entity["air_state"] = "fly"
		mode = "fly"
	if mode == "docked":
		_charge(id, entity, full, delta)
		return true
	entity["jammed"] = _in_jam(entity)
	if bool(entity["jammed"]):
		entity["jam_time"] = float(entity.get("jam_time", 0.0)) + delta
		if String(entity["type"]) == KAMIKAZE and float(entity["jam_time"]) >= JAM_CRASH:
			_crash(id, entity)
			return true
	else:
		entity["jam_time"] = 0.0
	entity["fuel"] = float(entity.get("fuel", full)) - delta
	if float(entity["fuel"]) <= 0.0:
		if int(entity.get("owner", -1)) == w.local_id:
			w._show_message(Loc.t("Eine Drohne ist mit leerem Akku abgestürzt"))
		_crash(id, entity)
		return true
	var diving := String(entity["type"]) == KAMIKAZE and String(entity.get("state", "")) == "attack"
	if mode == "return":
		# Freiwillige Landung: ein neuer Befehl geht vor
		if bool(entity.get("recalled", false)) and String(entity.get("state", "idle")) != "idle":
			entity["air_state"] = "fly"
			entity.erase("recalled")
		else:
			_fly_home(id, entity, delta)
			return true
	elif not diving and float(entity["fuel"]) <= _way_home(entity) + RESERVE:
		if _start_return(entity):
			return true
	if diving:
		_dive(id, entity, delta)
		return true
	return false


func _in_jam(entity: Dictionary) -> bool:
	var pos: Vector3 = entity["pos"]
	for jammer in jammers:
		var spot: Vector3 = jammer["pos"]
		if int(jammer.get("hp", 0)) > 0 and Vector2(spot.x - pos.x, spot.z - pos.z).length() <= JAM_RADIUS \
				and w._is_enemy(int(jammer.get("owner", -1)), int(entity.get("owner", -1))):
			return true
	return false


func _crash(id: int, entity: Dictionary) -> void:
	entity["hp"] = 0
	w._collect_dead([id])


func _way_home(entity: Dictionary) -> float:
	"""Sekunden bis zur naechsten eigenen Station; ohne Station 0 (fliegen, bis der Akku leer ist)."""
	var best := -1.0
	for station in stations:
		if int(station.get("owner", -1)) == int(entity.get("owner", -1)):
			var gap: float = Vector2(station["pos"].x - entity["pos"].x, station["pos"].z - entity["pos"].z).length()
			if best < 0.0 or gap < best:
				best = gap
	return -RESERVE if best < 0.0 else best / maxf(0.1, float(entity.get("speed", 8.0)))


func _free_slot(station_id: int, own_id: int) -> int:
	var used := {}
	for entity in w.entities.values():
		if int(entity.get("home", 0)) == station_id and int(entity.get("id", 0)) != own_id and String(entity.get("air_state", "")) in ["docked", "return"]:
			used[int(entity.get("dock_slot", 0))] = true
	for slot in pads(w.entities.get(station_id, {})).size():
		if not used.has(slot):
			return slot
	return -1


func _reserve(entity: Dictionary, wanted: int = 0) -> bool:
	"""Landeplatz an der naechsten Station mit freiem Platz belegen (oder an der gewuenschten)."""
	var near: Array = stations.filter(func(s): return int(s.get("owner", -1)) == int(entity.get("owner", -1)) and w.entities.has(int(s["id"])) and (wanted == 0 or int(s["id"]) == wanted))
	near.sort_custom(func(a, b): return a["pos"].distance_squared_to(entity["pos"]) < b["pos"].distance_squared_to(entity["pos"]))
	for station in near:
		var slot := _free_slot(int(station["id"]), int(entity["id"]))
		if slot >= 0:
			entity["home"] = int(station["id"])
			entity["dock_slot"] = slot
			return true
	return false


func is_base(entity: Dictionary) -> bool:
	"""Hier koennen Drohnen landen und laden: Drohnenstation oder Ladestation."""
	return String(entity.get("type", "")) in BASES


func pads(station: Dictionary) -> Array:
	return CHARGER_PADS if String(station.get("type", "")) == CHARGER else PADS


func pad_position(station: Dictionary, slot: int) -> Vector3:
	var places := pads(station)
	var pad: Vector3 = places[clampi(slot, 0, places.size() - 1)]
	return station["pos"] + pad.rotated(Vector3.UP, float(station.get("yaw", 0.0)))


func _start_return(entity: Dictionary) -> bool:
	"""Akku knapp: heimfliegen. Der laufende Auftrag bleibt gespeichert und geht nach dem Laden weiter."""
	if not _reserve(entity):
		return false
	entity["air_state"] = "return"
	entity["recharge"] = true
	entity["engaged"] = false
	entity.erase("recalled")
	var station: Dictionary = w.entities[int(entity["home"])]
	entity["dip"] = false
	if String(entity.get("state", "idle")) == "idle" and not w.courier_sys.is_courier(entity) and entity["pos"].distance_to(station["pos"]) > 14.0:
		# Beobachtungsposten: danach wieder dorthin
		entity["state"] = "move"
		entity["target"] = entity["pos"]
		entity["waypoints"] = []
	return true


func _fly_home(id: int, entity: Dictionary, delta: float) -> void:
	var station: Dictionary = w.entities.get(int(entity.get("home", 0)), {})
	if not is_base(station) or int(station.get("owner", -1)) != int(entity.get("owner", -1)):
		if not _reserve(entity):
			entity["air_state"] = "fly"
			entity["home"] = 0
		return
	var pad := pad_position(station, int(entity.get("dock_slot", 0)))
	entity["path"] = []
	if w.move_sys._move_entity(id, entity, pad, delta, 0.3):
		_dock(id, entity, station)


func _dock(id: int, entity: Dictionary, station: Dictionary) -> void:
	entity["air_state"] = "docked"
	entity["pos"] = pad_position(station, int(entity.get("dock_slot", 0)))
	entity["jammed"] = false
	entity["jam_time"] = 0.0
	entity["engaged"] = false
	entity.erase("recalled")
	if w.entity_visuals.has(id):
		(w.entity_visuals[id]["root"] as Node3D).position = entity["pos"]


func admit(id: int, building: Dictionary) -> void:
	"""Neue Drohne steht geladen auf einem Landeplatz ihrer Station, wenn einer frei ist."""
	var entity: Dictionary = w.entities[id]
	entity["fuel"] = battery(String(entity["type"]))
	entity["air_state"] = "fly"
	var slot := _free_slot(int(building["id"]), id)
	if slot < 0:
		return
	entity["home"] = int(building["id"])
	entity["dock_slot"] = slot
	_dock(id, entity, building)


func _charge(id: int, entity: Dictionary, full: float, delta: float) -> void:
	var station: Dictionary = w.entities.get(int(entity.get("home", 0)), {})
	if not is_base(station) or int(station.get("owner", -1)) != int(entity.get("owner", -1)):
		_take_off(entity)
		return
	if w.courier_sys.is_courier(entity) and String(entity.get("state", "idle")) == "idle":
		w.courier_sys.rest(entity, delta)
	entity["fuel"] = minf(full, float(entity.get("fuel", full)) + full * delta / CHARGE_TIME)
	var repair := float(entity.get("air_repair", 0.0)) + float(entity["max_hp"]) * delta / CHARGE_TIME
	entity["hp"] = mini(int(entity["max_hp"]), int(entity["hp"]) + int(repair))
	entity["air_repair"] = fposmod(repair, 1.0)
	var level := float(entity["fuel"]) / full
	if level >= 1.0:
		entity.erase("recharge")
	if String(entity.get("state", "idle")) == "idle":
		# Abfangdrohnen steigen von selbst auf, wenn sich ein Luftziel naehert
		if String(entity["type"]) == INTERCEPTOR and level >= 0.5 and w._scan_due(id, entity, delta):
			var intruder: int = w.combat_sys._find_enemy(entity, GUARD_RANGE, [])
			if intruder > 0:
				entity["state"] = "attack"
				entity["target_id"] = intruder
				_take_off(entity)
		return
	if level >= (1.0 if entity.has("recharge") else 0.3):
		_take_off(entity)


func _take_off(entity: Dictionary) -> void:
	entity["air_state"] = "fly"
	entity["home"] = 0
	entity.erase("dock_slot")
	entity.erase("recharge")
	entity["path"] = []


func recall(owner: int, ids: Array, station_id: int) -> void:
	"""Befehl des Spielers: an dieser Station landen und laden."""
	for raw_id in ids:
		var entity: Dictionary = w.entities.get(int(raw_id), {})
		if entity.is_empty() or int(entity.get("owner", -1)) != owner or not is_drone(entity) or is_docked(entity):
			continue
		if not _reserve(entity, station_id) and not _reserve(entity):
			continue
		entity["air_state"] = "return"
		entity["state"] = "idle"
		entity["target_id"] = 0
		entity["waypoints"] = []
		entity.erase("patrol_a")
		entity.erase("patrol_b")
		entity.erase("resume_move")
		entity["recalled"] = true


func _dive(id: int, entity: Dictionary, delta: float) -> void:
	"""Kamikazedrohne: anfliegen, abtauchen, einmal einschlagen."""
	var target: Dictionary = w.entities.get(int(entity.get("target_id", 0)), {})
	if target.is_empty() or not w.combat_sys._can_attack_target(entity, target):
		w.combat_sys._resume_patrol_or_idle(entity)
		return
	var body := w._footprint_radius(target) * 0.7 if String(target.get("kind", "")) == "building" else 0.0
	var gap := Vector2(entity["pos"].x - target["pos"].x, entity["pos"].z - target["pos"].z).length()
	entity["engaged"] = gap <= body + 12.0
	entity["path"] = []
	if not w.move_sys._move_entity(id, entity, target["pos"], delta * (1.5 if entity["engaged"] and not bool(entity.get("jammed", false)) else 1.0), body + 0.8):
		return
	var dead: Array = []
	w.combat_sys._damage(entity, target, dead)
	w.effect_sys._spawn_effect("impact", target["pos"], 1.8)
	dead.append(id)
	w._collect_dead(dead)


# --- Darstellung (auch beim Mitspieler) ---

func height(entity: Dictionary) -> float:
	var entry: Dictionary = w.entity_visuals.get(int(entity.get("id", 0)), {})
	return float(entry.get("height", 0.3 if is_docked(entity) else FLY_HEIGHT)) + float(entry.get("lift", 0.0))


func animate(id: int, entity: Dictionary, delta: float) -> void:
	var entry: Dictionary = w.entity_visuals[id]
	var figure: Node3D = entry.get("visual")
	if figure == null or not "hover_shift" in figure:
		return
	var goal := FLY_HEIGHT
	var rate := 9.0
	var mode := String(entity.get("air_state", "fly"))
	var root: Node3D = entry["root"]
	if mode == "docked":
		goal = 0.05
	elif mode == "return":
		var station: Dictionary = w.entities.get(int(entity.get("home", 0)), {})
		if not station.is_empty():
			goal = clampf((root.position.distance_to(station["pos"]) - 5.0) / 9.0, 0.12, 1.0) * FLY_HEIGHT
	elif String(entity.get("type", "")) == KAMIKAZE and bool(entity.get("engaged", false)):
		goal = 1.2
		rate = 16.0
	elif bool(entity.get("dip", false)):
		goal = w.courier_sys.DIP
	var current: float = entry.get("height", 0.3 if mode == "docked" else FLY_HEIGHT)
	var next := move_toward(current, goal, rate * delta)
	entry["height"] = next
	entry["lift"] = w._air_lift(root.position.x, root.position.z) * clampf(next / FLY_HEIGHT, 0.0, 1.0)
	next += float(entry["lift"])
	figure.set("hover_shift", next - FLY_HEIGHT)
	figure.set("hover_sway", 0.0 if mode == "docked" and next < 0.2 else 0.22)
	(entry["health_root"] as Node3D).position.y = 1.8 + next
	if String(entity.get("type", "")) == SWARM:
		_animate_swarm(entry, entity, next)
	if w.courier_sys.is_courier(entity):
		w.courier_sys.show_ware(entry, entity, next)
	_flight_sounds(entry, entity, mode)
	if bool(entity.get("jammed", false)):
		var wait := float(entry.get("jam_spark", 0.0)) - delta
		if wait <= 0.0:
			wait = 0.7
			w.effect_sys._spawn_effect_local("sparks", root.position + Vector3.UP * next, 1.0)
			entry["jam_beat"] = int(entry.get("jam_beat", 0)) + 1
			if root.visible and int(entry["jam_beat"]) % 3 == 1:
				AudioManager.play_3d("drone_jam", root.position, -10.0)
		entry["jam_spark"] = wait


func _animate_swarm(entry: Dictionary, entity: Dictionary, current: float) -> void:
	"""Jede kleine Drohne treibt fuer sich; Verluste verschwinden einzeln mit Funken."""
	if not entry.has("flock"):
		var parts: Array = []
		for number in range(1, SWARM_SIZE + 1):
			var part: Node3D = entry["visual"].find_child("swarm_%d" % number, true, false)
			if part != null:
				parts.append([part, part.position])
		entry["flock"] = parts
		entry["alive"] = swarm_count(entity)
	var alive := swarm_count(entity)
	var landed := clampf(current / 2.0, 0.0, 1.0)
	var time := Time.get_ticks_msec() * 0.001 + float(entity.get("id", 0))
	var flock: Array = entry["flock"]
	for index in flock.size():
		var part: Node3D = flock[index][0]
		var rest: Vector3 = flock[index][1]
		# Die Mitte (letzter Knoten) bleibt bis zuletzt
		var flies: bool = index >= flock.size() - alive
		if part.visible and not flies and entry["root"].visible:
			w.effect_sys._spawn_effect_local("sparks", part.global_position, 1.0)
			AudioManager.play_3d("drone_crash", part.global_position, -9.0, 1.2)
		part.visible = flies
		var drift := Vector3(sin(time * 1.7 + index * 2.1), sin(time * 2.3 + index * 1.3) * 0.7, cos(time * 1.4 + index * 1.7)) * 0.35 * landed
		part.position = Vector3(rest.x, rest.y * landed, rest.z) + drift
	entry["alive"] = alive


# --- Toene (auch beim Mitspieler) ---

func _flight_sounds(entry: Dictionary, entity: Dictionary, mode: String) -> void:
	var before := String(entry.get("sound_mode", mode))
	entry["sound_mode"] = mode
	var root: Node3D = entry["root"]
	if before == "docked" and mode != "docked" and root.visible:
		AudioManager.play_3d("drone_start", root.position, -9.0)
	var diving: bool = String(entity.get("type", "")) == KAMIKAZE and bool(entity.get("engaged", false))
	if diving and not bool(entry.get("sound_dive", false)) and root.visible:
		AudioManager.play_3d("drone_dive", root.position, -4.0)
	entry["sound_dive"] = diving


func hum(delta: float) -> void:
	"""Fliegende Drohnen in Kameranaehe summen. Die Spieler haengen an der Welt und verschwinden mit ihr."""
	for id in hums.keys():
		if w.entity_visuals.has(id):
			(hums[id] as Node3D).position = w.entity_visuals[id]["root"].position
	hum_wait -= delta
	if hum_wait > 0.0:
		return
	hum_wait = 0.25
	var camera := w.get_viewport().get_camera_3d()
	var near: Array = []
	if camera != null and not w.paused:
		for id in w.entity_visuals.keys():
			var entity: Dictionary = w.entities.get(id, {})
			var root: Node3D = w.entity_visuals[id]["root"]
			if String(entity.get("role", "")) != "air" or not is_drone(entity) or is_docked(entity) or not root.visible:
				continue
			var gap := camera.global_position.distance_to(root.position)
			if gap <= HUM_RANGE:
				near.append([gap, id])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var wanted: Array = near.slice(0, HUMS).map(func(item): return item[1])
	for id in hums.keys():
		if not id in wanted:
			hums[id].queue_free()
			hums.erase(id)
	for id in wanted:
		if hums.has(id):
			AudioManager.set_loop_volume(hums[id], -16.0)
			continue
		var type := String(w.entities[id]["type"])
		var event := "drone_swarm" if type == SWARM else ("drone_heavy" if type in [ATTACK, KAMIKAZE, w.courier_sys.TYPE] else "drone_fly")
		var player := AudioManager.loop_3d(event, w.visual_root, 1.0 + float(int(id) % 5 - 2) * 0.03)
		if player != null:
			player.position = w.entity_visuals[id]["root"].position
			AudioManager.set_loop_volume(player, -16.0)
			hums[id] = player
