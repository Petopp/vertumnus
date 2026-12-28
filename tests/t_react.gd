extends Node

var world: Node


func _ready() -> void:
	world = get_parent()
	_run.call_deferred()


func _seconds(seconds: float) -> void:
	var done := 0.0
	while done < seconds:
		await get_tree().process_frame
		done += get_process_delta_time()


func _run() -> void:
	for i in 20:
		await get_tree().process_frame
	# Computergegner anhalten, damit nur der Versuch laeuft
	for pid in world.players.keys():
		world.players[pid]["ai"] = false
	Engine.time_scale = 3.0
	var me: int = world.local_id
	var foe := 0
	for pid in world.players.keys():
		if int(pid) != me:
			foe = int(pid)
	var home: Vector3 = world._player_spawn(0)
	var site := home + Vector3(30, 0, 30)
	site.y = world._terrain_height(site.x, site.z)
	var house: int = world._create_building("house", me, site, true)
	var attackers: Array = []
	for i in 8:
		attackers.append(world._create_unit("spear_man", foe, site + Vector3(-5 + i * 0.7, 0, -4)))
	world._apply_attack(foe, attackers, house)
	await _seconds(4.0)
	var defender: int = world._create_unit("spear_man", me, site + Vector3(-4, 0, -2))
	world._apply_attack(me, [defender], attackers[0])
	for step in 5:
		await _seconds(0.6)
		var on_units := 0
		var on_house := 0
		for id in attackers:
			if not world.entities.has(id):
				continue
			var tid := int(world.entities[id].get("target_id", 0))
			if world.entities.has(tid) and world.entities[tid].get("kind") == "unit":
				on_units += 1
			elif tid == house:
				on_house += 1
		print("T nach %.1f s: Angreifer gegen Einheiten %d, gegen Haus %d, Verteidiger lebt %s" % [0.6 * (step + 1), on_units, on_house, str(world.entities.has(defender))])
	print("T ENDE")
	QuitGuard.shutdown()
