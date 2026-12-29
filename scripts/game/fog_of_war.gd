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
# Berghoehe je Zelle; leer auf Karten ohne Berge
var rock := PackedFloat32Array()
# Grobe Felder mit Fels: sonst muss niemand rechnen
var rocky := PackedByteArray()
var rocky_cells := 0
# Schon berechnete Blickfelder am Berg: Standort -> sichtbare Zellen
var views := {}
var rings := {}
const ROCKY := 8
const MAX_VIEWS := 1500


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
	var done := {}
	for id in entries:
		var entity: Dictionary = entries[id]
		if not sighted.has(int(entity.get("owner", -1))):
			continue
		var pos: Vector3 = entity["pos"]
		var radius := float(vision_of.call(entity))
		var eye := -1.0 if String(entity.get("role", "")) == "air" else (5.0 if entity.get("kind") == "building" else 2.0)
		# Wer im selben Feld gleich weit sieht, deckt nichts Neues auf
		var place := Vector4(_cell(pos.x), _cell(pos.z), radius, eye)
		if done.has(place):
			continue
		done[place] = true
		_reveal(pos, radius, eye)
	dirty = true


func _cell(value: float) -> int:
	return int(floor((value + map_size * 0.5) / CELL))


func setup_mountains(shape: RefCounted) -> void:
	if shape == null or shape.massifs.is_empty():
		return
	rock.resize(cells * cells)
	rocky_cells = ceili(float(cells) / ROCKY)
	rocky.resize(rocky_cells * rocky_cells)
	for cz in cells:
		for cx in cells:
			var top: float = shape.relief((cx + 0.5) * CELL - map_size * 0.5, (cz + 0.5) * CELL - map_size * 0.5)
			rock[cz * cells + cx] = top
			if top > 1.5:
				rocky[cz / ROCKY * rocky_cells + cx / ROCKY] = 1


func _near_rock(cx0: int, cz0: int, reach: int) -> bool:
	for z in range(maxi(0, cz0 - reach) / ROCKY, mini(cells - 1, cz0 + reach) / ROCKY + 1):
		for x in range(maxi(0, cx0 - reach) / ROCKY, mini(cells - 1, cx0 + reach) / ROCKY + 1):
			if rocky[z * rocky_cells + x] == 1:
				return true
	return false


func _ring(reach: int) -> Array:
	"""Zellen im Umkreis von innen nach aussen: [dx, dz, Abstand, zwei Vorgaenger, Anteil des zweiten]."""
	if rings.has(reach):
		return rings[reach]
	var found: Array = []
	var wide := reach * 2 + 1
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var far := maxi(absi(dx), absi(dz))
			if far == 0:
				continue
			# Der Blick kreuzt den naechstinneren Ring meist zwischen zwei Zellen
			var px := dx * float(far - 1) / far
			var pz := dz * float(far - 1) / far
			var one := (floori(pz) + reach) * wide + floori(px) + reach
			var two := (ceili(pz) + reach) * wide + ceili(px) + reach
			found.append([far, dx, dz, sqrt(float(dx * dx + dz * dz)) * CELL, one, two, fposmod(px, 1.0) + fposmod(pz, 1.0)])
	found.sort_custom(func(a, b): return a[0] < b[0])
	rings[reach] = found
	return found


func _view(cx0: int, cz0: int, radius: float, eye: float) -> PackedInt32Array:
	"""Sichtbare Zellen von einem Standort am Berg. Fuer jede Zelle merkt sich `horizon` den steilsten Blickwinkel davor."""
	var key := Vector4i(cx0, cz0, int(radius * 10.0), int(eye * 10.0))
	if views.has(key):
		return views[key]
	var reach := int(ceil(radius / CELL))
	var limit := (radius / CELL) * (radius / CELL)
	var wide := reach * 2 + 1
	var horizon := PackedFloat32Array()
	horizon.resize(wide * wide)
	horizon.fill(-10.0)
	var seen := PackedInt32Array()
	if cx0 < 0 or cz0 < 0 or cx0 >= cells or cz0 >= cells:
		return seen
	seen.append(cz0 * cells + cx0)
	var from := rock[cz0 * cells + cx0] + eye
	for spot in _ring(reach):
		var dx: int = spot[1]
		var dz: int = spot[2]
		var cx := cx0 + dx
		var cz := cz0 + dz
		if cx < 0 or cz < 0 or cx >= cells or cz >= cells:
			continue
		var before := lerpf(horizon[spot[4]], horizon[spot[5]], spot[6])
		var index := cz * cells + cx
		var top := rock[index]
		horizon[(dz + reach) * wide + dx + reach] = maxf(before, (top - from) / spot[3]) if top > 1.5 else before
		# Zwei Meter ueber dem Boden steht noch ein Kopf heraus; am Hang etwas grosszuegiger gegen Flecken
		if float(dx * dx + dz * dz) <= limit and (top * 1.2 + 2.0 - from) / spot[3] >= before:
			seen.append(index)
	if views.size() >= MAX_VIEWS:
		views.clear()
	views[key] = seen
	return seen


func _reveal(position: Vector3, radius: float, eye: float = -1.0) -> void:
	var cx0 := _cell(position.x)
	var cz0 := _cell(position.z)
	if eye > 0.0 and not rock.is_empty() and _near_rock(cx0, cz0, int(ceil(radius / CELL))):
		for index in _view(cx0, cz0, radius, eye):
			if visible_cells[index] == 1:
				continue
			visible_cells[index] = 1
			if explored[index] == 0:
				explored[index] = 1
				newly.append(index)
			shades[index] = ALPHA_VISIBLE
			lit.append(index)
		return
	var reach := int(ceil(radius / CELL))
	var limit := (radius / CELL) * (radius / CELL)
	for dz in range(-reach, reach + 1):
		var cz := cz0 + dz
		if cz < 0 or cz >= cells:
			continue
		var rest := limit - float(dz * dz)
		if rest < 0.0:
			continue
		var wide := int(sqrt(rest))
		for index in range(cz * cells + maxi(0, cx0 - wide), cz * cells + mini(cells - 1, cx0 + wide) + 1):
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
