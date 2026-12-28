extends RefCounted
# Eingeebnete Flaechen unter Gebaeuden, damit diese buendig auf dem Boden stehen.

# Rand um die Grundflaeche, der noch ganz eben ist (etwas mehr als ein Gelaenderaster)
const APRON := 2.6
# Breite des Uebergangs zum natuerlichen Gelaende
const BLEND := 7.5
const CELL := 16.0

var pads := {}
var grid := {}


func has(id: int) -> bool:
	return pads.has(id)


func add(id: int, center: Vector2, half: Vector2, height: float, lower_only := false) -> Rect2:
	"""Merkt eine Flaeche und liefert den Bereich, in dem sich das Gelaende aendert."""
	var pad := {"id": id, "center": center, "half": half, "height": height, "lower": lower_only}
	pads[id] = pad
	var reach := half + Vector2.ONE * (APRON + BLEND)
	var area := Rect2(center - reach, reach * 2.0)
	for cx in range(floori(area.position.x / CELL), floori(area.end.x / CELL) + 1):
		for cz in range(floori(area.position.y / CELL), floori(area.end.y / CELL) + 1):
			var key := Vector2i(cx, cz)
			if not grid.has(key):
				grid[key] = []
			grid[key].append(pad)
	return area


func level_at_overlap(center: Vector2, half: Vector2) -> float:
	"""Hoehe einer Nachbarflaeche, die die neue beruehrt (NAN, wenn keine). So entstehen keine Stufen."""
	for id in pads:
		var pad: Dictionary = pads[id]
		var gap: Vector2 = (pad["center"] - center).abs() - pad["half"] - half
		if not pad["lower"] and gap.x < APRON and gap.y < APRON:
			return pad["height"]
	return NAN


func covers(x: float, z: float) -> bool:
	"""Liegt der Punkt unter einem Gebaeude?"""
	for pad in grid.get(Vector2i(floori(x / CELL), floori(z / CELL)), []):
		if absf(x - pad["center"].x) <= pad["half"].x + 0.8 and absf(z - pad["center"].y) <= pad["half"].y + 0.8:
			return true
	return false


func apply(x: float, z: float, natural: float) -> float:
	var near: Array = grid.get(Vector2i(floori(x / CELL), floori(z / CELL)), [])
	if near.is_empty():
		return natural
	var core := NAN
	var weight := 0.0
	var blended := natural
	for pad in near:
		if pad["lower"]:
			# Nur abtragen (Hafen): nie Land aufschuetten
			var mx: float = absf(x - pad["center"].x) - pad["half"].x
			var mz: float = absf(z - pad["center"].y) - pad["half"].y
			if mx <= 0.5 and mz <= 0.5:
				return minf(natural, pad["height"])
			continue
		var dx: float = absf(x - pad["center"].x) - pad["half"].x
		var dz: float = absf(z - pad["center"].y) - pad["half"].y
		# Direkt unter einem Gebaeude gilt immer dessen Hoehe
		if dx <= 0.0 and dz <= 0.0:
			return pad["height"]
		var outside := Vector2(maxf(dx - APRON, 0.0), maxf(dz - APRON, 0.0)).length()
		if outside <= 0.0:
			core = pad["height"]
		elif outside < BLEND:
			var strength := 1.0 - smoothstep(0.0, BLEND, outside)
			if strength > weight:
				weight = strength
				blended = lerpf(natural, pad["height"], strength)
	return core if not is_nan(core) else blended
