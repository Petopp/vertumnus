extends Node
# Rechnen die Einheiten im Gedraenge richtig? Weg zuruecklegen, an Land bleiben, kaempfen.

var world: Node
var bad := 0


func _ready() -> void:
	world = get_parent()
	_run.call_deferred()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _seconds(seconds: float) -> void:
	var done := 0.0
	while done < seconds:
		await get_tree().process_frame
		done += get_process_delta_time()


func _run() -> void:
	while not world.setup_done:
		await get_tree().process_frame
	for pid in world.players.keys():
		world.players[pid]["ai"] = false
	var me: int = world.local_id
	var foe := 0
	for pid in world.players.keys():
		if int(pid) != me:
			foe = int(pid)
	var home: Vector3 = world._player_spawn(0)
	var goal := home * 0.45
	goal.y = world._terrain_height(goal.x, goal.z)
	var ids: Array = []
	for i in 1000:
		var spot := home + Vector3((i % 30) * 1.4 - 20.0, 0.0, (i / 30) * 1.4 + 6.0)
		spot.y = world._terrain_height(spot.x, spot.z)
		ids.append(world._create_unit("club_man", me, spot))
	await _seconds(3.0)
	_check("Gedraenge erkannt", world.crowd_stride == 4, str(world.crowd_stride))
	# Wer dem Ziel am naechsten steht, hat freie Bahn: durch die Menge geht es zu Recht langsamer
	var scout: int = ids[0]
	for id in ids:
		if world.entities[id]["pos"].distance_to(goal) < world.entities[scout]["pos"].distance_to(goal):
			scout = id
	var start: float = world.entities[scout]["pos"].distance_to(goal)
	var speed: float = world.entities[scout]["speed"]
	# Wie viele Einheiten stehen auf der Luftlinie zum Ziel (Streifen von 1,5 m)?
	var line: Vector3 = (goal - world.entities[scout]["pos"]) * Vector3(1, 0, 1)
	var in_way := 0
	for id in ids:
		var to: Vector3 = (world.entities[id]["pos"] - world.entities[scout]["pos"]) * Vector3(1, 0, 1)
		var along := to.dot(line.normalized())
		if id != scout and along > 0.0 and along < line.length() and to.cross(line.normalized()).length() < 1.5:
			in_way += 1
	world._apply_move(me, [scout], goal, false)
	var clock := 8.0
	# Mitschrift fuer die Ursachensuche: Bildzeit, Gelaendefaktor, Wegpunkte, Luftlinie gegen Umweg
	var frames := 0
	var spent := 0.0
	var worst := 0.0
	var pace := 0.0
	var track := 0.0
	var before: Vector3 = world.entities[scout]["pos"]
	while spent < clock and world.entities[scout]["state"] == "move":
		await get_tree().process_frame
		var step := get_process_delta_time()
		frames += 1
		spent += step
		worst = maxf(worst, step)
		pace += float(world.entities[scout].get("terrain_factor", 1.0))
		track += before.distance_to(world.entities[scout]["pos"])
		before = world.entities[scout]["pos"]
	print("T Mitschrift: im Weg %d, Karte %s, Bilder %d, Mittel %.0f ms, laengstes %.0f ms, Gelaendefaktor %.2f, gelaufen %.1f, Wegpunkte %d, Zustand %s" % [
		in_way, str(world.config.get("seed", 0)), frames, spent / frames * 1000.0, worst * 1000.0, pace / frames, track,
		world.entities[scout].get("path", []).size(), world.entities[scout]["state"]])
	var walked: float = start - world.entities[scout]["pos"].distance_to(goal)
	# Steigung und flaches Wasser bremsen nach Spielregel, deshalb zaehlt der mittlere Gelaendefaktor mit
	var wanted := speed * spent * pace / frames
	_check("Messstrecke lang genug", spent > 2.0, "%.1f s" % spent)
	_check("Tempo stimmt auch im Gedraenge", track > wanted * 0.85 and track < wanted * 1.15, "gelaufen %.1f, erwartet %.1f, naeher am Ziel %.1f" % [track, wanted, walked])
	if OS.has_environment("CROWD_SHORT"):
		QuitGuard.shutdown()
		return
	var body: Node3D = world.entity_visuals[scout]["root"]
	_check("Figur folgt der Einheit", body.position.distance_to(world.entities[scout]["pos"]) < 1.5, "%.2f" % body.position.distance_to(world.entities[scout]["pos"]))
	world._apply_move(me, ids, goal, false)
	await _seconds(20.0)
	var wet := 0
	for id in ids:
		if world.entities.has(id) and world.entities[id]["pos"].y < world.SEA_LEVEL:
			wet += 1
	_check("niemand im Wasser", wet == 0, str(wet))
	var foes: Array = []
	for i in 40:
		foes.append(world._create_unit("club_man", foe, goal + Vector3(i % 8 - 4, 0.0, i / 8 + 3)))
	world._apply_attack_move(me, ids, goal)
	# Die 25 Sekunden Kampf zaehlen erst, wenn die Vorhut da ist: die Anmarschzeit haengt von der Zufallskarte ab
	var near := 0
	var march := 0.0
	while near < 50 and march < 60.0:
		await _seconds(1.0)
		march += 1.0
		near = ids.filter(func(id): return world.entities.has(id) and world.entities[id]["pos"].distance_to(goal) < 15.0).size()
	_check("Vorhut kommt an", near >= 50, "%d Einheiten nach weiteren %.0f s" % [near, march])
	await _seconds(25.0)
	var left := 0
	for id in foes:
		if world.entities.has(id):
			left += 1
	_check("Kampf findet statt", left < 20, "Gegner uebrig %d von 40" % left)
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
