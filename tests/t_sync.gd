extends Node
# Phase 2 (Tests 013/014/018/019/020/050): Gefecht mit allen Waffengattungen zwischen Gastgeber und Gast.
# Beide Seiten laufen mit EE_SYNC=1 und schreiben Pruefsummen je Momentaufnahme (scripts/net/sync_check.gd);
# tests/sync_vergleich.py vergleicht danach. Befehle des Gastes laufen ueber dieselben Netzaufrufe wie im Spiel.
#
# Ablauf: t=4 Gastgeber stellt beide Armeen auf (Nahkampf, Fernkampf, Panzer, Artillerie, Flugabwehr,
# Jaeger, Bomber, Schiffe, U-Boot), t=8 beide Seiten geben Angriffsbefehle, t=40 Atomschlag des Gastgebers,
# t=70 Ende. Gemessen wird auch die Zahl der Einheiten, Treffer und Effekte auf beiden Seiten.

var world: Node
var clock := 0.0
var next := 0.0
var placed := false
var ordered := false
var nuked := false
var guest := 0
var army := {}
var effects_seen := 0
var seconds := 70.0
var extra := 0
# Warenkette beim Gast: 0 warten, 1 Buerger geschickt, 2 Pause angefragt, 3 geprueft
var trade := 0
var trade_trees := 0


func _ready() -> void:
	world = get_parent()
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with("--sync-seconds="):
			seconds = float(String(arg).split("=")[1])
		if String(arg).begins_with("--sync-extra="):
			extra = int(String(arg).split("=")[1])
	multiplayer.peer_disconnected.connect(func(id): print("T ", _side(), " GETRENNT ", id, " bei ", snappedf(clock, 0.1)))
	multiplayer.server_disconnected.connect(func(): print("T GAST Server weg bei ", snappedf(clock, 0.1)))


func _side() -> String:
	return "HOST" if Net.is_host else "GAST"


# Version 0.2: Abstand der beim Gast eingetroffenen Zustaende (snap_seen_gen) messen
var last_gen := -1
var last_gen_at := 0.0
var gaps: Array = []
# Version 0.2, EE_SYNC_LUFT=1 (mit EE_FENSTER=1): Atomschlag per Befehl, Flugbahnen und Schiffsuntergang im Gastfenster
var air_mode := OS.get_environment("EE_SYNC_LUFT") == "1"
var plane_track := {}     # id -> [letzte Position, letzte Richtung]
var plane_jumps := 0
var plane_flips := 0
var plane_frames := 0
var plane_worst := 0.0
var sunk_watch := {}      # id -> [Zeit des Verschwindens, Knoten-ID der Darstellung]
var sunk_left := 0
var sunk_seen := 0
var nuke_target := 0
var nuke_seen_at := -1.0
var intervals: Array = []


func _track_generation() -> void:
	if Net.is_host or not ("snap_seen_gen" in world):
		return
	var gen := int(world.snap_seen_gen)
	if gen != last_gen:
		if last_gen >= 0:
			var gap := clock - last_gen_at
			intervals.append(gap)
			if gap > 0.5:
				gaps.append([snappedf(last_gen_at, 0.1), snappedf(gap, 0.01)])
		last_gen = gen
		last_gen_at = clock


func _nuke_by_order() -> void:
	"""Regulaerer Angriffsbefehl des Atombombers auf eine fahrende Einheit des Gastes."""
	var bomber := 0
	for id in world.entities:
		if int(world.entities[id].get("owner", -1)) == 1 and String(world.entities[id].get("type", "")) == "b_52":
			bomber = int(id)
	var moving := 0
	for id in world.entities:
		var e: Dictionary = world.entities[id]
		if int(e.get("owner", -1)) == guest and String(e.get("kind", "")) == "unit" and String(e.get("role", "")) in ["armor"]:
			moving = int(id)
			break
	if moving == 0:
		for id in world.entities:
			var e: Dictionary = world.entities[id]
			if int(e.get("owner", -1)) == guest and String(e.get("kind", "")) == "unit" and not world._is_plane(e) and e.get("role") != "naval":
				moving = int(id)
				break
	print("T HOST Atombomber ", bomber, " Ziel ", moving)
	if bomber == 0 or moving == 0:
		print("T FEHLER Atomschlag per Befehl nicht moeglich (Bomber ", bomber, ", Ziel ", moving, ")")
		return
	nuke_target = moving
	# Ziel faehrt (wie vom Gast befohlen) quer, der Bomber bekommt den normalen Angriffsbefehl des Gastgebers
	var from: Vector3 = world.entities[moving]["pos"]
	world._apply_move(guest, [moving], _ground(from + Vector3(18, 0, -10)))
	world._order_attack([bomber], moving)
	var before: int = world.entities.size()
	var start := clock
	while clock - start < 60.0 and world.entities.has(bomber):
		await get_tree().process_frame
		# Atomschlag erkannt: viele Objekte auf einmal weg oder Ziel getroffen
		if world.entities.size() <= before - 4 or not world.entities.has(moving):
			break
	print("T HOST Atomschlag per Befehl nach %.1f s, Ziel bewegt sich=%s, Objekte vorher=%d nachher=%d, Bomber noch da=%s" % [clock - start,
		str(world.entities.get(moving, {}).get("state", "weg")), before, world.entities.size(), world.entities.has(bomber)])


func _track_air(delta: float) -> void:
	if Net.is_host:
		return
	# Flugzeuge: gezeichnete Lage je Bild. Sprung = mehr als 3 m in einem Bild (bei 60 fps ~ 180 m/s),
	# Kehre = Nase dreht in einem Bild um mehr als 60 Grad.
	for id in world.entity_visuals:
		var e: Dictionary = world.entities.get(id, {})
		if e.is_empty() or not world._is_plane(e):
			continue
		var root: Node3D = world.entity_visuals[id]["root"]
		if root == null or not root.visible:
			plane_track.erase(id)
			continue
		var pos := root.global_position
		var yaw := root.global_rotation.y
		if plane_track.has(id):
			var last: Array = plane_track[id]
			var step := (pos - (last[0] as Vector3)).length()
			plane_worst = maxf(plane_worst, step)
			# Sprung = gezeichnete Geschwindigkeit ueber dem Doppelten der Reisegeschwindigkeit (mind. 3 m im Bild)
			var limit := maxf(3.0, float(world._cruise_speed(e)) * 2.0 * delta)
			if step > 3.0:
				print("T SPRUNG GAST t=%.2f Flugzeug %d (%s) Zustand=%s Schritt %.2f m in %.0f ms = %.0f m/s, Reise %.0f m/s -> %s" % [clock, int(id), String(e.get("type", "")),
					String(e.get("air_state", e.get("state", ""))), step, delta * 1000.0, step / maxf(0.001, delta), float(world._cruise_speed(e)), "Sprung" if step > limit else "langes Bild"])
			if step > limit:
				plane_jumps += 1
			if absf(angle_difference(float(last[1]), yaw)) > deg_to_rad(60.0):
				plane_flips += 1
			plane_frames += 1
		plane_track[id] = [pos, yaw]
	# Schiffe: nach dem Verschwinden aus entities muss die Darstellung bald weg sein
	for id in world.entity_visuals:
		var e: Dictionary = world.entities.get(id, {})
		if not e.is_empty() and String(e.get("role", "")) == "naval" and not sunk_watch.has(id):
			sunk_watch[id] = [-1.0, (world.entity_visuals[id]["root"] as Node).get_instance_id()]
	for id in sunk_watch.keys():
		var entry: Array = sunk_watch[id]
		if float(entry[0]) < 0.0 and not world.entities.has(id):
			entry[0] = clock
			sunk_seen += 1
		if float(entry[0]) >= 0.0 and clock - float(entry[0]) > 12.0:
			var node := instance_from_id(int(entry[1]))
			if node != null and is_instance_valid(node) and not (node as Node).is_queued_for_deletion() and (node as Node).is_inside_tree():
				sunk_left += 1
			sunk_watch.erase(id)


func _air_report() -> void:
	if not air_mode:
		return
	if Net.is_host:
		return
	print("T MESSUNG GAST Flugzeuge: Bilder=%d, groesster Schritt je Bild %.2f m, Spruenge (> 2x Reisegeschwindigkeit): %d, Kehren > 60 Grad je Bild: %d" % [plane_frames, plane_worst, plane_jumps, plane_flips])
	print("T MESSUNG GAST Schiffe: versenkt gesehen=%d, Darstellung nach 12 s noch da=%d" % [sunk_seen, sunk_left])
	print("T ", "ok    " if plane_jumps == 0 else "FEHLER", " GAST Flugzeuge ohne Spruenge ", plane_jumps)
	print("T ", "ok    " if plane_flips == 0 else "FEHLER", " GAST Flugzeuge ohne schlagartige Kehren ", plane_flips)
	print("T ", "ok    " if sunk_left == 0 else "FEHLER", " GAST versenkte Schiffe sauber entfernt ", sunk_left)


func _generation_report() -> void:
	if Net.is_host or intervals.is_empty():
		return
	var sorted: Array = intervals.duplicate()
	sorted.sort()
	print("T MESSUNG GAST Zustaende: Anzahl=%d, Abstand Median %.0f ms, 99 %% %.0f ms, laengste Luecke %.2f s, Alter des letzten Zustands %.2f s, Luecken > 0,5 s (Beginn s, Dauer s)=%s" % [
		intervals.size() + 1, float(sorted[sorted.size() / 2]) * 1000.0, float(sorted[int(sorted.size() * 0.99)]) * 1000.0, float(sorted[-1]), clock - last_gen_at, str(gaps)])


func _process(delta: float) -> void:
	if not world.setup_done:
		return
	clock += delta
	_track_generation()
	if air_mode:
		_track_air(delta)
	if guest == 0:
		for pid in world.players:
			if int(pid) != 1:
				guest = int(pid)
	if clock >= next:
		next += 5.0
		var kinds := {}
		for e in world.entities.values():
			var key := "%s/%s" % [str(e.get("owner")), String(e.get("kind", ""))]
			kinds[key] = int(kinds.get(key, 0)) + 1
		var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		var line: Array = peer.host.get_peers().map(func(p): return [p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME), p.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS)]) if peer != null and peer.host != null else []
		print("T ", _side(), " t=", int(clock), " Objekte=", world.entities.size(), " je Besitzer=", kinds,
			" Direkt=", Net.relay.direct_ways() if Net.internet else [], " Leitung=", line, " Gegenstellen=", multiplayer.get_peers().size(), " Fps=", Engine.get_frames_per_second())
		if not Net.is_host:
			print("T GAST t=", int(clock), " Alter letzter Zustand=", snappedf(clock - last_gen_at, 0.01), " s")
	if Net.is_host and not placed and clock > 4.0 and guest != 0:
		placed = true
		_place_armies()
		_place_workshops()
	if not Net.is_host:
		_guest_workshops()
	if not ordered and clock > 8.0:
		var mine := _own_army()
		if mine.size() >= 10:
			ordered = true
			_attack(mine)
	if air_mode and Net.is_host and not nuked and clock > 30.0 and guest != 0:
		nuked = true
		_nuke_by_order()
	if Net.is_host and not nuked and clock > 40.0 and guest != 0:
		nuked = true
		var spot: Vector3 = _center(guest).lerp(_center(1), 0.35)
		var before: int = world.entities.size()
		world._nuclear_strike(spot, 1, 0)
		print("T HOST Atomschlag bei ", spot.snapped(Vector3(0.1, 0.1, 0.1)), " Objekte vorher=", before, " nachher=", world.entities.size())
	if clock > seconds:
		set_process(false)
		_generation_report()
		_air_report()
		var dead: int = world.entities.values().filter(func(e): return e.get("kind") == "unit").size()
		print("T ", _side(), " Ende: Objekte=", world.entities.size(), " Einheiten=", dead, " Effekte im Baum=", _count_effects())
		QuitGuard.shutdown()


func _place_workshops() -> void:
	"""Gastgeber: Huette und Saegewerk fuer den Gast, dazu ein nachgepflanzter Baum."""
	for type_id in ["lumber_camp", "sawmill"]:
		var home: Vector3 = _center(guest)
		var id := 0
		for step in 480:
			var spot := _ground(home + Vector3.LEFT.rotated(Vector3.UP, TAU * step / 16.0) * (14.0 + 3.0 * (step / 16)))
			# Im dichten Wald wird nicht nachgepflanzt: fuer die Pruefung einen lichten Platz nehmen
			if type_id == "lumber_camp" and world._nodes_near(spot.x, spot.z, 22.0).filter(func(n): return world.nodes[n]["kind"] == "wood").size() >= 14:
				continue
			if world._placement_problem(type_id, spot, 0.0, guest) == "":
				id = world._create_building(type_id, guest, spot, true)
				break
		_say("Gastgeber findet Platz fuer " + type_id, id > 0)
		if type_id == "lumber_camp" and id > 0:
			# Der Zufall trifft nicht immer freien Boden: wie im Spiel mehrmals versuchen
			for attempt in 5:
				if not world.nodes.values().any(func(n): return n.has("young")):
					world.workshop_sys._plant(world.entities[id])
			_say("Gastgeber hat einen Baum gepflanzt", world.nodes.values().any(func(n): return n.has("young")))


func _guest_workshop(type_id: String) -> int:
	for id in world.entities:
		if int(world.entities[id].get("owner", -1)) == world.local_id and String(world.entities[id].get("type", "")) == type_id:
			return int(id)
	return 0


func _guest_workshops() -> void:
	"""Gast: arbeitet mit denselben Befehlen wie ein Spieler am Bildschirm."""
	var saw := _guest_workshop("sawmill")
	if saw == 0:
		return
	var building: Dictionary = world.entities[saw]
	if trade == 0 and clock > 9.0:
		trade = 1
		trade_trees = world.nodes.values().filter(func(n): return n.has("young")).size()
		var node_id := int(building.get("farm_node", 0))
		_say("Gast kennt den Arbeitsplatz", world.nodes.has(node_id), str(node_id))
		_say("Gast sieht nachgepflanzten Baum", trade_trees > 0, str(trade_trees))
		var people: Array = world.entities.keys().filter(func(i): return int(world.entities[i].get("owner", -1)) == world.local_id and String(world.entities[i].get("type", "")) == "citizen")
		world._order_gather(people, node_id)
	elif trade == 1 and clock > 25.0:
		trade = 2
		_say("Gast sieht zwei Arbeiter", int(building.get("workers", 0)) == 2, str(building.get("workers", 0)))
		_say("Gast bekommt Bretter", int(world.players[world.local_id].get("planks", 0)) > 5000, str(world.players[world.local_id].get("planks", 0)))
		_say("Gast sieht Traeger", world.carrier_view.carriers.size() > 0, str(world.carrier_view.carriers.size()))
		world.selected.assign([saw])
		world._on_workshop()
	elif trade == 2 and clock > 28.0:
		trade = 3
		_say("Gast haelt Saegewerk an", bool(building.get("paused", false)))


func _say(label: String, ok: bool, detail: String = "") -> void:
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", detail)


func _center(pid: int) -> Vector3:
	return world._player_center(pid)


func _front(pid: int) -> Vector3:
	"""Aufstellungsort: ein Drittel des Weges von der eigenen Basis zum Gegner."""
	var other := guest if pid == 1 else 1
	var a: Vector3 = _center(pid)
	return a.lerp(_center(other), 0.3)


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, world._terrain_height(p.x, p.z), p.z)


func _place_armies() -> void:
	for pid in [1, guest]:
		world.players[pid]["epoch"] = 12
		for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
			world.players[pid][key] = 5000
		var front := _front(pid)
		var made := []
		var layout := [["short_sword", 6], ["stinger_soldier", 4], ["panzer", 3], ["howitzer_cannon", 2]]
		if extra > 0:
			# Lastprobe: zusaetzliche Infanterie in einem breiten Block
			layout.append(["long_sword", extra / 2])
			layout.append(["stinger_soldier", extra - extra / 2])
		var row := 0
		for entry in layout:
			for k in int(entry[1]):
				var width := mini(int(entry[1]), 30)
				var p := front + Vector3((k % width - width * 0.5) * 2.2, 0.0, (row - 1.5) * 3.0 + (k / width) * 2.2)
				if world._terrain_height(p.x, p.z) > float(world.get_script().get_script_constant_map()["SEA_LEVEL"]) + 0.3:
					made.append(world._create_unit(String(entry[0]), pid, _ground(p)))
			row += 1
		var base: Vector3 = _center(pid)
		var field := base.lerp(front, 0.4) + Vector3(0, 0, 14)
		if world._placement_problem("airport", field, 0.0, pid) != "":
			field = base + Vector3(0, 0, -22)
		var airport: int = world._create_building("airport", pid, _ground(field), true)
		var aa: int = world._create_building("aa_gun", pid, _ground(front + Vector3(0, 0, 9)), true)
		var planes := []
		var plane_types := ["f_15", "f_15", "b_17", "b_17"]
		if air_mode and pid == 1:
			plane_types.append("b_52")
		for type_id in plane_types:
			var plane: int = world._create_unit(type_id, pid, _ground(field))
			world._park_plane(world.entities[plane], airport)
			planes.append(plane)
		var water: Vector3 = world._nearest_water(front)
		var ships := []
		if water.distance_to(front) < 120.0:
			ships.append(world._create_unit("frigate_world_war", pid, water))
			ships.append(world._create_unit("u_boat", pid, water + Vector3(6, 0, 0)))
		army[pid] = {"ground": made, "planes": planes, "airport": airport, "aa": aa, "ships": ships}
		print("T HOST Armee ", pid, ": Boden=", made.size(), " Flugzeuge=", planes.size(), " Schiffe=", ships.size(), " Flughafen=", airport)


func _own_army() -> Array:
	var me: int = world.local_id
	var result := []
	for i in world.entities:
		var e: Dictionary = world.entities[i]
		if int(e.get("owner", -1)) == me and e.get("kind") == "unit" and String(e.get("type", "")) != "citizen":
			result.append(i)
	return result


func _attack(mine: Array) -> void:
	"""Wie ein Spieler: Bodentruppen per Angriffsbewegung, Flugzeuge und Schiffe per Zielbefehl."""
	var me: int = world.local_id
	var foe := guest if Net.is_host else 1
	var target_pos: Vector3 = _front(foe)
	var ground: Array = mine.filter(func(i): return not world._is_plane(world.entities[i]) and world.entities[i].get("role") != "naval")
	var planes: Array = mine.filter(func(i): return world._is_plane(world.entities[i]))
	var ships: Array = mine.filter(func(i): return world.entities[i].get("role") == "naval")
	world.selected.assign(ground)
	world._order_attack_move(ground, target_pos)
	var enemy_ground := []
	for i in world.entities:
		var e: Dictionary = world.entities[i]
		if int(e.get("owner", -1)) == foe and e.get("kind") == "unit" and not world._is_plane(e) and e.get("role") != "naval":
			enemy_ground.append(i)
	var enemy_planes: Array = world.entities.keys().filter(func(i): return int(world.entities[i].get("owner", -1)) == foe and world._is_plane(world.entities[i]))
	var fighters: Array = planes.filter(func(i): return world._fighter(world.entities[i]))
	var bombers: Array = planes.filter(func(i): return not world._fighter(world.entities[i]))
	if not enemy_planes.is_empty() and not fighters.is_empty():
		world._order_attack(fighters, int(enemy_planes[0]))
	if not enemy_ground.is_empty() and not bombers.is_empty():
		world._order_attack(bombers, int(enemy_ground[enemy_ground.size() / 2]))
	var enemy_ships: Array = world.entities.keys().filter(func(i): return int(world.entities[i].get("owner", -1)) == foe and world.entities[i].get("role") == "naval")
	if not ships.is_empty() and not enemy_ships.is_empty():
		world._order_attack(ships, int(enemy_ships[0]))
	print("T ", _side(), " Befehle (", me, "): Boden=", ground.size(), " Jaeger=", fighters.size(), " Bomber=", bombers.size(), " Schiffe=", ships.size(),
		" Ziele: Boden=", enemy_ground.size(), " Luft=", enemy_planes.size(), " See=", enemy_ships.size())


func _count_effects() -> int:
	var count := 0
	for child in world.get_children():
		var n := String(child.name).to_lower()
		if "effect" in n or "explosion" in n or "projectile" in n or "smoke" in n:
			count += 1
	return count
