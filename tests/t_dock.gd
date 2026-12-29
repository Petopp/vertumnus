extends Node
# Haefen an vielen Kuestenstellen setzen: kommen die Buerger hin und bauen sie?

var main: Node
var world: Node
var bad := 0


func _ready() -> void:
	if get_tree().root.has_meta("dock"):
		queue_free()
		return
	get_tree().root.set_meta("dock", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _seconds(seconds: float) -> void:
	var done := 0.0
	while done < seconds:
		await get_tree().process_frame
		done += get_process_delta_time()


func _new_game(map: String, seed_value: int) -> void:
	Net.map_type = map
	Net.map_seed = seed_value
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 1, "normal")
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	for pid in world.players.keys():
		world.players[pid]["ai"] = false


func _candidates(pid: int, spawn: Vector3) -> Array:
	"""Alle erlaubten Plaetze im Umkreis, danach ausgeduennt."""
	var all: Array = []
	var reasons := {}
	var x := -75.0
	while x <= 75.0:
		var z := -75.0
		while z <= 75.0:
			var spot := spawn + Vector3(x, 0.0, z)
			spot.y = world._terrain_height(spot.x, spot.z)
			if absf(spot.y - world.SEA_LEVEL) < 1.6:
				for yaw in [0.0, PI * 0.5]:
					var why: String = world._placement_problem("dock", spot, yaw, pid)
					reasons[why] = int(reasons.get(why, 0)) + 1
					if why == "":
						all.append([spot, yaw])
						break
			z += 2.0
		x += 2.0
	print("T    Pruefungen am Wasser: ", reasons)
	all.shuffle()
	var picked: Array = []
	for c in all:
		if picked.all(func(p): return Vector2(p[0].x - c[0].x, p[0].z - c[0].z).length() > 14.0):
			picked.append(c)
		if picked.size() >= 14:
			break
	return picked


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	seed(7)
	var total := 0
	var good := 0
	for entry in [["continental", 31]] if OS.has_environment("EE_KURZ") else [["continental", 31], ["mediterranean", 4711], ["forest", 90210], ["highlands", 31], ["large_islands", 4711], ["small_islands", 31], ["tournament_islands", 90210]]:
		await _new_game(entry[0], entry[1])
		var pid: int = world.local_id
		world.players[pid]["epoch"] = 3
		for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
			world.players[pid][key] = 90000
		var spawn: Vector3 = world._player_spawn(world._sorted_player_ids().find(pid))
		print("T --- ", entry[0])
		var spots := _candidates(pid, spawn)
		var jobs: Array = []
		for c in spots:
			var team: Array = []
			for k in 2:
				var at: Vector3 = spawn + Vector3(6.0, 0.0, 0.0).rotated(Vector3.UP, float(jobs.size() * 2 + k) * 0.42)
				team.append(world._create_unit("citizen", pid, at))
			if world._place_building(pid, "dock", c[0], team, false, c[1]):
				jobs.append([world.next_entity_id - 1, team, c])
		# _next_building_site darf niemanden zur Nachbarbaustelle ziehen
		Engine.time_scale = 5.0
		Engine.max_physics_steps_per_frame = 16
		var game := 0.0
		# Weit entfernte Plaetze brauchen laenger; wer haengt, steht auch nach 130 Sekunden noch
		while game < 130.0 and not jobs.all(func(job): return float(world.entities.get(job[0], {}).get("build_progress", 0.0)) > 0.05):
			await get_tree().process_frame
			game += get_process_delta_time()
		Engine.time_scale = 1.0
		var ok := 0
		for job in jobs:
			var dock: Dictionary = world.entities.get(job[0], {})
			if not dock.is_empty() and float(dock["build_progress"]) > 0.05:
				ok += 1
				continue
			var info: Array = []
			for id in job[1]:
				var e: Dictionary = world.entities.get(id, {})
				if e.is_empty():
					continue
				info.append([e["state"], "zu Dock", snappedf(Vector2(e["pos"].x - dock["pos"].x, e["pos"].z - dock["pos"].z).length(), 0.1), "zu Ziel", snappedf(Vector2(e["pos"].x - e["target"].x, e["pos"].z - e["target"].z).length(), 0.1), "Weg", e.get("path", []).size(), "Hoehe", snappedf(e["pos"].y - world.SEA_LEVEL, 0.01), "Gebiet", [world.navigation.land_region(e["pos"]), world.navigation.land_region(e["target"])]])
			for id in job[1]:
				var e: Dictionary = world.entities.get(id, {})
				if e.is_empty():
					continue
				var nav = world.navigation
				var a: Vector2i = nav.world_to_cell(e["pos"])
				var b: Vector2i = nav.world_to_cell(e["target"])
				print("T    Weg: Start ", e["pos"], " frei ", nav.is_walkable(e["pos"]), " Ziel ", e["target"], " frei ", nav.is_walkable(e["target"]), " Ausweich ", nav._nearest_open(b), " Zellen ", a, b, " Netzweg ", nav.grid.get_id_path(a, b).size(), " Weg ", e["path"], " Gelaende ", nav.terrain_blocks(e["pos"]), nav.terrain_blocks(e["target"]))
			print("T    haengt: Dock ", dock.get("pos"), " ", info)
		total += jobs.size()
		good += ok
		print("T ", "ok    " if ok == jobs.size() else "FEHLER", " ", entry[0], ": gebaut an ", ok, " von ", jobs.size(), " Plaetzen")
	print("T Gesamt ", good, " von ", total)
	QuitGuard.shutdown()
