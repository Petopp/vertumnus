extends RefCounted
# Kreis auf dem Gelaende: wie weit Strom reicht und wo Holzfaeller und Steinmetze arbeiten. Zu sehen beim Anklicken und beim Bauen.

const STEPS := 96
const WIDTH := 0.35

var w: GameWorld
var ring: MeshInstance3D
var shown := []


func _init(world: GameWorld) -> void:
	w = world


func update() -> void:
	var spot := Vector3.INF
	var radius := 0.0
	var table: Dictionary = w.power_sys.RADIUS.duplicate()
	for type_id in w.workshop_sys.CAMPS:
		table[type_id] = w.workshop_sys.RADIUS
	if table.has(w.build_mode) and w.ghost_model != null and w.ghost_model.visible:
		spot = w.ghost_model.position
		radius = table[w.build_mode]
	elif w.selected.size() == 1:
		var entity: Dictionary = w.entities.get(int(w.selected[0]), {})
		if table.has(String(entity.get("type", ""))) and int(entity.get("owner", -1)) == w.local_id:
			spot = entity["pos"]
			radius = table[entity["type"]]
	if radius <= 0.0:
		if ring != null:
			ring.visible = false
		shown = []
		return
	var wanted := [spot.snapped(Vector3.ONE * 0.4), radius]
	if ring == null:
		_make()
	ring.visible = true
	if wanted != shown:
		shown = wanted
		ring.mesh = _circle(spot, radius)


func _make() -> void:
	ring = MeshInstance3D.new()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = Color(1.0, 0.86, 0.25, 0.75)
	ring.material_override = paint
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.visual_root.add_child(ring)


func _circle(middle: Vector3, radius: float) -> ArrayMesh:
	var points := PackedVector3Array()
	for step in STEPS + 1:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * step / STEPS)
		for part in [radius - WIDTH, radius]:
			var point: Vector3 = middle + way * part
			point.y = maxf(w._terrain_height(point.x, point.z), w.SEA_LEVEL) + 0.25
			points.append(point)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, data)
	return mesh
