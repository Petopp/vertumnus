extends Node
# Zufallstest: viele Spiele nacheinander, wilde Eingaben und Befehle.

var main: Node
var world: Node
var rnd := RandomNumberGenerator.new()


func _ready() -> void:
	if get_tree().root.has_meta("stress"):
		queue_free()
		return
	get_tree().root.set_meta("stress", true)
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


func _alive() -> bool:
	return is_instance_valid(world) and world.is_inside_tree() and not world.is_queued_for_deletion()


func _any(list: Array) -> Variant:
	return list[rnd.randi() % list.size()] if not list.is_empty() else null


func _ids(owner: int, kind: String) -> Array:
	var out: Array = []
	for id in world.entities.keys():
		var e: Dictionary = world.entities[id]
		if int(e.get("owner", -1)) == owner and (kind == "" or e.get("kind") == kind):
			out.append(id)
	return out


func _some(list: Array, n: int) -> Array:
	var out: Array = []
	for i in n:
		if not list.is_empty():
			out.append(_any(list))
	return out


func _point(near: Vector3) -> Vector3:
	var p := near + Vector3(rnd.randf_range(-35, 35), 0, rnd.randf_range(-35, 35))
	if rnd.randf() < 0.1:
		p = Vector3(rnd.randf_range(-400, 400), 0, rnd.randf_range(-400, 400))
	p.y = world._terrain_height(p.x, p.z)
	return p


func _populate(epoch: int) -> void:
	for pid in world.players.keys():
		world.players[pid]["epoch"] = epoch
		for key in ["food", "wood", "gold", "stone", "iron"]:
			world.players[pid][key] = 100000
	var mid: Vector3 = world._player_spawn(0)
	var units: Array = GameData.units.keys().filter(func(u): return int(GameData.units[u].get("epoch", 1)) <= epoch and int(GameData.units[u].get("epoch", 1)) >= epoch - 2)
	var builds: Array = GameData.buildable_buildings(epoch)
	for pid in world.players.keys():
		for i in 14:
			var u = _any(units)
			if u != null:
				world._create_unit(String(u), pid, _point(mid))
		for i in 5:
			var b = _any(builds)
			if b != null:
				world._create_building(String(b), pid, _point(mid), rnd.randf() < 0.8, float(rnd.randi() % 4) * PI * 0.5)


func _act() -> void:
	var me: int = world.local_id
	var pid: int = me if rnd.randf() < 0.75 else int(_any(world.players.keys()))
	var units := _ids(pid, "unit")
	var builds := _ids(pid, "building")
	var all: Array = world.entities.keys()
	var group := _some(units, rnd.randi_range(1, 8))
	var base: Vector3 = world._player_spawn(0)
	var size := get_viewport().get_visible_rect().size
	var screen := Vector2(rnd.randf_range(0, size.x), rnd.randf_range(0, size.y))
	match rnd.randi() % 28:
		0: world._apply_move(pid, group, _point(base), rnd.randf() < 0.3)
		1: world._apply_attack_move(pid, group, _point(base))
		2: world._apply_patrol(pid, group, _point(base))
		3:
			if not world.nodes.is_empty():
				world._apply_gather(pid, group, _any(world.nodes.keys()))
		4:
			if not all.is_empty():
				world._apply_attack(pid, group, _any(all))
		5: world._place_building(pid, String(_any(GameData.buildings.keys())), _point(base), group, rnd.randf() < 0.5, float(rnd.randi() % 4) * PI * 0.5, rnd.randf_range(0.5, 1.5))
		6:
			if not builds.is_empty():
				world._train(pid, _any(builds), String(_any(GameData.units.keys())))
		7:
			if not builds.is_empty() and not GameData.techs.is_empty():
				world._research(pid, _any(builds), String(_any(GameData.techs.keys())))
		8:
			if not builds.is_empty() and rnd.randf() < 0.1:
				world._advance_epoch(pid, _any(builds))
		9:
			if not units.is_empty():
				world._upgrade(pid, _any(units))
		10: world._apply_hold(pid, group)
		11:
			if not group.is_empty() and rnd.randf() < 0.4:
				world._destroy_own(pid, _any(group))
		12:
			if not units.is_empty():
				var ship = _any(units)
				world._apply_board(pid, group, ship)
				world._apply_unload(pid, [ship], _point(base))
				world._unload(pid, ship)
		13: world._toggle_dive(pid, group)
		14:
			if not builds.is_empty():
				var b = _any(builds)
				world._land_planes(pid, group, b)
				world._set_air_rally(pid, b, String(_any(["fighter", "bomber", "heli"])), _point(base))
				if rnd.randf() < 0.5:
					world._launch_all(pid, b)
		15:
			if not builds.is_empty():
				var b = _any(builds)
				world._set_rally(pid, b, _point(base), 0)
				world._cancel_queue(pid, b, rnd.randi_range(-1, 3))
		16, 17:
			world.selected.clear()
			var pool := _ids(me, "")
			for id in _some(pool, rnd.randi_range(1, 12)):
				if not world.selected.has(id):
					world.selected.append(id)
			world._rebuild_commands(true)
			world._update_selection_rings()
		18, 19:
			var buttons: Array = world.buttons_box.find_children("*", "Button", true, false)
			var b = _any(buttons)
			if b != null and not b.disabled:
				b.pressed.emit()
		20, 21:
			var key: int = _any([KEY_B, KEY_X, KEY_F, KEY_U, KEY_G, KEY_BACKSPACE, KEY_L, KEY_H, KEY_PERIOD, KEY_SPACE, KEY_F2, KEY_DELETE, KEY_F10, KEY_ESCAPE, KEY_P, KEY_R, KEY_1, KEY_2, KEY_F9])
			if key == KEY_F9 and rnd.randf() < 0.8:
				key = KEY_R
			var ev := InputEventKey.new()
			ev.keycode = key
			ev.pressed = true
			ev.ctrl_pressed = rnd.randf() < 0.15
			world._unhandled_input(ev)
		22, 23, 24:
			var button: int = _any([MOUSE_BUTTON_LEFT, MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN])
			var ev := InputEventMouseButton.new()
			ev.button_index = button
			ev.position = screen
			ev.pressed = true
			ev.shift_pressed = rnd.randf() < 0.3
			world._unhandled_input(ev)
			if _alive() and button == MOUSE_BUTTON_LEFT:
				var up := ev.duplicate() as InputEventMouseButton
				up.pressed = false
				if rnd.randf() < 0.3:
					up.position = screen + Vector2(rnd.randf_range(-300, 300), rnd.randf_range(-300, 300))
				world._unhandled_input(up)
		25: world._minimap_order(_point(base), rnd.randf() < 0.3)
		26:
			var citizens: Array = units.filter(func(id): return world.entities[id].get("role") == "citizen")
			var wanted = _any(GameData.buildable_buildings(int(world.players[pid]["epoch"])))
			if wanted != null:
				world._place_building(pid, String(wanted), _point(base), _some(citizens, 3))
		27:
			world.build_mode = String(_any(["wall", "gate", "house", "airport", "dock", ""]))


func _run() -> void:
	rnd.seed = int(OS.get_environment("STRESS_SEED")) if OS.has_environment("STRESS_SEED") else 7
	seed(rnd.seed)
	world = main.world
	await _frames(10)
	var maps: Array = ["continental"]
	maps = load("res://scripts/game/map_shape.gd").TYPES
	print("T Karten ", maps)
	for round in 16:
		var epoch := 1 + (round * 4 + rnd.randi() % 4) % 15
		var ais := rnd.randi_range(1, 7)
		Net.map_type = String(maps[round % maps.size()])
		Net.map_scale = [1.0, 1.5, 2.0][(round / 3) % 3]
		Engine.time_scale = 1.0
		Net.start_skirmish("Test", String(_any(GameData.civs.keys())), rnd.randi() % 8, ais, String(_any(["easy", "normal", "hard"])))
		await _frames(8)
		world = main.world
		_populate(epoch)
		await _frames(4)
		Engine.time_scale = 4.0
		Engine.max_physics_steps_per_frame = 16
		var steps := 0
		var started := Time.get_ticks_msec()
		while steps < 500 and Time.get_ticks_msec() - started < 40000:
			if not _alive():
				break
			for i in 3:
				if _alive():
					_act()
			steps += 1
			await get_tree().process_frame
		var count: int = world.entities.size() if _alive() else -1
		print("T Runde %d Karte %s Gr %.1f E%d KI %d Schritte %d Objekte %d Knoten %d verwaist %d" % [round, Net.map_type, Net.map_scale, epoch, ais, steps, count, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
		# Jede zweite Runde ueber das Hauptmenue verlassen, sonst direkt neu starten
		if round % 2 == 0:
			Net.leave_session()
			await _frames(4)
	print("T ENDE")
	QuitGuard.shutdown()
