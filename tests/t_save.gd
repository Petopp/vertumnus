extends Node
# Speichern, laden, vergleichen und danach weiterspielen.

const SaveGame := preload("res://scripts/game/save_game.gd")

var main: Node
var bad := 0


func _ready() -> void:
	if get_tree().root.has_meta("savetest"):
		queue_free()
		return
	get_tree().root.set_meta("savetest", true)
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


func _summary(world: Node) -> Dictionary:
	var kinds := {}
	for id in world.entities:
		var e: Dictionary = world.entities[id]
		var key := "%d/%s" % [e["owner"], e["type"]]
		kinds[key] = kinds.get(key, 0) + 1
	var explored := 0
	for value in world.fog.explored:
		explored += value
	var wood := 0.0
	for id in world.nodes:
		wood += float(world.nodes[id]["amount"])
	var me: Dictionary = world.players[world.local_id]
	return {"arten": kinds, "knoten": world.nodes.size(), "menge": int(wood), "holz": me["wood"], "gold": me["gold"],
		"epoche": me["epoch"], "pop": me["pop"], "popmax": me["pop_cap"], "erkundet": explored, "naechste": world.next_entity_id,
		"ki": world.ai_state.size()}


func _run() -> void:
	await _frames(40)
	var world: Node = main.world
	var me: int = world.local_id
	var home: Vector3 = world._player_spawn(0)
	world.players[me]["epoch"] = 6
	world.players[me]["wood"] = 4321
	var tower: int = world._create_building("tower", me, home + Vector3(18, 0, 4), true)
	var site: int = world._create_building("house", me, home + Vector3(-18, 0, 6), false)
	var farm: int = world._create_building("farm", me, home + Vector3(0, 0, -18), true)
	var wall: int = world._create_building("wall", me, home + Vector3(8, 0, 18), true, PI * 0.5)
	var scout: int = world._create_unit("citizen", me, home + Vector3(-40, 0, -30))
	world.entities[tower]["hp"] = 111
	world._apply_move(me, [scout], home + Vector3(-60, 0, -40), false)
	await _seconds(5.0)
	var tree_id := 0
	for id in world.nodes:
		if world.nodes[id]["kind"] == "wood":
			tree_id = id
			break
	world.nodes[tree_id]["amount"] = 17
	world.paused = true
	await _frames(40)
	var before := _summary(world)
	var scout_pos: Vector3 = world.entities[scout]["pos"]
	var path := SaveGame.write(world)
	_check("gespeichert", path != "", path)
	_check("in der Liste", SaveGame.list().any(func(entry): return entry["path"] == path))
	var problem: String = Net.load_game(path)
	_check("laden angenommen", problem == "", problem)
	await _frames(3)
	world = main.world
	var waited := 0
	while not world.setup_done and waited < 2000:
		await get_tree().process_frame
		waited += 1
	world.paused = true
	var after := _summary(world)
	for key in before:
		var same: bool = str(before[key]) == str(after[key])
		if key == "erkundet":
			same = after[key] >= before[key]
		if key == "arten":
			same = before[key].size() == after[key].size() and before[key].keys().all(func(k): return after[key].get(k) == before[key][k])
		_check("gleich: " + key, same, "" if same else "%s -> %s" % [str(before[key]), str(after[key])])
	_check("Turm mit Schaden", world.entities.has(tower) and world.entities[tower]["hp"] == 111)
	_check("Baustelle unfertig", world.entities.has(site) and float(world.entities[site]["build_progress"]) < 1.0)
	_check("Mauer gedreht und sperrt", world.entities.has(wall) and world.barriers.has(wall))
	_check("Kundschafter am Platz", world.entities.has(scout) and world.entities[scout]["pos"].distance_to(scout_pos) < 1.0)
	_check("Baum angebrochen", world.nodes.has(tree_id) and int(world.nodes[tree_id]["amount"]) == 17)
	_check("Bilder vorhanden", world.entity_visuals.size() == world.entities.size(), "%d/%d" % [world.entity_visuals.size(), world.entities.size()])
	world.paused = false
	Engine.time_scale = 4.0
	await _seconds(60.0)
	_check("laeuft nach dem Laden weiter", world.entities.size() > 5 and world.entities.has(scout))
	SaveGame.remove(path)
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
