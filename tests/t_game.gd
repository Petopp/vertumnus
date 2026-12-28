extends Node
# Langes Spiel Computer gegen Computer im Zeitraffer.

var world: Node


func _ready() -> void:
	world = get_parent()
	_run.call_deferred()


func _run() -> void:
	for i in 20:
		await get_tree().process_frame
	# Auch den eigenen Platz vom Rechner spielen lassen
	for pid in world.players.keys():
		world.players[pid]["ai"] = true
		if not world.ai_state.has(pid):
			world.ai_state[pid] = {"economy": 2.0, "build": 8.0, "military": 6.0, "attack": 300.0, "wave": 0}
		# Fuer Vergleiche: GAME_STYLE=economic legt die Spielweise aller Computergegner fest
		if OS.has_environment("GAME_STYLE"):
			world.ai_state[pid]["style"] = OS.get_environment("GAME_STYLE")
	print("T Spieler ", world.players.keys(), " Knoten ", world.nodes.size())
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 16
	var game := 0.0
	var next := 0.0
	var last := Time.get_ticks_msec()
	var started := last
	while game < 2400.0 and Time.get_ticks_msec() - started < 780000:
		await get_tree().process_frame
		game += get_process_delta_time()
		if game >= next:
			next += 120.0
			var line := "T min %d (echt %ds)" % [int(game / 60.0), (Time.get_ticks_msec() - started) / 1000]
			for pid in world.players.keys():
				var p: Dictionary = world.players[pid]
				var count := {}
				var army := 0
				var citizens := 0
				var idle := 0
				for e in world.entities.values():
					if int(e.get("owner", -1)) != pid:
						continue
					if e.get("kind") == "building":
						count[e["type"]] = int(count.get(e["type"], 0)) + 1
					elif e.get("role") == "citizen":
						citizens += 1
						if e.get("state") == "idle":
							idle += 1
					else:
						army += 1
				line += "\nT   P%d (%s) E%d Pop %d/%d Buerger %d (frei %d) Armee %d F%d W%d G%d S%d I%d Welle %d Ueberfaelle %d Techs %d %s" % [pid, String(world.ai_state.get(pid, {}).get("style", "")), p["epoch"], p["pop"], p["pop_cap"], citizens, idle, army, p["food"], p["wood"], p["gold"], p["stone"], p["iron"], world.ai_state.get(pid, {}).get("wave", 0), world.ai_state.get(pid, {}).get("raids", 0), p.get("techs", []).size(), str(count)]
			print(line)
	print("T ENDE nach ", int(game), " s")
	QuitGuard.shutdown()
