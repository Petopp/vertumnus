extends Node
# LAN: Verbindung mitschreiben, dann als Gast ausbilden und bauen.

var world: Node
var clock := 0.0
var next := 0.0
var acted := -1.0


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
					world.selected.assign([])
					world.build_mode = "house"
					world.build_yaw = PI * 0.5
					world._try_place_building(p)
		print("T GAST Befehle gesendet, Zentrum=", home, " Bauplatz=", found)
	if clock > (75.0 if Net.is_host else 60.0):
		var houses: Array = world.entities.values().filter(func(e): return e.get("type") == "house").map(func(e): return [e.get("owner"), e.get("yaw"), e.get("build_progress")])
		print("T ", side, " Haeuser=", houses)
		print("T ", side, " Epochen=", world.players.values().map(func(p): return p["epoch"]), " Grenzen=", [world._start_epoch(), world._max_epoch()])
		var hidden: int = world.entities.keys().filter(func(i): return world.entities[i].get("owner") != world.local_id and world.entity_visuals.has(i) and not world.entity_visuals[i]["root"].visible).size()
		var foreign: int = world.entities.values().filter(func(e): return e.get("owner") != world.local_id).size()
		print("T ", side, " fremde Objekte=", foreign, " davon verborgen=", hidden)
		set_process(false)
		QuitGuard.shutdown()
