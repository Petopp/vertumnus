extends SceneTree
# Bergform ohne Spiel: jeder Startplatz erreichbar und eben, Hoehen, Rechenzeit. Mit Ordner als Angabe auch Kartenbilder.
#   Godot --headless --path . -s tests/t_berge_form.gd -- [Ordner]

const MapShape := preload("res://scripts/game/map_shape.gd")
const Navigation := preload("res://scripts/game/navigation.gd")
var bad := 0
var clipped := 0
var ways := 0


func _initialize() -> void:
	var folder: String = "" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	for type in ["mountains", "highlands", "continental"]:
		for players in [2, 3, 4, 6, 8]:
			var locked := 0
			var flat := 0
			var few := 99
			var lost := 0
			var top := 0.0
			var slowest := 0
			var area := 0.0
			for map_seed in [11, 21, 4711, 90210]:
				var scale: float = 1.0 if players < 6 else 1.5
				var size: float = 440.0 * scale
				var starts: Array = MapShape.default_starts(type, size, players, MapShape.turn_of(map_seed))
				var begin := Time.get_ticks_msec()
				var shape = MapShape.new()
				shape.setup(type, map_seed, size, starts)
				shape.build_cache()
				slowest = maxi(slowest, Time.get_ticks_msec() - begin)
				var old = MapShape.new()
				old.setup(type, map_seed, size, starts, 2)
				few = mini(few, shape.massifs.size())
				var with_mountains := _regions(shape, size, starts)
				if with_mountains > _regions(old, size, starts):
					locked += 1
				for start in starts:
					for step in 12:
						var spot: Vector2 = start + Vector2.from_angle(TAU * step / 12.0) * 30.0
						if shape.relief(spot.x, spot.y) > 0.3:
							flat += 1
				var high := 0
				for index in 6400:
					var x := (index % 80 + 0.5) / 80.0 * size - size * 0.5
					var z := (index / 80 + 0.5) / 80.0 * size - size * 0.5
					top = maxf(top, shape.height(x, z))
					high += int(shape.too_steep(x, z))
					if shape.air_floor(x, z) < shape.relief(x, z) - 0.01:
						lost += 1
				area += high / 6400.0 * 25.0
				if folder != "" and map_seed in [21, 4711] and players in [2, 4, 8]:
					_picture(shape, size, starts, folder.path_join("%s_%d_%d.png" % [type, players, map_seed]))
			var ok := locked == 0 and flat == 0 and lost == 0 and few > 0 and top > 13.0 and top < 32.0
			bad += int(not ok)
			print("T %s %s, %d Spieler: eingesperrt %d, Hang am Start %d, Berge mind. %d, Bergflaeche %.0f %%, Gipfel %.1f m, laengste Rechenzeit %d ms" % ["ok    " if ok else "FEHLER", type, players, locked, flat, few, area, top, slowest])
	print("T %s Wege am Fels: %d gelaufen, %d mal angeeckt" % ["ok    " if clipped == 0 and ways > 200 else "FEHLER", ways, clipped])
	bad += int(clipped > 0 or ways <= 200)
	print("T Fehler gesamt ", bad)
	quit(bad)


func _regions(shape, size: float, starts: Array) -> int:
	if shape._grid_cells == 0:
		shape.build_cache()
	var nav = Navigation.new()
	nav.setup(size * 0.55, func(x, z): return shape.height(x, z), -1.6, func(x, z): return shape.too_steep(x, z))
	if not shape.massifs.is_empty():
		_walk(nav, size)
	var found := {}
	for start in starts:
		found[nav.land_region(Vector3(start.x, 0, start.y))] = true
	return found.size()


func _picture(shape, size: float, starts: Array, path: String) -> void:
	var image := Image.create(220, 220, false, Image.FORMAT_RGB8)
	for row in 220:
		for column in 220:
			var x := (column + 0.5) / 220.0 * size - size * 0.5
			var z := (row + 0.5) / 220.0 * size - size * 0.5
			var h: float = shape.height(x, z)
			var color := Color(0.1, 0.25, 0.45) if h < -1.35 else Color(0.25, 0.45, 0.2).lerp(Color(0.5, 0.5, 0.3), clampf((h - 1.0) / 6.0, 0, 1))
			if shape.too_steep(x, z):
				color = Color(0.4, 0.37, 0.33).lerp(Color.WHITE, clampf((h - 9.0) / 11.0, 0, 1))
			elif shape.at_foot(x, z):
				color = color.lerp(Color(0.9, 0.7, 0.2), 0.25)
			for start in starts:
				if Vector2(x, z).distance_to(start) < 7.0:
					color = Color.RED
			image.set_pixel(column, row, color)
	image.save_png(path)


func _walk(nav, size: float) -> void:
	"""Wege quer ueber die Karte in 0,3-m-Schritten ablaufen wie eine Einheit (Wegpunkt gilt ab 0,6 m als erreicht)."""
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for index in 8:
		var from := Vector3(random.randf_range(-0.4, 0.4), 0, random.randf_range(-0.4, 0.4)) * size
		var to := Vector3(random.randf_range(-0.4, 0.4), 0, random.randf_range(-0.4, 0.4)) * size
		if not nav.is_walkable(from) or not nav.is_walkable(to) or nav.land_region(from) != nav.land_region(to):
			continue
		ways += 1
		for waypoint in nav.find_path(from, to):
			while Vector2(waypoint.x - from.x, waypoint.z - from.z).length() > 0.6:
				from += Vector3(waypoint.x - from.x, 0, waypoint.z - from.z).normalized() * 0.3
				if nav.terrain_blocks(from):
					clipped += 1
					break
