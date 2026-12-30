extends RefCounted
# Bewegung in den Betrieben: Saege, Axt, Lore, Foerderkorb, Rauch und Glut. Reine Anzeige auf jedem Rechner,
# nur nahe an der Kamera und nur, solange dort wirklich gearbeitet wird. Modelle: tools/textured_betriebe.py

const ModelVisualScript := preload("res://scripts/game/model_visual.gd")
const FOLDER := "res://assets/vehicles/teil_%s.glb"
## [Teil, Ort im Gebaeudemodell, Bewegung]
const PARTS := {
	"hole": [],
	"lumber_camp": [],
	"stonecutter": [],
	"sawmill": [["saege", Vector3(-0.1, 0.62, -0.18), "spin"], ["stamm", Vector3(-0.9, 0.68, -0.5), "slide"]],
	"mine": [["lore", Vector3(0.0, 0.1, 0.6), "tram"]],
	"pit": [["seilscheibe", Vector3(0.0, 3.42, -0.3), "wind"], ["kuebel", Vector3(0.0, 0.2, -0.3), "hoist"]],
	"charcoal_kiln": [],
	"smelter": [],
	"armory": [],
	"brickworks": [],
	"oil_pump": [["pumpe", Vector3(0.0, 2.05, -0.4), "nod"]],
	"refinery": [],
	"bakery": [],
	"concrete_plant": [["trommel", Vector3(0.45, 2.3, -0.95), "spin"]],
	"electronics_plant": [],
	"power_plant": [],
	"solar_park": [["rotor", Vector3(2.6, 5.72, -0.85), "breeze"]],
}
const SMOKE := {"charcoal_kiln": Vector3(-0.95, 1.85, -0.75), "smelter": Vector3(1.75, 3.65, -1.35), "armory": Vector3(1.6, 3.2, -1.3), "brickworks": Vector3(-0.9, 2.75, -1.5), "refinery": Vector3(2.9, 4.8, -2.4), "bakery": Vector3(1.5, 2.75, -1.25), "power_plant": Vector3(2.25, 4.65, -1.9)}
## Ort, Groesse, liegt flach
const GLOW := {"smelter": [Vector3(-0.6, 0.43, 0.425), Vector2(0.66, 0.56), false], "charcoal_kiln": [Vector3(-0.95, 1.83, -0.75), Vector2(0.34, 0.34), true], "armory": [Vector3(1.6, 0.88, -1.3), Vector2(0.7, 0.7), true],
	"brickworks": [Vector3(-0.9, 0.38, 0.05), Vector2(0.64, 0.6), false], "refinery": [Vector3(2.9, 4.6, -2.4), Vector2(0.34, 0.6), false],
	"bakery": [Vector3(1.5, 0.6, 0.215), Vector2(0.52, 0.38), false]}
const SPARKS := {"armory": Vector3(0.6, 0.65, 0.9), "smelter": Vector3(-0.6, 0.4, 0.7), "lumber_camp": Vector3(0.35, 0.3, 1.0), "stonecutter": Vector3(0.35, 0.5, 1.0), "sawmill": Vector3(-0.1, 0.5, -0.2)}
## Arbeitsplaetze auf dem Hof, je Arbeiter eine Runde: [Standort, Blick auf, Taetigkeit, danach etwas tragen].
## Alles in Metern im Gebaeudemodell, vorn ist +z.
const DUTIES := {
	# Grube der ersten Epochen: einer unten im Loch, die anderen draussen vor dem Wall
	"hole": [
		[[Vector2(-0.35, -0.15), Vector2(-0.35, -0.8), "stone", false]],
		[[Vector2(0.75, 1.55), Vector2(1.5, 1.2), "stone", false], [Vector2(1.5, 2.05), Vector2(1.5, 1.2), "stone", false]],
		[[Vector2(0.05, 1.75), Vector2(0.4, 1.85), "food", true], [Vector2(0.7, 2.15), Vector2(1.5, 1.2), "food", false]],
		[[Vector2(1.35, -1.15), Vector2(1.75, -1.65), "stone", true], [Vector2(1.75, 0.35), Vector2(1.5, 1.2), "food", false]],
	],
	"sawmill": [
		[[Vector2(-0.95, 0.75), Vector2(-0.95, -0.5), "wood", false], [Vector2(-1.9, 0.75), Vector2(-2.0, 1.5), "wood", true]],
		[[Vector2(0.95, 0.75), Vector2(0.75, -0.5), "wood", true], [Vector2(1.05, 1.35), Vector2(1.8, 1.3), "food", false]],
	],
	"charcoal_kiln": [
		[[Vector2(-0.9, 0.85), Vector2(-0.95, -0.75), "food", false], [Vector2(-0.6, 1.35), Vector2(0.2, 1.45), "stone", true]],
		[[Vector2(0.5, 0.75), Vector2(1.35, 0.15), "food", false], [Vector2(0.45, -1.3), Vector2(1.3, -1.6), "wood", true]],
	],
	"armory": [
		[[Vector2(0.6, 1.5), Vector2(0.6, 0.9), "metal", true], [Vector2(-1.4, 0.75), Vector2(-1.4, 1.35), "food", false]],
		[[Vector2(1.45, -0.25), Vector2(1.6, -1.3), "food", false], [Vector2(1.6, 1.15), Vector2(1.6, 1.75), "metal", true]],
	],
	"brickworks": [
		[[Vector2(1.0, -0.2), Vector2(1.5, -1.3), "food", true], [Vector2(0.4, 1.75), Vector2(0.4, 1.1), "stone", false]],
		[[Vector2(-0.6, 0.65), Vector2(-0.9, -0.2), "food", true], [Vector2(1.1, 1.75), Vector2(1.7, 1.5), "build", false]],
	],
	"oil_pump": [
		[[Vector2(1.5, 0.35), Vector2(1.35, -0.4), "build", false], [Vector2(-0.2, 1.75), Vector2(-0.2, 1.3), "build", false]],
		[[Vector2(-1.75, 0.2), Vector2(-1.25, -0.3), "build", false], [Vector2(-1.4, -1.2), Vector2(-1.75, -1.6), "food", true]],
	],
	"refinery": [
		[[Vector2(0.35, 0.8), Vector2(0.35, 0.3), "build", false], [Vector2(1.45, 1.4), Vector2(2.2, 2.1), "build", false]],
		[[Vector2(-2.1, 1.05), Vector2(-2.1, 1.6), "food", true], [Vector2(-0.4, -0.7), Vector2(0.35, -1.6), "build", false]],
		[[Vector2(1.3, -0.9), Vector2(1.35, -1.7), "build", false], [Vector2(-1.0, 1.9), Vector2(-1.7, 1.8), "food", true]],
	],
	"bakery": [
		[[Vector2(1.5, 1.0), Vector2(1.5, 0.0), "food", true], [Vector2(-0.55, 2.0), Vector2(-0.55, 1.45), "food", false]],
		[[Vector2(-1.5, 1.5), Vector2(-1.95, 1.1), "food", true], [Vector2(0.75, 1.45), Vector2(-0.3, 1.45), "food", false]],
	],
	"concrete_plant": [
		[[Vector2(0.45, -0.3), Vector2(0.45, -1.3), "build", false], [Vector2(1.95, 1.9), Vector2(2.55, 1.0), "stone", true]],
		[[Vector2(-1.0, 0.5), Vector2(-2.0, 1.4), "build", false], [Vector2(0.45, 2.0), Vector2(-0.4, 1.8), "food", true]],
	],
	"electronics_plant": [
		[[Vector2(0.0, 2.35), Vector2(0.0, 1.7), "build", false], [Vector2(1.25, 1.2), Vector2(1.25, 0.5), "food", true]],
		[[Vector2(1.75, 1.75), Vector2(2.4, 1.4), "food", true], [Vector2(-1.1, 1.2), Vector2(-1.7, 1.75), "build", false]],
	],
	"smelter": [
		[[Vector2(0.45, 2.1), Vector2(0.45, 1.5), "metal", true], [Vector2(-1.35, 2.35), Vector2(-1.45, 1.5), "food", false]],
		[[Vector2(1.35, 1.35), Vector2(1.35, 0.55), "stone", true], [Vector2(-0.3, 1.15), Vector2(-0.6, 0.2), "food", false]],
		[[Vector2(1.45, 1.75), Vector2(2.2, 1.35), "stone", true], [Vector2(-1.1, 1.05), Vector2(-0.7, 0.2), "food", false]],
	],
	"mine": [
		[[Vector2(0.75, 0.75), Vector2(1.45, 0.55), "stone", false], [Vector2(0.7, 1.35), Vector2(1.5, 1.6), "stone", false]],
		[[Vector2(1.15, -0.05), Vector2(1.5, -1.3), "stone", true], [Vector2(0.85, 0.35), Vector2(1.45, 0.55), "food", false]],
		[[Vector2(-1.4, 0.0), Vector2(-1.5, -1.3), "stone", true], [Vector2(-0.7, 1.5), Vector2(0.0, 1.5), "food", false]],
		[[Vector2(-0.75, 2.1), Vector2(0.0, 1.9), "food", true], [Vector2(0.6, 2.2), Vector2(1.5, 1.7), "stone", false]],
	],
	"pit": [
		[[Vector2(-1.35, -0.3), Vector2(0.0, -0.3), "food", false]],
		[[Vector2(0.75, 1.55), Vector2(1.5, 1.2), "stone", false], [Vector2(1.5, 2.05), Vector2(1.5, 1.2), "stone", false]],
		[[Vector2(0.0, 0.95), Vector2(0.0, -0.3), "food", true], [Vector2(-1.3, -1.0), Vector2(-1.8, -1.45), "stone", false]],
		[[Vector2(1.3, -0.3), Vector2(0.0, -0.3), "stone", true], [Vector2(1.2, 0.5), Vector2(1.5, 1.2), "food", false]],
	],
}
## So lange bleibt jemand an einer Station, so schnell geht es zur naechsten
const STAY := 6.0
const PLANTING := 6.0
const PACE := 1.7
const TOP := 75.0
const REACH := 85.0
const MOST := 24
## Hier arbeitet niemand, der ein Geraeusch ausloest
const HUM := {"power_plant": "power_hum", "solar_park": "wind_turbine", "oil_rig": "pumpjack"}

var w: GameWorld
var running := []
## Einheit -> [Betrieb, Platz]
var seats := {}
var timer := 0.0
var clock := 0.0
## Betriebsart -> frueheste Zeit fuer das naechste Geraeusch: mehrere gleiche Anlagen klingen nicht durcheinander
var hum_at := {}
## Wer gerade einen Baum setzt: [Figur, verbleibende Zeit]
var planters := []


func _init(world: GameWorld) -> void:
	w = world


func show_planting(node: Dictionary) -> void:
	"""Jemand hockt kurz am neuen Setzling, dazu ein gruener Ring fuer den Besitzer. Reine Anzeige."""
	var spot: Vector3 = node["pos"]
	var owner := int(node.get("planter", 0))
	if DisplayServer.get_name() == "headless" or w.camera.position.y > TOP or w.camera_rig.position.distance_to(spot) > REACH or not w.players.has(owner):
		return
	if owner == w.local_id:
		w._order_marker(spot, Color(0.35, 1.0, 0.35), 1.1)
	elif w._in_fog(spot):
		return
	var look := ModelVisualScript.citizen_look(int(w.players[owner].get("epoch", 1)), int(spot.x) % 2 == 0)
	var figure := ModelVisualScript.new()
	figure.setup("res://assets/models/%s.gltf" % look, "unit", 0.0, w._player_color(owner), 0.0)
	figure.add_variant("farm", "res://assets/models/%s_farm.gltf" % look)
	figure.position = spot + Vector3(0.0, 0.0, 1.0)
	figure.rotation.y = PI
	w.visual_root.add_child(figure)
	planters.append([figure, PLANTING])


func _plant_on(delta: float) -> void:
	for entry in planters.duplicate():
		entry[1] -= delta
		if entry[1] <= 0.0 or not is_instance_valid(entry[0]):
			if is_instance_valid(entry[0]):
				entry[0].queue_free()
			planters.erase(entry)
		else:
			entry[0].animate(delta, "gather", false, "food")


func update(delta: float) -> void:
	clock += delta
	_plant_on(delta)
	timer -= delta
	if timer <= 0.0:
		timer = 0.5
		_choose()
	for item in running:
		if is_instance_valid(item["root"]):
			_move(item, delta)
			if item.has("figure"):
				item["figure"].animate(delta, "gather", false, w.workshop_sys.CAMPS[item["type"]])
				item["figure"].advance_animation(delta, 1)


func _choose() -> void:
	"""Welche Betriebe sind nahe genug und arbeiten gerade?"""
	var before := running
	running = []
	var near: bool = w.camera.position.y < TOP
	var middle: Vector3 = w.camera_rig.position
	for id in w.entities:
		var building: Dictionary = w.entities[id]
		var type_id := String(building.get("type", ""))
		if type_id == "oil_rig" and near and middle.distance_to(building["pos"]) < REACH and int(building.get("left", 0)) > 0:
			_hum(type_id, building)
		if not PARTS.has(type_id) or not w.entity_visuals.has(id) or float(building.get("build_progress", 1.0)) < 1.0:
			continue
		var entry: Dictionary = w.entity_visuals[id]
		if not entry.has("machinery"):
			entry["machinery"] = _install(entry, _design(building), building)
		var item: Dictionary = entry["machinery"]
		if item.is_empty() or not near or running.size() >= MOST or not _at_work(building):
			continue
		if middle.distance_to(building["pos"]) < REACH and (entry["root"] as Node3D).visible:
			running.append(item)
			_hum(type_id, building)
	_seat_workers()
	for item in before:
		if not running.has(item):
			_switch(item, false)
	for item in running:
		_switch(item, true)


func _design(building: Dictionary) -> String:
	"""In den ersten drei Epochen ist die Grube noch ein offenes Loch ohne Foerderturm (data/building_models.json)."""
	var early: bool = building["type"] == "pit" and int(w.players.get(int(building["owner"]), {}).get("epoch", 1)) < 4
	return "hole" if early else String(building["type"])


func _hum(type_id: String, building: Dictionary) -> void:
	if HUM.has(type_id) and int(building["owner"]) == w.local_id and float(building.get("build_progress", 1.0)) >= 1.0 and clock >= float(hum_at.get(type_id, 0.0)):
		hum_at[type_id] = clock + randf_range(5.0, 7.0)
		w._work_sound(HUM[type_id], building["pos"], -13.0)


func _at_work(building: Dictionary) -> bool:
	if building["type"] == "solar_park":
		return true
	return bool(building.get("running", false)) if w.power_sys.is_plant(building) else w.workshop_sys.busy(building)


func _seat_workers() -> void:
	"""Jedem Arbeiter einen Platz auf dem Hof geben; wer schon einen hat, behaelt ihn."""
	var taken := {}
	var fresh: Array = []
	var before := seats
	seats = {}
	for id in w.entities:
		var entity: Dictionary = w.entities[id]
		if String(entity.get("state", "")) != "gather":
			continue
		var node: Dictionary = w.nodes.get(int(entity.get("gather_node", 0)), {})
		if not DUTIES.has(String(node.get("workshop", ""))):
			continue
		var home := int(node["farm"])
		if before.has(id) and int(before[id][0]) == home and not taken.has([home, before[id][1]]):
			seats[id] = before[id]
			taken[[home, before[id][1]]] = true
		else:
			fresh.append([id, home])
	for pair in fresh:
		var place := 0
		while taken.has([pair[1], place]):
			place += 1
		taken[[pair[1], place]] = true
		seats[pair[0]] = [pair[1], place]


func pose(id: int, entity: Dictionary, entry: Dictionary, delta: float) -> Dictionary:
	"""Stellt Arbeiter auf den Hof ihres Betriebs, nur in der Anzeige. Leer: die Figur steht, wo die Einheit ist.
	Gibt sonst zurueck, was sie gerade tut."""
	var body: Node3D = entry["root"]
	var seat: Array = seats.get(id, [])
	var home: Dictionary = w.entity_visuals.get(int(seat[0]), {}) if not seat.is_empty() else {}
	if home.is_empty() or String(entity.get("state", "")) != "gather" or home["visual"].get("model_root") == null:
		if not entry.has("yard"):
			return {}
		# Vom Hof zurueck zur wirklichen Stelle, etwas schneller als Laufen
		var gap: Vector3 = entity["pos"] - entry["yard"]
		if gap.length() < 0.3 or gap.length() > 12.0:
			entry.erase("yard")
			body.position = entity["pos"]
			return {}
		entry["yard"] += gap.limit_length(delta * 9.0)
		body.position = entry["yard"]
		w._face_direction(body, Vector3(gap.x, 0.0, gap.z))
		return {"moving": true, "state": "move", "task": ""}
	var building: Dictionary = w.entities.get(int(seat[0]), {})
	var rounds: Array = DUTIES[_design(building)]
	var round_trip: Array = rounds[int(seat[1]) % rounds.size()]
	var stop: Array = round_trip[int(entry.get("stop", 0)) % round_trip.size()]
	var model: Node3D = home["visual"].get("model_root")
	var goal := model.to_global(Vector3(stop[0].x, 0.05, stop[0].y))
	if not entry.has("yard"):
		entry["yard"] = body.position
	var way: Vector3 = goal - entry["yard"]
	if way.length() > 0.08:
		entry["yard"] += way.limit_length(delta * PACE)
		body.position = entry["yard"]
		w._face_direction(body, Vector3(way.x, 0.0, way.z))
		return {"moving": true, "state": "to_drop" if entry.get("laden", false) else "move", "task": ""}
	body.position = entry["yard"]
	var look := model.to_global(Vector3(stop[1].x, 0.05, stop[1].y)) - body.position
	w._face_direction(body, Vector3(look.x, 0.0, look.z))
	if not w.workshop_sys.busy(building, false):
		return {"moving": false, "state": "gather", "task": "wait"}
	entry["stay"] = float(entry.get("stay", STAY + float(id % 5) * 0.6)) - delta
	if float(entry["stay"]) <= 0.0:
		entry["stay"] = STAY + float(id % 5) * 0.6
		entry["laden"] = stop[3]
		entry["stop"] = (int(entry.get("stop", 0)) + 1) % round_trip.size()
	return {"moving": false, "state": "build" if stop[2] == "build" else "gather", "task": stop[2]}


func _install(entry: Dictionary, type_id: String, building: Dictionary) -> Dictionary:
	var model: Node3D = entry["visual"].get("model_root")
	if model == null:
		return {}
	var item := {"root": model, "type": type_id, "parts": [], "phase": float(int(building["id"]) % 17) * 0.4, "spark": 0.0}
	for part in PARTS[type_id]:
		var node := ModelVisualScript.new()
		node.setup(FOLDER % part[0], "cargo", 10.0, Color.WHITE, 0.0)
		node.position = part[1]
		model.add_child(node)
		item["parts"].append([node, part[1], part[2]])
	if w.workshop_sys.CAMPS.has(type_id):
		# Am Hackklotz oder Steinblock arbeitet jemand mit; die anderen sind draussen im Umkreis. Reine Anzeige wie die Traeger
		var owner := int(building["owner"])
		var look := ModelVisualScript.citizen_look(int(w.players.get(owner, {}).get("epoch", 1)), int(building["id"]) % 2 == 1)
		var figure := ModelVisualScript.new()
		figure.setup("res://assets/models/%s.gltf" % look, "unit", 0.0, w._player_color(owner), 0.0)
		var task := "chop" if type_id == "lumber_camp" else "mine"
		figure.add_variant(task, "res://assets/models/%s_%s.gltf" % [look, task])
		figure.visible = false
		figure.position = Vector3(1.1, 0.05, 1.25)
		figure.rotation.y = atan2(-0.75, -0.25)
		model.add_child(figure)
		item["figure"] = figure
	if DisplayServer.get_name() == "headless":
		return item
	if SMOKE.has(type_id):
		item["smoke"] = _smoke(model, SMOKE[type_id], type_id == "charcoal_kiln")
	if GLOW.has(type_id):
		item["glow"] = _glow(model, GLOW[type_id])
	return item


func _smoke(model: Node3D, spot: Vector3, pale: bool) -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	smoke.emitting = false
	smoke.amount = 16
	smoke.lifetime = 4.0
	smoke.local_coords = false
	smoke.direction = Vector3(0.25, 1.0, 0.1)
	smoke.spread = 9.0
	smoke.gravity = Vector3(0.12, 0.05, 0.0)
	smoke.initial_velocity_min = 0.7
	smoke.initial_velocity_max = 1.1
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.2
	var growth := Curve.new()
	growth.add_point(Vector2(0.0, 0.35))
	growth.add_point(Vector2(1.0, 1.0))
	smoke.scale_amount_curve = growth
	var tone := Color(0.78, 0.78, 0.76) if pale else Color(0.3, 0.29, 0.28)
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(tone, 0.0), Color(tone, 0.5), Color(tone, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	smoke.color_ramp = fade
	var puff := SphereMesh.new()
	puff.radius = 0.55
	puff.height = 1.1
	puff.radial_segments = 8
	puff.rings = 4
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.vertex_color_use_as_albedo = true
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.material = haze
	smoke.mesh = puff
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.position = spot
	model.add_child(smoke)
	return smoke


func _glow(model: Node3D, spec: Array) -> MeshInstance3D:
	var pane := QuadMesh.new()
	pane.size = spec[1]
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(1.0, 0.45, 0.1)
	pane.material = fire
	var glow := MeshInstance3D.new()
	glow.mesh = pane
	glow.position = spec[0]
	glow.rotation.x = -PI * 0.5 if spec[2] else 0.0
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.visible = false
	model.add_child(glow)
	return glow


func _switch(item: Dictionary, on: bool) -> void:
	if not is_instance_valid(item["root"]):
		return
	if item.has("smoke"):
		item["smoke"].emitting = on
	if item.has("glow"):
		item["glow"].visible = on
	if item.has("figure"):
		item["figure"].visible = on


func _move(item: Dictionary, delta: float) -> void:
	var time: float = clock + item["phase"]
	for part in item["parts"]:
		var node: Node3D = part[0]
		var home: Vector3 = part[1]
		match String(part[2]):
			"spin":
				node.rotation.z -= delta * 7.0
			"breeze":
				node.rotation.z -= delta * (1.6 + 0.5 * sin(time * 0.3))
			"wind":
				node.rotation.z = sin(time * 0.8) * 6.0
			"hoist":
				# Kuebel kommt aus dem dunklen Schacht hoch, oben kurze Pause
				node.position.y = home.y + lerpf(-0.75, 0.95, smoothstep(-0.7, 0.7, sin(time * 0.8)))
			"slide":
				node.position.x = home.x + fmod(time * 0.18, 1.0) * 1.1
			"nod":
				node.rotation.z = sin(time * 1.7) * 0.2
			"tram":
				node.position.z = home.z + sin(time * 0.7) * 1.25
	if item.has("glow"):
		var heat := 0.75 + 0.15 * sin(time * 9.0) + 0.1 * sin(time * 23.0)
		(item["glow"].mesh.material as StandardMaterial3D).albedo_color = Color(1.0, 0.25 + 0.4 * heat, 0.06 + 0.12 * heat)
	if SPARKS.has(item["type"]):
		item["spark"] = float(item["spark"]) - delta
		if float(item["spark"]) <= 0.0:
			item["spark"] = 1.25
			w.effect_sys._spawn_effect_local("sparks" if item["type"] in ["smelter", "armory"] else "chips", item["root"].to_global(SPARKS[item["type"]]), 1.0)
