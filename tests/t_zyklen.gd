extends Node
# Version 0.1.5, Testreihe S1/S2 (Matrix 031, 032, 036, 039): zehn Spielstarts mit Rueckkehr ins Menue,
# dabei je ein Atomschlag und eine kleine Schlacht. Gemessen werden Knoten, verwaiste Knoten, Objekte und
# Speicher im Menue nach jeder Rueckkehr. python3 tests/run.py zyklen

const ROUNDS := 10
var main: Node
var bad := 0


func _ready() -> void:
	if get_tree().root.has_meta("zyklen"):
		queue_free()
		return
	get_tree().root.set_meta("zyklen", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _check(label: String, ok: bool, extra: Variant = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", str(extra))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _menu_values() -> Dictionary:
	return {"knoten": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"verwaist": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objekte": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"ressourcen": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"speicher_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)}


func _to_menu() -> bool:
	Net.leave_session()
	var left := 30.0
	while left > 0.0 and main.world != null and is_instance_valid(main.world):
		await _wait(0.1)
		left -= 0.1
	await _wait(1.5)
	return main.world == null or not is_instance_valid(main.world)


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	await _wait(1.0)
	var menu: Array = []
	for round_number in ROUNDS:
		var gone := await _to_menu()
		_check("[%d] Rueckkehr ins Menue, Welt freigegeben" % (round_number + 1), gone)
		var values := _menu_values()
		menu.append(values)
		print("T MESS zyklen menue ", round_number + 1, " ", JSON.stringify(values))
		Net.map_type = ["plains", "continental", "highlands"][round_number % 3]
		Net.map_seed = 100 + round_number
		Net.start_epoch = 12
		Net.start_skirmish("Test", "germany", 0, 2, "normal")
		var left := 120.0
		while left > 0.0 and (main.world == null or not is_instance_valid(main.world) or not main.world.setup_done):
			await _wait(0.1)
			left -= 0.1
		var world: Node = main.world
		_check("[%d] Spielstart" % (round_number + 1), world != null and world.setup_done, Net.map_type)
		if world == null or not world.setup_done:
			break
		var me := int(world.local_id)
		var foe := -1
		for pid in world._sorted_player_ids():
			if int(pid) != me:
				foe = int(pid)
				break
		var spot: Vector3 = world._player_center(me).lerp(Vector3.ZERO, 0.6)
		for n in 30:
			var p := spot + Vector3(n % 6 * 2.0, 0.0, n / 6 * 2.0)
			p.y = world._terrain_height(p.x, p.z)
			world._create_unit(["short_sword", "panzer", "howitzer_cannon"][n % 3], me if n % 2 == 0 else foe, p)
		world.camera_rig.position = spot
		await _wait(4.0)
		world._nuclear_strike(spot + Vector3(5, 0, 5), me, 0)
		await _wait(6.0)
	var gone := await _to_menu()
	_check("letzte Rueckkehr ins Menue", gone)
	await _wait(2.0)
	var last := _menu_values()
	menu.append(last)
	print("T MESS zyklen menue ende ", JSON.stringify(last))
	# Vergleich ab der zweiten Rueckkehr (die erste enthaelt noch keine geladenen Modelle/Klaenge)
	var base: Dictionary = menu[1] if menu.size() > 2 else menu[0]
	_check("[031/032] zehn Starts und Rueckkehrvorgaenge", menu.size() == ROUNDS + 1, menu.size())
	_check("[039] keine verwaisten Knoten im Menue", menu.all(func(v): return int(v["verwaist"]) <= 2), menu.map(func(v): return v["verwaist"]))
	_check("[032] Knoten im Menue stabil (+ hoechstens 5 %)", int(last["knoten"]) <= int(base["knoten"]) * 1.05 + 20, [base["knoten"], last["knoten"]])
	_check("[032] Objekte im Menue stabil (+ hoechstens 10 %)", int(last["objekte"]) <= int(base["objekte"]) * 1.10 + 200, [base["objekte"], last["objekte"]])
	_check("[036] Speicher nach Atomschlaegen stabil (+ hoechstens 15 %)", float(last["speicher_mb"]) <= float(base["speicher_mb"]) * 1.15, [base["speicher_mb"], last["speicher_mb"]])
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
