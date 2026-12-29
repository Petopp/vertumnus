extends RefCounted

## Form der Karte: Wasser, Inseln, Huegel und Startplaetze je Kartentyp.
## Kartentypen und ihre Landanteile
## (Data/Random Map Scripts: Kontinental ~74 % Land, grosse Inseln 50 %, kleine 35 %, Turnier 22 %).
## Wird von der Welt und von der Kartenvorschau benutzt; gleiche Angaben ergeben dieselbe Karte.

const BASE_SIZE := 440.0
const SEA_FLOOR := -2.2

const TYPES := ["continental", "mediterranean", "highlands", "mountains", "plains", "forest", "large_islands", "small_islands", "tournament_islands"]
const TITLES := {
	"continental": "Kontinental", "mediterranean": "Mittelmeer", "highlands": "Hochland", "mountains": "Gebirge", "plains": "Ebenen",
	"forest": "Waldland", "large_islands": "Große Inseln", "small_islands": "Kleine Inseln", "tournament_islands": "Turnierinseln",
}
const HINTS := {
	"continental": "Viel Land, rundherum Küste mit Buchten, dazu einige Seen und Berge.",
	"mediterranean": "Viel Land um ein Binnenmeer mit Meeresarm.",
	"highlands": "Viele Hügel und einzelne Berge, kein Wasser.",
	"mountains": "Hohe Bergzüge zwischen den Spielern. Nur Pässe führen hindurch, viele Erze liegen am Bergfuß.",
	"plains": "Sanftes Flachland ohne Wasser.",
	"forest": "Dichte Wälder, Küste und kleine Seen.",
	"large_islands": "Jeder Spieler auf einer großen Insel. Zum Übersetzen braucht es Schiffe oder Flugzeuge.",
	"small_islands": "Kleinere Inseln und einige unbewohnte dazwischen.",
	"tournament_islands": "Kleine Heimatinseln, ringsum offenes Meer.",
}
const ISLAND_TYPES := ["large_islands", "small_islands", "tournament_islands"]
# Inselgroesse als Anteil der Kartenkante
const ISLAND_SIZE := {"large_islands": 0.23, "small_islands": 0.17, "tournament_islands": 0.145}
# Abstand der Startplaetze von der Mitte als Anteil der Kartenkante
const START_RING := {"mediterranean": 0.35, "large_islands": 0.33, "small_islands": 0.34, "tournament_islands": 0.33}

var type := "continental"
var size := BASE_SIZE
var starts: Array = []
# Inseln als [Mitte, Radius]
var islands: Array = []
# Jenseits davon (groesste Koordinate) ist immer offenes Meer bzw. Kartenrand
var sea_edge := 196.0
var noise := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var coast_noise := FastNoiseLite.new()
var lake_noise := FastNoiseLite.new()
var _strait := Vector2.DOWN
# Berge als {a, b, half, top}: Kamm von a nach b, halbe Breite am Fuss, Gipfelhoehe. Erst ab Kartenform 3
var massifs: Array = []
var _relief := PackedFloat32Array()
var _air := PackedFloat32Array()
var _air_cells := 0
const AIR_STEP := 8.0
## Hoeher am Berg geht niemand zu Fuss, dort steht auch nichts zum Abbauen
const CLIMB := 3.5
const PASS_WIDTH := 24.0
const GRID_STEP := 2.0
var _grid := PackedFloat32Array()
var _grid_cells := 0
var _grid_origin := 0.0


static func has_islands(map_type: String) -> bool:
	return map_type in ISLAND_TYPES


static func default_starts(map_type: String, map_size: float, count: int, turn: float) -> Array:
	"""Gleich weit voneinander entfernte Plaetze auf einem Ring; turn dreht den Ring."""
	var result: Array = []
	var radius := map_size * float(START_RING.get(map_type, 0.30))
	for index in count:
		var angle := TAU * float(index) / float(maxi(1, count)) + turn
		result.append(Vector2(cos(angle), sin(angle)) * radius)
	return result


static func turn_of(map_seed: int) -> float:
	return fposmod(float(map_seed) * 0.6180339887, 1.0) * TAU


func setup(map_type: String, map_seed: int, map_size: float, start_points: Array, shape_version: int = 3) -> void:
	type = map_type if map_type in TYPES else "continental"
	size = map_size
	starts = start_points.duplicate()
	noise.seed = map_seed
	noise.frequency = 0.011
	noise.fractal_octaves = 4
	detail.seed = map_seed + 977
	detail.frequency = 0.052
	detail.fractal_octaves = 2
	coast_noise.seed = map_seed + 1733
	coast_noise.frequency = 0.017
	coast_noise.fractal_octaves = 3
	lake_noise.seed = map_seed + 3119
	lake_noise.frequency = 0.0095
	lake_noise.fractal_octaves = 2
	var random := RandomNumberGenerator.new()
	random.seed = map_seed + 5
	# Meeresarm zwischen zwei Spielern, damit er niemanden abschneidet
	var gap := PI / float(maxi(1, starts.size()))
	var first: Vector2 = starts[0] if not starts.is_empty() else Vector2.RIGHT
	_strait = Vector2.from_angle(first.angle() + gap)
	islands.clear()
	if has_islands(type):
		_make_islands(random)
	match type:
		"highlands", "plains", "mountains":
			sea_edge = size * 0.5 + 34.0
		"mediterranean":
			sea_edge = size * 0.5 + 22.0
		"large_islands", "small_islands", "tournament_islands":
			sea_edge = size * 0.5 + 6.0
		_:
			sea_edge = size * 0.455
	massifs.clear()
	if shape_version >= 3 and type in ["mountains", "highlands", "continental"]:
		random.seed = map_seed + 9001
		_make_mountains(random)
		_keep_open()


func _make_mountains(random: RandomNumberGenerator) -> void:
	"""Gleich viele Berge je Spieler im gleichen Abstand; im Gebirge dazu Bergzuege zwischen den Nachbarn."""
	var angles: Array = starts.map(func(point): return (point as Vector2).angle())
	angles.sort()
	if type == "mountains" and angles.size() > 1:
		var ring: float = (starts[0] as Vector2).length()
		for index in angles.size():
			var from: float = angles[index]
			var gap := fposmod(float(angles[(index + 1) % angles.size()]) - from, TAU)
			var half := clampf(2.0 * ring * sin(minf(gap, PI) * 0.5) * 0.22, 11.0, 27.0)
			_ridge(from + gap * 0.5, half, angles.size(), random)
	var wanted: int = {"mountains": 1, "highlands": 2, "continental": 1}[type]
	wanted = maxi(1, roundi(wanted * pow(size / BASE_SIZE, 2.0)))
	for attempt in 60:
		if wanted <= 0 or starts.is_empty():
			break
		var reach := size * random.randf_range(0.10, 0.40 if type != "continental" else 0.33)
		var turn := random.randf_range(-PI, PI) / float(starts.size())
		var lean := random.randf() * TAU
		var long := random.randf_range(8.0, 24.0)
		var half := random.randf_range(19.0, 26.0)
		var made: Array = []
		for start in starts:
			var angle: float = (start as Vector2).angle()
			var middle := Vector2.from_angle(angle + turn) * reach
			var along := Vector2.from_angle(angle + lean) * long
			made.append({"a": middle - along, "b": middle + along, "half": half, "top": half * random.randf_range(0.75, 0.9)})
		if _fits(made):
			massifs.append_array(made)
			wanted -= 1


func _ridge(angle: float, half: float, arms: int, random: RandomNumberGenerator) -> void:
	"""Bergzug von der Mitte zum Rand mit einem Pass; die Mitte bleibt fuer alle offen."""
	var out := Vector2.from_angle(angle)
	var inner := half * 0.8 + 16.0
	if arms > 2:
		inner = maxf(inner, (2.0 * half + PASS_WIDTH) / (2.0 * sin(PI / arms)))
	var gate := size * random.randf_range(0.25, 0.30)
	# Der flache Fuss ist noch begehbar, deshalb duerfen sich die Raender fast beruehren
	var room := 9.0 + half * 0.8
	if gate - room - inner > 6.0:
		massifs.append({"a": out * inner, "b": out * (gate - room), "half": half, "top": half * 0.85})
	massifs.append({"a": out * maxf(gate + room, inner), "b": out * size * 0.72, "half": half, "top": half * 0.85})


func _fits(made: Array) -> bool:
	for index in made.size():
		var one: Dictionary = made[index]
		if minf(_near_start(one["a"]), _near_start(one["b"])) < 46.0 + float(one["half"]) or _near_start((one["a"] + one["b"]) * 0.5) < 46.0 + float(one["half"]):
			return false
		for other in massifs + made.slice(0, index):
			var points := Geometry2D.get_closest_points_between_segments(one["a"], one["b"], other["a"], other["b"])
			if points[0].distance_to(points[1]) < float(one["half"]) + float(other["half"]) + PASS_WIDTH:
				return false
	return true


func _keep_open() -> void:
	"""Berge duerfen niemanden einsperren: notfalls faellt der zuletzt gesetzte wieder weg."""
	if starts.size() < 2 or massifs.is_empty():
		return
	const STEP := 4.0
	var cells := int(size / STEP)
	var wet := PackedByteArray()
	wet.resize(cells * cells)
	for row in cells:
		for column in cells:
			wet[row * cells + column] = 1 if water(column * STEP - size * 0.5, row * STEP - size * 0.5) > 0.4 else 0
	var before := _reached(wet, cells, STEP)
	while not massifs.is_empty():
		var closed := wet.duplicate()
		for row in cells:
			for column in cells:
				if _mountain(Vector2(column * STEP - size * 0.5, row * STEP - size * 0.5)) > CLIMB * 0.7:
					closed[row * cells + column] = 1
		if _reached(closed, cells, STEP) >= before:
			return
		massifs.pop_back()


func _reached(closed: PackedByteArray, cells: int, step: float) -> int:
	"""Wie viele Startplaetze sind vom ersten aus zu Fuss erreichbar?"""
	var at: Array = starts.map(func(point): return clampi(int((point.y + size * 0.5) / step), 0, cells - 1) * cells + clampi(int((point.x + size * 0.5) / step), 0, cells - 1))
	var seen := closed.duplicate()
	var stack := PackedInt32Array([at[0]])
	seen[at[0]] = 2
	while not stack.is_empty():
		var here := stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var column := here % cells
		for next in [here - 1 if column > 0 else -1, here + 1 if column < cells - 1 else -1, here - cells, here + cells]:
			if next >= 0 and next < cells * cells and seen[next] == 0:
				seen[next] = 2
				stack.append(next)
	return at.filter(func(index): return seen[index] == 2).size()


func _mountain(point: Vector2) -> float:
	"""Hoehe der Berge ueber dem uebrigen Gelaende."""
	var best := 0.0
	for massif in massifs:
		var half: float = massif["half"]
		var near := point.distance_to(Geometry2D.get_closest_point_to_segment(point, massif["a"], massif["b"]))
		if near >= half + 5.0:
			continue
		near += coast_noise.get_noise_2d(point.x * 1.7, point.y * 1.7) * 10.0
		var inside := clampf(1.0 - near / half, 0.0, 1.0)
		if inside > 0.0:
			# Kamm mit Gipfeln und Scharten, zum Fuss hin glatter
			var crest := 0.86 + 0.42 * noise.get_noise_2d(point.x * 4.0 + 900.0, point.y * 4.0)
			best = maxf(best, float(massif["top"]) * pow(inside, 1.2) * crest + detail.get_noise_2d(point.x * 2.2, point.y * 2.2) * 5.0 * inside)
	return best * smoothstep(34.0, 50.0, _near_start(point)) if best > 0.0 else 0.0


func relief(x: float, z: float) -> float:
	"""Anteil der Berge an der Hoehe; 0 im Flachland."""
	if massifs.is_empty() or _relief.is_empty():
		return 0.0
	return _sample(_relief, _grid_cells, GRID_STEP, x, z)


func air_floor(x: float, z: float) -> float:
	"""Weich gerundete Berghoehe fuer Flugzeuge, nie niedriger als der Berg selbst."""
	if _air.is_empty():
		return 0.0
	return maxf(_sample(_air, _air_cells, AIR_STEP, x, z), relief(x, z))


func blocks_line(from: Vector3, to: Vector3) -> bool:
	"""Steht ein Berg zwischen zwei Punkten? Gewoehnliche Huegel zaehlen nicht."""
	if _air.is_empty():
		return false
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	# Die gerundete Berghoehe reicht mindestens 20 m ueber den Fuss hinaus: ist sie nirgends da, ist der Weg frei
	var near := false
	for part in ceili(flat / 30.0) + 1:
		var at := from.lerp(to, minf(1.0, part * 30.0 / maxf(flat, 0.1)))
		near = near or air_floor(at.x, at.z) > 0.0
	if not near:
		return false
	var steps := ceili(flat / GRID_STEP)
	for step in range(1, steps):
		var at := from.lerp(to, float(step) / steps)
		if relief(at.x, at.z) > 1.5 and height(at.x, at.z) > at.y:
			return true
	return false


func too_steep(x: float, z: float) -> bool:
	return relief(x, z) > CLIMB


func at_foot(x: float, z: float) -> bool:
	return relief(x, z) < 1.0 and air_floor(x, z) > 5.0


func _sample(values: PackedFloat32Array, cells: int, step: float, x: float, z: float) -> float:
	var fx := (x - _grid_origin) / step
	var fz := (z - _grid_origin) / step
	var column := int(fx)
	var row := int(fz)
	if fx < 0.0 or fz < 0.0 or column >= cells - 1 or row >= cells - 1:
		return 0.0
	var index := row * cells + column
	return lerpf(lerpf(values[index], values[index + 1], fx - column), lerpf(values[index + cells], values[index + cells + 1], fx - column), fz - row)


func _build_air() -> void:
	"""Groesste Berghoehe im Umkreis, danach weichgezeichnet."""
	_air_cells = int(ceil((_grid_cells - 1) * GRID_STEP / AIR_STEP)) + 1
	var ratio := int(AIR_STEP / GRID_STEP)
	var peaks := PackedFloat32Array()
	peaks.resize(_air_cells * _air_cells)
	for row in _air_cells:
		for column in _air_cells:
			var top := 0.0
			for dz in range(row * ratio - ratio / 2, row * ratio + ratio / 2 + 1):
				for dx in range(column * ratio - ratio / 2, column * ratio + ratio / 2 + 1):
					if dz >= 0 and dx >= 0 and dz < _grid_cells and dx < _grid_cells:
						top = maxf(top, _relief[dz * _grid_cells + dx])
			peaks[row * _air_cells + column] = top
	for widest in [true, false]:
		var next := PackedFloat32Array()
		next.resize(peaks.size())
		var reach := 3 if widest else 2
		for row in _air_cells:
			for column in _air_cells:
				var value := 0.0
				var count := 0
				for dz in range(maxi(0, row - reach), mini(_air_cells, row + reach + 1)):
					for dx in range(maxi(0, column - reach), mini(_air_cells, column + reach + 1)):
						var other := peaks[dz * _air_cells + dx]
						value = maxf(value, other) if widest else value + other
						count += 1
				next[row * _air_cells + column] = value if widest else value / count
		peaks = next
	_air = peaks


func _make_islands(random: RandomNumberGenerator) -> void:
	var nearest := size
	for a in starts.size():
		for b in range(a + 1, starts.size()):
			nearest = minf(nearest, (starts[a] as Vector2).distance_to(starts[b]))
	# So gross wie vorgesehen, aber immer mit Wasser zwischen den Nachbarn (sofern die Anzahl das zulaesst)
	var radius := minf(size * float(ISLAND_SIZE[type]), nearest * 0.5 - 12.0)
	radius = maxf(radius, 34.0)
	for point in starts:
		islands.append([point, radius])
	var extra: int = {"large_islands": 3, "small_islands": 8, "tournament_islands": 4}[type]
	var small := radius * (0.5 if type == "large_islands" else 0.45)
	var tries := 0
	var placed := 0
	while placed < extra and tries < 400:
		tries += 1
		var wide := small * random.randf_range(0.75, 1.25)
		var spot := Vector2(random.randf_range(-0.42, 0.42), random.randf_range(-0.42, 0.42)) * size
		# Die erste unbewohnte Insel moeglichst in die Mitte
		if tries == 1:
			spot = Vector2.ZERO
		var free := true
		for other in islands:
			if spot.distance_to(other[0]) < (wide + float(other[1])) * 1.2 + 20.0:
				free = false
				break
		if free:
			islands.append([spot, wide])
			placed += 1


func _near_start(point: Vector2) -> float:
	var best := 1.0e9
	for start in starts:
		best = minf(best, point.distance_to(start))
	return best


func water(x: float, z: float) -> float:
	"""0 = festes Land, 1 = offenes Meer."""
	var point := Vector2(x, z)
	var edge := maxf(absf(x), absf(z))
	if edge >= sea_edge:
		return 1.0
	var result := 0.0
	var wobble := coast_noise.get_noise_2d(x, z)
	if has_islands(type):
		result = 1.0
		for island in islands:
			var radius: float = island[1]
			var distance := point.distance_to(island[0]) + wobble * radius * 0.3
			result = minf(result, smoothstep(radius - 7.0, radius + 6.0, distance))
			if result <= 0.0:
				break
		result = maxf(result, smoothstep(size * 0.5 - 8.0, size * 0.5 + 5.0, edge))
	else:
		match type:
			"continental", "forest":
				var coast := size * 0.40
				result = smoothstep(coast - 6.0, coast + 20.0, edge + wobble * size * 0.085)
				var lake := lake_noise.get_noise_2d(x, z)
				var limit := 0.34 if type == "continental" else 0.42
				result = maxf(result, smoothstep(limit, limit + 0.12, lake))
			"mediterranean":
				var radius := size * 0.27
				var inner := point.length() + wobble * size * 0.07
				result = 1.0 - smoothstep(radius - 8.0, radius + 10.0, inner)
				# Meeresarm vom Binnenmeer zum Kartenrand
				var along := point.dot(_strait)
				if along > 0.0:
					var across := absf(point.dot(_strait.orthogonal())) + wobble * 9.0
					result = maxf(result, 1.0 - smoothstep(11.0, 22.0, across))
				result = maxf(result, smoothstep(size * 0.5 + 6.0, size * 0.5 + 20.0, edge))
			_:
				result = smoothstep(size * 0.5 + 14.0, size * 0.5 + 32.0, edge)
	# Rund um jeden Startplatz bleibt festes Land
	if result > 0.0:
		result = minf(result, smoothstep(26.0, 40.0, _near_start(point)))
	# Auf Inselkarten trennt immer ein Kanal die Gebiete zweier Spieler
	if has_islands(type) and starts.size() > 1:
		var first := 1.0e9
		var second := 1.0e9
		for start in starts:
			var distance: float = point.distance_to(start)
			if distance < first:
				second = first
				first = distance
			elif distance < second:
				second = distance
		var home: float = islands[0][1] if not islands.is_empty() else 40.0
		if first < home * 1.45:
			result = maxf(result, 1.0 - smoothstep(14.0, 28.0, second - first))
	return result


func build_cache() -> void:
	var reach := minf(sea_edge + GRID_STEP * 2.0, size * 0.5 + 40.0)
	_grid_origin = -reach
	_grid_cells = int(ceil(reach * 2.0 / GRID_STEP)) + 1
	var values := PackedFloat32Array()
	values.resize(_grid_cells * _grid_cells)
	for row in _grid_cells:
		for column in _grid_cells:
			values[row * _grid_cells + column] = _natural(_grid_origin + column * GRID_STEP, _grid_origin + row * GRID_STEP)
	if not massifs.is_empty():
		var tops := PackedFloat32Array()
		tops.resize(values.size())
		for row in _grid_cells:
			for column in _grid_cells:
				var x := _grid_origin + column * GRID_STEP
				var z := _grid_origin + row * GRID_STEP
				var top := _mountain(Vector2(x, z))
				if top > 0.0 and maxf(absf(x), absf(z)) < sea_edge:
					tops[row * _grid_cells + column] = top * (1.0 - water(x, z))
		_relief = tops
		_build_air()
	_grid = values


func height(x: float, z: float) -> float:
	"""Natuerliche Gelaendehoehe ohne eingeebnete Bauplaetze."""
	if maxf(absf(x), absf(z)) >= sea_edge:
		return SEA_FLOOR
	if _grid_cells > 1:
		var fx := (x - _grid_origin) / GRID_STEP
		var fz := (z - _grid_origin) / GRID_STEP
		var column := int(fx)
		var row := int(fz)
		if fx >= 0.0 and fz >= 0.0 and column < _grid_cells - 1 and row < _grid_cells - 1:
			var index := row * _grid_cells + column
			var tx := fx - column
			return lerpf(lerpf(_grid[index], _grid[index + 1], tx),
				lerpf(_grid[index + _grid_cells], _grid[index + _grid_cells + 1], tx), fz - row)
	return _natural(x, z)


func _natural(x: float, z: float) -> float:
	if maxf(absf(x), absf(z)) >= sea_edge:
		return SEA_FLOOR
	var base := noise.get_noise_2d(x, z) * 2.6 + detail.get_noise_2d(x, z) * 0.7 + 2.4
	var flat := smoothstep(24.0, 48.0, _near_start(Vector2(x, z)))
	match type:
		"highlands":
			var hills := maxf(noise.get_noise_2d(x * 1.9, z * 1.9) * 9.0, -1.2)
			base = 2.4 + hills * flat + detail.get_noise_2d(x, z) * 0.6
		"mountains":
			base = 2.4 + noise.get_noise_2d(x, z) * 1.8 + detail.get_noise_2d(x, z) * 0.5
		"plains":
			base = 2.4 + noise.get_noise_2d(x, z) * 1.1 + detail.get_noise_2d(x, z) * 0.35
		"mediterranean":
			base = maxf(base, 0.9)
		"large_islands", "small_islands", "tournament_islands":
			# Keine Tuempel auf den Inseln: Wasser nur ringsum
			base = maxf(base, 1.1)
		_:
			# Seen kommen aus der Wasserkarte, nicht aus zufaelligen Senken
			base = maxf(base, 0.8)
	# Heimatflaeche ruhiger
	base = lerpf(maxf(base, 1.6), base, flat)
	var shore := water(x, z)
	if not massifs.is_empty():
		base += _mountain(Vector2(x, z))
	return base * (1.0 - shore) + SEA_FLOOR * shore


func land_share() -> float:
	"""Anteil Land auf der bespielbaren Flaeche (fuer die Anzeige)."""
	var land := 0
	var total := 0
	for row in 40:
		for column in 40:
			var x := (float(column) + 0.5) / 40.0 * size - size * 0.5
			var z := (float(row) + 0.5) / 40.0 * size - size * 0.5
			total += 1
			if height(x, z) > -1.35:
				land += 1
	return float(land) / float(total)
