extends RefCounted
# Ausgelagert aus world.gd (Version 0.1.5). Zugriff auf den Weltzustand ueber `w`.

var w: GameWorld

const CivBonus := preload("res://scripts/game/civ_bonus.gd")

# Tempel: Buerger im Umkreis arbeiten schneller; mehrere Tempel zaehlen einmal
const TEMPLE_RADIUS := 20.0
const TEMPLE_WORK := 0.1
const TEMPLE_EPOCH_DISCOUNT := 0.05
# Hospital: Anteil der Lebenspunkte, der je Sekunde heilt; mehrere Hospitaeler zaehlen einmal
const HOSPITAL_RADIUS := 18.0
const HOSPITAL_HEAL := 0.015
const HEALED := ["citizen", "infantry", "ranged", "cavalry"]
const UNIVERSITY_RESEARCH := 0.15
const CARRY := 12.0

var _support_time := 0.0


func effect(pid: int, key: String) -> float:
	"""Summe aus Forschungen und der Besonderheit des Volks."""
	return float(w.players.get(pid, {}).get("effects", {}).get(key, 0.0)) + CivBonus.value(w._civ_of(pid), "trait", key)


func has_building(pid: int, type_id: String) -> bool:
	for entity in w.entities.values():
		if String(entity.get("type", "")) == type_id and int(entity.get("owner", -1)) == pid and float(entity.get("build_progress", 1.0)) >= 1.0:
			return true
	return false


func support(delta: float) -> void:
	"""Einmal je Sekunde (nur Gastgeber): Wirkungskreis der Tempel und Heilung durch Hospitaeler."""
	_support_time += delta
	if _support_time < 1.0:
		return
	var seconds := _support_time
	_support_time = 0.0
	var temples := {}
	var hospitals := {}
	for entity in w.entities.values():
		if String(entity.get("kind", "")) != "building" or float(entity.get("build_progress", 1.0)) < 1.0:
			continue
		var owner := int(entity.get("owner", -1))
		if entity["type"] == "temple":
			temples[owner] = temples.get(owner, []) + [entity["pos"]]
		elif entity["type"] == "hospital":
			hospitals[owner] = hospitals.get(owner, []) + [entity["pos"]]
	for entity in w.entities.values():
		if String(entity.get("kind", "")) != "unit":
			continue
		var owner := int(entity.get("owner", -1))
		var role := String(entity.get("role", ""))
		if role == "citizen":
			entity["temple"] = _near(temples.get(owner, []), entity["pos"], TEMPLE_RADIUS * (1.0 + effect(owner, "temple_radius")))
		if role in HEALED and int(entity["hp"]) < int(entity["max_hp"]) and hospitals.has(owner) \
				and _near(hospitals[owner], entity["pos"], HOSPITAL_RADIUS):
			var points := float(entity.get("healing", 0.0)) + float(entity["max_hp"]) * HOSPITAL_HEAL * (1.0 + effect(owner, "heal")) * seconds
			entity["hp"] = mini(int(entity["max_hp"]), int(entity["hp"]) + int(points))
			entity["healing"] = points - int(points)


func _near(places: Array, position: Vector3, radius: float) -> bool:
	for place in places:
		if Vector2(place.x - position.x, place.z - position.z).length() <= radius:
			return true
	return false


func work_factor(entity: Dictionary) -> float:
	if not bool(entity.get("temple", false)):
		return 1.0
	return 1.0 + TEMPLE_WORK + effect(int(entity.get("owner", -1)), "temple_work")


func tech_factor(entity: Dictionary, stat: String) -> float:
	"""Forschungen auf Lebenspunkte ("hp") und Angriff ("attack")."""
	var role := String(entity.get("role", ""))
	var key := ""
	if stat == "hp":
		key = {"building": "building_hp", "citizen": "citizen_hp", "cavalry": "cavalry_hp", "naval": "ship_hp", "armor": "armor_hp"}.get(role, "")
	else:
		var weapon := String(GameData.units.get(String(entity.get("type", "")), {}).get("weapon", ""))
		if role == "air":
			key = "air_attack"
		elif role in ["infantry", "cavalry", "ranged"] and weapon in ["Gun", "Laser"]:
			key = "gun_attack"
		elif role in ["infantry", "cavalry"] and weapon in ["Shock", "Pierce"] and float(entity.get("range", 0.0)) <= 2.5:
			key = "melee_attack"
	# Waffen aus der Schmiede und Ziegel bleiben auch nach Forschungen wirksam
	var extra := 1.0
	if bool(entity.get("armed", false)):
		extra = ARMED_HP if stat == "hp" else ARMED_ATTACK
	elif bool(entity.get("concrete", false)) and stat == "hp":
		extra = CONCRETE_HP
	elif bool(entity.get("brick", false)) and stat == "hp":
		extra = BRICK_HP
	if bool(entity.get("wired", false)):
		extra *= WIRED_HP if stat == "hp" else WIRED_ATTACK
	return extra if key.is_empty() else extra * (1.0 + effect(int(entity.get("owner", -1)), key))


## Eine Ausruestung je Soldat, wenn genug Waffen da sind; Ziegel je Gebaeude, wenn genug da sind
const ARMS := 10
const ARMED_HP := 1.1
const ARMED_ATTACK := 1.15
const BRICKS := 20
const BRICKS_FOR := {"wall": 4, "gate": 8, "tower": 12, "fortress": 40}
const WITHOUT_BRICKS := ["farm", "oil_rig"]
const BRICK_HP := 1.25
## Beton fuer Wehrbauten und grosse Gebaeude; alles andere nimmt ab Epoche 10 nur noch halb so viele Ziegel
const CONCRETE_FOR := {"wall": 2, "gate": 6, "tower": 12, "fortress": 40, "aa_gun": 10, "laser_defense": 15, "space_turret": 15, "drone_station": 20, "power_plant": 20,
	"factory": 25, "cyber_factory": 25, "naval_yard": 25, "airport": 30, "space_dock": 40}
const CONCRETE_HP := 1.4
## Elektronik fuer Drohnen, Kampfroboter und Raketen
const CIRCUITS := 15
const WIRED_HP := 1.1
const WIRED_ATTACK := 1.15


func takes_circuits(type_id: String) -> bool:
	var unit: Dictionary = GameData.units.get(type_id, {})
	return float(unit.get("attack", 0)) > 0.0 and (String(unit.get("role", "")) == "cyber" or float(unit.get("battery", 0.0)) > 0.0 \
		or int(unit.get("epoch", 1)) >= 11 and String(unit.get("weapon", "")) in ["AT", "AA"])


func equip(entity: Dictionary) -> void:
	"""Neuer Soldat nimmt Waffen aus dem Vorrat mit, wenn welche da sind; Drohnen, Roboter und Raketen Elektronik."""
	var player: Dictionary = w.players.get(int(entity.get("owner", -1)), {})
	if int(player.get("electronics", 0)) >= CIRCUITS and takes_circuits(String(entity["type"])):
		player["electronics"] = int(player["electronics"]) - CIRCUITS
		entity["wired"] = true
		entity["max_hp"] = int(round(float(entity["max_hp"]) * WIRED_HP))
		entity["hp"] = int(entity["max_hp"])
		entity["attack"] = int(round(float(entity["attack"]) * WIRED_ATTACK))
	if String(entity.get("role", "")) not in ["infantry", "ranged", "cavalry"] or int(player.get("weapons", 0)) < ARMS:
		return
	player["weapons"] = int(player["weapons"]) - ARMS
	entity["armed"] = true
	entity["max_hp"] = int(round(float(entity["max_hp"]) * ARMED_HP))
	entity["hp"] = int(entity["max_hp"])
	entity["attack"] = int(round(float(entity["attack"]) * ARMED_ATTACK))


func brick_up(entity: Dictionary) -> void:
	"""Neues Gebaeude aus Beton oder Ziegeln, wenn genug da ist."""
	var type_id := String(entity["type"])
	var player: Dictionary = w.players.get(int(entity.get("owner", -1)), {})
	var concrete := int(CONCRETE_FOR.get(type_id, 0))
	if concrete > 0 and int(player.get("concrete", 0)) >= concrete:
		player["concrete"] = int(player["concrete"]) - concrete
		entity["concrete"] = true
		entity["max_hp"] = int(round(float(entity["max_hp"]) * CONCRETE_HP))
		entity["hp"] = int(round(float(entity["hp"]) * CONCRETE_HP))
		return
	var needed := int(BRICKS_FOR.get(type_id, BRICKS))
	if int(player.get("epoch", 1)) >= 10:
		needed = maxi(1, needed / 2)
	if type_id in WITHOUT_BRICKS or int(player.get("bricks", 0)) < needed:
		return
	player["bricks"] = int(player["bricks"]) - needed
	entity["brick"] = true
	entity["max_hp"] = int(round(float(entity["max_hp"]) * BRICK_HP))
	entity["hp"] = int(round(float(entity["hp"]) * BRICK_HP))


func _refresh_stats(pid: int) -> void:
	"""Nach einer Forschung: Lebenspunkte und Angriff aller vorhandenen Einheiten und Gebaeude neu berechnen."""
	for entity in w.entities.values():
		if int(entity.get("owner", -1)) != pid:
			continue
		var type_id := String(entity.get("type", ""))
		var def: Dictionary = (GameData.buildings if String(entity.get("kind", "")) == "building" else GameData.units).get(type_id, {})
		if def.is_empty():
			continue
		var before := maxf(1.0, float(entity["max_hp"]))
		entity["max_hp"] = int(round(float(def.get("hp", before)) * (1.0 + w._civ_bonus(pid, type_id, "hp")) * tech_factor(entity, "hp")))
		entity["hp"] = clampi(int(round(float(entity["hp"]) * float(entity["max_hp"]) / before)), 1, int(entity["max_hp"]))
		entity["attack"] = int(round(float(def.get("attack", 0)) * (1.0 + w._civ_bonus(pid, type_id, "attack")) * tech_factor(entity, "attack")))


func adopt_old_techs() -> void:
	"""Spielstaende vor dem 28.12.2026: weggefallene Forschungen entfernen und die Wirkungen neu berechnen."""
	for pid in w.players.keys():
		var player: Dictionary = w.players[pid]
		var known: Array = player.get("techs", []).filter(func(id): return GameData.techs.has(id))
		if known.size() == player.get("techs", []).size():
			continue
		player["techs"] = known
		player["effects"] = {}
		for id in known:
			player["effects"] = GameData.merge_effects(player["effects"], GameData.techs[id].get("effects", {}))
		_refresh_stats(int(pid))
		_recalc_player(int(pid))
	for entity in w.entities.values():
		if not entity.get("queue", []).is_empty():
			entity["queue"] = entity["queue"].filter(func(entry): return not String(entry).begins_with("tech:") or GameData.techs.has(String(entry).substr(5)))


func _init(world: GameWorld) -> void:
	w = world


func _gather_resource(id: int, entity: Dictionary, delta: float) -> void:
	var node_id := int(entity.get("gather_node", 0))
	if not w.nodes.has(node_id):
		_continue_gathering(id, entity)
		return
	var node: Dictionary = w.nodes[node_id]
	if float(node.get("amount", 0.0)) <= 0.0:
		_remove_node(node_id)
		_continue_gathering(id, entity)
		return
	if node.has("workshop"):
		w.workshop_sys.work(entity, node, delta)
		return
	var resource := String(node.get("resource", "food"))
	var alive := node.has("animal") and not node.has("dead")
	entity["gather_type"] = "hunt" if alive else resource
	if node.has("dead") and entity["pos"].distance_to(node["pos"]) > 3.2:
		entity["state"] = "to_node"
		w.move_sys._start_path(entity, node["pos"])
		return
	entity["sound_cd"] = float(entity.get("sound_cd", 0.0)) - delta
	if int(entity.get("owner", -1)) == w.local_id and float(entity.get("sound_cd", 0.0)) <= 0.0:
		entity["sound_cd"] = w.rng.randf_range(0.8, 1.3)
		var event := "chop"
		if resource == "stone":
			event = "mine"
		elif resource in ["gold", "iron", "coal"]:
			event = "mine_metal"
		elif resource == "food":
			event = "meat" if node.has("animal") else "farm"
		if node.has("animal") and not node.has("dead"):
			event = "hunt"
		w._work_sound(event, node["pos"], -6.0)
	entity["work_time"] = float(entity.get("work_time", 0.0)) - delta
	if float(entity["work_time"]) <= 0.0:
		entity["work_time"] = 1.25
		if alive:
			# Speerwurf auf die Beute; nach genug Treffern faellt sie
			node["wounds"] = int(node.get("wounds", 0)) + 1
			if int(node["wounds"]) >= (8 if node["animal"] == "elephant" else 3):
				node["dead"] = true
				if node["animal"] == "elephant":
					w._work_sound("elephant_death", node["pos"], -2.0)
			entity["swing"] = int(entity.get("swing", 0)) + 1
			w.combat_sys._spawn_projectile(entity["pos"], node["pos"], 0.4, "ARROW")
			if w.multiplayer.multiplayer_peer != null:
				for recipient in w.world_clients:
					w._spawn_projectile_rpc.rpc_id(int(recipient), entity["pos"], node["pos"], 0.4, "ARROW", 0)
		elif resource == "wood":
			w.effect_sys._spawn_effect("chips", node["pos"], 1.0)
		elif resource != "food":
			w.effect_sys._spawn_effect("sparks", node["pos"], 1.0)
	if node.has("animal") and not node.has("dead"):
		return
	var rate := 0.85
	var owner := int(entity["owner"])
	var source := resource
	if resource == "food":
		source = "farm" if String(node.get("kind", "")) == "farm" else "hunt"
	elif resource == "coal":
		source = "iron"  # Forschung und Voelkerbonus wie beim Eisen
	rate *= 1.0 + effect(owner, "gather_" + source) + effect(owner, "gather_all")
	rate *= 1.0 + CivBonus.value(w._civ_of(owner), "economy", source)
	rate *= work_factor(entity)
	if entity.has("post") and not w.workshop_sys.camp_of(entity).is_empty():
		rate *= 1.0 + w.workshop_sys.CAMP_BONUS
	var amount := rate * delta
	if not w.infinite_resources or node.has("animal"):
		node["amount"] = maxf(0.0, float(node["amount"]) - amount)
	entity["carry"] = float(entity.get("carry", 0.0)) + amount
	entity["carry_type"] = resource
	if float(entity["carry"]) >= CARRY * (1.0 + effect(owner, "carry")):
		var drop := _nearest_dropoff(int(entity["owner"]), entity["pos"], resource)
		if drop == Vector3.ZERO:
			return
		entity["state"] = "to_drop"
		entity["target"] = drop
	if float(node["amount"]) <= 0.0:
		_remove_node(node_id)


func _continue_gathering(id: int, entity: Dictionary) -> void:
	"""Vorkommen erschoepft: beim naechsten gleicher Art weiterarbeiten."""
	if w.workshop_sys.continue_work(entity):
		return
	var resource := String(entity.get("gather_type", ""))
	if resource == "hunt":
		resource = "food"
	elif resource in ["wait", "planks", "metal", "weapons", "bricks", "oil", "fuel", "bread", "concrete", "electronics", ""]:
		# Betrieb verschwunden: als Holzfaeller weiterarbeiten
		resource = "wood"
		entity["gather_type"] = "wood"
	var best := -1
	var best_distance := 18.0
	for node_id in w.nodes.keys():
		var node: Dictionary = w.nodes[node_id]
		if String(node.get("resource", "")) != resource or float(node.get("amount", 0.0)) <= 0.0 or String(node.get("kind", "")) == "fish" or node.has("workshop") or not w.workshop_sys.open_to(node, int(entity["owner"])):
			continue
		var distance: float = entity["pos"].distance_to(node["pos"])
		if distance < best_distance:
			best_distance = distance
			best = node_id
	if best < 0:
		entity["state"] = "idle"
		return
	entity["state"] = "to_node"
	entity["gather_node"] = best
	entity["target"] = w.nodes[best]["pos"]
	w.move_sys._start_path(entity, w.nodes[best]["pos"])


## So viel passt von jeder Ware ins Lager, was darueber hinausgeht, ist verloren
const MOST := 9999


func credit(owner: int, good: String, amount: int) -> void:
	var stock := int(w.players[owner].get(good, 0))
	w.players[owner][good] = maxi(stock, mini(MOST, stock + amount))


func _deposit(entity: Dictionary) -> void:
	var owner := int(entity.get("owner", -1))
	var resource := String(entity.get("carry_type", ""))
	var amount := int(float(entity.get("carry", 0.0)))
	if w.players.has(owner) and not resource.is_empty() and amount > 0:
		credit(owner, resource, amount)
		if owner == w.local_id:
			w._work_sound("deposit", entity["pos"], -5.0)
	entity["carry"] = 0.0
	entity["carry_type"] = ""
	var node_id := int(entity.get("gather_node", 0))
	if w.nodes.has(node_id) and float(w.nodes[node_id].get("amount", 0.0)) > 0.0:
		entity["state"] = "to_node"
		entity["target"] = w.nodes[node_id]["pos"]
	else:
		_continue_gathering(int(entity["id"]), entity)


const CENTERS := ["settlement", "town_center", "capitol", "warehouse"]


func _nearest_dropoff(owner: int, position: Vector3, resource: String = "") -> Vector3:
	var best := Vector3.ZERO
	var best_distance := 1.0e9
	for id in w.entities.keys():
		var entity: Dictionary = w.entities[id]
		if int(entity.get("owner", -1)) != owner:
			continue
		if String(entity.get("kind", "")) != "building":
			continue
		if float(entity.get("build_progress", 1.0)) < 1.0:
			continue
		if String(entity.get("type", "")) not in (CENTERS + (["lumber_camp"] if resource == "wood" else ["mine", "stonecutter"] if resource == "stone" else ["mine"] if w.MINERALS.has(resource) else [])):
			continue
		var d: float = entity["pos"].distance_to(position)
		if d < best_distance:
			best_distance = d
			best = entity["pos"]
	return best


func _remove_node(id: int) -> void:
	if w.node_visuals.has(id):
		var visual: Dictionary = w.node_visuals[id]
		if is_instance_valid(visual["root"]):
			visual["root"].queue_free()
		w.node_visuals.erase(id)
	w.nodes.erase(id)
	w.animal_ids.erase(id)
	w.removed_nodes[id] = true


# Haeuser: Plaetze ab dieser Epoche. Spaetere Einheiten brauchen mehr Bevoelkerung (tools/ausbildung.py).
const HOUSE_ROOM := [[10, 10], [6, 7], [1, 5]]


func room_of(type_id: String, pid: int) -> int:
	"""Bevoelkerungsplaetze eines Gebaeudes in der Epoche des Besitzers."""
	if type_id == "house":
		var epoch := int(w.players.get(pid, {}).get("epoch", 1))
		for step in HOUSE_ROOM:
			if epoch >= int(step[0]):
				return int(step[1])
	return int(GameData.buildings.get(type_id, {}).get("pop_cap", 0))


func _recalc_player(pid: int) -> void:
	if not w.players.has(pid):
		return
	var used := 0
	var employed := 0
	var cap := 5 + int(w.players[pid].get("effects", {}).get("pop_cap", 0))
	for id in w.entities.keys():
		var entity: Dictionary = w.entities[id]
		if int(entity.get("owner", -1)) != pid:
			continue
		if String(entity.get("kind", "")) == "unit":
			if w.workshop_sys.workplace(entity) > 0:
				# Wer fest in einem Gebaeude arbeitet, wohnt dort
				employed += 1
			else:
				used += int(entity.get("pop", 1))
			for passenger in entity.get("cargo", []):
				used += int(passenger.get("pop", 1))
		elif String(entity.get("kind", "")) == "building" and float(entity.get("build_progress", 1.0)) >= 1.0:
			cap += room_of(String(entity.get("type", "")), pid)
	cap = int(cap * (1.0 + CivBonus.value(w._civ_of(pid), "civ", "pop_cap")))
	# Bevoelkerungsgrenze aus der Lobby (0 = keine)
	var limit := int(w.config.get("pop_limit", 0))
	if limit > 0:
		cap = mini(cap, limit)
	w.players[pid]["pop"] = used
	w.players[pid]["pop_cap"] = cap
	w.players[pid]["employed"] = employed


func _can_afford(pid: int, cost: Dictionary) -> bool:
	var player: Dictionary = w.players.get(pid, {})
	for key in cost.keys():
		if int(player.get(key, 0)) < int(cost[key]):
			return false
	return true


func _pay(pid: int, cost: Dictionary) -> void:
	var player: Dictionary = w.players[pid]
	for key in cost.keys():
		player[key] = int(player.get(key, 0)) - int(cost[key])


func _has_pop_space(pid: int, amount: int) -> bool:
	var player: Dictionary = w.players.get(pid, {})
	return int(player.get("pop", 0)) + amount <= int(player.get("pop_cap", 0))


func _train(pid: int, building_id: int, unit_type: String) -> bool:
	if not w.entities.has(building_id) or not GameData.units.has(unit_type):
		return false
	var building: Dictionary = w.entities[building_id]
	var def: Dictionary = GameData.buildings.get(String(building.get("type", "")), {})
	var unit: Dictionary = GameData.units[unit_type]
	if int(building.get("owner", -1)) != pid or float(building.get("build_progress", 1.0)) < 1.0:
		return false
	var offered: Array = w.flight_sys._carrier_fighters(int(w.players[pid].get("epoch", 1))) if String(building.get("type", "")) in w.CARRIERS else GameData.trains_units(String(building.get("type", "")), 1, int(w.players[pid].get("epoch", 1)))
	if not offered.has(unit_type):
		return false
	if int(unit.get("epoch", 1)) > int(w.players[pid].get("epoch", 1)):
		return false
	var queue: Array = building.get("queue", [])
	if w._is_airbase(building) and float(unit.get("flight_time", 0.0)) > 0.0 and w.flight_sys._reserved_slots(building) >= w.flight_sys._slots(building):
		if pid == w.local_id:
			w._show_message(Loc.t("Der Träger ist voll (höchstens %d Flugzeuge)") % w.CARRIER_SLOTS if building["type"] in w.CARRIERS else Loc.t("Flugzeuge im Hangar: %d / %d") % [w.AIRPORT_SLOTS, w.AIRPORT_SLOTS])
		return false
	if unit_type == w.courier_sys.TYPE:
		if w.courier_sys.count(pid) >= w.courier_sys.limit(pid):
			if pid == w.local_id:
				w._show_message(Loc.t("Transportdrohnen: höchstens %d (je Station %d)") % [w.courier_sys.limit(pid), w.courier_sys.PER_STATION])
			return false
	elif w.drone_sys.battery(unit_type) > 0.0 and w.drone_sys.count(pid) >= w.drone_sys.limit(pid):
		if pid == w.local_id:
			w._show_message(Loc.t("Drohnen: höchstens %d (je Station %d)") % [w.drone_sys.limit(pid), w.drone_sys.SLOTS])
		return false
	if queue.size() >= w.QUEUE_LIMIT:
		return false
	_recalc_player(pid)
	if not _has_pop_space(pid, int(unit.get("pop", 1))):
		if pid == w.local_id:
			w._show_message(Loc.t("msg_pop_full"))
		return false
	var cost := w._civ_cost(unit.get("cost", {}), pid, unit_type)
	if not _can_afford(pid, cost):
		if pid == w.local_id:
			w._show_message(Loc.t("msg_not_enough") + "  " + w.hud_sys._missing_text(cost))
		return false
	_pay(pid, cost)
	queue.append(unit_type)
	building["queue"] = queue
	if queue.size() == 1:
		building["queue_time"] = _queue_duration(unit_type, pid)
	return true


func _research(pid: int, building_id: int, tech_id: String) -> bool:
	if not w.entities.has(building_id) or not GameData.techs.has(tech_id):
		return false
	var building: Dictionary = w.entities[building_id]
	if int(building.get("owner", -1)) != pid or float(building.get("build_progress", 1.0)) < 1.0:
		return false
	var def: Dictionary = GameData.buildings.get(String(building.get("type", "")), {})
	var tech: Dictionary = GameData.techs[tech_id]
	if not def.get("research", []).has(String(tech.get("category", ""))):
		return false
	var player: Dictionary = w.players[pid]
	if player.get("techs", []).has(tech_id):
		return false
	var entry := "tech:" + tech_id
	for other in w.entities.values():
		if int(other.get("owner", -1)) == pid and other.get("queue", []).has(entry):
			if pid == w.local_id:
				w._show_message(Loc.t("msg_busy"))
			return false
	var queue: Array = building.get("queue", [])
	if queue.size() >= w.QUEUE_LIMIT:
		return false
	if int(tech.get("epoch", 1)) > int(player.get("epoch", 1)):
		return false
	for req in tech.get("requires", []):
		if not player.get("techs", []).has(req):
			return false
	var cost: Dictionary = tech.get("cost", {})
	if not _can_afford(pid, cost):
		if pid == w.local_id:
			w._show_message(Loc.t("msg_not_enough") + "  " + w.hud_sys._missing_text(cost))
		return false
	_pay(pid, cost)
	queue.append(entry)
	building["queue"] = queue
	if queue.size() == 1:
		building["queue_time"] = _queue_duration(entry, pid)
	return true


## So viele fertige Gebaeude braucht der Aufstieg
const EPOCH_BUILDINGS := 2


func finished_buildings(pid: int) -> int:
	return w.entities.values().filter(func(entity): return int(entity.get("owner", -1)) == pid and String(entity.get("kind", "")) == "building" and float(entity.get("build_progress", 1.0)) >= 1.0).size()


func _advance_epoch(pid: int, building_id: int) -> bool:
	if not w.entities.has(building_id):
		return false
	var building: Dictionary = w.entities[building_id]
	if int(building.get("owner", -1)) != pid or float(building.get("build_progress", 1.0)) < 1.0:
		return false
	var player: Dictionary = w.players[pid]
	var epoch := int(player.get("epoch", 1))
	if epoch >= w._max_epoch():
		if pid == w.local_id:
			w._show_message(Loc.t("msg_epoch_max") if w._max_epoch() >= 15 else Loc.t("Dies ist die letzte Epoche dieser Partie."))
		return false
	for other in w.entities.values():
		if int(other.get("owner", -1)) == pid and other.get("queue", []).has("epoch"):
			return false
	var queue: Array = building.get("queue", [])
	if queue.size() >= w.QUEUE_LIMIT:
		return false
	if finished_buildings(pid) < EPOCH_BUILDINGS:
		if pid == w.local_id:
			w._show_message(Loc.t("msg_epoch_buildings"))
		return false
	var cost := _queue_cost("epoch", pid)
	if not _can_afford(pid, cost):
		if pid == w.local_id:
			w._show_message(Loc.t("msg_not_enough") + "  " + w.hud_sys._missing_text(cost))
		return false
	_pay(pid, cost)
	# Gemerkt fuer die Erstattung: der Nachlass kann sich bis dahin aendern
	building["epoch_paid"] = cost
	queue.append("epoch")
	building["queue"] = queue
	if queue.size() == 1:
		building["queue_time"] = _queue_duration("epoch", pid)
	if pid == w.local_id:
		w._show_message(Loc.t("msg_epoch_start") % GameData.epoch_name(epoch + 1))
	return true


func _set_rally(pid: int, building_id: int, point: Vector3, resource_id: int) -> void:
	var building: Dictionary = w.entities.get(building_id, {})
	if building.is_empty() or int(building.get("owner", -1)) != pid or String(building.get("kind", "")) != "building":
		return
	building["rally"] = point
	building["rally_node"] = resource_id
	building["rally_set"] = true


func _spawn_from(building: Dictionary, unit_type: String) -> void:
	"""Neue Einheit erscheint am Gebaeuderand und laeuft zum Sammelpunkt."""
	var origin: Vector3 = building["pos"]
	var rally: Vector3 = building.get("rally", origin + Vector3.RIGHT)
	var direction := Vector3(rally.x - origin.x, 0.0, rally.z - origin.z).normalized()
	if direction == Vector3.ZERO:
		direction = Vector3.RIGHT
	if String(building.get("type", "")) in w.HARBORS:
		# Schiffe laufen vorn aus dem Hafen aus, egal wo der Sammelpunkt liegt
		var front := w._harbor_yaw(origin)
		direction = Vector3(sin(front), 0.0, cos(front))
	var owner := int(building["owner"])
	var id := w._create_unit(unit_type, owner, origin + direction * (w._footprint_radius(building) + 1.2))
	if id > 0:
		equip(w.entities[id])
	if id > 0 and w._is_plane(w.entities[id]):
		var home := int(building["id"]) if w._is_airbase(building) else w.flight_sys._free_airport(owner, origin)
		if home > 0:
			w.entities[id]["fuel"] = w.flight_sys._flight_time(w.entities[id])
			w.flight_sys._park_plane(w.entities[id], home)
		return
	if id > 0 and w.drone_sys.is_drone(w.entities[id]):
		w.drone_sys.admit(id, building)
	if id <= 0 or not bool(building.get("rally_set", false)):
		return
	var resource_id := int(building.get("rally_node", -1))
	if w.nodes.has(resource_id) and (String(w.entities[id].get("role", "")) == "citizen" or (w.naval_sys._is_fishing_boat(w.entities[id]) and String(w.nodes[resource_id].get("kind", "")) == "fish")):
		w._apply_gather(owner, [id], resource_id)
	else:
		w._apply_move(owner, [id], rally)


func _cancel_queue(pid: int, building_id: int, index: int) -> void:
	"""Auftrag aus der Liste nehmen und die Kosten erstatten."""
	var building: Dictionary = w.entities.get(building_id, {})
	if building.is_empty() or int(building.get("owner", -1)) != pid:
		return
	var queue: Array = building.get("queue", [])
	if index < 0 or index >= queue.size():
		return
	var cost := _queue_cost(String(queue[index]), pid)
	if String(queue[index]) == "epoch":
		cost = building.get("epoch_paid", cost)
	for key in cost.keys():
		credit(pid, key, int(cost[key]))
	queue.remove_at(index)
	building["queue"] = queue
	if index == 0 and not queue.is_empty():
		building["queue_time"] = _queue_duration(String(queue[0]), pid)


func _process_queue(entity: Dictionary, delta: float) -> void:
	var queue: Array = entity.get("queue", [])
	if not queue.is_empty():
		entity["queue_time"] = float(entity.get("queue_time", 0.0)) - delta
		if float(entity["queue_time"]) <= 0.0:
			var unit_type := String(queue.pop_front())
			entity["queue"] = queue
			if unit_type == "epoch":
				_complete_epoch(int(entity["owner"]))
			elif unit_type.begins_with("tech:"):
				_complete_research(int(entity["owner"]), unit_type.substr(5))
			else:
				_spawn_from(entity, unit_type)
			if int(entity["owner"]) == w.local_id and not unit_type.begins_with("tech:") and unit_type != "epoch":
				w._show_message(Loc.t("msg_trained") % GameData.unit_name(unit_type))
				AudioManager.play_3d("trained", entity["pos"], -3.0)
			if not queue.is_empty():
				entity["queue_time"] = _queue_duration(String(queue[0]), int(entity["owner"]))


func _queue_duration(entry: String, pid: int = -1) -> float:
	if entry == "epoch":
		return 30.0 + 5.0 * float(w.players.get(pid if pid >= 0 else w.local_id, {}).get("epoch", 1))
	if entry.begins_with("tech:"):
		var researcher := pid if pid >= 0 else w.local_id
		var faster := 1.0 + effect(researcher, "research_speed") + (UNIVERSITY_RESEARCH if has_building(researcher, "university") else 0.0)
		return float(GameData.techs.get(entry.substr(5), {}).get("time", 12.0)) / faster
	var who := pid if pid >= 0 else w.local_id
	return float(GameData.units.get(entry, {}).get("build_time", 10.0)) * (1.0 - w._civ_bonus(who, entry, "build_time"))


func _queue_cost(entry: String, pid: int = -1) -> Dictionary:
	if entry == "epoch":
		var who := pid if pid >= 0 else w.local_id
		var epoch := int(w.players.get(who, {}).get("epoch", 1))
		var share := 1.0 - effect(who, "epoch_discount") - (TEMPLE_EPOCH_DISCOUNT if has_building(who, "temple") else 0.0)
		return {"food": int(round(120 * epoch * share)), "wood": int(round(120 * epoch * share)), "gold": int(round(100 * epoch * share))}
	if entry.begins_with("tech:"):
		return GameData.techs.get(entry.substr(5), {}).get("cost", {})
	return w._civ_cost(GameData.units.get(entry, {}).get("cost", {}), pid if pid >= 0 else w.local_id, entry)


func _complete_epoch(pid: int) -> void:
	"""Neues Zeitalter: vorhandene Einheiten werden in ihrer Klasse aufgewertet."""
	var player: Dictionary = w.players.get(pid, {})
	player["epoch"] = mini(w._max_epoch(), int(player.get("epoch", 1)) + 1)
	for id in w.entities.keys():
		var entity: Dictionary = w.entities[id]
		if int(entity.get("owner", -1)) != pid:
			continue
		if String(entity.get("kind", "")) == "unit":
			var target := w._upgrade_target(String(entity["type"]), pid)
			if target != "":
				w._convert_entity(entity, target)
		else:
			var queue: Array = entity.get("queue", [])
			for index in range(queue.size()):
				var newer := w._upgrade_target(String(queue[index]), pid)
				if newer != "":
					queue[index] = newer
	_recalc_player(pid)
	if pid == w.local_id:
		w._show_message(Loc.t("msg_epoch_up") % GameData.epoch_name(int(player["epoch"])))
		AudioManager.play_ui("epoch")
		w.hud_sys._rebuild_commands(true)


func _complete_research(pid: int, tech_id: String) -> void:
	var player: Dictionary = w.players.get(pid, {})
	var techs: Array = player.get("techs", [])
	if player.is_empty() or techs.has(tech_id):
		return
	techs.append(tech_id)
	player["techs"] = techs
	player["effects"] = GameData.merge_effects(player.get("effects", {}), GameData.techs.get(tech_id, {}).get("effects", {}))
	_refresh_stats(pid)
	_recalc_player(pid)
	if pid == w.local_id:
		w._show_message(Loc.t("msg_researched") % GameData.tech_name(tech_id))
		AudioManager.play_ui("research", w.hud_sys.RESEARCH_DB)
		w.hud_sys._rebuild_commands(true)
