extends Node
# LAN: Verbindung mitschreiben, dann als Gast ausbilden und bauen.

var world: Node
var clock := 0.0
var next := 0.0
var acted := -1.0
var printed := false
var checked := false


func _ready() -> void:
	world = get_parent()
	multiplayer.peer_disconnected.connect(func(id): print("T ", "HOST" if Net.is_host else "GAST", " GETRENNT ", id, " bei ", snappedf(clock, 0.1)))
	multiplayer.server_disconnected.connect(func(): print("T GAST Server weg bei ", snappedf(clock, 0.1)))


func _exit_tree() -> void:
	print("T ", "HOST" if Net.is_host else "GAST", " Welt entfernt bei ", snappedf(clock, 0.1))


func _process(delta: float) -> void:
	clock += delta
	var side := "HOST" if Net.is_host else "GAST"
	if clock >= next:
		next += 5.0
		var peer := multiplayer.multiplayer_peer
		var queues: Array = world.entities.values().filter(func(e): return e.get("type") == "settlement").map(func(e): return [e.get("owner"), e.get("queue", [])])
		var citizens := {}
		for e in world.entities.values():
			if e.get("type") == "citizen":
				citizens[e["owner"]] = int(citizens.get(e["owner"], 0)) + 1
		print("T ", side, " t=", int(clock), " ms=", Time.get_ticks_msec(), " delta=", snappedf(delta, 0.01), " Leitung=", (peer as ENetMultiplayerPeer).host.get_peers().map(func(p): return [p.get_state(), p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME), p.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS)]), " Gegenstellen=", multiplayer.get_peers().size(), " Einheiten=", world.entities.size(), " Buerger=", citizens, " Schlangen=", queues)
	if not printed and clock > 10.0 and world.entities.size() >= 8 and not world.players.is_empty():
		printed = true
		_fingerprint(side)
	if Net.is_host and not checked and clock > 12.0 and world.players.size() >= 2:
		checked = true
		for pid in world.players:
			if int(pid) != 1:
				var spot = _guest_spot(int(pid))
				print("T HOST Bauplatz fuer Gast ", pid, " nach eigener Karte: ", spot)
	if not Net.is_host and acted < 0.0 and world.entities.size() >= 8 and not world.players.is_empty():
		acted = clock
		var me: int = world.local_id
		var home: Array = world.entities.keys().filter(func(i): return world.entities[i].get("owner") == me and world.entities[i].get("type") == "settlement")
		world.selected.assign(home)
		world._on_train("citizen")
		var center: Vector3 = world._player_center(me)
		var found := false
		for ring in range(12, 40, 2):
			for a in range(24):
				var p := center + Vector3(cos(TAU * a / 24.0), 0.0, sin(TAU * a / 24.0)) * ring
				if not found and world._placement_problem("house", p, PI * 0.5) == "":
					found = true
					print("T GAST Bauplatz=", p)
					world.selected.assign([])
					world.build_mode = "house"
					world.build_yaw = PI * 0.5
					world._try_place_building(p)
		print("T GAST Befehle gesendet, Zentrum=", home, " Bauplatz=", found)
	if clock > (75.0 if Net.is_host else 60.0):
		var houses: Array = world.entities.values().filter(func(e): return e.get("type") == "house").map(func(e): return [e.get("owner"), e.get("yaw"), e.get("build_progress")])
		print("T ", side, " Haeuser=", houses)
		set_process(false)
		QuitGuard.shutdown()


func _fingerprint(side: String) -> void:
	"""Karte auf beiden Seiten vergleichbar machen: Hoehen, Rohstoffe, Startplaetze."""
	var heights := 0.0
	var steps := 24
	for ix in range(steps + 1):
		for iz in range(steps + 1):
			var x: float = -world.MAP_SIZE * 0.45 + world.MAP_SIZE * 0.9 * ix / steps
			var z: float = -world.MAP_SIZE * 0.45 + world.MAP_SIZE * 0.9 * iz / steps
			heights += world._terrain_height(x, z)
	var node_sum := Vector3.ZERO
	for node_id in world.nodes:
		node_sum += Vector3(world.nodes[node_id]["pos"])
	var centers := []
	for pid in world.players:
		centers.append([pid, world._player_center(int(pid)).snapped(Vector3(0.01, 0.01, 0.01))])
	print("T ", side, " Karte: Hoehensumme=", snappedf(heights, 0.001), " Rohstoffe=", world.nodes.size(),
		" Rohstoffsumme=", node_sum.snapped(Vector3(0.01, 0.01, 0.01)), " Zentren=", centers,
		" Plattform=", OS.get_name())


func _guest_spot(guest: int):
	"""Dieselbe Suche wie beim Gast, aber nach der Karte des Gastgebers; meldet den ersten Grund je Ring."""
	var center: Vector3 = world._player_center(guest)
	var reasons := {}
	for ring in range(12, 40, 2):
		for a in range(24):
			var p := center + Vector3(cos(TAU * a / 24.0), 0.0, sin(TAU * a / 24.0)) * ring
			var problem: String = world._placement_problem("house", p, PI * 0.5, guest)
			if problem == "":
				return [p, reasons]
			reasons[problem] = int(reasons.get(problem, 0)) + 1
	return ["keiner", reasons]
