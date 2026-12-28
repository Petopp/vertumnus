extends Node3D
# Gebaeude-Schau: alle Gebaeudemodelle nummeriert nebeneinander, zum Pruefen und Markieren.

signal closed

const ModelVisualScript := preload("res://scripts/game/model_visual.gd")
const GateVisualScript := preload("res://scripts/game/gate_visual.gd")
const BuildingVisualScript := preload("res://scripts/game/building_visual.gd")
const BuildingPlateScript := preload("res://scripts/game/building_plate.gd")

const SPACING_X := 24.0
const SPACING_Z := 28.0
const BARRIER_SCALE := 3.4
const OWNER_COLOR := Color(0.85, 0.2, 0.2)

# Werte fuer Gebaeude; die Buerger-Schau (citizen_gallery.gd) setzt eigene
var mark_file := "res://gebaeude_markiert.txt"
var near_zoom := 19.0
var far_zoom := 150.0
var closest := 8.0
var look_height := 3.0
var click_reach := 13.0

var entries: Array = []
var _building_gallery := false
var _loaded_buildings: Dictionary = {}
var _visible_cell := Vector2i(-10000, -10000)
var marked := {}
var current := 0
var camera: Camera3D
var pivot := Vector3.ZERO
var yaw := 0.0
var pitch := 0.75
var distance := 19.0
var info: Label


func _ready() -> void:
	_build_environment()
	_build_models()
	_load_marks()
	camera = Camera3D.new()
	camera.far = 900.0
	add_child(camera)
	camera.current = true
	_build_hud()
	_focus(0, near_zoom)


func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.30, 0.46, 0.66)
	sky_material.sky_horizon_color = Color(0.72, 0.78, 0.84)
	sky_material.ground_bottom_color = Color(0.18, 0.20, 0.16)
	sky_material.ground_horizon_color = Color(0.55, 0.60, 0.55)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.9
	env_node.environment = environment
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 4100)
	ground.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.34, 0.45, 0.24)
	material.roughness = 1.0
	ground.material_override = material
	ground.position = Vector3(80, -0.02, 1500)
	add_child(ground)


func _rows() -> Array:
	"""Je Gebaeudetyp eine Reihe: [Anzeigename, Typ, Liste aus (Beschriftung, Modellpfad)]."""
	var rows := []
	var types: Array = GameData.buildings.keys()
	for extra in GameData.building_models.keys():
		if not types.has(extra):
			types.append(extra)
	for type_id in types:
		var title := GameData.building_name(type_id)
		var models := []
		for epoch in GameData.building_models.get(type_id, []):
			models.append(["Epoche %d" % int(epoch), GameData.building_model_source(type_id, int(epoch))])
		if models.is_empty():
			models.append(["Platzhalter", ""])
		rows.append([title, String(type_id), models])
	# Varianten hinter dem Bestand anfügen, damit die Ansicht weiterhin mit den Grundmodellen beginnt.
	for region in GameData.building_regions:
		if region == "europe":
			continue
		var region_title := Loc.t(String(GameData.building_regions[region]["title"]))
		for type_id in GameData.building_models:
			var models := []
			for epoch in GameData.building_models[type_id]:
				var base := GameData.building_model_source(type_id, int(epoch))
				var path := GameData.regional_building_model(base, String(region))
				if not path.is_empty():
					models.append(["%s · Epoche %d" % [region_title, int(epoch)], path, region])
			if not models.is_empty():
				rows.append([GameData.building_name(type_id), String(type_id), models])
	return rows


func _build_models() -> void:
	_building_gallery = true
	var rows := _rows()
	for row in range(rows.size()):
		var title: String = rows[row][0]
		var type_id: String = rows[row][1]
		var models: Array = rows[row][2]
		for column in range(models.size()):
			var number := entries.size() + 1
			var path: String = GameData.model_path_for(models[column][1])
			var position_value := Vector3(column * SPACING_X, 0.0, row * SPACING_Z)
			var label := Label3D.new()
			label.text = "%d  %s\n%s" % [number, title, models[column][0]]
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			label.font_size = 64
			label.outline_size = 18
			label.pixel_size = 0.017
			label.position = position_value + Vector3(0.0, 0.4, 8.5)
			add_child(label)
			var look := String(models[column][0]).split(" ")
			var epoch := int(look[-1]) if look[-1].is_valid_int() else 10
			var region := String(models[column][2]) if models[column].size() > 2 else "europe"
			entries.append({"number": number, "title": title, "type": type_id, "look": models[column][0],
				"path": path, "position": position_value, "label": label, "row": row, "column": column,
				"epoch": epoch, "region": region})


func _show_nearby_buildings() -> void:
	if not _building_gallery:
		return
	var cell := Vector2i(roundi(pivot.x / SPACING_X), roundi(pivot.z / SPACING_Z))
	if cell == _visible_cell:
		return
	_visible_cell = cell
	# Rund um den Betrachtungspunkt nachladen, damit nicht alle Regionen zugleich im Baum stehen.
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		var nearby := absi(int(entry["column"]) - cell.x) <= 4 and absi(int(entry["row"]) - cell.y) <= 4
		(entry["label"] as Label3D).visible = nearby
		if nearby and not _loaded_buildings.has(index):
			_loaded_buildings[index] = _make_building(entry)
		elif not nearby and _loaded_buildings.has(index):
			(_loaded_buildings[index] as Node3D).queue_free()
			_loaded_buildings.erase(index)


func _make_building(entry: Dictionary) -> Node3D:
	var type_id := String(entry["type"])
	var definition: Dictionary = GameData.buildings.get(type_id, {})
	var size: Array = definition.get("size", [8.0, 5.0, 8.0])
	var path := String(entry["path"])
	var epoch := int(entry["epoch"])
	var visual: Node3D
	if not path.is_empty() and ResourceLoader.exists(path):
		visual = ModelVisualScript.new()
		visual.call("setup", path, "building", maxf(float(size[0]), float(size[2])), OWNER_COLOR, 0.0)
	else:
		visual = BuildingVisualScript.new()
		visual.call("setup", type_id, definition, OWNER_COLOR, GameData.palette_for(type_id))
	add_child(visual)
	visual.position = entry["position"]
	BuildingPlateScript.add(visual, type_id, epoch)
	if visual.get("model_root") != null:
		if type_id == "wall":
			(visual.get("model_root") as Node3D).scale = Vector3.ONE * BARRIER_SCALE
			visual.set("base_scale", Vector3.ONE * BARRIER_SCALE)
			visual.call("center_horizontally")
		elif type_id == "gate":
			var leaf := "res://assets/models/bld_gate_leaf_%02d.gltf" % epoch
			var regional_leaf := GameData.regional_building_model(leaf, String(entry["region"]))
			GateVisualScript.attach(visual, epoch, OWNER_COLOR, path,
				GameData.model_path_for(leaf) if regional_leaf.is_empty() else regional_leaf)
	return visual


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	info = Label.new()
	info.add_theme_font_size_override("font_size", 20)
	box.add_child(info)
	var help := Label.new()
	help.text = _help_text()
	help.add_theme_font_size_override("font_size", 14)
	box.add_child(help)


func _help_text() -> String:
	return "Pfeile links/rechts: Modell  |  hoch/runter: Gebäudetyp  |  Linksklick: ansehen\nQ/E oder rechte Maustaste ziehen: drehen (Rückseite!)  |  Mausrad: Zoom  |  WASD: schieben\nM: als schlecht markieren  |  O: Übersicht  |  Esc: zurück zum Menü"


func _focus(index: int, zoom: float) -> void:
	current = wrapi(index, 0, entries.size())
	pivot = entries[current]["position"] + Vector3(0.0, look_height, 0.0)
	distance = zoom
	_show_nearby_buildings()
	_refresh_info()


func _refresh_info() -> void:
	var entry: Dictionary = entries[current]
	info.text = "Nr. %d von %d: %s, %s%s\nMarkiert: %s" % [entry["number"], entries.size(), entry["title"], entry["look"],
		"   [SCHLECHT]" if marked.has(entry["number"]) else "",
		", ".join(marked.keys().map(func(n): return str(n))) if not marked.is_empty() else "nichts"]


func _toggle_mark() -> void:
	var number: int = entries[current]["number"]
	if marked.has(number):
		marked.erase(number)
	else:
		marked[number] = true
	(entries[current]["label"] as Label3D).modulate = Color(1.0, 0.35, 0.3) if marked.has(number) else Color.WHITE
	_save_marks()
	_refresh_info()


func _save_marks() -> void:
	var file := FileAccess.open(mark_file, FileAccess.WRITE)
	if file == null:
		return
	var numbers: Array = marked.keys()
	numbers.sort()
	for number in numbers:
		var entry: Dictionary = entries[number - 1]
		# Typ und Datei mitschreiben, damit die Liste auch bei neuer Nummerierung gilt
		file.store_line("%d;%s;%s;%s" % [number, entry["type"], entry["look"], entry["path"]])


func _load_marks() -> void:
	if not FileAccess.file_exists(mark_file):
		return
	for line in FileAccess.get_file_as_string(mark_file).split("\n", false):
		var parts := line.strip_edges().split(";")
		if parts.size() < 4:
			continue
		for entry in entries:
			if entry["type"] == parts[1] and entry["look"] == parts[2]:
				marked[entry["number"]] = true
				(entry["label"] as Label3D).modulate = Color(1.0, 0.35, 0.3)


func _step_row(direction: int) -> void:
	var row: int = entries[current]["row"]
	var rows: int = entries[-1]["row"] + 1
	var wanted := wrapi(row + direction, 0, rows)
	var column: int = entries[current]["column"]
	var best := current
	for index in range(entries.size()):
		if entries[index]["row"] == wanted and entries[index]["column"] <= column:
			best = index
	_focus(best, distance)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(closest, distance * 0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(260.0, distance * 1.14)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_click(event.position)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		yaw -= event.relative.x * 0.008
		pitch = clampf(pitch + event.relative.y * 0.005, 0.12, 1.45)
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_RIGHT:
				_focus(current + 1, distance)
			KEY_LEFT:
				_focus(current - 1, distance)
			KEY_DOWN:
				_step_row(1)
			KEY_UP:
				_step_row(-1)
			KEY_M:
				_toggle_mark()
			KEY_O:
				distance = far_zoom if distance < far_zoom * 0.66 else near_zoom
			KEY_ESCAPE:
				closed.emit()


func _click(screen: Vector2) -> void:
	var origin := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	if direction.y >= -0.001:
		return
	# Schnitt etwas ueber dem Boden, damit auch Klicks auf Daecher treffen
	var point := origin + direction * ((look_height - origin.y) / direction.y)
	var best := -1
	var best_distance := click_reach
	for index in range(entries.size()):
		var gap: float = Vector2(entries[index]["position"].x - point.x, entries[index]["position"].z - point.z).length()
		if gap < best_distance:
			best = index
			best_distance = gap
	if best >= 0:
		_focus(best, distance)


func _process(delta: float) -> void:
	var turn := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	yaw += turn * delta * 1.8
	var move := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if move != Vector2.ZERO:
		var step := Vector3(move.x, 0.0, move.y).rotated(Vector3.UP, yaw)
		pivot += step * delta * distance * 0.8
	_show_nearby_buildings()
	var offset := Vector3(0.0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw) * distance
	camera.position = pivot + offset
	camera.look_at(pivot, Vector3.UP)
