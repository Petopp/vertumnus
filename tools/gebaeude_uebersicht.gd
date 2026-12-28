extends SceneTree
# Fotografiert alle Gebaeudemodelle fuer die Uebersicht zum Ankreuzen und schreibt die Liste je Epoche.
# Aufruf: Godot --path . --script tools/gebaeude_uebersicht.gd, danach python3 tools/gebaeude_uebersicht.py
const OUT := "res://uebersicht_gebaeude/"
const REGIONS := ["europe", "mediterranean", "central_asia", "east_asia", "north_america"]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var data: Node = root.get_node("GameData")
	var view := SubViewport.new()
	view.size = Vector2i(400, 320)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.36, 0.42, 0.28)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.environment.ambient_light_energy = 0.45
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees.x = -42
	view.add_child(camera)
	var done := {}
	var epochs := []
	var types: Array = data.buildings.keys()
	for epoch in range(1, 16):
		var list := []
		for type_id in types:
			var first := int(data.buildings.get(type_id, {}).get("epoch", 1))
			var tiers: Array = data.building_models.get(type_id, [])
			if epoch < first or epoch > int(data.buildings.get(type_id, {}).get("last_epoch", 15)) or tiers.is_empty():
				continue
			var best := int(tiers[0])
			for tier in tiers:
				if int(tier) <= epoch:
					best = int(tier)
			var pictures := []
			for region in REGIONS:
				var source: String = data.building_model_source(type_id, best)
				var path: String = data.regional_building_model(source, region)
				if path.is_empty():
					path = data.model_path_for(source)
				var file := "tor_%s_%02d" % [region, best] if type_id == "gate" else path.trim_prefix("res://assets/buildings/").trim_suffix(".glb").replace("/", "__")
				if not done.has(file):
					done[file] = await _photo(view, camera, path, file, type_id, best, region)
				pictures.append(file if done[file] else "")
			list.append({"typ": type_id, "name": data.building_name(type_id), "stufe": best, "bilder": pictures})
		epochs.append({"nummer": epoch, "name": data.epochs[epoch - 1]["de"], "gebaeude": list})
	var out := FileAccess.open(OUT + "liste.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(epochs, "\t"))
	out.close()
	print("Bilder: ", done.size(), " fehlend: ", done.keys().filter(func(k): return not done[k]))
	quit()


func _photo(view: SubViewport, camera: Camera3D, path: String, file: String, type_id: String, tier: int, region: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var model: Node3D
	if type_id == "gate":                                    # im Spiel aus Turm, Pfosten und Torblatt zusammengesetzt
		var data: Node = root.get_node("GameData")
		var source := "res://assets/models/bld_gate_leaf_%02d.gltf" % tier
		var leaf: String = data.regional_building_model(source, region)
		model = load("res://scripts/game/model_visual.gd").new()
		view.add_child(model)
		model.call("setup", path, "building", 4.0, Color(0.2, 0.42, 0.9), 0.0)
		load("res://scripts/game/gate_visual.gd").attach(model, tier, Color(0.2, 0.42, 0.9), path, data.model_path_for(source) if leaf.is_empty() else leaf)
	else:
		model = load(path).instantiate()
		view.add_child(model)
	if type_id in ["wall", "gate"]:                          # Laengsseite zeigen
		model.rotation.y = PI / 2.0
	var box := AABB()
	var started := false
	for part in model.find_children("*", "MeshInstance3D", true, false):
		var own: AABB = part.global_transform * part.get_aabb()
		box = box.merge(own) if started else own
		started = true
		for i in part.mesh.get_surface_count():
			var material = part.mesh.surface_get_material(i)
			if material is BaseMaterial3D and "Player" in material.resource_name:
				material = material.duplicate()
				material.albedo_color = Color(0.2, 0.42, 0.9)
				part.set_surface_override_material(i, material)
	var low := Vector2(INF, INF)
	var high := -low
	for i in 8:                                              # Bildausschnitt aus den acht Ecken
		var p: Vector3 = camera.global_transform.basis.inverse() * box.get_endpoint(i)
		low = low.min(Vector2(p.x, p.y))
		high = high.max(Vector2(p.x, p.y))
	var middle := (low + high) / 2.0
	camera.size = maxf(high.y - low.y, (high.x - low.x) * 0.8) * 1.06
	camera.far = 200.0 + camera.size * 4.0
	camera.position = camera.basis * Vector3(middle.x, middle.y, 60.0 + camera.size * 2.0)
	for i in 3:
		await process_frame
	RenderingServer.force_draw(false)                        # auch wenn das Fenster verdeckt ist
	view.get_texture().get_image().save_jpg(OUT + "bilder/%s.jpg" % file, 0.72)
	model.queue_free()
	return true
