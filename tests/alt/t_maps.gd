extends SceneTree
# Alle Kartentypen zeichnen: Landanteil, Startplaetze, getrennte Inseln.


func _initialize() -> void:
	var MapShape = load("res://scripts/game/map_shape.gd")
	var out := OS.get_environment("SHOT_DIR")
	var counts := [2, 4, 8]
	var types: Array = MapShape.TYPES
	var tile := 200
	var sheet := Image.create(tile * types.size() / 2 + 10, tile * counts.size() * 2, false, Image.FORMAT_RGB8)
	var per_row := 4
	sheet = Image.create(tile * per_row, tile * 2 * counts.size(), false, Image.FORMAT_RGB8)
	for c in counts.size():
		for t in types.size():
			var type: String = types[t]
			var map_seed := 4711
			var starts: Array = MapShape.default_starts(type, 440.0, counts[c], MapShape.turn_of(map_seed))
			var shape = MapShape.new()
			shape.setup(type, map_seed, 440.0, starts)
			shape.build_cache()
			var image := Image.create(tile, tile, false, Image.FORMAT_RGB8)
			var region := PackedInt32Array()
			region.resize(tile * tile)
			for row in tile:
				for column in tile:
					var x := (column + 0.5) / tile * 440.0 - 220.0
					var z := (row + 0.5) / tile * 440.0 - 220.0
					var h: float = shape.height(x, z)
					var color := Color(0.08, 0.2, 0.38) if h <= -1.35 else Color(0.25, 0.45, 0.18)
					region[row * tile + column] = 0 if h > -1.35 else -1
					image.set_pixel(column, row, color)
			# Zusammenhaengende Landstuecke zaehlen
			var label := 0
			for i in tile * tile:
				if region[i] != 0:
					continue
				label += 1
				var stack := [i]
				region[i] = label
				while not stack.is_empty():
					var at: int = stack.pop_back()
					for n in [at - 1, at + 1, at - tile, at + tile]:
						if n >= 0 and n < tile * tile and region[n] == 0 and absi(n % tile - at % tile) <= 1:
							region[n] = label
							stack.append(n)
			var homes := {}
			var dry := 0
			for point in starts:
				var column := int((point.x + 220.0) / 440.0 * tile)
				var row := int((point.y + 220.0) / 440.0 * tile)
				homes[region[row * tile + column]] = true
				if region[row * tile + column] > 0:
					dry += 1
				for dy in range(-3, 4):
					for dx in range(-3, 4):
						image.set_pixel(clampi(column + dx, 0, tile - 1), clampi(row + dy, 0, tile - 1), Color(1, 0.85, 0))
			var nearest := 1.0e9
			var farthest_neighbour := 0.0
			for a in starts.size():
				var best := 1.0e9
				for b in starts.size():
					if a != b:
						best = minf(best, starts[a].distance_to(starts[b]))
				nearest = minf(nearest, best)
				farthest_neighbour = maxf(farthest_neighbour, best)
			print("T %-20s %d Spieler: Land %2d%%  an Land %d/%d  getrennte Heimatgebiete %d  Abstand %.0f..%.0f" % [type, counts[c], int(shape.land_share() * 100.0), dry, counts[c], homes.size(), nearest, farthest_neighbour])
			sheet.blit_rect(image, Rect2i(0, 0, tile, tile), Vector2i((t % per_row) * tile, c * 2 * tile + (t / per_row) * tile))
			for edge in tile:
				sheet.set_pixel((t % per_row) * tile + edge, c * 2 * tile + (t / per_row) * tile, Color.BLACK)
				sheet.set_pixel((t % per_row) * tile, c * 2 * tile + (t / per_row) * tile + edge, Color.BLACK)
	sheet.save_png(out + "/karten.png")
	quit()
