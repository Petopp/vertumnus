extends RefCounted

## Form der Karte: Wasser, Inseln, Huegel und Startplaetze je Kartentyp.
## Kartentypen und ihre Landanteile
## (Data/Random Map Scripts: Kontinental ~74 % Land, grosse Inseln 50 %, kleine 35 %, Turnier 22 %).
## Wird von der Welt und von der Kartenvorschau benutzt; gleiche Angaben ergeben dieselbe Karte.

const BASE_SIZE := 440.0
const SEA_FLOOR := -2.2

const TYPES := ["continental", "mediterranean", "highlands", "plains", "forest", "large_islands", "small_islands", "tournament_islands"]
const TITLES := {
	"continental": "Kontinental", "mediterranean": "Mittelmeer", "highlands": "Hochland", "plains": "Ebenen",
	"forest": "Waldland", "large_islands": "Große Inseln", "small_islands": "Kleine Inseln", "tournament_islands": "Turnierinseln",
}
const HINTS := {
	"continental": "Viel Land, rundherum Küste mit Buchten, dazu einige Seen.",
	"mediterranean": "Viel Land um ein Binnenmeer mit Meeresarm.",
	"highlands": "Viele Hügel, kein Wasser.",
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


func setup(map_type: String, map_seed: int, map_size: float, start_points: Array) -> void:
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
		"highlands", "plains":
			sea_edge = size * 0.5 + 34.0
		"mediterranean":
			sea_edge = size * 0.5 + 22.0
		"large_islands", "small_islands", "tournament_islands":
			sea_edge = size * 0.5 + 6.0
		_:
			sea_edge = size * 0.455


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
