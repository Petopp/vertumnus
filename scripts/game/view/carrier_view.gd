extends RefCounted
# Sichtbare Traeger zwischen Betrieben und Zentrum. Reine Anzeige auf jedem Rechner:
# keine Einheiten, keine Bevoelkerung, kein Netzverkehr, kein Einfluss auf den Vorrat.
# Transportdrohnen baut der Spieler selbst (aviation/transport_drone_system.gd); wo sie abholen, faehrt hier niemand.

const ModelVisualScript := preload("res://scripts/game/model_visual.gd")
const MOST := 150
const PER_WORKSHOP := {"lumber_camp": 1, "stonecutter": 1, "sawmill": 2, "charcoal_kiln": 1, "smelter": 2, "mine": 2, "pit": 1, "armory": 1, "brickworks": 1, "oil_pump": 1, "refinery": 1, "bakery": 1, "concrete_plant": 1, "electronics_plant": 1}
const LOAD := {"wood": "ware_staemme", "planks": "ware_bretter", "metal": "ware_metall", "gold": "ware_gold", "iron": "ware_iron", "coal": "ware_coal", "stone": "ware_stone", "weapons": "ware_waffen", "bricks": "ware_ziegel", "oil": "ware_oil", "fuel": "ware_treibstoff", "bread": "ware_brot", "concrete": "ware_beton", "electronics": "ware_elektronik"}
## Hierhin wird gebracht: das naechste davon
const STORES := ["settlement", "town_center", "capitol", "warehouse"]
## Abstand zur Hauswand beim Halten je Fahrzeug, Dauer des Auf- und Abladens je Fahrzeug
const BERTH := [0.9, 1.7, 1.9]
const LOADING := [3.4, 2.4, 2.4]
## Mit dem Korb: so weit geht es ins Haus hinein, Anteil der Ladezeit fuer Hinein- und fuer Hinausgehen
const DOOR := 2.6
const INSIDE := 0.3
## Weiter herausgezoomt sind sie zu klein und werden nicht gezeichnet
const TOP := 75.0
const FOLDER := "res://assets/vehicles/%s.glb"
## Korb, Handkarren, Lastwagen
const PACE := [2.6, 2.4, 5.0]

var w: GameWorld
var carriers := []
var timer := 0.0
var turn := 0


func _init(world: GameWorld) -> void:
	w = world


func update(delta: float) -> void:
	timer -= delta
	if timer <= 0.0:
		timer = 1.0
		_recruit()
	var near: bool = w.camera.position.y < TOP
	turn += 1
	for index in range(carriers.size() - 1, -1, -1):
		var carrier: Dictionary = carriers[index]
		if not _advance(carrier, delta):
			(carrier["root"] as Node3D).queue_free()
			carriers.remove_at(index)
			continue
		var root: Node3D = carrier["root"]
		root.visible = near and (w.fog == null or not w.fog_enabled or w.fog.is_cell_visible(carrier["pos"]))
		if root.visible:
			_draw(carrier, delta, index)


func _busy(building: Dictionary) -> bool:
	return w.workshop_sys.busy(building)


func _recruit() -> void:
	var count := {}
	for carrier in carriers:
		count[carrier["home"]] = int(count.get(carrier["home"], 0)) + 1
	for id in w.entities:
		var building: Dictionary = w.entities[id]
		if not PER_WORKSHOP.has(String(building.get("type", ""))) or not _busy(building) or w.courier_sys.serves(building):
			continue
		if carriers.size() >= MOST:
			return
		var here := int(count.get(id, 0))
		if here >= int(PER_WORKSHOP[building["type"]]):
			continue
		# Den zweiten erst losschicken, wenn der erste unterwegs ist
		if here > 0 and float(building.get("carrier_gap", 0.0)) > 0.0:
			building["carrier_gap"] = float(building["carrier_gap"]) - 1.0
			continue
		building["carrier_gap"] = 6.0
		_send(id, building)


func _doorstep(building: Dictionary, toward: Vector3, stage: int, lane: int) -> Vector3:
	"""Freier Platz vor der Hauswand, moeglichst auf der Seite, von der man kommt; der zweite Wagen haelt daneben."""
	var middle: Vector3 = building["pos"]
	var half: Vector2 = w._extent(String(building["type"]), float(building.get("yaw", 0.0))) + Vector2.ONE * float(BERTH[stage])
	var spots: Array = []
	for step in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(0.55, 1), Vector2(-0.55, 1), Vector2(0.55, -1), Vector2(-0.55, -1), Vector2(1, 0.55), Vector2(1, -0.55), Vector2(-1, 0.55), Vector2(-1, -0.55)]:
		var spot := middle + Vector3(step.x * half.x, 0.0, step.y * half.y)
		if w.navigation.is_walkable(spot) and w.navigation.land_region(spot) == w.navigation.land_region(toward):
			spots.append(spot)
	if spots.is_empty():
		return w.navigation.walkable_goal(middle)
	spots.sort_custom(func(a, b): return a.distance_squared_to(toward) < b.distance_squared_to(toward))
	return spots[mini(lane, spots.size() - 1)]


func _route(from: Vector3, to: Vector3) -> Array:
	"""Weg um alle Gebaeude herum; leer, wenn es keinen gibt."""
	var path: Array = w.navigation.find_path(from, to)
	return [] if path.size() == 1 and _blocked_between(from, to) else path


func _blocked_between(from: Vector3, to: Vector3) -> bool:
	var steps := ceili(from.distance_to(to))
	for step in range(1, steps):
		if not w.navigation.is_walkable(from.lerp(to, float(step) / steps)):
			return true
	return false


func _store_for(building: Dictionary) -> Dictionary:
	var best := {}
	var best_distance := INF
	for entity in w.entities.values():
		if String(entity.get("type", "")) in STORES and int(entity.get("owner", -1)) == int(building["owner"]) and float(entity.get("build_progress", 1.0)) >= 1.0:
			var distance: float = entity["pos"].distance_to(building["pos"])
			if distance < best_distance:
				best_distance = distance
				best = entity
	return best


func _stage(building: Dictionary) -> int:
	var epoch := int(w.players.get(int(building["owner"]), {}).get("epoch", 1))
	return 0 if epoch <= 2 else (1 if epoch <= 8 else 2)


func _send(id: int, building: Dictionary) -> void:
	var store := _store_for(building)
	if store.is_empty() or w.navigation == null:
		return
	var stage := _stage(building)
	var lane := carriers.filter(func(other): return other["home"] == id).size()
	var from := _doorstep(building, w.navigation.walkable_goal(store["pos"]), stage, lane)
	var path := _route(from, _doorstep(store, from, stage, lane))
	if path.is_empty():
		return
	var carrier := {"home": id, "pos": from, "loaded": true, "path": path, "yaw": atan2(path[0].x - from.x, path[0].z - from.z), "stage": stage, "lane": lane, "pause": LOADING[stage], "wall": building["pos"], "good": w.workshop_sys.good_of(building)}
	_dress(carrier, building)
	carriers.append(carrier)


func _dress(carrier: Dictionary, building: Dictionary) -> void:
	var root := Node3D.new()
	carrier["root"] = root
	w.visual_root.add_child(root)
	var stage: int = carrier["stage"]
	var color: Color = w._player_color(int(building["owner"]))
	if stage <= 1:
		var look := ModelVisualScript.citizen_look(int(w.players[int(building["owner"])]["epoch"]), int(building["id"]) % 2 == 0)
		var figure := ModelVisualScript.new()
		figure.setup("res://assets/models/%s.gltf" % look, "unit", 0.0, color, 0.0)
		if stage == 0:
			figure.add_variant("carry", "res://assets/models/%s_carry.gltf" % look)
		root.add_child(figure)
		carrier["figure"] = figure
	if stage == 0:
		return
	var body := ModelVisualScript.new()
	body.setup(FOLDER % ["", "karren", "lastwagen"][stage], "cargo", [0.0, 20.0, 19.0][stage], color, 0.0)
	root.add_child(body)
	var goods := ModelVisualScript.new()
	goods.setup(FOLDER % LOAD[w.workshop_sys.good_of(building)], "cargo", 10.0, color, 0.0)
	goods.rotation.y = PI * 0.5
	root.add_child(goods)
	carrier["goods"] = goods
	if stage == 1:
		# Karren hinter der Figur, die zwischen den Stangen geht
		body.position.z = -1.2
		goods.position = Vector3(0.0, 0.6, -1.2)
		goods.scale = Vector3(1.1, 0.85, 0.75)
	else:
		goods.position = Vector3(0.0, 0.74, -0.68)
		goods.scale = Vector3(1.95, 1.4, 1.3)


func _advance(carrier: Dictionary, delta: float) -> bool:
	"""false: am Betrieb angekommen und dort ruht die Arbeit, oder der Weg ist weg."""
	var path: Array = carrier["path"]
	var pos: Vector3 = carrier["pos"]
	if float(carrier["pause"]) > 0.0:
		carrier["pause"] = float(carrier["pause"]) - delta
		if carrier["stage"] == 0:
			# Aus dem Haus kommt man mit dem Ruecken zur Wand, Fahrzeuge bleiben stehen
			var wall: Vector3 = pos - carrier["wall"]
			carrier["yaw"] = atan2(wall.x, wall.z)
		return true
	if path.is_empty():
		var building: Dictionary = w.entities.get(carrier["home"], {})
		if building.is_empty():
			return false
		carrier["pause"] = LOADING[carrier["stage"]]
		carrier["wall"] = _store_for(building).get("pos", building["pos"]) if carrier["loaded"] else building["pos"]
		carrier["loaded"] = not bool(carrier["loaded"])
		if carrier["loaded"]:
			var store := _store_for(building)
			# Nach einem Epochenwechsel kommt ein neuer Traeger
			if store.is_empty() or not _busy(building) or w.courier_sys.serves(building) or _stage(building) != int(carrier["stage"]) or w.workshop_sys.good_of(building) != carrier["good"]:
				return false
			path = _route(pos, _doorstep(store, pos, carrier["stage"], carrier["lane"]))
		else:
			path = _route(pos, _doorstep(building, pos, carrier["stage"], carrier["lane"]))
		carrier["path"] = path
		return not path.is_empty()
	var way := Vector3(path[0].x - pos.x, 0.0, path[0].z - pos.z)
	var pace: float = PACE[carrier["stage"]] * delta
	if way.length() <= pace:
		path.remove_at(0)
	var next := pos + way.limit_length(pace)
	if not w.navigation.is_walkable(next) and w.navigation.is_walkable(pos):
		# Hier wurde inzwischen gebaut: neuen Weg suchen, zur Not verschwindet der Traeger
		var goal: Vector3 = path[-1] if not path.is_empty() else next
		carrier["path"] = _route(pos, w.navigation.walkable_goal(goal))
		carrier["detours"] = int(carrier.get("detours", 0)) + 1
		return not carrier["path"].is_empty() and int(carrier["detours"]) < 20
	pos = next
	pos.y = w._terrain_height(pos.x, pos.z)
	carrier["pos"] = pos
	if way.length() > 0.05:
		carrier["yaw"] = lerp_angle(carrier["yaw"], atan2(way.x, way.z), minf(1.0, delta * 7.0))
	return true


func _move_goods(carrier: Dictionary, handled: float) -> void:
	"""Ware beim Aufladen in einem Bogen von der Hauswand auf die Ladeflaeche, beim Abladen zurueck."""
	var goods: Node3D = carrier["goods"]
	var on_board := handled if carrier["loaded"] else 1.0 - handled
	# In der ersten und letzten halben Sekunde ruht sie, damit man sie ankommen sieht
	on_board = smoothstep(0.15, 0.85, on_board)
	goods.visible = on_board > 0.02
	if not carrier.has("bed"):
		carrier["bed"] = goods.position
		carrier["full"] = goods.scale
	if on_board >= 1.0:
		goods.position = carrier["bed"]
		goods.scale = carrier["full"]
		return
	var root: Node3D = carrier["root"]
	var way: Vector3 = carrier["wall"] - carrier["pos"]
	way.y = 0.0
	var wall: Vector3 = root.basis.inverse() * way.limit_length(2.2)
	goods.position = (wall + Vector3.UP * 0.5).lerp(carrier["bed"], on_board) + Vector3.UP * sin(on_board * PI) * 0.9
	goods.scale = carrier["full"] * lerpf(0.35, 1.0, on_board)


func _step_inside(root: Node3D, carrier: Dictionary, handled: float) -> void:
	"""Durch die Hauswand hinein, drinnen nicht zu sehen, umgedreht wieder heraus."""
	var depth := clampf(minf(handled, 1.0 - handled) / INSIDE, 0.0, 1.0)
	carrier["figure"].visible = depth < 1.0
	if depth <= 0.0:
		return
	var way: Vector3 = carrier["wall"] - carrier["pos"]
	way.y = 0.0
	root.position += way.limit_length(DOOR) * depth
	root.rotation.y = atan2(way.x, way.z) + (PI if handled > 0.5 else 0.0)


func _draw(carrier: Dictionary, delta: float, index: int) -> void:
	var root: Node3D = carrier["root"]
	root.position = carrier["pos"]
	root.rotation.y = carrier["yaw"]
	# Beim Halten: 0 am Anfang, 1 am Ende des Auf- oder Abladens
	var handled := 1.0 - clampf(float(carrier["pause"]) / float(LOADING[carrier["stage"]]), 0.0, 1.0)
	var busy := float(carrier["pause"]) > 0.0
	if carrier["stage"] == 0:
		_step_inside(root, carrier, handled if busy else 1.0)
	if carrier.has("goods"):
		_move_goods(carrier, handled if busy else 1.0)
	if carrier.has("figure"):
		# Figuren nur in jedem zweiten Bild bewegen
		carrier["wait"] = float(carrier.get("wait", 0.0)) + delta
		if (turn + index) % 2 == 0:
			if busy:
				# Mit dem Karren ruhig stehen. Mit dem Korb hineingehen und mit oder ohne Ware wieder herauskommen
				var walking: bool = carrier["stage"] == 0
				var holding: bool = walking and (handled > 0.5) == bool(carrier["loaded"])
				carrier["figure"].animate(carrier["wait"], "to_drop" if holding else ("move" if walking else "idle"), walking, "wood" if walking else "wait")
			else:
				carrier["figure"].animate(carrier["wait"], "to_drop" if carrier["loaded"] else "move", true, "wood")
			carrier["figure"].advance_animation(carrier["wait"], 1)
			carrier["wait"] = 0.0
