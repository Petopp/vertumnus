extends SceneTree
## Schneidet die Warensymbole der Leiste aus dem gemalten Bogen tools/warensymbole_vorlage.jpg:
##   Godot --headless --path . -s tools/warensymbole.gd -- [--alle] [Zielordner]
## "concrete" und "electronics" sind fuer spaetere Waren vorgesehen und werden nur mit --alle geschrieben.

const LATER := ["concrete", "electronics"]
const SIZE := 64
# Reihenfolge im Bogen; Mitte und Breite des Gegenstands in Bildpunkten
const GOODS := [["planks", 174, 252], ["coal", 508, 273], ["metal", 852, 260], ["weapons", 172, 278], ["bricks", 511, 267],
	["oil", 850, 176], ["fuel", 170, 176], ["concrete", 514, 258], ["electronics", 849, 245]]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var all := args.has("--alle")
	var folders := Array(args).filter(func(a): return a != "--alle")
	var target: String = folders[0] if not folders.is_empty() else ProjectSettings.globalize_path("res://assets/oberflaeche")
	var sheet := Image.load_from_file(ProjectSettings.globalize_path("res://tools/warensymbole_vorlage.jpg"))
	sheet.convert(Image.FORMAT_RGB8)
	for index in GOODS.size():
		if all or GOODS[index][0] not in LATER:
			_cut(sheet, index).save_png(target.path_join("button_%s.png" % GOODS[index][0]))
	quit()


func _cut(sheet: Image, index: int) -> Image:
	var cell := Vector2(sheet.get_width() / 3.0, sheet.get_height() / 3.0)
	var top := roundi(index / 3 * cell.y) + 3
	var bottom := roundi((index / 3 + 1) * cell.y) - 3
	var half := maxf(GOODS[index][2] * 0.5 + 5.0, (bottom - top) * 0.5)
	var left := roundi(maxf(index % 3 * cell.x + 3.0, GOODS[index][1] - half))
	var right := roundi(minf((index % 3 + 1) * cell.x - 3.0, GOODS[index][1] + half))
	var part := sheet.get_region(Rect2i(left, top, right - left, bottom - top))
	# Breite Gegenstaende etwas stauchen, den Rest oben und unten mit dem Hintergrund auffuellen
	var high := part.get_height()
	var side := maxi(high, roundi(part.get_width() * 0.9))
	part.resize(side, high, Image.INTERPOLATE_LANCZOS)
	var result := Image.create(side, side, false, Image.FORMAT_RGB8)
	for lower in [false, true]:
		var strip := part.get_region(Rect2i(0, high - 2 if lower else 0, side, 2))
		strip.resize(4, 1, Image.INTERPOLATE_BILINEAR)
		strip.resize(side, side / 2 + 1, Image.INTERPOLATE_CUBIC)
		result.blit_rect(strip, Rect2i(0, 0, side, side / 2 + 1), Vector2i(0, side / 2 if lower else 0))
	result.blit_rect(part, Rect2i(0, 0, side, high), Vector2i(0, (side - high) / 2))
	result.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return result
