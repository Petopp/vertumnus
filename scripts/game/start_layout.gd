extends RefCounted

## Startplaetze nach Teams verteilen (nur der Gastgeber rechnet, das Ergebnis steht in config["starts"],
## damit alle Rechner dieselben Plaetze und dieselbe Karte bekommen).
##
## Alle Plaetze liegen wie bisher auf dem Ring aus map_shape.gd. Neu ist nur die Reihenfolge und
## der Winkelabstand:
##   - "Teams starten zusammen": Mitglieder eines Teams liegen nebeneinander, zwischen den Teams
##     bleibt eine groessere Luecke (auf Inselkarten gleiche Abstaende, damit jede Insel gleich gross bleibt).
##   - "Zufaellige Startplaetze": Reihenfolge der Parteien und ihrer Mitglieder wird gemischt (mit dem Karten-Seed,
##     also auf jedem Rechner gleich).
## Ergebnis: Array von Vector2, Index = Position der Spielernummer in der sortierten Liste (wie world._player_spawn).

const MapShape := preload("res://scripts/game/map_shape.gd")
const Teams := preload("res://scripts/game/teams.gd")

# Mindestabstand zweier Startplaetze bei Kartengroesse 440 (Platz fuer eine Basis von gut 30 m Radius)
const MIN_SPACE := 72.0
# Abstand innerhalb eines Teams als Anteil des gleichmaessigen Abstands
const TEAM_SQUEEZE := 0.72


static func arrange(map_type: String, map_size: float, peers: Dictionary, turn: float,
		together: bool, shuffle: bool, rng_seed: int) -> Array:
	var ids: Array = peers.keys().map(func(raw): return int(raw))
	ids.sort()
	var count := ids.size()
	if count == 0:
		return []
	var radius := map_size * float(MapShape.START_RING.get(map_type, 0.30))
	# Parteien in Reihenfolge der Lobby-Plaetze
	var by_slot := func(a, b): return _slot_of(peers, a) < _slot_of(peers, b)
	var groups: Array = []
	if together:
		var team_info := {}
		for pid in ids:
			team_info[pid] = {"team": Teams.normalize(_peer(peers, pid).get("team", Teams.NONE))}
		groups = Teams.sides(team_info)
	else:
		for pid in ids:
			groups.append([pid])
	for group in groups:
		group.sort_custom(by_slot)
	groups.sort_custom(func(a, b): return _slot_of(peers, a[0]) < _slot_of(peers, b[0]))
	if shuffle:
		var rng := RandomNumberGenerator.new()
		rng.seed = rng_seed + 4711
		_shuffle(groups, rng)
		for group in groups:
			_shuffle(group, rng)
	# Winkel: im Team enger, zwischen den Teams weiter
	var equal := TAU / float(count)
	var inner := equal
	if together and groups.size() > 1 and groups.size() < count and not MapShape.has_islands(map_type):
		var squeezed := equal * TEAM_SQUEEZE
		if 2.0 * radius * sin(squeezed * 0.5) >= MIN_SPACE * map_size / MapShape.BASE_SIZE:
			inner = squeezed
	var gap := (TAU - inner * float(count - groups.size())) / float(groups.size())
	var angle_of := {}
	var angle := turn
	for group in groups:
		for k in group.size():
			angle_of[int(group[k])] = angle
			angle += inner if k < group.size() - 1 else gap
	var result: Array = []
	for pid in ids:
		result.append(Vector2.from_angle(float(angle_of[pid])) * radius)
	return result


static func nearest_gap(starts: Array) -> float:
	"""Kleinster Abstand zweier Startplaetze (fuer Pruefungen)."""
	var best := INF
	for a in starts.size():
		for b in range(a + 1, starts.size()):
			best = minf(best, (starts[a] as Vector2).distance_to(starts[b]))
	return best


static func _peer(peers: Dictionary, pid: int) -> Dictionary:
	return peers.get(pid, peers.get(str(pid), {}))


static func _slot_of(peers: Dictionary, pid: int) -> int:
	return int(_peer(peers, pid).get("slot", pid))


static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep = list[i]
		list[i] = list[j]
		list[j] = keep
