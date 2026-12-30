extends Node
# Prueft Waffenschmiede, Ziegelei, Oelpumpe, Raffinerie, Suchschiff, Bohrinsel, Oeltanker und den Computergegner damit.
# EE_TEIL=land, meer oder computer laesst nur diesen Teil laufen.

const SaveGame := preload("res://scripts/game/save_game.gd")

var main: Node
var world: Node
var bad := 0
var made: Array = []


func _ready() -> void:
	if get_tree().root.has_meta("treibstoff"):
		queue_free()
		return
	get_tree().root.set_meta("treibstoff", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seconds(seconds: float) -> void:
	var done := 0.0
	while done < seconds:
		await get_tree().process_frame
		done += get_process_delta_time()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _await_world(old: Node) -> void:
	var waited := 0
	while (main.world == null or main.world == old or not main.world.setup_done) and waited < 6000:
		await get_tree().process_frame
		waited += 1
	world = main.world


func _new_game(map: String, seed_value: int, foes: int) -> void:
	Net.map_type = map
	Net.map_seed = seed_value
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, foes, "normal")
	await _await_world(old)
	for pid in world.players.keys():
		world.players[pid]["ai"] = false


func _rich(pid: int) -> void:
	for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
		world.players[pid][key] = 5000


func _center(pid: int) -> int:
	for id in world.entities:
		if int(world.entities[id].get("owner", -1)) == pid and world.entities[id]["type"] in ["settlement", "town_center", "capitol"]:
			return id
	return 0


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	var part := OS.get_environment("EE_TEIL")
	if part in ["", "land"]:
		await _land()
	if part in ["", "meer"]:
		await _sea()
	if part in ["", "computer"]:
		await _computer()
	for path in made:
		SaveGame.remove(path)
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()


func _place(type_id: String, me: int, near: Vector3, from: float) -> int:
	for ring in 14:
		for step in 16:
			var spot := near + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 16.0) * (from + ring * 2.0)
			spot.y = world._terrain_height(spot.x, spot.z)
			if world._placement_problem(type_id, spot, 0.0, me) == "" and world.navigation.land_region(spot) == world.navigation.land_region(world._player_spawn(0)):
				return world._create_building(type_id, me, spot, true)
	return 0


func _crew(shop: int, count: int) -> void:
	var people: Array = []
	for i in count:
		people.append(world._create_unit("citizen", world.local_id, world.navigation.walkable_goal(world.entities[shop]["pos"] + Vector3(4 + i, 0, 4))))
	world._apply_gather(world.local_id, people, int(world.entities[shop]["farm_node"]))


func _land() -> void:
	print("T --- Waffen, Ziegel und Oel an Land")
	Net.start_epoch = 10
	await _new_game("plains", 21, 1)
	var me: int = world.local_id
	var p: Dictionary = world.players[me]
	var geo = world.geology_sys
	var shops = world.workshop_sys
	var economy = world.economy_sys
	_check("Startvorrat Treibstoff ab Epoche 10", int(p["fuel"]) == 200, str(p["fuel"]))
	var home: Vector3 = world._player_spawn(0)
	var forge := _place("armory", me, home, 12.0)
	var kiln := _place("brickworks", me, home, 12.0)
	var works := _place("refinery", me, home, 14.0)
	var site: int = geo.nearest(home, 400.0, ["oil"])
	_check("Oel liegt im Boden", site >= 0, str(geo.deposits.filter(func(d): return d["ore"] == "oil").size()))
	var well: Dictionary = geo.deposits[site]
	var pump := 0
	for ring in 5:
		for step in 12:
			var at: Vector3 = well["pos"] + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 12.0) * ring * 1.7
			at.y = world._terrain_height(at.x, at.z)
			if pump == 0 and world._placement_problem("oil_pump", at, 0.0, me) == "":
				pump = world._create_building("oil_pump", me, at, true)
	var pit: int = world._create_building("pit", me, world.entities[pump]["pos"] + Vector3(6, 0, 0), true)
	_check("Oelpumpe erkennt das Oel, Grube nicht", shops.good_of(world.entities[pump]) == "oil" and shops.good_of(world.entities[pit]) != "oil", "%s %s" % [shops.good_of(world.entities[pump]), shops.good_of(world.entities[pit])])
	for key in world.RESOURCE_KEYS:
		p[key] = 1000
	for key in ["weapons", "bricks", "oil", "fuel"]:
		p[key] = 0
	for shop in [forge, kiln, pump]:
		_crew(shop, 2)
	Engine.time_scale = 6.0
	await _seconds(40.0)
	_check("Schmiede macht Waffen", int(p["weapons"]) >= 10, str(p["weapons"]))
	_check("Ziegelei brennt Ziegel", int(p["bricks"]) >= 16, str(p["bricks"]))
	_check("Oelpumpe foerdert", int(p["oil"]) >= 20 and float(well["amount"]) < 5100.0, "%s, %s" % [p["oil"], shops.info_lines(world.entities[pump])])
	# Raffinerie: erst Oel, dann ersatzweise Kohle
	shops.toggle(me, pump)
	shops.toggle(me, forge)
	shops.toggle(me, kiln)
	await _seconds(1.0)
	_crew(works, 3)
	p["oil"] = 60
	var coal: int = p["coal"]
	await _seconds(25.0)
	_check("Raffinerie macht Treibstoff aus Oel", int(p["fuel"]) > 0 and int(p["oil"]) < 60, "%s Treibstoff, %s Oel" % [p["fuel"], p["oil"]])
	p["oil"] = 0
	coal = p["coal"]
	var fuel: int = p["fuel"]
	await _seconds(35.0)
	_check("Ohne Oel nimmt sie Kohle", int(p["fuel"]) > fuel and int(p["coal"]) < coal, "%d -> %s, Kohle %d -> %s" % [fuel, p["fuel"], coal, p["coal"]])
	Engine.time_scale = 1.0
	# Ausruestung
	var barracks := _place("barracks", me, home, 12.0)
	p["weapons"] = 15
	var before: Array = world.entities.keys()
	economy._spawn_from(world.entities[barracks], "doughboy")
	economy._spawn_from(world.entities[barracks], "doughboy")
	var fresh: Array = world.entities.keys().filter(func(id): return id not in before).map(func(id): return world.entities[id])
	var better: bool = fresh.size() == 2 and bool(fresh[0].get("armed", false)) and not bool(fresh[1].get("armed", false)) and int(fresh[0]["attack"]) > int(fresh[1]["attack"]) and int(fresh[0]["max_hp"]) > int(fresh[1]["max_hp"])
	_check("Nur der erste Soldat bekommt Waffen und ist staerker", better and int(p["weapons"]) == 5, "%s" % [fresh.map(func(e): return [e.get("armed", false), e["attack"], e["max_hp"]])])
	var armed_attack: int = fresh[0]["attack"]
	economy._refresh_stats(me)
	_check("Bewaffnung bleibt nach Forschung erhalten", int(fresh[0]["attack"]) == armed_attack, "%d %s" % [armed_attack, fresh[0]["attack"]])
	# Ab Epoche 10 nur noch halb so viele Ziegel je Haus
	p["bricks"] = 15
	var houses: Array = []
	before = world.entities.keys()
	for ring in 12:
		for step in 12:
			var at: Vector3 = home + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 12.0) * (16.0 + ring * 3.0)
			at.y = world._terrain_height(at.x, at.z)
			if houses.size() < 2 and world._placement_problem("house", at, 0.0, me) == "" and world._place_building(me, "house", at):
				houses = world.entities.keys().filter(func(id): return id not in before)
	var walls: Array = houses.map(func(id): return world.entities[id])
	_check("Nur das erste Haus bekommt Ziegel und haelt mehr aus", walls.size() == 2 and bool(walls[0].get("brick", false)) and not bool(walls[1].get("brick", false)) and int(walls[0]["max_hp"]) > int(walls[1]["max_hp"]) and int(p["bricks"]) == 5, str(walls.map(func(e): return [e.get("brick", false), e["max_hp"], e["hp"]])))
	# Preis: ohne Treibstoff kein Flugzeug
	_check("Flugzeuge, Panzer und Motorschiffe kosten Treibstoff", ["sopwith", "a7v", "dreadnought"].all(func(t): return int(GameData.units[t]["cost"].get("fuel", 0)) > 0) and ["oil_tanker", "survey_ship", "doughboy"].all(func(t): return not GameData.units[t]["cost"].has("fuel")))
	p["fuel"] = 0
	_check("Ohne Treibstoff nicht bezahlbar", not economy._can_afford(me, GameData.units["sopwith"]["cost"]))
	p["weapons"] = 7
	world._save_game()
	made.append(world.save_path)
	var soldier := int(fresh[0]["id"])
	var old: Node = main.world
	Net.load_game(world.save_path)
	await _await_world(old)
	_check("Laden: Waffen, Ziegel und Betriebe bleiben", int(world.players[me]["weapons"]) == 7 and bool(world.entities[soldier].get("armed", false)) and bool(world.entities[houses[0]].get("brick", false)) and world.workshop_sys.staff(works) == 3)


func _sea() -> void:
	print("T --- Oel aus dem Meer")
	Net.start_epoch = 10
	for map in ["small_islands", "continental", "plains"]:
		await _new_game(map, 77, 3)
		var geo = world.geology_sys
		var fields: Array = geo.deposits.filter(func(d): return d.get("sea", false))
		var land: Array = geo.deposits.filter(func(d): return d["ore"] == "oil" and not d.get("sea", false))
		_check(map + ": Oelfelder im Meer sind bebaubar", fields.all(func(d): return world._placement_problem("oil_rig", d["pos"], 0.0, world.local_id) == ""), "%d im Meer, %d an Land" % [fields.size(), land.size()])
		if map == "small_islands":
			_check(map + ": jeder hat ein Oelfeld im Meer", fields.size() >= world.players.size())
	await _new_game("small_islands", 77, 1)
	var me: int = world.local_id
	var p: Dictionary = world.players[me]
	var geo = world.geology_sys
	_rich(me)
	var home: Vector3 = world._player_spawn(0)
	_check("Bohrinsel nicht an Land baubar", world._placement_problem("oil_rig", home + Vector3(12, 0, 12), 0.0, me) != "")
	var best := -1
	for index in geo.deposits.size():
		if geo.deposits[index].get("sea", false) and (best < 0 or geo._flat(geo.deposits[index]["pos"], home) < geo._flat(geo.deposits[best]["pos"], home)):
			best = index
	var field: Dictionary = geo.deposits[best]
	var dock := 0
	for ring in range(8, 90, 2):
		for step in 48:
			var at: Vector3 = home + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 48.0) * ring
			if dock == 0 and world._placement_problem("dock", at, world._harbor_yaw(at), me) == "":
				dock = world._create_building("dock", me, at, true, world._harbor_yaw(at))
	_check("Hafen steht", dock > 0)
	# Suchschiff faehrt hin und findet das Feld
	var ship: int = world._create_unit("survey_ship", me, world.navigation.launch_water(field["pos"] + Vector3(34, 0, 0), 9.0))
	world._apply_move(me, [ship], field["pos"])
	Engine.time_scale = 6.0
	for i in 12:
		await _seconds(5.0)
		if me in field["known"]:
			break
	_check("Suchschiff findet Oel im Meer", me in field["known"], "%s, Abstand %.0f" % [world.entities[ship]["state"], geo._flat(world.entities[ship]["pos"], field["pos"])])
	_check("Schild steht im Wasser", world.nodes.values().any(func(n): return n["kind"] == "sign" and n["ore"] == "oil"))
	_check("Suchschiff und Tanker werden nicht umgebaut", world._upgrade_target("survey_ship", me) == "" and world._upgrade_target("oil_tanker", me) == "" and not GameData.units.keys().any(func(u): return world._upgrade_target(u, me) in ["survey_ship", "oil_tanker"]))
	world.scout_sys.start(world.entities[ship])
	await _seconds(12.0)
	_check("Suchschiff sucht selbst weiter", String(world.entities[ship]["state"]) in ["explore", "survey"], world.entities[ship]["state"])
	# Bohrinsel stellt sich ohne Arbeiter auf und fuellt ihren Tank
	var before: Array = world.entities.keys()
	_check("Bohrinsel in Auftrag gegeben", world._place_building(me, "oil_rig", field["pos"]), world._placement_problem("oil_rig", field["pos"], 0.0, me))
	var rig: int = world.entities.keys().filter(func(id): return id not in before)[0]
	_check("Kein Buerger laeuft los", not world.entities.values().any(func(e): return String(e.get("state", "")) in ["build", "to_build"]))
	await _seconds(80.0)
	var platform: Dictionary = world.entities[rig]
	_check("Bohrinsel steht fertig im Wasser", float(platform["build_progress"]) >= 1.0 and absf(platform["pos"].y - world.SEA_LEVEL) < 0.1 and int(platform["hp"]) == int(platform["max_hp"]), "%s %s/%s" % [platform["build_progress"], platform["hp"], platform["max_hp"]])
	_check("Tank fuellt sich, nichts kommt an Land", float(platform.get("store", 0.0)) > 20.0 and int(p["oil"]) == 5000, str(platform.get("store")))
	platform["hp"] = int(platform["hp"]) - 100
	await _seconds(60.0)
	_check("Bohrinsel repariert sich selbst", int(platform["hp"]) == int(platform["max_hp"]), str(platform["hp"]))
	platform["store"] = 200.0
	# Tanker faehrt von selbst
	world.economy_sys._spawn_from(world.entities[dock], "oil_tanker")
	var tankers: Array = world.entities.values().filter(func(e): return e["type"] == "oil_tanker")
	_check("Tanker laeuft aus", tankers.size() == 1)
	p["oil"] = 0
	var tanker: Dictionary = tankers[0]
	var states := {}
	for i in 60:
		await _seconds(4.0)
		states[tanker["state"]] = true
		if int(p["oil"]) >= 110:
			break
	_check("Tanker bringt Oel in den Hafen", int(p["oil"]) >= 110, "%s, Ladung %s, %s, Weg %.0f" % [p["oil"], tanker.get("carry", 0), states.keys(), geo._flat(field["pos"], world.entities[dock]["pos"])])
	_check("Halt haelt den Tanker an", _halt(me, tanker))
	await _seconds(8.0)
	_check("Angehaltener Tanker bleibt liegen", String(tanker["state"]) == "idle", tanker["state"])
	world._apply_move(me, [int(tanker["id"])], tanker["pos"] + Vector3(3, 0, 3))
	await _seconds(12.0)
	_check("Nach einem Fahrbefehl pendelt er wieder", String(tanker["state"]) in ["haul", "haul_home"], tanker["state"])
	Engine.time_scale = 1.0
	world._save_game()
	made.append(world.save_path)
	var stock: float = platform["store"]
	var old: Node = main.world
	Net.load_game(world.save_path)
	await _await_world(old)
	_check("Laden: Bohrinsel und Tanker bleiben", world.entities.has(rig) and absf(float(world.entities[rig]["store"]) - stock) < 5.0 and world.entities.has(int(tanker["id"])))


func _halt(me: int, tanker: Dictionary) -> bool:
	world._apply_stop(me, [int(tanker["id"])])
	return String(tanker["state"]) == "idle"


func _computer() -> void:
	print("T --- Computergegner ab Epoche 9")
	Net.map_type = OS.get_environment("EE_KARTE") if OS.has_environment("EE_KARTE") else "continental"
	Net.map_seed = 31
	Net.start_epoch = 9
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 2, "normal")
	await _await_world(old)
	Engine.time_scale = 8.0
	# Seit die Gegner eigene Vorlieben haben, steigen manche erst um Minute 18 auf: laenger zusehen
	# Wer irgendwann Treibstoff gemacht hat: die Raffinerie kann spaeter verloren gehen und neu gebaut werden
	var refined := {}
	for part in 20:
		await _seconds(90.0)
		for e in world.entities.values():
			if String(e["type"]) == "refinery" and int(e.get("made", 0)) > 0:
				refined[int(e["owner"])] = true
		print("T     Minute %d: %s" % [part * 1.5 + 1.5, world.ai_state.keys().map(func(pid): return "E%d %s%s" % [world.players[pid]["epoch"], "spart " if world.ai_state[pid].get("saving", false) else "", world.RESOURCE_KEYS.map(func(key): return int(world.players[pid][key]))])])
	Engine.time_scale = 1.0
	for pid in world.ai_state:
		var count := {}
		var output := {}
		var strong := 0
		for e in world.entities.values():
			if int(e.get("owner", -1)) == int(pid):
				count[e["type"]] = int(count.get(e["type"], 0)) + 1
				strong += int(bool(e.get("armed", false))) + int(bool(e.get("brick", false)))
				if e.has("made"):
					output[e["type"]] = int(output.get(e["type"], 0)) + int(e["made"])
		var p: Dictionary = world.players[pid]
		var stock := {}
		for key in world.RESOURCE_KEYS:
			stock[key] = int(p[key])
		print("T     Computer %s E%d Vorrat %s Ertrag %s Bestand %s, %d mit Waffen oder Ziegeln" % [pid, p["epoch"], stock, output, count, strong])
		_check("Computer %s macht Treibstoff" % pid, refined.has(int(pid)))
		_check("Computer %s macht Waffen oder Ziegel" % pid, int(output.get("armory", 0)) + int(output.get("brickworks", 0)) > 0)
		_check("Computer %s kommt voran" % pid, int(p["epoch"]) >= 10, "Epoche %d" % p["epoch"])
