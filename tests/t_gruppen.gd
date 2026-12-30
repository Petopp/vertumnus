extends Node
# Prueft die Gruppenleiste am linken Rand (Strg/Opt/Cmd+Zahl, Taste 0, Klick, Flughaefen gemeinsam).

var main: Node
var world: Node
var bad := 0


func _ready() -> void:
	if get_tree().root.has_meta("gruppen"):
		queue_free()
		return
	get_tree().root.set_meta("gruppen", true)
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


func _key(code: int, ctrl: bool = false, alt: bool = false) -> void:
	var press := InputEventKey.new()
	press.keycode = code
	press.pressed = true
	press.ctrl_pressed = ctrl
	press.alt_pressed = alt
	world._unhandled_input(press)


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	for pid in world.players.keys():
		world.players[pid]["ai"] = false
	var me: int = world.local_id
	var units: Array = []
	for id in world.entities:
		var e: Dictionary = world.entities[id]
		if e.get("kind") == "unit" and int(e.get("owner", -1)) == me:
			units.append(int(id))
	_check("eigene Einheiten da", units.size() >= 2, str(units.size()))
	var labels := func() -> Array:
		world._update_group_bar()
		return world.group_bar.get_children().map(func(button): return button.text)
	for id in units:
		if world._is_military(world.entities[id]):
			world.entities.erase(id)
	units = units.filter(func(id): return world.entities.has(id))
	_check("Ohne Militaer und Gruppen ist die Leiste leer", labels.call().is_empty(), str(labels.call()))
	# Neue Soldaten stehen von selbst in Gruppe 0, Buerger und Geologe nicht
	var home: Vector3 = world.entities[units[0]]["pos"]
	var army: Array = []
	for i in 4:
		army.append(world._create_unit("club_man", me, home + Vector3(2 + i, 0, 3)))
	world._create_unit("geologist", me, home + Vector3(0, 0, 5))
	world._create_unit("club_man", me + 1, home + Vector3(0, 0, 7))
	_check("Vier freie Soldaten in Gruppe 0", labels.call() == ["0  x4"], str(labels.call()))
	world.selected.assign([army[0]])
	_key(KEY_9, true)
	world.selected.assign([army[1], units[0]])
	_key(KEY_1, false, true)
	_check("Reihenfolge 1, 9, 0; nur belegte Gruppen", labels.call() == ["1  x2", "9  x1", "0  x2"], str(labels.call()))
	_check("Jeder Knopf hat ein Symbol", world.group_bar.get_children().all(func(button): return button.icon != null))
	world.selected.clear()
	world.group_bar.get_child(0).pressed.emit()
	_check("Klick waehlt Gruppe 1", world.selected.size() == 2, str(world.selected))
	_key(KEY_0)
	_check("Taste 0 waehlt die Freien", world.selected.size() == 2 and army[2] in world.selected and army[3] in world.selected, str(world.selected))
	world.selected.clear()
	world.group_bar.get_child(2).pressed.emit()
	_check("Klick auf 0 waehlt die Freien", world.selected.size() == 2, str(world.selected))
	# Strg+0 nimmt aus der Gruppe
	world.selected.assign([army[1]])
	_key(KEY_0, true)
	_check("Strg+0: zurueck in Gruppe 0", labels.call() == ["1  x1", "9  x1", "0  x3"], str(labels.call()))
	# Alter Spielstand mit fest belegter Gruppe 0
	world.control_groups[10] = [army[0], units[0]]
	_check("Alte feste Gruppe 0 zaehlt nicht", labels.call() == ["1  x1", "9  x1", "0  x3"], str(labels.call()))
	# Leere Gruppen verschwinden, auch die 0
	world.entities.erase(army[0])
	_check("Gruppe 9 ist gefallen und verschwindet", labels.call() == ["1  x1", "0  x3"], str(labels.call()))
	world.selected.assign([army[1], army[2], army[3]])
	_key(KEY_2, true)
	_check("Alle zugewiesen: die 0 verschwindet", labels.call() == ["1  x1", "2  x3"], str(labels.call()))
	world.selected.assign([army[1]])
	_key(KEY_0)
	_check("Taste 0 ohne Freie aendert nichts", world.selected == [army[1]], str(world.selected))
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
