extends Node
# Langlauf (Phase 1.5, Abschnitt 14): sechs Computer in zwei Teams spielen 30 Spielminuten mit erhoehter
# Geschwindigkeit. Messpunkte bei 0, 5, 10, 20 und 30 Minuten: Objekte, Knoten, verwaiste Knoten, Speicher,
# Einheiten, Geschosse, Effekte, Bildzeit, KI- und Sichtzeit. Bewertet wird, ob etwas stetig waechst.

const Teams := preload("res://scripts/game/teams.gd")
const ModelVisual := preload("res://scripts/game/model_visual.gd")
const MARKS := [0.0, 5.0, 10.0, 20.0, 30.0, 40.0]
const SPEED := 6.0

var main: Node
var world: Node
var bad := 0
var samples: Array = []
# LANG_SPEED=1: Echtzeit-Langlauf (Version 0.1.5, 40 Minuten mit sichtbarem Fenster)
var speed := float(OS.get_environment("LANG_SPEED")) if OS.has_environment("LANG_SPEED") else SPEED
var fps_seen: Array = []
var marks: Array = MARKS if not OS.has_environment("LANG_MARKS") else Array(OS.get_environment("LANG_MARKS").split(",")).map(func(s): return float(s))


func _ready() -> void:
	if get_tree().root.has_meta("langlauf"):
		queue_free()
		return
	get_tree().root.set_meta("langlauf", true)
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


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	# Neue Partie: ich + 5 Computer, Teams 1/2/1/2/1/2 (3 gegen 3)
	Net.leave_session()
	while main.world != null and is_instance_valid(main.world):
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	Net.start_skirmish("Test", "germany", 0, 5, "hard", 1, [2, 1, 2, 1, 2])
	while main.world == null or not is_instance_valid(main.world) or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	var me := int(world.local_id)
	# Auch der eigene Platz wird vom Computer gespielt
	world.players[me]["ai"] = true
	if not world.ai_state.has(me):
		world.ai_state[me] = {"economy": 2.0, "build": 4.0, "military": 4.0, "attack": 120.0, "wave": 1}
	_check("sechs Spieler, zwei Teams", world.players.size() == 6 and Teams.allies_of(world.players, me, true).size() == 3, world.players.keys())
	Engine.time_scale = speed
	var next := 0
	var started := Time.get_ticks_msec()
	while next < marks.size():
		var minutes := float(world.match_time) / 60.0
		if minutes >= float(marks[next]):
			samples.append(_sample(marks[next]))
			next += 1
		if world.game_over:
			print("T Partie vorzeitig entschieden bei %.1f min" % minutes)
			samples.append(_sample(minutes))
			break
		if Time.get_ticks_msec() - started > int((40.0 / speed + 8.0) * 60.0 * 1000.0):
			_check("Langlauf in der Zeitgrenze", false, "%.1f Spielminuten" % minutes)
			break
		fps_seen.append(Engine.get_frames_per_second())
		await get_tree().create_timer(0.5 * speed).timeout
	Engine.time_scale = 1.0
	if speed <= 1.0 and not fps_seen.is_empty():
		var sorted := fps_seen.duplicate()
		sorted.sort()
		print("T MESS langlauf_fps ", JSON.stringify({"min": sorted[0], "p05": sorted[int(sorted.size() * 0.05)], "median": sorted[sorted.size() / 2], "werte": sorted.size()}))
	_evaluate()
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()


func _sample(mark: float) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	for pid in world.ai_state:
		world._simulate_ai(int(pid), 3.0)
	var ai_ms := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	world.fog.update_visibility(Teams.allies_of(world.players, world.local_id, true), world.entities, Callable(world, "_vision_of"))
	var fog_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var units := 0
	for entity in world.entities.values():
		if String(entity.get("kind", "")) == "unit":
			units += 1
	var values := {
		"minute": mark,
		"epochs": world.players.values().map(func(p): return int(p.get("epoch", 1))),
		"types": _types(),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"models": ModelVisual._scenes.size(),
		"entities": world.entities.size(),
		"units": units,
		"visuals": world.entity_visuals.size(),
		"hits": world.pending_hits.size(),
		"effects": int(world.active_effects),
		"tweens": get_tree().get_processed_tweens().size(),
		"fps": Engine.get_frames_per_second(),
		"fenster_vorn": DisplayServer.window_is_focused(),
		"frame_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
		"ki_ms": snappedf(ai_ms, 0.01),
		"sicht_ms": snappedf(fog_ms, 0.01),
	}
	print("T MESS langlauf ", JSON.stringify(values))
	return values


func _types() -> int:
	var seen := {}
	for entity in world.entities.values():
		seen[String(entity.get("type", ""))] = true
	return seen.size()


func _evaluate() -> void:
	if samples.size() < 2:
		_check("genug Messpunkte", false, samples.size())
		return
	var first: Dictionary = samples[0]
	var last: Dictionary = samples[-1]
	_check("Messpunkte erreicht (0/5/10/20/30 min)", samples.size() >= marks.size(), samples.map(func(s): return s["minute"]))
	_check("keine verwaisten Knoten", samples.all(func(s): return int(s["orphans"]) <= 2), samples.map(func(s): return s["orphans"]))
	# Knoten duerfen mit der Zahl der Objekte wachsen, nicht darueber hinaus (je Objekt im Schnitt < 80 Knoten)
	var extra_nodes := int(last["nodes"]) - int(first["nodes"])
	var extra_visuals := int(last["visuals"]) - int(first["visuals"])
	_check("Knotenzuwachs passt zur Zahl der Objekte", extra_nodes <= maxi(extra_visuals, 0) * 80 + 400, [extra_nodes, extra_visuals])
	_check("Modelle und Einheiten stimmen ueberein", absi(int(last["visuals"]) - int(last["entities"])) <= 10, [last["visuals"], last["entities"]])
	_check("Geschosse und Effekte begrenzt", samples.all(func(s): return int(s["hits"]) < 400 and int(s["effects"]) < 200), samples.map(func(s): return [s["hits"], s["effects"]]))
	# Geladene Modelle bleiben absichtlich im Speicher (ohne Fenster rund 3 MB je Modell, gemessen 29.12.2026);
	# alles darueber hinaus waere ein Leck
	var allowed := float(first["mem_mb"]) * 1.2 + (int(last["models"]) - int(first["models"])) * 4.0
	_check("Speicher waechst nur mit neu geladenen Modellen", float(last["mem_mb"]) <= allowed, [first["mem_mb"], last["mem_mb"], "erlaubt %.0f" % allowed, "Modelle %d -> %d" % [first["models"], last["models"]]])
	# Neue Zeitalter und Einheitenarten laden neue Modelle; ohne beides darf die Zahl kaum wachsen
	var calm := 0
	for k in range(1, samples.size()):
		var a: Dictionary = samples[k - 1]
		var b: Dictionary = samples[k]
		if a["epochs"] == b["epochs"] and int(b["types"]) <= int(a["types"]) and int(b["resources"]) - int(a["resources"]) > 60:
			calm += 1
	_check("Ressourcen wachsen nur mit neuen Zeitaltern/Arten", calm == 0, samples.map(func(s): return [s["minute"], s["resources"], s["types"], s["epochs"]]))
	_check("KI-Zeit je Runde unter 50 ms", samples.all(func(s): return float(s["ki_ms"]) < 50.0), samples.map(func(s): return s["ki_ms"]))
	_check("Sichtberechnung unter 20 ms", samples.all(func(s): return float(s["sicht_ms"]) < 20.0), samples.map(func(s): return s["sicht_ms"]))
	_check("offene Tweens begrenzt", samples.all(func(s): return int(s["tweens"]) < 300), samples.map(func(s): return s["tweens"]))
