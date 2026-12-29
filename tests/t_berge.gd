extends Node
# Prueft Berge im Spiel: Vorkommen, Wege ueber Paesse, Bauplatz, Flugzeuge, Kamera, alte Spielstaende, Computergegner.

const SaveGame := preload("res://scripts/game/save_game.gd")

var main: Node
var world: Node
var bad := 0
var made: Array = []


func _ready() -> void:
	if get_tree().root.has_meta("berge"):
		queue_free()
		return
	get_tree().root.set_meta("berge", true)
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
		world.players[pid][key] = 50000


func _center(pid: int) -> int:
	for id in world.entities:
		if int(world.entities[id].get("owner", -1)) == pid and world.entities[id]["type"] in ["settlement", "town_center", "capitol"]:
			return id
	return 0


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	# BERGE_NUR=deckung: nur der Teil mit Schuss, Sicht und Umriss, mehrmals
	if OS.get_environment("BERGE_NUR") == "deckung":
		for round in 4:
			await _cover()
		print("T Fehler gesamt ", bad)
		QuitGuard.shutdown()
		return
	await _land()
	await _cover()
	await _old_save()
	# BERGE_KURZ=1: ohne die beiden langen Partien
	if OS.get_environment("BERGE_KURZ") != "1":
		await _computer()
	Net.start_epoch = 1
	for path in made:
		SaveGame.remove(path)
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()


func _land() -> void:
	print("T --- Gebirge")
	Net.start_epoch = 10
	await _new_game("mountains", 21, 1)
	var me: int = world.local_id
	var shape = world.map_shape
	var on_rock: Array = world.nodes.values().filter(func(n): return shape.too_steep(n["pos"].x, n["pos"].z))
	_check("Kein Vorkommen und kein Baum am Fels", on_rock.is_empty(), str(on_rock.size()))
	var ores: Array = world.nodes.values().filter(func(n): return n["kind"] in ["gold", "iron", "coal"])
	var foot: Array = ores.filter(func(n): return shape.at_foot(n["pos"].x, n["pos"].z))
	_check("Gold, Eisen und Kohle nur am Bergfuss", ores.size() > 5 and foot.size() == ores.size(), "%d von %d" % [foot.size(), ores.size()])
	var massif: Dictionary = shape.massifs[0]
	var top: Vector2 = massif["a"].lerp(massif["b"], 0.5)
	_check("Auf dem Berg nicht baubar", world._placement_problem("house", Vector3(top.x, 0, top.y), 0.0, me) != "")
	var home: Vector3 = world._player_spawn(0)
	var other: Vector3 = world._player_spawn(1)
	# Klick mitten auf den Berg: die Einheit geht bis an den Fuss
	var climber: int = world._create_unit("citizen", me, home + Vector3(6, 0, 6))
	world._apply_move(me, [climber], Vector3(top.x, world._terrain_height(top.x, top.y), top.y))
	var goal: Vector3 = world.navigation.walkable_goal(Vector3(top.x, 0, top.y))
	# Panzer quer ueber die Karte, Flugzeug und Hubschrauber darueber
	var walkers: Array = [world._create_unit("panzer", me, home + Vector3(10, 0, 0)), world._create_unit("citizen", me, home + Vector3(-8, 0, 4))]
	world._apply_move(me, walkers, other)
	var flyer: int = world._create_unit("helicopter_transport" if GameData.units.has("helicopter_transport") else "spitfire", me, Vector3(top.x - 45, 0, top.y))
	world._apply_move(me, [flyer], Vector3(top.x + 45, 0, top.y))
	var steep := 0
	var nearest := {}
	var lowest := INF
	var over := 0
	Engine.time_scale = 5.0
	var done := 0.0
	while done < 260.0:
		await get_tree().process_frame
		done += get_process_delta_time()
		for id in walkers + [climber]:
			if world.entities.has(id) and shape.relief(world.entities[id]["pos"].x, world.entities[id]["pos"].z) > shape.CLIMB + 1.5:
				steep += 1
		for id in walkers:
			if world.entities.has(id):
				nearest[id] = minf(float(nearest.get(id, INF)), world.entities[id]["pos"].distance_to(other))
		if world.entities.has(flyer) and world.entity_visuals.has(flyer):
			var p: Vector3 = world.entities[flyer]["pos"]
			var high: float = p.y + float(world.HELICOPTER_HEIGHT) + float(world.entity_visuals[flyer].get("lift", 0.0))
			if shape.relief(p.x, p.z) > 5.0:
				over += 1
			for step in 6:
				var ahead := Vector2(p.x, p.z) + Vector2.from_angle(TAU * step / 6.0) * 6.0
				lowest = minf(lowest, high - world._terrain_height(ahead.x, ahead.y))
	Engine.time_scale = 1.0
	_check("Niemand laeuft am Fels hinauf", steep == 0, str(steep))
	for id in walkers:
		_check("Einheit kommt ueber den Pass", float(nearest[id]) < 45.0, "bis auf %.0f m, lebt %s" % [nearest[id], world.entities.has(id)])
	_check("Klick auf den Berg fuehrt an den Fuss", world.entities[climber]["pos"].distance_to(goal) < 12.0, "%s %s" % [world.entities[climber]["pos"], goal])
	_check("Hubschrauber fliegt ueber den Berg, nicht hindurch", over > 0 and lowest > 6.0, "Bilder ueber dem Berg %d, kleinster Abstand %.1f" % [over, lowest])
	# Kamera im Nahbereich ueber den Berg fahren
	world.camera_base_position = Vector3(0, 24, 19)
	var closest := INF
	for step in 120:
		world.camera_rig.position = Vector3(top.x - 60 + step, 0, top.y - 10)
		await get_tree().process_frame
		var eye: Vector3 = world.camera.global_position
		if step > 5:
			closest = minf(closest, eye.y - world._terrain_height(eye.x, eye.z))
	_check("Kamera bleibt ueber dem Berg", closest > 2.0, "kleinster Abstand %.1f" % closest)


func _cover() -> void:
	"""Schuss, Sicht und Umriss hinter einem Berg."""
	print("T --- Deckung")
	Net.start_epoch = 10
	await _new_game("mountains", 21, 1)
	var me: int = world.local_id
	var foe: int = world._sorted_player_ids().filter(func(p): return p != me)[0]
	var shape = world.map_shape
	var massif: Dictionary = shape.massifs[0]
	var middle: Vector2 = massif["a"].lerp(massif["b"], 0.5)
	var side: Vector2 = (massif["b"] - massif["a"]).normalized().orthogonal() * (float(massif["half"]) + 5.0)
	var here := Vector3(middle.x + side.x, 0, middle.y + side.y)
	var there := Vector3(middle.x - side.x, 0, middle.y - side.y)
	for id in world.entities.keys():
		if world.entities[id].get("kind") == "unit":
			world.entities[id]["pos"] = world._player_spawn(0 if int(world.entities[id]["owner"]) == me else 1)
	var gun: int = world._create_unit("panzer", me, here)
	var enemy: int = world._create_unit("panzer", foe, there)
	var wide := here.distance_to(there) + 5.0
	var shooter: Dictionary = world.entities[gun]
	var victim: Dictionary = world.entities[enemy]
	_check("Kein Ziel durch den Berg", world.combat_sys._find_enemy(shooter, wide, []) == -1)
	var keep: Array = shape.massifs
	shape.massifs = []
	_check("Ohne Berg waere es ein Ziel", world.combat_sys._find_enemy(shooter, wide, []) == enemy)
	shape.massifs = keep
	# Sicht: Vergleich mit dem genauen Strahl, dazu das Flugzeug, das darueber hinwegsieht
	var fog = world.fog
	var watcher := {1: {"owner": 1, "pos": here, "kind": "unit", "role": "armor"}}
	fog.update_visibility([1], watcher, func(_e): return wide)
	_check("Boden hinter dem Berg bleibt dunkel", not fog.is_cell_visible(there))
	_check("Der Berg selbst ist zu sehen", fog.is_cell_visible(here.lerp(there, 0.3)))
	var same := 0
	var all := 0
	for x in range(-24, 25):
		for z in range(-24, 25):
			var spot := here + Vector3(x, 0, z) * 2.0
			if spot.distance_to(here) < wide - 2.0 and shape.relief(spot.x, spot.z) < 1.0:
				all += 1
				var eye := Vector3(here.x, world._terrain_height(here.x, here.z) + 2.0, here.z)
				spot.y = world._terrain_height(spot.x, spot.z) + 2.0
				same += int(fog.is_cell_visible(spot) != shape.blocks_line(eye, spot))
	_check("Sichtfeld stimmt mit dem Strahl ueberein", same > all * 0.93, "%d von %d" % [same, all])
	watcher[1]["role"] = "air"
	fog.update_visibility([1], watcher, func(_e): return wide)
	_check("Flugzeug sieht ueber den Berg", fog.is_cell_visible(there))
	# Umriss: alle Berge von beiden Seiten, verglichen mit der Gelaendehoehe entlang des Blicks
	var right := 0
	var wrong := 0
	var covered := 0
	for one in shape.massifs:
		var across: Vector2 = (one["b"] - one["a"]).normalized().orthogonal()
		for turn in [1.0, -1.0]:
			for view in [Vector2(40, 24), Vector2(32, 30), Vector2(70, 40)]:
				var flat: Vector2 = one["a"].lerp(one["b"], 0.5) - across * turn * (float(one["half"]) + 5.0)
				var foot := Vector3(flat.x, world._terrain_height(flat.x, flat.y), flat.y)
				var eye: Vector3 = foot + Vector3(across.x * turn, 0, across.y * turn) * view.x + Vector3.UP * view.y
				var over := -INF
				for step in range(20, 960):
					var at: Vector3 = (foot + Vector3.UP * 1.2).lerp(eye, step / 1000.0)
					over = maxf(over, world._terrain_height(at.x, at.z) - at.y)
				if absf(over) < 0.6:
					continue  # streift den Grat
				var found: bool = world.outline_sys.is_covered(victim, foot, eye)
				covered += int(found)
				right += int(found == (over > 0.0))
				wrong += int(found != (over > 0.0))
	_check("Verdeckte Einheiten werden erkannt, freie nicht", wrong == 0 and covered > 3 and right > covered, "richtig %d, falsch %d, davon verdeckt %d" % [right, wrong, covered])
	# Angriffsbefehl: herumgehen, dann treffen
	victim["hp"] = 100000
	victim["speed"] = 0.0
	victim["attack"] = 0
	shooter["range"] = wide
	shooter["hp"] = 100000
	world.entities[gun]["state"] = "attack"
	world.entities[gun]["target_id"] = enemy
	var early := -1.0
	Engine.time_scale = 5.0
	var time := 0.0
	while time < 90.0 and early < 0.0:
		await get_tree().process_frame
		time += get_process_delta_time()
		if int(victim["hp"]) < 100000:
			early = time
		if int(time / 6.0) != int((time - get_process_delta_time()) / 6.0):
			print("T   %3.0f s %s Ziel %s Ort %s Abstand %.0f von %.0f Berg dazwischen %s Weg %d Leben %d" % [time, shooter.get("state"), shooter.get("target_id"), shooter["pos"].round(), shooter["pos"].distance_to(victim["pos"]), wide, world._mountain_between(shooter, victim), (shooter.get("path", []) as Array).size(), shooter["hp"]])
	Engine.time_scale = 1.0
	_check("Angreifer geht um den Berg und trifft dann", early > 2.0 and not world._mountain_between(shooter, victim), "nach %.0f s, Weg %.0f m" % [early, here.distance_to(shooter["pos"])])


func _old_save() -> void:
	print("T --- Alter Spielstand")
	Net.start_epoch = 1
	await _new_game("highlands", 21, 1)
	_check("Neues Hochland hat Berge", not world.map_shape.massifs.is_empty())
	world._save_game()
	made.append(world.save_path)
	var heights: Array = range(20).map(func(i): return world._terrain_height(i * 9.0 - 90.0, 40.0))
	var old: Node = main.world
	Net.load_game(world.save_path)
	await _await_world(old)
	_check("Geladen: gleiches Gelaende", heights == range(20).map(func(i): return world._terrain_height(i * 9.0 - 90.0, 40.0)))
	var plain = load("res://scripts/game/map_shape.gd").new()
	plain.setup("highlands", 21, 440.0, world.map_shape.starts, 2)
	_check("Karten der Fassung 0.5 bleiben ohne Berge", plain.massifs.is_empty())


func _computer() -> void:
	# Dieselbe Partie im Flachland zeigt, ob die Berge oder der Spielverlauf den Angriff verzoegern
	var plains: Array = await _campaign("plains")
	var mountains: Array = await _campaign("mountains")
	_check("Computer greifen durch die Paesse an", mountains.min() < 45.0 or mountains.min() < plains.min() + 25.0, "Gebirge %s, Flachland %s" % [mountains, plains])


func _campaign(map: String) -> Array:
	"""Kleinster Abstand jedes Computerheers zu einem fremden Startplatz."""
	print("T --- Computergegner: ", map)
	Net.start_epoch = 4
	Net.map_type = map
	Net.map_seed = 4711
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 2, "hard")
	await _await_world(old)
	var closest := {}
	for pid in world.ai_state:
		closest[pid] = INF
	var spawns := {}
	for pid in world._sorted_player_ids():
		spawns[pid] = world.entities[_center(pid)]["pos"]
	Engine.time_scale = 8.0
	for part in 110:
		await _seconds(10.0)
		for e in world.entities.values():
			var pid := int(e.get("owner", -1))
			if closest.has(pid) and e.get("kind") == "unit" and String(e.get("role", "")) not in ["citizen", "air", "naval", "support"]:
				for other in spawns:
					if other != pid:
						closest[pid] = minf(closest[pid], e["pos"].distance_to(spawns[other]))
		if closest.values().all(func(d): return d < 45.0):
			break
		if part % 20 == 19:
			for pid in closest:
				var states := {}
				for e in world.entities.values():
					if int(e.get("owner", -1)) == int(pid) and e.get("kind") == "unit" and e.get("role") != "citizen":
						states[e.get("state")] = int(states.get(e.get("state"), 0)) + 1
				print("T   Zeit ", (part + 1) * 10, " Computer ", pid, " naechste ", roundi(closest[pid]), " Heer ", states, " Angriff in ", roundi(float(world.ai_state[pid].get("attack", 0))), " Welle ", world.ai_state[pid].get("wave", 0))
	Engine.time_scale = 1.0
	return closest.values().map(func(d): return roundi(d))
