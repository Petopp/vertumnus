extends Node
# Prueft Bodenschaetze, Geologe, Grube, Bergwerk, Koehlerei, Schmelze, Spielstand und Computergegner.
# EE_TEIL=funde, werk oder computer laesst nur diesen Teil laufen.

const SaveGame := preload("res://scripts/game/save_game.gd")
const Tooltips := preload("res://scripts/ui/tooltips.gd")

var main: Node
var world: Node
var bad := 0
var made: Array = []


func _ready() -> void:
	if get_tree().root.has_meta("bergbau"):
		queue_free()
		return
	get_tree().root.set_meta("bergbau", true)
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
	if part in ["", "funde"]:
		await _finds()
	if part in ["", "werk"]:
		await _works()
	if part.begins_with("dichte"):
		await _density(part.trim_prefix("dichte_"))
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


func _density(map: String) -> void:
	"""Nur Messung (EE_TEIL=dichte_<Karte>): Wie oft trifft eine Untersuchung im Umkreis von 60 m, wenn mehr im Boden laege?"""
	await _new_game(map, 77, 3)
	var geo = world.geology_sys
	var spawns: Array = range(world._sorted_player_ids().size()).map(func(i): return world._player_spawn(i))
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var spots: Array = []
	while spots.size() < 4000:
		var home: Vector3 = spawns[spots.size() % spawns.size()]
		var spot := home + Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU) * 60.0 * sqrt(dice.randf())
		if world.navigation.is_walkable(spot):
			spots.append(spot)
	var start: int = geo.deposits.filter(func(d): return not d.get("sea", false)).size()
	for share in [1.0, 1.25, 1.5, 2.0]:
		var tries := 0
		while geo.deposits.filter(func(d): return not d.get("sea", false)).size() < roundi(start * share) and tries < 400:
			geo._bury(["gold", "iron", "coal", "oil"][tries % 4], spawns[(tries / 4) % spawns.size()], geo.FAR, dice, spawns)
			tries += 1
		var land: Array = geo.deposits.filter(func(d): return not d.get("sea", false))
		var hits: int = spots.filter(func(s): return land.any(func(d): return geo._flat(d["pos"], s) <= geo.RADIUS)).size()
		var near: int = land.filter(func(d): return spawns.any(func(s): return geo._flat(d["pos"], s) <= 60.0)).size()
		print("T ok     DICHTE %s x%.2f: %.1f Funde je Start, davon %.1f im Umkreis von 60 m, Treffer %d %%" % [map, share, land.size() / float(spawns.size()), near / float(spawns.size()), hits * 100 / spots.size()])


func _finds() -> void:
	print("T --- Bodenschaetze auf allen Karten")
	for map in ["continental", "plains", "highlands", "mountains", "small_islands", "forest"]:
		await _new_game(map, 77, 3)
		var geo = world.geology_sys
		var fair := true
		var text: Array = []
		for index in world._sorted_player_ids().size():
			var home: Vector3 = world._player_spawn(index)
			var count := {}
			for deposit in geo.deposits:
				if geo._flat(deposit["pos"], home) < 40.0:
					count[deposit["ore"]] = int(count.get(deposit["ore"], 0)) + 1
			fair = fair and geo.ORES.all(func(ore): return count.has(ore))
			text.append(count)
		_check(map + ": jeder Start hat alle drei Erze im Boden", fair, "%d gesamt %s" % [geo.deposits.size(), text])
		var ashore: Array = geo.deposits.filter(func(d): return not d.get("sea", false))
		var buildable: Array = ashore.filter(func(d): return _pit_spot(d["pos"]) != Vector3.INF)
		_check(map + ": Gruben passen auf die Funde", buildable.size() >= ashore.size() * 0.9, "%d von %d" % [buildable.size(), ashore.size()])
		var shape = world.map_shape
		var open: Array = world.nodes.values().filter(func(n): return n["kind"] in ["gold", "iron", "coal"])
		_check(map + ": offenes Erz nur am Bergfuss", open.all(func(n): return shape != null and shape.at_foot(n["pos"].x, n["pos"].z)), str(open.size()))
		_check(map + ": nichts von selbst sichtbar", not world.nodes.values().any(func(n): return n["kind"] == "sign"))


func _pit_spot(near: Vector3) -> Vector3:
	for ring in 5:
		for step in 12:
			var spot: Vector3 = near + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 12.0) * ring * 1.7
			spot.y = world._terrain_height(spot.x, spot.z)
			if world._placement_problem("pit", spot, 0.0, world.local_id) == "":
				return spot
	return Vector3.INF


func _works() -> void:
	print("T --- Geologe und Betriebe")
	Net.start_epoch = 5
	await _new_game("mountains", 21, 1)
	var me: int = world.local_id
	var p: Dictionary = world.players[me]
	var geo = world.geology_sys
	var shops = world.workshop_sys
	_check("Startvorrat Metall und Kohle ab Epoche 5", int(p["metal"]) == 250 and int(p["coal"]) == 100, "%s %s" % [p["metal"], p["coal"]])
	var home: Vector3 = world._player_spawn(0)
	var first: Dictionary = geo.deposits[geo.nearest(home, 60.0)]
	# Geologe laeuft hin und untersucht von selbst
	var scout: int = world._create_unit("geologist", me, world.navigation.walkable_goal(first["pos"] + Vector3(9, 0, 0)))
	world._apply_move(me, [scout], first["pos"])
	Engine.time_scale = 6.0
	await _seconds(22.0)
	_check("Geologe findet den Bodenschatz", me in first["known"], str(first))
	var signs: Array = world.nodes.values().filter(func(n): return n["kind"] == "sign")
	_check("Schild steht", signs.any(func(n): return n["ore"] == first["ore"]), str(signs.size()))
	if not signs.is_empty():
		var worker: int = world._create_unit("citizen", me, home + Vector3(5, 0, 5))
		world._apply_gather(me, [worker], int(signs[0]["id"]))
		_check("Schild laesst sich nicht abbauen", String(world.entities[worker]["state"]) != "gather")
	world.scout_sys.start(world.entities[scout])
	await _seconds(20.0)
	_check("Geologe erkundet von selbst", String(world.entities[scout]["state"]) in ["explore", "survey"], str(world.entities[scout]["state"]))
	# Grube auf dem Fund und eine daneben im Leeren
	var spot := _pit_spot(first["pos"])
	var pit: int = world._create_building("pit", me, spot, true)
	_check("Grube erkennt den Bodenschatz", shops.good_of(world.entities[pit]) == first["ore"], str(world.entities[pit].get("ore")))
	var dry := 0
	for ring in range(12, 60, 3):
		for step in 16:
			var at: Vector3 = home + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 16.0) * ring
			at.y = world._terrain_height(at.x, at.z)
			if dry == 0 and geo.nearest(at, 14.0) < 0 and world._placement_problem("pit", at, 0.0, me) == "":
				dry = world._create_building("pit", me, at, true)
	_check("Grube auch ohne Bodenschatz baubar, foerdert nichts", dry > 0 and shops.good_of(world.entities[dry]) == "" and not shops.busy(world.entities[dry], false))
	# Bergwerk nur am Bergfuss
	var mine := 0
	var refused := false
	for ring in range(10, 100, 4):
		for step in 24:
			var at: Vector3 = home + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 24.0) * ring
			at.y = world._terrain_height(at.x, at.z)
			var problem: String = world._placement_problem("mine", at, 0.0, me)
			if not world.map_shape.at_foot(at.x, at.z):
				refused = refused or problem != ""
				if problem == "":
					_check("Bergwerk fern vom Berg abgelehnt", false, str(at))
			elif mine == 0 and problem == "" and world.navigation.land_region(at) == world.navigation.land_region(home):
				mine = world._create_building("mine", me, at, true, world._natural_yaw("mine", at))
	_check("Bergwerk nur am Bergfuss baubar", mine > 0 and refused, str(mine))
	var kiln := _place("charcoal_kiln", me, home, 12.0)
	var smelter := _place("smelter", me, home, 12.0)
	var staffs := {}
	for shop in [[pit, 4], [mine, 4], [kiln, 2], [smelter, 3], [dry, 1]]:
		var people: Array = []
		for i in int(shop[1]):
			people.append(world._create_unit("citizen", me, world.navigation.walkable_goal(world.entities[shop[0]]["pos"] + Vector3(4 + i, 0, 4))))
		world._apply_gather(me, people, int(world.entities[shop[0]]["farm_node"]))
		staffs[shop[0]] = shop[1]
	_check("Alle Plaetze besetzt", staffs.keys().all(func(id): return shops.staff(id) == int(staffs[id])), str(staffs.keys().map(func(id): return shops.staff(id))))
	await _seconds(6.0)
	_check("Info des Betriebs nennt Besetzung und Fehlende", "4 / 4" in shops.info_lines(world.entities[pit])[0] and "1 / 4 (3" in shops.info_lines(world.entities[dry])[0], str(shops.info_lines(world.entities[dry])))
	_check("Kein dauerhaftes Schild ueber dem Betrieb", not world.entity_visuals[pit].has("worker_label"))
	_check("Hinweis nennt die Arbeitsplaetze", "4" in Tooltips.building_tooltip("mine").get_slice("Braucht Arbeiter: ", 1).left(1), Tooltips.building_tooltip("mine"))
	shops.change_ore(me, mine, "iron")
	for key in p:
		if key in world.RESOURCE_KEYS:
			p[key] = 1000
	var left: float = first["amount"]
	await _seconds(60.0)
	_check("Koehlerei macht Kohle", int(world.entities[kiln].get("made", 0)) >= 20, str(world.entities[kiln].get("made", 0)))
	_check("Schmelze macht Metall", int(p["metal"]) >= 1030 and int(world.entities[smelter].get("made", 0)) == int(p["metal"]) - 1000, str(p["metal"]))
	_check("Bergwerk foerdert", int(world.entities[mine].get("made", 0)) >= 40, "%s, Vorkommen %s" % [world.entities[mine].get("made", 0), world.entities[mine].get("vein", 0)])
	_check("Grube foerdert, Bodenschatz nimmt ab", int(world.entities[pit].get("made", 0)) >= 100 and float(first["amount"]) < left, "%s, %d -> %d" % [world.entities[pit].get("made", 0), left, first["amount"]])
	_check("Leere Grube foerdert nichts", int(world.entities[dry].get("made", 0)) == 0)
	_check("Schild unter der Grube verschwindet", not world.nodes.has(int(first["signs"].get(me, 0))))
	_check("Traeger unterwegs", world.carrier_view.carriers.size() >= 3, str(world.carrier_view.carriers.size()))
	# Umstellen und Mangel
	world._on_ore.call_deferred()
	shops.change_ore(me, mine)
	_check("Bergwerk wechselt auf Gold", shops.good_of(world.entities[mine]) == "gold", shops.good_of(world.entities[mine]))
	p["iron"] = 0
	shops.change_ore(me, mine, "stone")
	if String(first["ore"]) == "iron":
		shops.toggle(me, pit)
	var before: int = p["metal"]
	await _seconds(8.0)
	_check("Ohne Eisen steht die Schmelze", int(p["metal"]) <= before + 6 and shops.short_of(world.entities[smelter]) == "iron", str(shops.info_lines(world.entities[smelter])))
	# Bodenschatz geht zu Ende
	first["amount"] = 5.0
	if bool(world.entities[pit].get("paused", false)):
		shops.toggle(me, pit)
	await _seconds(12.0)
	_check("Erschoepfte Grube hoert auf", float(first["amount"]) == 0.0 and (int(world.entities[pit]["site"]) < 0 or world.entities[pit]["ore"] != ""), str(shops.info_lines(world.entities[pit])))
	Engine.time_scale = 1.0
	# Speichern und laden
	var known: int = geo.deposits.filter(func(d): return me in d["known"]).size()
	world._save_game()
	made.append(world.save_path)
	var old: Node = main.world
	Net.load_game(world.save_path)
	await _await_world(old)
	_check("Laden: Funde, Betriebe und Arbeiter bleiben", world.geology_sys.deposits.filter(func(d): return me in d["known"]).size() == known and shops_ok(mine, 4, "stone") and shops_ok(kiln, 2, "coal"), str(known))


func shops_ok(id: int, workers: int, good: String) -> bool:
	return world.entities.has(id) and world.workshop_sys.staff(id) == workers and world.workshop_sys.good_of(world.entities[id]) == good


func _computer() -> void:
	print("T --- Computergegner")
	Net.map_type = OS.get_environment("EE_KARTE") if OS.has_environment("EE_KARTE") else "continental"
	Net.map_seed = 31
	Net.start_epoch = 3
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 2, "normal")
	await _await_world(old)
	Engine.time_scale = 8.0
	for part in 14:
		await _seconds(90.0)
	Engine.time_scale = 1.0
	for pid in world.ai_state:
		var count := {}
		var output := {}
		for e in world.entities.values():
			if int(e.get("owner", -1)) == int(pid):
				count[e["type"]] = int(count.get(e["type"], 0)) + 1
				if e.has("made"):
					output[e["type"]] = int(output.get(e["type"], 0)) + int(e["made"])
		var p: Dictionary = world.players[pid]
		var stock := {}
		for key in world.RESOURCE_KEYS:
			stock[key] = int(p[key])
		print("T     Computer %s E%d Vorrat %s Ertrag %s Bestand %s" % [pid, p["epoch"], stock, output, count])
		_check("Computer %s foerdert Erz" % pid, int(output.get("pit", 0)) + int(output.get("mine", 0)) > 100)
		_check("Computer %s kommt voran" % pid, int(p["epoch"]) >= 5, "Epoche %d" % p["epoch"])
		if int(p["epoch"]) >= 6:
			_check("Computer %s schmilzt Metall" % pid, int(output.get("smelter", 0)) > 0)
