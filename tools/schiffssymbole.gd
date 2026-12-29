extends SceneTree
## Erzeugt Knopfsymbole fuer Schiffe aus den eigenen Modellen (Fenster noetig, nicht --headless):
##   Godot --path . -s tools/schiffssymbole.gd -- [Zielordner] [Schiff ...]
## Ohne Angaben: alle Schiffe ohne eigenes Bild, dazu data/icon_map.json ergaenzen. Ausserdem act_research.png.

const ICONS := "res://assets/oberflaeche/icons/"
const SIZE := 64
# Mehrfach benutzte Bilder: diese Schiffe bekommen ebenfalls ein eigenes
const SHARED := ["battleship_copper", "galley_copper", "fishing_boat_bronze", "fishing_boat_imperial", "fishing_boat_trawler", "fishing_boat_digital", "transport_bronze"]
const SKIES := [[Color(0.16, 0.45, 0.85), Color(0.75, 0.9, 1.0)], [Color(0.25, 0.3, 0.6), Color(1.0, 0.72, 0.45)], [Color(0.2, 0.55, 0.8), Color(0.95, 0.95, 0.85)]]

var view: SubViewport
var camera: Camera3D
var sky: ProceduralSkyMaterial


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args.size() > 0 else ProjectSettings.globalize_path(ICONS)
	var units: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/icon_map.json"))
	var ships: Array = args.slice(1)
	var all := ships.is_empty()
	if all:
		for id in units:
			if units[id] is Dictionary and units[id].get("role") == "naval" and (not map.has(id) or id in SHARED or String(map[id]) == "schiff_%s.png" % id):
				ships.append(id)
	_stage()
	for index in ships.size():
		var id := String(ships[index])
		var image: Image = await _shoot(id, SKIES[index % SKIES.size()])
		image.save_png(folder.path_join("schiff_%s.png" % id))
		map[id] = "schiff_%s.png" % id
	_research().save_png(folder.path_join("act_research.png"))
	if all and args.is_empty():
		var file := FileAccess.open("res://data/icon_map.json", FileAccess.WRITE)
		file.store_string(JSON.stringify(map, " ", false))
	print("fertig: ", ships.size())
	quit()


func _stage() -> void:
	view = SubViewport.new()
	view.size = Vector2i(256, 256)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	sky = ProceduralSkyMaterial.new()
	sky.sun_angle_max = 0.0
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_SKY
	world.environment.sky = Sky.new()
	world.environment.sky.sky_material = sky
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.8, 0.88, 1.0)
	world.environment.ambient_light_energy = 0.65
	world.environment.adjustment_enabled = true
	world.environment.adjustment_saturation = 1.35
	world.environment.adjustment_contrast = 1.12
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 62.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.84)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	view.add_child(sun)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400.0, 400.0)
	sea.mesh = plane
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded;
varying vec3 at;
void vertex() { at = VERTEX; }
float wave(vec2 p) { return sin(p.x * 1.9 + sin(p.y * 1.3) * 1.4) * sin(p.y * 2.3 + sin(p.x * 0.9) * 1.7); }
void fragment() {
	float w = wave(at.xz) * 0.6 + wave(at.zx * 2.3 + 4.0) * 0.4;
	vec3 deep = mix(vec3(0.0, 0.33, 0.5), vec3(0.08, 0.62, 0.68), clamp(w * 0.5 + 0.5, 0.0, 1.0));
	float hull = length(at.xz / vec2(1.9, 5.6));
	float foam = smoothstep(1.35, 0.85, hull + w * 0.16) * 0.75 + smoothstep(0.72, 0.95, w) * 0.5;
	ALBEDO = mix(deep, vec3(0.75, 0.92, 0.96), clamp(foam, 0.0, 0.85));
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	sea.material_override = material
	view.add_child(sea)
	camera = Camera3D.new()
	camera.fov = 30.0
	view.add_child(camera)


func _shoot(id: String, colors: Array) -> Image:
	sky.sky_top_color = colors[0]
	sky.sky_horizon_color = colors[1]
	sky.ground_horizon_color = colors[1]
	var ship: Node3D = load("res://assets/ships/%s.glb" % id).instantiate()
	view.add_child(ship)
	var box := AABB()
	for node in ship.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface)
			if material != null and "player" in String(material.resource_name).to_lower():
				var tinted := material.duplicate() as BaseMaterial3D
				tinted.albedo_color = Color(0.85, 0.16, 0.12)
				mesh.set_surface_override_material(surface, tinted)
		box = box.merge(mesh.transform * mesh.mesh.get_aabb()) if box.size != Vector3.ZERO else mesh.mesh.get_aabb()
	# Bug (-Z) schraeg nach vorn zum Betrachter; so nah, dass das Schiff das Bild fuellt
	var way := Vector3(0.62, 0.2, -1.0).normalized()
	var middle := Vector3(0.0, box.end.y * 0.45, 0.0)
	box = AABB(Vector3(box.position.x, -0.1, box.position.z), Vector3(box.size.x, box.end.y + 0.1, box.size.z))
	var distance := 34.0
	while distance > 7.0:
		camera.position = middle + way * distance
		camera.look_at(middle)
		var area := Rect2(camera.unproject_position(box.get_endpoint(0)), Vector2.ZERO)
		for corner in range(1, 8):
			area = area.expand(camera.unproject_position(box.get_endpoint(corner)))
		if area.size.x > 272.0 or area.size.y > 272.0:
			break
		distance -= 0.25
	# Bildmitte auf die Mitte des Schiffs ruecken
	var seen := Rect2(camera.unproject_position(box.get_endpoint(0)), Vector2.ZERO)
	for corner in range(1, 8):
		seen = seen.expand(camera.unproject_position(box.get_endpoint(corner)))
	camera.look_at(camera.project_position(seen.get_center(), distance))
	for frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.remove_child(ship)
	ship.queue_free()
	image.convert(Image.FORMAT_RGB8)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return image


func _research() -> Image:
	"""Forschung: leuchtender Glaskolben auf blauer Tafel, gerahmt wie die Epochenzeichen."""
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
<defs><radialGradient id="b" cx="50%" cy="58%" r="70%"><stop offset="0" stop-color="#3f7fd0"/><stop offset="1" stop-color="#0c1f4a"/></radialGradient>
<linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffe9a0"/><stop offset="1" stop-color="#a8741c"/></linearGradient>
<linearGradient id="f" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b8ff6a"/><stop offset="1" stop-color="#1fa53a"/></linearGradient></defs>
<rect width="128" height="128" rx="6" fill="url(#g)"/><rect x="6" y="6" width="116" height="116" rx="4" fill="#3a2408"/><rect x="9" y="9" width="110" height="110" rx="3" fill="url(#b)"/>
<path d="M52 26 V54 L26 100 Q22 110 34 110 H94 Q106 110 102 100 L76 54 V26 Z" fill="#dff2ff" fill-opacity="0.35" stroke="#101828" stroke-width="11" stroke-linejoin="round"/>
<path d="M41 80 L30 100 Q28 106 35 106 H93 Q100 106 98 100 L87 80 Z" fill="url(#f)"/>
<path d="M52 26 V54 L26 100 Q22 110 34 110 H94 Q106 110 102 100 L76 54 V26 Z" fill="none" stroke="#ffffff" stroke-width="5" stroke-linejoin="round"/>
<rect x="44" y="17" width="40" height="11" rx="4" fill="#ffffff" stroke="#101828" stroke-width="3"/>
<circle cx="56" cy="93" r="6" fill="#eaffd0"/><circle cx="73" cy="88" r="4.500" fill="#eaffd0"/><circle cx="64" cy="70" r="4" fill="#c9ff8a"/><circle cx="69" cy="55" r="3" fill="#c9ff8a"/></svg>"""
	var image := Image.new()
	image.load_svg_from_string(svg, 1.0)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return image
