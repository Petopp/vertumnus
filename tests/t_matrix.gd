extends Node
# Gefechtsmatrix: jede kaempfende Einheit gegen Einheiten aller Epochen, gleich teure Truppen, echte Kaempfe im Spiel.
# python3 tests/run.py matrix         startet mehrere Prozesse nebeneinander und wertet aus (matrix_auswerten.py).
# MATRIX_TEIL=0/4 Anteil dieses Prozesses, MATRIX_PAARE="a:b a:c" nur diese Paare (beide Seiten getauscht), dazu MATRIX_SPUR=1: Verlauf.

const GAP := 22.0
const LIMIT := 75.0
const LOOSE := ["scout_drone", "jammer"]
var world: Node
var me := 1
var foe := 2
var land := Vector3.ZERO
var sea := Vector3.ZERO
var real := 0


func _ready() -> void:
	world = get_parent()
	_run.call_deferred()


func _step() -> float:
	# So schnell wie der Rechner kann, aber mit kleinen Zeitschritten, damit das Gefecht genau bleibt
	await get_tree().process_frame
	var now := Time.get_ticks_usec()
	var took := maxf(0.0005, (now - real) / 1.0e6)
	real = now
	Engine.time_scale = clampf(0.07 / took, 1.0, 60.0)
	return get_process_delta_time()


func _price(type_id: String) -> float:
	var sum := 0.0
	for part in GameData.units[type_id]["cost"].values():
		sum += float(part)
	return sum


func _role(type_id: String) -> String:
	return String(GameData.units[type_id]["role"])


func _reach(shooter: String, target: String) -> bool:
	"""Kann diese Einheit das Ziel ueberhaupt treffen? Fragt die echte Regel."""
	return world.combat_sys._can_attack_target({"type": shooter, "attack": GameData.units[shooter]["attack"], "owner": me, "role": _role(shooter), "id": -1},
		{"type": target, "owner": foe, "role": _role(target), "hp": 1, "id": -2, "pos": Vector3.ZERO})


func _pairs() -> Array:
	var types: Array = []
	for type_id in GameData.units:
		var def: Dictionary = GameData.units[type_id]
		if float(def["attack"]) > 0.0 and def["weapon"] != "AB" and def["role"] != "citizen" and type_id not in LOOSE:
			types.append(type_id)
	types.sort()
	var list: Array = []
	if OS.has_environment("MATRIX_PAARE"):
		for pair in OS.get_environment("MATRIX_PAARE").split(" ", false):
			var two := pair.split(":")
			list.append([two[0], two[1], false])
			list.append([two[0], two[1], true])
		return list
	for i in types.size():
		for j in range(i + 1, types.size()):
			var a: String = types[i]
			var b: String = types[j]
			# Schiffe nur gegen Schiffe und Luft; Land gegen Land und Luft
			if "naval" in [_role(a), _role(b)] and _role(a) != _role(b) and "air" not in [_role(a), _role(b)]:
				continue
			if not _reach(a, b) and not _reach(b, a):
				continue
			# Dieselbe Gattung in benachbarten Epochen vollstaendig, andere Gattungen und weit auseinander liegende als feste Stichprobe
			var gap := absi(int(GameData.units[a]["epoch"]) - int(GameData.units[b]["epoch"]))
			var tag := absi((a + b).hash())
			var every := 3 if gap <= 1 else 9
			if not (_reach(a, b) and _reach(b, a)):
				every = 40  # der eine kann sich nicht wehren: nur Stichproben, ob der andere trifft
			if tag % every == 0 or (every == 3 and _role(a) == _role(b)):
				list.append([a, b, tag % 2 == 1])
	return list


func _squad(type_id: String, count: int, owner: int, middle: Vector3, side: float) -> Array:
	var ids: Array = []
	var big := _role(type_id) == "naval"
	var wide := 5.0 if big else 1.8
	var row := 4 if big else 6
	for i in count:
		var spot := middle + Vector3(((i % row) - (mini(count, row) - 1) * 0.5) * wide, 0.0, side * (GAP * 0.5 + (i / row) * wide))
		ids.append(world._create_unit(type_id, owner, spot))
	return ids


func _alive(ids: Array) -> float:
	var share := 0.0
	for id in ids:
		if world.entities.has(id):
			share += float(world.entities[id]["hp"]) / float(world.entities[id]["max_hp"])
	return share / ids.size()


func _clear() -> void:
	world.pending_hits.clear()
	for id in world.entities.keys():
		if String(world.entities[id]["kind"]) == "unit":
			if world.entity_visuals.has(id):
				world.entity_visuals[id]["root"].queue_free()
				world.entity_visuals.erase(id)
			world.entities.erase(id)


func _find_place(wet: bool) -> Vector3:
	"""Freie, ebene Flaeche (oder offenes Wasser), weit weg von Gebaeuden."""
	var best := Vector3.INF
	var least := 1.0e9
	for x in range(-162, 163, 6):
		for z in range(-162, 163, 6):
			var spot := Vector3(x, 0, z)
			var low := 1.0e9
			var high := -1.0e9
			for dx in range(-12, 13, 4):
				for dz in range(-20, 21, 4):
					var h: float = world._terrain_height(x + dx, z + dz)
					low = minf(low, h)
					high = maxf(high, h)
			if wet and high > world.SEA_LEVEL - 0.4 or not wet and low < world.SEA_LEVEL + 0.3:
				continue
			var near := 1.0e9
			for entity in world.entities.values():
				if String(entity["kind"]) == "building":
					near = minf(near, Vector2(entity["pos"].x - x, entity["pos"].z - z).length())
			if near < 45.0:
				continue
			if high - low < least:
				least = high - low
				best = spot
	return best


func _fight(a: String, b: String, swap: bool) -> void:
	_clear()
	var wet := "naval" in [_role(a), _role(b)]
	var middle := sea if wet else land
	var budget := maxf(900.0, 3.0 * maxf(_price(a), _price(b)))
	var side := -1.0 if swap else 1.0
	var na := clampi(int(round(budget / _price(a))), 1, 14)
	var nb := clampi(int(round(budget / _price(b))), 1, 14)
	var first := _squad(a, na, me, middle, side)
	var second := _squad(b, nb, foe, middle, -side)
	world._apply_attack_move(me, first, middle - Vector3(0, 0, side * 6.0))
	world._apply_attack_move(foe, second, middle + Vector3(0, 0, side * 6.0))
	var clock := 0.0
	var last := 2.0
	var calm := 0.0
	while clock < LIMIT and calm < 25.0 and _alive(first) > 0.0 and _alive(second) > 0.0:
		var step := await _step()
		clock += step
		if OS.has_environment("MATRIX_SPUR") and int(clock / 4.0) != int((clock - step) / 4.0):
			for id in first + second:
				if world.entities.has(id):
					var e: Dictionary = world.entities[id]
					var goal: Dictionary = world.entities.get(int(e["target_id"]), {})
					print("S %.0f %s %d hp %d %s pos %.1f %.1f Ziel %d Abstand %.1f Kontakt %.1f Weg %d" % [clock, e["type"], id, e["hp"], e["state"], e["pos"].x, e["pos"].z, int(e["target_id"]), e["pos"].distance_to(goal["pos"]) if not goal.is_empty() else -1.0, world.move_sys._body_radius(e) + (world.move_sys._body_radius(goal) if not goal.is_empty() else 0.0), e.get("path", []).size()])
		calm += step
		var total := _alive(first) + _alive(second)
		if total < last:
			last = total
			calm = 0.0
	print("M %s %s %d %d %.3f %.3f %.0f" % [a, b, na, nb, _alive(first), _alive(second), clock])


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
		if String(world.entities[id]["kind"]) == "building":
			world.entities[id]["attack"] = 0
	var ships: bool = OS.get_environment("MATRIX_KARTE") == "small_islands"
	land = _find_place(false) if not ships else Vector3.ZERO
	sea = _find_place(true) if ships else Vector3.ZERO
	if not (land.is_finite() and sea.is_finite()):
		print("T FEHLER kein freier Kampfplatz")
		QuitGuard.shutdown()
		return
	print("T Kampfplatz Land ", land, " Wasser ", sea)
	var part := OS.get_environment("MATRIX_TEIL").split("/") if OS.has_environment("MATRIX_TEIL") else PackedStringArray(["0", "1"])
	var list := _pairs().filter(func(pair): return ("naval" in [_role(pair[0]), _role(pair[1])]) == ships)
	var start := Time.get_ticks_msec()
	var done := 0
	var most := int(OS.get_environment("MATRIX_HOECHSTENS")) if OS.has_environment("MATRIX_HOECHSTENS") else 1000000
	for i in list.size():
		if i % int(part[1]) == int(part[0]) and done < most:
			await _fight(list[i][0], list[i][1], list[i][2])
			done += 1
	print("T Gefechte ", done, " von ", list.size(), " in s: ", (Time.get_ticks_msec() - start) / 1000)
	QuitGuard.shutdown()
