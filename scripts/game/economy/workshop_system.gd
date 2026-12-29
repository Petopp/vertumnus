extends RefCounted
# Betriebe: Holzfaellerhuette (faellt und pflanzt nach), Bergwerk und Grube (foerdern), Saegewerk, Koehlerei und
# Schmelze (verarbeiten). "from": Verbrauch je Schub, "batch": Ertrag je Schub, "rate": Ertrag je Arbeiter und Sekunde.
# Jeder Betrieb hat wie ein Bauernhof einen Arbeitsplatz als Knoten (building["farm_node"], node["workshop"]).
# Holzfaeller tragen zusaetzlich building-Nummer in entity["post"]; sie gilt nur, solange sie einen Sammelauftrag haben.

const CivBonus := preload("res://scripts/game/civ_bonus.gd")
const TYPES := {
	"lumber_camp": {"workers": 3, "good": "wood"},
	"sawmill": {"workers": 2, "good": "planks", "from": {"wood": 5}, "batch": 5, "rate": 0.5, "sound": "saw_work"},
	"charcoal_kiln": {"workers": 2, "good": "coal", "from": {"wood": 10}, "batch": 5, "rate": 0.4, "sound": "kiln"},
	"smelter": {"workers": 3, "good": "metal", "from": {"iron": 6, "coal": 3}, "batch": 6, "rate": 0.34, "sound": "smelter"},
	"mine": {"workers": 4, "good": "iron", "from": {}, "batch": 5, "rate": 0.75, "sound": "mine_cart"},
	"armory": {"workers": 2, "good": "weapons", "from": {"metal": 3, "coal": 2}, "batch": 5, "rate": 0.4, "sound": "smelter"},
	"brickworks": {"workers": 2, "good": "bricks", "from": {"coal": 2}, "batch": 8, "rate": 0.6, "sound": "kiln"},
	"oil_pump": {"workers": 2, "good": "oil", "from": {}, "batch": 5, "rate": 0.8, "sound": "winch"},
	# Ohne Oel macht die Raffinerie Treibstoff aus Kohle ("instead"), damit niemand ohne Oelfund festsitzt
	"refinery": {"workers": 3, "good": "fuel", "from": {"oil": 6}, "instead": {"coal": 10}, "batch": 6, "rate": 0.4, "sound": "smelter"},
	"pit": {"workers": 4, "good": "", "from": {}, "batch": 5, "rate": 0.8, "sound": "winch"},
}
## Was ein Bergwerk foerdern kann, in der Reihenfolge des Knopfs
const MINE_ORES := ["iron", "gold", "coal", "stone"]
## So nah muss ein Bodenschatz an der Grube liegen, so weit holt das Bergwerk offene Vorkommen
const PIT_REACH := 9.0
const MINE_REACH := 18.0
## Holt aus Bodenschaetzen: [was, unter dem Meer, wie nah]
const DRILLS := {"pit": [["gold", "iron", "coal"], false, PIT_REACH], "oil_pump": [["oil"], false, PIT_REACH], "oil_rig": [["oil"], true, 14.0]}
## Ohne offenes Vorkommen schoepft das Bergwerk langsam aus dem Fels
const BARE_ROCK := 0.45
const RADIUS := 22.0
## Holzfaeller mit Huette arbeiten schneller als ohne
const CAMP_BONUS := 0.25
## So viel Holz lassen Saegewerk und Koehlerei immer im Vorrat
const RESERVE := 50
## Alle so viele Sekunden waechst ein Baum nach, bis genug im Umkreis stehen
const PLANT_TIME := 45.0
const PLANT_LIMIT := 14
const SAPLING_WOOD := 100
const GROW_TIME := 90.0
const JOBS := ["to_node", "gather", "to_drop"]

var w: GameWorld
var tick := 0.0
var saplings := {}


func _init(world: GameWorld) -> void:
	w = world


func is_workshop(entity: Dictionary) -> bool:
	return TYPES.has(String(entity.get("type", "")))


func open(building: Dictionary) -> void:
	"""Fertiger Betrieb: Arbeitsplatz an der freiesten Seite einrichten, moeglichst vorn."""
	if w.nodes.has(int(building.get("farm_node", 0))):
		return
	var type_id := String(building["type"])
	var half := w._extent(type_id, float(building.get("yaw", 0.0)))
	var spot: Vector3 = building["pos"]
	for side in [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1)]:
		var turned: Vector2 = side.rotated(-float(building.get("yaw", 0.0)))
		var tried: Vector3 = building["pos"] + Vector3(turned.x * (half.x + 1.4), 0.0, turned.y * (half.y + 1.4))
		if w.navigation == null or w.navigation.is_walkable(tried):
			spot = tried
			break
	spot.y = w._terrain_height(spot.x, spot.z)
	var id := w.next_node_id
	w.build_sys._create_node("wood", spot, {"farm": int(building["id"]), "workshop": type_id, "owner": int(building["owner"])})
	w.nodes[id]["resource"] = String(TYPES[type_id]["good"])
	w.nodes[id]["amount"] = 1000000
	w.nodes[id]["max_amount"] = 1000000
	building["farm_node"] = id
	building["workers"] = 0
	_look_for_ore(building)
	announce(id)


func announce(id: int) -> void:
	"""Neue Vorkommen gehen einzeln an die Mitspieler."""
	if not Net.is_host or w.multiplayer.multiplayer_peer == null:
		return
	for recipient in w.world_clients:
		w._sync_new_node.rpc_id(int(recipient), id, w.nodes[id])


func camp_of(entity: Dictionary) -> Dictionary:
	"""Huette, fuer die der Buerger gerade arbeitet."""
	if int(entity.get("gather_node", 0)) == 0 or String(entity.get("state", "")) not in JOBS:
		return {}
	var camp: Dictionary = w.entities.get(int(entity.get("post", 0)), {})
	return camp if not camp.is_empty() and int(camp.get("owner", -1)) == int(entity.get("owner", -2)) else {}


func staff(building_id: int) -> int:
	var building: Dictionary = w.entities.get(building_id, {})
	var node_id := int(building.get("farm_node", 0))
	var count := 0
	for entity in w.entities.values():
		if String(entity.get("role", "")) != "citizen" or int(entity.get("gather_node", 0)) == 0 or String(entity.get("state", "")) not in JOBS:
			continue
		if int(entity.get("post", 0)) == building_id or int(entity["gather_node"]) == node_id:
			count += 1
	return count


func free_places(building_id: int) -> int:
	var building: Dictionary = w.entities.get(building_id, {})
	if not is_workshop(building) or not w.nodes.has(int(building.get("farm_node", 0))):
		return 0
	return maxi(0, int(TYPES[building["type"]]["workers"]) - staff(building_id))


func hire(owner: int, ids: Array, node_id: int) -> Array:
	"""Wer im Betrieb noch Platz findet; wer dort schon arbeitet, bleibt."""
	var building_id := int(w.nodes[node_id].get("farm", 0))
	var building: Dictionary = w.entities.get(building_id, {})
	if int(building.get("owner", -1)) != owner:
		return []
	var places := free_places(building_id)
	var taken: Array = []
	for raw_id in ids:
		var entity: Dictionary = w.entities.get(int(raw_id), {})
		if int(entity.get("owner", -1)) != owner or String(entity.get("role", "")) != "citizen":
			continue
		if int(entity.get("gather_node", 0)) == node_id or (int(entity.get("post", 0)) == building_id and not camp_of(entity).is_empty()):
			continue
		if places <= 0:
			break
		places -= 1
		taken.append(int(raw_id))
	if taken.is_empty() and owner == w.local_id:
		w._show_message(Loc.t("Hier sind alle Arbeitsplätze besetzt"))
	return taken


func assign(entity: Dictionary, node_id: int) -> void:
	entity.erase("post")
	if String(w.nodes[node_id].get("workshop", "")) == "lumber_camp":
		entity["post"] = int(w.nodes[node_id]["farm"])


func tree_for(camp: Dictionary, from: Vector3) -> int:
	"""Naechster ausgewachsener Baum im Umkreis der Huette."""
	var best := -1
	var best_distance := INF
	var center: Vector3 = camp["pos"]
	for id in w._nodes_near(center.x, center.z, RADIUS):
		var node: Dictionary = w.nodes[id]
		if String(node.get("kind", "")) != "wood" or node.has("farm") or float(node.get("amount", 0.0)) <= 0.0 or float(node.get("young", 0.0)) > 0.0:
			continue
		if center.distance_to(node["pos"]) > RADIUS:
			continue
		var distance: float = from.distance_to(node["pos"])
		if distance < best_distance:
			best_distance = distance
			best = id
	return best


func continue_work(entity: Dictionary) -> bool:
	"""Holzfaeller einer Huette: naechster Baum, sonst zurueck zur Huette. false: arbeitet fuer keine Huette."""
	var camp := camp_of(entity)
	if camp.is_empty():
		return false
	var next := tree_for(camp, entity["pos"])
	if next < 0:
		next = int(camp.get("farm_node", 0))
	if not w.nodes.has(next):
		return false
	entity["state"] = "to_node"
	entity["gather_node"] = next
	entity["target"] = w.nodes[next]["pos"]
	w.move_sys._start_path(entity, w.nodes[next]["pos"])
	return true


func work(entity: Dictionary, node: Dictionary, delta: float) -> void:
	"""Buerger steht am Arbeitsplatz des Betriebs."""
	var building: Dictionary = w.entities.get(int(node["farm"]), {})
	if building.is_empty():
		return
	if String(node["workshop"]) == "lumber_camp":
		# Nichts zu faellen: warten, bis Nachgepflanztes gross ist
		entity["gather_type"] = "wait"
		entity["work_time"] = float(entity.get("work_time", 0.0)) - delta
		if float(entity["work_time"]) <= 0.0:
			entity["work_time"] = 2.0
			if tree_for(building, entity["pos"]) >= 0:
				entity["gather_type"] = "wood"
				continue_work(entity)
		return
	var owner := int(entity["owner"])
	if not busy(building, false):
		entity["gather_type"] = "wait"
		return
	var type_id := String(building["type"])
	var spec: Dictionary = TYPES[type_id]
	var good := good_of(building)
	entity["gather_type"] = good
	entity["sound_cd"] = float(entity.get("sound_cd", 0.0)) - delta
	if owner == w.local_id and float(building.get("sound_at", -INF)) < w.match_time:
		building["sound_at"] = w.match_time + w.rng.randf_range(4.5, 6.5)
		w._work_sound(String(spec["sound"]), node["pos"], -9.0)
	var rate := float(spec["rate"]) * w.economy_sys.work_factor(entity) * (1.0 + w.economy_sys.effect(owner, "gather_all"))
	if spec["from"].is_empty():
		rate *= _dig_bonus(owner, good)
	var amount := rate * delta
	if DRILLS.has(type_id):
		_dig(building, w.geology_sys.deposits[int(building["site"])], amount)
	elif type_id == "mine":
		var vein: Dictionary = w.nodes.get(int(building.get("vein", 0)), {})
		if vein.is_empty():
			amount *= BARE_ROCK
		else:
			_dig(building, vein, amount)
	building["sawn"] = float(building.get("sawn", 0.0)) + amount
	var batch := int(spec["batch"])
	if float(building["sawn"]) >= batch:
		building["sawn"] = float(building["sawn"]) - batch
		building["made"] = int(building.get("made", 0)) + batch
		var used := recipe(building)
		for key in used:
			w.players[owner][key] = int(w.players[owner].get(key, 0)) - int(used[key])
		w.players[owner][good] = int(w.players[owner].get(good, 0)) + batch


func _dig_bonus(owner: int, ore: String) -> float:
	"""Forschung und Voelkerbonus; fuer Kohle gilt, was fuer Eisen gilt."""
	var source := "iron" if ore == "coal" else ore
	return 1.0 + w.economy_sys.effect(owner, "gather_" + source) + CivBonus.value(w._civ_of(owner), "economy", source)


func _dig(building: Dictionary, from: Dictionary, amount: float) -> void:
	if w.infinite_resources:
		return
	from["amount"] = maxf(0.0, float(from["amount"]) - amount)
	building["left"] = int(from["amount"])
	if float(from["amount"]) > 0.0:
		return
	if from.has("id"):
		w.economy_sys._remove_node(int(from["id"]))
	_look_for_ore(building)


func good_of(building: Dictionary) -> String:
	if String(building["type"]) in ["mine", "pit", "oil_pump"]:
		return String(building.get("ore", TYPES[building["type"]]["good"]))
	return String(TYPES[building["type"]]["good"])


func recipe(building: Dictionary) -> Dictionary:
	"""Was der naechste Schub verbraucht: das Uebliche oder der Ersatz, wenn nur der da ist."""
	var spec: Dictionary = TYPES[building["type"]]
	var usual: Dictionary = spec.get("from", {})
	if not spec.has("instead"):
		return usual
	var stock: Dictionary = w.players.get(int(building.get("owner", -1)), {})
	if usual.keys().all(func(key): return int(stock.get(key, 0)) >= int(usual[key])):
		return usual
	var other: Dictionary = spec["instead"]
	return other if other.keys().all(func(key): return int(stock.get(key, 0)) >= int(other[key]) + RESERVE) else usual


func short_of(building: Dictionary) -> String:
	"""Welche Ware im Vorrat fehlt, sonst leer."""
	var stock: Dictionary = w.players.get(int(building.get("owner", -1)), {})
	var from := recipe(building)
	for key in from:
		if int(stock.get(key, 0)) < int(from[key]) + (RESERVE if key == "wood" else 0):
			return key
	return ""


func busy(building: Dictionary, staffed: bool = true) -> bool:
	"""Wird hier gerade gearbeitet? Gilt auf jedem Rechner, auch fuer Traeger und Bewegungen."""
	if building.is_empty() or staffed and int(building.get("workers", 0)) <= 0:
		return false
	if String(building["type"]) == "lumber_camp":
		return true
	return not bool(building.get("paused", false)) and good_of(building) != "" and short_of(building) == ""


func _look_for_ore(building: Dictionary) -> void:
	"""Grube: Bodenschatz darunter. Bergwerk: offenes Vorkommen der gewaehlten Art am Berg."""
	var type_id := String(building["type"])
	if DRILLS.has(type_id):
		var site: int = w.geology_sys.nearest(building["pos"], DRILLS[type_id][2], DRILLS[type_id][0], DRILLS[type_id][1])
		building["site"] = site
		building["ore"] = "" if site < 0 else String(w.geology_sys.deposits[site]["ore"])
		building["left"] = 0 if site < 0 else int(w.geology_sys.deposits[site]["amount"])
	elif type_id == "mine":
		if not building.has("ore"):
			building["ore"] = _richest(building)
		var vein := _vein(building, String(building["ore"]))
		building["vein"] = vein
		building["left"] = 0 if vein == 0 else int(w.nodes[vein]["amount"])
	else:
		return
	var place: Dictionary = w.nodes.get(int(building.get("farm_node", 0)), {})
	if not place.is_empty():
		place["resource"] = String(building["ore"])


func _vein(building: Dictionary, ore: String) -> int:
	var center: Vector3 = building["pos"]
	var best := 0
	var best_distance := MINE_REACH
	for id in w._nodes_near(center.x, center.z, MINE_REACH):
		var node: Dictionary = w.nodes[id]
		if String(node.get("kind", "")) != ore or node.has("farm") or float(node.get("amount", 0.0)) <= 0.0:
			continue
		var distance: float = center.distance_to(node["pos"])
		if distance < best_distance:
			best_distance = distance
			best = id
	return best


func _richest(building: Dictionary) -> String:
	"""Neues Bergwerk: das naechste offene Vorkommen, sonst Eisen."""
	for ore in MINE_ORES:
		if _vein(building, ore) > 0:
			return ore
	return MINE_ORES[0]


func change_ore(owner: int, id: int, ore: String = "") -> void:
	"""Bergwerk auf einen anderen Rohstoff umstellen; ohne Angabe der naechste in der Reihe."""
	var building: Dictionary = w.entities.get(id, {})
	if String(building.get("type", "")) != "mine" or int(building.get("owner", -1)) != owner:
		return
	building["ore"] = ore if ore in MINE_ORES else MINE_ORES[(MINE_ORES.find(good_of(building)) + 1) % MINE_ORES.size()]
	building["sawn"] = 0.0
	_look_for_ore(building)


func step(delta: float) -> void:
	"""Nur beim Gastgeber: Belegung zaehlen, Baeume nachpflanzen."""
	tick += delta
	if tick < 1.0:
		return
	var passed := tick
	tick = 0.0
	for id in w.entities.keys():
		var building: Dictionary = w.entities[id]
		if not is_workshop(building) or float(building.get("build_progress", 1.0)) < 1.0:
			continue
		if not w.nodes.has(int(building.get("farm_node", 0))):
			open(building)
		building["workers"] = staff(id)
		_look_for_ore(building)
		if String(building["type"]) != "lumber_camp" or int(building["workers"]) == 0 or bool(building.get("paused", false)):
			continue
		building["plant"] = float(building.get("plant", PLANT_TIME * 0.5)) - passed
		if float(building["plant"]) <= 0.0:
			building["plant"] = PLANT_TIME
			_plant(building)


func _plant(camp: Dictionary) -> void:
	var center: Vector3 = camp["pos"]
	var sample := {"model": "tree_maple_b", "size": 3.6}
	var trees := 0
	for id in w._nodes_near(center.x, center.z, RADIUS):
		var node: Dictionary = w.nodes[id]
		if String(node.get("kind", "")) == "wood" and not node.has("farm") and center.distance_to(node["pos"]) <= RADIUS:
			trees += 1
			if node.has("model"):
				sample = {"model": node["model"], "size": node["size"]}
	if trees >= PLANT_LIMIT:
		return
	for attempt in 24:
		var angle := w.rng.randf() * TAU
		var spot := center + Vector3(cos(angle), 0.0, sin(angle)) * w.rng.randf_range(9.0, RADIUS - 3.0)
		spot.y = w._terrain_height(spot.x, spot.z)
		if spot.y < w.SEA_LEVEL + 0.5 or not w.navigation.is_walkable(spot) or not _open_ground(spot):
			continue
		var id := w.next_node_id
		var look := sample.duplicate()
		look["yaw"] = w.rng.randf() * TAU
		look["young"] = GROW_TIME
		w.build_sys._create_node("wood", spot, look)
		w.nodes[id]["amount"] = SAPLING_WOOD
		w.nodes[id]["max_amount"] = SAPLING_WOOD
		announce(id)
		return


func _open_ground(spot: Vector3) -> bool:
	for id in w._nodes_near(spot.x, spot.z, 2.4):
		if Vector2(w.nodes[id]["pos"].x - spot.x, w.nodes[id]["pos"].z - spot.z).length() < 2.2:
			return false
	for entity in w.entities.values():
		if String(entity.get("kind", "")) != "building":
			continue
		var half := w._extent(String(entity["type"]), float(entity.get("yaw", 0.0)))
		if absf(entity["pos"].x - spot.x) < half.x + 2.5 and absf(entity["pos"].z - spot.z) < half.y + 2.5:
			return false
	return true


func grow(delta: float) -> void:
	"""Laeuft auf jedem Rechner: junge Baeume werden groesser."""
	for id in saplings.keys():
		var node: Dictionary = w.nodes.get(id, {})
		if node.is_empty() or not w.node_visuals.has(id):
			saplings.erase(id)
			continue
		var before := float(node.get("young", 0.0))
		node["young"] = maxf(0.0, before - delta)
		# Das gemeinsame Zeichnen baut sein Feld neu auf, deshalb nur in groben Stufen wachsen
		if ceili(before / 15.0) != ceili(float(node["young"]) / 15.0):
			_size(id, node)
		if float(node["young"]) <= 0.0:
			node.erase("young")
			saplings.erase(id)


func watch(id: int, node: Dictionary) -> void:
	"""Beim Anlegen der Darstellung, vor dem gemeinsamen Zeichnen."""
	if float(node.get("young", 0.0)) > 0.0:
		saplings[id] = true
		_size(id, node)


func _size(id: int, node: Dictionary) -> void:
	var root: Node3D = w.node_visuals[id]["root"]
	root.scale = Vector3.ONE * lerpf(1.0, 0.3, ceilf(float(node["young"]) / 15.0) * 15.0 / GROW_TIME)
	if root.has_meta("batched"):
		w.nature_batch.touch(root)


func toggle(owner: int, id: int) -> void:
	var building: Dictionary = w.entities.get(id, {})
	if is_workshop(building) and int(building.get("owner", -1)) == owner:
		building["paused"] = not bool(building.get("paused", false))


func info_lines(building: Dictionary) -> Array:
	var type_id := String(building["type"])
	var missing := int(TYPES[type_id]["workers"]) - int(building.get("workers", 0))
	var staffed: String = Loc.t("Arbeiter: %d / %d") % [int(building.get("workers", 0)), int(TYPES[type_id]["workers"])]
	if missing > 0:
		staffed += " (" + Loc.t("%d fehlen" if missing > 1 else "%d fehlt") % missing + ")"
	var lines: Array = [staffed]
	if int(building.get("workers", 0)) == 0:
		lines.append(Loc.t("Bürger auswählen und rechts anklicken"))
	elif type_id == "lumber_camp":
		lines.append(Loc.t("Nachpflanzen: aus") if bool(building.get("paused", false)) else Loc.t("Nachpflanzen: an"))
	elif bool(building.get("paused", false)):
		lines.append(Loc.t("Angehalten"))
	elif short_of(building) != "":
		lines.append(Loc.t("Wartet auf %s") % Loc.t(w.RESOURCE_NAMES[short_of(building)]))
	if type_id not in ["mine", "pit", "oil_pump"]:
		return lines
	var ore := good_of(building)
	if ore == "":
		lines.append(Loc.t("Hier liegt kein Öl, es gibt nichts zu fördern") if type_id == "oil_pump" else Loc.t("Hier liegt kein Bodenschatz, es gibt nichts zu fördern"))
	elif int(building.get("left", 0)) > 0:
		lines.append(Loc.t("Fördert %s, noch %d übrig") % [Loc.t(w.RESOURCE_NAMES[ore]), int(building["left"])])
	else:
		lines.append(Loc.t("Fördert %s langsam aus dem Fels") % Loc.t(w.RESOURCE_NAMES[ore]))
	return lines
