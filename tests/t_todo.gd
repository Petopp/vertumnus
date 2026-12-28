extends Node
# Prueft die Todo vom 03.12.: Epochengrenzen, Spielstaende, Haefen, Nebel, Drehtasten.

const SaveGame := preload("res://scripts/game/save_game.gd")
const Ai := preload("res://scripts/game/ai_player.gd")

var main: Node
var world: Node
var bad := 0
var made: Array = []


func _ready() -> void:
	if get_tree().root.has_meta("todo"):
		queue_free()
		return
	get_tree().root.set_meta("todo", true)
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
	for key in ["food", "wood", "gold", "stone", "iron"]:
		world.players[pid][key] = 50000


func _center(pid: int) -> int:
	for id in world.entities:
		if int(world.entities[id].get("owner", -1)) == pid and world.entities[id]["type"] in ["settlement", "town_center", "capitol"]:
			return id
	return 0


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	await _epochs()
	await _saves()
	await _docks()
	await _fog()
	await _keys()
	for path in made:
		SaveGame.remove(path)
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()


func _epochs() -> void:
	print("T --- Epochen")
	Net.start_epoch = 5
	Net.end_epoch = 6
	await _new_game("continental", 11, 1)
	var me: int = world.local_id
	_check("Start in Epoche 5 (alle)", world.players.values().all(func(p): return int(p["epoch"]) == 5), str(world.players.values().map(func(p): return p["epoch"])))
	var fighters: Array = world.entities.values().filter(func(e): return e.get("kind") == "unit" and e.get("role") != "citizen").map(func(e): return e["type"])
	_check("Startkaempfer passt zur Epoche", not fighters.has("club_man"), str(fighters))
	_rich(me)
	var home: Vector3 = world._player_spawn(0)
	world._create_building("house", me, home + Vector3(16, 0, 12), true)
	_check("Aufstieg 5 -> 6 erlaubt", world._advance_epoch(me, _center(me)))
	Engine.time_scale = 4.0
	await _seconds(75.0)
	Engine.time_scale = 1.0
	_check("in Epoche 6", int(world.players[me]["epoch"]) == 6, str(world.players[me]["epoch"]))
	_rich(me)
	_check("ueber die End-Epoche hinaus gesperrt", not world._advance_epoch(me, _center(me)))
	Net.start_epoch = 1
	Net.end_epoch = 1
	await _new_game("plains", 12, 1)
	me = world.local_id
	_rich(me)
	world._create_building("house", me, world._player_spawn(0) + Vector3(16, 0, 12), true)
	_check("Start=Ende: kein Aufstieg", not world._advance_epoch(me, _center(me)))
	Net.start_epoch = 15
	Net.end_epoch = 15
	await _new_game("plains", 13, 1)
	Engine.time_scale = 4.0
	for pid in world.players.keys():
		world.players[pid]["ai"] = true
		if not world.ai_state.has(pid):
			world.ai_state[pid] = {"economy": 2.0, "build": 8.0, "military": 6.0, "attack": 30.0, "wave": 0}
	await _seconds(90.0)
	Engine.time_scale = 1.0
	_check("Epoche 15 als Start laeuft", world.entities.size() > 10, str(world.entities.size()))
	Net.start_epoch = 1
	Net.end_epoch = 15


func _saves() -> void:
	print("T --- Spielstaende")
	await _new_game("continental", 21, 1)
	var me: int = world.local_id
	var before := SaveGame.list().size()
	world.players[me]["wood"] = 1111
	world._save_game()
	var first: String = world.save_path
	made.append(first)
	_check("F5 legt Stand an", first != "" and SaveGame.list().size() == before + 1, world.save_name)
	world.players[me]["wood"] = 2222
	world._save_game()
	_check("F5 ueberschreibt denselben", world.save_path == first and SaveGame.list().size() == before + 1)
	# Fenster aus dem Pausenmenue
	world._toggle_pause_menu()
	world._save_from_menu()
	await _frames(3)
	var menus: Array = world.pause_menu.get_children().filter(func(c): return "save_world" in c)
	_check("Speicherfenster offen", menus.size() == 1)
	var menu: Node = menus[0]
	menu.name_edit.text = "Zweite Partie"
	world.players[me]["wood"] = 3333
	menu._save("")
	var second: String = world.save_path
	made.append(second)
	_check("neu gespeichert unter Namen", second != first and SaveGame.list().any(func(e): return e["name"] == "Zweite Partie"))
	_check("Fenster danach zu", world.pause_menu == null)
	world._toggle_pause_menu()
	world._save_from_menu()
	await _frames(3)
	menu = world.pause_menu.get_children().filter(func(c): return "save_world" in c)[0]
	var button := Button.new()
	menu.name_edit.text = "Erste neu"
	world.players[me]["wood"] = 4444
	menu._overwrite(first, button)
	_check("erster Klick fragt nach", button.text != "" and world.pause_menu != null)
	menu._overwrite(first, button)
	button.free()
	var entries := SaveGame.list()
	_check("ueberschrieben", entries.size() == before + 2 and entries.any(func(e): return e["path"] == first and e["name"] == "Erste neu"), str(entries.size() - before))
	for pair in [[second, 3333, "Zweite Partie"], [first, 4444, "Erste neu"]]:
		var old: Node = main.world
		var problem: String = Net.load_game(pair[0])
		await _await_world(old)
		_check("laden: " + pair[2], problem == "" and int(world.players[world.local_id]["wood"]) == pair[1] and world.save_name == pair[2] and world.save_path == pair[0], "%s Holz %d" % [problem, world.players[world.local_id]["wood"]])
	await _new_game("continental", 22, 1)
	_check("neue Partie hat keinen Stand", world.save_path == "" and world.save_name == "")


func _dock_spot(pid: int, around: Vector3, ignore_owner: bool = false) -> Variant:
	"""Wie der Computer: von der Siedlung in alle Richtungen bis zum Wasser."""
	for k in 64:
		var direction := Vector3(cos(TAU * k / 64.0), 0.0, sin(TAU * k / 64.0))
		var distance := 20.0
		while distance < 170.0:
			var probe := around + direction * distance
			if world._terrain_height(probe.x, probe.z) < world.SEA_LEVEL + 0.25:
				break
			distance += 1.0
		if distance >= 170.0:
			continue
		for back in [6.0, 5.0, 4.0, 3.0, 8.0, 2.0, 1.0, 10.0, 0.0, -1.0, -2.0, -3.0]:
			var spot := around + direction * (distance - float(back))
			for yaw in [0.0, PI * 0.5]:
				if world._placement_problem("dock", spot, yaw, pid) == "":
					return [spot, yaw]
	return null


func _docks() -> void:
	print("T --- Haefen")
	for map in ["continental", "mediterranean", "forest", "large_islands", "small_islands", "tournament_islands"]:
		var found := 0
		var total := 0
		var foreign_ok := 0
		var wet_ok := 0
		var wet_total := 0
		for seed_value in [31, 4711, 90210]:
			await _new_game(map, seed_value, 3)
			var ids: Array = world._sorted_player_ids()
			for index in ids.size():
				var pid := int(ids[index])
				total += 1
				var hit: Variant = _dock_spot(pid, world._player_spawn(index))
				if hit != null:
					found += 1
				# Mitten im Wasser darf nie gehen
			for x in range(-200, 201, 8):
				for z in range(-200, 201, 8):
					var point := Vector3(x, 0, z)
					var deep := true
					for offset in [Vector3.ZERO, Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(0, 0, 4), Vector3(0, 0, -4)]:
						if world._terrain_height(x + offset.x, z + offset.z) > world.SEA_LEVEL - 0.4:
							deep = false
					if deep:
						wet_total += 1
						if world._placement_problem("dock", point, 0.0, int(ids[0])) != "":
							wet_ok += 1
			if map.ends_with("islands"):
				var theirs: Variant = _dock_spot(int(ids[1]), world._player_spawn(1))
				if theirs != null and world._placement_problem("dock", theirs[0], theirs[1], int(ids[0])) != "":
					foreign_ok += 1
		_check(map + ": jeder Start hat einen Hafenplatz", found == total, "%d von %d" % [found, total])
		_check(map + ": mitten im Wasser abgelehnt", wet_ok == wet_total, "%d von %d" % [wet_ok, wet_total])
		if map.ends_with("islands"):
			_check(map + ": fremde Insel fuer Arbeiter unerreichbar", foreign_ok == 3, "%d von 3" % foreign_ok)
		# Und die Plaetze lassen sich wirklich fertigbauen
		var built := 0
		var tried := 0
		var notes: Array = []
		for seed_value in [31, 4711, 90210]:
			await _new_game(map, seed_value, 3)
			var ids: Array = world._sorted_player_ids()
			var docks := {}
			for index in ids.size():
				var pid := int(ids[index])
				_rich(pid)
				world.players[pid]["epoch"] = 3
				var spot: Variant = _dock_spot(pid, world._player_spawn(index))
				if spot == null:
					continue
				var workers: Array = world.entities.keys().filter(func(i): return world.entities[i].get("owner") == pid and world.entities[i].get("type") == "citizen")
				tried += 1
				if world._place_building(pid, "dock", spot[0], workers, false, spot[1]):
					docks[pid] = world.next_entity_id - 1
			Engine.time_scale = 4.0
			await _seconds(110.0)
			Engine.time_scale = 1.0
			for pid in docks:
				var mine: Array = world.entities.keys().filter(func(i): return world.entities[i].get("owner") == pid and world.entities[i].get("type") == "dock")
				if mine.size() == 1 and float(world.entities[mine[0]]["build_progress"]) >= 1.0:
					built += 1
				elif mine.size() == 1:
					var dock: Dictionary = world.entities[mine[0]]
					notes.append([seed_value, pid, snappedf(dock["build_progress"], 0.01), world.entities.values().filter(func(e): return e.get("owner") == pid and e.get("type") == "citizen").map(func(e): return [e["state"], snappedf(e["pos"].distance_to(dock["pos"]), 0.1)])])
		_check(map + ": Arbeiter bauen die Haefen fertig", built == tried and tried == 12, "%d von %d %s" % [built, tried, str(notes)])


func _fog() -> void:
	print("T --- Nebel")
	await _new_game("plains", 41, 1)
	var me: int = world.local_id
	var foe := 0
	for pid in world.players.keys():
		if int(pid) != me:
			foe = int(pid)
	var home: Vector3 = world._player_spawn(0)
	var far := Vector3(home.x * 0.1, 0, home.z * 0.1) + Vector3(35, 0, -30)
	far.y = world._terrain_height(far.x, far.z)
	await _seconds(2.0)
	_check("Stelle liegt im Unerforschten", not world.fog.is_explored(far))
	var tent: int = world._create_building("house", foe, far, true)
	var soldier: int = world._create_unit("spear_man", foe, far + Vector3(7, 0, 6))
	var shown := func(id: int) -> bool: return (world.entity_visuals[id]["root"] as Node3D).visible
	_check("neue Gegnerobjekte blitzen nicht auf", not shown.call(tent) and not shown.call(soldier))
	var scout: int = world._create_unit("citizen", me, far + Vector3(3, 0, 5))
	await _seconds(1.5)
	_check("mit Kundschafter sichtbar", shown.call(tent) and shown.call(soldier))
	world._destroy_own(me, scout)
	await _seconds(1.5)
	_check("Gebaeude bleibt bekannt", shown.call(tent))
	_check("Einheit verschwindet wieder", world.entities.has(soldier) and not shown.call(soldier))
	var later: int = world._create_building("house", foe, far + Vector3(-1, 0, 7), true)
	await _seconds(1.0)
	var spot: Vector3 = world.entities[later]["pos"]
	var mine: Array = world.entities.values().filter(func(e): return e.get("owner") == me).map(func(e): return [e["type"], snappedf(e["pos"].distance_to(spot), 0.1), world._vision_of(e)])
	print("T    spaeter: eigene ", mine, " Mitte sichtbar ", world.fog.is_cell_visible(spot), " erkundet ", world.fog.is_explored(spot), " gemerkt ", world.seen_buildings.keys(), " id ", later, " Pos ", spot.round(), " Fern ", far.round(), " Spaeher lebt ", world.entities.has(scout), " Soldat ", world.entities[soldier]["pos"].round() if world.entities.has(soldier) else null)
	_check("spaeter gebautes bleibt verborgen", world.fog.is_explored(far + Vector3(-1, 0, 7)) and not shown.call(later))
	var wrong := 0
	var animals := 0
	for id in world.animal_ids:
		if world.node_visuals.has(id) and world.nodes.has(id) and not world.nodes[id].has("dead"):
			animals += 1
			if (world.node_visuals[id]["root"] as Node3D).visible != world.fog.is_cell_visible(world.nodes[id]["pos"]):
				wrong += 1
	_check("Tiere nur in aktueller Sicht", animals > 0 and wrong <= animals / 20, "%d falsch von %d" % [wrong, animals])
	var leaks := 0
	for id in world.node_visuals:
		var root: Node3D = world.node_visuals[id]["root"]
		if root.visible and not world.fog.is_explored(root.position) and not world.animal_ids.has(id):
			leaks += 1
	for prop in world.scenery_props:
		if is_instance_valid(prop) and prop.visible and not world.fog.is_explored(prop.position):
			leaks += 1
	_check("nichts Gewachsenes im Unerforschten", leaks == 0, str(leaks))
	world._save_game()
	made.append(world.save_path)
	var old: Node = main.world
	Net.load_game(world.save_path)
	await _await_world(old)
	await _seconds(1.0)
	_check("bekannte Gebaeude nach dem Laden", world.entities.has(tent) and shown.call(tent) and not shown.call(later))
	Settings.set_value("fog_of_war", false)
	world._apply_visual_settings()
	await _seconds(1.0)
	_check("Nebel aus: alles sichtbar", shown.call(later) and shown.call(soldier) and not world.fog.visible)
	Settings.set_value("fog_of_war", true)
	world._apply_visual_settings()
	await _seconds(1.0)
	_check("Nebel wieder an", not shown.call(later) and world.fog.visible)


func _key(code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _turned(code: int) -> float:
	world.camera_rig.rotation.y = 0.0
	_key(code, true)
	await _frames(20)
	_key(code, false)
	await _frames(3)
	return world.camera_rig.rotation.y


func _keys() -> void:
	print("T --- Tasten")
	var q: float = await _turned(KEY_Q)
	var e: float = await _turned(KEY_E)
	_check("Q und E drehen getauscht", q < -0.001 and e > 0.001, "Q %.2f E %.2f" % [q, e])
	var field := LineEdit.new()
	var layer := CanvasLayer.new()
	world.add_child(layer)
	layer.add_child(field)
	field.grab_focus()
	await _frames(3)
	var typed: float = await _turned(KEY_Q)
	# Ohne Fenster steht die Maus am Rand und schiebt: darum mit und ohne Taste vergleichen
	var ways: Array = []
	for pressed in [false, true, false]:
		world.camera_rig.position = Vector3.ZERO
		if pressed:
			_key(KEY_S, true)
		await _frames(10)
		_key(KEY_S, false)
		ways.append(Vector2(world.camera_rig.position.x, world.camera_rig.position.z))
		await _frames(3)
	_check("beim Tippen steht die Kamera", absf(typed) < 0.001 and ways[1].distance_to(ways[0]) < 0.8, "%.2f %s" % [typed, str(ways)])
	layer.queue_free()
	await _frames(5)
	field = null
	world.camera_rig.position = Vector3.ZERO
	_key(KEY_S, true)
	await _frames(10)
	_key(KEY_S, false)
	var free := Vector2(world.camera_rig.position.x, world.camera_rig.position.z)
	_check("ohne Textfeld bewegt S die Kamera", free.distance_to(ways[0]) > 0.8, str(free))
