extends Node
# Prueft die Warenkette Holz: Holzfaellerhuette, Nachpflanzen, Saegewerk, Traeger, Spielstand, Computergegner.

const SaveGame := preload("res://scripts/game/save_game.gd")

var main: Node
var world: Node
var bad := 0
var made: Array = []


func _ready() -> void:
	if get_tree().root.has_meta("waren"):
		queue_free()
		return
	get_tree().root.set_meta("waren", true)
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
	Net.start_epoch = 3
	await _village()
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


func _village() -> void:
	print("T --- Dorf mit Huette und Saegewerk")
	await _new_game("continental", 21, 1)
	var me: int = world.local_id
	_check("Startvorrat Bretter ab Epoche 3", int(world.players[me]["planks"]) == 200, str(world.players[me]["planks"]))
	var home: Vector3 = world._player_spawn(0)
	var woods := home
	var nearest := INF
	for node in world.nodes.values():
		if node["kind"] == "wood" and home.distance_to(node["pos"]) < nearest and home.distance_to(node["pos"]) > 14.0:
			nearest = home.distance_to(node["pos"])
			woods = node["pos"]
	var camp := _place("lumber_camp", me, woods, 5.0)
	var saw := _place("sawmill", me, home, 12.0)
	_check("Beide Betriebe haben einen Arbeitsplatz", camp > 0 and saw > 0 and world.nodes.has(int(world.entities[camp].get("farm_node", 0))) and world.nodes.has(int(world.entities[saw].get("farm_node", 0))))
	var people: Array = []
	for i in 7:
		people.append(world._create_unit("citizen", me, home + Vector3(8 + i, 0, 8)))
	world._apply_gather(me, people.slice(0, 4), int(world.entities[camp]["farm_node"]))
	world._apply_gather(me, people.slice(4, 7), int(world.entities[saw]["farm_node"]))
	_check("Huette nimmt drei, Saegewerk zwei", world.workshop_sys.staff(camp) == 3 and world.workshop_sys.staff(saw) == 2, "%d %d" % [world.workshop_sys.staff(camp), world.workshop_sys.staff(saw)])
	_check("Fremde duerfen hier nicht arbeiten", world.workshop_sys.hire(me + 1, people, int(world.entities[saw]["farm_node"])).is_empty())
	world.players[me]["wood"] = 1000
	world.players[me]["planks"] = 0
	var last_node: int = world.next_node_id
	Engine.time_scale = 6.0
	await _seconds(60.0)
	var p: Dictionary = world.players[me]
	_check("Saegewerk macht Bretter", int(p["planks"]) >= 25, "Bretter %d" % p["planks"])
	_check("Huette bringt Holz", int(p["wood"]) + int(p["planks"]) > 1000, "Holz %d" % p["wood"])
	await _drives()
	_check("Traeger unterwegs", world.carrier_view.carriers.size() in [2, 3], str(world.carrier_view.carriers.size()))
	# Wald ausduennen: jetzt muss nachgepflanzt werden
	var center: Vector3 = world.entities[camp]["pos"]
	var kept := 0
	for id in world._nodes_near(center.x, center.z, 22.0):
		var node: Dictionary = world.nodes[id]
		if node["kind"] == "wood" and not node.has("farm") and center.distance_to(node["pos"]) <= 22.0:
			kept += 1
			if kept > 3:
				world._remove_node(id)
	last_node = world.next_node_id
	await _seconds(60.0)
	var young: Array = world.nodes.keys().filter(func(i): return i >= last_node and world.nodes[i]["kind"] == "wood" and not world.nodes[i].has("farm"))
	_check("Nachgepflanzt", young.size() >= 1, str(young.size()))
	await _seconds(110.0)
	_check("Junge Baeume werden gross", young.any(func(i): return not world.nodes.has(i) or not world.nodes[i].has("young")), "")
	_check("Holzfaeller bleiben bei der Huette", world.workshop_sys.staff(camp) == 3, str(world.workshop_sys.staff(camp)))
	# Pause und Untergrenze
	world.workshop_sys.toggle(me, saw)
	var before: int = p["planks"]
	await _seconds(12.0)
	_check("Angehalten: keine Bretter", int(p["planks"]) == before)
	world.workshop_sys.toggle(me, saw)
	world.players[me]["wood"] = 20
	world.workshop_sys.toggle(me, camp)
	before = p["planks"]
	await _seconds(2.0)
	_check("Untergrenze Holz haelt an", int(p["planks"]) == before and int(p["wood"]) >= 20)
	Engine.time_scale = 1.0
	# Speichern und laden
	world.players[me]["planks"] = 777
	world._save_game()
	made.append(world.save_path)
	var old: Node = main.world
	Net.load_game(world.save_path)
	await _await_world(old)
	_check("Laden: Bretter, Betriebe und Arbeiter bleiben", int(world.players[me]["planks"]) >= 777 and world.workshop_sys.staff(saw) == 2 and world.nodes.has(int(world.entities[saw]["farm_node"])) and bool(world.entities[camp].get("paused", false)), "%s %s" % [world.players[me]["planks"], world.workshop_sys.staff(saw)])
	# Zerstoeren
	var place := int(world.entities[saw]["farm_node"])
	world._collect_dead([saw])
	Engine.time_scale = 4.0
	await _seconds(25.0)
	Engine.time_scale = 1.0
	_check("Zerstoertes Saegewerk: Arbeitsplatz weg", not world.nodes.has(place) and not world.entities.has(saw))
	_check("Keiner sammelt an einem Platz, den es nicht gibt", not world.entities.values().any(func(e): return int(e.get("gather_node", 0)) == place and e.get("state") == "gather"))


func _computer() -> void:
	print("T --- Computergegner")
	Net.map_type = "continental"
	Net.map_seed = 31
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 2, "normal")
	await _await_world(old)
	Engine.time_scale = 8.0
	var most := {}
	for part in 10:
		await _seconds(90.0)
		for pid in world.ai_state:
			most[pid] = maxi(int(most.get(pid, 0)), int(world.players[pid].get("planks", 0)))
	Engine.time_scale = 1.0
	for pid in world.ai_state:
		var count := {}
		for e in world.entities.values():
			if int(e.get("owner", -1)) == int(pid):
				count[e["type"]] = int(count.get(e["type"], 0)) + 1
		var sawn := 0.0
		for e in world.entities.values():
			if e["type"] == "sawmill" and int(e["owner"]) == int(pid):
				sawn += float(e.get("made", 0.0))
		var p: Dictionary = world.players[pid]
		_check("Computer %s hat Huette und Saegewerk und saegt" % pid, count.has("lumber_camp") and count.has("sawmill") and sawn > 0.0, "gesaegt %d, E%d W%d B%d %s" % [sawn, p["epoch"], p["wood"], p["planks"], count])


func _drives() -> void:
	"""Kein Traeger oder Wagen steht je in einem Gebaeude, auch wenn mitten auf den Weg gebaut wird."""
	var inside := {}
	var paused := 0
	var view = world.carrier_view
	var built := 0
	for i in 400:
		await get_tree().process_frame
		for carrier in view.carriers:
			paused += int(float(carrier["pause"]) > 0.0)
			for e in world.entities.values():
				if e["kind"] != "building" or e["type"] in ["farm", "gate"]:
					continue
				var half: Vector2 = world._extent(e["type"], float(e.get("yaw", 0.0)))
				if absf(carrier["pos"].x - e["pos"].x) < half.x - 0.1 and absf(carrier["pos"].z - e["pos"].z) < half.y - 0.1 and int(e["id"]) != built:
					inside[e["type"]] = int(inside.get(e["type"], 0)) + 1
	_check("Traeger fahren nie durch Gebaeude", inside.is_empty() and not view.carriers.is_empty(), str(inside))
	_check("Traeger halten zum Auf- und Abladen", paused > 0, str(paused))
	# Lagerhaus: naechstes Ziel fuer Traeger und Sammler
	var id: int = view.carriers[0]["home"]
	var shop: Dictionary = world.entities[id]
	var store := 0
	for ring in range(6, 24, 2):
		for step in 16:
			var at: Vector3 = shop["pos"] + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 16.0) * ring
			at.y = world._terrain_height(at.x, at.z)
			if store == 0 and world._placement_problem("warehouse", at, 0.0, int(shop["owner"])) == "":
				store = world._create_building("warehouse", int(shop["owner"]), at, true)
	_check("Lagerhaus ist das Ziel, wenn es naeher liegt", store > 0 and int(view._store_for(shop)["id"]) == store)
	var there: Vector3 = world.entities[store]["pos"]
	_check("Sammler liefern alles im Lagerhaus ab", ["food", "wood", "gold", "stone"].all(func(key): return world.economy_sys._nearest_dropoff(int(shop["owner"]), there + Vector3(1, 0, 0), key) == there))
	world._remove_building_quietly(store)
