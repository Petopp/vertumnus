extends RefCounted
## Was fuer die Kamera hinter einem Berg steht, scheint als farbiger Umriss durch den Fels.
## Nur wirklich Verdecktes bekommt die Zusatzfarbe, deshalb kostet das auf freier Flaeche nichts.

const INTERVAL := 0.2
const SHADER := """shader_type spatial;
render_mode unshaded, cull_back, depth_test_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	float depth = texture(depth_map, SCREEN_UV).r;
	vec4 front = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
	// Nur Teile, vor denen etwas anderes steht; das Raster haelt die Farbe gleichmaessig
	if (front.z / front.w - VERTEX.z < 1.5 || (mod(floor(FRAGCOORD.x * 0.5), 2.0) < 0.5 && mod(floor(FRAGCOORD.y * 0.5), 2.0) < 0.5)) {
		discard;
	}
	ALBEDO = tint.rgb;
	ALPHA = 0.9;
}"""

var w: GameWorld
var shader: Shader
var paints := {}
var wait := 0.0
# Nummern der gerade verdeckten Einheiten und Gebaeude
var covered := {}


func _init(world: GameWorld) -> void:
	w = world


func tick(delta: float) -> void:
	if w.map_shape == null or w.map_shape.massifs.is_empty() or w.camera == null:
		return
	wait -= delta
	if wait > 0.0:
		return
	wait = INTERVAL
	var eye := w.camera.global_position
	for raw_id in w.entity_visuals:
		var id := int(raw_id)
		var root: Node3D = w.entity_visuals[id]["root"]
		var entity: Dictionary = w.entities.get(id, {})
		var hidden: bool = root.visible and not entity.is_empty() and w.view_sys._near_camera(root.position) and is_covered(entity, root.position, eye)
		if hidden:
			# Figuren tauschen beim Animieren ihr Netz aus, deshalb jedes Mal nachsehen
			_paint(root, _paint_for(int(entity.get("owner", -1))))
			covered[id] = true
		elif covered.erase(id):
			_paint(root, null)
	for id in covered.keys():
		if not w.entity_visuals.has(id):
			covered.erase(id)


func is_covered(entity: Dictionary, at: Vector3, eye: Vector3) -> bool:
	if String(entity.get("role", "")) == "air" and not w.drone_sys.is_docked(entity):
		return false
	var spot := at + Vector3.UP * 1.2
	# Oberhalb des hoechsten Gipfels verdeckt nichts mehr
	var rise := maxf(0.1, eye.y - spot.y)
	return w.map_shape.blocks_line(spot, spot.lerp(eye, minf(0.97, 34.0 / rise)))


func _paint_for(owner: int) -> ShaderMaterial:
	if not paints.has(owner):
		if shader == null:
			shader = Shader.new()
			shader.code = SHADER
		var paint := ShaderMaterial.new()
		paint.shader = shader
		paint.set_shader_parameter("tint", w._player_color(owner).lightened(0.1))
		# Nach dem Nebel, vor den Lebensbalken
		paint.render_priority = 12
		paints[owner] = paint
	return paints[owner]


func _paint(root: Node3D, paint: Material) -> void:
	var model: Node = root.get("model_root") if root.get("model_root") != null else root
	for part in model.find_children("*", "MeshInstance3D", true, false):
		if part.material_overlay != paint:
			part.material_overlay = paint
	var pose: Variant = root.get("pose_view")
	if pose != null and pose.material_overlay != paint:
		pose.material_overlay = paint
