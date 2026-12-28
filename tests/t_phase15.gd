extends Node
# Regressionstests Mehrspieler-Phase 1.5 (ohne Fenster, ein Prozess, Einzelspiel mit eingefuegten Spielern):
# A Teamlogik, B Verbuendetenschaden, C Teamsieg, D Speichern/Laden mit Neuzuordnung, F Stabilitaet und Messwerte.
# Nummern in den Meldungen ("[11]") entsprechen der Testliste im Bericht TESTBERICHT_MULTIPLAYER_PHASE_1_5.md.
# Testspielstaende heissen "phase15_test_*" und werden am Ende wieder geloescht.

const Teams := preload("res://scripts/game/teams.gd")
const SaveGame := preload("res://scripts/game/save_game.gd")
const PlayerRemap := preload("res://scripts/game/player_remap.gd")
const GameEnd := preload("res://scripts/game/game_end.gd")
const CombatRules := preload("res://scripts/game/combat_rules.gd")
const AiPlayer := preload("res://scripts/game/ai_player.gd")

var main: Node
var world: Node
var bad := 0
var me := 1
const ALLY := 41
const FOE := 42
var spot := Vector3.ZERO
var made: Array = []
var test_files: Array = []


func _ready() -> void:
	if get_tree().root.has_meta("phase15"):
		queue_free()
		return
	get_tree().root.set_meta("phase15", true)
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


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	await _wait(1.0)
	me = int(world.local_id)
	_setup_players()
	_team_logic()
	_damage_modes()
	_victory_rules()
	await _victory_in_world()
	await _saves()
	await _stability()
	for path in test_files:
		SaveGame.remove(path)
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()


# ---------------------------------------------------------------- Aufbau

func _setup_players() -> void:
	"""Zusaetzlich zum Einzelspiel: ein Verbuendeter (41) und ein Gegner (42), alle mit demselben Volk (gleiche Ruestung)."""
	var civ := String(world.players[me].get("civ", "germany"))
	for pid in [ALLY, FOE]:
		var entry: Dictionary = world.players[me].duplicate(true)
		entry["name"] = "Verbuendeter" if pid == ALLY else "Gegner"
		entry["ai"] = false
		world.players[pid] = entry
	world.players[me]["team"] = 3
	world.players[ALLY]["team"] = 3
	world.players[FOE]["team"] = 5
	for pid in world.players:
		world.players[pid]["civ"] = civ
		if int(pid) != me and int(pid) != ALLY and int(pid) != FOE:
			world.players[pid]["team"] = 5
	# Freies Gelaende ein Stueck von der eigenen Siedlung entfernt
	var center: Vector3 = world._player_center(me)
	for angle in range(0, 360, 20):
		var probe := center + Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(angle)) * 45.0
		if world._terrain_height(probe.x, probe.z) > world.SEA_LEVEL + 1.0 and world.navigation.is_walkable(probe):
			spot = probe
			break
	spot.y = world._terrain_height(spot.x, spot.z)
	_check("Testgelaende gefunden", spot != Vector3.ZERO, spot)


func _unit(type_id: String, owner: int, offset: Vector3, hp: int = 0) -> int:
	var pos := spot + offset
	pos.y = world._terrain_height(pos.x, pos.z)
	var id: int = world._create_unit(type_id, owner, pos)
	if hp > 0 and world.entities.has(id):
		world.entities[id]["hp"] = hp
		world.entities[id]["max_hp"] = hp
	made.append(id)
	return id


func _clear() -> void:
	var gone: Array = []
	for id in made:
		if world.entities.has(id):
			world.entities[id]["hp"] = 0
			gone.append(id)
	world._collect_dead(gone, false)
	made.clear()


func _hp(id: int) -> int:
	return int(world.entities.get(id, {}).get("hp", -1))


# ---------------------------------------------------------------- A Teamlogik

func _team_logic() -> void:
	_check("[A] Beziehungen self/ally/enemy/neutral", Teams.relation(world.players, me, me) == "self" and Teams.relation(world.players, me, ALLY) == "ally"
		and Teams.relation(world.players, me, FOE) == "enemy" and Teams.relation(world.players, me, -1) == "neutral")
	var mine := _unit("panzer", me, Vector3.ZERO)
	var friend := _unit("panzer", ALLY, Vector3(4, 0, 0))
	_check("[01] Verbuendete greifen sich nicht automatisch an", world._find_enemy(world.entities[mine], 30.0, []) != friend and world._find_enemy(world.entities[friend], 30.0, []) != mine)
	var foe := _unit("panzer", FOE, Vector3(9, 0, 0))
	_check("[01] Gegner wird gefunden", world._find_enemy(world.entities[mine], 30.0, []) == foe)
	world._apply_attack(me, [mine], friend)
	_check("[02] Direkter Angriff auf Verbuendeten wird verhindert", int(world.entities[mine].get("target_id", 0)) != friend, world.entities[mine].get("state"))
	_check("[02] Ziel Verbuendeter nicht angreifbar", not world._can_attack_target(world.entities[mine], world.entities[friend]))
	var tower: int = world._create_building("tower", ALLY, spot + Vector3(0, 0, 8), true)
	made.append(tower)
	if world.entities.has(tower) and float(world.entities[tower].get("attack", 0)) > 0.0:
		var aim: int = world._find_enemy(world.entities[tower], 40.0, [])
		_check("[03] Verbuendeter Turm zielt nicht auf Teammitglieder", aim != mine and aim != friend, aim)
	else:
		_check("[03] Turm hat Angriffswert", false, world.entities.get(tower, {}).get("type"))
	var flak := _unit("halftrack", ALLY, Vector3(-6, 0, 0))
	var plane := _unit("spitfire", me, Vector3(-6, 0, 4))
	_check("[04] Verbuendete Flugabwehr beschiesst keine eigenen Teamflugzeuge", not world._can_attack_target(world.entities[flak], world.entities[plane]))
	var enemy_plane := _unit("spitfire", FOE, Vector3(-6, 0, -4))
	_check("[04] Flugabwehr trifft gegnerische Flugzeuge", world._can_attack_target(world.entities[flak], world.entities[enemy_plane]))
	var water: Vector3 = world._nearest_water(spot)
	var ship_a: int = world._create_unit("frigate_world_war", me, water)
	var ship_b: int = world._create_unit("frigate_world_war", ALLY, water + Vector3(3, 0, 0))
	var sub: int = world._create_unit("u_boat", FOE, water + Vector3(-60, 0, 0))
	made.append_array([ship_a, ship_b, sub])
	_check("[05] Verbuendete Schiffe greifen einander nicht an", not world._can_attack_target(world.entities[ship_a], world.entities[ship_b]) and world._find_enemy(world.entities[ship_a], 30.0, []) != ship_b)
	world.entities[sub]["submerged"] = true
	var battleship: int = world._create_unit("dreadnought", me, water + Vector3(-58, 0, 6))
	made.append(battleship)
	world.entities[ship_a]["pos"] = water + Vector3(200, 0, 0)
	world.entities[ship_b]["pos"] = water + Vector3(210, 0, 0)
	_check("[09] Getauchtes U-Boot ohne Sonar nicht angreifbar", not world._can_attack_target(world.entities[battleship], world.entities[sub]))
	var ai := AiPlayer.new(world)
	_check("[09] KI sieht getauchtes U-Boot ohne Sonar nicht als Bedrohung", ai._threat(me, world.entities[sub]["pos"], 10.0) != sub)
	var hunter: int = world._create_unit("frigate_world_war", me, water + Vector3(-56, 0, -4))
	made.append(hunter)
	world.entities[hunter]["pos"] = world.entities[sub]["pos"] + Vector3(4, 0, 0)
	_check("[09] Mit Sonar (Fregatte) wird es angreifbar", world._can_attack_target(world.entities[hunter], world.entities[sub]))
	# [06]/[07] Ersatzziel der KI: nur gegnerische, aktive Gebaeude
	var fallback: int = world._nearest_enemy_building(ALLY)
	_check("[06] KI waehlt kein verbuendetes Gebaeude als Ersatzziel", fallback == 0 or world._is_enemy(ALLY, int(world.entities[fallback]["owner"])), fallback)
	var enemy_hall: int = world._create_building("barracks", FOE, spot + Vector3(30, 0, 0), true)
	made.append(enemy_hall)
	var state := {"march": {"ground": [friend], "air": [], "target": tower, "stage": spot, "home": spot, "since": 0.0, "phase": "gather", "air_at": 0.0}}
	world.ai_state[ALLY] = state
	ai._lead_march(ALLY, state)
	var retarget := int(state.get("march", {}).get("target", state.get("target_id", 0)))
	_check("[06] Welle mit verbuendetem Ziel waehlt neues gegnerisches Ziel", retarget == 0 or world._is_enemy(ALLY, int(world.entities.get(retarget, {}).get("owner", ALLY))), retarget)
	state["march"] = {"ground": [friend], "air": [], "target": enemy_hall, "stage": spot, "home": spot, "since": 0.0, "phase": "gather", "air_at": 0.0}
	world.entities[enemy_hall]["hp"] = 0
	world._collect_dead([enemy_hall], false)
	ai._lead_march(ALLY, state)
	var after := int(state.get("march", {}).get("target", 0))
	_check("[07] Zerstoertes Angriffsziel wird neu bewertet", after != enemy_hall and (after == 0 or world._is_enemy(ALLY, int(world.entities.get(after, {}).get("owner", ALLY)))), after)
	world.ai_state.erase(ALLY)
	# [08] Neutrales: Tiere/Herrenloses sind keine Gegner und keine Verbuendeten
	_check("[08] Herrenloses ist weder Gegner noch Verbuendeter", not world._is_enemy(me, -1) and not world._is_ally(me, -1))
	# [10] fremde Einheiten steuern
	var before: Vector3 = world.entities[friend]["target"] if world.entities[friend].has("target") else world.entities[friend]["pos"]
	world._apply_move(me, [friend], spot + Vector3(50, 0, 50), false)
	var now: Vector3 = world.entities[friend]["target"] if world.entities[friend].has("target") else world.entities[friend]["pos"]
	_check("[10] Spieler kann verbuendete Einheiten nicht steuern", now == before, now)
	world._destroy_own(me, friend)
	_check("[10] Spieler kann verbuendete Einheiten nicht aufloesen", world.entities.has(friend))
	world.players[ALLY]["out"] = true
	_check("[A] Ausgeschiedener Spieler ist nicht aktiv", not world._is_active(ALLY) and world._is_active(me))
	world.players[ALLY]["out"] = false
	_clear()


# ---------------------------------------------------------------- B Schaden

func _losses(mode: String, nuke_mode: String = "same") -> Dictionary:
	"""Artillerie (eigener Spieler) beschiesst einen Gegner; im Umkreis je ein Verbuendeter, ein eigener und ein
	Vergleichsgegner im selben Abstand. Rueckgabe: Verluste je Gruppe."""
	world.config["friendly_fire"] = mode
	world.config["nuke_friendly"] = nuke_mode
	var gun := _unit("artillery", me, Vector3(-25, 0, 0))
	var target := _unit("short_sword", FOE, Vector3.ZERO, 5000)
	var ally := _unit("short_sword", ALLY, Vector3(2.5, 0, 0), 5000)
	var own := _unit("short_sword", me, Vector3(0, 0, 2.5), 5000)
	var ref := _unit("short_sword", FOE, Vector3(-2.5, 0, 0), 5000)
	world.entities[gun]["attack"] = 200
	var dead: Array = []
	var ally_state := String(world.entities[ally].get("state", "idle"))
	world._apply_splash_damage(world.entities[gun], world.entities[target], 6.0, dead)
	var result := {"target": 5000 - _hp(target), "ally": 5000 - _hp(ally), "own": 5000 - _hp(own), "ref": 5000 - _hp(ref),
		"ally_state": String(world.entities[ally].get("state", "idle")), "ally_state_before": ally_state}
	_clear()
	return result


func _damage_modes() -> void:
	var off := _losses("off")
	_check("[11] Artillerie, Verbuendetenschaden aus: Verbuendeter 0", int(off["ally"]) == 0 and int(off["ref"]) > 0, off)
	_check("[16] Kein Mindestschaden bei 0 %", int(off["ally"]) == 0)
	_check("[11] Eigene Einheit: waffeneigener Anteil (wie bisher halb)", absf(float(off["own"]) - float(off["ref"]) * 0.5) <= 1.0, off)
	var reduced := _losses("reduced")
	_check("[12] Artillerie reduziert: Verbuendeter etwa 25 % des Gegnerschadens", absf(float(reduced["ally"]) - float(reduced["ref"]) * 0.25) <= 1.0, reduced)
	var half := _losses("half")
	_check("[12] Mittel: Verbuendeter etwa 50 %", absf(float(half["ally"]) - float(half["ref"]) * 0.5) <= 1.0, half)
	var full := _losses("full")
	_check("[12] Vollstaendig: Verbuendeter wie Gegner", absf(float(full["ally"]) - float(full["ref"])) <= 1.0, full)
	_check("[17] Keine Vergeltung gegen Verbuendete", String(full["ally_state"]) == String(full["ally_state_before"]), full["ally_state"])
	_check("[B] Gegner gleich in allen Modi (keine doppelten Faktoren)", off["ref"] == full["ref"] and off["target"] == full["target"], [off["ref"], full["ref"]])
	# Alte Spielstaende ohne Angabe: bisheriges Verhalten (Verbuendete voll)
	world.config.erase("friendly_fire")
	_check("[B] Ohne Einstellung (alter Spielstand) wie bisher", CombatRules.ally_factor(world.config, false) == 1.0)

	# [13] Bombe auf gemischtes Gebiet
	world.config["friendly_fire"] = "off"
	var bomber := _unit("b_17", me, Vector3(0, 0, -30))
	var enemy := _unit("short_sword", FOE, Vector3.ZERO, 5000)
	var friend := _unit("short_sword", ALLY, Vector3(1.5, 0, 0), 5000)
	var alarm_before: int = world.last_alarm
	world._bomb_impact(world.entities[bomber], spot, [])
	_check("[13] Bombe: Gegner getroffen, Verbuendeter nicht (aus)", _hp(enemy) < 5000 and _hp(friend) == 5000, [_hp(enemy), _hp(friend)])
	world.config["friendly_fire"] = "full"
	world._bomb_impact(world.entities[bomber], spot, [])
	_check("[13] Bombe: Verbuendeter getroffen (vollstaendig)", _hp(friend) < 5000, _hp(friend))
	_check("[13] Keine Vergeltung des Verbuendeten gegen den Bomber", int(world.entities[friend].get("target_id", 0)) != bomber)
	_clear()
	# Warnung: ein Verbuendeter trifft eigene Einheiten -> keine Angriffswarnung
	world.config["friendly_fire"] = "full"
	var ally_gun := _unit("artillery", ALLY, Vector3(-25, 0, 0))
	var foe_unit := _unit("short_sword", FOE, Vector3.ZERO, 5000)
	var mine := _unit("short_sword", me, Vector3(2, 0, 0), 5000)
	world.last_alarm = alarm_before
	world._apply_splash_damage(world.entities[ally_gun], world.entities[foe_unit], 6.0, [])
	_check("[B] Keine Angriffswarnung durch verbuendeten Beschuss", world.last_alarm == alarm_before and _hp(mine) < 5000, _hp(mine))
	_clear()

	# [14] Torpedo neben verbuendetem Schiff
	var water: Vector3 = world._nearest_water(spot)
	world.config["friendly_fire"] = "off"
	var sub: int = world._create_unit("u_boat", me, water + Vector3(-15, 0, 0))
	var target_ship: int = world._create_unit("frigate_world_war", FOE, water)
	var ally_ship: int = world._create_unit("frigate_world_war", ALLY, water + Vector3(3, 0, 0))
	made.append_array([sub, target_ship, ally_ship])
	var ally_hp := _hp(ally_ship)
	var target_hp := _hp(target_ship)
	world._damage(world.entities[sub], world.entities[target_ship], [])
	_check("[14] Torpedo trifft Ziel, verbuendetes Schiff daneben unversehrt", _hp(target_ship) < target_hp and _hp(ally_ship) == ally_hp, [_hp(target_ship), _hp(ally_ship)])
	_clear()

	# [15] Atomwaffe mit allen Optionen
	var cases := [["off", "same", false], ["full", "same", true], ["full", "none", false], ["off", "full", true]]
	for entry in cases:
		world.config["friendly_fire"] = entry[0]
		world.config["nuke_friendly"] = entry[1]
		var a := _unit("short_sword", ALLY, Vector3(3, 0, 0), 100000)
		var f := _unit("short_sword", FOE, Vector3(-3, 0, 0), 100000)
		var o := _unit("short_sword", me, Vector3(0, 0, 3), 100000)
		world._nuclear_strike(spot, me, 0)
		var hit_ally := _hp(a) < 100000
		_check("[15] Atom %s/%s: Verbuendeter %s, Gegner und eigene getroffen" % [entry[0], entry[1], "getroffen" if entry[2] else "verschont"],
			hit_ally == bool(entry[2]) and _hp(f) < 100000 and _hp(o) < 100000, [_hp(a), _hp(f), _hp(o)])
		_clear()
	world.config["friendly_fire"] = "off"
	world.config["nuke_friendly"] = "same"


# ---------------------------------------------------------------- C Teamsieg

func _victory_rules() -> void:
	var p := func(team: int) -> Dictionary: return {"team": team}
	var two := {1: p.call(1), 2: p.call(1), 3: p.call(2), 4: p.call(2)}
	var v := GameEnd.evaluate(two, [2, 3, 4])
	_check("[19] 2v2, einer ausgeschieden: Spiel laeuft, Team kaempft weiter", v["state"] == "running" and v["newly_out"] == [1] and bool(v["team_alive"][1]), v)
	v = GameEnd.evaluate(two, [2])
	_check("[19] 2v2: Ausgeschiedener gewinnt mit seinem Team", v["state"] == "won" and v["winners"] == [1, 2], v)
	var eight := {}
	for pid in range(1, 9):
		eight[pid] = {"team": 1 if pid <= 4 else 2}
	v = GameEnd.evaluate(eight, [4, 5, 6])
	_check("[20] 4v4 mit mehreren Ausgeschiedenen laeuft weiter", v["state"] == "running" and v["newly_out"] == [1, 2, 3, 7, 8], v)
	v = GameEnd.evaluate(eight, [5])
	_check("[20] 4v4: ganzes Team 2 gewinnt", v["state"] == "won" and v["winners"] == [5, 6, 7, 8], v)
	var mixed := {1: p.call(1), 2: {"team": 1, "ai": true}, 3: p.call(2)}
	v = GameEnd.evaluate(mixed, [2])
	_check("[21] KI-Verbuendeter gewinnt nach Ausscheiden des Menschen", v["state"] == "won" and (v["winners"] as Array).has(1), v)
	var three := {1: p.call(1), 2: p.call(2), 3: p.call(3), 4: p.call(3)}
	v = GameEnd.evaluate(three, [1, 4])
	_check("[22] Drei Teams: zwei leben -> laeuft", v["state"] == "running", v)
	v = GameEnd.evaluate(three, [4])
	_check("[22] Drei Teams: Team 3 gewinnt", v["state"] == "won" and v["winners"] == [3, 4], v)
	var ffa := {1: p.call(0), 2: p.call(0), 3: p.call(0)}
	v = GameEnd.evaluate(ffa, [1, 3])
	_check("[23] Jeder gegen jeden: laeuft", v["state"] == "running" and v["newly_out"] == [2], v)
	v = GameEnd.evaluate(ffa, [3])
	_check("[23] Jeder gegen jeden: Sieger allein", v["winners"] == [3], v)
	v = GameEnd.evaluate(two, [])
	_check("[24] Gleichzeitige Vernichtung: Unentschieden", v["state"] == "draw" and (v["winners"] as Array).is_empty(), v)
	v = GameEnd.evaluate({1: p.call(0)}, [1])
	_check("[C] Sandkasten ohne Gegner endet nie", v["state"] == "running", v)
	two[1]["out"] = true
	v = GameEnd.evaluate(two, [2, 3, 4])
	_check("[C] Schon Ausgeschiedene werden nicht erneut gemeldet", (v["newly_out"] as Array).is_empty(), v)


func _victory_in_world() -> void:
	"""[25] Nach dem Laden kein verfruehtes Spielende; Spieler 41/42 bleiben mit Gebaeude im Spiel."""
	for pid in [ALLY, FOE]:
		var house: int = world._create_building("house", pid, spot + Vector3(-30 if pid == ALLY else 30, 0, 20), true)
		made.append(house)
	var path: String = SaveGame.write(world, "phase15_test_sieg")
	test_files.append(path)
	var read := SaveGame.read_checked(path)
	var data: Dictionary = read["data"]
	SaveGame.remap(data, {me: me}, {me: {"name": "Test"}})
	SaveGame.apply(world, data)
	made.clear()
	await _wait(5.0)
	_check("[25] Nach dem Laden kein verfruehtes Spielende", not world.game_over and not bool(world.players[me].get("out", false)))
	_check("[C] Spielzeit laeuft und steht im Spielstand", float(data.get("match_time", -1.0)) >= 0.0 and world.match_time > 0.0, world.match_time)


# ---------------------------------------------------------------- D Spielstaende

func _saves() -> void:
	world.config["friendly_fire"] = "half"
	var water: Vector3 = world._nearest_water(world._player_center(me))
	# [27] Beladenes Transportschiff (Passagiere stecken nur in der Fracht)
	var ship: int = world._create_unit("transport_atomic", me, water)
	var riders: Array = []
	for k in 3:
		var rider := _unit("short_sword", me, Vector3(k * 2.0, 0, 6), 777 + k)
		riders.append(rider)
	for rider in riders:
		var entity: Dictionary = world.entities[rider]
		entity["state"] = "idle"
		if not world.entities[ship].has("cargo"):
			world.entities[ship]["cargo"] = []
		world.entities[ship]["cargo"].append(entity)
		world.entities.erase(rider)
		if world.entity_visuals.has(rider):
			(world.entity_visuals[rider]["root"] as Node3D).queue_free()
			world.entity_visuals.erase(rider)
	# [28] Beladener Transporthubschrauber eines Verbuendeten
	var heli := _unit("helicopter_transport", ALLY, Vector3(0, 0, -12))
	var flyer := _unit("short_sword", ALLY, Vector3(2, 0, -12), 555)
	world.entities[heli]["cargo"] = [world.entities[flyer]]
	world.entities.erase(flyer)
	if world.entity_visuals.has(flyer):
		(world.entity_visuals[flyer]["root"] as Node3D).queue_free()
		world.entity_visuals.erase(flyer)
	# [29] Flugzeugtraeger mit abgestellten Flugzeugen
	var carrier: int = world._create_unit("enterprise_carrier", me, water + Vector3(25, 0, 0))
	var parked: Array = []
	for k in 2:
		var jet := _unit("f_14", me, Vector3(0, 0, 0))
		world._park_plane(world.entities[jet], carrier)
		parked.append(jet)
	# [30] Abgefeuertes Geschoss mit Quelle
	var gun := _unit("artillery", me, Vector3(-10, 0, 0))
	var foe_target := _unit("short_sword", FOE, Vector3(-4, 0, 0), 3000)
	world.pending_hits.append({"time": 5.0, "release": 0.0, "flight": 5.0, "attacker": gun, "target": foe_target, "shot": false,
		"source": world.entities[gun].duplicate(), "origin": world.entities[gun]["pos"], "end": world.entities[foe_target]["pos"], "weapon": "SHELL", "track": 0})
	# [31] Laufende Invasion und Hauptgegner der KI
	var ai_pid := 0
	for pid in world.ai_state:
		ai_pid = int(pid)
	world.ai_state[ai_pid]["invasion"] = {"ship": ship, "units": riders.duplicate(), "target": spot, "target_id": 0, "phase": "sail", "since": 0.0, "tries": 0}
	world.ai_state[ai_pid]["foe"] = me
	world.players[FOE]["out"] = true

	var path: String = SaveGame.write(world, "phase15_test_fracht")
	test_files.append(path)
	var read := SaveGame.read_checked(path)
	_check("[D] Spielstand Version 2 lesbar", String(read["error"]) == "" and int(read["data"]["version"]) == SaveGame.VERSION, read["error"])
	var data: Dictionary = read["data"]
	var count_before := PlayerRemap.owners(data)
	# Neue Nummern: ich werde 901, der Verbuendete bekommt MEINE alte Nummer (Tausch ueber Kreuz)
	var moved := {me: 901, ALLY: me}
	var copy: Dictionary = data.duplicate(true)
	PlayerRemap.apply(copy, moved)
	var cargo: Array = copy["entities"][ship]["cargo"]
	_check("[27] Passagiere im Schiff bekommen den neuen Besitzer", cargo.size() == 3 and cargo.all(func(c): return int(c["owner"]) == 901), cargo.map(func(c): return c["owner"]))
	_check("[27] Passagiere behalten ihre Trefferpunkte", cargo.map(func(c): return int(c["hp"])) == [777, 778, 779])
	_check("[28] Passagier im Hubschrauber: Verbuendeter -> alte Nummer", int(copy["entities"][heli]["owner"]) == me and int(copy["entities"][heli]["cargo"][0]["owner"]) == me)
	_check("[29] Flugzeuge im Traeger umgeschrieben, Heimat (Einheiten-ID) unveraendert",
		parked.all(func(j): return int(copy["entities"][j]["owner"]) == 901 and int(copy["entities"][j]["home"]) == carrier))
	_check("[30] Abgefeuertes Geschoss: Quelle umgeschrieben, Ziel-ID unveraendert",
		copy["pending_hits"].any(func(h): return h.has("source") and int(h["source"]["owner"]) == 901 and int(h["target"]) == foe_target))
	_check("[31] KI-Hauptgegner umgeschrieben, Invasions-Einheiten (IDs) unveraendert",
		int(copy["ai_state"][ai_pid]["foe"]) == 901 and copy["ai_state"][ai_pid]["invasion"]["units"] == riders)
	_check("[D] Spielerschluessel umgeschrieben", copy["players"].has(901) and copy["players"].has(me) and int(copy["players"][me]["team"]) == 3 and copy["players"][me]["name"] == "Verbuendeter")
	var after := PlayerRemap.owners(copy)
	_check("[D] Keine Einheit verloren (auch in Fracht)", after.values().reduce(func(a, b): return a + b, 0) == count_before.values().reduce(func(a, b): return a + b, 0))
	_check("[36] Ausgeschiedener Spieler bleibt ausgeschieden", bool(copy["players"][FOE].get("out", false)))
	_check("[34] Teams bleiben erhalten", int(copy["players"][901]["team"]) == 3 and int(copy["players"][FOE]["team"]) == 5)
	_check("[D] Verbuendetenschaden steht im Spielstand", String(copy["config"].get("friendly_fire", "")) == "half")

	# [32] Andere Beitrittsreihenfolge: Zuordnung ueber den Namen
	var two := {"config": {"peers": {1: {"name": "Anna", "uid": ""}, 7: {"name": "Bert", "uid": ""}}}, "players": {1: {}, 7: {}}}
	var auto := SaveGame.auto_assign(two, {1: {"name": "Bert", "uid": ""}, 99: {"name": "Anna", "uid": ""}})
	_check("[32] Andere Reihenfolge: Name entscheidet", auto["moved"] == {1: 99, 7: 1} and auto["how"][1] == "name", auto)
	auto = SaveGame.auto_assign({"config": {"peers": {1: {"name": "A", "uid": "k1"}, 7: {"name": "B", "uid": "k2"}}}, "players": {1: {}, 7: {}}},
		{1: {"name": "neu", "uid": "k2"}, 50: {"name": "x", "uid": "k1"}})
	_check("[32] Spielerkennung vor Name (auch bei geaendertem Namen)", auto["moved"] == {1: 50, 7: 1} and auto["how"][7] == "uid", auto)
	_check("[D] Doppelte Zuordnung wird abgelehnt", SaveGame.check_assignment(two, {1: 99, 7: 99}, {99: {"name": "Anna"}}) != "")
	_check("[D] Mensch ohne Volk wird abgelehnt", SaveGame.check_assignment(two, {1: 99}, {99: {"name": "Anna"}, 5: {"name": "Neu"}}) != "")

	# [33] Fehlender Mensch: Computer uebernimmt (gespeicherter Stand, kein neuer Ai-Start)
	var takeover: Dictionary = data.duplicate(true)
	takeover["config"]["peers"][ALLY] = {"id": ALLY, "name": "Verbuendeter", "civ": "germany", "color": 2, "team": 3}
	takeover["config"]["peers"][FOE] = {"id": FOE, "name": "Gegner", "civ": "germany", "color": 3, "team": 5}
	SaveGame.remap(takeover, {me: me}, {me: {"name": "Test"}})
	_check("[33] Fehlender Mensch wird vom Computer gespielt", bool(takeover["players"][ALLY]["ai"]) and takeover["ai_state"].has(ALLY) and bool(takeover["config"]["peers"][ALLY].get("ai_takeover", false)))
	# Kollision: gespeicherter Platz 1 bleibt unbesetzt, ein anderer Mensch wird zu 1 -> Platz 1 bekommt freie Nummer
	var clash: Dictionary = data.duplicate(true)
	clash["config"]["peers"][ALLY] = {"id": ALLY, "name": "Verbuendeter", "civ": "germany", "color": 2, "team": 3}
	clash["config"]["peers"][FOE] = {"id": FOE, "name": "Gegner", "civ": "germany", "color": 3, "team": 5}
	SaveGame.remap(clash, {ALLY: 1}, {1: {"name": "Gast"}})
	_check("[D] Nummernkollision: beide Voelker bleiben getrennt", clash["players"].size() == data["players"].size() and String(clash["players"][1]["name"]) == "Gast"
		and clash["players"].values().filter(func(p): return String(p.get("civ", "")) != "").size() == data["players"].size(), clash["players"].keys())

	# Echtes Einsetzen und Ausladen nach dem Laden
	SaveGame.remap(data, {me: me}, {me: {"name": "Test"}})
	SaveGame.apply(world, data)
	made.clear()
	_check("[27] Nach dem Laden: Schiff mit 3 Passagieren", world.entities.has(ship) and world.entities[ship].get("cargo", []).size() == 3)
	_check("[29] Nach dem Laden: Flugzeuge im Traeger", parked.all(func(j): return world.entities.has(j) and world.entities[j].get("air_state") == "hangar"))
	_check("[30] Nach dem Laden: Geschoss unterwegs", world.pending_hits.size() >= 1)
	world._unload(me, ship)
	var landed: Array = riders.filter(func(r): return world.entities.has(r))
	if landed.is_empty():
		_check("[27] Ausladen (kein Ufer in Reichweite, nur Fracht geprueft)", world.entities[ship].get("cargo", []).size() == 3)
	else:
		_check("[27] Ausgeladen: richtiger Besitzer, steuerbar, Trefferpunkte erhalten",
			landed.all(func(r): return int(world.entities[r]["owner"]) == me and int(world.entities[r]["hp"]) >= 777 and world.entity_visuals.has(r)), landed.size())
		world._apply_move(me, landed, world.entities[landed[0]]["pos"] + Vector3(3, 0, 3), false)
		_check("[27] Ausgeladene Einheiten folgen Befehlen", String(world.entities[landed[0]].get("state", "")) == "move")
	world.players[FOE]["out"] = false

	# [35] Alter Spielstand (Version 1, ohne Teams, Kennung, Spielzeit)
	var old: Dictionary = SaveGame.collect(world)
	old["version"] = 1
	old.erase("match_time")
	for pid in old["players"]:
		old["players"][pid].erase("team")
		old["players"][pid].erase("out")
	for pid in old["config"]["peers"]:
		old["config"]["peers"][pid].erase("team")
		old["config"]["peers"][pid].erase("uid")
	old["config"].erase("friendly_fire")
	var old_path := "user://saves/phase15_test_alt.vsave"
	var file := FileAccess.open(old_path, FileAccess.WRITE)
	file.store_var(old)
	file.close()
	test_files.append(old_path)
	var migrated := SaveGame.read_checked(old_path)
	_check("[35] Alter Spielstand wird gelesen und ergaenzt", String(migrated["error"]) == "" and int(migrated["data"]["version"]) == 2
		and migrated["data"]["players"].values().all(func(p): return p.has("team") and p.has("out")), migrated["error"])
	_check("[35] Alter Spielstand: Verbuendete wie bisher voll", CombatRules.ally_factor(migrated["data"]["config"], false) == 1.0)
	var raw := FileAccess.open(old_path, FileAccess.READ)
	_check("[35] Datei selbst bleibt unveraendert (Version 1)", int(raw.get_var().get("version", 0)) == 1)
	raw.close()
	# Beschaedigt
	var broken_path := "user://saves/phase15_test_kaputt.vsave"
	var broken := FileAccess.open(broken_path, FileAccess.WRITE)
	broken.store_string("das ist kein Spielstand, sondern Text")
	broken.close()
	test_files.append(broken_path)
	var damaged := SaveGame.read_checked(broken_path)
	_check("[D] Beschaedigter Spielstand: verstaendliche Meldung", String(damaged["error"]) != "" and damaged["data"].is_empty(), damaged["error"])
	_check("[D] Beschaedigter Spielstand erscheint in der Liste mit Grund", SaveGame.list().any(func(e): return e["path"] == broken_path and e.has("error")))

	# [37] Mehrfaches Speichern und Laden
	var counts: Array = []
	for round in 3:
		var p: String = SaveGame.write(world, "phase15_test_runde")
		test_files.append(p)
		var d: Dictionary = SaveGame.read_checked(p)["data"]
		SaveGame.remap(d, {me: me}, {me: {"name": "Test"}})
		SaveGame.apply(world, d)
		var n := 0
		for v in PlayerRemap.owners(d).values():
			n += int(v)
		counts.append(n)
		await get_tree().process_frame
	_check("[37] Dreimal speichern und laden: gleich viele Einheiten", counts[0] == counts[1] and counts[1] == counts[2], counts)
	world.config["friendly_fire"] = "off"


# ---------------------------------------------------------------- F Stabilitaet und Messwerte

func _measure(label: String) -> Dictionary:
	var values := {
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"entities": world.entities.size() if world != null and is_instance_valid(world) else 0,
		"hits": world.pending_hits.size() if world != null and is_instance_valid(world) else 0,
		"effects": int(world.active_effects) if world != null and is_instance_valid(world) else 0,
		"frame_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
		"physics_ms": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01),
	}
	print("T MESS %s %s" % [label, JSON.stringify(values)])
	return values


func _breakdown() -> Dictionary:
	"""Knoten je Bereich: Einheitenmodelle, uebrige Kinder der Welt nach Klasse/Name."""
	var result := {}
	var visual_roots := {}
	for id in world.entity_visuals:
		visual_roots[world.entity_visuals[id]["root"]] = true
	for child in world.get_children():
		var key := String(child.name).rstrip("0123456789@")
		if child == world.visual_root:
			for part in child.get_children():
				var sub := "Visuals/" + ("modell" if visual_roots.has(part) else part.get_class() + ":" + String(part.name).rstrip("0123456789@").left(14))
				if not visual_roots.has(part) and part.get_child_count() > 0:
					sub += "/" + String(part.get_child(0).name).rstrip("0123456789@").left(16) + "/" + str(part.get_child_count())
				result[sub] = int(result.get(sub, 0)) + _count(part)
				result[sub + "#"] = int(result.get(sub + "#", 0)) + 1
			continue
		result[key] = int(result.get(key, 0)) + _count(child)
	return result


func _count(node: Node) -> int:
	var n := 1
	for child in node.get_children():
		n += _count(child)
	return n


func _battle(count: int) -> void:
	var foes: Array = []
	for k in count:
		_unit("short_sword", me, Vector3(-8, 0, (k - count / 2) * 1.6))
		foes.append(_unit("artillery" if k % 4 == 0 else "short_sword", FOE, Vector3(8, 0, (k - count / 2) * 1.6)))
	world._apply_attack_move(me, made.filter(func(i): return world.entities.has(i) and int(world.entities[i]["owner"]) == me), spot + Vector3(12, 0, 0))


func _stability() -> void:
	var start := _measure("start")
	var parts_before := _breakdown()
	# Zeitmessung der aufwendigen Teile (ein Aufruf)
	var t0 := Time.get_ticks_usec()
	world.fog.update_visibility(Teams.allies_of(world.players, me, true), world.entities, Callable(world, "_vision_of"))
	var fog_ms := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	for pid in world.ai_state:
		world._simulate_ai(int(pid), 3.0)
	var ai_ms := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	world._simulate(0.05)
	var sim_ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("T MESS zeiten {\"sicht_ms\":%.2f,\"ki_ms\":%.2f,\"simulation_ms\":%.2f}" % [fog_ms, ai_ms, sim_ms])
	# [59] Grosse Schlacht, danach Speicher und Knoten vergleichen
	_battle(40)
	await _wait(25.0)
	var during := _measure("schlacht")
	_clear()
	await _wait(12.0)
	var after := _measure("nach_schlacht")
	var parts_after := _breakdown()
	var grown := {}
	for key in parts_after:
		if int(parts_after[key]) != int(parts_before.get(key, 0)):
			grown[key] = [parts_before.get(key, 0), parts_after[key]]
	var leftovers: Array = []
	var visual_roots := {}
	for id in world.entity_visuals:
		visual_roots[world.entity_visuals[id]["root"]] = true
	for part in world.visual_root.get_children():
		if not visual_roots.has(part) and part.get_child_count() > 0 and String(part.get_child(0).name) == "Model":
			leftovers.append(part)
	if not leftovers.is_empty():
		var first: Node3D = leftovers[0]
		print("T MESS reste ", leftovers.size(), " erster: y=", first.position.y, " geloescht=", first.is_queued_for_deletion(),
			" kinder=", first.get_children().map(func(c): return c.name), " tweens=", get_tree().get_processed_tweens().size(),
			" tot=", first.get_child(0).get("dead"))
	print("T MESS knoten_veraendert ", grown, " Einheiten vorher/nachher ", [start["entities"], after["entities"]])
	_check("[59] Nach der Schlacht keine verwaisten Knoten mehr als vorher", after["orphans"] <= start["orphans"] + 2, [start["orphans"], after["orphans"]])
	_check("[60] Effekte und Geschosse nach dem Ende abgebaut", after["effects"] <= 2 and after["hits"] <= 2, [during["effects"], after["effects"], after["hits"]])
	_check("[59] Knotenzahl kehrt etwa zum Ausgangswert zurueck", after["nodes"] <= start["nodes"] + 60, [start["nodes"], during["nodes"], after["nodes"]])
	# [56] Atomexplosion, waehrend der Test spaeter beendet wird; [51-53] mehrfacher Wechsel Lobby <-> Spiel
	var rounds: Array = []
	for round in 3:
		Net.leave_session()
		while main.world != null and is_instance_valid(main.world):
			await get_tree().process_frame
		await _wait(1.0)
		rounds.append(_measure("lobby_%d" % round))
		Net.start_skirmish("Test", "germany", 0, 2 if round != 1 else 3, "normal")
		while main.world == null or not is_instance_valid(main.world) or not main.world.setup_done:
			await get_tree().process_frame
		world = main.world
		me = int(world.local_id)
		await _wait(3.0)
		_measure("spiel_%d" % round)
	_check("[51] Mehrfacher Wechsel Lobby/Spiel: neue Welt laeuft", world.setup_done and world.players.has(me))
	_check("[52] Keine wachsende Zahl verwaister Knoten", rounds[2]["orphans"] <= rounds[0]["orphans"] + 2, rounds.map(func(r): return r["orphans"]))
	_check("[52] Knotenzahl in der Lobby stabil", rounds[2]["nodes"] <= rounds[0]["nodes"] + 25, rounds.map(func(r): return r["nodes"]))
	_check("[53] Speicher in der Lobby waechst nicht stetig", float(rounds[2]["mem_mb"]) <= float(rounds[0]["mem_mb"]) * 1.15 + 20.0, rounds.map(func(r): return r["mem_mb"]))
	# Zum Schluss: Schlacht und Atomexplosion laufen, dann wird beendet ([55], [56]; Protokoll auf Freigabewarnungen pruefen)
	spot = world._player_center(me) + Vector3(40, 0, 0)
	spot.y = world._terrain_height(spot.x, spot.z)
	_battle(10)
	await _wait(2.0)
	world._nuclear_strike(spot + Vector3(30, 0, 30), me, 0)
	await _wait(0.5)
	_measure("ende")
