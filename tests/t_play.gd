extends Node
# Spielablaeufe: bauen, drehen, ausbilden, sammeln, Halten, Kartenbefehl, Voelkerbonus, Sieg.

var world: Node
var bad := 0


func _ready() -> void:
	world = get_parent()
	_run.call_deferred()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _seconds(seconds: float) -> void:
	var done := 0.0
	while done < seconds:
		await get_tree().process_frame
		done += get_process_delta_time()


func _run() -> void:
	await _frames(20)
	var pid: int = world.local_id
	# Gegner stillhalten
	world.ai_state.clear()
	var player: Dictionary = world.players[pid]
	for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
		player[key] = 99999
	player["civ"] = "germany"
	player["epoch"] = 11
	Engine.time_scale = 5.0
	var center: Vector3 = world._player_center(pid)
	var citizens: Array = world.entities.keys().filter(func(i): return world.entities[i].get("owner") == pid and world.entities[i].get("role") == "citizen")
	_check("Buerger vorhanden", citizens.size() >= 4, str(citizens.size()))
	# Gedreht bauen
	var spot := Vector3.INF
	for ring in range(14, 60, 3):
		for a in range(24):
			var p := center + Vector3(cos(TAU * a / 24.0), 0.0, sin(TAU * a / 24.0)) * ring
			if spot == Vector3.INF and world._placement_problem("barracks", p, PI * 0.5) == "":
				spot = p
	var before: int = world.next_entity_id
	var placed: bool = world._place_building(pid, "barracks", spot, citizens, false, PI * 0.5)
	_check("Kaserne gedreht gesetzt", placed)
	await _seconds(80.0)
	var barracks: Dictionary = world.entities.get(before, {})
	_check("Kaserne fertig", float(barracks.get("build_progress", 0.0)) >= 1.0, str(barracks.get("build_progress")))
	var root: Node3D = world.entity_visuals[before]["visual"]
	_check("Bild gedreht", is_equal_approx(root.rotation.y, PI * 0.5), str(root.rotation.y))
	# Ausbilden
	var list: Array = GameData.trains_units("barracks", 1, 11)
	var made: int = world.next_entity_id
	_check("Ausbildung angenommen", world._train(pid, before, "doughboy" if list.has("doughboy") else list[0]), str(list))
	await _seconds(110.0)
	_check("Einheit erschienen", world.next_entity_id > made and world.entities.has(made))
	# Sammeln
	player["wood"] = 0
	var wood := -1
	var best := 1.0e9
	for id in world.nodes.keys():
		if world.nodes[id].get("resource") == "wood" and center.distance_to(world.nodes[id]["pos"]) < best:
			best = center.distance_to(world.nodes[id]["pos"])
			wood = id
	world._apply_gather(pid, citizens, wood)
	await _seconds(90.0)
	_check("Holz geliefert", player["wood"] > 0, str(player["wood"]))
	# Halten
	var soldier := made
	var enemy_id: int = world.players.keys().filter(func(i): return i != pid)[0]
	var at: Vector3 = world.entities[soldier]["pos"]
	world._apply_hold(pid, [soldier])
	var foe: int = world._create_unit("citizen", enemy_id, at + Vector3(float(world.entities[soldier]["range"]) + 5.0, 0.0, 0.0))
	await _seconds(8.0)
	_check("Halten: bleibt stehen", world.entities[soldier]["pos"].distance_to(at) < 1.5, str(world.entities[soldier]["pos"].distance_to(at)))
	world.entities[foe]["hp"] = 0
	world._collect_dead([foe], false)
	# Kartenbefehl
	world.selected.assign([soldier])
	var goal := at + Vector3(14.0, 0.0, 6.0)
	world._minimap_order(goal, false)
	await _seconds(10.0)
	_check("Kartenbefehl bewegt", world.entities[soldier]["pos"].distance_to(goal) < 6.0 and not world.entities[soldier].has("hold"), str(world.entities[soldier]["pos"].distance_to(goal)))
	# Voelkerbonus Deutschland
	var panzer: int = world._create_unit("panzer", pid, at + Vector3(0.0, 0.0, 20.0))
	var base: Dictionary = GameData.units["panzer"]
	# Eigene Voelkerwerte seit 27.12.2026 (data/civ_bonuses.json): Panzer +18 % Angriff, Lebenspunkte unveraendert
	_check("Panzer +18% Angriff, LP unveraendert", world.entities[panzer]["max_hp"] == int(base["hp"]) and world.entities[panzer]["attack"] == int(round(base["attack"] * 1.18)), "%d %d" % [world.entities[panzer]["max_hp"], world.entities[panzer]["attack"]])
	# Epochenaufstieg
	var home: int = world.entities.keys().filter(func(i): return world.entities[i].get("owner") == pid and world.entities[i].get("type") in ["settlement", "town_center"])[0]
	player["wood"] = 99999
	_check("Epochenaufstieg angenommen", world._advance_epoch(pid, home))
	await _seconds(100.0)
	_check("Epoche gestiegen", player["epoch"] == 12, str(player["epoch"]))
	_check("Einheit aufgewertet", world.entities.has(soldier) and world.entities[soldier]["type"] != "doughboy", str(world.entities.get(soldier, {}).get("type")))
	# Sieg
	_check("noch kein Spielende", not world.game_over)
	var dead: Array = []
	for id in world.entities.keys():
		if world.entities[id].get("owner") == enemy_id:
			world.entities[id]["hp"] = 0
			dead.append(id)
	world._collect_dead(dead, false)
	await _seconds(8.0)
	_check("Sieg erkannt", world.game_over)
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
