extends SceneTree
# Fotografiert die Stadtbilder der Webseite fuer Voelker mit eigenen Farbtoenen (data/civ_tones.json).
# Aufruf: Godot --path . --script tools/webseite/bilder.gd; schreibt webseite/bilder/bau/<volk>__<gebaeude>_<stufe>.jpg
# Stufen wie in webseite/seite.js. Die uebrigen Voelker nutzen Bilder aus uebersicht_gebaeude/bilder/.
const TIERS := {"house": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14], "settlement": [1], "town_center": [2, 3, 4, 5],
	"capitol": [6, 8, 10, 12, 14], "barracks": [1, 2, 3, 4, 5, 6, 8, 10, 12, 14]}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var data: Node = root.get_node("GameData")
	var visual_script: GDScript = load("res://scripts/game/model_visual.gd")
	var folder := ProjectSettings.globalize_path("res://webseite/bilder/bau/")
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
	var count := 0
	for civ in data.civ_tones["civs"]:
		for type_id in TIERS:
			for tier in TIERS[type_id]:
				var visual: Node3D = visual_script.new()
				visual.civ = civ
				view.add_child(visual)
				visual.setup(data.model_path_for(data.building_model_source(type_id, tier), civ), "building", 10.0, Color(0.2, 0.42, 0.9), 0.0)
				var box := AABB()
				for part in visual.find_children("*", "MeshInstance3D", true, false):
					var own: AABB = part.global_transform * part.get_aabb()
					box = own if box.size == Vector3.ZERO else box.merge(own)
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
				view.get_texture().get_image().save_jpg(folder + "%s__%s_%02d.jpg" % [civ, type_id, tier], 0.72)
				visual.free()
				count += 1
	print("Bilder: ", count)
	quit()
