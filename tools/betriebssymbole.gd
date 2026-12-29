extends SceneTree
## Knopfsymbole der Betriebe aus den eigenen Modellen, Waren siehe warensymbole.gd (Fenster noetig, nicht --headless):
##   Godot --path . -s tools/betriebssymbole.gd -- [Ordner fuer grosse Probebilder]

const ICONS := "res://assets/oberflaeche/icons/"
const BUILDINGS := {"lumber_camp": "bld_lumber_camp_02", "sawmill": "bld_sawmill_03", "mine": "bld_mine_02", "pit": "bld_pit_01", "charcoal_kiln": "bld_charcoal_kiln_03", "smelter": "bld_smelter_05",
	"armory": "bld_armory_05", "warehouse": "bld_warehouse_02", "brickworks": "bld_brickworks_03", "oil_pump": "bld_oil_pump_09", "refinery": "bld_refinery_09", "oil_rig": "bld_oil_rig_10"}
const UNITS := {"geologist": "symbol_geologe"}
const SHIPS := {"survey_ship": "survey_ship", "oil_tanker": "oil_tanker"}
const SAMPLES := ["schild_oil", "teil_pumpe"]

var view: SubViewport
var camera: Camera3D
var surroundings: Environment


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_stage()
	for id in BUILDINGS:
		var image: Image = await _shoot("res://assets/buildings/%s.glb" % BUILDINGS[id], true)
		_save(image, ICONS + id + ".png", 64, args, id)
	for id in UNITS:
		var image: Image = await _shoot("res://assets/vehicles/%s.glb" % UNITS[id], true)
		_save(image, ICONS + id + ".png", 64, args, id)
	for id in SHIPS:
		var image: Image = await _shoot("res://assets/ships/%s.glb" % SHIPS[id], true)
		_save(image, ICONS + id + ".png", 64, args, id)
	if not args.is_empty():
		for id in SAMPLES:
			_save(await _shoot("res://assets/vehicles/%s.glb" % id, true), "", 0, args, id)
	quit()


func _save(image: Image, path: String, size: int, args: Array, id: String) -> void:
	if not args.is_empty():
		image.save_png(String(args[0]).path_join(id + ".png"))
	if path != "":
		image.resize(size, size, Image.INTERPOLATE_LANCZOS)
		image.save_png(ProjectSettings.globalize_path(path))


func _stage() -> void:
	view = SubViewport.new()
	view.size = Vector2i(384, 384)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	surroundings = Environment.new()
	surroundings.background_color = Color(0.5, 0.68, 0.85)
	surroundings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.ambient_light_color = Color(0.8, 0.88, 1.0)
	surroundings.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = surroundings
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	view.add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees = Vector3(-32.0, 28.0, 0.0)
	view.add_child(camera)


func _shoot(path: String, sky: bool) -> Image:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	document.append_from_file(ProjectSettings.globalize_path(path), state)
	var model := document.generate_scene(state) as Node3D
	view.add_child(model)
	view.transparent_bg = not sky
	surroundings.background_mode = Environment.BG_COLOR if sky else Environment.BG_CLEAR_COLOR
	var box := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := mesh.global_transform * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
		for index in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(index) as BaseMaterial3D
			material.vertex_color_use_as_albedo = true
			if material.resource_name == "PlayerCloth":
				material.albedo_color = Color(0.25, 0.4, 0.9)
	camera.position = box.get_center() + camera.basis.z * 20.0
	camera.size = box.size.length() * (0.8 if sky else 0.92)
	# Verdecktes Fenster zeichnet nicht von selbst
	for frame in 3:
		await process_frame
		RenderingServer.force_draw()
	var image := view.get_texture().get_image()
	model.free()
	return image
