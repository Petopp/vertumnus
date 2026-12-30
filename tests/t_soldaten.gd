extends Node
# Neue Fusssoldaten in einem echten Spiel: Modell, Groesse, Mischung mit Soldatinnen, Bewegungen, Gefecht.

const MV := preload("res://scripts/game/model_visual.gd")

var main: Node
var world: Node
var bad := 0


func _ready() -> void:
	if get_tree().root.has_meta("soldaten"):
		queue_free()
		return
	get_tree().root.set_meta("soldaten", true)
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


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	await _new_game("continental", 4711, 1, 14)
	for pid in world.players.keys():
		world.players[pid]["ai"] = false
	var ids: Array = world._sorted_player_ids()
	var me: int = world.local_id
	var foe: int = ids[1] if ids[0] == me else ids[0]
	var home: Vector3 = world._player_spawn(ids.find(me))
	var types: Array = GameData.units.keys().filter(func(t): return MV.unit_model(t).contains("/soldier_"))
	types.sort()
	_check("37 Fusssoldaten und 12 Berittene haben eine neue Figur", types.size() == 49, str(types.size()))
	var women := 0
	for type_id in types:
		var men_path: String = MV.unit_model(type_id)
		var woman_path: String = MV.unit_model(type_id, true)
		var wrong: Array = []
		for k in 3:
			var id: int = world._create_unit(type_id, me, home + Vector3(6 + k, 0, 6))
			await _frames(2)
			var body: Node3D = world.entity_visuals[id]["root"]
			if not body is MV:
				body = body.find_children("*", "", true, false).filter(func(c): return c is MV).front()
			var wanted: String = woman_path if id % 3 == 0 else men_path
			var clips: Array = Array(body.animation_player.get_animation_list()) if body and body.animation_player else []
			if body == null or body.model_root == null or body.model_root.scene_file_path != wanted:
				wrong.append("Modell")
			for clip in ["walk", "action", "idle", "die"]:
				if not clip in clips:
					wrong.append("ohne " + clip)
			var tall := float(body.model_height()) if body else 0.0
			if tall < 1.6 or tall > ({"pike_man": 4.6, "war_elephant": 5.2, "elephant_archer": 5.2}.get(type_id, 3.6)):  # Hoehe samt Waffe, die Pike steht senkrecht
				wrong.append("Hoehe %.2f" % tall)
			if id % 3 == 0 and woman_path != men_path:
				women += 1
			world.entities.erase(id)
			world.entity_visuals[id]["root"].queue_free()
			world.entity_visuals.erase(id)
		_check(type_id, wrong.is_empty(), str(wrong))
	_check("Je Einheit mit Soldatin ist genau eine von dreien eine Frau", women == 7, str(women))
	# Gefecht: alle Berittenen und die Einheiten der Epochen 11 bis 14 greifen ein Gebaeude an und richten Schaden an
	for type_id in ["horseman", "war_elephant", "chariot_archer",
			"bronze_cavalry", "elephant_archer", "cataphract", "persian_cavalry", "knight", "cavalry_archer", "cuirassier", "dragoon", "imperial_cuirassier",
			"marine", "bazooka", "flame_thrower", "heavy_mortar", "sentinel", "guardian"]:
		var goal: int = world._create_building("barracks", foe, home + Vector3(0, 0, 22), true)
		var before := float(world.entities[goal]["hp"])
		var squad: Array = []
		for k in 3:
			squad.append(world._create_unit(type_id, me, home + Vector3(k * 1.5 - 1.5, 0, 14)))
		world._apply_attack(me, squad, goal)
		var end := Time.get_ticks_msec() + 9000
		while Time.get_ticks_msec() < end and world.entities.has(goal) and float(world.entities[goal]["hp"]) >= before:
			await get_tree().process_frame
		_check("Gefecht " + type_id, not world.entities.has(goal) or float(world.entities[goal]["hp"]) < before, "")
		for id in squad + [goal]:
			world.entities.erase(id)
			if world.entity_visuals.has(id):
				world.entity_visuals[id]["root"].queue_free()
				world.entity_visuals.erase(id)
	Net.start_epoch = 1
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
