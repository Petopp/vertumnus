extends Node
# Prueft die Meldungen vom 03.12.: Starteinheit, Rohstoffe, Mauern/Tuerme/Tore, Zerstoeren, Sammelpunkt.

var main: Node
var world: Node
var bad := 0


func _ready() -> void:
	if get_tree().root.has_meta("neu"):
		queue_free()
		return
	get_tree().root.set_meta("neu", true)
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


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _new_game(map: String, seed_value: int, foes: int, epoch: int = 1) -> void:
	Net.map_type = map
	Net.map_seed = seed_value
	Net.start_epoch = epoch
	Net.end_epoch = 15
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, foes, "normal")
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	for pid in world.players.keys():
		world.players[pid]["ai"] = false


func _rich(pid: int) -> void:
	for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
		world.players[pid][key] = 90000


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	await _fighters()
	await _resources()
	await _walls()
	await _clearing()
	await _rally_and_gate()
	Net.start_epoch = 1
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()


func _fighters() -> void:
	print("T --- Starteinheit")
	for epoch in range(1, 16):
		await _new_game("plains", 100 + epoch, 2, epoch)
		var found: Array = []
		var right := true
		for pid in world.players.keys():
			var mine: Array = world.entities.values().filter(func(e): return int(e.get("owner", -1)) == pid and e.get("kind") == "unit" and e.get("role") != "citizen")
			if mine.size() != 1:
				right = false
				continue
			var unit: Dictionary = GameData.units[mine[0]["type"]]
			found.append(mine[0]["type"])
			if int(unit.get("epoch", 1)) > epoch or int(unit.get("last_epoch", 15)) < epoch:
				right = false
		_check("Epoche %2d: Starteinheit zeitgemaess" % epoch, right and found.size() == 3, str(found))


func _resources() -> void:
	print("T --- Rohstoffe")
	for map in ["continental", "plains", "forest", "highlands", "small_islands"]:
		await _new_game(map, 4711, 3)
		var minerals: Array = world.nodes.values().filter(func(n): return n["kind"] in ["gold", "stone", "iron", "coal"])
		var closest := INF
		var tight := 0
		for i in minerals.size():
			var best := INF
			for j in minerals.size():
				if i != j:
					best = minf(best, Vector2(minerals[i]["pos"].x - minerals[j]["pos"].x, minerals[i]["pos"].z - minerals[j]["pos"].z).length())
			closest = minf(closest, best)
			if best < 6.0:
				tight += 1
		var homes: Array = []
		for index in world._sorted_player_ids().size():
			var spawn: Vector3 = world._player_spawn(index)
			var near := {}
			for n in minerals:
				if Vector2(n["pos"].x - spawn.x, n["pos"].z - spawn.z).length() < 31.0:
					near[n["kind"]] = int(near.get(n["kind"], 0)) + 1
			homes.append([near.get("gold", 0), near.get("stone", 0), near.get("iron", 0)])
		var stock := 0
		for n in minerals:
			stock += int(n["amount"])
		var woods: int = world.nodes.values().filter(func(n): return n["kind"] == "wood").size()
		_check(map + ": Erze mit Abstand", closest >= 3.4 and tight <= minerals.size() / 10, "%d Vorkommen, engstes %.1f, unter 6 m: %d, Vorrat %d, Baeume %d" % [minerals.size(), closest, tight, stock, woods])
		_check(map + ": jeder Start hat Stein", homes.all(func(h): return h[1] >= 2), str(homes))
		var hidden: Array = []
		for index in world._sorted_player_ids().size():
			var home: Vector3 = world._player_spawn(index)
			var ores := {}
			for deposit in world.geology_sys.deposits:
				if Vector2(deposit["pos"].x - home.x, deposit["pos"].z - home.z).length() < 40.0:
					ores[deposit["ore"]] = int(ores.get(deposit["ore"], 0)) + 1
			hidden.append(ores)
		_check(map + ": jeder Start hat Gold, Eisen und Kohle im Boden", hidden.all(func(h): return h.size() == 3), str(hidden))


func _clear_area(center: Vector3, radius: float) -> void:
	for id in world._nodes_near(center.x, center.z, radius):
		if Vector2(world.nodes[id]["pos"].x - center.x, world.nodes[id]["pos"].z - center.z).length() < radius:
			world._remove_node(id)


func _flat_spot(spawn: Vector3) -> Vector3:
	for ring in [26.0, 34.0, 42.0, 50.0, 60.0]:
		for k in 32:
			var at: Vector3 = spawn + Vector3(ring, 0.0, 0.0).rotated(Vector3.UP, TAU * k / 32.0)
			var ok := true
			for dx in range(-18, 19, 4):
				for dz in range(-12, 13, 4):
					var h: float = world._terrain_height(at.x + dx, at.z + dz)
					if h < world.SEA_LEVEL + 0.5 or absf(h - world._terrain_height(at.x, at.z)) > 1.2:
						ok = false
			if ok:
				at.y = world._terrain_height(at.x, at.z)
				return at
	return Vector3.INF


func _build_line(from: Vector3, to: Vector3) -> Array:
	var segments: Array = world._wall_segments(from, to)
	var failed: Array = []
	for s in segments:
		if not world._place_building(world.local_id, "wall", s[0], [], true, s[1], s[2]):
			failed.append([s[0], world._placement_problem("wall", s[0], s[1])])
	return [segments.size(), failed]


func _largest_gap(from: Vector3, to: Vector3) -> float:
	"""Laengste Strecke auf der Linie, die weder Mauer noch Turm noch Tor abdeckt."""
	var gap := 0.0
	var worst := 0.0
	var length := Vector2(to.x - from.x, to.z - from.z).length()
	var t := 0.0
	while t <= length:
		var p := from.lerp(to, t / length)
		var covered := false
		for e in world.entities.values():
			if e.get("type") not in ["wall", "tower", "gate"]:
				continue
			var rel := Vector2(p.x - e["pos"].x, p.z - e["pos"].z)
			var yaw := float(e.get("yaw", 0.0))
			var axis := Vector2(cos(yaw), -sin(yaw))
			var half := 2.0 if e["type"] == "tower" else float(GameData.buildings[e["type"]]["size"][0]) * 0.5 * float(e.get("stretch", 1.0))
			if e["type"] == "tower":
				covered = covered or rel.length() <= 2.05
			elif absf(rel.dot(axis)) <= half + 0.05 and absf(rel.cross(axis)) <= 1.2:
				covered = true
		gap = 0.0 if covered else gap + 0.2
		worst = maxf(worst, gap)
		t += 0.2
	return worst


func _reset_forts() -> void:
	for id in world.entities.keys():
		if world.entities[id].get("type") in ["wall", "tower", "gate"]:
			world._remove_building_quietly(id)
			world.barriers.erase(id)


func _count(type_id: String) -> int:
	return world.entities.values().filter(func(e): return e.get("type") == type_id).size()


func _walls() -> void:
	print("T --- Mauern, Tuerme, Tore")
	await _new_game("plains", 5, 1, 4)
	var me: int = world.local_id
	_rich(me)
	var at := _flat_spot(world._player_spawn(world._sorted_player_ids().find(me)))
	_check("freie Testflaeche", at != Vector3.INF)
	_clear_area(at, 30.0)
	var a := at + Vector3(-15, 0, 0)
	var b := at + Vector3(15, 0, 0)
	# 1: Turm steht, Mauer wird hindurchgezogen
	_check("Turm gesetzt", world._place_building(me, "tower", at + Vector3(1.3, 0, 0.8), []))
	var line := _build_line(a, b)
	_check("Mauer durch den Turm vollstaendig", line[1].is_empty() and line[0] >= 6, str(line))
	_check("keine Luecke", _largest_gap(a, b) <= 0.45, str(_largest_gap(a, b)))
	_reset_forts()
	# 2: Mauer von Turm zu Turm, Klick nur in der Naehe
	world._place_building(me, "tower", a, [])
	world._place_building(me, "tower", b, [])
	line = _build_line(a + Vector3(2.5, 0, 1.5), b + Vector3(-2.0, 0, -1.8))
	_check("Mauer von Turm zu Turm", line[1].is_empty() and _largest_gap(a, b) <= 0.45, str(line) + " Luecke " + str(_largest_gap(a, b)))
	_reset_forts()
	# 3: Turm nachtraeglich auf die Mauer
	_build_line(a, b)
	var walls := _count("wall")
	var snap: Array = world._tower_snap(at + Vector3(0.7, 0, 1.4), 0.0)
	_check("Turm rastet auf Mauer ein", absf(snap[0].z - at.z) < 0.1, str(snap))
	_check("Turm auf Mauer erlaubt", world._place_building(me, "tower", snap[0], [], false, snap[1]), world._placement_problem("tower", snap[0], snap[1]))
	_check("Mauerstueck darunter ersetzt", _count("wall") < walls and _largest_gap(a, b) <= 0.45, "%d -> %d, Luecke %.1f" % [walls, _count("wall"), _largest_gap(a, b)])
	_reset_forts()
	# 4: Tor in die Mauer, Turm ans Torende
	_build_line(a, b)
	var gate: Array = world._gate_snap(at + Vector3(0.5, 0, 1.0))
	_check("Tor in der Mauer", world._place_building(me, "gate", gate[0], [], false, gate[1]), world._placement_problem("gate", gate[0], gate[1]))
	var end: Vector3 = gate[0] + Vector3(cos(gate[1]), 0, -sin(gate[1])) * 6.8
	snap = world._tower_snap(end + Vector3(1.0, 0, 1.2), 0.0)
	_check("Turm ans Torende", world._place_building(me, "tower", snap[0], [], false, snap[1]), world._placement_problem("tower", snap[0], snap[1]))
	_check("Mauer-Tor-Turm ohne Luecke", _largest_gap(a, b) <= 1.4, str(_largest_gap(a, b)))
	_check("Turm mitten im Tor verboten", world._placement_problem("tower", gate[0], 0.0) != "")
	_reset_forts()
	# 5: erst Turm, dann Tor daneben, dann Mauer ueber beide
	world._place_building(me, "tower", at, [])
	gate = world._gate_snap(at + Vector3(7.5, 0, 0.6))
	_check("Tor neben Turm", world._place_building(me, "gate", gate[0], [], false, gate[1]), str(gate) + " " + world._placement_problem("gate", gate[0], gate[1]))
	b = at + Vector3(19, 0, 0)
	line = _build_line(a, b)
	_check("Mauer ueber Turm und Tor", line[1].is_empty() and _largest_gap(a, b) <= 1.0, str(line) + " Luecke " + str(_largest_gap(a, b)))
	var through: Array = world.entities.values().filter(func(e): return e.get("type") == "wall" and absf(e["pos"].x - gate[0].x) < 4.0)
	_check("kein Mauerstueck im Durchgang", through.is_empty(), str(through.size()))
	_check("Turm auf Turm verboten", world._placement_problem("tower", at + Vector3(1, 0, 0), 0.0) != "")
	_check("Haus auf Mauer verboten", world._placement_problem("house", a + Vector3(2, 0, 0), 0.0) != "")


func _clearing() -> void:
	print("T --- Rohstoffe zerstoeren")
	await _new_game("continental", 9, 1)
	var me: int = world.local_id
	var foe: int = world.players.keys().filter(func(p): return p != me)[0]
	var spawn: Vector3 = world._player_spawn(world._sorted_player_ids().find(me))
	var their: Vector3 = world._player_spawn(world._sorted_player_ids().find(foe))
	var make := func(kind: String, at: Vector3, look: Dictionary = {}) -> int:
		at.y = world._terrain_height(at.x, at.z)
		world._create_node(kind, at, look)
		return world.next_node_id - 1
	var near: int = make.call("gold", spawn + Vector3(12, 0, 3))
	_check("nah am eigenen Gebaeude zerstoerbar", world._clear_nodes(me, near, false) == 1 and not world.nodes.has(near))
	var far: int = make.call("stone", (spawn + their) * 0.5)
	for id in world.entities.keys():
		if world.entities[id]["pos"].distance_to(world.nodes[far]["pos"]) < 40.0:
			world.entities.erase(id)
	_check("fern von allem nicht", world._clear_nodes(me, far, false) == 0 and world.nodes.has(far))
	var theirs: int = make.call("iron", their + Vector3(10, 0, 2))
	_check("beim Gegner nicht", world._clear_nodes(me, theirs, false) == 0 and world.nodes.has(theirs))
	var deer: int = make.call("food", spawn + Vector3(14, 0, -4), {"animal": "deer", "yaw": 0.0})
	_check("Tiere nicht", world._clear_nodes(me, deer, false) == 0)
	_clear_area(spawn + Vector3(-16, 0, 0), 10.0)
	var trees: Array = []
	for k in 5:
		trees.append(make.call("wood", spawn + Vector3(-16 + k * 1.5, 0, 0), {"model": "tree_pine", "size": 3.0, "yaw": 0.0}))
	var gone: int = world._clear_nodes(me, trees[2], true)
	_check("Umkreis raeumt gleiche Art", gone == 5, str(gone))
	var one: int = make.call("stone", spawn + Vector3(0, 0, 13))
	world.selected.clear()
	world.selected_node = one
	world._rebuild_commands(true)
	await _frames(3)
	var texts: Array = world.buttons_box.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion()).map(func(c): return c.text)
	_check("Knoepfe beim angeklickten Vorkommen", world.command_panel.visible and texts.size() == 2, str(texts))
	var key := InputEventKey.new()
	key.keycode = KEY_DELETE
	key.physical_keycode = KEY_DELETE
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(5)
	_check("Taste Entf zerstoert", not world.nodes.has(one))


func _rally_and_gate() -> void:
	print("T --- Sammelpunkt und Tor")
	await _new_game("plains", 6, 1, 11)
	var me: int = world.local_id
	_rich(me)
	var at := _flat_spot(world._player_spawn(world._sorted_player_ids().find(me)))
	_clear_area(at, 30.0)
	for type_id in ["factory", "barracks", "cyber_factory", "siege_factory"]:
		var id: int = world._create_building(type_id, me, at, true)
		var goal := at + Vector3(2, 0, 14)
		world._set_rally(me, id, goal, -1)
		world.selected.assign([id])
		await _frames(3)
		var shown: bool = world.rally_marker != null and world.rally_marker.visible and Vector2(world.rally_marker.position.x - goal.x, world.rally_marker.position.z - goal.z).length() < 0.2
		var dots: int = world.rally_marker.get_children().filter(func(c): return String(c.name).begins_with("dot") and c.visible).size()
		_check(type_id + ": Sammelpunkt sichtbar", shown and dots >= 2, "Punkte %d" % dots)
		world.selected.clear()
		world.entities.erase(id)
		if world.entity_visuals.has(id):
			world.entity_visuals[id]["root"].queue_free()
			world.entity_visuals.erase(id)
	var gate: int = world._create_building("gate", me, at, true)
	await _frames(3)
	var entry: Dictionary = world.entity_visuals[gate]
	_check("Tor Epoche 11 modern", String(world._building_model("gate", me)).ends_with("bld_tower_10.glb") and entry.get("door") != null and entry["door"].get_child_count() > 10, str(entry["door"].get_child_count()))
	world.players[me]["epoch"] = 14
	# Die Gebaeude wechseln nach und nach
	for turn in 60:
		world._refresh_building_models()
		await _frames(1)
	await _frames(3)
	_check("Tor wechselt mit der Epoche", world.entity_visuals[gate].get("door") != null and String(world._building_model("gate", me)).ends_with("bld_gate_14.glb"))
	# Tor der Epochen 8 und 9: Eisenband statt gelbem Warnstreifen
	for case in [[8, false], [9, false], [10, true]]:
		world.players[me]["epoch"] = case[0]
		for turn in 60:
			world._refresh_building_models()
			await _frames(1)
		await _frames(3)
		var yellow := false
		for part in world.entity_visuals[gate]["door"].get_children():
			if part is MeshInstance3D and part.material_override != null and part.material_override.albedo_color.is_equal_approx(Color(0.95, 0.75, 0.05)):
				yellow = true
		_check("Tor Epoche %d: Warnstreifen %s" % [case[0], "ja" if case[1] else "nein"], yellow == case[1])
	# Aussehen: gemeinsamer Takt 8 und 10, Modellnummer darf abweichen
	for case in [["temple", 7, "temple_06"], ["temple", 8, "temple_09"], ["hospital", 8, "hospital_09"], ["hospital", 10, "hospital_11"], ["university", 10, "university_11"],
			["siege_factory", 10, "siege_factory_11"], ["farm", 2, "farm_03"], ["cyber_factory", 13, "cyber_factory_11"], ["house", 9, "house_09"],
			["house", 13, "house_12"], ["house", 14, "house_14"], ["capitol", 15, "capitol_14"], ["airport", 14, "airport_14"], ["fortress", 14, "fortress_14"]]:
		world.players[me]["epoch"] = case[1]
		_check("Aussehen %s Epoche %d" % [case[0], case[1]], String(world._building_model(case[0], me)).ends_with("bld_%s.glb" % case[2]), world._building_model(case[0], me))
	# Siedlung -> Stadtzentrum (ab 2) -> Hauptstadt (ab 6)
	var center: int = world._create_building("settlement", me, at + Vector3(0, 0, 24), true)
	for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
		world.players[me][key] = 5000
	var steps := []
	for epoch in [1, 2, 5, 6, 7]:
		world.players[me]["epoch"] = epoch
		steps.append([world._upgrade(me, center), String(world.entities[center]["type"])])
	_check("Hauptstadt: Ausbau ab Epoche 2 und 6", steps == [[false, "settlement"], [true, "town_center"], [false, "town_center"], [true, "capitol"], [false, "capitol"]], str(steps))
	_check("Hauptstadt: bezahlt", int(world.players[me]["gold"]) == 4920 and int(world.players[me]["stone"]) == 4560, str([world.players[me]["gold"], world.players[me]["stone"]]))
	_check("Hauptstadt: Werte uebernommen", int(world.entities[center]["max_hp"]) >= 4200 and int(world.entities[center]["attack"]) >= 30 and int(world.entities[center]["pop_cap"]) == 15, str(world.entities[center]))
	await get_tree().create_timer(1.5).timeout
	_check("Hauptstadt: Modell gewechselt", String(world.entity_visuals[center].get("model_path", "")).contains("bld_capitol_06"), world.entity_visuals[center].get("model_path", ""))
	_check("Hauptstadt: bildet Buerger aus", GameData.trains_units("capitol", 6, 6).has("citizen"))
	var poor: int = world._create_building("town_center", me, at + Vector3(20, 0, 24), true)
	world.players[me]["gold"] = 0
	_check("Hauptstadt: ohne Gold kein Ausbau", not world._upgrade(me, poor) and String(world.entities[poor]["type"]) == "town_center")
	# Zerstoerte Gebaeude geben ihre ganze Grundflaeche im Wegenetz frei, auch gedreht und nach dem Ausbau
	for case in [["airport", 0.0], ["airport", PI * 0.5], ["drone_station", PI * 0.5], ["town_center", 0.0]]:
		var before: PackedByteArray = world.navigation.blocked.duplicate()
		var gone: int = world._create_building(case[0], me, Vector3.ZERO, true, case[1])
		if case[0] == "town_center":
			world.players[me]["gold"] = 5000
			world._upgrade(me, gone)
		var used := _different(before, world.navigation.blocked)
		world._collect_dead([gone], false)
		var left := _different(before, world.navigation.blocked)
		_check("Flaeche frei nach Zerstoerung: %s, Drehung %.0f Grad" % [case[0], rad_to_deg(case[1])], used > 0 and left == 0, "belegt %d, danach noch %d" % [used, left])


func _different(a: PackedByteArray, b: PackedByteArray) -> int:
	var count := 0
	for i in a.size():
		if a[i] != b[i]:
			count += 1
	return count
