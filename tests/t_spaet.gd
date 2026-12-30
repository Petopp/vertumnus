extends Node
# Prueft Backhaus, Strom, Beton, Elektronik, Transportdrohnen, Ladestation und den Computergegner damit.
# EE_TEIL=ketten, drohnen, computer oder insel laesst nur diesen Teil laufen.

const SaveGame := preload("res://scripts/game/save_game.gd")

var main: Node
var world: Node
var bad := 0
var made: Array = []


func _ready() -> void:
	if get_tree().root.has_meta("spaet"):
		queue_free()
		return
	get_tree().root.set_meta("spaet", true)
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
	if part in ["", "ketten"]:
		await _chains()
	if part in ["", "drohnen"]:
		await _drones()
	if part in ["", "computer"]:
		await _computer("plains", 31)
	if part in ["", "insel"]:
		await _computer("small_islands", 77)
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


func _made(shop: int) -> float:
	return float(world.entities[shop].get("made", 0)) + float(world.entities[shop].get("sawn", 0.0))


func _pace(shop: int, seconds: float) -> float:
	var before := _made(shop)
	await _seconds(seconds)
	return (_made(shop) - before) / seconds


func _build(type_id: String, me: int, home: Vector3) -> Dictionary:
	"""Baut wie ein Spieler, damit Beton und Ziegel verrechnet werden."""
	var before: Array = world.entities.keys()
	for ring in 14:
		for step in 12:
			var at: Vector3 = home + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 12.0) * (16.0 + ring * 3.0)
			at.y = world._terrain_height(at.x, at.z)
			if world._placement_problem(type_id, at, 0.0, me) == "" and world._place_building(me, type_id, at):
				return world.entities[world.entities.keys().filter(func(id): return id not in before)[0]]
	return {}


func _chains() -> void:
	print("T --- Brot, Strom, Beton, Elektronik")
	Net.start_epoch = 14
	await _new_game("plains", 21, 1)
	var me: int = world.local_id
	var p: Dictionary = world.players[me]
	var shops = world.workshop_sys
	var power = world.power_sys
	var economy = world.economy_sys
	var home: Vector3 = world._player_spawn(0)
	_check("Startvorrat Beton und Elektronik", int(p["concrete"]) == 80 and int(p["electronics"]) == 45)
	var bakery := _place("bakery", me, home, 12.0)
	var mixer := _place("concrete_plant", me, home, 14.0)
	var chips := _place("electronics_plant", me, home, 14.0)
	var pit := _place("pit", me, home, 12.0)
	_check("Alle Betriebe haben Platz", bakery * mixer * chips * pit != 0)
	# Bodenschatz genau unter die Grube legen
	var lode: Dictionary = world.geology_sys.deposits.filter(func(d): return d["ore"] == "iron")[0]
	lode["pos"] = world.entities[pit]["pos"]
	lode["amount"] = 50000.0
	for key in world.RESOURCE_KEYS:
		p[key] = 2000
	for key in ["bread", "concrete", "electronics"]:
		p[key] = 0
	_crew(mixer, 2)
	_crew(chips, 2)
	_crew(pit, 4)
	Engine.time_scale = 6.0
	await _seconds(30.0)
	_check("Betonwerk mischt Beton", int(p["concrete"]) >= 8, str(p["concrete"]))
	_check("Elektronikwerk baut Elektronik", int(p["electronics"]) >= 5, str(p["electronics"]))
	var bare: float = await _pace(pit, 24.0)
	p["food"] = 105
	_crew(bakery, 2)
	await _seconds(12.0)
	_check("Backhaus laesst 100 Nahrung im Vorrat", int(p["food"]) >= 100 and shops.short_of(world.entities[bakery]) == "food", str(p["food"]))
	p["food"] = 2000
	await _seconds(25.0)
	_check("Backhaus backt, Bergleute essen", _made(bakery) >= 5.0 and bool(world.entities[pit].get("fed", false)), "%s Brot, %s" % [p["bread"], shops.info_lines(world.entities[pit])])
	shops.toggle(me, bakery)
	p["bread"] = 500
	var fed: float = await _pace(pit, 24.0)
	_check("Mit Brot foerdert die Grube 30 % mehr", absf(fed / bare - 1.3) < 0.08, "%.2f" % (fed / bare))
	_check("Ein Brot reicht rund 30 Sekunden", int(p["bread"]) >= 485 and int(p["bread"]) < 500, str(p["bread"]))
	# Strom
	var plain: float = await _pace(mixer, 24.0)
	var plant := _place("power_plant", me, world.entities[mixer]["pos"], 6.0)
	_check("Kraftwerk steht nahe am Betonwerk", plant > 0 and power.in_reach(world.entities[plant], world.entities[mixer]))
	p["oil"] = 200
	await _seconds(3.0)
	var quick: float = await _pace(mixer, 24.0)
	_check("Mit Strom 30 % schneller", bool(world.entities[mixer].get("powered", false)) and absf(quick / plain - 1.3) < 0.08, "%.2f" % (quick / plain))
	_check("Kraftwerk verbraucht Oel", int(p["oil"]) in range(190, 198), str(p["oil"]))
	shops.toggle(me, plant)
	await _seconds(2.5)
	_check("Angehaltenes Kraftwerk liefert nichts", not bool(world.entities[mixer].get("powered", false)), str(power.info_lines(world.entities[plant])))
	shops.toggle(me, plant)
	p["oil"] = 0
	await _seconds(2.5)
	_check("Ohne Oel kein Strom", not bool(world.entities[mixer].get("powered", false)), str(power.info_lines(world.entities[plant])))
	var park := _place("solar_park", me, world.entities[mixer]["pos"], 6.0)
	await _seconds(2.5)
	_check("Solar- und Windpark liefert Strom ohne Oel", park > 0 and bool(world.entities[mixer].get("powered", false)) and int(p["oil"]) == 0, str(power.info_lines(world.entities[park])))
	# Nur das Betonwerk arbeitet noch, und das versorgt der Park
	for shop in [chips, pit]:
		shops.toggle(me, shop)
	await _seconds(2.5)
	p["oil"] = 100
	await _seconds(12.0)
	_check("Der Park geht vor, das Kraftwerk ruht dann", int(p["oil"]) == 100 and not bool(world.entities[plant].get("running", false)), "%s Oel" % p["oil"])
	Engine.time_scale = 1.0
	# Beton und Ziegel
	p["concrete"] = 30
	p["bricks"] = 60
	var strong := _build("fortress", me, home)
	_check("Festung ohne genug Beton nimmt halb so viele Ziegel", bool(strong.get("brick", false)) and not bool(strong.get("concrete", false)) and int(p["bricks"]) == 40, "%s Ziegel" % p["bricks"])
	p["concrete"] = 30
	var tower := _build("tower", me, home)
	var hp := int(tower.get("max_hp", 0))
	_check("Turm aus Beton haelt 40 % mehr aus", bool(tower.get("concrete", false)) and int(p["concrete"]) == 18 and hp > int(float(GameData.buildings["tower"]["hp"]) * 1.35), str(hp))
	economy._refresh_stats(me)
	_check("Beton wirkt nach einer Forschung weiter", int(tower["max_hp"]) == hp, "%d %s" % [hp, tower["max_hp"]])
	var hut := _build("house", me, home)
	_check("Haus nimmt weiter Ziegel, aber nur halb so viele", bool(hut.get("brick", false)) and int(p["bricks"]) == 30, str(p["bricks"]))
	# Elektronik
	var station := _place("drone_station", me, home, 14.0)
	p["electronics"] = 20
	var before: Array = world.entities.keys()
	economy._spawn_from(world.entities[station], "attack_drone")
	economy._spawn_from(world.entities[station], "attack_drone")
	economy._spawn_from(world.entities[station], "transport_drone")
	var fresh: Array = world.entities.keys().filter(func(id): return id not in before).map(func(id): return world.entities[id])
	_check("Nur die erste Drohne bekommt Elektronik", fresh.size() == 3 and bool(fresh[0].get("wired", false)) and not bool(fresh[1].get("wired", false)) and int(fresh[0]["attack"]) > int(fresh[1]["attack"]) and int(p["electronics"]) == 5, str(fresh.map(func(e): return [e.get("wired", false), e["attack"], e["max_hp"]])))
	_check("Wer Elektronik nimmt", ["attack_drone", "assault_walker", "swarm_drone"].all(func(u): return economy.takes_circuits(u)) and not ["transport_drone", "scout_drone", "doughboy", "citizen", "leopard"].any(func(u): return economy.takes_circuits(u)))
	# Speichern
	world._save_game()
	made.append(world.save_path)
	var ids := [int(tower["id"]), int(fresh[0]["id"])]
	var old: Node = main.world
	Net.load_game(world.save_path)
	await _await_world(old)
	_check("Laden: Beton, Elektronik und Vorrat bleiben", bool(world.entities[ids[0]].get("concrete", false)) and bool(world.entities[ids[1]].get("wired", false)) and int(world.players[me]["bread"]) > 400)
	# Alter Spielstand ohne die neuen Waren
	for key in ["bread", "concrete", "electronics"]:
		world.players[me].erase(key)
	Engine.time_scale = 6.0
	await _seconds(20.0)
	_check("Spielstaende ohne die neuen Waren laufen weiter", int(world.players[me].get("concrete", 0)) > 0, str(world.players[me].get("concrete", 0)))
	Engine.time_scale = 1.0


func _drones() -> void:
	print("T --- Transportdrohnen und Ladestation")
	Net.start_epoch = 14
	await _new_game("plains", 21, 1)
	var me: int = world.local_id
	var p: Dictionary = world.players[me]
	var couriers = world.courier_sys
	var fleet = world.drone_sys
	_rich(me)
	p["pop_cap"] = 200
	var home: Vector3 = world._player_spawn(0)
	var station := _place("drone_station", me, home, 14.0)
	var mixer := _place("concrete_plant", me, home, 30.0)
	_check("Grenzen: 6 Kampfdrohnen, 4 Transportdrohnen", fleet.limit(me) == 6 and couriers.limit(me) == 4)
	var made_drones := 0
	for i in 6:
		world.entities[station]["queue"] = []
		p["pop_cap"] = 200
		if world._train(me, station, "transport_drone"):
			made_drones += 1
			world.economy_sys._spawn_from(world.entities[station], "transport_drone")
	world.entities[station]["queue"] = []
	var mine: Array = world.entities.values().filter(func(e): return e["type"] == "transport_drone")
	_check("Fuenfte Transportdrohne wird abgelehnt", made_drones == 4 and mine.size() == 4, "%d" % made_drones)
	_check("Sie zaehlen nicht als Kampfdrohnen und nicht als Militaer", fleet.count(me) == 0 and not world._is_military(mine[0]))
	Engine.time_scale = 6.0
	await _seconds(8.0)
	_check("Ohne arbeitenden Betrieb bleiben sie an der Station", mine.all(func(e): return fleet.is_docked(e)), str(mine.map(func(e): return [e["air_state"], e["state"]])))
	_crew(mixer, 2)
	await _seconds(8.0)
	var states := {}
	var carried := false
	var hung := false
	for i in 400:
		await get_tree().process_frame
		for drone in mine:
			states[drone["state"]] = true
			if String(drone.get("ware", "")) == "concrete":
				carried = true
				hung = hung or world.entity_visuals[int(drone["id"])].has("ware_model")
		if carried and hung and i > 100:
			break
	for i in 12:
		await _seconds(2.0)
		if couriers.serves(world.entities[mixer]):
			break
	_check("Genau eine Drohne holt am Betonwerk ab", mine.filter(func(e): return String(e["state"]) in couriers.JOBS).size() == 1, str(states.keys()))
	_check("Die Ware haengt sichtbar darunter", carried and hung)
	_check("Der Betrieb ist versorgt, kein Lastwagen faehrt mehr", couriers.serves(world.entities[mixer]), str(world.workshop_sys.info_lines(world.entities[mixer])))
	var always := true
	for i in 20:
		await _seconds(3.0)
		always = always and couriers.serves(world.entities[mixer])
	_check("Er bleibt versorgt", always)
	_check("Keine Lastwagen am versorgten Betrieb", world.carrier_view.carriers.filter(func(c): return c["home"] == mixer).is_empty())
	var fast: float = await _pace(mixer, 24.0)
	_check("Arbeitet 50 % schneller", absf(fast / (0.5 * 2.0) - 1.5) < 0.15, "%.2f je Sekunde" % fast)
	# Anhalten, Akku
	var worker: Dictionary = mine.filter(func(e): return String(e["state"]) in couriers.JOBS)[0]
	worker["fuel"] = 7.0
	await _seconds(4.0)
	_check("Mit leerem Akku fliegt sie zum Laden", String(worker["air_state"]) in ["return", "docked"], worker["air_state"])
	await _seconds(45.0)
	_check("Danach arbeitet sie weiter", String(worker["state"]) in couriers.JOBS and float(worker["fuel"]) > 40.0, "%s %s" % [worker["state"], worker["fuel"]])
	world._apply_stop(me, [int(worker["id"])])
	await _seconds(6.0)
	_check("Halt: sie bleibt stehen", String(worker["state"]) == "idle" and String(worker["air_state"]) == "fly", "%s %s" % [worker["state"], worker["air_state"]])
	# Ladestation: zwei Plaetze, auch fuer Kampfdrohnen
	var pad := _place("charging_pad", me, home + Vector3(30, 0, 30), 4.0)
	var spare: int = world._create_unit("attack_drone", me, world.entities[pad]["pos"] + Vector3(6, 0, 0))
	await _seconds(1.0)
	world.entities[spare]["fuel"] = 7.0
	await _seconds(6.0)
	_check("Kampfdrohne laedt an der Ladestation", int(world.entities[spare].get("home", 0)) == pad, str(world.entities[spare]["air_state"]))
	_check("Zwei Landeplaetze", fleet._free_slot(pad, 0) == 1 and fleet.pads(world.entities[pad]).size() == 2)
	_check("Die Ladestation erhoeht die Drohnengrenze nicht", fleet.limit(me) == 6)
	Engine.time_scale = 1.0
	world._save_game()
	made.append(world.save_path)
	var ids: Array = mine.map(func(e): return int(e["id"]))
	var old: Node = main.world
	Net.load_game(world.save_path)
	await _await_world(old)
	Engine.time_scale = 6.0
	await _seconds(25.0)
	_check("Laden: Drohnen arbeiten weiter", ids.all(func(id): return world.entities.has(id)) and world.entities.values().any(func(e): return String(e.get("state", "")) in ["ferry", "ferry_home"]))
	Engine.time_scale = 1.0


func _progress(pid: int) -> String:
	"""Kurz, wie weit ein Computergegner mit Gruben, Suche, Meer und Strom ist."""
	var count := {}
	for e in world.entities.values():
		if int(e.get("owner", -1)) == pid:
			var key := "grube_" + String(e.get("ore", "")) if e["type"] == "pit" else String(e["type"])
			count[key] = int(count.get(key, 0)) + 1
	var parts: Array = []
	for key in ["citizen", "geologist", "grube_gold", "grube_iron", "grube_coal", "oil_pump", "dock", "survey_ship", "oil_tanker", "oil_rig", "concrete_plant", "electronics_plant", "power_plant", "solar_park"]:
		if count.has(key):
			parts.append("%s %d" % [key, count[key]])
	var known: int = world.geology_sys.deposits.filter(func(d): return d.get("sea", false) and world.geology_sys.known_to(pid, d)).size()
	return "S%d: %s, Meeresfunde %d, Schritt %d" % [pid, ", ".join(parts), known, int(world.ai_state[pid].get("geo_step", 0))]


func _computer(map: String, seed_value: int) -> void:
	print("T --- Computergegner ab Epoche 12, Karte ", map)
	Net.map_type = map
	Net.map_seed = seed_value
	Net.start_epoch = 12
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 2, "normal")
	await _await_world(old)
	Engine.time_scale = 8.0
	var islands := map == "small_islands"
	if islands:
		# Bohrinseln sind fuer Partien ohne Oel an Land gedacht: das Landoel hier entfernen
		for site in world.geology_sys.deposits:
			if site["ore"] == "oil" and not site.get("sea", false):
				site["amount"] = 0.0
	var drones := 0
	for part in (15 if islands else 17):
		await _seconds(90.0)
		drones = maxi(drones, world.entities.values().filter(func(e): return e["type"] == "transport_drone").size())
		print("T     Minute %.1f: %s" % [part * 1.5 + 1.5, world.ai_state.keys().map(func(pid): return "E%d %s%s" % [world.players[pid]["epoch"], "spart " if world.ai_state[pid].get("saving", false) else "", world.RESOURCE_KEYS.map(func(key): return int(world.players[pid].get(key, 0)))])])
		print("T       ", world.ai_state.keys().map(func(pid): return _progress(int(pid))))
	Engine.time_scale = 1.0
	if islands:
		for e in world.entities.values():
			if e["type"] in ["dock", "survey_ship", "oil_tanker", "oil_rig"]:
				print("T     Meer: Spieler %s %s %s Bau %s Tank %s" % [e["owner"], e["type"], e.get("state", ""), e.get("build_progress", 1.0), e.get("store", "")])
	var total := {}
	for pid in world.ai_state:
		var count := {}
		var output := {}
		for e in world.entities.values():
			if int(e.get("owner", -1)) == int(pid):
				count[e["type"]] = int(count.get(e["type"], 0)) + 1
				for flag in ["concrete", "wired", "brick", "armed", "powered", "fed"]:
					if e.get(flag, false):
						count["+" + flag] = int(count.get("+" + flag, 0)) + 1
				if e.has("made"):
					output[e["type"]] = int(output.get(e["type"], 0)) + int(e["made"])
		for key in count:
			total[key] = int(total.get(key, 0)) + int(count[key])
		for key in output:
			total["made_" + key] = int(total.get("made_" + key, 0)) + int(output[key])
		print("T     Computer %s E%d Ertrag %s Bestand %s" % [pid, world.players[pid]["epoch"], output, count])
	if islands:
		_check("Computer finden und foerdern Oel im Meer", int(total.get("oil_rig", 0)) > 0, str(total.get("oil_rig", 0)))
		_check("Keine Bohrinsel ohne Tanker", world.ai_state.keys().all(func(pid): return not world.entities.values().any(func(e): return e["type"] == "oil_rig" and int(e["owner"]) == int(pid)) or world.entities.values().any(func(e): return e["type"] == "oil_tanker" and int(e["owner"]) == int(pid))))
		_check("Ein Tanker faehrt", int(total.get("oil_tanker", 0)) > 0)
		return
	for shop in ["bakery", "concrete_plant", "electronics_plant"]:
		_check("Computer nutzen " + shop, int(total.get("made_" + shop, 0)) > 0, str(total.get("made_" + shop, 0)))
	_check("Computer haben Strom", int(total.get("power_plant", 0)) + int(total.get("solar_park", 0)) > 0)
	_check("Computer haben Transportdrohnen", drones > 0, str(drones))
	_check("Computer verwenden Beton oder Elektronik", int(total.get("+concrete", 0)) + int(total.get("+wired", 0)) > 0)
