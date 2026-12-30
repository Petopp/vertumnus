extends RefCounted
# Betriebe: Holzfaellerhuette (faellt und pflanzt nach), Steinmetz (baut Felsen im Umkreis ab), Bergwerk und Grube (foerdern), Saegewerk, Koehlerei und
# Schmelze (verarbeiten). "from": Verbrauch je Schub, "batch": Ertrag je Schub, "rate": Ertrag je Arbeiter und Sekunde.
# Jeder Betrieb hat wie ein Bauernhof einen Arbeitsplatz als Knoten (building["farm_node"], node["workshop"]).
# Holzfaeller tragen zusaetzlich building-Nummer in entity["post"]; sie gilt nur, solange sie einen Sammelauftrag haben.

const CivBonus := preload("res://scripts/game/civ_bonus.gd")
const TYPES := {
	"lumber_camp": {"workers": 3, "good": "wood"},
	"stonecutter": {"workers": 3, "good": "stone"},
	"sawmill": {"workers": 2, "good": "planks", "from": {"wood": 5}, "batch": 5, "rate": 0.5, "sound": "saw_work"},
	"charcoal_kiln": {"workers": 2, "good": "coal", "from": {"wood": 10}, "batch": 5, "rate": 0.4, "sound": "kiln"},
	"smelter": {"workers": 3, "good": "metal", "from": {"iron": 6, "coal": 3}, "batch": 6, "rate": 0.34, "sound": "smelter"},
	"mine": {"workers": 4, "good": "iron", "from": {}, "batch": 5, "rate": 0.75, "sound": "mine_cart"},
	"armory": {"workers": 2, "good": "weapons", "from": {"metal": 3, "coal": 2}, "batch": 5, "rate": 0.4, "sound": "forge"},
	"brickworks": {"workers": 2, "good": "bricks", "from": {"coal": 2}, "batch": 8, "rate": 0.6, "sound": "clay"},
	"oil_pump": {"workers": 2, "good": "oil", "from": {}, "batch": 5, "rate": 0.8, "sound": "pumpjack"},
	# Ohne Oel macht die Raffinerie Treibstoff aus Kohle ("instead"), damit niemand ohne Oelfund festsitzt
	"refinery": {"workers": 3, "good": "fuel", "from": {"oil": 6}, "instead": {"coal": 10}, "batch": 6, "rate": 0.4, "sound": "refinery_work"},
	"bakery": {"workers": 2, "good": "bread", "from": {"food": 10}, "batch": 5, "rate": 0.25, "sound": "dough"},
	"concrete_plant": {"workers": 2, "good": "concrete", "from": {"stone": 4, "coal": 2}, "batch": 8, "rate": 0.5, "sound": "mixer"},
	"electronics_plant": {"workers": 2, "good": "electronics", "from": {"metal": 3, "gold": 3}, "batch": 5, "rate": 0.35, "sound": "chips"},
	"pit": {"workers": 4, "good": "", "from": {}, "batch": 5, "rate": 0.8, "sound": "digging"},
}
## Hier arbeiten die Leute draussen im Umkreis: Betrieb -> Art der Vorkommen
const CAMPS := {"lumber_camp": "wood", "stonecutter": "stone"}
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
## Holzfaeller und Steinmetze mit Huette arbeiten schneller als ohne
const CAMP_BONUS := 0.25
## So viel Holz lassen Saegewerk und Koehlerei immer im Vorrat, so viel Nahrung das Backhaus
const RESERVE := 50
const KEEP := {"wood": RESERVE, "food": 100}
## Bergleute mit Brot arbeiten schneller; ein Brot reicht einem Arbeiter so viele Sekunden
const HUNGRY := ["mine", "pit"]
const MEAL_TIME := 30.0
const MEAL_BONUS := 0.3
## Alle so viele Sekunden waechst ein Baum nach, bis genug im Umkreis stehen
const PLANT_TIME := 45.0
const PLANT_LIMIT := 20
const SAPLING_WOOD := 100
const GROW_TIME := 90.0
const JOBS := ["to_node", "gather", "to_drop"]
## Ein Hof ist kein Betrieb mit Schueben, hat aber ebenso feste Arbeitsplaetze
const FARM_PLACES := 5

var w: GameWorld
var tick := 0.0
var saplings := {}


func _init(world: GameWorld) -> void:
	w = world


func is_workshop(entity: Dictionary) -> bool:
	return TYPES.has(String(entity.get("type", "")))


static func places(type_id: String) -> int:
	"""Arbeitsplaetze eines Gebaeudes, 0: hier arbeitet niemand fest."""
	return FARM_PLACES if type_id == "farm" else int(TYPES.get(type_id, {}).get("workers", 0))


func workplace(entity: Dictionary) -> int:
	"""Gebaeude, in dem der Buerger fest arbeitet, sonst 0. Solche Buerger zaehlen nicht zur Bevoelkerung."""
	if String(entity.get("role", "")) != "citizen":
		return 0
	if not Net.is_host:
		return int(entity.get("workplace", 0))
	if int(entity.get("gather_node", 0)) == 0 or String(entity.get("state", "")) not in JOBS:
		return 0
	var node: Dictionary = w.nodes.get(int(entity["gather_node"]), {})
	return int(node["farm"]) if node.has("farm") else int(camp_of(entity).get("id", 0))


func workers_of(building_id: int) -> Array:
	return w.entities.keys().filter(func(id): return workplace(w.entities[id]) == building_id)


func open_to(node: Dictionary, owner: int) -> bool:
	"""Darf der Spieler hier noch jemanden hinschicken? Hoefe haben feste Plaetze, freie Vorkommen nicht."""
	if not node.has("farm"):
		return true
	return int(w.entities.get(int(node["farm"]), {}).get("owner", -1)) == owner and free_places(int(node["farm"])) > 0


func release(owner: int, ids: Array) -> Array:
	"""Wer seinen Arbeitsplatz verlassen darf: Danach zaehlt er wieder zur Bevoelkerung, also nur, solange dort Platz ist."""
	var employed: Array = ids.filter(func(id): return int(w.entities.get(int(id), {}).get("owner", -1)) == owner and workplace(w.entities[int(id)]) > 0)
	if employed.is_empty() or bool(w.players.get(owner, {}).get("ai", false)):
		return ids
	w.economy_sys._recalc_player(owner)
	var room := maxi(0, int(w.players[owner]["pop_cap"]) - int(w.players[owner]["pop"]))
	if room >= employed.size():
		return ids
	var staying: Array = employed.slice(room)
	w._tell(owner, "Keine Bevölkerung frei: Bürger bleiben am Arbeitsplatz (%s)", [str(staying.size())])
	return ids.filter(func(id): return not staying.has(id))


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
	return workers_of(building_id).size()


func free_places(building_id: int) -> int:
	var building: Dictionary = w.entities.get(building_id, {})
	if not w.nodes.has(int(building.get("farm_node", 0))):
		return 0
	return maxi(0, places(String(building["type"])) - staff(building_id))


func hire(owner: int, ids: Array, node_id: int) -> Array:
	"""Wer im Betrieb noch Platz findet; wer dort schon arbeitet, bleibt."""
	var building_id := int(w.nodes[node_id].get("farm", 0))
	var building: Dictionary = w.entities.get(building_id, {})
	if int(building.get("owner", -1)) != owner:
		return []
	var free := free_places(building_id)
	var full := false
	var taken: Array = []
	for raw_id in ids:
		var entity: Dictionary = w.entities.get(int(raw_id), {})
		if int(entity.get("owner", -1)) != owner or String(entity.get("role", "")) != "citizen":
			continue
		# Nicht nach gather_node fragen: Wer stehen geblieben ist, traegt den alten Platz noch, arbeitet dort aber nicht mehr
		if workplace(entity) == building_id:
			continue
		if free <= 0:
			full = true
			break
		free -= 1
		taken.append(int(raw_id))
	if full:
		w._tell(owner, "Hier sind alle Arbeitsplätze besetzt")
	building["workers"] = staff(building_id) + taken.size()
	return taken


func assign(entity: Dictionary, node_id: int) -> void:
	entity.erase("post")
	if CAMPS.has(String(w.nodes[node_id].get("workshop", ""))):
		entity["post"] = int(w.nodes[node_id]["farm"])


func tree_for(camp: Dictionary, from: Vector3) -> int:
	"""Naechster ausgewachsener Baum (beim Steinmetz: Felsen) im Umkreis der Huette."""
	var kind: String = CAMPS[camp["type"]]
	var best := -1
	var best_distance := INF
	var center: Vector3 = camp["pos"]
	for id in w._nodes_near(center.x, center.z, RADIUS):
		var node: Dictionary = w.nodes[id]
		if String(node.get("kind", "")) != kind or node.has("farm") or float(node.get("amount", 0.0)) <= 0.0 or float(node.get("young", 0.0)) > 0.0:
			continue
		if center.distance_to(node["pos"]) > RADIUS:
			continue
		var distance: float = from.distance_to(node["pos"])
		if distance < best_distance:
			best_distance = distance
			best = id
	return best


func stand(camp: Dictionary) -> Vector2i:
	"""Vorkommen im Umkreis der Huette: alle, davon noch junge Baeume."""
	var result := Vector2i.ZERO
	var center: Vector3 = camp["pos"]
	for id in w._nodes_near(center.x, center.z, RADIUS):
		var node: Dictionary = w.nodes[id]
		if String(node.get("kind", "")) == CAMPS[camp["type"]] and not node.has("farm") and center.distance_to(node["pos"]) <= RADIUS:
			result += Vector2i(1, int(float(node.get("young", 0.0)) > 0.0))
	return result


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
	if CAMPS.has(String(node["workshop"])):
		# Nichts zu faellen: warten, bis Nachgepflanztes gross ist
		if int(entity.get("carry", 0.0)) > 0:
			# Letzte, nicht ganz volle Ladung auch abgeben
			w.economy_sys.credit(int(entity["owner"]), String(entity.get("carry_type", CAMPS[node["workshop"]])), int(entity["carry"]))
			entity["carry"] = 0.0
			entity["carry_type"] = ""
		entity["gather_type"] = "wait"
		entity["work_time"] = float(entity.get("work_time", 0.0)) - delta
		if float(entity["work_time"]) <= 0.0:
			entity["work_time"] = 2.0
			if tree_for(building, entity["pos"]) >= 0:
				entity["gather_type"] = CAMPS[node["workshop"]]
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
	if type_id in HUNGRY:
		rate *= 1.0 + _eat(entity, building, delta)
	if bool(building.get("powered", false)):
		rate *= 1.0 + w.power_sys.BOOST
	if w.courier_sys.serves(building):
		rate *= 1.0 + w.courier_sys.BOOST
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
		w.economy_sys.credit(owner, good, batch)


func _eat(entity: Dictionary, building: Dictionary, delta: float) -> float:
	"""Bergmann nimmt sich Brot aus dem Vorrat, wenn welches da ist. Gibt seinen Zuschlag zurueck."""
	var left := float(entity.get("meal", 0.0)) - delta
	if left <= 0.0:
		var stock: Dictionary = w.players.get(int(entity["owner"]), {})
		if int(stock.get("bread", 0)) <= 0:
			entity["meal"] = 0.0
			return 0.0
		stock["bread"] = int(stock["bread"]) - 1
		left += MEAL_TIME
	entity["meal"] = left
	building["fed_until"] = w.match_time + 2.0
	return MEAL_BONUS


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
		if int(stock.get(key, 0)) < int(from[key]) + int(KEEP.get(key, 0)):
			return key
	return ""


func busy(building: Dictionary, staffed: bool = true) -> bool:
	"""Wird hier gerade gearbeitet? Gilt auf jedem Rechner, auch fuer Traeger und Bewegungen."""
	if building.is_empty() or staffed and int(building.get("workers", 0)) <= 0:
		return false
	if CAMPS.has(String(building["type"])):
		return true
	return not bool(building.get("paused", false)) and good_of(building) != "" and short_of(building) == "" and not stocked_up(building)


func stocked_up(building: Dictionary) -> bool:
	"""Lager voll: Wer Ware verbraucht, wartet lieber. Bergwerke und Gruben foerdern weiter, der Ueberschuss ist verloren."""
	var stock: Dictionary = w.players.get(int(building.get("owner", -1)), {})
	return not TYPES[building["type"]].get("from", {}).is_empty() and int(stock.get(good_of(building), 0)) >= w.economy_sys.MOST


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
	for pid in w.players:
		w.economy_sys._recalc_player(int(pid))
	var crews := {}
	for entity in w.entities.values():
		var place := workplace(entity)
		if place > 0:
			crews[place] = int(crews.get(place, 0)) + 1
	for id in w.entities.keys():
		var building: Dictionary = w.entities[id]
		if String(building.get("type", "")) == "farm":
			building["workers"] = int(crews.get(id, 0))
			continue
		if not is_workshop(building) or float(building.get("build_progress", 1.0)) < 1.0:
			continue
		if not w.nodes.has(int(building.get("farm_node", 0))):
			open(building)
		building["workers"] = int(crews.get(id, 0))
		building["fed"] = float(building.get("fed_until", 0.0)) > w.match_time
		building["served"] = maxf(0.0, float(building.get("served", 0.0)) - passed)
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
		look["planter"] = int(camp["owner"])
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
		if float(node["young"]) > GROW_TIME - 1.5:
			w.workshop_view.show_planting(node)


func _size(id: int, node: Dictionary) -> void:
	var root: Node3D = w.node_visuals[id]["root"]
	root.scale = Vector3.ONE * lerpf(1.0, 0.3, ceilf(float(node["young"]) / 15.0) * 15.0 / GROW_TIME)
	if root.has_meta("batched"):
		w.nature_batch.touch(root)


func toggle(owner: int, id: int) -> void:
	var building: Dictionary = w.entities.get(id, {})
	if (is_workshop(building) or w.power_sys.is_plant(building)) and int(building.get("owner", -1)) == owner:
		building["paused"] = not bool(building.get("paused", false))


func _camp_lines(camp: Dictionary) -> Array:
	var count := stand(camp)
	if camp["type"] == "stonecutter":
		return [Loc.t("Felsen im Umkreis: %d") % count.x if count.x > 0 else Loc.t("Keine Felsen mehr im Umkreis")]
	var lines: Array = [Loc.t("Bäume im Umkreis: %d, davon %d junge") % [count.x, count.y]]
	if bool(camp.get("paused", false)):
		lines.append(Loc.t("Nachpflanzen: aus"))
	elif count.x >= PLANT_LIMIT:
		lines.append(Loc.t("Nachpflanzen: an, beginnt unter %d Bäumen") % PLANT_LIMIT)
	elif int(camp.get("workers", 0)) == 0:
		lines.append(Loc.t("Nachpflanzen: an, braucht Arbeiter"))
	else:
		lines.append(Loc.t("Nachpflanzen: an, alle %d Sekunden ein Baum") % int(PLANT_TIME))
	return lines


func info_lines(building: Dictionary) -> Array:
	var type_id := String(building["type"])
	var missing := places(type_id) - int(building.get("workers", 0))
	var staffed: String = Loc.t("Arbeiter: %d / %d") % [int(building.get("workers", 0)), places(type_id)]
	if missing > 0:
		staffed += " (" + Loc.t("%d fehlen" if missing > 1 else "%d fehlt") % missing + ")"
	var lines: Array = [staffed]
	if int(building.get("workers", 0)) == 0:
		lines.append(Loc.t("Bürger auswählen und rechts anklicken"))
	elif type_id == "farm":
		return lines
	elif type_id == "lumber_camp":
		pass
	elif type_id == "stonecutter":
		pass
	elif bool(building.get("paused", false)):
		lines.append(Loc.t("Angehalten"))
	elif short_of(building) != "":
		lines.append(Loc.t("Wartet auf %s") % Loc.t(w.RESOURCE_NAMES[short_of(building)]))
	elif stocked_up(building):
		lines.append(Loc.t("Lager voll"))
	if int(building.get("workers", 0)) > 0:
		if bool(building.get("powered", false)):
			lines.append(Loc.t("Strom: +30 % Tempo"))
		if w.courier_sys.serves(building):
			lines.append(Loc.t("Transportdrohne: +50 % Tempo"))
		if bool(building.get("fed", false)):
			lines.append(Loc.t("Brot: +30 % Tempo"))
	if CAMPS.has(type_id):
		lines.append_array(_camp_lines(building))
	if type_id not in ["mine", "pit", "oil_pump"]:
		return lines
	var ore := good_of(building)
	if ore == "":
		lines.append(Loc.t("Hier liegt kein Öl, es gibt nichts zu fördern") if type_id == "oil_pump" else Loc.t("Hier liegt kein Bodenschatz, es gibt nichts zu fördern"))
	elif int(building.get("left", 0)) > 0 and w.infinite_resources:
		lines.append(Loc.t("Fördert %s, unbegrenzt") % Loc.t(w.RESOURCE_NAMES[ore]))
	elif int(building.get("left", 0)) > 0:
		lines.append(Loc.t("Fördert %s, noch %d übrig") % [Loc.t(w.RESOURCE_NAMES[ore]), int(building["left"])])
	else:
		lines.append(Loc.t("Fördert %s langsam aus dem Fels") % Loc.t(w.RESOURCE_NAMES[ore]))
	return lines
