extends Node
# Drohnen: Station, Obergrenze, Akku und Laden, Kamikaze, Abfangen, Stoersender, Netzbild, Spielstand, Computergegner.

const SaveGame := preload("res://scripts/game/save_game.gd")

var main: Node
var world: Node
var bad := 0


func _ready() -> void:
	if get_tree().root.has_meta("drohnen"):
		queue_free()
		return
	get_tree().root.set_meta("drohnen", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _seconds(seconds: float) -> void:
	var done := 0.0
	while done < seconds:
		await get_tree().process_frame
		done += get_process_delta_time()


func _until(limit: float, ready: Callable) -> bool:
	"""Spielsekunden abwarten, bis die Bedingung gilt."""
	var done := 0.0
	while done < limit:
		if ready.call():
			return true
		await get_tree().process_frame
		done += get_process_delta_time()
	return ready.call()


func _drop(ids: Array) -> void:
	world._collect_dead(ids, false)


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	Net.map_type = "continental"
	Net.map_seed = 4711
	Net.start_epoch = 13
	Net.end_epoch = 15
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 1, "normal")
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	for pid in world.players.keys():
		world.players[pid]["ai"] = false
		for key in ["food", "wood", "planks", "gold", "iron", "stone", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
			world.players[pid][key] = 50000
	var me: int = world.local_id
	var ids: Array = world._sorted_player_ids()
	var foe: int = ids[1] if ids[0] == me else ids[0]
	var home: Vector3 = world._player_spawn(ids.find(me))
	var drones = world.drone_sys
	Engine.time_scale = 3.0
	await _seconds(6.0)

	# Station und Angebot
	_check("Drohnenstation baubar ab Epoche 12", GameData.buildable_buildings(12).has("drone_station") and not GameData.buildable_buildings(11).has("drone_station"))
	_check("Angebot der Station", GameData.trains_units("drone_station", 1, 13).size() == 6 and GameData.trains_units("drone_station", 1, 13).has("transport_drone") and GameData.trains_units("drone_station", 1, 14).has("swarm_drone") and GameData.trains_units("drone_station", 1, 12) == ["scout_drone"], str(GameData.trains_units("drone_station", 1, 13)))
	_check("Ohne Station keine Drohnen", drones.limit(me) == 0)
	var base: int = world._create_building("drone_station", me, home + Vector3(16, 0, 16), true)
	await _seconds(0.5)
	var body = world.entity_visuals[base]["visual"]
	_check("Station hat ihr Modell", body.model_root != null and body.model_root.scene_file_path.contains("drone_station_12"))
	_check("Eine Station: hoechstens sechs Drohnen", drones.limit(me) == 6)
	# Ueber die Wirkung setzen: "pop_cap" selbst rechnet das Spiel vor jeder Ausbildung neu aus
	world.players[me]["effects"]["pop_cap"] = 200
	_check("Ausbildung angenommen", world._train(me, base, "scout_drone"))
	world.entities[base]["queue_time"] = 0.1
	await _until(5.0, func(): return drones.count(me) == 1 and world.entities[base]["queue"].is_empty())
	var scout := 0
	for id in world.entities.keys():
		if world.entities[id]["type"] == "scout_drone":
			scout = id
	_check("Neue Drohne steht geladen auf dem Platz", scout > 0 and drones.is_docked(world.entities[scout]) and world.entities[scout]["fuel"] >= 149.0)
	for k in 5:
		world._create_unit("scout_drone", me, home + Vector3(k, 0, 4))
	_check("Obergrenze: siebte Drohne abgelehnt", not world._train(me, base, "scout_drone"), "%d / %d" % [drones.count(me), drones.limit(me)])
	_check("Stoersender zaehlt nicht als Drohne", world._train(me, base, "jammer"))
	world.entities[base]["queue"] = []
	for id in world.entities.keys():
		if world.entities[id]["type"] == "scout_drone" and id != scout:
			_drop([id])

	# Akku: Auftrag, Heimflug, Laden, Auftrag geht weiter
	var post: Vector3 = world.entities[base]["pos"] + Vector3(-34, 0, 0)
	world._apply_move(me, [scout], post)
	_check("Startet auf Befehl", await _until(3.0, func(): return world.entities[scout]["air_state"] == "fly"))
	_check("Erreicht den Posten", await _until(12.0, func(): return world.entities[scout]["pos"].distance_to(post) < 3.0 and world.entities[scout]["state"] == "idle"))
	_check("Fliegt sichtbar in Flughoehe", drones.height(world.entities[scout]) > 13.0, "%.1f" % drones.height(world.entities[scout]))
	var before := float(world.entities[scout]["fuel"])
	await _seconds(2.0)
	_check("Akku wird in der Luft leer", float(world.entities[scout]["fuel"]) < before - 1.5, "%.1f -> %.1f" % [before, world.entities[scout]["fuel"]])
	world.entities[scout]["fuel"] = 6.0
	_check("Fliegt mit knappem Akku heim", await _until(2.0, func(): return world.entities[scout]["air_state"] == "return"))
	_check("Landet und laedt", await _until(9.0, func(): return world.entities.has(scout) and drones.is_docked(world.entities[scout])))
	_check("Wird voll", await _until(24.0, func(): return float(world.entities[scout]["fuel"]) >= 149.0))
	_check("Kehrt auf den Posten zurueck", await _until(12.0, func(): return world.entities[scout]["pos"].distance_to(post) < 3.0))
	world.flight_sys._land_planes(me, [scout], base)
	_check("Landebefehl: bleibt danach stehen", await _until(12.0, func(): return drones.is_docked(world.entities[scout])) and world.entities[scout]["state"] == "idle")
	await _seconds(2.0)
	_check("Steht sichtbar am Boden", drones.height(world.entities[scout]) < 0.2, "%.1f" % drones.height(world.entities[scout]))
	var lost: int = world._create_unit("scout_drone", foe, home + Vector3(40, 0, -30))
	await _seconds(0.3)
	world.entities[lost]["fuel"] = 0.5
	_check("Ohne Station und Akku stuerzt sie ab", await _until(3.0, func(): return not world.entities.has(lost)))

	# Kamikaze
	var tank: int = world._create_unit("laser_tank", foe, home + Vector3(-20, 0, 24))
	world.entities[tank]["hp"] = 5000
	world.entities[tank]["max_hp"] = 5000
	var bomb: int = world._create_unit("kamikaze_drone", me, home + Vector3(-4, 0, 10))
	world._apply_attack(me, [bomb], tank)
	_check("Kamikazedrohne schlaegt ein und ist weg", await _until(9.0, func(): return not world.entities.has(bomb)))
	_check("Panzer getroffen", int(world.entities[tank]["hp"]) < 4500, str(world.entities[tank]["hp"]))
	_drop([tank])
	var man: int = world._create_unit("marine", foe, home + Vector3(-4, 0, 14))
	world.entities[man]["attack"] = 0
	bomb = world._create_unit("kamikaze_drone", me, home + Vector3(-4, 0, 10))
	await _seconds(2.0)
	_check("Opfert sich nicht von selbst fuer einen Soldaten", world.entities.has(bomb) and world.entities.has(man))
	_drop([man, bomb])

	# Abfangdrohne
	var hunter: int = world._create_unit("interceptor_drone", me, home)
	drones.admit(hunter, world.entities[base])
	_check("Abfangdrohne steht bereit", drones.is_docked(world.entities[hunter]))
	var spy: int = world._create_unit("scout_drone", foe, world.entities[base]["pos"] + Vector3(0, 0, 16))
	var wall: int = world._create_building("barracks", foe, home + Vector3(-26, 0, -26), true)
	_check("Abfangdrohne greift keine Gebaeude an", not world._can_attack_target(world.entities[hunter], world.entities[wall]))
	_check("Steigt auf und schiesst die fremde Drohne ab", await _until(12.0, func(): return not world.entities.has(spy)))
	var flak: int = world._create_building("aa_gun", foe, home + Vector3(-30, 0, 30), true)
	var prey: int = world._create_unit("scout_drone", me, home + Vector3(-24, 0, 30))
	_check("Flak trifft Drohnen", await _until(9.0, func(): return not world.entities.has(prey)))
	_drop([flak, wall])

	# Fusssoldaten
	var troop: Array = []
	for k in 3:
		troop.append(world._create_unit("marine", foe, home + Vector3(-30 + k, 0, 30)))
	var heli: int = world._create_unit("helicopter_gunship", me, home + Vector3(-28, 0, 27))
	var archer: int = world._create_unit("long_bow", foe, home + Vector3(-34, 0, 34))
	prey = world._create_unit("scout_drone", me, home + Vector3(-28, 0, 26))
	_check("Soldat darf Drohne angreifen, Hubschrauber nicht", world._can_attack_target(world.entities[troop[0]], world.entities[prey]) and not world._can_attack_target(world.entities[troop[0]], world.entities[heli]))
	_check("Bogenschuetze trifft keine Drohne in der Luft", not world._can_attack_target(world.entities[archer], world.entities[prey]))
	_drop([heli, archer])
	_check("Soldaten schiessen die Drohne ab", await _until(12.0, func(): return not world.entities.has(prey)))
	_drop(troop)

	# Stoersender
	var van: int = world._create_unit("jammer", foe, home + Vector3(-20, 0, 24))
	var own_drone: int = world._create_unit("scout_drone", foe, home + Vector3(-22, 0, 24))
	tank = world._create_unit("laser_tank", foe, home + Vector3(-20, 0, 27))
	bomb = world._create_unit("kamikaze_drone", me, home + Vector3(20, 0, 0))
	scout = world._create_unit("scout_drone", me, home + Vector3(-14, 0, 22))
	world.entities[tank]["attack"] = 0
	await _seconds(0.5)
	_check("Fremde Drohne gestoert, eigene nicht", bool(world.entities[scout].get("jammed", false)) and not bool(world.entities[own_drone].get("jammed", false)))
	var full_hp := int(world.entities[tank]["hp"])
	world._apply_attack(me, [bomb], tank)
	_check("Kamikazedrohne stuerzt im Stoerfeld ab", await _until(15.0, func(): return not world.entities.has(bomb)))
	_check("Panzer im Stoerfeld bleibt heil", int(world.entities[tank]["hp"]) == full_hp, "%d / %d" % [world.entities[tank]["hp"], full_hp])
	# Netzbild: Stoerung und Akku kommen beim Mitspieler an
	var info: Dictionary = world.snap_sys._entity_snapshot(world.entities[scout])
	_check("Netzbild enthaelt Akku, Flugzustand, Stoerung", info.get("fu", 0.0) > 0.0 and info.get("as", "") == "fly" and info.get("jm", false))
	_drop([van, own_drone, tank, scout, hunter])

	# Angriffsdrohne: Raketen aus der Entfernung, nicht gegen Luftziele
	var hawk: int = world._create_unit("attack_drone", me, home + Vector3(-6, 0, 20))
	tank = world._create_unit("laser_tank", foe, home + Vector3(-22, 0, 24))
	spy = world._create_unit("scout_drone", foe, home + Vector3(-24, 0, 20))
	world.entities[tank]["attack"] = 0
	_check("Angriffsdrohne trifft nur Bodenziele", world._can_attack_target(world.entities[hawk], world.entities[tank]) and not world._can_attack_target(world.entities[hawk], world.entities[spy]))
	world._apply_attack(me, [hawk], tank)
	_check("Raketen zerstoeren den Panzer aus der Entfernung", await _until(20.0, func(): return not world.entities.has(tank)) and world.entities.has(hawk) and world.entities[hawk]["pos"].distance_to(home + Vector3(-22, 0, 24)) > 5.0)
	_drop([hawk, spy])

	# Drohnenschwarm: Verluste einzeln, Schaden sinkt mit
	var flock: int = world._create_unit("swarm_drone", me, home + Vector3(-20, 0, 24))
	var bees: Dictionary = world.entities[flock]
	_check("Schwarm hat sieben Drohnen", drones.swarm_count(bees) == 7)
	var gunner: Dictionary = {"id": 0, "owner": foe, "type": "aa_gun", "kind": "building", "role": "aa_gun", "attack": 5000, "pos": home}
	world.combat_sys._apply_hit(gunner, bees, 1.0, [])
	_check("Ein Einzelschuss holt eine Drohne herunter", drones.swarm_count(bees) == 6, "%d / %d" % [bees["hp"], bees["max_hp"]])
	gunner["type"] = drones.LASER
	world.combat_sys._apply_hit(gunner, bees, 1.0, [])
	_check("Ein Laserschuss holt zwei", drones.swarm_count(bees) == 4)
	gunner.merge({"type": "anti_aircraft_tank", "kind": "unit", "role": "siege"}, true)
	world.combat_sys._apply_hit(gunner, bees, 1.0, [])
	_check("Eine Flaechenwaffe holt drei", drones.swarm_count(bees) == 1)
	var dummy := {"id": 0, "owner": foe, "type": "marine", "kind": "unit", "role": "ranged", "hp": 9000, "max_hp": 9000, "pos": home}
	world.combat_sys._apply_hit(bees, dummy, 1.0, [])
	var weak: int = 9000 - int(dummy["hp"])
	bees["hp"] = bees["max_hp"]
	dummy["hp"] = 9000
	world.combat_sys._apply_hit(bees, dummy, 1.0, [])
	_check("Ein ganzer Schwarm trifft siebenmal so stark", absf(float(9000 - int(dummy["hp"])) / weak - 7.0) < 0.5, "%d / %d" % [weak, 9000 - int(dummy["hp"])])
	await _seconds(0.5)
	var shown = world.entity_visuals[flock]["visual"]
	bees["hp"] = int(bees["max_hp"] * 0.4)
	await _seconds(0.5)
	var seen := 0
	for number in range(1, 8):
		seen += int(shown.find_child("swarm_%d" % number, true, false).visible)
	_check("Verluste sind zu sehen", seen == 3, str(seen))
	bees["hp"] = bees["max_hp"]
	man = world._create_unit("marine", foe, home + Vector3(-20, 0, 27))
	world.entities[man]["attack"] = 0
	_check("Schwarm besiegt Fusstruppen", await _until(15.0, func(): return not world.entities.has(man)))
	_drop([flock])

	# Laserabwehr
	var laser: int = world._create_building("laser_defense", foe, home + Vector3(-26, 0, 26), true)
	_check("Laserabwehr ab Epoche 14", GameData.buildable_buildings(14).has("laser_defense") and not GameData.buildable_buildings(13).has("laser_defense"))
	prey = world._create_unit("attack_drone", me, home + Vector3(-18, 0, 22))
	man = world._create_unit("marine", me, home + Vector3(-22, 0, 20))
	world.entities[man]["attack"] = 0
	_check("Laser trifft nur Luftziele", world._can_attack_target(world.entities[laser], world.entities[prey]) and not world._can_attack_target(world.entities[laser], world.entities[man]))
	var losses: Array = []
	for type in ["scout_drone", "helicopter_transport"]:
		var flyer := {"id": 0, "owner": me, "type": type, "kind": "unit", "role": "air", "hp": 9000, "max_hp": 9000, "pos": home}
		world.combat_sys._apply_hit(world.entities[laser], flyer, 1.0, [])
		losses.append(9000 - int(flyer["hp"]))
	_check("Laser stark gegen Drohnen, schwach gegen Hubschrauber", losses[1] > 0 and losses[0] >= losses[1] * 3, str(losses))
	_check("Laser schiesst die Angriffsdrohne ab", await _until(8.0, func(): return not world.entities.has(prey)) and world.entities.has(man))
	_drop([laser, man])
	var silent: Array = ["drone_fly", "drone_heavy", "drone_swarm", "drone_dive", "drone_start", "drone_jam", "drone_pop", "drone_crash", "drone_rocket", "laser_beam", "laser_heavy"].filter(func(event): return AudioManager._pick(event) == null)
	_check("Alle neuen Toene vorhanden", silent.is_empty(), str(silent))

	# Zerstoerte Station: gelandete Drohnen heben ab und werden nicht mitgerissen
	scout = world._create_unit("scout_drone", me, home)
	drones.admit(scout, world.entities[base])
	_drop([base])
	_check("Station weg: Drohne hebt ab", await _until(3.0, func(): return world.entities.has(scout) and world.entities[scout]["air_state"] == "fly"))

	# Computergegner
	world._create_unit("scout_drone", me, home + Vector3(6, 0, 0))
	var spot: Vector3 = world._player_spawn(ids.find(foe))
	var station: int = world._create_building("drone_station", foe, spot + Vector3(18, 0, 18), true)
	world.players[foe]["pop_cap"] = 200
	var ai = preload("res://scripts/game/ai_player.gd").new(world)
	var own: Dictionary = ai._survey(foe)
	ai._train_drones(foe, own, ai._enemy_mix(foe))
	_check("Computer baut Abwehr gegen Drohnen", world.entities[station]["queue"] == ["jammer"], str(world.entities[station]["queue"]))
	world.entities[station]["queue"] = []
	_check("Computer plant eine Laserabwehr", ai.BUILD_PLAN.any(func(p): return p[0] == "laser_defense"))
	_check("Computer plant eine Drohnenstation", ai.BUILD_PLAN.any(func(p): return p[0] == "drone_station"))

	# Speichern und laden: Akku, Flugzustand und Landeplatz bleiben erhalten
	world.entities[station]["queue"] = []
	var parked: int = world._create_unit("interceptor_drone", foe, spot)
	drones.admit(parked, world.entities[station])
	var away: int = world._create_unit("scout_drone", foe, spot + Vector3(-10, 0, 6))
	await _seconds(0.5)
	world.paused = true
	world.entities[parked]["fuel"] = 40.0
	world.entities[away]["fuel"] = 77.0
	var place: Vector3 = world.entities[parked]["pos"]
	var path := SaveGame.write(world)
	var problem: String = Net.load_game(path)
	_check("Spielstand gespeichert und angenommen", path != "" and problem == "", problem)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.world
	while not world.setup_done:
		await get_tree().process_frame
	world.paused = true
	_check("Geladen: gelandete Drohne", world.entities.has(parked) and world.drone_sys.is_docked(world.entities[parked]) and absf(world.entities[parked]["fuel"] - 40.0) < 3.0 and world.entities[parked]["pos"].distance_to(place) < 0.1)
	_check("Geladen: fliegende Drohne", world.entities.has(away) and world.entities[away]["air_state"] == "fly" and absf(world.entities[away]["fuel"] - 77.0) < 3.0)
	world.paused = false
	_check("Laedt nach dem Laden weiter", await _until(20.0, func(): return world.entities.has(parked) and float(world.entities[parked]["fuel"]) >= 89.0))
	SaveGame.remove(path)

	Engine.time_scale = 1.0
	Net.start_epoch = 1
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
