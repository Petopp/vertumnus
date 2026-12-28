extends Node
# Hilfsprogramm: laedt einen echten Spielstand (Umgebungsvariable SAVE) und spielt Befehle nach.

var main: Node
var world: Node


func _ready() -> void:
	if get_tree().root.has_meta("nachladen"):
		queue_free()
		return
	get_tree().root.set_meta("nachladen", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	var problem: String = Net.load_game(OS.get_environment("SAVE"))
	print("T laden: ", problem)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.world
	while not world.setup_done:
		await get_tree().process_frame
	for pid in world.players.keys():
		if int(pid) != world.local_id:
			world.players[pid]["ai"] = false
	Engine.time_scale = 6.0
	# Luftangriff nachspielen: Bomber und Jaeger gegen ein feindliches Gebaeude
	var planes := []
	for id in world.entities:
		var e: Dictionary = world.entities[id]
		if int(e.get("owner", -1)) == world.local_id and e.get("role") == "air" and e.get("type") in ["b_17", "me_262", "me_109", "spitfire"]:
			planes.append(int(id))
			e["fuel"] = world._flight_time(e)
			if String(e.get("air_state", "")) == "hangar":
				e["grounded"] = false
				world._launch(e)
	var foe := -1
	var best := 1e9
	var me_pos: Vector3 = world.entities[82]["pos"]
	for id in world.entities:
		var e2: Dictionary = world.entities[id]
		if int(e2.get("owner", -1)) == 2 and e2.get("kind") == "building" and e2.get("type") in ["tower", "house", "barracks"]:
			var dd: float = e2["pos"].distance_to(me_pos)
			if dd < best:
				best = dd
				foe = int(id)
	print("T Ziel ", foe, " ", world.entities[foe]["type"], " ", world.entities[foe]["pos"], " Abstand ", best, " hp ", world.entities[foe]["hp"])
	await _seconds(2.0)
	world._apply_attack(world.local_id, planes, foe)
	for step in 30:
		await _seconds(3.0)
		var line := "T t=%d hp %s |" % [step * 3 + 3, str(world.entities.get(foe, {}).get("hp", "tot"))]
		for id in planes:
			var e3: Dictionary = world.entities.get(id, {})
			line += " %s %s %s f%.0f d%.0f;" % [e3.get("type"), e3.get("air_state"), e3.get("state"), float(e3.get("fuel", 0)), e3["pos"].distance_to(world.entities[foe]["pos"]) if world.entities.has(foe) else -1.0]
		print(line)
	print("T ENDE")
	QuitGuard.shutdown()
