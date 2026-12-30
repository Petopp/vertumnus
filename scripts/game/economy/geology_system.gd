extends RefCounted
# Bodenschaetze: Gold, Eisen und Kohle unter der Erde, unsichtbar bis ein Geologe sie findet.
# Die Stellen kennt nur der Gastgeber. Mitspieler sehen einen Fund als Schild (Knoten der Art "sign"),
# gefoerdert wird mit einer Grube (workshop_system.gd), auch ohne Schild.

const ORES := ["gold", "iron", "coal"]
## So weit reicht eine Untersuchung, so lange dauert sie (beim Erkunden kuerzer)
const RADIUS := 16.0
const TIME := 6.0
const TIME_ON_THE_WAY := 3.5
## Beim Erkunden alle so viele Meter untersuchen
const STRIDE := 22.0
## Bis hierhin nennt der Geologe wenigstens die Himmelsrichtung
const HINT := 45.0
const GAP := 14.0
## Erst ab dieser Entfernung vom Start, damit das Dorf Platz hat
const NEAR := Vector2(17.0, 34.0)
const FAR := Vector2(42.0, 105.0)
## Zu den festen Funden je Startplatz (drei je Erz, zwei Oel) kommen im Mittel so viele dazu: zusammen 6,48 und 4,32
const MORE := 3.48
const MORE_OIL := 2.32
const RICH := {"gold": 3200, "iron": 3200, "coal": 2800, "oil": 3600}
## Oel unter dem Meer: Suche mit dem Suchschiff
const SEA := Vector2(35.0, 150.0)
const SEA_GAP := 24.0
const SHIP_RADIUS := 26.0
const SHIP_HINT := 85.0
const DIRECTIONS := ["Osten", "Südosten", "Süden", "Südwesten", "Westen", "Nordwesten", "Norden", "Nordosten"]

var w: GameWorld
## [{"pos", "ore", "amount", "known": [Spieler], "signs": {Spieler: Knoten}}]
var deposits: Array = []
var tick := 0.0


func _init(world: GameWorld) -> void:
	w = world


func scatter(spawns: Array) -> void:
	"""Fuer jeden Startplatz gleich viel: je einmal nahe am Dorf, weitere im Umland."""
	deposits.clear()
	var dice := RandomNumberGenerator.new()
	dice.seed = int(w.config.get("seed", 123456)) + 4711
	for spawn: Vector3 in spawns:
		for ore in ORES:
			_bury(ore, spawn, NEAR, dice, spawns)
	for round_ores in [["gold", "iron", "coal"], ["iron", "gold", "coal"]]:
		for spawn: Vector3 in spawns:
			for ore in round_ores:
				_bury(ore, spawn, FAR, dice, spawns)
	for part in 2:
		for spawn: Vector3 in spawns:
			_bury("oil", spawn, FAR, dice, spawns)
			_sink(spawn, dice, spawns)
	# Weitere Funde, fuer alle Startplaetze die gleichen Sorten. Der Bruchteil entscheidet per Zufall ueber einen zusaetzlichen
	for part in ceili(MORE):
		for ore in ORES + ["oil"]:
			if dice.randf() >= (MORE_OIL if ore == "oil" else MORE) - part:
				continue
			for spawn: Vector3 in spawns:
				_bury(ore, spawn, FAR, dice, spawns)
				if ore == "oil":
					_sink(spawn, dice, spawns)


func _sink(spawn: Vector3, dice: RandomNumberGenerator, spawns: Array) -> void:
	"""Oel unter tiefem, befahrbarem Wasser. Karten ohne Meer haben keins."""
	for attempt in 120:
		var spot := spawn + Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU) * dice.randf_range(SEA.x, SEA.y)
		if absf(spot.x) > w.MAP_SIZE * 0.46 or absf(spot.z) > w.MAP_SIZE * 0.46 or not deep(spot, 6.5):
			continue
		if attempt < 80 and spawns.any(func(other): return other != spawn and _flat(other, spot) < _flat(spawn, spot)):
			continue
		if deposits.any(func(other): return _flat(other["pos"], spot) < SEA_GAP):
			continue
		spot.y = w.SEA_LEVEL
		if _flat(w.navigation.launch_water(spot, 9.0), spot) > 4.0:
			continue
		deposits.append({"pos": spot, "ore": "oil", "amount": float(int(RICH["oil"] * dice.randf_range(1.0, 1.4))), "known": [], "signs": {}, "sea": true})
		return


func deep(spot: Vector3, half: float) -> bool:
	for x in [-half, -half * 0.5, 0.0, half * 0.5, half]:
		for z in [-half, -half * 0.5, 0.0, half * 0.5, half]:
			if w._terrain_height(spot.x + x, spot.z + z) > w.SEA_LEVEL - 0.4:
				return false
	return true


func _bury(ore: String, spawn: Vector3, reach: Vector2, dice: RandomNumberGenerator, spawns: Array) -> void:
	var home: int = w.navigation.land_region(spawn)
	for attempt in 160:
		# Kleine Inseln: nach und nach naeher heran und dichter beieinander
		var ease := clampf((attempt - 80) / 80.0, 0.0, 1.0)
		var distance := dice.randf_range(lerpf(reach.x, NEAR.x, ease), reach.y)
		var spot := spawn + Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU) * distance
		spot.y = w._terrain_height(spot.x, spot.z)
		if not _digable(spot, home):
			continue
		if attempt < 120 and spawns.any(func(other): return other != spawn and _flat(other, spot) < distance):
			continue
		if deposits.any(func(other): return _flat(other["pos"], spot) < lerpf(GAP, 7.0, ease)):
			continue
		# Mitten im Wald liesse sich keine Grube bauen
		if attempt < 130 and not w._nodes_near(spot.x, spot.z, 4.0).filter(func(id): return _flat(w.nodes[id]["pos"], spot) < 5.0).is_empty():
			continue
		var amount := int(RICH[ore] * dice.randf_range(0.9, 1.25))
		deposits.append({"pos": spot, "ore": ore, "amount": float(amount), "known": [], "signs": {}})
		return


func _digable(spot: Vector3, home: int) -> bool:
	if absf(spot.x) > w.MAP_SIZE * 0.46 or absf(spot.z) > w.MAP_SIZE * 0.46 or w.navigation.land_region(spot) != home:
		return false
	for side in [Vector2.ZERO, Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
		var height := w._terrain_height(spot.x + side.x, spot.z + side.y)
		if height < w.SEA_LEVEL + 0.5 or absf(height - spot.y) > 1.2 or w._too_steep(spot.x + side.x, spot.z + side.y):
			return false
	return true


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func nearest(point: Vector3, reach: float, ores: Array = ORES, sea: bool = false) -> int:
	"""Ergiebiger Bodenschatz im Umkreis, sonst -1."""
	var best := -1
	var best_distance := reach
	for index in deposits.size():
		var distance := _flat(deposits[index]["pos"], point)
		if float(deposits[index]["amount"]) > 0.0 and distance <= best_distance and deposits[index]["ore"] in ores and bool(deposits[index].get("sea", false)) == sea:
			best_distance = distance
			best = index
	return best


func known_to(pid: int, deposit: Dictionary) -> bool:
	return deposit["known"].any(func(other): return w._is_ally(pid, int(other)))


# --- Geologe ---

func is_geologist(entity: Dictionary) -> bool:
	return String(entity.get("type", "")) in ["geologist", "survey_ship"]


func rest(entity: Dictionary) -> void:
	"""Angekommen: einmal je Stelle den Boden untersuchen."""
	if not entity.has("surveyed") or _flat(entity["surveyed"], entity["pos"]) > 4.0:
		_begin(entity, false)


func on_the_way(entity: Dictionary) -> bool:
	"""Beim Erkunden immer wieder anhalten. true: bleibt jetzt stehen."""
	if entity.has("surveyed") and _flat(entity["surveyed"], entity["pos"]) < (STRIDE * 1.7 if entity["role"] == "naval" else STRIDE):
		return false
	_begin(entity, true)
	return true


func _begin(entity: Dictionary, further: bool) -> void:
	entity["state"] = "survey"
	entity["path"] = []
	entity["speed_now"] = 0.0
	entity["gather_type"] = "stone"
	entity["survey"] = TIME_ON_THE_WAY if further else TIME
	entity["further"] = further
	entity["sound_cd"] = 0.0


func survey(entity: Dictionary, delta: float) -> void:
	entity["survey"] = float(entity.get("survey", 0.0)) - delta
	entity["sound_cd"] = float(entity.get("sound_cd", 0.0)) - delta
	if float(entity["sound_cd"]) <= 0.0:
		entity["sound_cd"] = 3.6
		if int(entity["owner"]) == w.local_id:
			w._work_sound("survey", entity["pos"], -4.0)
	if float(entity["survey"]) > 0.0:
		return
	entity["surveyed"] = entity["pos"]
	entity["state"] = "idle"
	entity["gather_type"] = ""
	var further := bool(entity.get("further", false))
	_report(entity, further)
	if String(entity["type"]) == "survey_ship" and w.ai_state.has(int(entity["owner"])):
		w.scout_sys.searched(int(entity["owner"]), entity["pos"], SHIP_RADIUS * 0.9)
	if further:
		w.scout_sys.start(entity)


func _report(entity: Dictionary, quiet: bool) -> void:
	var owner := int(entity["owner"])
	var spot: Vector3 = entity["pos"]
	var found: Array = []
	var trace := -1
	var ship := String(entity["type"]) == "survey_ship"
	var trace_distance := SHIP_HINT if ship else HINT
	for index in deposits.size():
		var deposit: Dictionary = deposits[index]
		if float(deposit["amount"]) <= 0.0 or known_to(owner, deposit) or bool(deposit.get("sea", false)) != ship:
			continue
		var distance := _flat(deposit["pos"], spot)
		if distance <= (SHIP_RADIUS if ship else RADIUS):
			deposit["known"].append(owner)
			found.append(w.RESOURCE_NAMES[deposit["ore"]])
		elif distance < trace_distance:
			trace_distance = distance
			trace = index
	if not found.is_empty():
		_signs()
		w._tell(owner, "Bodenschatz gefunden: %s", found)
	elif quiet:
		return
	elif trace >= 0:
		var way: Vector3 = deposits[trace]["pos"] - spot
		var direction: String = DIRECTIONS[posmod(roundi(atan2(way.z, way.x) / (PI / 4.0)), 8)]
		w._tell(owner, "Hier nichts, aber Spuren von %s im %s", [w.RESOURCE_NAMES[deposits[trace]["ore"]], direction])
	else:
		w._tell(owner, "Unter dem Meer liegt hier nichts" if ship else "Hier liegt nichts im Boden")


# --- Schilder ---

func step(delta: float) -> void:
	"""Nur beim Gastgeber: Schilder nachfuehren, wenn Gruben entstehen oder ein Bodenschatz leer ist."""
	tick += delta
	if tick >= 1.0:
		tick = 0.0
		_signs()


func _signs() -> void:
	for index in deposits.size():
		var deposit: Dictionary = deposits[index]
		if deposit["known"].is_empty():
			continue
		var wanted := float(deposit["amount"]) > 0.0 and not _built_over(deposit["pos"])
		for pid in deposit["known"]:
			var id := int(deposit["signs"].get(pid, 0))
			if wanted and not w.nodes.has(id):
				deposit["signs"][pid] = _put_up(index, int(pid))
			elif not wanted and w.nodes.has(id):
				w.economy_sys._remove_node(id)
			elif wanted:
				w.nodes[id]["amount"] = deposit["amount"]


func _built_over(spot: Vector3) -> bool:
	for entity in w.entities.values():
		if String(entity.get("kind", "")) != "building" or absf(entity["pos"].x - spot.x) > 20.0 or absf(entity["pos"].z - spot.z) > 20.0:
			continue
		var half := w._extent(String(entity["type"]), float(entity.get("yaw", 0.0)))
		if absf(entity["pos"].x - spot.x) < half.x + 0.4 and absf(entity["pos"].z - spot.z) < half.y + 0.4:
			return true
	return false


func _put_up(index: int, pid: int) -> int:
	var deposit: Dictionary = deposits[index]
	var id := w.next_node_id
	w.build_sys._create_node("sign", deposit["pos"], {"ore": deposit["ore"], "owner": pid, "deposit": index})
	w.nodes[id]["amount"] = deposit["amount"]
	w.nodes[id]["max_amount"] = deposit["amount"]
	w.workshop_sys.announce(id)
	return id
