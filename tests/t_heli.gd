extends Node
# Inselkarte: Truppen per Transporthubschrauber und per Schiff uebersetzen.

var main: Node
var world: Node
var bad := 0


func _ready() -> void:
	if get_tree().root.has_meta("heli"):
		queue_free()
		return
	get_tree().root.set_meta("heli", true)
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


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _crew(me: int, near: Vector3, count: int) -> Array:
	var ids: Array = []
	for i in count:
		var spot := near + Vector3(i * 1.6 - 4.0, 0.0, 9.0)
		spot.y = world._terrain_height(spot.x, spot.z)
		ids.append(world._create_unit("club_man", me, spot))
	return ids


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	Net.map_type = "large_islands"
	Net.map_seed = 4711
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 1, "easy")
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	for pid in world.players.keys():
		world.players[pid]["ai"] = false
		world.players[pid]["epoch"] = 13
	var me: int = world.local_id
	var home: Vector3 = world._player_spawn(0)
	var there: Vector3 = world._player_spawn(1) + Vector3(18, 0, 14)
	there.y = world._terrain_height(there.x, there.z)
	var home_land: int = world.navigation.land_region(home)
	var far_land: int = world.navigation.land_region(there)
	_check("zwei getrennte Inseln", home_land != far_land and home_land > 0 and far_land > 0, "%d / %d" % [home_land, far_land])
	Engine.time_scale = 3.0
	for kind in ["helicopter_transport", "heavy_transport_helicopter"]:
		var crew := _crew(me, home, 5)
		var heli: int = world._create_unit(kind, me, home + Vector3(14, 0, -10))
		world._apply_board(me, crew, heli)
		await _seconds(20.0)
		var aboard: int = world.entities[heli].get("cargo", []).size()
		_check(kind + ": alle eingestiegen", aboard == 5, str(aboard))
		world._apply_unload(me, [heli], there)
		await _seconds(55.0)
		var landed: int = crew.filter(func(id): return world.entities.has(id) and world.navigation.land_region(world.entities[id]["pos"]) == far_land).size()
		_check(kind + ": auf der Gegnerinsel abgesetzt", landed == 5, "%d von 5, an Bord %d" % [landed, world.entities[heli].get("cargo", []).size()] if world.entities.has(heli) else "Hubschrauber verloren, %d" % landed)
		for id in crew + [heli]:
			if world.entities.has(id):
				world._destroy_own(me, id)
	# Zum Vergleich ein Schiff
	var crew := _crew(me, home, 6)
	var helper = load("res://scripts/game/ai_player.gd").new(world)
	var beach: Vector3 = helper._beach(home, there)
	var ship: int = world._create_unit("transport_atomic", me, beach)
	world._apply_board(me, crew, ship)
	await _seconds(45.0)
	var on: int = world.entities[ship].get("cargo", []).size()
	_check("Schiff: eingestiegen", on >= 4, str(on))
	var shore: Vector3 = helper._beach(there, home)
	world._apply_unload(me, [ship], shore)
	await _seconds(70.0)
	var over: int = crew.filter(func(id): return world.entities.has(id) and world.navigation.land_region(world.entities[id]["pos"]) == far_land).size()
	_check("Schiff: drueben ausgeladen", over >= on and over > 0, "%d, an Bord %d" % [over, world.entities[ship].get("cargo", []).size()])
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
