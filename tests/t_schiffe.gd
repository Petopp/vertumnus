extends Node

const FLEET := ["war_raft", "fishing_boat_imperial", "battleship_bronze", "transport_atomic",
	"fishing_boat_trawler", "bismarck", "capital_ship"]
const SUBS := ["u_boat", "nautilus", "trident", "hunter_submarine", "missile_submarine"]

var world: GameWorld
var test_player := 0
var failures := 0
var output := ""


func _ready() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("T ", "ok " if ok else "FEHLER ", label)
	if not ok:
		failures += 1


func _shot(label: String) -> void:
	if output.is_empty():
		return
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	var frame := get_viewport().get_texture().get_image()
	if not frame.is_empty() and frame.get_width() > 1600:
		frame.resize(1600, roundi(float(frame.get_height()) * 1600.0 / frame.get_width()), Image.INTERPOLATE_LANCZOS)
	_check("Fensteraufnahme " + label, not frame.is_empty() and frame.save_png(output.path_join(label + ".png")) == OK)


func _camera(point: Vector3, zoom: float) -> void:
	world.camera_rig.position = point
	world.camera_base_position = Vector3(0, zoom, zoom * 0.96)


func _water_corridor() -> Vector3:
	# Freier Streifen für die Fahrt parallel zur Küste, mit Platz für den Trägerrumpf.
	var edge := world.COAST_END if world.map_shape == null else float(world.map_shape.sea_edge)
	var x := edge + 16.0
	for z in range(-160, 151, 10):
		if world._terrain_height(x, z) >= world.SEA_LEVEL:
			return Vector3.INF
	print("T Seeweg bei X=", x, " (Kartenbreite ", world.MAP_SIZE, ")")
	return Vector3(x, world.SEA_LEVEL, 0)


func _mesh_bounds(id: int) -> AABB:
	var visual: Node3D = world.entity_visuals[id]["root"]
	var model: Node3D = visual.get("model_root")
	var combined := AABB()
	var first := true
	for item in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := item as MeshInstance3D
		var bounds := mesh.global_transform * mesh.mesh.get_aabb()
		combined = bounds if first else combined.merge(bounds)
		first = false
	return combined


func _float_test(ocean: Vector3) -> void:
	var checked := 0
	var broken := PackedStringArray()
	for type_id in GameData.units:
		if String(GameData.units[type_id].get("role", "")) != "naval":
			continue
		var id := world._create_unit(type_id, test_player, ocean)
		var entry: Dictionary = world.entity_visuals.get(id, {})
		var visual: Node3D = entry.get("root")
		if visual == null or visual.get("model_root") == null:
			broken.append(String(type_id))
		else:
			var model: Node3D = visual.get("model_root")
			var bounds := _mesh_bounds(id)
			if model.scene_file_path.begins_with("res://assets/ships/") and absf(visual.global_position.y - world.SEA_LEVEL) < 0.02 and bounds.position.y < world.SEA_LEVEL and bounds.end.y > world.SEA_LEVEL and absf(bounds.size.z - world.naval_sys._ship_length(type_id)) < 0.08:
				checked += 1
			else:
				broken.append(String(type_id))
		world._collect_dead([id], false)
	_check("50 Rümpfe laden auf Soll-Länge und schneiden die Wasserlinie" + (" (" + ", ".join(broken) + ")" if not broken.is_empty() else ""), checked == 50)
	var ids := []
	for i in FLEET.size():
		var origin := ocean + Vector3(float(i % 2) * 25.0 - 8.0, 0, (floorf(i / 2.0) - 1.5) * 38.0)
		ids.append(world._create_unit(FLEET[i], test_player, origin))
	world.camera_rig.rotation.y = -0.49
	_camera(ocean + Vector3(3, 0, 0), 86)
	await get_tree().create_timer(1.0).timeout
	await _shot("01-flotte-wasserlinie")
	var ship: int = ids[3]
	var start: Vector3 = world.entities[ship]["pos"]
	world._order_move([ship], start + Vector3(0, 0, 45))
	await get_tree().create_timer(2.4).timeout
	var wake: CPUParticles3D = world.entity_visuals[ship]["root"].get_node("Wake")
	_check("Fahrender Frachter bleibt auf Wasserhöhe und erzeugt Kielwasser",
		world.entities[ship]["pos"].distance_to(start) > 1.0 and absf(world.entities[ship]["pos"].y - world.SEA_LEVEL) < 0.02 and wake.emitting)
	await _shot("02-frachter-in-fahrt")
	world._collect_dead(ids, false)


func _sub_test(ocean: Vector3) -> void:
	var ids := []
	for i in SUBS.size():
		ids.append(world._create_unit(SUBS[i], test_player, ocean + Vector3(0, 0, (i - 2) * 51.0)))
	world.selected.assign(ids)
	world._on_dive()
	_camera(ocean, 95)
	await get_tree().create_timer(0.65).timeout
	_check("Alle fünf U-Boot-Typen aufgetaucht", ids.all(func(id): return not world.entities[id]["submerged"] and _mesh_bounds(id).end.y > world.SEA_LEVEL))
	await _shot("03-u-boote-aufgetaucht")
	var hero := int(ids[2])
	_camera(Vector3(world.entities[hero]["pos"]), 36)
	world._on_dive()
	var gradual := false
	var record := false
	var deadline := Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var visual: Node3D = world.entity_visuals[hero]["root"]
		var depth := float(visual.get("dive"))
		var target := float(visual.get("dive_goal"))
		if depth > 0.1 and depth < target - 0.1:
			gradual = true
			if not record and depth > target * 0.27:
				record = true
				await _shot("04-u-boot-tauchgang")
				_camera(ocean, 95)  # Boote ausserhalb des Bildes ruhen absichtlich
		if ids.all(func(id): return _mesh_bounds(id).end.y < world.SEA_LEVEL - 0.05):
			break
	_check("Tauchbewegung verläuft in Zwischenstufen", gradual)
	for id in ids:
		var boat: Node3D = world.entity_visuals[id]["root"]
		print("T U-Boot %s: Tauchtiefe %.2f, Ziel %.2f, Oberkante %.2f, Wasser %.2f, getaucht %s, aktiv %s" % [world.entities[id]["type"], boat.dive, boat.dive_goal, _mesh_bounds(id).end.y, world.SEA_LEVEL, world.entities[id]["submerged"], boat.process_mode != Node.PROCESS_MODE_DISABLED])
	_check("Alle fünf U-Boote vollständig unter Wasser samt sichtbarem Marker", ids.all(func(id):
		var marker := (world.entity_visuals[id]["root"] as Node3D).get_node("SubMarker") as Node3D
		return world.entities[id]["submerged"] and _mesh_bounds(id).end.y < world.SEA_LEVEL - 0.05 and marker.visible))
	await _shot("05-u-boot-getaucht")
	world._on_dive()
	deadline = Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < deadline and ids.any(func(id): return float(world.entity_visuals[id]["root"].dive) > 0.04):
		await get_tree().process_frame
	for id in ids:
		var boat: Node3D = world.entity_visuals[id]["root"]
		print("T U-Boot %s: Tauchtiefe %.2f, Ziel %.2f, Oberkante %.2f, Wasser %.2f, getaucht %s, aktiv %s" % [world.entities[id]["type"], boat.dive, boat.dive_goal, _mesh_bounds(id).end.y, world.SEA_LEVEL, world.entities[id]["submerged"], boat.process_mode != Node.PROCESS_MODE_DISABLED])
	_check("Alle U-Boote vollständig aufgetaucht und ohne Unterwassermarker", ids.all(func(id):
		var marker := (world.entity_visuals[id]["root"] as Node3D).get_node("SubMarker") as Node3D
		return not world.entities[id]["submerged"] and float(world.entity_visuals[id]["root"].dive) < 0.05 and _mesh_bounds(id).end.y > world.SEA_LEVEL and not marker.visible))
	await _shot("06-u-boot-wieder-oben")
	world.selected.clear()
	world._collect_dead(ids, false)


func _carrier_test(ocean: Vector3, carrier_type: String, fighter: String, moving: bool) -> void:
	var carrier := world._create_unit(carrier_type, test_player, ocean)
	var base: Dictionary = world.entities[carrier]
	world.camera_rig.rotation.y = -0.87
	_camera(base["pos"], 53)
	await _shot(carrier_type + "-rumpf")
	world.camera_rig.rotation.y = -0.19
	if moving:
		world._order_move([carrier], ocean + Vector3(0, 0, 392))
		await get_tree().create_timer(2.0).timeout
	_check(carrier_type + " Ausgangslage", not moving or float(base.get("speed_now", 0.0)) > 1.0)
	var plane := world._create_unit(fighter, test_player, base["pos"])
	var pilot: Dictionary = world.entities[plane]
	pilot["fuel"] = float(GameData.units[fighter]["flight_time"])
	world._park_plane(pilot, carrier)
	_camera(base["pos"], 53)
	world.selected.assign([plane])
	# Regulärer Bewegungsbefehl startet den Jäger aus dem Hangar.
	world._order_move([plane], Vector3(base["pos"]) + Vector3(-78, 0, 67))
	var launch_recorded := false
	var launch_deck := false
	var deadline := Time.get_ticks_msec() + 12000
	while world.entities.has(plane) and pilot["air_state"] == "takeoff" and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		_camera(base["pos"], 53)
		var position: Vector3 = pilot["pos"]
		var runway: Dictionary = world.flight_sys._runway(base)
		var along := (position - Vector3(runway["center"])).dot(Vector3(runway["takeoff"]))
		if absf(along) < 12.0 and float(pilot.get("speed_now", 0.0)) > 1.0:
			launch_deck = absf(position.y - float(runway["deck"])) < 0.05
			if not launch_recorded:
				launch_recorded = true
				await _shot(carrier_type + "-start-auf-deck")
	_check(carrier_type + " rollt auf dem Deck und hebt ab", launch_deck and world.entities.has(plane) and pilot["air_state"] == "fly")
	if not world.entities.has(plane):
		world._collect_dead([carrier], false)
		return
	await _shot(carrier_type + "-abheben")
	# Das echte Kontextmenü löst den Anflug aus, ohne den Flugzustand im Test vorzugeben.
	world.selected.assign([plane])
	await get_tree().process_frame
	var strip: Dictionary = world.flight_sys._runway(base)
	var deck_point := Vector3(base["pos"])
	deck_point.y = float(strip["deck"])
	world._context_order(world.camera.unproject_position(deck_point))
	_check(carrier_type + " Rechtsklick auf Träger fordert Landung an", pilot["air_state"] == "return")
	if pilot["air_state"] != "return":
		world._land_planes(test_player, [plane], carrier)
	var approach := false
	var touchdown := false
	var moving_at_touchdown := false
	deadline = Time.get_ticks_msec() + 60000
	while world.entities.has(plane) and pilot["air_state"] != "hangar" and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		strip = world.flight_sys._runway(base)
		var forward := Vector3(strip["forward"])
		var offset := Vector3(pilot["pos"]) - Vector3(base["pos"])
		_camera(Vector3(base["pos"]) - forward * 12.0, 62)
		if pilot["air_state"] != "land":
			continue
		var along := offset.dot(forward)
		var lateral := absf(offset.dot(Vector3(forward.z, 0, -forward.x)))
		if not approach and along < -float(strip["half"]):
			approach = true
			await _shot(carrier_type + "-anflug")
		var entry: Dictionary = world.entity_visuals[plane]
		if not touchdown and absf(along) < float(strip["half"]) - 4.0 and lateral < 4.0 and float(entry.get("height", 16.0)) < 2.0:
			touchdown = true
			moving_at_touchdown = float(base.get("speed_now", 0.0)) > 0.8
			await _shot(carrier_type + "-aufsetzen")
	_check(carrier_type + " Endanflug und Aufsetzen auf dem Deck", approach and touchdown)
	if moving:
		_check(carrier_type + " beim Aufsetzen noch in Fahrt", moving_at_touchdown)
	await get_tree().process_frame
	_check(carrier_type + " nimmt den Jäger wieder an Bord auf",
		world.entities.has(plane) and pilot["air_state"] == "hangar" and int(pilot["home"]) == carrier and not world.entity_visuals[plane]["root"].visible)
	world.selected.clear()
	world._collect_dead([plane, carrier].filter(func(id): return world.entities.has(id)), false)


func _run() -> void:
	output = OS.get_environment("EE_SHIP_SHOTS")
	_check("Sichtbares Spielfenster", DisplayServer.get_name() != "headless")
	Net.map_seed = 4711
	Net.map_type = "small_islands"
	Net.map_scale = 1.25
	Net.start_epoch = 14
	var main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	var deadline := Time.get_ticks_msec() + 85000
	while (main.world == null or not main.world.setup_done or is_instance_valid(main.loading_notice)) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	world = main.world
	if world == null or not world.setup_done:
		_check("Partie aufgebaut", false)
		_finish()
		return
	world.start_delay = 0.0
	for player in world.players.values():
		player["ai"] = false
	world.fog_enabled = false
	world.fog.visible = false
	test_player = world.local_id
	var ocean := _water_corridor()
	_check("Inselpartie mit freiem Wasser für Träger aufgebaut", ocean != Vector3.INF)
	if ocean != Vector3.INF:
		await _float_test(ocean)
		await _sub_test(ocean)
		await _carrier_test(ocean + Vector3(0, 0, -115), "enterprise_carrier", "corsair", false)
		await _carrier_test(ocean + Vector3(0, 0, -130), "supercarrier", "f_14", true)
	_finish()


func _finish() -> void:
	print("T Fehler gesamt ", failures)
	QuitGuard.shutdown(failures)
