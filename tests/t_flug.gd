extends Node
# Phase 2 (Tests 031-045, F01-F08): Flugbewegungen, Luftkaempfe und Bombenangriffe im sichtbaren Fenster.
# python3 tests/run.py flug
#
# Fuer jedes Flugzeug wird pro Bild die Spiel-Position, Richtung, Geschwindigkeit, Flugzustand und die
# gezeichnete Lage (Modell im Fenster) aufgezeichnet. Ausgewertet werden:
#  - Wenden: groesste Drehrate (Grad/s) und schlagartige Kehren (> 120 Grad in 0,25 s)
#  - Rutschen: Winkel zwischen Flugrichtung (aus der Bewegung) und Nase des Modells
#  - Rueckwaertsflug bei Starrfluegler, Hoehenspruenge des Modells, Zickzack (Vorzeichenwechsel der Drehung)
#  - Kreisen ohne Wirkung: Zeit mit Ziel, aber ohne Treffer
# Dazu Bildfolgen (alle 0,25 s) der wichtigsten Ablaeufe nach tests/_work/ergebnisse/flug/.

const ENEMY := 2

var main: Node
var world: Node
var bad := 0
var made: Array = []
var spot := Vector3.ZERO
var tracks := {}        # id -> Array von Proben
var watching := false
var shot_dir := ""
var shot_every := 0.25
var shot_clock := 0.0
var shot_name := ""
var shot_index := 0
var focus_ids: Array = []
var hits_seen := {}     # id -> Anzahl Treffer am Ziel
var frame_times: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	if get_tree().root.has_meta("flug"):
		queue_free()
		return
	get_tree().root.set_meta("flug", true)
	shot_dir = ProjectSettings.globalize_path("res://").path_join("../ergebnisse/flug")
	DirAccess.make_dir_recursive_absolute(shot_dir)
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


func _unit(type_id: String, owner: int, offset: Vector3) -> int:
	var pos := spot + offset
	pos.y = world._terrain_height(pos.x, pos.z)
	var id: int = world._create_unit(type_id, owner, pos)
	made.append(id)
	return id


func _building(type_id: String, owner: int, offset: Vector3) -> int:
	var pos := spot + offset
	pos.y = world._terrain_height(pos.x, pos.z)
	var id: int = world._create_building(type_id, owner, pos, true)
	made.append(id)
	return id


func _plane(type_id: String, owner: int, offset: Vector3, airport: int) -> int:
	var id := _unit(type_id, owner, offset)
	world._park_plane(world.entities[id], airport)
	return id


func _clear() -> void:
	var gone: Array = []
	for id in made:
		if world.entities.has(id):
			world.entities[id]["hp"] = 0
			gone.append(id)
	world._collect_dead(gone, false)
	made.clear()
	tracks.clear()
	hits_seen.clear()
	await _wait(2.5)


# ---------------------------------------------------------------- Aufzeichnung

func _process(delta: float) -> void:
	if world == null or not is_instance_valid(world):
		return
	if watching:
		frame_times.append(delta)
		for id in world.entities:
			var e: Dictionary = world.entities[id]
			if not world._is_plane(e) and String(e.get("role", "")) != "air":
				continue
			if not tracks.has(id):
				tracks[id] = []
			var visual: Dictionary = world.entity_visuals.get(int(id), {})
			var root: Node3D = visual.get("root")
			var model_pos := Vector3.ZERO
			var model_yaw := 0.0
			if root != null and is_instance_valid(root):
				model_pos = root.global_position
				model_yaw = root.global_rotation.y
			tracks[id].append({
				"t": Time.get_ticks_msec() / 1000.0, "pos": e["pos"], "heading": float(e.get("heading", 0.0)),
				"speed": float(e.get("speed_now", 0.0)), "state": String(e.get("air_state", "")), "target": int(e.get("target_id", 0)),
				"model": model_pos, "yaw": model_yaw, "type": String(e.get("type", "")), "hp": int(e.get("hp", 0)),
			})
	if shot_name != "":
		shot_clock += delta
		if shot_clock >= shot_every:
			shot_clock = 0.0
			_follow()
			var image := get_viewport().get_texture().get_image()
			image.save_png(shot_dir.path_join("%s_%03d.png" % [shot_name, shot_index]))
			shot_index += 1


func _follow() -> void:
	"""Kamera auf die beobachteten Flugzeuge halten."""
	var sum := Vector3.ZERO
	var count := 0
	for id in focus_ids:
		if world.entities.has(id):
			sum += world.entities[id]["pos"]
			count += 1
	if count > 0:
		world.camera_rig.position = sum / count


func _film(name: String, ids: Array) -> void:
	shot_name = name
	shot_index = 0
	shot_clock = 0.0
	focus_ids = ids


func _cut() -> void:
	shot_name = ""


func _angle_diff(a: float, b: float) -> float:
	return absf(wrapf(a - b, -PI, PI))


func _analyse(label: String, ids: Array) -> Dictionary:
	"""Bewegungsdaten der Flugzeuge auswerten (nur Fluege, keine Starts/Landungen am Boden)."""
	var worst_rate := 0.0
	var flips := 0
	var max_slip := 0.0
	var slip_frames := 0
	var backwards := 0
	var jumps := 0
	var zigzag := 0
	var flying_frames := 0
	for id in ids:
		var samples: Array = tracks.get(id, [])
		var last_sign := 0
		var sign_changes := 0
		for k in range(1, samples.size()):
			var a: Dictionary = samples[k - 1]
			var b: Dictionary = samples[k]
			var dt: float = maxf(0.001, float(b["t"]) - float(a["t"]))
			if String(b["state"]) not in ["fly", "attack", "return", "patrol", "escort"]:
				continue
			flying_frames += 1
			var turn := wrapf(float(b["heading"]) - float(a["heading"]), -PI, PI)
			worst_rate = maxf(worst_rate, rad_to_deg(absf(turn)) / dt)
			var sign := 1 if turn > 0.002 else (-1 if turn < -0.002 else 0)
			if sign != 0 and last_sign != 0 and sign != last_sign:
				sign_changes += 1
			if sign != 0:
				last_sign = sign
			# Kehre: mehr als 120 Grad innerhalb von 0,25 s
			var back := k
			while back > 0 and float(b["t"]) - float(samples[back - 1]["t"]) <= 0.25:
				back -= 1
			if _angle_diff(float(b["heading"]), float(samples[back]["heading"])) > deg_to_rad(120.0):
				flips += 1
			var move: Vector3 = Vector3(b["model"]) - Vector3(a["model"])
			move.y = 0.0
			if move.length() / dt > 3.0:
				# Modellnase gegen tatsaechliche Bewegung (Spiel: heading 0 = +z? -> Winkel ueber atan2 vergleichen)
				var travel := atan2(move.x, move.z)
				var slip := rad_to_deg(minf(_angle_diff(travel, float(b["yaw"])), _angle_diff(travel, float(b["yaw"]) + PI)))
				max_slip = maxf(max_slip, slip)
				if slip > 30.0:
					slip_frames += 1
				var forward := Vector3(sin(float(b["heading"])), 0.0, cos(float(b["heading"])))
				var sim_move: Vector3 = Vector3(b["pos"]) - Vector3(a["pos"])
				sim_move.y = 0.0
				if sim_move.length() > 0.05 and forward.dot(sim_move.normalized()) < -0.3 and String(b["type"]).find("helicopter") < 0:
					backwards += 1
			if absf(Vector3(b["model"]).y - Vector3(a["model"]).y) / dt > 25.0:
				jumps += 1
		zigzag = maxi(zigzag, sign_changes)
	var result := {"Flugbilder": flying_frames, "max_Drehrate_Grad_s": snappedf(worst_rate, 0.1), "Kehren": flips,
		"max_Rutschwinkel": snappedf(max_slip, 0.1), "Rutschbilder": slip_frames, "Rueckwaerts": backwards,
		"Hoehenspruenge": jumps, "Richtungswechsel_max": zigzag}
	print("T FLUG ", label, " ", result)
	return result


# ---------------------------------------------------------------- Ablauf

func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	var me: int = world.local_id
	for pid in world.players.keys():
		world.players[pid]["ai"] = false
		world.players[pid]["epoch"] = 12
		for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
			world.players[pid][key] = 90000
	world.fog_enabled = false
	spot = world._player_center(me).lerp(world._player_center(ENEMY), 0.5)
	spot.y = world._terrain_height(spot.x, spot.z)
	world.camera_rig.position = spot
	await _wait(2.0)
	await _dogfight("F01_1gegen1", 1)
	await _dogfight("F02_2gegen2", 2)
	await _dogfight("F03_4gegen4", 4)
	await _interception()
	await _bombing("041_Bomber_Gebaeude", "building")
	await _bombing("042_Bomber_Infanterie", "infantry")
	await _bombing("043_Bomber_Panzer_fahrend", "tank")
	await _bombing("044_mehrere_Bomber", "many")
	await _flak()
	await _landing()
	var fps := 0.0
	if not frame_times.is_empty():
		var total := 0.0
		for v in frame_times:
			total += v
		fps = frame_times.size() / total
	print("T LEISTUNG Flugtest mittlere Bildrate ", snappedf(fps, 0.1))
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()


func _bases(offset_x: float) -> Array:
	var mine := _building("airport", world.local_id, Vector3(-offset_x, 0, -40))
	var theirs := _building("airport", ENEMY, Vector3(offset_x, 0, 40))
	return [mine, theirs]


func _dogfight(label: String, size: int) -> void:
	var fields := _bases(70.0)
	var mine := []
	var theirs := []
	for k in size:
		mine.append(_plane("f_15", world.local_id, Vector3(-70, 0, -40), fields[0]))
		theirs.append(_plane("f_15", ENEMY, Vector3(70, 0, 40), fields[1]))
	tracks.clear()
	watching = true
	# Beide Seiten treffen sich ueber der Mitte: zuerst Patrouillenflug dorthin, dann Angriff
	world._apply_move(world.local_id, mine, spot, false)
	world._apply_move(ENEMY, theirs, spot, false)
	await _wait(6.0)
	_film(label, mine + theirs)
	world._apply_attack(world.local_id, mine, int(theirs[0]))
	world._apply_attack(ENEMY, theirs, int(mine[0]))
	var start := Time.get_ticks_msec()
	var over := false
	while Time.get_ticks_msec() - start < 45000:
		await _wait(0.5)
		var alive_mine := mine.filter(func(i): return world.entities.has(i))
		var alive_theirs := theirs.filter(func(i): return world.entities.has(i))
		if alive_mine.is_empty() or alive_theirs.is_empty():
			over = true
			break
		if Time.get_ticks_msec() - start > 12000:
			_cut()
	_cut()
	var took := (Time.get_ticks_msec() - start) / 1000.0
	var lost_mine := mine.filter(func(i): return not world.entities.has(i)).size()
	var lost_theirs := theirs.filter(func(i): return not world.entities.has(i)).size()
	_check("[%s] Luftkampf mit Ergebnis (kein endloses Kreisen), Dauer %.1f s" % [label, took], over or lost_mine + lost_theirs > 0, [lost_mine, lost_theirs])
	var motion := _analyse(label, mine + theirs)
	_check("[%s] keine schlagartigen Kehren" % label, int(motion["Kehren"]) == 0, motion["Kehren"])
	_check("[%s] kein Rueckwaertsflug" % label, int(motion["Rueckwaerts"]) == 0, motion["Rueckwaerts"])
	_check("[%s] keine Hoehenspruenge des Modells" % label, int(motion["Hoehenspruenge"]) == 0, motion["Hoehenspruenge"])
	_check("[%s] Nase zeigt in Flugrichtung (Rutschen < 5 %% der Flugbilder)" % label,
		int(motion["Rutschbilder"]) <= int(motion["Flugbilder"]) * 0.05 + 2, [motion["Rutschbilder"], motion["Flugbilder"]])
	watching = false
	await _clear()


func _interception() -> void:
	var label := "F04_Jaeger_gegen_Bomber"
	var fields := _bases(70.0)
	var hunter := _plane("f_15", world.local_id, Vector3(-70, 0, -40), fields[0])
	var bomber := _plane("b_17", ENEMY, Vector3(70, 0, 40), fields[1])
	var target := _building("house", world.local_id, Vector3(-30, 0, -10))
	tracks.clear()
	watching = true
	world._apply_attack(ENEMY, [bomber], target)
	await _wait(4.0)
	_film(label, [hunter, bomber])
	world._apply_attack(world.local_id, [hunter], bomber)
	var ok := false
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 60000:
		await _wait(0.5)
		if not world.entities.has(bomber):
			ok = true
			break
		if Time.get_ticks_msec() - start > 14000:
			_cut()
	_cut()
	_check("[%s] Jaeger faengt den Bomber ab" % label, ok, (Time.get_ticks_msec() - start) / 1000.0)
	_analyse(label, [hunter, bomber])
	watching = false
	await _clear()


func _bombing(label: String, kind: String) -> void:
	var fields := _bases(80.0)
	var bombers := [_plane("b_17", world.local_id, Vector3(-80, 0, -40), fields[0])]
	if kind == "many":
		bombers.append(_plane("b_17", world.local_id, Vector3(-80, 0, -40), fields[0]))
		bombers.append(_plane("b_17", world.local_id, Vector3(-80, 0, -40), fields[0]))
	var targets := []
	match kind:
		"building", "many":
			targets.append(_building("barracks", ENEMY, Vector3(25, 0, 10)))
		"infantry":
			for k in 8:
				targets.append(_unit("short_sword", ENEMY, Vector3(25 + (k % 4) * 1.5, 0, 10 + (k / 4) * 1.5)))
		"tank":
			targets.append(_unit("panzer", ENEMY, Vector3(25, 0, 10)))
			# Panzer faehrt quer zur Anflugrichtung
			world._apply_move(ENEMY, targets.duplicate(), spot + Vector3(25, 0, 60), false)
	var hp_before := 0
	for t in targets:
		hp_before += int(world.entities[t].get("hp", 0))
	tracks.clear()
	watching = true
	_film(label, bombers + targets)
	world._apply_attack(world.local_id, bombers, int(targets[0]))
	var start := Time.get_ticks_msec()
	var hit := false
	var first_hit := 0.0
	while Time.get_ticks_msec() - start < 60000:
		await _wait(0.25)
		var hp_now := 0
		for t in targets:
			hp_now += int(world.entities.get(t, {}).get("hp", 0))
		if hp_now < hp_before and not hit:
			hit = true
			first_hit = (Time.get_ticks_msec() - start) / 1000.0
		if hit and Time.get_ticks_msec() - start > first_hit * 1000.0 + 6000.0:
			break
	_cut()
	var hp_after := 0
	for t in targets:
		hp_after += int(world.entities.get(t, {}).get("hp", 0))
	_check("[%s] Bomben treffen (erster Treffer nach %.1f s)" % [label, first_hit], hit, [hp_before, hp_after])
	var motion := _analyse(label, bombers)
	_check("[%s] Bomber ohne Kehren und Rueckwaertsflug" % label, int(motion["Kehren"]) == 0 and int(motion["Rueckwaerts"]) == 0, motion)
	watching = false
	await _clear()


func _flak() -> void:
	var label := "F08_Flugabwehr"
	var fields := _bases(80.0)
	var bomber := _plane("b_17", world.local_id, Vector3(-80, 0, -40), fields[0])
	var guns := [_building("aa_gun", ENEMY, Vector3(20, 0, 6)), _building("aa_gun", ENEMY, Vector3(30, 0, 14))]
	var target := _building("barracks", ENEMY, Vector3(25, 0, 10))
	tracks.clear()
	watching = true
	_film(label, [bomber, target])
	var hp0 := int(world.entities[bomber].get("hp", 0))
	world._apply_attack(world.local_id, [bomber], target)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 25000 and world.entities.has(bomber):
		await _wait(0.5)
	_cut()
	var hp1 := int(world.entities.get(bomber, {}).get("hp", 0))
	_check("[%s] Flugabwehr beschaedigt oder trifft den Bomber" % label, hp1 < hp0, [hp0, hp1, guns.size()])
	_analyse(label, [bomber])
	watching = false
	await _clear()


func _landing() -> void:
	var label := "034_Landung_und_Start"
	var fields := _bases(60.0)
	var plane := _plane("f_15", world.local_id, Vector3(-60, 0, -40), fields[0])
	tracks.clear()
	watching = true
	world._apply_move(world.local_id, [plane], spot + Vector3(30, 0, 0), false)
	await _wait(5.0)
	_film(label, [plane])
	world._land_planes(world.local_id, [plane], fields[0])
	var landed := false
	var start := Time.get_ticks_msec()
	# Ein verfehlter Anflug mit Durchstarten ist erlaubt; der Verlauf zeigt, ob das Flugzeug haengt
	var course := ""
	var mode := ""
	while Time.get_ticks_msec() - start < 60000:
		await _wait(0.25)
		var now := String(world.entities.get(plane, {}).get("air_state", ""))
		if now != mode:
			mode = now
			course += " %.1f:%s" % [(Time.get_ticks_msec() - start) / 1000.0, mode]
		if mode == "hangar":
			landed = true
			break
	_check("[%s] Flugzeug landet am Flughafen" % label, landed, course)
	world._apply_move(world.local_id, [plane], spot + Vector3(20, 0, 20), false)
	var airborne := false
	start = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 15000:
		await _wait(0.25)
		if String(world.entities.get(plane, {}).get("air_state", "")) == "fly":
			airborne = true
			break
	_cut()
	_check("[%s] und startet erneut" % label, airborne, world.entities.get(plane, {}).get("air_state"))
	_analyse(label, [plane])
	watching = false
	await _clear()
