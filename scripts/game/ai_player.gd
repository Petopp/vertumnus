extends RefCounted
# Computergegner: Wirtschaft mit ausgewogenem Sammeln, Bauplan je Epoche,
# Epochenaufstieg, Forschung, gemischte Armee, Angriffswellen und Verteidigung.
# Wird nur auf dem Host aufgerufen und nutzt dieselben Befehle wie ein Spieler.

# Wie dringend jeder Rohstoff gebraucht wird; ab Epoche 9 zaehlt Eisen mehr als Stein
# Bedarf nach den Kosten aus tools/spielwerte.py: fruehe Einheiten brauchen Nahrung und Holz, spaete Eisen und Gold
const RESOURCE_WEIGHTS := {"food": 1.1, "wood": 1.0, "gold": 0.65, "iron": 0.45, "stone": 0.55}
const MIDDLE_WEIGHTS := {"food": 1.0, "wood": 0.8, "gold": 0.85, "iron": 0.75, "stone": 0.45}
const MODERN_WEIGHTS := {"food": 0.85, "wood": 0.65, "gold": 1.0, "iron": 1.1, "stone": 0.35}
const CENTERS := ["settlement", "town_center", "capitol"]
const MILITARY := ["barracks", "archery_range", "stable", "siege_factory", "factory", "airport", "cyber_factory"]
# [Gebaeude, gewuenschte Anzahl, ab so vielen Buergern]
const BUILD_PLAN := [
	["barracks", 1, 6], ["farm", 2, 8], ["archery_range", 1, 8], ["granary", 1, 9], ["stable", 1, 10],
	["temple", 1, 12], ["university", 1, 12], ["tower", 2, 10], ["hospital", 1, 14], ["siege_factory", 1, 12], ["factory", 1, 10],
	["barracks", 2, 14], ["airport", 1, 12], ["farm", 4, 14], ["aa_gun", 2, 12], ["cyber_factory", 1, 12],
	["drone_station", 1, 14], ["laser_defense", 1, 14],
	["factory", 2, 16], ["tower", 4, 16],
]
# Sekunden bis zum naechsten Epochenaufstieg fruehestens, Armeegrenze
const PACE := {"easy": {"epoch": 360.0, "army": 18}, "normal": {"epoch": 270.0, "army": 34}, "hard": {"epoch": 180.0, "army": 55}}
# Spielweisen: jeder Computergegner bekommt zu Beginn eine davon (gespeichert in ai_state["style"]).
# Der fruehste erste Angriff bleibt Sache der Schwierigkeit (AI_LEVELS in world.gd).
#   every  Abstand der Wellen        wave   Wellengroesse        army  Mindestarmee fuer einen Angriff
#   cap    Armeegrenze               keep   Anteil, der daheim bleibt
#   citizens  zusaetzliche Buerger   epoch  Zeit bis zum Aufstieg   rich  Forschung ab Vorrat = Kosten x rich
#   defend Verteidigungsradius       extra  zusaetzliche Gebaeude ueber den Bauplan hinaus
#   raid   Abstand der Ueberfaelle auf Sammler (0 = nie)   raiders  Truppgroesse
## Ab so vielen Gegnern an einer Stelle wird eine sich sammelnde Welle zur Verteidigung zurueckgerufen
const SERIOUS_THREAT := 6
## Zuschlag fuer Umwege und Gelaende bei der Marschzeit der Bodentruppen
const MARCH_DETOUR := 1.3

const STYLES := {
	"balanced": {"every": 1.0, "wave": 1.0, "army": 1.0, "cap": 1.0, "keep": 0.0, "citizens": 0, "epoch": 1.0, "rich": 3.0, "defend": 45.0, "raid": 1.0, "raiders": 4, "extra": {}},
	"aggressive": {"every": 0.7, "wave": 1.3, "army": 0.8, "cap": 1.15, "keep": 0.0, "citizens": -2, "epoch": 1.0, "rich": 4.0, "defend": 40.0, "raid": 0.6, "raiders": 6,
		"extra": {"barracks": 1, "archery_range": 1, "stable": 1, "factory": 1}},
	"defensive": {"every": 1.5, "wave": 0.8, "army": 1.3, "cap": 1.1, "keep": 0.35, "citizens": 0, "epoch": 1.0, "rich": 2.5, "defend": 75.0, "raid": 0.0, "raiders": 0,
		"extra": {"tower": 4, "aa_gun": 2, "laser_defense": 2}},
	"economic": {"every": 1.3, "wave": 1.0, "army": 1.2, "cap": 0.85, "keep": 0.15, "citizens": 6, "epoch": 0.8, "rich": 2.0, "defend": 50.0, "raid": 1.5, "raiders": 3,
		"extra": {"farm": 2, "granary": 1}},
}
# Ueberfaelle: Grundabstand in Sekunden je Schwierigkeit
const RAID_PAUSE := {"easy": 240.0, "normal": 150.0, "hard": 100.0}
# Wie lohnend ein Angriffsziel ist (alles andere zaehlt 1.0)
const TARGET_VALUE := {
	"settlement": 3.0, "town_center": 3.2, "capitol": 3.5,
	"barracks": 2.0, "archery_range": 2.0, "stable": 2.0, "siege_factory": 2.2, "factory": 2.4,
	"airport": 2.4, "cyber_factory": 2.4, "drone_station": 2.0, "dock": 1.8, "naval_yard": 1.8,
	"university": 1.6, "temple": 1.6, "hospital": 1.5, "granary": 1.3, "farm": 1.1, "house": 0.8,
	"tower": 0.5, "aa_gun": 0.5, "laser_defense": 0.5, "wall": 0.15, "gate": 0.2,
}

var world: Node


func _init(owner_world: Node) -> void:
	world = owner_world


func step(pid: int, delta: float) -> void:
	var state: Dictionary = world.ai_state.get(pid, {})
	var player: Dictionary = world.players.get(pid, {})
	if state.is_empty() or player.is_empty():
		return
	if not STYLES.has(String(state.get("style", ""))):
		# Spielstil aus der Lobby, sonst zufaellig
		var wanted := String(world.config.get("peers", {}).get(pid, {}).get("style", ""))
		var names: Array = STYLES.keys()
		state["style"] = wanted if STYLES.has(wanted) else String(names[world.rng.randi() % names.size()])
	for key in ["economy", "build", "military", "attack", "research", "defend", "navy", "raid"]:
		state[key] = float(state.get(key, 2.0)) - delta
	state["age"] = float(state.get("age", 0.0)) + delta
	state["clock"] = float(state.get("clock", 0.0)) + delta
	if float(state["economy"]) > 0.0 and float(state["build"]) > 0.0 and float(state["military"]) > 0.0 \
			and float(state["attack"]) > 0.0 and float(state["research"]) > 0.0 and float(state["defend"]) > 0.0 \
			and float(state["navy"]) > 0.0 and float(state["raid"]) > 0.0:
		return
	var own := _survey(pid)
	if own["centers"].is_empty():
		if not own["citizens"].is_empty() and float(state["build"]) <= 0.0:
			state["build"] = 8.0
			_try_build(pid, "settlement", world.entities[own["citizens"][0]]["pos"])
		return
	var center: Vector3 = world.entities[own["centers"][0]]["pos"]
	var level: Dictionary = world._ai_level(pid)
	var pace: Dictionary = PACE.get(world._ai_difficulty(pid), PACE["normal"])
	if float(state["economy"]) <= 0.0:
		state["economy"] = 2.5
		_economy(pid, state, own, center, level)
	if float(state["navy"]) <= 0.0:
		state["navy"] = 3.0
		_navy(pid, state, own, center)
	if float(state["build"]) <= 0.0:
		state["build"] = 5.0
		# Liegt der Gegner jenseits des Wassers, wird zuerst ein Hafen gebraucht
		if bool(state.get("overseas", false)) and not own["count"].has("dock") and own["citizens"].size() >= 7 \
				and _try_dock(pid, center):
			return
		_construct(pid, own, center, bool(state.get("saving", false)))
	_advance(pid, state, own, pace)
	if float(state["military"]) <= 0.0:
		state["military"] = float(level["train"])
		_train_army(pid, state, own, pace)
	if float(state["research"]) <= 0.0:
		state["research"] = 20.0
		_research(pid, state, own)
	if float(state["defend"]) <= 0.0:
		state["defend"] = 3.0
		_defend(pid, state, own, center)
		_lead_march(pid, state)
	if float(state["raid"]) <= 0.0:
		state["raid"] = 5.0
		_raid(pid, state, own, center)
	if float(state["attack"]) <= 0.0:
		state["attack"] = float(level["every"]) * float(_style(pid)["every"])
		_attack(pid, state, own, level)


func _style(pid: int) -> Dictionary:
	return STYLES.get(String(world.ai_state.get(pid, {}).get("style", "balanced")), STYLES["balanced"])


func _survey(pid: int) -> Dictionary:
	var own := {"centers": [], "citizens": [], "army": [], "buildings": [], "count": {}, "done": {}}
	for id in world.entities.keys():
		var entity: Dictionary = world.entities[id]
		if int(entity.get("owner", -1)) != pid:
			continue
		var type_id := String(entity.get("type", ""))
		if String(entity.get("kind", "")) == "building":
			own["buildings"].append(id)
			own["count"][type_id] = int(own["count"].get(type_id, 0)) + 1
			if float(entity.get("build_progress", 1.0)) >= 1.0:
				own["done"][type_id] = true
			if type_id in CENTERS:
				own["centers"].append(id)
		elif String(entity.get("role", "")) == "citizen":
			own["citizens"].append(id)
		elif String(entity.get("role", "")) != "support":
			own["army"].append(id)
	return own


func _economy(pid: int, state: Dictionary, own: Dictionary, center: Vector3, level: Dictionary) -> void:
	var player: Dictionary = world.players[pid]
	var wanted := int(level["citizens"]) + mini(10, int(player.get("epoch", 1))) + int(_style(pid)["citizens"])
	if own["citizens"].size() < wanted:
		for id in own["centers"]:
			var building: Dictionary = world.entities[id]
			if building.get("queue", []).is_empty() and float(building.get("build_progress", 1.0)) >= 1.0 and world._has_pop_space(pid, 1):
				world._train(pid, id, "citizen")
				break
	# Wer sammelt was?
	var working := {}
	var idle: Array = []
	var gatherers := {}
	for id in own["citizens"]:
		var entity: Dictionary = world.entities[id]
		var status := String(entity.get("state", "idle"))
		if status == "idle":
			world._next_building_site(int(id), entity)
			if String(entity.get("state", "idle")) == "idle":
				idle.append(id)
			continue
		var node_id := int(entity.get("gather_node", 0))
		if world.nodes.has(node_id):
			var resource := String(world.nodes[node_id].get("resource", "food"))
			working[resource] = int(working.get(resource, 0)) + 1
			gatherers[resource] = gatherers.get(resource, []) + [id]
	for id in idle:
		var resource := _needed(player, working)
		if _gather(id, resource, center):
			working[resource] = int(working.get(resource, 0)) + 1
	# Stark ungleiche Vorraete: nach und nach umschichten
	var short := _needed(player, working)
	var rich := ""
	for resource in gatherers.keys():
		if resource != short and (rich == "" or float(player.get(resource, 0)) > float(player.get(rich, 0))):
			rich = resource
	if rich != "" and gatherers[rich].size() > 1 and float(player.get(rich, 0)) > float(player.get(short, 0)) * 2.0 + 300.0:
		_gather(gatherers[rich][0], short, center)


func _needed(player: Dictionary, working: Dictionary) -> String:
	var best := "food"
	var best_score := INF
	var epoch := int(player.get("epoch", 1))
	var weights: Dictionary = MODERN_WEIGHTS if epoch >= 9 else MIDDLE_WEIGHTS if epoch >= 5 else RESOURCE_WEIGHTS
	for resource in weights.keys():
		var weight: float = weights[resource]
		var score := (float(player.get(resource, 0)) + 150.0 * float(working.get(resource, 0))) / weight
		if score < best_score:
			best_score = score
			best = resource
	return best


func _gather(id: int, resource: String, center: Vector3) -> bool:
	var entity: Dictionary = world.entities[id]
	var best := -1
	var best_distance := INF
	var home: int = world.navigation.land_region(center)
	for node_id in world.nodes.keys():
		var node: Dictionary = world.nodes[node_id]
		if String(node.get("kind", "")) == "fish" or String(node.get("resource", "")) != resource or float(node.get("amount", 0.0)) <= 0.0:
			continue
		if world.navigation.land_region(node["pos"]) != home:
			continue
		# Nicht quer ueber die Karte: gemessen vom Dorf aus
		var distance: float = center.distance_to(node["pos"]) + 0.4 * entity["pos"].distance_to(node["pos"])
		if distance < best_distance and center.distance_to(node["pos"]) < 130.0:
			best_distance = distance
			best = node_id
	if best < 0:
		best = world._nearest_node(entity["pos"])
		if best >= 0 and world.navigation.land_region(world.nodes[best]["pos"]) != home:
			best = -1
	if best < 0:
		return false
	world._apply_gather(int(entity["owner"]), [id], best)
	return true


func _available(type_id: String, epoch: int) -> bool:
	var def: Dictionary = GameData.buildings.get(type_id, {})
	return not def.is_empty() and int(def.get("epoch", 1)) <= epoch and epoch <= int(def.get("last_epoch", 15))


func _construct(pid: int, own: Dictionary, center: Vector3, saving: bool) -> void:
	var player: Dictionary = world.players[pid]
	var epoch := int(player.get("epoch", 1))
	# Liegengebliebene Baustellen besetzen
	for id in own["buildings"]:
		var building: Dictionary = world.entities[id]
		if float(building.get("build_progress", 1.0)) < 1.0 and world._builders_at(id, building).is_empty():
			var coming: Array = own["citizens"].filter(func(c): return int(world.entities[c].get("target_id", 0)) == id and String(world.entities[c].get("state", "")) in ["build", "to_build"])
			if coming.is_empty():
				var helper: int = world._find_citizen(pid, building["pos"])
				if helper > 0:
					world._apply_build_order(pid, [helper], id)
				return
	if own["citizens"].is_empty():
		return
	_repair(pid, own)
	var houses := int(own["count"].get("house", 0))
	# Spaetere Einheiten brauchen mehrere Plaetze: frueher vorbauen
	var spare := 5 + int(epoch / 3.0)
	if int(player.get("pop_cap", 0)) - int(player.get("pop", 0)) <= spare and int(player.get("pop_cap", 0)) < 190 and houses < 24:
		_try_build(pid, "house", center)
		return
	# Beim Sparen auf den Aufstieg nur noch Haeuser
	if saving and own["count"].has("barracks"):
		return
	if _upgrade_center(pid, own):
		return
	for plan in BUILD_PLAN:
		var type_id := String(plan[0])
		if not _available(type_id, epoch) or own["citizens"].size() < int(plan[2]):
			continue
		if int(own["count"].get(type_id, 0)) >= int(plan[1]) + int(_style(pid)["extra"].get(type_id, 0)):
			continue
		if _try_build(pid, type_id, center):
			return


func _upgrade_center(pid: int, own: Dictionary) -> bool:
	"""Siedlung zum Stadtzentrum und spaeter zur Hauptstadt ausbauen, wenn danach noch Vorrat bleibt."""
	if not own["done"].has("barracks"):
		return false
	for id in own["centers"]:
		var target: String = world._center_upgrade(String(world.entities[id]["type"]), pid)
		if target == "":
			continue
		var cost: Dictionary = world._upgrade_cost(target)
		if cost.keys().all(func(key): return float(world.players[pid].get(key, 0)) >= float(cost[key]) * 1.5) and world._upgrade(pid, id):
			return true
	return false


func _repair(pid: int, own: Dictionary) -> void:
	"""Ein beschaedigtes Gebaeude ausbessern lassen, wenn dort gerade nicht gekaempft wird.
	Mauerstuecke bleiben aussen vor, sonst stehen alle Buerger an der Mauer."""
	var checked := 0
	for id in own["buildings"]:
		var building: Dictionary = world.entities.get(id, {})
		if building.is_empty() or String(building.get("type", "")) == "wall" or float(building.get("build_progress", 1.0)) < 1.0:
			continue
		if float(building.get("hp", 0)) >= float(building.get("max_hp", 0)) * 0.7:
			continue
		checked += 1
		if checked > 3:
			return
		if _threat(pid, building["pos"], 20.0) != 0:
			continue
		var busy: int = world._builders_at(id, building).size() + own["citizens"].filter(func(c): return int(world.entities[c].get("target_id", 0)) == id and String(world.entities[c].get("state", "")) == "to_build").size()
		if busy >= 2:
			continue
		var helper: int = world._find_citizen(pid, building["pos"])
		if helper > 0 and int(world.entities[helper].get("target_id", 0)) != id:
			world._apply_build_order(pid, [helper], id)
		return


func _try_build(pid: int, type_id: String, center: Vector3) -> bool:
	if not GameData.buildings.has(type_id):
		return false
	if not world._can_afford(pid, world._civ_cost(GameData.buildings[type_id].get("cost", {}), pid, type_id)):
		return false
	for attempt in range(60):
		var angle: float = world.rng.randf_range(0.0, TAU)
		var distance: float = world.rng.randf_range(11.0, 28.0 + attempt * 0.6)
		var position := center + Vector3(cos(angle), 0.0, sin(angle)) * distance
		# Etwas Abstand halten, damit Gassen zum Laufen bleiben
		if type_id != "dock" and world.navigation.land_region(position) != world.navigation.land_region(center):
			continue
		if world._placement_problem(type_id, position) == "" and _roomy(type_id, position):
			return world._place_building(pid, type_id, position)
	return false


func _try_dock(pid: int, center: Vector3) -> bool:
	"""Ein Hafen passt nur ans Ufer: von der Siedlung aus in alle Richtungen bis zum Wasser gehen."""
	if not world._can_afford(pid, world._civ_cost(GameData.buildings["dock"].get("cost", {}), pid, "dock")):
		return false
	var first: float = world.rng.randf_range(0.0, TAU)
	for k in 32:
		var direction := Vector3(cos(first + TAU * k / 32.0), 0.0, sin(first + TAU * k / 32.0))
		var distance := 20.0
		while distance < 160.0:
			var probe := center + direction * distance
			if world._terrain_height(probe.x, probe.z) < world.SEA_LEVEL + 0.25:
				break
			distance += 2.0
		if distance >= 160.0:
			continue
		for back in [6.0, 4.0, 8.0, 2.0, 10.0, 0.0, -2.0]:
			var spot := center + direction * (distance - float(back))
			for yaw in [0.0, PI * 0.5]:
				if world._placement_problem("dock", spot, yaw, pid) == "" and _roomy("dock", spot):
					return world._place_building(pid, "dock", spot, [], false, yaw)
	return false


func _roomy(type_id: String, position: Vector3) -> bool:
	var half: Vector2 = world._extent(type_id, 0.0)
	for entity in world.entities.values():
		if String(entity.get("kind", "")) != "building":
			continue
		var other: Vector2 = world._extent(String(entity["type"]), float(entity.get("yaw", 0.0)))
		if absf(position.x - entity["pos"].x) < half.x + other.x + 2.5 and absf(position.z - entity["pos"].z) < half.y + other.y + 2.5:
			return false
	return true


func _advance(pid: int, state: Dictionary, own: Dictionary, pace: Dictionary) -> void:
	var player: Dictionary = world.players[pid]
	var epoch := int(player.get("epoch", 1))
	if epoch != int(state.get("epoch_seen", epoch)):
		state["age"] = 0.0
	state["epoch_seen"] = epoch
	# Fuer den Aufstieg sparen, sobald die Zeit reif ist
	state["saving"] = epoch < world._max_epoch() and float(state["age"]) >= float(pace["epoch"]) * float(_style(pid)["epoch"]) and own["citizens"].size() >= 8
	if bool(state["saving"]) and world._can_afford(pid, world._queue_cost("epoch", pid)):
		for id in own["centers"]:
			if world._advance_epoch(pid, id):
				state["age"] = 0.0
				return


func _train_army(pid: int, state: Dictionary, own: Dictionary, pace: Dictionary) -> void:
	var epoch := int(world.players[pid].get("epoch", 1))
	if own["army"].size() >= int(float(pace["army"]) * float(_style(pid)["cap"])):
		return
	# Beim Sparen nur eine Mindestverteidigung halten
	if bool(state.get("saving", false)) and own["army"].size() >= 6:
		return
	var foes := _enemy_mix(pid)
	for id in own["buildings"]:
		var building: Dictionary = world.entities[id]
		var type_id := String(building.get("type", ""))
		if not type_id in MILITARY or float(building.get("build_progress", 1.0)) < 1.0 or not building.get("queue", []).is_empty():
			continue
		var candidates: Array = GameData.trains_units(type_id, 1, epoch).filter(func(unit):
			var role := String(GameData.units[unit].get("role", ""))
			if role in ["citizen", "support", "naval"] or unit in world.NO_SUCCESSOR or world.TRANSPORTS.has(unit):
				return false
			# Atombomber baut der Rechner nicht
			return float(GameData.units[unit].get("attack", 0.0)) < 2000.0)
		if not candidates.is_empty():
			world._train(pid, id, _counter_pick(candidates, foes))
	_train_drones(pid, own, foes)
	_train_navy(pid, state, own, foes, epoch)


func _train_drones(pid: int, own: Dictionary, foes: Dictionary) -> void:
	"""Erst Abwehr gegen fremde Drohnen (Abfangdrohnen, ein Stoersender), dann Drohnen gegen Fahrzeuge und Fusstruppen."""
	if not own["done"].has("drone_station") or int(world.players[pid].get("epoch", 1)) < 13:
		return
	var hostile := 0
	for entity in world.entities.values():
		if world.drone_sys.is_drone(entity) and world._is_enemy(pid, int(entity.get("owner", -1))):
			hostile += 1
	var mine := {}
	for id in own["army"]:
		var type_id := String(world.entities[id].get("type", ""))
		mine[type_id] = int(mine.get(type_id, 0)) + 1
	var pick := ""
	if hostile > 0 and int(mine.get("jammer", 0)) < 1:
		pick = "jammer"
	elif hostile > 0 and int(mine.get("interceptor_drone", 0)) < clampi(hostile, 1, 3):
		pick = "interceptor_drone"
	else:
		var machines := float(foes["roles"].get("armor", 0.0)) + float(foes["roles"].get("siege", 0.0)) + float(foes["roles"].get("cyber", 0.0))
		var foot := float(foes["roles"].get("infantry", 0.0)) + float(foes["roles"].get("ranged", 0.0))
		if machines >= 2.0 and int(mine.get("attack_drone", 0)) < 2:
			pick = "attack_drone"
		elif foot >= 6.0 and int(world.players[pid].get("epoch", 1)) >= 14 and int(mine.get("swarm_drone", 0)) < 2:
			pick = "swarm_drone"
		elif machines >= 2.0 and int(mine.get("kamikaze_drone", 0)) < 3:
			pick = "kamikaze_drone"
	if pick == "":
		return
	for id in own["buildings"]:
		var building: Dictionary = world.entities[id]
		if String(building.get("type", "")) == "drone_station" and float(building.get("build_progress", 1.0)) >= 1.0 and building.get("queue", []).is_empty():
			world._train(pid, id, pick)
			return


func _train_navy(pid: int, state: Dictionary, own: Dictionary, foes: Dictionary, epoch: int) -> void:
	"""Kriegsschiffe am Hafen, wenn Wasser trennt oder der Gegner selbst Schiffe hat.
	Hoechstens ein Viertel der Armee faehrt zur See."""
	if not bool(state.get("overseas", false)) and not foes["roles"].has("naval"):
		return
	var ships := 0
	for id in own["army"]:
		if String(world.entities[id].get("role", "")) == "naval" and not world.TRANSPORTS.has(String(world.entities[id].get("type", ""))):
			ships += 1
	if ships >= maxi(2, int(float(own["army"].size()) * 0.25)):
		return
	for id in own["buildings"]:
		var building: Dictionary = world.entities[id]
		var type_id := String(building.get("type", ""))
		if not type_id in ["dock", "naval_yard"] or float(building.get("build_progress", 1.0)) < 1.0 or not building.get("queue", []).is_empty():
			continue
		var candidates: Array = GameData.trains_units(type_id, 1, epoch).filter(func(unit):
			var def: Dictionary = GameData.units[unit]
			if String(def.get("role", "")) != "naval" or world.TRANSPORTS.has(unit) or unit in world.NO_SUCCESSOR:
				return false
			return float(def.get("attack", 0.0)) > 0.0 and float(def.get("attack", 0.0)) < 2000.0)
		if not candidates.is_empty():
			world._train(pid, id, _counter_pick(candidates, foes))
			return


func _enemy_mix(pid: int) -> Dictionary:
	"""Woraus die gegnerischen Armeen bestehen: Anzahl je Rolle und je Waffe."""
	var roles := {}
	var weapons := {}
	var total := 0
	for entity in world.entities.values():
		var owner := int(entity.get("owner", -1))
		if not world._is_enemy(pid, owner) or String(entity.get("kind", "")) != "unit":
			continue
		var role := String(entity.get("role", ""))
		if role in ["citizen", "support"] or float(entity.get("attack", 0)) <= 0.0:
			continue
		roles[role] = float(roles.get(role, 0.0)) + 1.0
		var weapon := String(world._def_of(entity).get("weapon", ""))
		weapons[weapon] = float(weapons.get(weapon, 0.0)) + 1.0
		total += 1
	# Gebaeude zaehlen immer etwas mit, damit auch Belagerung gebaut wird
	roles["building"] = maxf(3.0, float(total) * 0.25)
	return {"roles": roles, "weapons": weapons, "total": total}


func _counter_pick(candidates: Array, foes: Dictionary) -> String:
	"""Bevorzugt Einheiten, die gut gegen die gegnerische Armee sind und wenig von ihr einstecken.
	Gewuerfelt wird trotzdem, damit eine gemischte Truppe entsteht."""
	if int(foes["total"]) < 4:
		return String(candidates[world.rng.randi() % candidates.size()])
	var role_total := 0.0
	for count in foes["roles"].values():
		role_total += float(count)
	var scores: Array = []
	var sum := 0.0
	for unit in candidates:
		var def: Dictionary = GameData.units[unit]
		var weapon := String(def.get("weapon", ""))
		var own_role := String(def.get("role", ""))
		var offence := 0.0
		for target_role in foes["roles"].keys():
			offence += float(foes["roles"][target_role]) * world._damage_multiplier(weapon, target_role)
		offence /= role_total
		var danger := 0.0
		for enemy_weapon in foes["weapons"].keys():
			danger += float(foes["weapons"][enemy_weapon]) * world._damage_multiplier(enemy_weapon, own_role)
		danger /= float(foes["total"])
		var score := pow(offence / (0.5 + danger), 2.0)
		scores.append(score)
		sum += score
	var roll: float = world.rng.randf() * sum
	for i in candidates.size():
		roll -= float(scores[i])
		if roll <= 0.0:
			return String(candidates[i])
	return String(candidates[candidates.size() - 1])


func _research(pid: int, state: Dictionary, own: Dictionary) -> void:
	var player: Dictionary = world.players[pid]
	if bool(state.get("saving", false)):
		return
	for id in own["buildings"]:
		var building: Dictionary = world.entities[id]
		if not building.get("queue", []).is_empty() or float(building.get("build_progress", 1.0)) < 1.0:
			continue
		var categories: Array = GameData.buildings.get(String(building["type"]), {}).get("research", [])
		if categories.is_empty():
			continue
		for tech_id in GameData.techs.keys():
			var tech: Dictionary = GameData.techs[tech_id]
			if not categories.has(String(tech.get("category", ""))) or player.get("techs", []).has(tech_id):
				continue
			var cost: Dictionary = tech.get("cost", {})
			var rich := true
			for key in cost.keys():
				if int(player.get(key, 0)) < float(cost[key]) * float(_style(pid)["rich"]):
					rich = false
			if rich and world._research(pid, id, tech_id):
				return


func _threat(pid: int, center: Vector3, radius: float) -> int:
	var best := 0
	var best_distance := radius
	for id in world.entities.keys():
		var entity: Dictionary = world.entities[id]
		var owner := int(entity.get("owner", -1))
		if not world._is_enemy(pid, owner) or String(entity.get("kind", "")) != "unit":
			continue
		# Getauchte U-Boote ohne eigenes oder verbuendetes Sonar sind unsichtbar
		if world._is_hidden_from(pid, entity):
			continue
		var distance: float = center.distance_to(entity["pos"])
		if distance < best_distance:
			best_distance = distance
			best = id
	return best


func _defend(pid: int, state: Dictionary, own: Dictionary, center: Vector3) -> void:
	var enemy := _threat(pid, center, float(_style(pid)["defend"]))
	if enemy == 0:
		return
	var spot: Vector3 = world.entities[enemy]["pos"]
	var busy := _committed(state)
	# Eine Welle, die sich gerade sammelt, wird nur bei einer ernsten Bedrohung zurueckgerufen
	var serious := _attackers_near(pid, spot, 25.0) >= SERIOUS_THREAT
	if serious and String(state.get("march", {}).get("phase", "")) == "gather":
		state["march"] = {}
		busy = _committed(state)
	var free: Array = own["army"].filter(func(id): return String(world.entities[id].get("state", "idle")) in ["idle", "move"] \
		and not world.TRANSPORTS.has(String(world.entities[id].get("type", ""))) and not busy.has(int(id)))
	if not free.is_empty():
		world._apply_attack_move(pid, free, spot)


func _attackers_near(pid: int, spot: Vector3, radius: float) -> int:
	var count := 0
	for entity in world.entities.values():
		if String(entity.get("kind", "")) == "unit" and world._is_enemy(pid, int(entity.get("owner", -1))) \
				and float(entity.get("attack", 0)) > 0.0 and spot.distance_to(entity["pos"]) < radius:
			count += 1
	return count


func _committed(state: Dictionary) -> Dictionary:
	"""Wer schon eine Aufgabe hat (Welle, Ueberfall, Ueberfahrt): id -> Aufgabe. Jede Einheit hat hoechstens eine."""
	var busy := {}
	var march: Dictionary = state.get("march", {})
	for key in ["ground", "air"]:
		for id in march.get(key, []):
			busy[int(id)] = "march"
	for id in state.get("raid_party", {}).get("units", []):
		busy[int(id)] = "raid"
	for id in state.get("invasion", {}).get("units", []):
		busy[int(id)] = "invasion"
	return busy


func _target_ok(pid: int, aim: Dictionary, building_only: bool = false) -> bool:
	"""Ziel noch gueltig: vorhanden, nicht zerstoert, Besitzer noch im Spiel und wirklich ein Gegner."""
	if aim.is_empty() or int(aim.get("hp", 0)) <= 0:
		return false
	if building_only and String(aim.get("kind", "")) != "building":
		return false
	var owner := int(aim.get("owner", -1))
	return world._is_enemy(pid, owner) and world._is_active(owner)


func _count_wave(state: Dictionary) -> void:
	"""Eine Welle zaehlt erst, wenn wirklich Truppen aufgebrochen sind."""
	state["wave"] = int(state.get("wave", 0)) + 1


func _stand_down(pid: int, units: Array, home: Vector3) -> void:
	"""Kein gueltiges Ziel mehr: Truppe zurueck zur Basis, dort steht sie fuer die naechste Welle bereit."""
	var back: Array = units.filter(func(id): return world.entities.has(id) and String(world.entities[id].get("state", "idle")) in ["idle", "move", "attack_move"])
	if not back.is_empty():
		world._apply_move(pid, back, home)


func _attack(pid: int, state: Dictionary, own: Dictionary, level: Dictionary) -> void:
	# Die letzte Welle sammelt sich noch
	if not state.get("march", {}).is_empty():
		state["attack"] = 20.0
		return
	var style := _style(pid)
	var needed := int(ceil(float(level["army"]) * float(style["army"])))
	if own["army"].size() < needed or (bool(state.get("saving", false)) and own["army"].size() < needed * 2):
		return
	# Erst aufsteigen, dann angreifen (nach der dreifachen Anlaufzeit auch ohne Aufstieg)
	var rise: int = mini(int(level["rise"]), world._max_epoch() - world._start_epoch())
	if int(world.players[pid].get("epoch", 1)) - world._start_epoch() < rise and float(state.get("clock", 0.0)) < float(level["first"]) * 3.0:
		state["attack"] = 30.0
		return
	# Die ersten Wellen sind klein und wachsen dann
	var size := mini(int(level["wave"]), int(level["open"]) + int(level["grow"]) * int(state.get("wave", 0)))
	size = maxi(2, int(round(float(size) * float(style["wave"]))))
	# Vorsichtige Spielweisen lassen einen Teil der Armee daheim
	size = mini(size, own["army"].size() - int(float(own["army"].size()) * float(style["keep"])))
	var target := _pick_target(pid, state, own, size)
	if target <= 0:
		return
	state["target_id"] = target
	var ground: Array = []
	var air: Array = []
	var ships: Array = []
	var busy := _committed(state)
	for id in own["army"]:
		var entity: Dictionary = world.entities[id]
		if ground.size() + air.size() >= size:
			break
		if String(entity.get("state", "idle")) in ["attack", "attack_move", "board"] or busy.has(int(id)):
			continue
		if String(entity.get("role", "")) == "air":
			# Abfangdrohnen koennen keine Gebaeude angreifen und schuetzen das Lager
			if not world.TRANSPORTS.has(String(entity.get("type", ""))) and not String(entity.get("type", "")) in ["interceptor_drone", "scout_drone"]:
				air.append(id)
		elif String(entity.get("role", "")) == "naval":
			if not world.TRANSPORTS.has(String(entity.get("type", ""))):
				ships.append(id)
		else:
			ground.append(id)
	if not ships.is_empty():
		world._apply_attack_move(pid, ships, world.navigation.nearest_water(world.entities[target]["pos"], 8.0))
	if _across_water(own, world.entities[target]["pos"]):
		state["overseas"] = true
		if _embark(pid, state, own, ground, world.entities[target]["pos"], target) or not ships.is_empty():
			_count_wave(state)
		ground = []
		state["attack"] = 25.0
	if ground.is_empty():
		if not air.is_empty():
			world._apply_attack(pid, air, target)
		if not air.is_empty() or not ships.is_empty():
			_count_wave(state)
		return
	# Erst sammeln, dann gemeinsam los; die Flieger starten so, dass sie etwa gleichzeitig ankommen.
	# Gezaehlt wird die Welle erst beim Aufbruch (_lead_march).
	var home: Vector3 = world.entities[own["centers"][0]]["pos"]
	var stage := _stage_point(home, world.entities[target]["pos"])
	world._apply_move(pid, ground, stage)
	state["march"] = {"ground": ground, "air": air, "target": target, "stage": stage, "home": home, "since": 0.0, "phase": "gather", "air_at": 0.0}


func _stage_point(home: Vector3, goal: Vector3) -> Vector3:
	"""Sammelplatz ein Stueck vor dem eigenen Dorf in Richtung Ziel, auf derselben Landmasse."""
	var way := Vector3(goal.x - home.x, 0.0, goal.z - home.z)
	var region: int = world.navigation.land_region(home)
	for share in [0.35, 0.25, 0.15]:
		var spot := home + way.normalized() * minf(55.0, way.length() * float(share))
		if world.navigation.land_region(spot) == region:
			spot.y = world._terrain_height(spot.x, spot.z)
			return spot
	return home


func _alive(pid: int, ids: Array) -> Array:
	return ids.filter(func(id): return world.entities.has(id) and int(world.entities[id].get("owner", -1)) == pid)


func _lead_march(pid: int, state: Dictionary) -> void:
	"""Gesammelte Welle losschicken, sobald fast alle da sind (spaetestens nach 45 s), Flieger zeitversetzt."""
	var march: Dictionary = state.get("march", {})
	if march.is_empty():
		return
	march["since"] = float(march["since"]) + 3.0
	var ground := _alive(pid, march["ground"])
	var air := _alive(pid, march["air"])
	march["ground"] = ground
	march["air"] = air
	var target := int(march["target"])
	var aim: Dictionary = world.entities.get(target, {})
	if not _target_ok(pid, aim):
		# Ziel zerstoert, Besitzer ausgeschieden oder inzwischen verbuendet: neu waehlen (nie einen Verbuendeten)
		target = world._nearest_enemy_building(pid)
		aim = world.entities.get(target, {})
		march["target"] = target
		state["target_id"] = target
	if ground.is_empty() and air.is_empty():
		state["march"] = {}
		return
	if aim.is_empty():
		# Kein Gegner mehr erreichbar: Welle aufloesen, Truppen kehren heim und werden wieder frei
		_stand_down(pid, ground + air, march.get("home", march["stage"]))
		state["march"] = {}
		return
	if String(march["phase"]) == "gather":
		var stage: Vector3 = march["stage"]
		var arrived := ground.filter(func(id): return world.entities[id]["pos"].distance_to(stage) < 14.0).size()
		if float(arrived) < float(ground.size()) * 0.8 and float(march["since"]) < 45.0:
			return
		# Wer unterwegs in einen Kampf geraten ist, bleibt dabei
		var free: Array = ground.filter(func(id): return String(world.entities[id].get("state", "idle")) in ["idle", "move"])
		if free.is_empty() and air.is_empty():
			# Alle unterwegs in Kaempfe verwickelt: keine Welle, die Truppe ist wieder frei
			state["march"] = {}
			return
		if not free.is_empty():
			world._apply_attack_move(pid, free, aim["pos"])
		_count_wave(state)
		march["air_at"] = float(march["since"]) + maxf(0.0, _march_time(free, stage, aim["pos"]) - _flight_time(air, aim["pos"]) - 5.0)
		march["phase"] = "go"
	if float(march["since"]) >= float(march["air_at"]):
		if not air.is_empty():
			world._apply_attack(pid, air, target)
		state["march"] = {}


func _march_time(units: Array, from: Vector3, to: Vector3) -> float:
	"""Voraussichtliche Marschzeit der Bodentruppe: die Formation ist so schnell wie ihr langsamstes Glied
	(z. B. Artillerie); Umwege und Gelaende schlagen mit einem Zuschlag zu Buche."""
	if units.is_empty():
		return 0.0
	var slowest := INF
	for id in units:
		slowest = minf(slowest, float(world.entities[id].get("speed", 5.0)))
	var way := from.distance_to(to) * MARCH_DETOUR
	# Wasser oder Hindernisse dazwischen: deutlich laenger
	if world.navigation.land_region(from) != world.navigation.land_region(to):
		way *= 1.5
	return way / maxf(0.5, slowest)


func _flight_time(air: Array, to: Vector3) -> float:
	var fly := 0.0
	for id in air:
		fly = maxf(fly, world.entities[id]["pos"].distance_to(to) / maxf(1.0, float(world.entities[id].get("speed", 20.0))))
	return fly


func _pick_target(pid: int, state: Dictionary, own: Dictionary, size: int) -> int:
	"""Lohnendes Ziel suchen: wichtige Gebaeude, nicht zu weit weg, nicht zu stark bewacht.
	Ein einmal gewaehlter Gegner wird bevorzugt weiter angegriffen."""
	var home: Vector3 = world.entities[own["centers"][0]]["pos"]
	var guard := _guard_grid(pid)
	var foe := int(state.get("foe", -1))
	if foe >= 0 and not (world._is_enemy(pid, foe) and world._is_active(foe)):
		# Bisheriger Hauptgegner ist ausgeschieden (oder verbuendet): neu bewerten
		foe = -1
		state.erase("foe")
	var best := 0
	var best_score := 0.0
	for id in world.entities.keys():
		var entity: Dictionary = world.entities[id]
		var owner := int(entity.get("owner", -1))
		if not world._is_enemy(pid, owner) or String(entity.get("kind", "")) != "building":
			continue
		if not world._is_active(owner) or int(entity.get("hp", 0)) <= 0:
			continue
		var pos: Vector3 = entity["pos"]
		var defenders := _defenders(guard, pos)
		var value := float(TARGET_VALUE.get(String(entity.get("type", "")), 1.0))
		# Angeschlagene Gebaeude lohnen mehr
		value *= 1.5 - 0.5 * float(entity.get("hp", 1)) / maxf(1.0, float(entity.get("max_hp", 1)))
		var score := value / (home.distance_to(pos) + 80.0) / (1.0 + defenders / maxf(3.0, float(size)))
		if owner == foe:
			score *= 1.4
		if _across_water(own, pos):
			score *= 0.5
		if score > best_score:
			best_score = score
			best = id
	if best > 0:
		state["foe"] = int(world.entities[best].get("owner", -1))
	return best


func _guard_grid(pid: int) -> Dictionary:
	"""Wo stehen gegnerische Kaempfer und Tuerme? Grob in Felder von 25 m einsortiert, Tuerme zaehlen dreifach."""
	var guard := {}
	for entity in world.entities.values():
		var owner := int(entity.get("owner", -1))
		if not world._is_enemy(pid, owner) or float(entity.get("attack", 0)) <= 0.0:
			continue
		var weight := 0.0
		if String(entity.get("kind", "")) == "unit":
			if not String(entity.get("role", "")) in ["citizen", "support"]:
				weight = 1.0
		elif float(entity.get("build_progress", 1.0)) >= 1.0:
			weight = 3.0
		if weight > 0.0:
			var cell := Vector2i(floori(entity["pos"].x / 25.0), floori(entity["pos"].z / 25.0))
			guard[cell] = float(guard.get(cell, 0.0)) + weight
	return guard


func _defenders(guard: Dictionary, pos: Vector3) -> float:
	var cell := Vector2i(floori(pos.x / 25.0), floori(pos.z / 25.0))
	var total := 0.0
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			total += float(guard.get(cell + Vector2i(dx, dz), 0.0))
	return total


func _raid(pid: int, state: Dictionary, own: Dictionary, center: Vector3) -> void:
	"""Kleine, schnelle Trupps ueberfallen gegnerische Sammler, die ungeschuetzt arbeiten,
	und ziehen sich bei Verlusten wieder zurueck."""
	var party: Dictionary = state.get("raid_party", {})
	if not party.is_empty():
		_lead_raid(pid, state, own, party, center)
		return
	var style := _style(pid)
	# Erst nach der ersten Angriffswelle, damit die Schwierigkeit den fruehsten Angriff bestimmt
	if float(style["raid"]) <= 0.0 or int(state.get("wave", 0)) < 1 or bool(state.get("saving", false)):
		return
	if float(state.get("clock", 0.0)) < float(state.get("raid_at", 0.0)):
		return
	var pause: float = float(RAID_PAUSE.get(world._ai_difficulty(pid), 150.0)) * float(style["raid"])
	state["raid_at"] = float(state.get("clock", 0.0)) + pause
	var home: int = world.navigation.land_region(center)
	var marching: Array = state.get("march", {}).get("ground", [])
	var free: Array = own["army"].filter(func(id): return _raider_ok(id, home) and not marching.has(id))
	var count := mini(int(style["raiders"]), free.size())
	# Mindestens die Haelfte der Armee bleibt fuer Wellen und Verteidigung
	if count < 3 or own["army"].size() - count < count:
		return
	var victim := _raid_target(pid, center, home)
	if victim <= 0:
		return
	# Die schnellsten zuerst
	free.sort_custom(func(a, b): return float(world.entities[a].get("speed", 0.0)) > float(world.entities[b].get("speed", 0.0)))
	var units: Array = free.slice(0, count)
	world._apply_attack_move(pid, units, world.entities[victim]["pos"])
	state["raid_party"] = {"units": units, "since": 0.0, "hp": _party_hp(units)}
	state["raids"] = int(state.get("raids", 0)) + 1


func _raider_ok(id: int, home: int) -> bool:
	var entity: Dictionary = world.entities[id]
	if String(entity.get("state", "idle")) != "idle" or float(entity.get("attack", 0)) <= 0.0:
		return false
	if not String(entity.get("role", "")) in ["cavalry", "armor", "infantry", "ranged"] or world.TRANSPORTS.has(String(entity.get("type", ""))):
		return false
	return world.navigation.land_region(entity["pos"]) == home


func _raid_target(pid: int, center: Vector3, home: int) -> int:
	"""Gegnerischer Sammler auf derselben Landmasse, bei dem kaum Wachen stehen; naehere zuerst."""
	var guard := _guard_grid(pid)
	var best := 0
	var best_distance := INF
	for id in world.entities.keys():
		var entity: Dictionary = world.entities[id]
		var owner := int(entity.get("owner", -1))
		if not world._is_enemy(pid, owner) or String(entity.get("role", "")) != "citizen":
			continue
		if int(entity.get("gather_node", 0)) <= 0:
			continue
		var pos: Vector3 = entity["pos"]
		var distance := center.distance_to(pos)
		if distance >= best_distance or _defenders(guard, pos) > 1.0:
			continue
		if world.navigation.land_region(pos) != home:
			continue
		best_distance = distance
		best = id
	return best


func _nearby_citizen(pid: int, point: Vector3, radius: float) -> int:
	var best := 0
	var best_distance := radius
	for id in world.entities.keys():
		var entity: Dictionary = world.entities[id]
		var owner := int(entity.get("owner", -1))
		if not world._is_enemy(pid, owner) or String(entity.get("role", "")) != "citizen":
			continue
		var distance: float = point.distance_to(entity["pos"])
		if distance < best_distance:
			best_distance = distance
			best = id
	return best


func _party_hp(units: Array) -> float:
	var total := 0.0
	for id in units:
		if world.entities.has(id):
			total += float(world.entities[id].get("hp", 0))
	return total


func _lead_raid(pid: int, state: Dictionary, own: Dictionary, party: Dictionary, center: Vector3) -> void:
	"""Ueberfall weiterfuehren: naechsten Sammler in der Naehe suchen oder heimkehren."""
	party["since"] = float(party["since"]) + 5.0
	var units: Array = party["units"].filter(func(id): return world.entities.has(id) and int(world.entities[id].get("owner", -1)) == pid)
	party["units"] = units
	if units.is_empty():
		state["raid_party"] = {}
		return
	# Zu viele Verluste oder zu lange unterwegs: zurueck nach Hause
	if _party_hp(units) < float(party["hp"]) * 0.5 or float(party["since"]) > 100.0:
		world._apply_move(pid, units, center)
		state["raid_party"] = {}
		return
	var busy := units.any(func(id): return String(world.entities[id].get("state", "")) in ["attack", "attack_move"])
	if busy:
		return
	var next := _nearby_citizen(pid, world.entities[units[0]]["pos"], 35.0)
	if next > 0:
		world._apply_attack_move(pid, units, world.entities[next]["pos"])
	else:
		world._apply_move(pid, units, center)
		state["raid_party"] = {}


func _across_water(own: Dictionary, point: Vector3) -> bool:
	if own["centers"].is_empty():
		return false
	var home: int = world.navigation.land_region(world.entities[own["centers"][0]]["pos"])
	return world.navigation.land_region(point) != home


func _transport(own: Dictionary) -> int:
	var found := 0
	for id in own["army"]:
		if world.entities.has(id) and world.TRANSPORTS.has(String(world.entities[id].get("type", ""))):
			# Ein Hubschrauber kommt ueberall hin; ein beladenes Schiff geht aber vor
			if found == 0 or world._is_air_transport(world.entities[id]) or not world.entities[id].get("cargo", []).is_empty():
				found = id
	return found


func _train_carrier(pid: int, own: Dictionary, building_type: String) -> bool:
	var epoch := int(world.players[pid].get("epoch", 1))
	for id in own["buildings"]:
		var building: Dictionary = world.entities[id]
		if String(building.get("type", "")) != building_type or float(building.get("build_progress", 1.0)) < 1.0 or not building.get("queue", []).is_empty():
			continue
		var carriers: Array = GameData.trains_units(building_type, 1, epoch).filter(func(unit): return world.TRANSPORTS.has(unit))
		if not carriers.is_empty():
			world._train(pid, id, String(carriers[carriers.size() - 1]))
			return true
	return false


func _embark(pid: int, state: Dictionary, own: Dictionary, ground: Array, point: Vector3, target: int = 0) -> bool:
	if not state.get("invasion", {}).is_empty() or ground.size() < 3:
		return false
	var ship := _transport(own)
	if ship == 0 or not world.entities[ship].get("cargo", []).is_empty():
		return false
	var home: int = world.navigation.land_region(world.entities[own["centers"][0]]["pos"])
	var crew: Array = ground.filter(func(id): return world._can_board(world.entities[id]) and world.navigation.land_region(world.entities[id]["pos"]) == home)
	crew = crew.slice(0, int(world.TRANSPORTS[String(world.entities[ship]["type"])]))
	if crew.size() < 3:
		return false
	world._apply_board(pid, crew, ship)
	state["invasion"] = {"ship": ship, "units": crew, "target": point, "target_id": target, "phase": "board", "since": 0.0, "tries": 0}
	return true


func _navy(pid: int, state: Dictionary, own: Dictionary, center: Vector3) -> void:
	"""Hafen und Transporter bereithalten und die Ueberfahrt fuehren (nur noetig, wenn Wasser trennt)."""
	# Das zuletzt gewaehlte Angriffsziel, sonst das naechste fremde Gebaeude
	var target := int(state.get("target_id", 0))
	var aim: Dictionary = world.entities.get(target, {})
	if not _target_ok(pid, aim, true):
		target = world._nearest_enemy_building(pid)
		state["target_id"] = target
	if target > 0:
		state["overseas"] = _across_water(own, world.entities[target]["pos"])
	var invasion: Dictionary = state.get("invasion", {})
	_watch_dock(pid, state, own)
	if bool(state.get("overseas", false)) and invasion.is_empty():
		var carrier := _transport(own)
		# Ab dem Flugzeitalter lieber ein Transporthubschrauber, sonst ein Schiff
		if carrier == 0 or not world._is_air_transport(world.entities[carrier]):
			if not _train_carrier(pid, own, "airport") and carrier == 0:
				_train_carrier(pid, own, "dock")
	if invasion.is_empty():
		# Beladener Transporter ohne Auftrag (Nachzuegler eingestiegen): Ueberfahrt fortsetzen
		var loaded := _transport(own)
		if loaded > 0 and target > 0 and not world.entities[loaded].get("cargo", []).is_empty():
			state["invasion"] = {"ship": loaded, "units": world.entities[loaded]["cargo"].map(func(c): return int(c["id"])),
				"target": world.entities[target]["pos"], "target_id": target, "phase": "board", "since": 99.0, "tries": 0}
		return
	var ship: Dictionary = world.entities.get(int(invasion["ship"]), {})
	if ship.is_empty():
		_release(invasion["units"])
		state["invasion"] = {}
		return
	invasion["since"] = float(invasion["since"]) + 3.0
	# Zielgebaeude unterwegs zerstoert oder Besitzer ausgeschieden: anderes gegnerisches Ziel, sonst heimkehren
	var goal_id := int(invasion.get("target_id", 0))
	if goal_id > 0 and not _target_ok(pid, world.entities.get(goal_id, {}), true):
		invasion["target_id"] = target
		invasion["target"] = world.entities[target]["pos"] if target > 0 else center
	var cargo: int = ship.get("cargo", []).size()
	if String(invasion["phase"]) == "board":
		var coming: Array = invasion["units"].filter(func(id): return world.entities.has(id) and String(world.entities[id].get("state", "")) == "board")
		if cargo > 0 and (coming.is_empty() or float(invasion["since"]) > 45.0):
			# Wer noch nicht da ist, bleibt zurueck (sonst steigt er spaeter in ein fahrendes Schiff)
			_release(coming)
			world._apply_unload(pid, [int(invasion["ship"])], _drop_point(ship, invasion["target"], center))
			invasion["phase"] = "sail"
			invasion["since"] = 0.0
		elif cargo == 0 and (coming.is_empty() or float(invasion["since"]) > 60.0):
			_release(coming)
			state["invasion"] = {}
		return
	if cargo == 0:
		var landed: Array = invasion["units"].filter(func(id): return world.entities.has(id))
		if not landed.is_empty():
			world._apply_attack_move(pid, landed, invasion["target"])
		state["invasion"] = {}
		return
	if String(ship.get("state", "idle")) == "idle" or float(invasion["since"]) > 90.0:
		invasion["since"] = 0.0
		invasion["tries"] = int(invasion["tries"]) + 1
		# Notfalls an einer anderen Stelle der Zielinsel landen
		var from := center
		if int(invasion["tries"]) > 1:
			# Andere Seite der Insel probieren
			from = invasion["target"] + Vector3.RIGHT.rotated(Vector3.UP, world.rng.randf_range(0.0, TAU)) * 100.0
		if int(invasion["tries"]) > 8:
			# Aufgeben und die Truppe zurueckbringen
			invasion["target"] = center
		world._apply_unload(pid, [int(invasion["ship"])], _drop_point(ship, invasion["target"], from if invasion["target"] != center else invasion["target"] + Vector3.RIGHT * 100.0))


func _beach(target: Vector3, from: Vector3) -> Vector3:
	"""Erstes tiefes Wasser vom Ziel aus in Richtung 'from'."""
	var direction := Vector3(from.x - target.x, 0.0, from.z - target.z).normalized()
	if direction == Vector3.ZERO:
		direction = Vector3.RIGHT
	var distance := 0.0
	while distance < 220.0:
		var probe := target + direction * distance
		if world._terrain_height(probe.x, probe.z) < world.SEA_LEVEL - 0.4:
			return probe + direction * 3.0
		distance += 2.0
	return world._nearest_water(target)


func _release(units: Array) -> void:
	"""Wartende am Ufer wieder freigeben."""
	for id in units:
		if world.entities.has(id) and String(world.entities[id].get("state", "")) == "board":
			world.entities[id]["state"] = "idle"
			world.entities[id]["target_id"] = 0


func _drop_point(ship: Dictionary, target: Vector3, from: Vector3) -> Vector3:
	"""Wo abgesetzt wird: Strand fuer Schiffe, kurz vor dem Ziel fuer Hubschrauber."""
	if not world._is_air_transport(ship):
		return _beach(target, from)
	var way := Vector3(from.x - target.x, 0.0, from.z - target.z).normalized()
	return target + way * 16.0


func _watch_dock(pid: int, state: Dictionary, own: Dictionary) -> void:
	"""Kommt eine Hafenbaustelle nicht voran (Bauplatz unerreichbar), wird sie aufgegeben."""
	for id in own["buildings"]:
		var building: Dictionary = world.entities.get(id, {})
		if String(building.get("type", "")) != "dock" or float(building.get("build_progress", 1.0)) >= 1.0:
			continue
		var progress := float(building["build_progress"])
		if progress > float(state.get("dock_progress", -1.0)) + 0.001:
			state["dock_progress"] = progress
			state["dock_stall"] = 0.0
		else:
			state["dock_stall"] = float(state.get("dock_stall", 0.0)) + 3.0
		if float(state.get("dock_stall", 0.0)) > 75.0:
			state["dock_stall"] = 0.0
			state["dock_progress"] = -1.0
			world._destroy_own(pid, id)
			# Auch aus der laufenden Uebersicht streichen, sonst greifen spaetere Schritte ins Leere
			own["buildings"].erase(id)
			own["count"]["dock"] = int(own["count"].get("dock", 1)) - 1
			if int(own["count"]["dock"]) <= 0:
				own["count"].erase("dock")
		return
	state["dock_progress"] = -1.0
	state["dock_stall"] = 0.0
