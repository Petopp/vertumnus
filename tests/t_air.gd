extends SceneTree
# Ausfuehren: godot --headless --path . --script tests/t_air.gd

const STEP := 0.05
var world: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("T ", "ok " if ok else "FEHLER ", label)
	if not ok:
		failures += 1


func _unit(id: int, type_id: String, owner: int, pos: Vector3, heading: float = 0.0) -> Dictionary:
	var unit: Dictionary = root.get_node("GameData").units[type_id].duplicate()
	unit.merge({"id": id, "type": type_id, "kind": "unit", "owner": owner, "pos": pos,
		"heading": heading, "state": "idle", "max_hp": unit["hp"], "hp": unit["hp"]}, true)
	world.entities[id] = unit
	return unit


func _flight_tick(id: int, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		if not world.entities.has(id):
			break
		world._simulate_plane(id, world.entities[id], STEP)


func _navigation() -> void:
	var plane := _unit(1, "spitfire", 1, Vector3.ZERO)
	world._apply_move(1, [1], Vector3(3, 0, 40))
	world._apply_move(1, [1], Vector3(30, 0, 42), true)
	var closest := [INF, INF]
	for i in 1000:
		_flight_tick(1, STEP)
		for index in 2:
			var goal := Vector3(3, 0, 40) if index == 0 else Vector3(30, 0, 42)
			var pos: Vector3 = plane["pos"]
			closest[index] = minf(closest[index], Vector2(pos.x - goal.x, pos.z - goal.z).length())
	_check("Beide Wegpunkte erreicht", closest[0] < 3.0 and closest[1] < 3.0 and plane["state"] == "idle")
	world._apply_patrol(1, [1], Vector3(-35, 0, -20))
	var patrol_turns := 0
	for i in 600:
		var direction := int(plane["patrol_dir"])
		_flight_tick(1, STEP)
		if int(plane["patrol_dir"]) != direction:
			patrol_turns += 1
	_check("Patrouille besucht beide Zielpunkte", patrol_turns >= 2)
	world._apply_stop(1, [1])
	_check("Stopp beendet die Patrouille", plane["state"] == "idle" and not plane.has("patrol_a"))
	world.entities.clear()


func _landing() -> void:
	world.entities[2] = {"id": 2, "type": "airport", "owner": 1, "pos": Vector3.ZERO, "yaw": 0.4}
	for type_id in ["spitfire", "b_17"]:
		for start in [Vector3(0, 0, 45), Vector3(65, 0, -130), Vector3(-40, 0, 8)]:
			var plane := _unit(1, type_id, 1, start, PI * 0.7)
			world._land_planes(1, [1], 2)
			_flight_tick(1, 60.0)
			_check("%s landet aus %s" % [type_id, start], plane.get("air_state") == "hangar")
	var carrier := {"id": 2, "type": "enterprise_carrier", "owner": 1,
		"pos": Vector3(0, 0, 0), "heading": 0.7, "speed_now": 4.0}
	world.entities[2] = carrier
	var first := _unit(1, "corsair", 1, carrier["pos"])
	var second := _unit(3, "corsair", 1, carrier["pos"])
	world._park_plane(first, 2)
	world._park_plane(second, 2)
	world._apply_move(1, [1, 3], Vector3(0, 0, 60))
	_check("Trägerstaffel startet nacheinander", first["air_time"] == 0.0 and second["air_time"] < 0.0)
	for i in 180:
		carrier["pos"] += Vector3(sin(0.7), 0.0, cos(0.7)) * 4.0 * STEP
		_flight_tick(1, STEP)
		_flight_tick(3, STEP)
	_check("Beide Flugzeuge heben vom fahrenden Träger ab", first.get("air_state") == "fly" and second.get("air_state") == "fly")
	world._land_planes(1, [1], 2)
	for i in 1000:
		carrier["pos"] += Vector3(sin(0.7), 0.0, cos(0.7)) * 4.0 * STEP
		_flight_tick(1, STEP)
	_check("Jäger landet auf fahrendem Träger", first.get("air_state") == "hangar")
	world.entities.clear()


func _combat() -> void:
	var fighter := _unit(1, "spitfire", 1, Vector3.ZERO, PI)
	var enemy := _unit(2, "spitfire", 2, Vector3(0, 0, 7), PI)
	world._apply_attack(1, [1], 2)
	_flight_tick(1, STEP)
	_check("Jäger feuert nicht nach hinten", world.pending_hits.is_empty())
	var enemy_hp := int(enemy["hp"])
	for i in 600:
		_flight_tick(1, STEP)
		_flight_tick(2, STEP)
		world._resolve_hits(STEP)
		if int(enemy["hp"]) < enemy_hp:
			break
	_check("Jäger trifft ein bewegtes Luftziel", int(enemy["hp"]) < enemy_hp)
	world.entities.clear()
	world.pending_hits.clear()

	fighter = _unit(1, "spitfire", 1, Vector3.ZERO)
	enemy = _unit(2, "me_109", 2, Vector3(0, 0, 12), PI)
	world._apply_attack(1, [1], 2)
	world._apply_attack(2, [2], 1)
	_flight_tick(1, STEP)
	_flight_tick(2, STEP)
	_flight_tick(1, STEP)
	_check("Jäger passieren sich auf unterschiedlichen Höhen",
		float(fighter["combat_lift"]) > 0.0 and float(enemy["combat_lift"]) < 0.0)
	world.entities.clear()
	world.pending_hits.clear()

	var bomber := _unit(1, "b_17", 1, Vector3.ZERO)
	var target := _unit(2, "club_man", 2, Vector3(0, 0, 7))
	var nearby := _unit(3, "club_man", 2, Vector3(2, 0, 8))
	var aircraft := _unit(4, "spitfire", 2, Vector3(0, 0, 7))
	var ground_hp := int(target["hp"])
	var aircraft_hp := int(aircraft["hp"])
	world._apply_attack(1, [1], 4)
	_check("Bomber nimmt kein Luftziel an", bomber["state"] == "idle")
	world._apply_attack(1, [1], 2)
	_flight_tick(1, STEP)
	world._resolve_hits(STEP)
	_check("Bombenschaden setzt erst beim Einschlag ein", int(nearby["hp"]) == ground_hp and not world.pending_hits.is_empty())
	target["pos"] = Vector3(0, 0, 35)
	world.entities.erase(1)
	world._resolve_hits(1.0)
	_check("Abwurf bleibt am Abwurfziel wirksam", int(target["hp"]) == ground_hp and int(nearby["hp"]) < ground_hp)
	_check("Luftziele bleiben beim Bombeneinschlag unbeschädigt", int(aircraft["hp"]) == aircraft_hp)


func _air_rules() -> void:
	world.entities.clear()
	var plane := _unit(1, "spitfire", 1, Vector3.ZERO)
	var bow := _unit(2, "chariot_archer", 2, Vector3.RIGHT)
	var flak := _unit(3, "halftrack", 2, Vector3.LEFT)
	_check("Nur geeignete Flugabwehr erfasst Luftziele", not world._can_attack_target(bow, plane) and world._can_attack_target(flak, plane))
	var bomber := _unit(4, "b_17", 1, Vector3.ZERO)
	var jet := _unit(5, "f_15", 1, Vector3.ZERO)
	_check("Reisegeschwindigkeiten nach Klasse und Epoche", world._cruise_speed(bomber) < world._cruise_speed(plane) and world._cruise_speed(plane) < world._cruise_speed(jet))
	world._escort(1, [1,5], 4)
	_check("Begleitschutz beidseitig", world._wing_goal(plane, bomber).x * world._wing_goal(jet, bomber).x < 0)
	world._apply_stop(1, [1])
	_check("Stopp beendet Geleit", not plane.has("wing_leader"))
	world.entities[6] = {"id": 6, "type": "airport", "owner": 1, "pos": Vector3.ZERO}
	plane.merge({"home": 6, "air_state": "fly", "fuel": 0.01}, true)
	_flight_tick(1, STEP)
	_check("Leerer Tank beendet den Flug auch mit Heimatbasis", not world.entities.has(1))
	world.entities.clear()


func _network_snapshot() -> void:
	world.entities.clear()
	for id in [1, 2]:
		var model := Node3D.new()
		world.add_child(model)
		world.entity_visuals[id] = {"root": model}
	world._apply_snapshot_part({
		1: {"t": "spitfire", "o": 1, "k": "unit", "p": Vector3.ZERO, "hp": 100, "mp": 100, "tr": 0.4, "cl": 5.0},
		2: {"t": "corsair", "o": 2, "k": "unit", "p": Vector3.RIGHT, "hp": 100, "mp": 100},
	})
	_check("Flugzeuge bleiben nach Netzabgleich als Ziele anwählbar",
		world._can_attack_target(world.entities[1], world.entities[2]) and is_equal_approx(world.entities[1]["turn_now"], 0.4))
	_check("Höhenstaffelung wird beim Netzabgleich übernommen", float(world.entities[1]["combat_lift"]) == 5.0)


func _model_attitude() -> void:
	var figure = load("res://scripts/game/model_visual.gd").new()
	var model := Node3D.new()
	figure.add_child(model)
	model.rotation.y = PI
	figure.model_root = model
	figure.set_flight(16.0, -0.2, -0.4)
	_check("Querlage verschiebt das Modell nicht seitlich", model.position.is_equal_approx(Vector3.UP * 16.0))
	_check("Die Flugzeugnase steigt beim Hochziehen", (model.basis * Vector3.FORWARD).y > 0.0)
	figure.free()


func _run() -> void:
	var script := load("res://scripts/game/world.gd") as GDScript
	if script == null or not script.can_instantiate():
		quit(1)
		return
	world = script.new()
	root.add_child(world)
	world.set_process(false)
	world.local_id = -1
	_navigation()
	_landing()
	_combat()
	_air_rules()
	_network_snapshot()
	_model_attitude()
	world.free()
	quit(1 if failures > 0 else 0)
