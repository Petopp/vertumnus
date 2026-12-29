extends RefCounted

## Rasterbasierte Pfadfindung fuer das RTS-Gelaende.
##
## Belegt Zellen, die im Wasser liegen oder von Gebaeuden bedeckt sind, und
## liefert geglaettete Pfade um diese Hindernisse herum.

const CELL := 2.0

var grid: AStarGrid2D
var half_extent := 80.0
var cells := 0
var height_lookup: Callable
var sea_level := 0.0
var blocked: PackedByteArray
var terrain_blocked: PackedByteArray


var steep_lookup: Callable


func setup(extent: float, height_of: Callable, water_level: float, steep_at := Callable()) -> void:
	half_extent = extent
	sea_level = water_level
	cells = int(ceil(extent * 2.0 / CELL))
	blocked.resize(cells * cells)
	blocked.fill(0)
	height_lookup = height_of
	steep_lookup = steep_at
	grid = AStarGrid2D.new()
	grid.region = Rect2i(0, 0, cells, cells)
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	_rebuild_walkable()
	terrain_blocked = blocked.duplicate()
	_label_regions()


func _rebuild_walkable() -> void:
	var heights := PackedFloat32Array()
	heights.resize(cells * cells)
	for z in range(cells):
		for x in range(cells):
			var world := cell_to_world(Vector2i(x, z))
			var height: float = float(height_lookup.call(world.x, world.z))
			var index := z * cells + x
			heights[index] = height
			var grade := 0.0
			if x > 0:
				grade = absf(height - heights[index - 1]) / CELL
			if z > 0:
				grade = maxf(grade, absf(height - heights[index - cells]) / CELL)
			grid.set_point_weight_scale(Vector2i(x, z), 1.0 + grade + (0.6 if height < sea_level + 0.85 else 0.0))
			if height < sea_level + 0.25 or grade > 1.25 or (steep_lookup.is_valid() and steep_lookup.call(world.x, world.z)):
				blocked[z * cells + x] = 1
				grid.set_point_solid(Vector2i(x, z), true)


# Zusammenhaengende Landstuecke (fuer den Computergegner: zu Fuss erreichbar oder nicht)
var regions := PackedInt32Array()


func _label_regions() -> void:
	"""Muss vor dem ersten Gebaeude laufen: dann ist nur Wasser gesperrt."""
	regions.resize(cells * cells)
	regions.fill(0)
	var label := 0
	var stack := PackedInt32Array()
	for start in cells * cells:
		if blocked[start] != 0 or regions[start] != 0:
			continue
		label += 1
		regions[start] = label
		stack.clear()
		stack.append(start)
		while not stack.is_empty():
			var at := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			var column := at % cells
			for next in [at - 1 if column > 0 else -1, at + 1 if column < cells - 1 else -1, at - cells, at + cells]:
				if next >= 0 and next < cells * cells and blocked[next] == 0 and regions[next] == 0:
					regions[next] = label
					stack.append(next)


func land_region(point: Vector3) -> int:
	"""Nummer des Landstuecks am Punkt (oder gleich daneben); 0 = Wasser."""
	if regions.is_empty():
		return 1
	var cell := world_to_cell(point)
	for reach in [0, 2, 5]:
		for offset in [Vector2i(0, 0), Vector2i(reach, 0), Vector2i(-reach, 0), Vector2i(0, reach), Vector2i(0, -reach)]:
			var x := clampi(cell.x + offset.x, 0, cells - 1)
			var z := clampi(cell.y + offset.y, 0, cells - 1)
			if regions[z * cells + x] > 0:
				return regions[z * cells + x]
	return 0


func world_to_cell(point: Vector3) -> Vector2i:
	var x := int(floor((point.x + half_extent) / CELL))
	var z := int(floor((point.z + half_extent) / CELL))
	return Vector2i(clampi(x, 0, cells - 1), clampi(z, 0, cells - 1))


func cell_to_world(cell: Vector2i) -> Vector3:
	var x := -half_extent + (float(cell.x) + 0.5) * CELL
	var z := -half_extent + (float(cell.y) + 0.5) * CELL
	return Vector3(x, 0.0, z)


func set_blocked_rect(center: Vector3, size: Vector2, solid: bool) -> void:
	"""Belegt oder gibt die Grundflaeche eines Gebaeudes frei."""
	var half_x := maxf(size.x, CELL) * 0.5
	var half_z := maxf(size.y, CELL) * 0.5
	var min_cell := world_to_cell(center - Vector3(half_x, 0.0, half_z))
	var max_cell := world_to_cell(center + Vector3(half_x, 0.0, half_z))
	for z in range(min_cell.y, max_cell.y + 1):
		for x in range(min_cell.x, max_cell.x + 1):
			var index := z * cells + x
			if index < 0 or index >= blocked.size():
				continue
			blocked[index] = 1 if solid else terrain_blocked[index]
			grid.set_point_solid(Vector2i(x, z), blocked[index] != 0)


func terrain_blocks(point: Vector3) -> bool:
	var cell := world_to_cell(point)
	return terrain_blocked[cell.y * cells + cell.x] != 0


func is_walkable(point: Vector3) -> bool:
	var cell := world_to_cell(point)
	return blocked[cell.y * cells + cell.x] == 0


func is_building_blocked(point: Vector3) -> bool:
	"""Prueft nur die Gebaeudebelegung (fuer Bauplatzpruefung)."""
	var cell := world_to_cell(point)
	return blocked[cell.y * cells + cell.x] != 0


func walkable_goal(point: Vector3) -> Vector3:
	if is_walkable(point):
		return point
	var cell := _nearest_open(world_to_cell(point))
	if cell.x < 0:
		return point
	var result := cell_to_world(cell)
	result.y = height_lookup.call(result.x, result.z)
	return result


func find_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	"""Liefert einen geglaetteten Pfad aus Weltpunkten."""
	var result: Array[Vector3] = []
	if grid == null:
		result.append(to)
		return result
	var start := world_to_cell(from)
	var goal := world_to_cell(to)
	# Ziel im Wasser oder im Gebaeude: naechste begehbare Zelle suchen
	if blocked[goal.y * cells + goal.x] != 0:
		var fallback := _nearest_open(goal)
		if fallback.x < 0:
			result.append(to)
			return result
		goal = fallback
	if start == goal:
		result.append(to)
		return result
	var id_path := grid.get_id_path(start, goal)
	if id_path.is_empty():
		result.append(to)
		return result
	# Zellenpfad in Weltpunkte umwandeln und glätten
	var points: Array[Vector3] = []
	for cell in id_path:
		points.append(cell_to_world(Vector2i(cell.x, cell.y)))
	points[points.size() - 1] = Vector3(to.x, 0.0, to.z)
	points = _smooth(points, from)
	for i in points.size():
		points[i].y = float(height_lookup.call(points[i].x, points[i].z))
	return points


func reaches(from: Vector3, to: Vector3) -> bool:
	"""Fuehrt zu Fuss ein Weg genau dorthin, auch um Gebaeude herum?"""
	var start := world_to_cell(from)
	var goal := world_to_cell(to)
	return start == goal or not grid.get_id_path(start, goal).is_empty()


func _nearest_open(cell: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_distance := 1e9
	# Bis zu 50 m: ein Klick mitten auf einen Berg fuehrt an seinen Fuss
	for radius in range(1, 26):
		for dz in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if absi(dx) != radius and absi(dz) != radius:
					continue
				var x := cell.x + dx
				var z := cell.y + dz
				if x < 0 or z < 0 or x >= cells or z >= cells:
					continue
				if blocked[z * cells + x] != 0:
					continue
				var distance := float(dx * dx + dz * dz)
				if distance < best_distance:
					best_distance = distance
					best = Vector2i(x, z)
		if best.x >= 0:
			return best
	return best


func _smooth(points: Array[Vector3], from: Vector3) -> Array[Vector3]:
	"""Entfernt Zwischenpunkte, wenn eine direkte Sichtlinie frei ist."""
	var result: Array[Vector3] = []
	var current := from
	var index := 0
	while index < points.size():
		var furthest := index
		for probe in range(points.size() - 1, index - 1, -1):
			if _line_clear(current, points[probe]):
				furthest = probe
				break
		result.append(points[furthest])
		current = points[furthest]
		index = furthest + 1
	return result

# Abstand zu Ecken: ein Wegpunkt gilt schon 0,6 m vorher als erreicht, von dort darf der naechste Abschnitt nicht anecken
const MARGIN := 0.6


func _line_clear(a: Vector3, b: Vector3) -> bool:
	"""Zwei Linien links und rechts der Geraden: so rutscht auch keine Ecke zwischen zwei Pruefpunkten durch."""
	var way := Vector2(b.x - a.x, b.z - a.z)
	var steps := int(ceil(way.length() / (CELL * 0.5)))
	if steps <= 0:
		return true
	var side := way.normalized().orthogonal() * MARGIN
	for step in range(steps + 1):
		var t := float(step) / float(steps)
		var x := a.x + way.x * t
		var z := a.z + way.y * t
		for turn in [1.0, -1.0]:
			var cell := world_to_cell(Vector3(x + side.x * turn, 0.0, z + side.y * turn))
			if blocked[cell.y * cells + cell.x] != 0:
				return false
	return true


## Raster fuer Schiffe: je nach Rumpflaenge muss unterschiedlich viel Abstand zum Land bleiben.
const WATER_CELL := 4.0
const CLEARANCES := [5.0, 11.0, 20.0, 29.0]

var waters: Array[AStarGrid2D] = []
# Je Raster: Nummer des zusammenhaengenden Gewaessers jeder Zelle (0 = nicht befahrbar) und dessen Groesse in Zellen
var water_labels: Array[PackedInt32Array] = []
var water_sizes: Array[PackedInt32Array] = []
var water_extent := 280.0
var water_cells := 0


func setup_water(extent: float, height_of: Callable, water_level: float) -> void:
	water_extent = extent
	water_cells = int(ceil(extent * 2.0 / WATER_CELL))
	# Abstand jeder Zelle zum naechsten Land (zwei Durchlaeufe)
	var gap := PackedFloat32Array()
	gap.resize(water_cells * water_cells)
	for z in range(water_cells):
		for x in range(water_cells):
			var point := _water_world(Vector2i(x, z))
			gap[z * water_cells + x] = 0.0 if float(height_of.call(point.x, point.z)) > water_level - 0.3 else 1e6
	for forward in [true, false]:
		var order := range(water_cells) if forward else range(water_cells - 1, -1, -1)
		var step := -1 if forward else 1
		for z in order:
			for x in order:
				var best := gap[z * water_cells + x]
				for offset in [Vector2i(step, 0), Vector2i(0, step), Vector2i(step, step), Vector2i(-step, step)]:
					var nx: int = x + offset.x
					var nz: int = z + offset.y
					if nx >= 0 and nz >= 0 and nx < water_cells and nz < water_cells:
						best = minf(best, gap[nz * water_cells + nx] + (WATER_CELL if offset.x == 0 or offset.y == 0 else WATER_CELL * 1.414))
				gap[z * water_cells + x] = best
	waters.clear()
	water_labels.clear()
	water_sizes.clear()
	for clearance in CLEARANCES:
		var grid_for := AStarGrid2D.new()
		grid_for.region = Rect2i(0, 0, water_cells, water_cells)
		grid_for.cell_size = Vector2(WATER_CELL, WATER_CELL)
		grid_for.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid_for.update()
		for z in range(water_cells):
			for x in range(water_cells):
				if gap[z * water_cells + x] < clearance:
					grid_for.set_point_solid(Vector2i(x, z), true)
		waters.append(grid_for)
		_label_waters(gap, clearance)


func _label_waters(gap: PackedFloat32Array, clearance: float) -> void:
	"""Zusammenhaengende Gewaesser nummerieren: ein Schiff im See kommt nicht ins Meer."""
	var labels := PackedInt32Array()
	labels.resize(water_cells * water_cells)
	var sizes := PackedInt32Array([0])
	var stack := PackedInt32Array()
	for start in labels.size():
		if labels[start] != 0 or gap[start] < clearance:
			continue
		var label := sizes.size()
		var count := 0
		labels[start] = label
		stack.append(start)
		while not stack.is_empty():
			var at := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			count += 1
			var column := at % water_cells
			for next in [at - 1 if column > 0 else -1, at + 1 if column < water_cells - 1 else -1, at - water_cells, at + water_cells]:
				if next >= 0 and next < labels.size() and labels[next] == 0 and gap[next] >= clearance:
					labels[next] = label
					stack.append(next)
		sizes.append(count)
	water_labels.append(labels)
	water_sizes.append(sizes)


func _grid_index(clearance: float) -> int:
	for index in range(CLEARANCES.size()):
		if clearance <= CLEARANCES[index]:
			return index
	return waters.size() - 1


func _water_cell(point: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor((point.x + water_extent) / WATER_CELL)), 0, water_cells - 1),
		clampi(int(floor((point.z + water_extent) / WATER_CELL)), 0, water_cells - 1))


func _water_world(cell: Vector2i) -> Vector3:
	return Vector3(-water_extent + (cell.x + 0.5) * WATER_CELL, 0.0, -water_extent + (cell.y + 0.5) * WATER_CELL)


func _open_water(index: int, cell: Vector2i, wanted: int = 0, roomy: int = 0) -> Vector2i:
	"""Naechste befahrbare Zelle. wanted: nur in diesem Gewaesser; roomy: nur Gewaesser mit mindestens so vielen Zellen."""
	var labels := water_labels[index]
	var sizes := water_sizes[index]
	for radius in range(0, water_cells if wanted > 0 else 45):
		var best := Vector2i(-1, -1)
		var best_distance := 1 << 30
		for step in range(-radius, radius + 1):
			for offset in ([Vector2i(step, -radius), Vector2i(step, radius), Vector2i(-radius, step), Vector2i(radius, step)] if radius > 0 else [Vector2i.ZERO]):
				var probe: Vector2i = cell + offset
				if probe.x < 0 or probe.y < 0 or probe.x >= water_cells or probe.y >= water_cells:
					continue
				var label := labels[probe.y * water_cells + probe.x]
				if label == 0 or (wanted > 0 and label != wanted) or sizes[label] < roomy:
					continue
				var distance: int = offset.length_squared()
				if distance < best_distance:
					best_distance = distance
					best = probe
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


func _water_at(index: int, point: Vector3) -> int:
	"""Gewaesser, in dem ein Schiff an dieser Stelle faehrt."""
	var cell := _open_water(index, _water_cell(point))
	return 0 if cell.x < 0 else water_labels[index][cell.y * water_cells + cell.x]


func water_near(point: Vector3, clearance: float) -> int:
	"""Nummer des Gewaessers, in dem ein Schiff dieser Groesse hier faehrt."""
	return 0 if waters.is_empty() else _water_at(_grid_index(clearance), point)


func water_at(point: Vector3, clearance: float) -> int:
	"""Gewaesser genau an dieser Stelle; -1 = hier passt das Schiff nicht hin."""
	if waters.is_empty():
		return 0
	var cell := _water_cell(point)
	var label := water_labels[_grid_index(clearance)][cell.y * water_cells + cell.x]
	return label if label > 0 else -1


func same_water(a: Vector3, b: Vector3, clearance: float) -> bool:
	if waters.is_empty():
		return true
	var index := _grid_index(clearance)
	return _water_at(index, a) == _water_at(index, b)


func nearest_water(from: Vector3, clearance: float, ship: Vector3 = Vector3.INF) -> Vector3:
	"""Naechste Stelle mit genug Platz fuer einen Rumpf; mit ship nur dort, wo ein Schiff von da aus hinkommt."""
	if waters.is_empty():
		return from
	var index := _grid_index(clearance)
	var cell := _open_water(index, _water_cell(from), 0 if ship == Vector3.INF else _water_at(index, ship))
	if cell.x < 0:
		return from
	return from if cell == _water_cell(from) else _water_world(cell)


# Kleinere Gewaesser (rund 25 x 25 Meter) sind fuer neue Schiffe nur eine Notloesung
const ROOMY_WATER := 40


func launch_water(from: Vector3, clearance: float) -> Vector3:
	"""Wo ein neues Schiff ins Wasser kommt: moeglichst nicht in einem Tuempel, aus dem es nie herauskommt."""
	if waters.is_empty():
		return from
	var cell := _open_water(_grid_index(clearance), _water_cell(from), 0, ROOMY_WATER)
	return nearest_water(from, clearance) if cell.x < 0 else (from if cell == _water_cell(from) else _water_world(cell))


func _water_line_clear(map: AStarGrid2D, a: Vector3, b: Vector3) -> bool:
	var steps := int(ceil(a.distance_to(b) / (WATER_CELL * 0.5)))
	for step in range(steps + 1):
		if map.is_point_solid(_water_cell(a.lerp(b, float(step) / maxf(1.0, steps)))):
			return false
	return true


func find_water_path(from: Vector3, to: Vector3, clearance: float) -> Array[Vector3]:
	"""Geglaetteter Seeweg; Ziele zu nah am Land oder in einem anderen Gewaesser enden an der naechsten erreichbaren Stelle."""
	var result: Array[Vector3] = []
	if waters.is_empty():
		return result
	var grid_index := _grid_index(clearance)
	var map := waters[grid_index]
	var start := _open_water(grid_index, _water_cell(from))
	if start.x < 0:
		return result
	var goal := _open_water(grid_index, _water_cell(to), water_labels[grid_index][start.y * water_cells + start.x])
	if goal.x < 0:
		return result
	var points: Array[Vector3] = []
	for cell in map.get_id_path(start, goal):
		points.append(_water_world(Vector2i(cell.x, cell.y)))
	if points.is_empty():
		return result
	if goal == _water_cell(to):
		points[points.size() - 1] = Vector3(to.x, 0.0, to.z)
	var current := from
	var index := 0
	while index < points.size():
		var furthest := index
		for probe in range(points.size() - 1, index, -1):
			if _water_line_clear(map, current, points[probe]):
				furthest = probe
				break
		result.append(points[furthest])
		current = points[furthest]
		index = furthest + 1
	return result
