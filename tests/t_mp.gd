extends Node
# Mehrspieler-Pruefungen mit mehreren sichtbaren Godot-Fenstern (python3 tests/run.py mp [Fall ...]).
# Jeder Prozess bekommt --mp-test=<fall>:<rolle> (host, c1, c2). Der Gastgeber richtet die Lobby ein und startet,
# die Mitspieler treten bei, melden sich bereit und pruefen ihre Seite. Jede Seite druckt eine Kennzeile
# "T SIG ...", run.py vergleicht sie: alle Rechner muessen dieselbe Karte und dieselben Startplaetze haben.

const Teams := preload("res://scripts/game/teams.gd")
const SaveGame := preload("res://scripts/game/save_game.gd")
const StartLayout := preload("res://scripts/game/start_layout.gd")
const MapShape := preload("res://scripts/game/map_shape.gd")

# Aufstellungen: Computer (Team, Stufe, Spielstil, Volk), Team von Gastgeber und Mitspielern, Karte, Optionen
const CASES := {
	"zwei": {"clients": 1, "map": "continental", "host_team": 1, "client_teams": [1],
		"ai": [{"team": 2, "difficulty": "hard", "style": "aggressive", "civ": "random"}]},
	"2v2": {"clients": 1, "map": "continental", "host_team": 1, "client_teams": [1],
		"ai": [{"team": 2, "difficulty": "easy", "style": "economic"}, {"team": 2, "difficulty": "hard", "style": "aggressive", "civ": "random"}]},
	"2v6": {"clients": 1, "map": "large_islands", "host_team": 1, "client_teams": [1],
		"ai": [{"team": 2, "difficulty": "easy"}, {"team": 2, "difficulty": "normal"}, {"team": 2, "difficulty": "hard"},
			{"team": 2, "difficulty": "easy"}, {"team": 2, "difficulty": "normal"}, {"team": 2, "difficulty": "hard"}]},
	"gemischt": {"clients": 1, "map": "mediterranean", "host_team": 1, "client_teams": [2], "options": {"random_starts": true},
		"ai": [{"team": 1, "style": "defensive"}, {"team": 2, "style": "balanced", "civ": "random"}]},
	"4x2": {"clients": 1, "map": "plains", "scale": 1.5, "host_team": 0, "client_teams": [0], "random_teams": 4,
		"ai": [{}, {}, {}, {}, {}, {}]},
	"ffa": {"clients": 1, "map": "small_islands", "host_team": 0, "client_teams": [0],
		"ai": [{"difficulty": "hard"}, {"difficulty": "easy"}]},
	"abbruch": {"clients": 2, "map": "continental", "host_team": 0, "client_teams": [0, 0], "ai": [{}]},
	"laden": {"clients": 1, "map": "highlands", "host_team": 1, "client_teams": [2],
		"ai": [{"team": 1, "difficulty": "easy", "style": "defensive"}, {"team": 2, "difficulty": "hard", "style": "economic"}]},
	"wieder": {"clients": 1, "map": "continental", "host_team": 1, "client_teams": [1], "options": {"drop_rule": "ai_now", "friendly_fire": "reduced"},
		"ai": [{"team": 2, "difficulty": "easy"}]},
	# Phase 2: Verbindungsabbruch mit Zeitmessung, automatische Pause, grosse Partien
	"ueber60": {"clients": 1, "map": "continental", "host_team": 1, "client_teams": [1], "options": {"drop_rule": "ai_60"},
		"ai": [{"team": 2, "difficulty": "easy"}]},
	"ueber15": {"clients": 1, "map": "continental", "host_team": 1, "client_teams": [1], "options": {"drop_rule": "ai_60"},
		"ai": [{"team": 2, "difficulty": "easy"}]},
	"pause": {"clients": 2, "map": "continental", "host_team": 1, "client_teams": [1, 2], "options": {"drop_rule": "pause"},
		"ai": [{"team": 2, "difficulty": "normal"}]},
	"last": {"clients": 1, "map": "plains", "scale": 1.25, "host_team": 1, "client_teams": [2], "options": {"drop_rule": "ai_now"},
		"ai": [{"team": 1, "difficulty": "normal"}, {"team": 2, "difficulty": "normal"}]},
	# Version 0.1.5: 30 Minuten Echtzeit, Gastgeber + 1 Mitspieler + 4 Computer (MP_LANG_MIN aendert die Dauer)
	"lang30": {"clients": 1, "map": "continental", "host_team": 1, "client_teams": [2], "options": {"drop_rule": "ai_now"},
		"ai": [{"team": 1, "difficulty": "normal"}, {"team": 2, "difficulty": "normal"}, {"team": 1, "difficulty": "hard"}, {"team": 2, "difficulty": "hard"}]},
	"allein": {"clients": 0, "map": "forest", "host_team": 1,
		"ai": [{"team": 1, "style": "balanced"}, {"team": 2, "difficulty": "hard"}, {"team": 2, "difficulty": "easy"}]},
}

var case_name := "zwei"
var role := "host"
var spec: Dictionary = {}
var bad := 0
var shots := ""
var done := false
var frame_drawn := false


func _ready() -> void:
	if get_tree().root.has_meta("mp_test"):
		queue_free()
		return
	get_tree().root.set_meta("mp_test", true)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mp-test="):
			var value := arg.get_slice("=", 1)
			case_name = value.get_slice(":", 0)
			role = value.get_slice(":", 1)
	spec = CASES.get("wieder" if case_name in ["wiederende", "wiederaus", "ladeabbruch", "kette"] else ("last" if case_name.begins_with("last") else case_name), {})
	shots = ProjectSettings.globalize_path("res://").path_join("../ergebnisse")
	DirAccess.make_dir_recursive_absolute(shots)
	_start.call_deferred()


func _start() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	if spec.is_empty():
		_check("Fall bekannt", false, case_name)
	else:
		var base_name := "wieder" if case_name in ["wiederende", "wiederaus"] else case_name
		if case_name in ["ueber60", "ueber15"]:
			base_name = "ueber"
		elif case_name.begins_with("last"):
			base_name = "last"
		var method := ("_host_" if role == "host" else "_client_") + base_name
		if not has_method(method):
			method = "_host_generic" if role == "host" else "_client_generic"
		await call(method)
	print("T Fehler gesamt ", bad)
	done = true
	await _wait(1.5)
	QuitGuard.shutdown()


# ---------------------------------------------------------------- Hilfen

func _check(label: String, ok: bool, extra: Variant = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " [", case_name, ":", role, "] ", label, " ", str(extra))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(test: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		if test.call():
			return true
		await _wait(0.2)
		left -= 0.2
	return test.call()


func _on_frame_drawn() -> void:
	frame_drawn = true


func _shot(stage: String) -> void:
	# Fenster nach vorn holen: verdeckte Fenster zeichnet macOS nicht (sonst weisses Bild)
	get_window().grab_focus()
	await _wait(0.4)
	frame_drawn = false
	RenderingServer.frame_post_draw.connect(_on_frame_drawn, CONNECT_ONE_SHOT)
	var deadline := Time.get_ticks_msec() + 5000
	while not frame_drawn and Time.get_ticks_msec() < deadline:
		get_window().grab_focus()
		await _wait(0.25)
	await get_tree().process_frame
	if not frame_drawn:
		if RenderingServer.frame_post_draw.is_connected(_on_frame_drawn):
			RenderingServer.frame_post_draw.disconnect(_on_frame_drawn)
		_check("Bild gezeichnet " + stage, false)
		return
	var file := "mp_%s_%s_%s.png" % [case_name, role, stage]
	get_viewport().get_texture().get_image().save_png(shots.path_join(file))
	print("T Bild ", file)


func _lobby() -> Node:
	return get_tree().root.find_child("Lobby", true, false)


func _world() -> Node:
	var main := get_tree().current_scene
	if main == null or main.get("world") == null:
		return null
	var world: Node = main.world
	return world if is_instance_valid(world) and world.setup_done else null


func _ai_slots() -> Array:
	var result: Array = []
	for i in Net.slots.size():
		if String(Net.slots[i]["state"]) == "ai":
			result.append(i)
	return result


func _human_slots() -> Array:
	var result: Array = []
	for i in Net.slots.size():
		if String(Net.slots[i]["state"]) == "human" and int(Net.slots[i]["id"]) != 1:
			result.append(i)
	return result


# ---------------------------------------------------------------- Gastgeber

func _setup_menu() -> Node:
	"""Lobby im Menue nach dem Fall einrichten (vor dem Eroeffnen)."""
	await _until(func(): return _lobby() != null and Net.slots.size() == 8, 20.0)
	var lobby := _lobby()
	lobby.name_edit.text = "Gastgeber"
	Net.update_local_player("Gastgeber")
	Net.set_option("map", String(spec.get("map", "continental")))
	Net.set_option("scale", float(spec.get("scale", 1.0)))
	for key in spec.get("options", {}):
		Net.set_option(key, spec["options"][key])
	Net.request_slot(0, "team", int(spec.get("host_team", 0)))
	var computers: Array = spec.get("ai", [])
	for i in computers.size():
		var index := i + 1
		if String(Net.slots[index]["state"]) != "ai":
			Net.request_slot(index, "state", "ai")
		var entry: Dictionary = computers[i]
		Net.request_slot(index, "team", int(entry.get("team", 0)))
		Net.request_slot(index, "difficulty", String(entry.get("difficulty", "normal")))
		Net.request_slot(index, "style", String(entry.get("style", "random")))
		if entry.has("civ"):
			Net.request_slot(index, "civ", String(entry["civ"]))
	_check("Menue: %d Computer eingerichtet" % computers.size(), _ai_slots().size() == computers.size(), _ai_slots())
	for i in computers.size():
		var entry: Dictionary = computers[i]
		var slot: Dictionary = Net.slots[i + 1]
		if entry.has("style") and String(slot["style"]) != String(entry["style"]):
			_check("Spielstil KI %d" % (i + 1), false, slot["style"])
		if entry.has("civ") and String(slot["civ"]) != String(entry["civ"]):
			_check("Volk KI %d" % (i + 1), false, slot["civ"])
	return lobby


func _open_and_fill(lobby: Node) -> bool:
	"""Eroeffnen, Mitspieler abwarten, Teams setzen, alle bereit."""
	lobby._on_host_pressed()
	await _wait(0.5)
	_check("LAN eroeffnet", Net.in_lan() and Net.is_host)
	var wanted := int(spec.get("clients", 0))
	var seated := await _until(func(): return _human_slots().size() >= wanted, 60.0)
	_check("%d Mitspieler beigetreten" % wanted, seated, _human_slots())
	if not seated:
		return false
	var teams: Array = spec.get("client_teams", [])
	var guests := _human_slots()
	for k in guests.size():
		Net.request_slot(guests[k], "team", int(teams[k]) if k < teams.size() else 0)
	if spec.has("random_teams"):
		Net.randomize_teams(int(spec["random_teams"]))
	var ready := await _until(func(): return Net.start_problem() == "", 40.0)
	_check("alle bereit, Start moeglich", ready, Net.start_problem())
	return ready


func _start_and_wait(lobby: Node) -> Node:
	var before := Time.get_ticks_msec()
	lobby._on_start_pressed()
	_check("Countdown laeuft", Net.countdown > 0.0, Net.countdown)
	var started := await _until(func(): return _world() != null, 180.0)
	_check("Partie gestartet", started)
	if not started:
		return null
	var waited := float(Time.get_ticks_msec() - before) / 1000.0
	_check("Countdown dauerte mindestens 5 s", waited >= 4.8, snappedf(waited, 0.1))
	return _world()


func _host_generic() -> void:
	var lobby := await _setup_menu()
	if not await _open_and_fill(lobby):
		return
	if spec.has("random_teams"):
		_check_random_teams(int(spec["random_teams"]))
	await _wait(0.8)
	await _shot("lobby")
	var world := await _start_and_wait(lobby)
	if world == null:
		return
	await _game_checks(world)
	await _wait(18.0)
	await _shot("spiel")
	await _play_checks(world, 25.0)
	await _until(func(): return multiplayer.get_peers().is_empty(), 150.0)


func _check_random_teams(count: int) -> void:
	var sizes := {}
	var human_teams := {}
	for slot in Net.slots:
		if String(slot["state"]) in ["human", "ai"]:
			var team := int(slot["team"])
			sizes[team] = int(sizes.get(team, 0)) + 1
			if String(slot["state"]) == "human":
				human_teams[team] = int(human_teams.get(team, 0)) + 1
	var values: Array = sizes.values()
	values.sort()
	_check("Teams zufaellig: %d Teams" % count, sizes.size() == count and not sizes.has(0), sizes)
	_check("Teams ausgeglichen", int(values[-1]) - int(values[0]) <= 1, sizes)
	_check("Menschen auf verschiedene Teams", human_teams.size() == 2, human_teams)


func _game_checks(world: Node) -> void:
	"""Gleich nach dem Start: Spieler, Teams, KI-Einstellungen, Startplaetze, Rohstoffe."""
	var peers: Dictionary = world.config.get("peers", {})
	var expect := 1 + int(spec.get("clients", 0)) + (spec.get("ai", []) as Array).size()
	_check("%d Spieler im Spiel" % expect, world.players.size() == expect, world.players.keys())
	var teams_ok := true
	var civ_ok := true
	for pid in world.players:
		if int(world.players[pid].get("team", -1)) != int(peers.get(pid, {}).get("team", -2)):
			teams_ok = false
		if not GameData.civs.has(String(world.players[pid].get("civ", ""))):
			civ_ok = false
	_check("Teams wie in der Lobby", teams_ok)
	_check("zufaellige Voelker ausgewuerfelt", civ_ok)
	# Computer: Stufe und Spielstil je Spieler
	var computers: Array = spec.get("ai", [])
	var ai_ids: Array = []
	for pid in peers:
		if bool(peers[pid].get("ai", false)):
			ai_ids.append(int(pid))
	ai_ids.sort()
	_check("alle Computer haben KI-Zustand (nur beim Gastgeber)", ai_ids.all(func(pid): return world.ai_state.has(pid)) and ai_ids.size() == computers.size(), ai_ids)
	for k in mini(ai_ids.size(), computers.size()):
		var pid: int = ai_ids[k]
		var entry: Dictionary = computers[k]
		var level := String(entry.get("difficulty", "normal"))
		_check("KI %d Stufe %s" % [pid, level], world._ai_difficulty(pid) == level, world._ai_difficulty(pid))
		if entry.has("style"):
			await _until(func(): return world.ai_state.get(pid, {}).has("style"), 10.0)
			_check("KI %d Spielstil %s" % [pid, entry["style"]], String(world.ai_state.get(pid, {}).get("style", "")) == String(entry["style"]),
				world.ai_state.get(pid, {}).get("style", ""))
	_check_starts(world)
	_check_resources(world)
	_signature(world)


func _check_starts(world: Node) -> void:
	var ids: Array = world._sorted_player_ids()
	var starts: Array = world.config.get("starts", [])
	var scale := float(world.config.get("scale", 1.0))
	_check("Startplatz je Spieler", starts.size() == ids.size(), starts.size())
	var gap := StartLayout.nearest_gap(starts)
	_check("Startplaetze ueberschneiden sich nicht (Abstand >= 70 m)", gap >= 70.0 * scale - 0.5, snappedf(gap, 0.1))
	# Basisflaeche: rund um jeden Start Land
	var dry := true
	for index in ids.size():
		var spawn: Vector3 = world._player_spawn(index)
		for k in 8:
			var probe := Vector2(spawn.x, spawn.z) + Vector2.from_angle(TAU * k / 8.0) * 20.0
			if world._terrain_height(probe.x, probe.y) < float(world.get_script().get_script_constant_map()["SEA_LEVEL"]):
				dry = false
	_check("Land fuer die Basis (20 m rund um jeden Start)", dry)
	var together: bool = bool(Net.team_starts) and world.players.values().any(func(p): return int(p.get("team", 0)) > 0)
	if not together:
		return
	# Teams liegen am Stueck auf dem Ring
	var order := ids.duplicate()
	order.sort_custom(func(a, b): return (starts[ids.find(a)] as Vector2).angle() < (starts[ids.find(b)] as Vector2).angle())
	var groups := {}
	var changes := 0
	for k in order.size():
		var here := _side(world, int(order[k]))
		var next := _side(world, int(order[(k + 1) % order.size()]))
		groups[here] = true
		if here != next:
			changes += 1
	_check("Verbuendete starten nebeneinander", groups.size() < 2 or changes == groups.size(), "%d Wechsel, %d Parteien" % [changes, groups.size()])
	var ally := INF
	var enemy := INF
	for a in ids.size():
		for b in range(a + 1, ids.size()):
			var distance := (starts[a] as Vector2).distance_to(starts[b])
			if world._is_ally(int(ids[a]), int(ids[b])):
				ally = minf(ally, distance)
			else:
				enemy = minf(enemy, distance)
	if ally < INF and enemy < INF:
		_check("Gegner weiter weg als Verbuendete", enemy >= ally - 1.0, "Verbuendete %.0f m, Gegner %.0f m" % [ally, enemy])


func _side(world: Node, pid: int) -> String:
	var team := int(world.players[pid].get("team", 0))
	return "t%d" % team if team > 0 else "p%d" % pid


func _check_resources(world: Node) -> void:
	"""Faire Vorkommen: jeder Start hat in 35 m mindestens die Heimvorkommen."""
	var lines: Array = []
	var fair := true
	var woods: Array = []
	for index in world._sorted_player_ids().size():
		var spawn: Vector3 = world._player_spawn(index)
		var count := {}
		for node in world.nodes.values():
			var pos: Vector3 = node["pos"]
			if Vector2(pos.x - spawn.x, pos.z - spawn.z).length() <= 35.0:
				count[String(node["kind"])] = int(count.get(String(node["kind"]), 0)) + 1
		lines.append(str(count))
		woods.append(int(count.get("wood", 0)))
		if int(count.get("stone", 0)) < 2 \
				or int(count.get("food", 0)) < 5 or int(count.get("wood", 0)) < 12:
			fair = false
	_check("jeder Start: Stein >= 2, Nahrung >= 5, Holz >= 12", fair, " | ".join(lines))


func _signature(world: Node) -> void:
	var parts: Array = ["seed=%d" % int(world.config.get("seed", 0)), "map=%s" % world.config.get("map", "")]
	for point in world.config.get("starts", []):
		parts.append("%.1f,%.1f" % [point.x, point.y])
	var ids: Array = world._sorted_player_ids()
	for pid in ids:
		parts.append("%d:%s:%d" % [pid, world.players[pid].get("civ", ""), int(world.players[pid].get("team", 0))])
	for k in 6:
		var x := -150.0 + 60.0 * k
		parts.append("%.2f" % world._terrain_height(x, x * 0.5))
	print("T SIG ", " ".join(parts))


func _play_checks(world: Node, seconds: float) -> void:
	"""Partie laufen lassen: niemand zielt auf Verbuendete, Computer suchen sich nur Gegner."""
	var wrong := 0
	var foes_wrong := 0
	var left := seconds
	while left > 0.0 and is_instance_valid(world):
		for entity in world.entities.values():
			var target := int(entity.get("target_id", 0))
			if target <= 0 or not world.entities.has(target):
				continue
			var a := int(entity.get("owner", -1))
			var b := int(world.entities[target].get("owner", -1))
			if a != b and world._is_ally(a, b):
				wrong += 1
		for pid in world.ai_state:
			var foe := int(world.ai_state[pid].get("foe", -1))
			if foe >= 0 and world.players.has(foe) and world._is_ally(int(pid), foe):
				foes_wrong += 1
		await _wait(1.0)
		left -= 1.0
	_check_shared_sight(world)
	_check("niemand greift Verbuendete an", wrong == 0, wrong)
	_check("Computer waehlen nur Gegner als Ziel", foes_wrong == 0, foes_wrong)


func _check_shared_sight(world: Node) -> void:
	"""Geteilte Sicht: Einheiten der Verbuendeten liegen im Sichtbaren und werden angezeigt; Gegner im Nebel nicht."""
	if not is_instance_valid(world) or not world.fog_enabled or world.fog == null:
		return
	var me: int = world.local_id
	var allied := 0
	var hidden := 0
	var foes_shown := 0
	for id in world.entities:
		var entity: Dictionary = world.entities[id]
		var owner := int(entity.get("owner", -1))
		if owner == me or not world.players.has(owner) or world._plane_off_field(entity) or bool(entity.get("submerged", false)):
			continue
		if world._is_ally(me, owner):
			allied += 1
			var shown: bool = world.entity_visuals.has(id) and world.entity_visuals[id]["root"].visible
			if not world.fog.is_cell_visible(entity["pos"]) or not shown:
				hidden += 1
		elif String(entity.get("kind", "")) == "unit" and not world.fog.is_cell_visible(entity["pos"]) \
				and world.entity_visuals.has(id) and world.entity_visuals[id]["root"].visible:
			foes_shown += 1
	if allied > 0:
		_check("geteilte Sicht: alle %d Einheiten/Gebaeude der Verbuendeten sichtbar" % allied, hidden == 0, hidden)
	_check("Gegner im Nebel bleiben verborgen", foes_shown == 0, foes_shown)


# ---------------------------------------------------------------- Fall "zwei": Bedienung im Detail

func _host_zwei() -> void:
	var lobby := await _setup_menu()
	await _wait(0.6)
	await _shot("menue")
	lobby._on_host_pressed()
	await _wait(0.5)
	var seated := await _until(func(): return _human_slots().size() == 1, 60.0)
	_check("Mitspieler beigetreten", seated)
	if not seated:
		return
	var guest: int = _human_slots()[0]
	_check("Gastgeber in der Tabelle markiert", int(Net.slots[0]["id"]) == 1 and Net.my_slot() == 0)
	# Teamwechsel des Mitspielers kommt an (erst 2, dann 1)
	var saw_two := await _until(func(): return int(Net.slots[guest]["team"]) == 2, 30.0)
	var back := await _until(func(): return int(Net.slots[guest]["team"]) == 1, 30.0)
	_check("Teamwechsel in der Lobby (2, dann 1)", saw_two and back)
	# Optionen aendern: Mitspieler muss sie sehen
	Net.set_option("start_resources", "high")
	Net.set_option("pop_limit", 200)
	Net.set_option("start_epoch", 2)
	var ready := await _until(func(): return bool(Net.slots[guest]["ready"]), 40.0)
	_check("Mitspieler hat Bereit gedrueckt", ready)
	# Die Sperre hebt die Bereitschaft auf. Erst die Anzeige beim Gast abwarten.
	await _wait(2.0)
	Net.set_teams_locked(true)
	_check("Teamsperre setzt Bereitschaft zurueck", not bool(Net.slots[guest]["ready"]))
	var confirmed := await _until(func(): return bool(Net.slots[guest]["ready"]), 30.0)
	_check("Mitspieler nach Teamsperre erneut bereit", confirmed)
	_check("Teams gesperrt: Team bleibt 1", int(Net.slots[guest]["team"]) == 1, Net.slots[guest]["team"])
	await _shot("lobby")
	# Start, dann waehrend des Countdowns etwas aendern: Abbruch
	lobby._on_start_pressed()
	_check("Countdown gestartet", Net.countdown > 0.0)
	await _wait(1.5)
	_check("Countdown zaehlt herunter", Net.countdown > 0.0 and Net.countdown < 4.0, snappedf(Net.countdown, 0.1))
	await _shot("countdown")
	Net.set_option("random_starts", true)
	_check("Countdown bei Aenderung abgebrochen", Net.countdown < 0.0)
	Net.set_option("random_starts", false)
	var can_restart := await _until(func(): return Net.start_problem() == "", 30.0)
	_check("Nach Optionswechsel wieder startbereit", can_restart, Net.start_problem())
	await _wait(3.0)
	var world := await _start_and_wait(lobby)
	if world == null:
		return
	_check("Startvorrat hoch (doppelt): 700 Nahrung", int(world.players[1].get("food", 0)) == 700, world.players[1].get("food", 0))
	_check("Start-Epoche 2", int(world.players[1].get("epoch", 0)) == 2, world.players[1].get("epoch", 0))
	await _game_checks(world)
	await _wait(1.0)
	_check("Bevoelkerungsgrenze 200 eingestellt und eingehalten", int(world.config.get("pop_limit", 0)) == 200 and world.players.values().all(func(p): return int(p.get("pop_cap", 0)) <= 200))
	await _wait(15.0)
	await _shot("spiel")
	await _play_checks(world, 20.0)
	await _until(func(): return multiplayer.get_peers().is_empty(), 150.0)


func _client_zwei() -> void:
	var lobby := await _join()
	if lobby == null:
		return
	var me := Net.my_slot()
	var host_color := int(Net.slots[0]["color"])
	Net.request_slot(me, "color", host_color)
	await _wait(1.5)
	_check("Farbe des Gastgebers abgelehnt", int(Net.slots[me]["color"]) != host_color)
	Net.request_slot(me, "team", 2)
	await _until(func(): return int(Net.slots[me]["team"]) == 2, 5.0)
	await _wait(1.5)
	Net.request_slot(me, "team", 1)
	await _until(func(): return int(Net.slots[me]["team"]) == 1, 5.0)
	_check("eigenes Team gewechselt", int(Net.slots[me]["team"]) == 1)
	Net.request_slot(0, "team", 5)
	await _wait(1.0)
	_check("fremden Platz nicht aenderbar", int(Net.slots[0]["team"]) == 1)
	var synced := await _until(func(): return Net.start_resources == "high" and Net.pop_limit == 200 and Net.start_epoch == 2, 20.0)
	_check("Spieloptionen des Gastgebers kommen an", synced, [Net.start_resources, Net.pop_limit, Net.start_epoch])
	_check("Optionen beim Mitspieler nicht aenderbar", lobby.stock_option.disabled and lobby.map_option.disabled)
	_check("Bereit-Knopf sichtbar", lobby.ready_button.visible)
	lobby.ready_button.button_pressed = true
	await _until(func(): return bool(Net.slots[me]["ready"]), 5.0)
	_check("Bereit ueber den Knopf gemeldet", bool(Net.slots[me]["ready"]))
	await _shot("bereit")
	var locked := await _until(func(): return Net.teams_locked, 30.0)
	_check("Teamsperre kommt an", locked)
	Net.request_slot(me, "team", 3)
	await _wait(1.5)
	_check("gesperrt: Team nicht aenderbar", int(Net.slots[me]["team"]) == 1)
	_check("Sperrhinweis sichtbar", lobby.slot_table.lock_label.visible)
	_check("Bereit-Knopf nach Teamsperre zurueckgesetzt", not lobby.ready_button.button_pressed)
	lobby.ready_button.button_pressed = true
	var counting := await _until(func(): return Net.countdown > 0.0, 30.0)
	_check("Countdown kommt an", counting)
	await _shot("countdown")
	var stopped := await _until(func(): return Net.countdown < 0.0 and _world() == null, 10.0)
	_check("Abbruch des Countdowns kommt an", stopped)
	# Die Platzliste kann etwas nach dem Abbruch eintreffen
	_check("Optionswechsel hebt Bereitschaft auf", await _until(func(): return not bool(Net.slots[me]["ready"]), 3.0))
	_keep_ready()
	await _in_game()


# ---------------------------------------------------------------- Fall "abbruch": Verbindungsabbruch, Entfernen

func _host_abbruch() -> void:
	var lobby := await _setup_menu()
	if not await _open_and_fill(lobby):
		return
	var guests := _human_slots()
	lobby._on_start_pressed()
	_check("Countdown gestartet", Net.countdown > 0.0)
	# Mitspieler 2 trennt sich waehrend des Countdowns
	var cancelled := await _until(func(): return Net.countdown < 0.0, 15.0)
	_check("Countdown bei Verbindungsverlust abgebrochen", cancelled and _world() == null)
	_check("Platz des Getrennten wieder offen", _human_slots().size() == 1, _human_slots())
	await _shot("getrennt")
	# Mitspieler 1 entfernen
	var rest := _human_slots()
	if not rest.is_empty():
		Net.kick_slot(rest[0])
		await _wait(1.0)
		_check("entfernter Mitspieler: Platz offen", String(Net.slots[rest[0]]["state"]) == "open")
	var gone := await _until(func(): return multiplayer.get_peers().is_empty(), 15.0)
	_check("entfernter Mitspieler getrennt", gone)
	print("T Abbruch: Gastgeber guests=", guests)


func _client_abbruch() -> void:
	var lobby := await _join()
	if lobby == null:
		return
	_keep_ready()
	var counting := await _until(func(): return Net.countdown > 0.0, 60.0)
	_check("Countdown kommt an", counting)
	if role == "c2":
		await _wait(1.0)
		print("T c2 trennt sich jetzt")
		return
	var stopped := await _until(func(): return Net.countdown < 0.0, 15.0)
	_check("Abbruch kommt an", stopped)
	var kicked := await _until(func(): return not Net.in_lan(), 30.0)
	_check("vom Gastgeber entfernt, zurueck im Menue", kicked)
	await _wait(1.0)
	await _shot("entfernt")


# ---------------------------------------------------------------- Fall "laden": Spielstand einer LAN-Partie

func _host_laden() -> void:
	var lobby := await _setup_menu()
	if not await _open_and_fill(lobby):
		return
	var world := await _start_and_wait(lobby)
	if world == null:
		return
	await _game_checks(world)
	await _wait(25.0)
	var styles := {}
	for pid in world.ai_state:
		styles[int(pid)] = String(world.ai_state[pid].get("style", ""))
	var levels := {}
	for pid in styles:
		levels[pid] = world._ai_difficulty(pid)
	var teams := {}
	for pid in world.players:
		teams[int(pid)] = int(world.players[pid].get("team", 0))
	var path := SaveGame.write(world, "mp-test")
	_check("Spielstand geschrieben", path != "")
	var problem: String = Net.load_game(path)
	_check("Spielstand im LAN geladen", problem == "", problem)
	var old_id := world.get_instance_id()
	var loaded := await _until(func(): return _world() != null and _world().get_instance_id() != old_id, 180.0)
	_check("Welt neu aufgebaut", loaded)
	if loaded:
		var again := _world()
		await _wait(3.0)
		var styles_ok := true
		var levels_ok := true
		var teams_ok := true
		for pid in styles:
			if String(again.ai_state.get(pid, {}).get("style", "")) != String(styles[pid]):
				styles_ok = false
			if again._ai_difficulty(pid) != String(levels[pid]):
				levels_ok = false
		for pid in teams:
			if int(again.players.get(pid, {}).get("team", -1)) != int(teams[pid]):
				teams_ok = false
		_check("nach dem Laden: Spielstile der Computer", styles_ok, styles)
		_check("nach dem Laden: KI-Stufen", levels_ok, levels)
		_check("nach dem Laden: Teams", teams_ok, teams)
		_check("nach dem Laden: Computer haben KI-Zustand", styles.keys().all(func(pid): return again.ai_state.has(pid)))
		_signature(again)
		await _shot("geladen")
		await _play_checks(again, 15.0)
	SaveGame.remove(path)
	await _until(func(): return multiplayer.get_peers().is_empty(), 150.0)


func _client_laden() -> void:
	var lobby := await _join()
	if lobby == null:
		return
	_keep_ready()
	var started := await _until(func(): return _world() != null, 200.0)
	_check("Partie gestartet", started)
	if not started:
		return
	await _until(func(): return _world() != null and _world().players.size() >= 4, 90.0)
	var first_id := _world().get_instance_id()
	_signature(_world())
	var reloaded := await _until(func(): return _world() != null and _world().get_instance_id() != first_id, 200.0)
	_check("geladene Partie kommt beim Mitspieler an", reloaded)
	if reloaded:
		await _wait(3.0)
		_signature(_world())
		_check("Mitspieler kennt alle 4 Spieler", _world().players.size() == 4)
		await _shot("geladen")
		await _wait(12.0)


# ---------------------------------------------------------------- Fall "wieder": Abbruch, KI-Uebernahme, Wiedereinstieg, Gastgeber weg

func _owned(world: Node, pid: int) -> Array:
	var ids: Array = world.entities.keys().filter(func(i): return int(world.entities[i].get("owner", -1)) == pid)
	ids.sort()
	return ids


func _host_wieder() -> void:
	var lobby := await _setup_menu()
	if not await _open_and_fill(lobby):
		return
	var world := await _start_and_wait(lobby)
	if world == null:
		return
	await _game_checks(world)
	_check("Verbuendetenschaden aus der Lobby in der Partie", String(world.config.get("friendly_fire", "")) == "reduced", world.config.get("friendly_fire"))
	var guest := 0
	for pid in world.players:
		if int(pid) != 1 and not bool(world.players[pid].get("ai", false)):
			guest = int(pid)
	var team := int(world.players[guest].get("team", -1))
	if case_name == "wiederaus":
		await _host_spectator(world, guest)
		return
	# [45]/[46] Der Mitspieler bricht die Verbindung ab: Volk bleibt, Computer uebernimmt sofort (Einstellung ai_now)
	var dropped := await _until(func(): return bool(world.players.get(guest, {}).get("dropped", false)), 90.0)
	_check("[45] Verbindungsabbruch waehrend der Partie erkannt", dropped)
	var kept := _owned(world, guest).size()
	var taken := await _until(func(): return bool(world.players[guest].get("ai", false)), 10.0)
	_check("[46] Computer uebernimmt das Volk sofort", taken and bool(world.players[guest].get("ai_temp", false)))
	_check("[45] Einheiten, Team und Rohstoffe bleiben erhalten, keine Niederlage", kept > 0 and int(world.players[guest]["team"]) == team
		and not bool(world.players[guest].get("out", false)) and world.players[guest].has("food"), [kept, team])
	_check("[46] Computer nutzt den Spielstand (keine neue Basis)", world.ai_state.has(guest) and _owned(world, guest).filter(func(i): return String(world.entities[i].get("type", "")) in ["settlement", "town_center", "capitol"]).size() <= 1)
	if case_name == "wiederende":
		# Ergebnis gezielt waehrend der Abwesenheit erzeugen.
		var verdict := {"state": "won", "winners": [1, guest]}
		world._show_game_end(preload("res://scripts/game/game_end.gd").summary(world, verdict))
	await _shot("getrennt")
	# [47] Wiedereinstieg mit der Kennung
	var back := await _until(func(): return not bool(world.players[guest].get("dropped", false)), 150.0)
	_check("[47] Mitspieler wieder im Spiel", back)
	if case_name != "wiederende":
		# Waehrend er laedt, steht die Partie; danach laeuft sie von selbst weiter
		_check("[47] Partie steht, solange er laedt", world.net_paused and world.takeover.loading.has(guest))
		var stopped := float(world.match_time)
		var loaded := await _until(func(): return not world.takeover.loading.has(guest), 90.0)
		_check("[47] Fertigmeldung kommt an, die Spielzeit stand so lange still", loaded and float(world.match_time) - stopped < 0.5, float(world.match_time) - stopped)
		await _wait(1.0)
		_check("[47] danach geht es von selbst weiter", not world.net_paused and float(world.match_time) > stopped)
	_check("[47] Computersteuerung beendet", not bool(world.players[guest].get("ai", false)) and not world.players[guest].has("ai_temp"))
	_check("[47] Wiedereinsteiger hat seine alte Spielernummer", Net.aliases.values().has(guest), Net.aliases)
	if case_name == "wiederende":
		await _until(func(): return multiplayer.get_peers().is_empty(), 80.0)
		return
	var first: int = (_owned(world, guest).filter(func(i): return String(world.entities[i].get("kind", "")) == "unit") + [0])[0]
	var steered := await _until(func(): return world.entities.has(first) and String(world.entities[first].get("state", "")) == "move", 40.0)
	_check("[47] Wiedereinsteiger steuert sein altes Volk", steered, world.entities.get(first, {}).get("state"))
	print("T EIGENE host %d %d" % [guest, _owned(world, guest).size()])
	await _shot("wieder")
	await _wait(6.0)
	# [48] Danach faellt der Gastgeber aus (Fenster schliesst sich)
	print("T Gastgeber beendet jetzt")


func _client_wieder() -> void:
	var lobby := await _join()
	if lobby == null:
		return
	_keep_ready()
	var started := await _until(func(): return _world() != null, 200.0)
	if not started:
		_check("Partie beim Mitspieler gestartet", false)
		return
	var world := _world()
	await _until(func(): return is_instance_valid(world) and world.players.has(world.local_id), 90.0)
	await _wait(12.0)
	var me := int(world.local_id)
	if case_name == "wiederaus":
		await _client_spectator(world, me)
		return
	var mine := _owned(world, me).size()
	_check("Rejoin-Kennung vom Gastgeber erhalten", String(Net.rejoin.get("token", "")).length() == 32 and int(Net.rejoin.get("pid", 0)) == me)
	print("T Mitspieler trennt sich jetzt")
	Net.leave_session()
	var menu := await _until(func(): return _lobby() != null and _world() == null, 30.0)
	_check("zurueck im Menue", menu)
	await _wait(10.0)
	lobby = _lobby()
	lobby.ip_edit.text = "127.0.0.1"
	lobby._on_join_pressed()
	var again := await _until(func(): return _world() != null and _world().players.has(_world().local_id) and _world().entities.size() > 10, 180.0)
	_check("[47] Wiedereinstieg: Welt uebertragen", again)
	if not again:
		return
	world = _world()
	await _wait(4.0)
	_check("[47] alte Spielernummer wieder in Gebrauch", int(world.local_id) == me, [world.local_id, me])
	if case_name == "wiederende":
		_check("Verpasstes Ergebnis nach Wiedereinstieg", world.game_over and world.game_result.get("winners", []).has(me))
		_check("Ergebnisfenster vorhanden", is_instance_valid(world.game_end_panel))
		await _shot("ergebnis")
		return
	var own := _owned(world, me)
	_check("[47] eigene Einheiten und Gebaeude da, keine doppelten", own.size() > 0 and absi(own.size() - mine) <= 6, [mine, own.size()])
	_check("[47] Team und Epoche erhalten", int(world.players[me].get("team", -1)) == 1 and int(world.players[me].get("epoch", 0)) >= 1)
	var units: Array = own.filter(func(i): return String(world.entities[i].get("kind", "")) == "unit")
	if not units.is_empty():
		var target: Vector3 = world.entities[units[0]]["pos"] + Vector3(6, 0, 6)
		world._order_move_rpc.rpc_id(1, [units[0]], target, false)
	await _shot("wieder")
	# [48] Gastgeber faellt aus: verstaendliche Meldung und zurueck ins Menue
	var gone := await _until(func(): return not Net.in_lan() and _world() == null and _lobby() != null, 120.0)
	_check("[48] Ausfall des Gastgebers: zurueck im Menue", gone)
	await _wait(1.0)
	var lobby_now := _lobby()
	var text: String = lobby_now.status_label.text if lobby_now != null else ""
	_check("[48] verstaendliche Meldung", text.contains("Gastgeber"), text)
	await _shot("gastgeber_weg")


# ---------------------------------------------------------------- Version 0.2: "ladeabbruch" und "kette"

func _world_count() -> int:
	"""Alle Weltinstanzen im Baum (auch noch nicht fertig aufgebaute)."""
	return get_tree().root.find_children("*", "", true, false).filter(func(n): return n is GameWorld and not n.is_queued_for_deletion()).size()


func _loading_count() -> int:
	var n := 0
	for node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if node.layer == 100 and node.get_script() != null and String(node.get_script().resource_path).ends_with("loading_screen.gd"):
			n += 1
	return n


func _raw_world() -> Node:
	var main := get_tree().current_scene
	if main == null or main.get("world") == null or not is_instance_valid(main.world):
		return null
	return main.world


func _host_ladeabbruch() -> void:
	var lobby := await _setup_menu()
	if not await _open_and_fill(lobby):
		return
	var world := await _start_and_wait(lobby)
	if world == null:
		return
	var guest := _guest_of(world)
	await _wait(12.0)
	var path := SaveGame.write(world, "mp-test-ladeabbruch")
	_check("Spielstand geschrieben", path != "")
	var old_id := world.get_instance_id()
	print("T Gastgeber laedt jetzt")
	_check("Laden angenommen", Net.load_game(path) == "")
	var loaded := await _until(func(): return _world() != null and _world().get_instance_id() != old_id, 180.0)
	_check("Gastgeber: geladene Welt fertig trotz Abbruch des Mitspielers", loaded)
	if not loaded:
		SaveGame.remove(path)
		return
	world = _world()
	await _wait(2.0)
	_check("Gastgeber: genau eine Welt, kein Ladebildschirm", _world_count() == 1 and _loading_count() == 0, [_world_count(), _loading_count()])
	var dropped := await _until(func(): return bool(world.players.get(guest, {}).get("dropped", false)) or not multiplayer.get_peers().size(), 60.0)
	_check("Gastgeber: Abbruch beim Laden erkannt (Platz getrennt)", dropped, world.players.get(guest, {}).get("dropped"))
	var back := await _until(func(): return not bool(world.players.get(guest, {}).get("dropped", false)) and multiplayer.get_peers().size() == 1, 150.0)
	_check("Gastgeber: Mitspieler nach Ladeabbruch wieder im Spiel", back)
	_check("Gastgeber: alte Spielernummer zugeordnet", Net.aliases.values().has(guest), Net.aliases)
	await _shot("wieder")
	SaveGame.remove(path)
	await _until(func(): return multiplayer.get_peers().is_empty(), 120.0)


func _client_ladeabbruch() -> void:
	var lobby := await _join()
	if lobby == null:
		return
	_keep_ready()
	var started := await _until(func(): return _world() != null, 200.0)
	if not started:
		_check("Partie beim Mitspieler gestartet", false)
		return
	var me := int(_world().local_id)
	var first_id := _world().get_instance_id()
	# Jedes Bild pruefen: sobald die neue Welt (noch im Aufbau) da ist, Verbindung trennen
	var during := false
	var deadline := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var raw := _raw_world()
		if (raw != null and raw.get_instance_id() != first_id and not raw.setup_done) or (_loading_count() > 0 and raw != null and raw.get_instance_id() != first_id):
			during = true
			break
		if raw != null and raw.get_instance_id() != first_id and raw.setup_done:
			break
	_check("Trennung waehrend des Ladens (Welt noch im Aufbau)", during)
	print("T Mitspieler trennt sich waehrend des Ladens")
	Net.leave_session()
	var menu := await _until(func(): return _lobby() != null and _raw_world() == null, 30.0)
	await _wait(2.0)
	_check("zurueck im Menue", menu)
	_check("keine Weltinstanz und kein Ladebildschirm uebrig", _world_count() == 0 and _loading_count() == 0, [_world_count(), _loading_count()])
	var status: String = _lobby().status_label.text if _lobby() != null else ""
	print("T MESSUNG Meldung nach Ladeabbruch: '%s'" % status)
	_check("keine irrefuehrende Meldung (kein Gastgeber-Ausfall)", not status.contains("Gastgeber"), status)
	await _shot("menue")
	await _wait(6.0)
	lobby = _lobby()
	lobby.ip_edit.text = "127.0.0.1"
	lobby._on_join_pressed()
	var again := await _until(func(): return _world() != null and _world().players.has(_world().local_id) and _world().entities.size() > 10, 180.0)
	_check("Wiedereinstieg nach Ladeabbruch", again)
	if again:
		await _wait(3.0)
		_check("alte Spielernummer", int(_world().local_id) == me, [_world().local_id, me])
		_check("genau eine Welt", _world_count() == 1, _world_count())
		await _shot("wieder")
		await _wait(4.0)
	Net.leave_session()
	await _until(func(): return _lobby() != null and _raw_world() == null, 30.0)


const KETTE_RUNDEN := 5


func _host_kette() -> void:
	var lobby := await _setup_menu()
	if not await _open_and_fill(lobby):
		return
	var world := await _start_and_wait(lobby)
	if world == null:
		return
	var guest := _guest_of(world)
	var players0: int = world.players.size()
	var nodes0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans0 := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var rounds := 0
	for k in KETTE_RUNDEN:
		var dropped := await _until(func(): return bool(world.players.get(guest, {}).get("dropped", false)), 90.0)
		var back := dropped and await _until(func(): return not bool(world.players.get(guest, {}).get("dropped", false)), 150.0)
		if back:
			rounds += 1
		print("T MESSUNG Kette Gastgeber Runde %d: getrennt=%s zurueck=%s Spieler=%d Kennungen=%d Knoten=%d verwaist=%d" % [k + 1, dropped, back,
			world.players.size(), Net.aliases.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
		if not back:
			break
	_check("Gastgeber: %d Trennungen und Wiedereinstiege erkannt" % KETTE_RUNDEN, rounds == KETTE_RUNDEN, rounds)
	_check("Gastgeber: keine zusaetzlichen Spieler", world.players.size() == players0, [players0, world.players.size()])
	_check("Gastgeber: genau eine Kennungszuordnung", Net.aliases.size() == 1 and Net.aliases.values().has(guest), Net.aliases)
	_check("Gastgeber: genau eine Welt", _world_count() == 1, _world_count())
	var orphans1 := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	_check("Gastgeber: verwaiste Knoten nicht gewachsen", orphans1 <= orphans0 + 20, [orphans0, orphans1])
	print("T MESSUNG Kette Gastgeber Knoten %d -> %d" % [nodes0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	await _until(func(): return multiplayer.get_peers().is_empty(), 120.0)


func _client_kette() -> void:
	var lobby := await _join()
	if lobby == null:
		return
	_keep_ready()
	var started := await _until(func(): return _world() != null, 200.0)
	if not started:
		_check("Partie beim Mitspieler gestartet", false)
		return
	var me := int(_world().local_id)
	await _wait(8.0)
	var orphans0 := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var mem0 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var ok_rounds := 0
	for k in KETTE_RUNDEN:
		Net.leave_session()
		var menu := await _until(func(): return _lobby() != null and _raw_world() == null, 30.0)
		await _wait(3.0)
		var status: String = _lobby().status_label.text if _lobby() != null else ""
		var clean := _world_count() == 0 and _loading_count() == 0
		lobby = _lobby()
		lobby.ip_edit.text = "127.0.0.1"
		var asked := Time.get_ticks_msec()
		lobby._on_join_pressed()
		var again := await _until(func(): return _world() != null and _world().players.has(_world().local_id) and _world().entities.size() > 10, 120.0)
		var took := float(Time.get_ticks_msec() - asked) / 1000.0
		await _wait(4.0)
		var same := again and int(_world().local_id) == me and _world_count() == 1
		print("T MESSUNG Kette Mitspieler Runde %d: Menue=%s sauber=%s Meldung='%s' wieder=%s (%.2f s) Nummer gleich=%s Welten=%d verwaist=%d Speicher=%.0f MB" % [k + 1, menu, clean, status, again, took,
			same, _world_count(), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
		if menu and clean and same and not status.contains("Gastgeber"):
			ok_rounds += 1
		else:
			break
		await _wait(4.0)
	_check("Mitspieler: %d Runden Trennen/Wiedereinstieg sauber" % KETTE_RUNDEN, ok_rounds == KETTE_RUNDEN, ok_rounds)
	var orphans1 := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var mem1 := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	_check("Mitspieler: verwaiste Knoten nicht gewachsen", orphans1 <= orphans0 + 20, [orphans0, orphans1])
	_check("Mitspieler: Speicher nach %d Runden stabil (+ hoechstens 15 %%)" % KETTE_RUNDEN, mem1 <= mem0 * 1.15, [snappedf(mem0, 0.1), snappedf(mem1, 0.1)])
	await _shot("ende")
	Net.leave_session()
	await _until(func(): return _lobby() != null and _raw_world() == null, 30.0)


# ---------------------------------------------------------------- Fall "wiederaus": ausgeschiedener Zuschauer kehrt zurueck

func _host_spectator(world: Node, guest: int) -> void:
	# Alles des Gasts zerstoeren: der Gastgeber (gleiches Team) kaempft weiter
	var gone: Array = _owned(world, guest)
	for id in gone:
		world.entities[id]["hp"] = 0
	world._collect_dead(gone, false)
	var out := await _until(func(): return bool(world.players[guest].get("out", false)), 20.0)
	_check("[Zuschauer] Gast ausgeschieden, Partie laeuft weiter", out and not world.game_over)
	var dropped := await _until(func(): return bool(world.players.get(guest, {}).get("dropped", false)), 120.0)
	_check("[Zuschauer] Trennung des Zuschauers erkannt", dropped)
	await _wait(2.0)
	_check("[Zuschauer] keine KI-Uebernahme fuer den Zuschauer", not bool(world.players[guest].get("ai", false)) and not world.players[guest].has("ai_temp"))
	_check("[Zuschauer] Partie nicht angehalten", not world.net_paused)
	var back := await _until(func(): return not bool(world.players[guest].get("dropped", false)), 150.0)
	_check("[Zuschauer] Zuschauer wieder verbunden", back)
	_check("[Zuschauer] bleibt ausgeschieden, Partie laeuft", bool(world.players[guest].get("out", false)) and not world.game_over)
	await _shot("zuschauer")
	await _wait(14.0)
	print("T Gastgeber beendet jetzt")


func _client_spectator(world: Node, me: int) -> void:
	var out := await _until(func(): return bool(world.players.get(me, {}).get("out", false)), 40.0)
	_check("[Zuschauer] Ausscheiden kommt beim Gast an", out)
	var panel_ok := await _until(func(): return world.game_end_panel != null and is_instance_valid(world.game_end_panel), 10.0)
	_check("[Zuschauer] Hinweis 'Dein Team kaempft weiter' sichtbar", panel_ok)
	await _shot("ausgeschieden")
	Net.leave_session()
	await _until(func(): return _lobby() != null and _world() == null, 30.0)
	await _wait(8.0)
	var lobby := _lobby()
	lobby.ip_edit.text = "127.0.0.1"
	lobby._on_join_pressed()
	var again := await _until(func(): return _world() != null and _world().players.has(_world().local_id) and _world().entities.size() > 10, 180.0)
	_check("[Zuschauer] Wiedereinstieg als Zuschauer: Welt uebertragen", again)
	if not again:
		return
	world = _world()
	var told := await _until(func(): return world.game_end_panel != null and is_instance_valid(world.game_end_panel), 15.0)
	_check("[Zuschauer] alte Nummer, weiterhin ausgeschieden", int(world.local_id) == me and bool(world.players[me].get("out", false)), [world.local_id, me])
	_check("[Zuschauer] Zuschauerhinweis erneut, kein Spielende", told and not world.game_over)
	_check("[Zuschauer] keine eigenen Einheiten", _owned(world, me).is_empty())
	var ally_center: Vector3 = world._player_center(1)
	var cam: Vector3 = world.camera_rig.position
	_check("[Zuschauer] Kamera zeigt die Basis des aktiven Verbuendeten", Vector2(cam.x - ally_center.x, cam.z - ally_center.z).length() < 30.0, [cam, ally_center])
	var seen := await _until(func(): return world.fog == null or world.fog.is_cell_visible(ally_center), 6.0)
	_check("[Zuschauer] Gebiet des Verbuendeten sichtbar (geteilte Sicht)", seen)
	await _wait(5.0)
	_check("[Zuschauer] Partie laeuft fuer den Zuschauer weiter", world.entities.size() > 10)
	await _shot("zuschauer")
	await _until(func(): return not Net.in_lan(), 120.0)


# ---------------------------------------------------------------- Fall "allein": Einzelspiel mit KI-Verbuendeten

func _host_allein() -> void:
	var lobby := await _setup_menu()
	_check("Einzelspiel: Start moeglich", Net.start_problem() == "", Net.start_problem())
	lobby._on_skirmish_pressed()
	var started := await _until(func(): return _world() != null, 180.0)
	_check("Einzelspiel gestartet", started)
	if not started:
		return
	var world := _world()
	await _game_checks(world)
	_check("KI-Verbuendeter ist verbuendet", world._is_ally(1, 2) and not world._is_ally(1, 3) and world._is_enemy(2, 3))
	Engine.time_scale = 3.0
	await _wait(8.0)
	await _shot("spiel")
	await _play_checks(world, 60.0)
	Engine.time_scale = 1.0


# ---------------------------------------------------------------- Mitspieler (allgemein)

func _join() -> Node:
	await _until(func(): return _lobby() != null, 20.0)
	var lobby := _lobby()
	await _wait(2.5 + (1.0 if role == "c2" else 0.0))
	lobby.name_edit.text = "Mitspieler " + role.trim_prefix("c")
	Net.update_local_player(lobby.name_edit.text)
	lobby._on_join_pressed()
	var seated := await _until(func(): return Net.my_slot() >= 0, 40.0)
	_check("Platz erhalten", seated)
	return lobby if seated else null


func _keep_ready() -> void:
	"""Bereit melden, auch nachdem der Gastgeber etwas am eigenen Platz geaendert hat."""
	while _world() == null and Net.in_lan() and not done:
		var me := Net.my_slot()
		if me >= 0 and not bool(Net.slots[me].get("ready", false)) and Net.countdown < 0.0:
			Net.request_slot(me, "ready", true)
		await _wait(1.0)


func _client_generic() -> void:
	var lobby := await _join()
	if lobby == null:
		return
	_keep_ready()
	await _in_game()


func _in_game() -> void:
	var started := await _until(func(): return _world() != null, 200.0)
	_check("Partie beim Mitspieler gestartet", started)
	if not started:
		return
	var world := _world()
	# Spielerdaten kommen vom Gastgeber, sobald dessen Welt fertig ist (der baut meist laenger)
	var filled := await _until(func(): return is_instance_valid(world) and world.players.has(world.local_id), 90.0)
	_check("Spielerdaten vom Gastgeber erhalten", filled)
	await _wait(2.0)
	var expect := 1 + int(spec.get("clients", 0)) + (spec.get("ai", []) as Array).size()
	_check("Mitspieler kennt %d Spieler" % expect, world.players.size() == expect, world.players.keys())
	_check("keine KI-Berechnung beim Mitspieler", world.ai_state.is_empty() or not Net.is_host, world.ai_state.keys())
	var peers: Dictionary = world.config.get("peers", {})
	_check("eigene Teamangabe stimmt", int(world.players.get(world.local_id, {}).get("team", -1)) == int(peers.get(world.local_id, {}).get("team", -2)))
	_signature(world)
	await _wait(16.0)
	await _shot("spiel")
	_check("Mitspieler sieht Einheiten", world.entities.size() > 10, world.entities.size())
	_check_shared_sight(world)
	await _wait(8.0)


# ---------------------------------------------------------------- Phase 2: Bildzeiten im sichtbaren Fenster

var frame_times: PackedFloat32Array = PackedFloat32Array()
var frame_sampling := false


func _process(delta: float) -> void:
	if frame_sampling:
		frame_times.append(delta)


func _frames_start() -> void:
	frame_times.clear()
	frame_sampling = true


func _frames_report(label: String) -> Dictionary:
	"""Mittlere Bildrate, 1-%-Tief, 95./99. Perzentil der Bildzeit (im gezeichneten Fenster gemessen)."""
	frame_sampling = false
	if frame_times.size() < 10:
		return {}
	var sorted := Array(frame_times)
	sorted.sort()
	var total := 0.0
	for value in sorted:
		total += value
	var mean := total / sorted.size()
	var worst := sorted.slice(int(sorted.size() * 0.99))
	var low := 0.0
	for value in worst:
		low += value
	low /= maxf(1.0, worst.size())
	var result := {"fps": snappedf(1.0 / mean, 0.1), "low1": snappedf(1.0 / low, 0.1),
		"ms": snappedf(mean * 1000.0, 0.01), "p95": snappedf(float(sorted[int(sorted.size() * 0.95)]) * 1000.0, 0.01),
		"p99": snappedf(float(sorted[int(sorted.size() * 0.99)]) * 1000.0, 0.01), "bilder": sorted.size()}
	print("T LEISTUNG [", case_name, ":", role, "] ", label, " ", result)
	return result


# ---------------------------------------------------------------- Phase 2: KI-Uebernahme nach 60 s (ueber60) und Rueckkehr nach 15 s (ueber15)

func _guest_of(world: Node) -> int:
	for pid in world.players:
		if int(pid) != 1 and not bool(world.players[pid].get("ai", false)):
			return int(pid)
	return 0


func _bases(world: Node, pid: int) -> int:
	return _owned(world, pid).filter(func(i): return String(world.entities[i].get("type", "")) in ["settlement", "town_center", "capitol"]).size()


func _host_ueber() -> void:
	var lobby := await _setup_menu()
	if not await _open_and_fill(lobby):
		return
	var world := await _start_and_wait(lobby)
	if world == null:
		return
	_check("[023] Einstellung 'KI nach 60 s' in der Partie", String(world.config.get("drop_rule", "")) == "ai_60", world.config.get("drop_rule"))
	var guest := _guest_of(world)
	var team := int(world.players[guest].get("team", -1))
	var dropped := await _until(func(): return bool(world.players.get(guest, {}).get("dropped", false)), 120.0)
	_check("[021] Verbindungsabbruch erkannt", dropped)
	if not dropped:
		return
	var t0 := Time.get_ticks_msec()
	var kept := _owned(world, guest).size()
	var bases := _bases(world, guest)
	var food := int(world.players[guest].get("food", 0))
	var since := func() -> float: return float(Time.get_ticks_msec() - t0) / 1000.0
	if case_name == "ueber15":
		await _until(func(): return not bool(world.players[guest].get("dropped", false)), 60.0)
		var back_at: float = since.call()
		_check("[024] Rueckkehr vor Ablauf (nach etwa 15 s)", back_at < 55.0, snappedf(back_at, 0.1))
		_check("[024] Kein Countdown mehr nach der Rueckkehr", not world.takeover.waiting.has(guest), world.takeover.waiting)
		await _until(func(): return since.call() >= 66.0, 70.0)
		_check("[024] Auch nach 66 s keine KI-Uebernahme", not bool(world.players[guest].get("ai", false)) and not world.players[guest].has("ai_temp"))
		await _shot("zurueck")
		await _until(func(): return multiplayer.get_peers().is_empty(), 120.0)
		return
	var marks := [10.0, 30.0, 59.0]
	for mark in marks:
		await _until(func(): return since.call() >= mark, mark + 5.0)
		var left := float(world.takeover.waiting.get(guest, -1.0))
		_check("[023] nach %d s: noch keine KI, Countdown %.1f s" % [int(mark), left], not bool(world.players[guest].get("ai", false)) and left > 0.0 and absf(left - (60.0 - since.call())) < 2.0, snappedf(since.call(), 0.1))
		if mark == 30.0:
			await _shot("countdown")
	var taken := await _until(func(): return bool(world.players[guest].get("ai", false)), 8.0)
	var at: float = since.call()
	_check("[023] KI uebernimmt nach etwa 60 s (Echtzeit)", taken and at >= 59.0 and at <= 62.5, snappedf(at, 0.1))
	await _until(func(): return since.call() >= 65.0, 8.0)
	_check("[023] nach 65 s: KI aktiv, Einheiten/Team/Rohstoffe erhalten, keine neue Basis",
		bool(world.players[guest].get("ai_temp", false)) and int(world.players[guest]["team"]) == team and _bases(world, guest) <= bases
		and _owned(world, guest).size() >= kept - 3 and world.players[guest].has("food"), [kept, _owned(world, guest).size(), bases, food, int(world.players[guest].get("food", 0))])
	await _shot("uebernommen")
	var back := await _until(func(): return not bool(world.players[guest].get("dropped", false)), 150.0)
	_check("[025] Rueckkehr nach der KI-Uebernahme", back)
	await _wait(1.0)
	_check("[025] KI-Steuerung beendet, keine konkurrierenden Befehle", not bool(world.players[guest].get("ai", false)) and not world.players[guest].has("ai_temp"))
	_check("[025] Alte Spielernummer", Net.aliases.values().has(guest), Net.aliases)
	await _shot("zurueck")
	await _until(func(): return multiplayer.get_peers().is_empty(), 120.0)


func _client_ueber() -> void:
	var lobby := await _join()
	if lobby == null:
		return
	_keep_ready()
	var started := await _until(func(): return _world() != null, 200.0)
	if not started:
		_check("Partie beim Mitspieler gestartet", false)
		return
	var world := _world()
	await _until(func(): return is_instance_valid(world) and world.players.has(world.local_id), 90.0)
	await _wait(12.0)
	var me := int(world.local_id)
	var mine := _owned(world, me).size()
	print("T Mitspieler trennt sich jetzt")
	Net.leave_session()
	await _until(func(): return _lobby() != null and _world() == null, 30.0)
	await _wait(15.0 if case_name == "ueber15" else 75.0)
	lobby = _lobby()
	lobby.ip_edit.text = "127.0.0.1"
	var asked := Time.get_ticks_msec()
	lobby._on_join_pressed()
	var again := await _until(func(): return _world() != null and _world().players.has(_world().local_id) and _world().entities.size() > 10, 120.0)
	_check("Wiedereinstieg: Welt uebertragen", again)
	if not again:
		return
	print("T MESSUNG Wiedereinstieg bis Welt sichtbar %.2f s" % (float(Time.get_ticks_msec() - asked) / 1000.0))
	world = _world()
	await _wait(3.0)
	_check("alte Spielernummer wieder in Gebrauch", int(world.local_id) == me, [world.local_id, me])
	var own := _owned(world, me)
	_check("eigene Einheiten und Gebaeude da, keine doppelten", own.size() > 0 and own.size() <= mine + 6, [mine, own.size()])
	var units: Array = own.filter(func(i): return String(world.entities[i].get("kind", "")) == "unit")
	if not units.is_empty():
		world._order_move(units.slice(0, 1), world.entities[units[0]]["pos"] + Vector3(5, 0, 5))
		var moved := await _until(func(): return world.entities.has(units[0]) and String(world.entities[units[0]].get("state", "")) == "move", 10.0)
		_check("Befehl nach Rueckkehr kommt an", moved)
	await _shot("zurueck")
	await _wait(5.0)


# ---------------------------------------------------------------- Phase 2: automatische Pause bei Verbindungsabbruch (Gastgeber + 2 Mitspieler)

func _frozen(world: Node) -> Dictionary:
	var positions := {}
	for id in world.entities:
		var e: Dictionary = world.entities[id]
		if String(e.get("kind", "")) == "unit":
			positions[id] = (e["pos"] as Vector3).snapped(Vector3(0.01, 0.01, 0.01))
	var stock := {}
	for pid in world.players:
		var p: Dictionary = world.players[pid]
		stock[pid] = [int(p.get("food", 0)), int(p.get("wood", 0)), int(p.get("gold", 0)), int(p.get("stone", 0)), float(p.get("advancing", 0.0))]
	var queues := {}
	for id in world.entities:
		var e: Dictionary = world.entities[id]
		if e.has("queue_time"):
			queues[id] = snappedf(float(e.get("queue_time", 0.0)), 0.01)
	return {"pos": positions, "stock": stock, "queues": queues, "count": world.entities.size()}


func _host_pause() -> void:
	var lobby := await _setup_menu()
	if not await _open_and_fill(lobby):
		return
	var world := await _start_and_wait(lobby)
	if world == null:
		return
	var leaver := 0
	for pid in world.players:
		if int(pid) != 1 and not bool(world.players[pid].get("ai", false)) and int(world.players[pid].get("team", 0)) == 1:
			leaver = int(pid)
	var dropped := await _until(func(): return bool(world.players.get(leaver, {}).get("dropped", false)), 120.0)
	_check("[026] Abbruch erkannt", dropped)
	await _wait(0.5)
	_check("[026] Gastgeber pausiert automatisch", world.net_paused)
	var before := _frozen(world)
	await _wait(6.0)
	var after := _frozen(world)
	_check("[026] Waehrend der Pause: keine Bewegung, Produktion, Forschung, Rohstoffe", before == after,
		[before["count"], after["count"], before["stock"] == after["stock"], before["pos"] == after["pos"], before["queues"] == after["queues"]])
	_check("[026] KI-Uebernahme wartet (Pause statt KI)", not bool(world.players[leaver].get("ai", false)))
	await _shot("pause")
	var back := await _until(func(): return not bool(world.players[leaver].get("dropped", false)), 150.0)
	_check("[026] Wiedereinstieg waehrend der Pause (Netz arbeitet weiter)", back)
	_check("[026] Pause bleibt, bis der Rueckkehrer geladen hat", world.net_paused and world.takeover.loading.has(leaver))
	var clock_before := float(world.match_time)
	var resumed := await _until(func():
		if world.net_paused and float(world.match_time) == clock_before:
			return false
		return true, 90.0)
	_check("[026] Pause endet, wenn alle zurueck sind", resumed and not world.net_paused and world.takeover.loading.is_empty())
	var moving := _frozen(world)
	await _wait(5.0)
	_check("[026] Spiel laeuft danach weiter", _frozen(world)["pos"] != moving["pos"])
	await _shot("weiter")
	await _until(func(): return multiplayer.get_peers().is_empty(), 120.0)


func _client_pause() -> void:
	var lobby := await _join()
	if lobby == null:
		return
	_keep_ready()
	var started := await _until(func(): return _world() != null, 200.0)
	if not started:
		_check("Partie beim Mitspieler gestartet", false)
		return
	var world := _world()
	await _until(func(): return is_instance_valid(world) and world.players.has(world.local_id), 90.0)
	await _wait(14.0)
	if role == "c1":
		var me := int(world.local_id)
		print("T Mitspieler 1 trennt sich jetzt")
		Net.leave_session()
		await _until(func(): return _lobby() != null and _world() == null, 30.0)
		await _wait(20.0)
		lobby = _lobby()
		lobby.ip_edit.text = "127.0.0.1"
		lobby._on_join_pressed()
		var again := await _until(func(): return _world() != null and _world().players.has(_world().local_id) and _world().entities.size() > 10, 120.0)
		_check("Wiedereinstieg in die pausierte Partie", again)
		if again:
			_check("alte Spielernummer", int(_world().local_id) == me)
		await _wait(12.0)
		return
	# c2 bleibt verbunden: auch bei ihm muss alles stehen
	var paused := await _until(func(): return world.net_paused, 40.0)
	_check("[026] Auch beim anderen Mitspieler pausiert", paused)
	await _wait(1.5)
	var before := _frozen(world)
	await _wait(5.0)
	var after := _frozen(world)
	_check("[026] Beim Mitspieler steht alles still (Positionen, Rohstoffe)", before["pos"] == after["pos"] and before["stock"] == after["stock"], [before["count"], after["count"]])
	await _shot("pause")
	var resumed := await _until(func(): return not world.net_paused, 120.0)
	_check("[026] Pause endet auch beim Mitspieler", resumed)
	await _wait(8.0)


# ---------------------------------------------------------------- Phase 2: grosse Partien (last<N>): Massenschlacht, Abbruch, Wiedereinstieg, Speichern/Laden

func _last_count() -> int:
	return int(case_name.trim_prefix("last")) if case_name.trim_prefix("last").is_valid_int() else 250


# Beide Fenster laufen aus derselben Testkopie: so meldet der Mitspieler dem Gastgeber, dass er fertig ist
const LAST_READY := "res://last_mitspieler_fertig.txt"


func _host_last() -> void:
	var lobby := await _setup_menu()
	if not await _open_and_fill(lobby):
		return
	var world := await _start_and_wait(lobby)
	if world == null:
		return
	var want := _last_count()
	# Mitspielernummer gleich zu Beginn festhalten: nach dem Abbruch steht er als KI-Platz in der Liste
	var guest := _guest_of(world)
	var ids: Array = world._sorted_player_ids()
	var types := ["short_sword", "stinger_soldier", "panzer", "howitzer_cannon", "long_sword", "sherman"]
	var made := 0
	var center := Vector3.ZERO
	for pid in ids:
		world.players[pid]["epoch"] = maxi(int(world.players[pid].get("epoch", 1)), 12)
		world.players[pid]["pop_cap"] = 2000
	var per := ceili(float(want) / ids.size())
	for k in ids.size():
		var pid: int = ids[k]
		var home: Vector3 = world._player_center(pid)
		var front: Vector3 = home.lerp(center, 0.55)
		var side := ceili(sqrt(per))
		for n in per:
			var spot := front + Vector3((n % side - side * 0.5) * 2.2, 0.0, (n / side - side * 0.5) * 2.2)
			if world._terrain_height(spot.x, spot.z) < float(world.get_script().get_script_constant_map()["SEA_LEVEL"]) + 0.3:
				spot = home + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20))
			spot.y = world._terrain_height(spot.x, spot.z)
			world._create_unit(String(types[n % types.size()]), pid, spot)
			made += 1
	var units: int = world.entities.values().filter(func(e): return String(e.get("kind", "")) == "unit").size()
	_check("[%s] %d Einheiten bereitgestellt" % [case_name, want], units >= want, units)
	_frames_start()
	await _wait(5.0)
	_frames_report("nach Bereitstellung %d Einheiten" % units)
	# Alle Armeen per Angriffsbewegung zur Kartenmitte
	for pid in ids:
		var army: Array = _owned(world, pid).filter(func(i): return String(world.entities[i].get("kind", "")) == "unit" and String(world.entities[i].get("type", "")) != "citizen")
		world._apply_attack_move(pid, army, center)
	_frames_start()
	await _wait(15.0)
	var fight := _frames_report("Massenschlacht")
	print("T MESSUNG Objekte=%d Knoten=%d Speicher=%.0f MB" % [world.entities.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	await _shot("schlacht")
	_check("[%s] Mitspielernummer bekannt" % case_name, guest != 0, guest)
	if FileAccess.file_exists(LAST_READY):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LAST_READY))
	var dropped := await _until(func(): return bool(world.players.get(guest, {}).get("dropped", false)), 120.0)
	_check("[%s] Abbruch in der Massenschlacht erkannt" % case_name, dropped)
	var taken := await _until(func(): return bool(world.players[guest].get("ai", false)), 10.0)
	_check("[%s] KI uebernimmt (sofort)" % case_name, taken)
	var payload := var_to_bytes([world.nodes, world.entities, world.players]).size()
	print("T MESSUNG Vollstaendiger Zustand %d Bytes (%.1f KB), Objekte=%d, Rohstoffknoten=%d" % [payload, payload / 1024.0, world.entities.size(), world.nodes.size()])
	_frames_start()
	var back := await _until(func(): return not bool(world.players[guest].get("dropped", false)), 150.0)
	_check("[%s] Wiedereinstieg in die grosse Partie" % case_name, back)
	# Erst neu laden, wenn der Mitspieler seinen ersten Befehl geprueft hat: auf langsamen Rechnern
	# lief der Befehl sonst in die schon angehaltene Partie
	await _until(func(): return FileAccess.file_exists(LAST_READY), 60.0)
	await _wait(1.0)
	_frames_report("waehrend Wiedereinstieg und danach")
	print("T SYNCZAHL host %d" % world.entities.size())
	# Speichern und wieder laden (alle Teilnehmer). Version 0.2: Simulation anhalten, Stand merken und nach
	# dem Laden zum gleichen Simulationsstand Objekt fuer Objekt vergleichen (Kennung, Besitzer, Typ, Leben, Ort).
	world.paused = true
	await get_tree().process_frame
	var saved_state := _entity_digest(world)
	var path: String = SaveGame.write(world)
	var count_before: int = world.entities.size()
	var problem: String = Net.load_game(path)
	_check("[%s] Speichern und Laden" % case_name, problem == "", problem)
	# Nur die Kennung der alten Welt merken: eine Lambda, die die Welt selbst festhaelt, meldet nach deren Freigabe Fehler
	var old_world_id := world.get_instance_id()
	var reloaded := await _until(func(): return _world() != null and _world().get_instance_id() != old_world_id and _world().setup_done, 120.0)
	if reloaded:
		world = _world()
		# Direkt nach dem Laden zaehlen: danach laeuft die Schlacht weiter und Einheiten fallen
		var count_after: int = world.entities.size()
		_check("[%s] nach dem Laden gleiche Objektzahl" % case_name, absi(count_after - count_before) <= int(count_before * 0.02) + 3, [count_before, count_after])
		_compare_digest(saved_state, _entity_digest(world))
		await _wait(5.0)
		await _shot("geladen")
	SaveGame.remove(path)
	await _wait(10.0)
	print("T Gastgeber beendet jetzt")


func _entity_digest(w: Node) -> Dictionary:
	var out := {}
	for id in w.entities:
		var e: Dictionary = w.entities[id]
		out[int(id)] = [int(e.get("owner", -1)), String(e.get("type", "")), float(e.get("hp", 0.0)), e.get("pos", Vector3.ZERO)]
	return out


func _compare_digest(before: Dictionary, after: Dictionary) -> void:
	var missing: Array = before.keys().filter(func(k): return not after.has(k))
	var extra: Array = after.keys().filter(func(k): return not before.has(k))
	var owner_type := 0
	var hp := 0
	var pos := 0
	for id in before:
		if not after.has(id):
			continue
		var a: Array = before[id]
		var b: Array = after[id]
		if a[0] != b[0] or a[1] != b[1]:
			owner_type += 1
		if absf(float(a[2]) - float(b[2])) > 0.01:
			hp += 1
		if (a[3] as Vector3).distance_to(b[3]) > 0.6:
			pos += 1
	print("T MESSUNG [%s] Vergleich gespeichert/geladen: %d Objekte, fehlend %d, zusaetzlich %d, Besitz/Typ %d, Leben %d, Ort %d" % [case_name, before.size(), missing.size(), extra.size(), owner_type, hp, pos])
	_check("[%s] geladene Kennungen = gespeicherte Kennungen" % case_name, missing.is_empty() and extra.is_empty(), [missing.slice(0, 5), extra.slice(0, 5)])
	_check("[%s] Besitzer und Typ unveraendert" % case_name, owner_type == 0, owner_type)
	_check("[%s] Lebenspunkte und Orte gleich (zum gleichen Simulationsstand)" % case_name, hp == 0 and pos == 0, [hp, pos])


func _client_last() -> void:
	var lobby := await _join()
	if lobby == null:
		return
	_keep_ready()
	var started := await _until(func(): return _world() != null, 200.0)
	if not started:
		_check("Partie beim Mitspieler gestartet", false)
		return
	var world := _world()
	await _until(func(): return is_instance_valid(world) and world.players.has(world.local_id), 90.0)
	var want := _last_count()
	var big := await _until(func(): return world.entities.size() >= want, 90.0)
	_check("[%s] Mitspieler erhaelt alle Einheiten" % case_name, big, world.entities.size())
	_frames_start()
	await _wait(18.0)
	_frames_report("Massenschlacht beim Mitspieler")
	await _shot("schlacht")
	var me := int(world.local_id)
	print("T Mitspieler trennt sich jetzt")
	Net.leave_session()
	await _until(func(): return _lobby() != null and _world() == null, 30.0)
	await _wait(8.0)
	lobby = _lobby()
	lobby.ip_edit.text = "127.0.0.1"
	var asked := Time.get_ticks_msec()
	lobby._on_join_pressed()
	var again := await _until(func(): return _world() != null and _world().entities.size() >= want * 0.5, 180.0)
	var took := float(Time.get_ticks_msec() - asked) / 1000.0
	_check("[%s] Wiedereinstieg: grosse Welt uebertragen" % case_name, again, snappedf(took, 0.01))
	# Version 0.2: drei getrennte Zeiten. (1) Mindestobjektzahl (halbe Sollzahl) erreicht, (2) vollstaendiger
	# Zustand uebernommen (_send_full_state verarbeitet), (3) erster Befehl wirkt beim Gastgeber (Bewegung kommt
	# ueber die Momentaufnahme zurueck).
	print("T MESSUNG Wiedereinstieg bis Mindestobjektzahl (%d) %.2f s" % [int(want * 0.5), took])
	if not again:
		return
	world = _world()
	var old_world_id := world.get_instance_id()
	var full := await _until(func(): return _world() != null and int(_world().full_state_msec) > asked, 60.0)
	var full_s := float(int(_world().full_state_msec) - asked) / 1000.0 if full else -1.0
	_check("[%s] vollstaendiger Zustand nach Wiedereinstieg uebernommen" % case_name, full, snappedf(full_s, 0.01))
	print("T MESSUNG Wiedereinstieg bis vollstaendiger Zustand uebernommen %.2f s (Objekte %d)" % [full_s, world.entities.size()])
	var probe: Array = []
	for id in world.entities:
		if int(world.entities[id].get("owner", -1)) == int(world.local_id) and String(world.entities[id].get("kind", "")) == "unit" and String(world.entities[id].get("role", "")) != "air":
			probe.append(int(id))
	if not probe.is_empty():
		var pid_unit: int = probe[0]
		var from: Vector3 = world.entities[pid_unit]["pos"]
		world._order_move([pid_unit], from + Vector3(-6, 0, 6))
		var effective := await _until(func(): return _world() != null and _world().entities.has(pid_unit) and (_world().entities[pid_unit]["pos"] as Vector3).distance_to(from) > 0.8, 20.0)
		var cmd_s := float(Time.get_ticks_msec() - asked) / 1000.0
		_check("[%s] erster Befehl nach Wiedereinstieg wirkt beim Gastgeber" % case_name, effective, snappedf(cmd_s, 0.01))
		print("T MESSUNG Wiedereinstieg bis erster Befehl wirkt (Rueckmeldung ueber Momentaufnahme) %.2f s" % cmd_s)
	# Der Gastgeber laedt kurz danach neu; die alte Welt kann dabei schon freigegeben sein
	var current: Node = world if is_instance_valid(world) else _world()
	if current != null:
		_check("[%s] alte Spielernummer" % case_name, int(current.local_id) == me)
		var ids: Array = current.entities.keys()
		print("T SYNCZAHL gast %d" % ids.size())
		_check("[%s] keine doppelten Objekte" % case_name, ids.size() == current.entity_visuals.size() or absi(ids.size() - current.entity_visuals.size()) <= 3, [ids.size(), current.entity_visuals.size()])
	var ready_mark := FileAccess.open(LAST_READY, FileAccess.WRITE)
	ready_mark.store_line("fertig")
	ready_mark.close()
	var reloaded := await _until(func(): return _world() != null and _world().get_instance_id() != old_world_id and _world().setup_done, 120.0)
	_check("[%s] Laden kommt beim Mitspieler an" % case_name, reloaded)
	if reloaded:
		await _wait(6.0)
		# Nach Wiedereinstieg UND Laden muss der Gastgeber Befehle dieses Spielers noch zuordnen
		var fresh: Node = _world()
		var mine: Array = []
		for id in fresh.entities:
			if int(fresh.entities[id].get("owner", -1)) == int(fresh.local_id) and String(fresh.entities[id].get("kind", "")) == "unit" and String(fresh.entities[id].get("role", "")) != "air":
				mine.append(int(id))
		if mine.is_empty():
			_check("[%s] eigene Einheit nach dem Laden vorhanden" % case_name, false)
		else:
			var unit_id: int = mine[0]
			var start_pos: Vector3 = fresh.entities[unit_id]["pos"]
			fresh._order_move([unit_id], start_pos + Vector3(8, 0, 8))
			var moved := await _until(func(): return _world() != null and _world().entities.has(unit_id) and (_world().entities[unit_id]["pos"] as Vector3).distance_to(start_pos) > 1.0, 15.0)
			_check("[%s] Befehl nach Wiedereinstieg und Laden kommt beim Gastgeber an" % case_name, moved)
		await _shot("geladen")
	await _until(func(): return not Net.in_lan(), 60.0)


# ---------------------------------------------------------------- Version 0.1.5: Mehrspieler-Langlauf (lang30)

func _lang_minutes() -> float:
	return float(OS.get_environment("MP_LANG_MIN")) if OS.has_environment("MP_LANG_MIN") else 30.0


func _lang_sample(world: Node, minute: float, fps: Array) -> Dictionary:
	var sorted := fps.duplicate()
	sorted.sort()
	var values := {"minute": minute, "objekte": world.entities.size(), "knoten": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"verwaist": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"speicher_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"fps_median": sorted[sorted.size() / 2] if not sorted.is_empty() else 0.0, "fps_min": sorted[0] if not sorted.is_empty() else 0.0,
		"generation": int(world.snap_gen) if Net.is_host else int(world.snap_seen_gen)}
	# Wird die Berechnung, die Grafik oder der Rechner selbst langsamer?
	var times := lang_times.duplicate()
	times.sort()
	lang_times.clear()
	var states := {}
	for entity in world.entities.values():
		if entity.get("kind", "") == "unit":
			states[entity.get("state", "")] = int(states.get(entity.get("state", ""), 0)) + 1
	values.merge({"rechnen_ms": snappedf(times[times.size() / 2], 0.01) if not times.is_empty() else 0.0,
		"probe_ms": _speed_probe(), "zeichenaufrufe": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"dreiecke": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"bildspeicher_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"epochen": world.players.values().map(func(p): return int(p.get("epoch", 1))), "zustaende": states,
		"traeger": world.carrier_view.carriers.size(), "zoom": snappedf(world.camera_rig.position.y, 0.1)})
	print("T MESS lang30 ", role, " ", JSON.stringify(values))
	return values


var lang_times: Array = []


func _speed_probe() -> float:
	"""Immer dieselbe Rechenaufgabe: dauert sie laenger, ist der Rechner langsamer geworden, nicht das Spiel."""
	var best := INF
	for turn in 3:
		var began := Time.get_ticks_usec()
		var sum := 0.0
		for i in 60000:
			sum += sqrt(float(i)) * 0.5
		best = minf(best, (Time.get_ticks_usec() - began) / 1000.0)
	return snappedf(best, 0.01)


func _lang_run(world: Node) -> Array:
	"""Laeuft _lang_minutes() Echtzeit-Minuten, misst alle 5 Minuten."""
	var samples: Array = []
	var fps: Array = []
	var started := Time.get_ticks_msec()
	var next_mark := 0.0
	var total := _lang_minutes()
	while true:
		var minute := float(Time.get_ticks_msec() - started) / 60000.0
		if not is_instance_valid(world) or _world() != world:
			_check("Welt bleibt bestehen", false, "%.1f min" % minute)
			break
		if minute >= next_mark:
			samples.append(_lang_sample(world, next_mark, fps))
			fps.clear()
			next_mark += 5.0 if total >= 10.0 else 1.0
		if minute >= total or world.game_over:
			if world.game_over:
				print("T Partie entschieden bei %.1f min" % minute)
			break
		fps.append(Engine.get_frames_per_second())
		lang_times.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		await _wait(1.0)
	return samples


func _lang_evaluate(samples: Array) -> void:
	_check("Messpunkte", samples.size() >= 3, samples.size())
	if samples.size() < 2:
		return
	var first: Dictionary = samples[0]
	var last: Dictionary = samples[-1]
	_check("keine wachsende Zahl verwaister Knoten", samples.all(func(s): return int(s["verwaist"]) <= 5), samples.map(func(s): return s["verwaist"]))
	_check("Speicher waechst nicht ungebremst (< +60 %)", float(last["speicher_mb"]) <= float(first["speicher_mb"]) * 1.6, [first["speicher_mb"], last["speicher_mb"]])
	_check("Zustandsnummern steigen bis zum Ende", int(last["generation"]) > int(samples[-2]["generation"]), samples.map(func(s): return s["generation"]))


func _host_lang30() -> void:
	var lobby := await _setup_menu()
	if not await _open_and_fill(lobby):
		return
	var world := await _start_and_wait(lobby)
	if world == null:
		return
	await _wait(5.0)
	var samples := await _lang_run(world)
	_lang_evaluate(samples)
	_check("Mitspieler bis zum Ende verbunden", not multiplayer.get_peers().is_empty(), multiplayer.get_peers())
	await _shot("ende")
	await _until(func(): return multiplayer.get_peers().is_empty(), 150.0)


func _client_lang30() -> void:
	var lobby := await _join()
	if lobby == null:
		return
	_keep_ready()
	var started := await _until(func(): return _world() != null and _world().players.has(_world().local_id) and _world().entities.size() > 10, 240.0)
	_check("Partie beim Mitspieler gestartet", started)
	if not started:
		return
	var world := _world()
	var samples := await _lang_run(world)
	_lang_evaluate(samples)
	_check("Objekte beim Mitspieler am Ende vorhanden", is_instance_valid(world) and world.entities.size() > 10, world.entities.size() if is_instance_valid(world) else -1)
	await _shot("ende")
