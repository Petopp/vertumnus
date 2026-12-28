extends Node3D

## Nebel des Krieges.
##
## Ein einmal aufgebautes Gitter liegt ueber dem Gelaende; die Sichtbarkeit
## steht in einer Textur. So werden je Aktualisierung nur die geaenderten
## Zellen angefasst, auch auf sehr grossen Karten.

const CELL := 2.0
const ALPHA_UNEXPLORED := 255
const ALPHA_EXPLORED := 107
const ALPHA_VISIBLE := 0

var map_size := 140.0
var cells := 0
var explored := PackedByteArray()
var visible_cells := PackedByteArray()
var shades := PackedByteArray()
var lit := PackedInt32Array()
# Seit dem letzten Abholen neu erforschte Zellen (fuer Baeume und Felsen)
var newly := PackedInt32Array()
var mesh_instance: MeshInstance3D
var terrain_lookup: Callable
var image: Image
var texture: ImageTexture
var dirty := true


func setup(size: float, height_lookup: Callable) -> void:
	map_size = size
	terrain_lookup = height_lookup
	cells = int(ceil(map_size / CELL))
	explored.resize(cells * cells)
	explored.fill(0)
	visible_cells.resize(cells * cells)
	visible_cells.fill(0)
	shades.resize(cells * cells)
	shades.fill(ALPHA_UNEXPLORED)
	image = Image.create_from_data(cells, cells, false, Image.FORMAT_R8, shades)
	texture = ImageTexture.create_from_image(image)
	_build_mesh()


func _build_mesh() -> void:
	"""Ein Rechteck ueber dem ganzen Bild: aus der Tiefe wird der Weltpunkt bestimmt und dort abgedunkelt.
	So liegt der Nebel auch ueber allem, was aus dem Gelaende ragt."""
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix, fog_disabled;
uniform sampler2D shade : filter_linear, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest;
uniform float map_size = 440.0;
uniform float half_size = 220.0;
void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}
void fragment() {
	float depth = texture(depth_map, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 point = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	vec2 at = (point.xz + vec2(half_size)) / map_size;
	float inside = step(0.0, at.x) * step(at.x, 1.0) * step(0.0, at.y) * step(at.y, 1.0);
	ALBEDO = vec3(0.012, 0.018, 0.030);
	ALPHA = texture(shade, at).r * inside;
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("shade", texture)
	# Die Textur deckt ganze Zellen ab
	material.set_shader_parameter("map_size", float(cells) * CELL)
	material.set_shader_parameter("half_size", map_size * 0.5)
	# Nach Wasser und Effekten, aber vor Lebensbalken
	material.render_priority = 10

	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "FogOfWar"
	mesh_instance.mesh = quad
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.custom_aabb = AABB(Vector3(-4000.0, -200.0, -4000.0), Vector3(8000.0, 800.0, 8000.0))
	add_child(mesh_instance)


func update_visibility(owners: Variant, entries: Dictionary, vision_of: Callable) -> void:
	"""owners: eine Spielernummer oder eine Liste (geteilte Sicht mit Verbuendeten)."""
	# Bisher Sichtbares wird zu "erkundet", dann kommt die neue Sicht dazu
	for index in lit:
		visible_cells[index] = 0
		shades[index] = ALPHA_EXPLORED
	lit.clear()
	var sighted := {}
	if owners is Array:
		for owner in owners:
			sighted[int(owner)] = true
	else:
		sighted[int(owners)] = true
	for id in entries.keys():
		var entity: Dictionary = entries[id]
		if not sighted.has(int(entity.get("owner", -1))):
			continue
		_reveal(entity["pos"], float(vision_of.call(entity)))
	dirty = true


func _cell(value: float) -> int:
	return int(floor((value + map_size * 0.5) / CELL))


func _reveal(position: Vector3, radius: float) -> void:
	var cx0 := _cell(position.x)
	var cz0 := _cell(position.z)
	var reach := int(ceil(radius / CELL))
	var limit := (radius / CELL) * (radius / CELL)
	for dz in range(-reach, reach + 1):
		var cz := cz0 + dz
		if cz < 0 or cz >= cells:
			continue
		for dx in range(-reach, reach + 1):
			var cx := cx0 + dx
			if cx < 0 or cx >= cells or float(dx * dx + dz * dz) > limit:
				continue
			var index := cz * cells + cx
			if visible_cells[index] == 1:
				continue
			visible_cells[index] = 1
			if explored[index] == 0:
				explored[index] = 1
				newly.append(index)
			shades[index] = ALPHA_VISIBLE
			lit.append(index)


func cell_index(position: Vector3) -> int:
	var cx := _cell(position.x)
	var cz := _cell(position.z)
	if cx < 0 or cz < 0 or cx >= cells or cz >= cells:
		return -1
	return cz * cells + cx


func is_cell_visible(position: Vector3) -> bool:
	var cx := _cell(position.x)
	var cz := _cell(position.z)
	if cx < 0 or cz < 0 or cx >= cells or cz >= cells:
		return false
	return visible_cells[cz * cells + cx] == 1


func is_explored(position: Vector3) -> bool:
	var cx := _cell(position.x)
	var cz := _cell(position.z)
	if cx < 0 or cz < 0 or cx >= cells or cz >= cells:
		return false
	return explored[cz * cells + cx] == 1


func refresh() -> void:
	if dirty and texture != null:
		image.set_data(cells, cells, false, Image.FORMAT_R8, shades)
		texture.update(image)
		dirty = false
