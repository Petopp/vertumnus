extends Node
# Computer gegen Computer je Schwierigkeit: wann steigt er auf, wann und wie gross ist die erste Welle?

var main: Node
var world: Node


func _ready() -> void:
	if get_tree().root.has_meta("pace"):
		queue_free()
		return
	get_tree().root.set_meta("pace", true)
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
	var level := OS.get_environment("PACE_LEVEL")
	Net.map_type = "continental"
	Net.map_seed = 4711
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 1, level)
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	var rules: Dictionary = world._ai_level()
	for pid in world.players.keys():
		world.players[pid]["ai"] = true
		if not world.ai_state.has(pid):
			world.ai_state[pid] = {"economy": 2.0, "build": 8.0, "military": 6.0, "attack": float(rules["first"]), "wave": 0}
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 16
	var game := 0.0
	var next := 0.0
	var waves := {}
	var first := {}
	var ups := {}
	var started := Time.get_ticks_msec()
	var until := float(rules["first"]) * 1.7
	while game < until and Time.get_ticks_msec() - started < 2200000:
		await get_tree().process_frame
		game += get_process_delta_time()
		for pid in world.players.keys():
			var epoch := int(world.players[pid]["epoch"])
			if epoch != int(ups.get(pid, 1)):
				ups[pid] = epoch
				print("T %s P%d Epoche %d nach %.1f min" % [level, pid, epoch, game / 60.0])
			var wave := int(world.ai_state.get(pid, {}).get("wave", 0))
			if wave != int(waves.get(pid, 0)):
				waves[pid] = wave
				var marching: int = world.entities.values().filter(func(e): return int(e.get("owner", -1)) == pid and String(e.get("state", "")) in ["attack_move", "attack", "board"]).size()
				print("T %s P%d Welle %d nach %.1f min, Epoche %d, unterwegs %d" % [level, pid, wave, game / 60.0, epoch, marching])
				if not first.has(pid):
					first[pid] = [game, epoch]
		if game >= next:
			next += 180.0
			var line := "T %s min %d" % [level, int(game / 60.0)]
			for pid in world.players.keys():
				var p: Dictionary = world.players[pid]
				var army: int = world.entities.values().filter(func(e): return int(e.get("owner", -1)) == pid and e.get("kind") == "unit" and e.get("role") != "citizen").size()
				var citizens: int = world.entities.values().filter(func(e): return int(e.get("owner", -1)) == pid and e.get("role") == "citizen").size()
				line += " | P%d E%d B%d A%d F%d W%d G%d" % [pid, p["epoch"], citizens, army, p["food"], p["wood"], p["gold"]]
			print(line)
	var early := false
	var unrisen := false
	for pid in first:
		if float(first[pid][0]) < float(rules["first"]) - 5.0:
			early = true
		if int(first[pid][1]) - 1 < int(rules["rise"]) and float(first[pid][0]) < float(rules["first"]) * 3.0:
			unrisen = true
	print("T %s Ergebnis: erste Wellen %s, zu frueh=%s, ohne Aufstieg=%s, nie angegriffen=%d, Ende nach %.1f min" % [level, str(first), str(early), str(unrisen), world.players.size() - first.size(), game / 60.0])
	QuitGuard.shutdown()
