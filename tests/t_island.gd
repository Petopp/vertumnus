extends Node
# Inselkarte Computer gegen Computer: baut er Hafen und Transporter und setzt ueber?

var main: Node
var world: Node


func _ready() -> void:
	if get_tree().root.has_meta("island"):
		queue_free()
		return
	get_tree().root.set_meta("island", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	Net.map_type = OS.get_environment("ISLAND_MAP") if OS.has_environment("ISLAND_MAP") else "large_islands"
	Net.map_seed = 4711
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 1, "hard")
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	for pid in world.players.keys():
		world.players[pid]["ai"] = true
		world.players[pid]["epoch"] = 4
		for key in ["food", "wood", "gold", "stone", "iron"]:
			world.players[pid][key] = 2500
		if not world.ai_state.has(pid):
			world.ai_state[pid] = {"economy": 2.0, "build": 8.0, "military": 6.0, "attack": 120.0, "wave": 0}
		world.ai_state[pid]["attack"] = 120.0
	var spots: Array = world.map_shape.starts
	var regions: Array = spots.map(func(p): return world.navigation.land_region(Vector3(p.x, 0, p.y)))
	print("T Karte %s, Heimatgebiete %s, Knoten %d" % [Net.map_type if world.config.get("map") == null else world.config["map"], str(regions), world.nodes.size()])
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 16
	var game := 0.0
	var next := 0.0
	var landed_max := {}
	var last_inv := {}
	var started := Time.get_ticks_msec()
	while game < 1200.0 and Time.get_ticks_msec() - started < 700000:
		await get_tree().process_frame
		game += get_process_delta_time()
		for pid in world.players.keys():
			var inv: Dictionary = world.ai_state[pid].get("invasion", {})
			var ship: Dictionary = world.entities.get(int(inv.get("ship", 0)), {})
			var text := "keine"
			if not inv.is_empty():
				var states := {}
				for id in inv["units"]:
					var st: String = world.entities[id]["state"] if world.entities.has(id) else "weg/an Bord"
					states[st] = states.get(st, 0) + 1
				text = "%s tries=%d ladung=%d schiff=%s ausladen=%s truppe=%s" % [inv["phase"], inv["tries"], ship.get("cargo", []).size(), ship.get("state", "-"), str(ship.get("unload_on_arrival", false)), str(states)]
			var short := text.split(" ladung")[0]
			if last_inv.get(pid, "keine") != short:
				last_inv[pid] = short
				print("T    %.0fs P%d %s" % [game, pid, text])
		for id in world.entities:
			var e: Dictionary = world.entities[id]
			if e.get("kind") == "unit" and e.get("role") != "naval" and e.get("role") != "air":
				var owner := int(e["owner"])
				var index: int = world._sorted_player_ids().find(owner)
				var region: int = world.navigation.land_region(e["pos"])
				if region > 0 and index >= 0 and region == regions[1 - index]:
					landed_max[owner] = maxi(int(landed_max.get(owner, 0)), 1)
		if game >= next:
			next += 150.0
			var line := "T min %2d" % int(game / 60.0)
			for pid in world.players.keys():
				var docks := 0
				var carriers := 0
				var abroad := 0
				var people := 0
				var index: int = world._sorted_player_ids().find(pid)
				for id in world.entities:
					var e: Dictionary = world.entities[id]
					if int(e.get("owner", -1)) != pid:
						continue
					if e.get("type") == "dock":
						docks += 1
					if world.TRANSPORTS.has(String(e.get("type", ""))):
						carriers += 1 + e.get("cargo", []).size() * 100
					if e.get("kind") == "unit" and e.get("role") != "naval":
						people += 1
						if world.navigation.land_region(e["pos"]) == regions[1 - index]:
							abroad += 1
				line += " | P%d Leute %d Hafen %d Transport %d(Ladung %d) drueben %d ueberm Meer=%s" % [pid, people, docks, carriers % 100, carriers / 100, abroad, str(world.ai_state[pid].get("overseas"))]
			print(line)
			for id in world.entities:
				var e: Dictionary = world.entities[id]
				if e.get("type") == "dock":
					print("T    Hafen P%d fertig %.2f Schlange %s Holz %d Gold %d" % [e["owner"], e.get("build_progress", 1.0), str(e.get("queue", [])), world.players[int(e["owner"])]["wood"], world.players[int(e["owner"])]["gold"]])
			for id in world.entities:
				var e: Dictionary = world.entities[id]
				if world.TRANSPORTS.has(String(e.get("type", ""))):
					var spot = world._landing_spot(e)
					print("T    Schiff P%d %s Zustand %s Ladung %d Pos %s Ziel %s Weg %d ausladen=%s Strand in Reichweite=%s Phase %s" % [e["owner"], e["type"], e["state"], e.get("cargo", []).size(), str(e["pos"].round()), str(e.get("target", Vector3.ZERO).round()), e.get("path", []).size(), str(e.get("unload_on_arrival", false)), str(spot != null), str(world.ai_state[int(e["owner"])].get("invasion", {}).get("phase", "-"))])
	print("T Landung geschafft: ", landed_max.keys())
	print("T ENDE nach ", int(game))
	QuitGuard.shutdown()
