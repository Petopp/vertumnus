extends Node
# Version 0.1.5, Speichern und Laden (Tests 081–090, Testreihe S3):
#  - grosse Partie (~250 Einheiten, Flugzeuge, Transporter mit Insassen, Baustelle, Warteschlangen)
#  - fester Vergleichszeitpunkt: Simulation angehalten, Zustand gemerkt, gespeichert, geladen,
#    Vergleich sofort nach dem Aufbau der neuen Welt Objekt fuer Objekt (Kennung, Besitzer, Typ, Position,
#    Lebenspunkte, Baufortschritt, Warteschlange, Flugzustand, Insassen), dazu Spielerwerte
#  - zehn Zyklen Erzeugen/Zerstoeren/Speichern/Laden mit Speicher- und Knotenmessung
#  - beschaedigter Spielstand wird kontrolliert abgelehnt, aelterer Spielstand (Kopie) laesst sich laden
# python3 tests/run.py speicher

const TITLE := "EE-Test 015 Integritaet"
const SaveGame := preload("res://scripts/game/save_game.gd")
var main: Node
var world: Node
var bad := 0
var own_saves: Array = []


func _ready() -> void:
	if get_tree().root.has_meta("speicher"):
		queue_free()
		return
	get_tree().root.set_meta("speicher", true)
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


func _stamp(e: Dictionary) -> Dictionary:
	var pos: Vector3 = e.get("pos", Vector3.ZERO)
	var cargo: Array = []
	for c in e.get("cargo", []):
		cargo.append("%s/%d/%d" % [String(c.get("type", "")), int(c.get("owner", -1)), int(c.get("hp", 0))])
	cargo.sort()
	return {
		"owner": int(e.get("owner", -1)), "type": String(e.get("type", "")), "kind": String(e.get("kind", "")),
		"pos": pos, "hp": int(e.get("hp", 0)), "max_hp": int(e.get("max_hp", 0)),
		"bp": snappedf(float(e.get("build_progress", 1.0)), 0.001), "queue": str(e.get("queue", [])),
		"air": String(e.get("air_state", "")), "home": int(e.get("home", 0)), "cargo": cargo,
	}


func _state(w: Node) -> Dictionary:
	var ents := {}
	for id in w.entities:
		ents[int(id)] = _stamp(w.entities[id])
	var pls := {}
	for pid in w.players:
		var p: Dictionary = w.players[pid]
		pls[int(pid)] = {"team": int(p.get("team", 0)), "epoch": int(p.get("epoch", 1)), "food": int(p.get("food", 0)),
			"wood": int(p.get("wood", 0)), "gold": int(p.get("gold", 0)), "stone": int(p.get("stone", 0)), "iron": int(p.get("iron", 0)),
			"pop": int(p.get("pop", 0)), "techs": (p.get("techs", []) as Array).size(), "ai": bool(p.get("ai", false)),
			"out": bool(p.get("out", false))}
	return {"entities": ents, "players": pls, "next": int(w.next_entity_id), "time": float(w.match_time)}


func _compare(label: String, before: Dictionary, after: Dictionary) -> void:
	var a: Dictionary = before["entities"]
	var b: Dictionary = after["entities"]
	var missing: Array = []
	var extra: Array = []
	var changed := {}
	for id in a:
		if not b.has(id):
			missing.append("%d:%s" % [id, a[id]["type"]])
			continue
		for key in a[id]:
			var x: Variant = a[id][key]
			var y: Variant = b[id][key]
			var same: bool = (x as Vector3).distance_to(y) < 0.6 if key == "pos" else x == y
			if not same:
				changed[key] = int(changed.get(key, 0)) + 1
				if int(changed[key]) <= 2:
					print("T DETAIL %s Objekt %d (%s) Feld %s: %s -> %s" % [label, id, a[id]["type"], key, str(x), str(y)])
	for id in b:
		if not a.has(id):
			extra.append("%d:%s" % [id, b[id]["type"]])
	_check("[%s] keine fehlenden Objekte (%d)" % [label, a.size()], missing.is_empty(), missing.slice(0, 8))
	_check("[%s] keine zusaetzlichen Objekte" % label, extra.is_empty(), extra.slice(0, 8))
	_check("[%s] Objekteigenschaften gleich" % label, changed.is_empty(), changed)
	var pc := {}
	for pid in before["players"]:
		if not after["players"].has(pid):
			pc[pid] = "fehlt"
		elif before["players"][pid] != after["players"][pid]:
			pc[pid] = [before["players"][pid], after["players"][pid]]
	_check("[%s] Spielerwerte gleich" % label, pc.is_empty(), pc)
	_check("[%s] naechste Objektkennung erhalten" % label, int(after["next"]) >= int(before["next"]), [before["next"], after["next"]])


func _new_world_after(old: Node) -> Node:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 120000:
		await get_tree().process_frame
		var w: Node = main.world
		if w != null and w != old and is_instance_valid(w) and w.setup_done:
			return w
	return null


func _save_load(label: String) -> Dictionary:
	"""Anhalten, merken, speichern, laden, sofort vergleichen. Rueckgabe: Zeiten."""
	world.paused = true
	await get_tree().process_frame
	var before := _state(world)
	var t0 := Time.get_ticks_usec()
	var path: String = SaveGame.write(world, TITLE)
	var t_save := (Time.get_ticks_usec() - t0) / 1000.0
	own_saves.append(path)
	_check("[%s] Spielstand geschrieben" % label, path != "" and FileAccess.file_exists(path), path)
	var old := world
	t0 = Time.get_ticks_usec()
	var problem: String = Net.load_game(path)
	_check("[%s] Laden angenommen" % label, problem == "", problem)
	var fresh: Node = await _new_world_after(old)
	var t_load := (Time.get_ticks_usec() - t0) / 1000.0
	_check("[%s] neue Welt aufgebaut" % label, fresh != null)
	if fresh == null:
		return {}
	# Vergleich sofort, bevor die neue Welt weiter simuliert
	var after := _state(fresh)
	world = fresh
	world.paused = true
	_compare(label, before, after)
	_check("[%s] alte Welt freigegeben" % label, not is_instance_valid(old) or old.is_queued_for_deletion(), is_instance_valid(old))
	var visuals: int = world.entity_visuals.size()
	_check("[%s] keine doppelten Modelle" % label, absi(visuals - world.entities.size()) <= 2, [visuals, world.entities.size()])
	return {"save_ms": t_save, "load_ms": t_load}


func _unit(type_id: String, owner: int, at: Vector3) -> int:
	at.y = world._terrain_height(at.x, at.z)
	return world._create_unit(type_id, owner, at)


func _populate(target: int) -> void:
	var me: int = world.local_id
	var ids: Array = world._sorted_player_ids()
	var types := ["short_sword", "stinger_soldier", "panzer", "howitzer_cannon", "long_sword", "sherman"]
	var per := ceili(float(target) / ids.size())
	for pid in ids:
		world.players[pid]["pop_cap"] = 3000
		var home: Vector3 = world._player_center(pid)
		var side := ceili(sqrt(per))
		for n in per:
			_unit(String(types[n % types.size()]), pid, home + Vector3((n % side - side * 0.5) * 2.4 + 18.0, 0.0, (n / side - side * 0.5) * 2.4))
	var home: Vector3 = world._player_center(me)
	# Flughafen mit geparkten Flugzeugen
	var airport: int = world._create_building("airport", me, home + Vector3(-30, 0, 20), true)
	for t in ["f_15", "b_17"]:
		var plane := _unit(t, me, home + Vector3(-30, 0, 20))
		world._park_plane(world.entities[plane], airport)
	# Transporthubschrauber mit Insassen (direkt an Bord, wie beim Einsteigen)
	var heli := _unit("helicopter_transport", me, home + Vector3(-15, 0, -15))
	for k in 3:
		var rider := _unit("short_sword", me, home + Vector3(-15, 0, -15))
		var e: Dictionary = world.entities[rider]
		var cargo: Array = world.entities[heli].get("cargo", [])
		cargo.append(e)
		world.entities[heli]["cargo"] = cargo
		world.entities.erase(rider)
		if world.entity_visuals.has(rider):
			(world.entity_visuals[rider]["root"] as Node3D).queue_free()
			world.entity_visuals.erase(rider)
	# Baustelle und Warteschlangen
	world._create_building("barracks", me, home + Vector3(25, 0, -25), false)
	var center := 0
	for id in world.entities:
		if int(world.entities[id].get("owner", -1)) == me and String(world.entities[id].get("type", "")) in ["settlement", "town_center", "capitol"]:
			center = int(id)
	if center > 0:
		world._train(me, center, "citizen")
		world._train(me, center, "citizen")


func _run() -> void:
	Net.map_type = "plains"
	Net.map_seed = 11
	Net.start_epoch = 12
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, 2, "normal")
	world = await _new_world_after(old)
	if world == null:
		_check("Partie gestartet", false)
		_finish()
		return
	for pid in world.players:
		world.players[pid]["ai"] = false
		for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
			world.players[pid][key] = 50000
	await _wait(1.0)
	_populate(250)
	await _wait(1.0)
	print("T MESSUNG Objekte=%d" % world.entities.size())
	var times := await _save_load("250 Einheiten")
	if times.is_empty():
		_finish()
		return
	print("T MESSUNG Speichern %.0f ms, Laden bis Welt bereit %.0f ms" % [times["save_ms"], times["load_ms"]])
	# Insassen nach dem Laden
	var riders := 0
	for id in world.entities:
		riders += (world.entities[id].get("cargo", []) as Array).size()
	_check("[085] Transportinsassen nach dem Laden", riders == 3, riders)
	var parked := 0
	for id in world.entities:
		if String(world.entities[id].get("air_state", "")) == "hangar":
			parked += 1
	_check("[086] Flugzeuge im Hangar nach dem Laden", parked == 2, parked)
	# Testreihe S3: zehn Zyklen
	var mem0 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var nodes0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans0 := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for cycle in 10:
		world.paused = false
		var me: int = world.local_id
		var home: Vector3 = world._player_center(me)
		var made: Array = []
		for k in 10:
			made.append(_unit("short_sword", me, home + Vector3(-40 + k * 2.0, 0, 30)))
		var gone: Array = []
		for k in 5:
			world.entities[made[k]]["hp"] = 0
			gone.append(made[k])
		world._collect_dead(gone, false)
		await _wait(1.5)
		var t := await _save_load("Zyklus %d" % (cycle + 1))
		if t.is_empty():
			break
		print("T MESSUNG Zyklus %d: Speichern %.0f ms Laden %.0f ms Speicher %.0f MB Knoten %d verwaist %d" % [cycle + 1, t["save_ms"], t["load_ms"],
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	await _wait(2.0)
	var mem1 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var nodes1 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans1 := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	print("T MESSUNG nach 10 Zyklen: Speicher %.0f -> %.0f MB, Knoten %d -> %d, verwaist %d -> %d" % [mem0, mem1, nodes0, nodes1, orphans0, orphans1])
	_check("[034] Knotenzahl nach 10 Lade-Zyklen stabil (+ hoechstens 5 %)", nodes1 <= nodes0 * 1.05 + 50, [nodes0, nodes1])
	_check("[039] keine wachsende Zahl verwaister Knoten", orphans1 <= orphans0 + 20, [orphans0, orphans1])
	await _overwrite_checks()
	await _old_file_check()
	# Beschaedigter Spielstand
	var broken_path := "user://saves/ee_test_015_kaputt.ees"
	var src := FileAccess.open(String(own_saves[0]), FileAccess.READ)
	var bytes := src.get_buffer(mini(400, src.get_length()))
	src.close()
	var out := FileAccess.open(broken_path, FileAccess.WRITE)
	out.store_buffer(bytes)
	out.close()
	var read: Dictionary = SaveGame.read_checked(broken_path)
	_check("[082] beschaedigter Spielstand kontrolliert abgelehnt", String(read.get("error", "")) != "", read.get("error", ""))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(broken_path))
	_finish()


func _leftovers(path: String) -> Array:
	var rest: Array = []
	for extra in [SaveGame.BACKUP_ENDING, SaveGame.TEMP_ENDING]:
		if FileAccess.file_exists(path + extra):
			rest.append(extra)
	return rest


func _overwrite_checks() -> void:
	"""Version 0.2: Ueberschreiben ueber den Spielweg (_write_save wie Menue/F5) und gezielte Abbrueche."""
	world.paused = false
	var me: int = world.local_id
	var home: Vector3 = world._player_center(me)
	# 1. Neu speichern ueber den Spielweg
	world.save_path = ""
	world.save_name = ""
	world.paused = true
	await get_tree().process_frame
	_check("[U1] Neu speichern ueber den Spielweg", world._write_save(TITLE + " U", ""), world.save_path)
	var path: String = world.save_path
	own_saves.append(path)
	# 2. Spielstand veraendern und ueber denselben Pfad ueberschreiben (wie F5 in derselben Partie)
	world.paused = false
	for k in 6:
		_unit("panzer", me, home + Vector3(-20 + k * 3.0, 0, -30))
	await _wait(1.0)
	world.paused = true
	await get_tree().process_frame
	var before := _state(world)
	_check("[U2] Ueberschreiben ueber den Spielweg", world._write_save(TITLE + " U2", path) and world.save_path == path, world.save_path)
	_check("[U2] keine Reste (.bak/.tmp) nach erfolgreichem Ueberschreiben", _leftovers(path).is_empty(), _leftovers(path))
	var stored: Dictionary = SaveGame.read_checked(path)
	_check("[U2] Datei enthaelt den neuen Stand", String(stored["error"]) == "" and String(stored["data"].get("name", "")) == TITLE + " U2" and (stored["data"]["entities"] as Dictionary).size() == (before["entities"] as Dictionary).size(),
		[stored["error"], stored["data"].get("name", ""), (stored["data"].get("entities", {}) as Dictionary).size(), (before["entities"] as Dictionary).size()])
	# Laden und mit dem gespeicherten Stand vergleichen
	var old := world
	_check("[U2] Laden des ueberschriebenen Stands angenommen", Net.load_game(path) == "")
	var fresh: Node = await _new_world_after(old)
	if fresh == null:
		_check("[U2] neue Welt", false)
		return
	world = fresh
	world.paused = true
	_compare("U2 geladen", before, _state(world))
	# 3. Gezielte Abbrueche: der bisherige Stand muss lesbar und unveraendert bleiben
	for point in ["vor_ersetzen", "nach_sicherung", "beim_ersetzen"]:
		var md5 := FileAccess.get_md5(path)
		world.paused = false
		_unit("short_sword", me, home + Vector3(10, 0, -34))
		await _wait(0.5)
		world.paused = true
		SaveGame._fail_at = point
		var result := SaveGame.write(world, TITLE + " Abbruch", path)
		SaveGame._fail_at = ""
		_check("[U3 %s] Schreiben meldet Fehler" % point, result == "", result)
		var after_fail: Dictionary = SaveGame.read_checked(path)
		_check("[U3 %s] alter Stand lesbar" % point, String(after_fail["error"]) == "", after_fail["error"])
		_check("[U3 %s] alter Stand unveraendert (MD5)" % point, FileAccess.get_md5(path) == md5, [md5, FileAccess.get_md5(path)])
		_check("[U3 %s] keine Reste nach Wiederherstellung" % point, _leftovers(path).is_empty(), _leftovers(path))
		print("T MESSUNG Abbruch %s: Datei vorhanden=%s" % [point, FileAccess.file_exists(path)])
	# 4. Ueberbleibsel eines Programmabbruchs: nur .bak vorhanden -> list() stellt wieder her
	var md5_before := FileAccess.get_md5(path)
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + SaveGame.BACKUP_ENDING))
	var listed := SaveGame.list().any(func(s): return String(s["path"]) == path)
	_check("[U4] Programmabbruch nach Sicherung: Liste stellt Stand wieder her", listed and FileAccess.get_md5(path) == md5_before and _leftovers(path).is_empty(), [listed, _leftovers(path)])


func _old_file_check() -> void:
	"""Aelterer echter Spielstand (Kopie vom Windows-Rechner, nur gelesen) als eigene Testkopie laden."""
	var source := ProjectSettings.globalize_path("res://").path_join("../../../uebergabe/spielstaende/saves")
	for name in DirAccess.get_files_at(source):
		if name.begins_with("2026-12-02_20-19-24"):
			source = source.path_join(name)
			break
	if OS.has_environment("EE_ALTER_STAND"):
		source = OS.get_environment("EE_ALTER_STAND")
	if not FileAccess.file_exists(source):
		print("T HINWEIS [081] keine aeltere Spielstanddatei verfuegbar: ", source)
		return
	var copy := "user://saves/ee_test_02_alter_stand." + source.get_extension()  # alte Endung muss lesbar bleiben
	DirAccess.copy_absolute(source, ProjectSettings.globalize_path(copy))
	own_saves.append(copy)
	var raw := FileAccess.open(copy, FileAccess.READ)
	var data: Variant = raw.get_var()
	raw.close()
	var version := int(data.get("version", 0)) if data is Dictionary else -1
	var checked: Dictionary = SaveGame.read_checked(copy)
	print("T MESSUNG [081] aelterer Spielstand %s: Dateiversion %d, Objekte %d" % [source.get_file(), version, (checked["data"].get("entities", {}) as Dictionary).size()])
	_check("[081] aelterer Spielstand gelesen (Version %d)" % version, String(checked["error"]) == "", checked["error"])
	if String(checked["error"]) != "":
		return
	var old := world
	_check("[081] aelterer Spielstand: Laden angenommen", Net.load_game(copy) == "")
	var fresh: Node = await _new_world_after(old)
	_check("[081] aelterer Spielstand: Welt aufgebaut", fresh != null and fresh.entities.size() > 0, fresh.entities.size() if fresh != null else -1)
	if fresh != null:
		world = fresh


func _finish() -> void:
	for path in own_saves:
		SaveGame.remove(String(path))
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
