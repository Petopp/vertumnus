extends Node
# Phase 2, Gastgeber-Autoritaet (Abschnitt 5.1): Befehle wirken nur fuer den berechtigten Spieler,
# doppelt eintreffende Befehle buchen nicht doppelt ab. Laeuft ohne Fenster in einer Einzelpartie:
# Spieler 2 versucht ueber dieselben Funktionen, die der Gastgeber fuer Netzbefehle aufruft, Dinge von Spieler 1.
# python3 tests/run.py phase2

var world: Node
var bad := 0
var started := false
var me := 1
const OTHER := 2


func _ready() -> void:
	world = get_parent()


func _process(_delta: float) -> void:
	if started or not world.setup_done:
		return
	started = true
	_run()


func _check(label: String, ok: bool, extra: Variant = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", str(extra))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _first(pid: int, test: Callable) -> int:
	for id in world.entities:
		var e: Dictionary = world.entities[id]
		if int(e.get("owner", -1)) == pid and test.call(e):
			return int(id)
	return 0


func _stock(pid: int) -> Array:
	var p: Dictionary = world.players[pid]
	return [int(p.get("food", 0)), int(p.get("wood", 0)), int(p.get("gold", 0)), int(p.get("stone", 0)), int(p.get("iron", 0))]


func _run() -> void:
	await _wait(1.0)
	me = world.local_id
	for pid in world.players:
		world.players[pid]["ai"] = false
		for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
			world.players[pid][key] = 20000
	var center: int = _first(me, func(e): return String(e.get("type", "")) in ["settlement", "town_center", "capitol"])
	var citizen: int = _first(me, func(e): return String(e.get("type", "")) == "citizen")
	var spot: Vector3 = world.entities[citizen]["pos"]
	var before_pos: Vector3 = spot
	var other_stock := _stock(OTHER)
	var my_stock := _stock(me)

	# Fremde Befehle (Spieler 2 auf Einheiten/Gebaeude von Spieler 1)
	world._apply_move(OTHER, [citizen], spot + Vector3(20, 0, 20), false)
	world._apply_attack_move(OTHER, [citizen], spot + Vector3(20, 0, 20))
	world._apply_patrol(OTHER, [citizen], spot + Vector3(20, 0, 20))
	world._apply_stop(OTHER, [citizen])
	world._apply_hold(OTHER, [citizen])
	await _wait(1.5)
	_check("[5.1] Fremder Bewegungs-/Angriffs-/Patrouillenbefehl wirkungslos",
		(world.entities[citizen]["pos"] as Vector3).distance_to(before_pos) < 0.5 and String(world.entities[citizen].get("state", "idle")) in ["idle", "gather"],
		[world.entities[citizen].get("state"), (world.entities[citizen]["pos"] as Vector3).distance_to(before_pos)])
	var queue_before: int = (world.entities[center].get("queue", []) as Array).size()
	world._train(OTHER, center, "citizen")
	_check("[5.1] Fremde Produktion im fremden Gebaeude abgelehnt", (world.entities[center].get("queue", []) as Array).size() == queue_before)
	world._advance_epoch(OTHER, center)
	_check("[5.1] Fremder Zeitalterwechsel abgelehnt", not (world.entities[center].get("queue", []) as Array).has("epoch"))
	world._destroy_own(OTHER, center)
	await _wait(0.5)
	_check("[5.1] Fremdes Gebaeude kann nicht abgerissen werden", world.entities.has(center))
	world._set_rally(OTHER, center, spot + Vector3(30, 0, 0), 0)
	_check("[5.1] Fremder Sammelpunkt abgelehnt", not bool(world.entities[center].get("rally_set", false)) or (world.entities[center].get("rally", Vector3.ZERO) as Vector3).distance_to(spot + Vector3(30, 0, 0)) > 1.0)
	_check("[5.1] Keine Rohstoffe bei abgelehnten fremden Befehlen verbraucht", _stock(OTHER) == other_stock and _stock(me) == my_stock, [_stock(OTHER), other_stock])

	# Eigene Befehle wirken
	world._apply_move(me, [citizen], spot + Vector3(12, 0, 0), false)
	await _wait(1.5)
	_check("[5.1] Eigener Bewegungsbefehl wirkt", (world.entities[citizen]["pos"] as Vector3).distance_to(before_pos) > 0.5)

	# Doppelt eintreffende Befehle
	var tech_id := ""
	var def: Dictionary = GameData.buildings.get(String(world.entities[center]["type"]), {})
	for id in GameData.techs:
		var tech: Dictionary = GameData.techs[id]
		if def.get("research", []).has(String(tech.get("category", ""))) and int(tech.get("epoch", 1)) <= int(world.players[me].get("epoch", 1)) and (tech.get("requires", []) as Array).is_empty():
			tech_id = String(id)
			break
	if tech_id != "":
		var s0 := _stock(me)
		var first: bool = world._research(me, center, tech_id)
		var s1 := _stock(me)
		var second: bool = world._research(me, center, tech_id)
		_check("[5.1] Doppelter Forschungsauftrag: nur einmal angenommen und bezahlt", first and not second and _stock(me) == s1 and s1 != s0, [tech_id, first, second])
	else:
		_check("[5.1] Forschung zum Pruefen vorhanden", false, def.get("research", []))
	# Zeitalter: zweites Gebaeude bauen, dann zweimal anfordern
	world._create_building("house", me, world.entities[center]["pos"] + Vector3(14, 0, 0), true)
	var e0 := _stock(me)
	var a: bool = world._advance_epoch(me, center)
	var e1 := _stock(me)
	var b: bool = world._advance_epoch(me, center)
	_check("[5.1] Doppelter Zeitalterauftrag: nur einmal angenommen und bezahlt", a and not b and _stock(me) == e1 and e1 != e0, [a, b])
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
