extends Node
# Probekaempfe zu tools/kampfwerte.py: gleich teure Truppen treten an, der erwartete Sieger muss gewinnen.
# python3 tests/run.py kampf          KAMPF_ZEIGEN=1 zeigt nur die Ergebnisse, ohne sie zu bewerten; KAMPF_NUR=marine nur diese Einheit.

const BUDGET := 900.0
# [Sieger, Verlierer, Begruendung]
const DUELS := [
	["phalanx", "bronze_cavalry", "Speere halten Reiter auf"],
	["pike_man", "knight", "Piken halten Ritter auf"],
	["short_sword", "phalanx", "Schwert schlaegt Speer"],
	["knight", "long_bow", "Ritter holen Bogenschuetzen ein"],
	["musketeer", "long_sword", "Musketen loesen Schwerter ab"],
	["marine", "musketeer", "Gewehre schlagen Musketen"],
	["marine", "imperial_cuirassier", "Gewehre beenden die Reiterei"],
	["machine_gun", "doughboy", "Maschinengewehr gegen Gruppen"],
	["panzer", "marine", "Panzer gegen Schuetzen ohne Panzerabwehr"],
	["bazooka", "panzer", "Panzerabwehr gegen Panzer"],
	["57mm_at_gun", "a7v", "Pak gegen Panzer"],
	["panzer", "sherman", "panzerbrechend gegen Sprenggranaten"],
	["leopard", "panzer", "neuer Panzer gegen alten"],
	["guardian", "marine", "Laser gegen Gewehre"],
	["heavy_laser_tank", "leopard", "Laserpanzer gegen alten Panzer"],
	["barbarian", "catapult", "Nahkaempfer erreichen grosse Koerper"],
	["war_elephant", "ram", "Elefant erreicht Rammbock"],
]
var world: Node
var bad := 0
var me := 1
var foe := 2


func _ready() -> void:
	world = get_parent()
	_run.call_deferred()


func _check(label: String, ok: bool, extra: Variant = "") -> void:
	if OS.has_environment("KAMPF_ZEIGEN"):
		print("T zeigen ", label, " ", str(extra))
		return
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", str(extra))


func _seconds(seconds: float) -> void:
	var done := 0.0
	while done < seconds:
		await get_tree().process_frame
		done += get_process_delta_time()


func _price(type_id: String) -> float:
	var sum := 0.0
	for part in GameData.units[type_id]["cost"].values():
		sum += float(part)
	return sum


func _squad(type_id: String, owner: int, at: Vector3) -> Array:
	var count := clampi(int(round(BUDGET / _price(type_id))), 2, 18)
	var ids: Array = []
	for i in count:
		var spot := at + Vector3((i % 6) * 1.6 - 4.0, 0.0, signf(at.z - _middle().z) * (i / 6) * 1.6)
		ids.append(world._create_unit(type_id, owner, spot))
	return ids


func _middle() -> Vector3:
	return world._player_spawn(0) * 0.8


func _alive(ids: Array) -> float:
	var share := 0.0
	for id in ids:
		if world.entities.has(id):
			share += float(world.entities[id]["hp"]) / float(world.entities[id]["max_hp"])
	return share / ids.size()


func _clear() -> void:
	for id in world.entities.keys():
		if String(world.entities[id]["kind"]) == "unit":
			if world.entity_visuals.has(id):
				world.entity_visuals[id]["root"].queue_free()
				world.entity_visuals.erase(id)
			world.entities.erase(id)


func _run() -> void:
	while not world.setup_done:
		await get_tree().process_frame
	me = world.local_id
	for pid in world.players.keys():
		world.players[pid]["ai"] = false
		world.players[pid]["civ"] = "keins"
		if int(pid) != me:
			foe = int(pid)
	for id in world.entities.keys():
		if String(world.entities[id]["kind"]) == "building" and world.entities[id]["pos"].distance_to(_middle()) < 45.0:
			world.entities[id]["attack"] = 0
	await _seconds(1.0)
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 16
	for duel in DUELS:
		if OS.has_environment("KAMPF_NUR") and not duel.has(OS.get_environment("KAMPF_NUR")):
			continue
		# Zweimal mit getauschten Seiten, damit Gelaende und Reihenfolge nicht entscheiden
		var total := 0.0
		var parts: Array = []
		for side in [1.0, -1.0]:
			_clear()
			var a := _squad(duel[0], me, _middle() + Vector3(0, 0, 9.0 * side))
			var b := _squad(duel[1], foe, _middle() - Vector3(0, 0, 9.0 * side))
			world._apply_attack_move(me, a, _middle() - Vector3(0, 0, 9.0 * side))
			world._apply_attack_move(foe, b, _middle() + Vector3(0, 0, 9.0 * side))
			var clock := 0.0
			while clock < 60.0 and _alive(a) > 0.0 and _alive(b) > 0.0:
				await _seconds(1.0)
				clock += 1.0
			total += _alive(a) - _alive(b)
			parts.append("%d gegen %d: uebrig %.0f %% zu %.0f %% nach %.0f s" % [a.size(), b.size(), _alive(a) * 100.0, _alive(b) * 100.0, clock])
		_check("%s: %s schlaegt %s" % [duel[2], duel[0], duel[1]], total > 0.0, parts)
	# Belagerung: Schaden an einer Kaserne in 25 Sekunden bei gleichen Kosten
	var harm := {}
	for type_id in ["ram", "wall_breaker", "short_sword", "simple_bowman", "catapult"]:
		_clear()
		var goal: int = world._create_building("barracks", foe, _middle(), true)
		var full := int(world.entities[goal]["hp"])
		world._apply_attack(me, _squad(type_id, me, _middle() + Vector3(0, 0, 12)), goal)
		await _seconds(25.0)
		harm[type_id] = full - (int(world.entities[goal]["hp"]) if world.entities.has(goal) else 0)
		if harm[type_id] <= 0:
			# Einmal am 28.12.2026 beim Rammbock gesehen, Ursache offen: Zustand fuer die Suche festhalten
			print("T SPUR ohne Schaden: ", type_id, " pausiert ", world.paused, " Ziel ", world.entities.get(goal))
			for id in world.entities:
				if String(world.entities[id]["kind"]) == "unit":
					print("T SPUR ", world.entities[id])
		if world.entities.has(goal):
			world._remove_building_quietly(goal)
	_check("Rammbock, Mauerbrecher und Katapult brechen Mauern, Bogen nicht", harm["wall_breaker"] > harm["short_sword"] and harm["ram"] > harm["short_sword"] and harm["catapult"] > harm["short_sword"] and harm["simple_bowman"] < harm["short_sword"], harm)
	# Hinweise nennen die Zahlen, die das Spiel wirklich benutzt
	var wrong := []
	for type_id in world.TRANSPORTS:
		if not String(GameData.units[type_id]["special"]).contains("up to %d units" % world.TRANSPORTS[type_id]):
			wrong.append(type_id)
	for type_id in world.CARRIERS:
		if not String(GameData.units[type_id]["special"]).contains("up to %d fighters" % world.CARRIER_SLOTS):
			wrong.append(type_id)
	var u: Dictionary = GameData.units
	_check("Transportzahlen im Hinweis stimmen", wrong.is_empty(), wrong)
	_check("Reiter schneller als Fussvolk, Elefant langsamer", float(u["horseman"]["speed"]) > float(u["mace_man"]["speed"]) and float(u["war_elephant"]["speed"]) < float(u["short_sword"]["speed"]))
	_check("Nur Atombomber zuenden Atombomben", u.keys().filter(func(t): return world.effect_sys._is_nuclear_attacker({"type": t, "kind": "unit"})) == u.keys().filter(func(t): return String(u[t]["weapon"]) == "AB"))
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
