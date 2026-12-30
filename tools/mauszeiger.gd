extends SceneTree
## Mauszeiger: gezeichneter goldener Pfeil, dazu je Aktion ein Bild aus dem gemalten Bogen (ElevenLabs, 30.12.2026):
##   Godot --headless --path . -s tools/mauszeiger.gd
## Der Pfeil sitzt ueberall an derselben Stelle, die Spitze liegt bei (1, 1).

const FOLDER := "res://assets/oberflaeche/mauszeiger/"
const NAMES := ["axt", "hacke", "sichel", "bogen", "fisch", "hammer", "schwerter", "stiefel", "fahne", "lupe", "steuerrad", "verboten"]
const COLUMNS := 4
const SIZE := 48
const FINE := 8
const TOOL := 30
const ARROW := [Vector2(1, 1), Vector2(1, 24.5), Vector2(6.6, 19.4), Vector2(10.4, 28), Vector2(14.6, 26.2), Vector2(10.9, 17.8), Vector2(18.4, 17.4)]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var arrow := _arrow()
	arrow.save_png(ProjectSettings.globalize_path(FOLDER + "pfeil.png"))
	var sheet := Image.load_from_file(ProjectSettings.globalize_path("res://tools/mauszeiger_vorlage.jpg"))
	sheet.convert(Image.FORMAT_RGBA8)
	var cell := sheet.get_width() / COLUMNS
	for index in NAMES.size():
		var part := sheet.get_region(Rect2i(Vector2i(index % COLUMNS, index / COLUMNS) * cell, Vector2i.ONE * cell))
		_cut_out(part)
		part = part.get_region(part.get_used_rect())
		var fit := float(TOOL) / maxi(part.get_width(), part.get_height())
		part.resize(maxi(1, roundi(part.get_width() * fit)), maxi(1, roundi(part.get_height() * fit)), Image.INTERPOLATE_LANCZOS)
		var picture := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		picture.blend_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i.ONE * (SIZE - TOOL) + (Vector2i.ONE * TOOL - part.get_size()) / 2)
		picture.blend_rect(arrow, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
		picture.save_png(ProjectSettings.globalize_path(FOLDER + NAMES[index] + ".png"))
	quit()


func _cut_out(part: Image) -> void:
	"""Magenta wird durchsichtig, der Farbsaum verschwindet."""
	for y in part.get_height():
		for x in part.get_width():
			var color := part.get_pixel(x, y)
			var spill := minf(color.r, color.b) - color.g
			var alpha := 1.0 - smoothstep(0.12, 0.6, spill)
			if spill > 0.0:
				color.r -= spill
				color.b -= spill
			color.a = alpha if alpha > 0.3 else 0.0
			part.set_pixel(x, y, color)


func _arrow() -> Image:
	var fine := Image.create(SIZE * FINE, SIZE * FINE, false, Image.FORMAT_RGBA8)
	var points := PackedVector2Array(ARROW)
	for y in 30 * FINE:
		for x in 21 * FINE:
			var at := Vector2(x + 0.5, y + 0.5) / FINE
			var edge := INF
			for i in points.size():
				edge = minf(edge, at.distance_to(Geometry2D.get_closest_point_to_segment(at, points[i], points[(i + 1) % points.size()])))
			var inside := Geometry2D.is_point_in_polygon(at, points)
			if not inside and edge > 0.7:
				continue
			var color := Color(0.13, 0.08, 0.03)
			if inside and edge > 1.1:
				# Gold: links hell, rechts dunkler, heller Rand
				color = Color(1.0, 0.9, 0.55).lerp(Color(0.82, 0.56, 0.14), clampf((at.x * 1.5 + at.y * 0.35) / 24.0, 0.0, 1.0))
				if edge < 2.0:
					color = color.lightened(0.35)
			fine.set_pixel(x, y, color)
	fine.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return fine
