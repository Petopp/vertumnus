extends RefCounted
## Selbststaendiges Erkunden: Einheiten suchen sich das naechste unbekannte Gebiet, bis alles Erreichbare gesehen ist.
## Laeuft nur beim Gastgeber. Der Nebel gehoert immer nur dem eigenen Bildschirm, deshalb fuehrt er hier fuer jeden
## Spieler mit Kundschaftern eine eigene, grobe Karte.

const CELL := 8.0
const CHECK := 0.4
# So lange darf ein Ziel dauern, dann gilt es als unerreichbar
const PATIENCE := 60.0
const CHOICES := 14
const SPREAD := 45.0

var w: GameWorld
var cells := 0
var half := 0.0
# Spieler -> PackedByteArray: 1 = gesehen (oder nicht erreichbar)
var maps := {}
var mark_timer := 0.0
var searched_frame := -1


func _init(world: GameWorld) -> void:
	w = world


func can_explore(entity: Dictionary) -> bool:
	return String(entity.get("kind", "")) == "unit" and not w._is_plane(entity) and float(entity.get("speed", 0.0)) > 0.0


func start(entity: Dictionary) -> void:
	var owner := int(entity["owner"])
	if not maps.has(owner):
		_new_map(owner)
	entity.erase("hold")
	entity.erase("resume_move")
	entity.erase("explore_until")
	entity["state"] = "explore"
	entity["target_id"] = 0
	entity["gather_node"] = 0
	entity["waypoints"] = []
	entity["path"] = []
	entity["target"] = entity["pos"]
	entity["explore_check"] = 0.0


func _new_map(owner: int) -> void:
	half = w.MAP_SIZE * 0.5
	cells = ceili(half * 2.0 / CELL)
	var map := PackedByteArray()
	map.resize(cells * cells)
	# Was der Spieler am Gastgeber-Bildschirm schon kennt (auch nach dem Laden)
	if owner == w.local_id and w.fog_enabled and w.fog != null:
		for index in map.size():
			if w.fog.is_explored(_center(index)):
				map[index] = 1
	maps[owner] = map
	_mark()


func _center(index: int) -> Vector3:
	return Vector3((float(index % cells) + 0.5) * CELL - half, 0.0, (float(index / cells) + 0.5) * CELL - half)


func _index(point: Vector3) -> int:
	return clampi(int((point.z + half) / CELL), 0, cells - 1) * cells + clampi(int((point.x + half) / CELL), 0, cells - 1)


func tick(delta: float) -> void:
	if maps.is_empty():
		return
	mark_timer -= delta
	if mark_timer <= 0.0:
		mark_timer = 0.5
		_mark()


func _mark() -> void:
	"""Alles eintragen, was die eigenen und verbuendeten Einheiten gerade sehen."""
	for owner in maps:
		var map: PackedByteArray = maps[owner]
		for entity in w.entities.values():
			var other := int(entity.get("owner", -1))
			if other != owner and not w._is_ally(owner, other):
				continue
			var pos: Vector3 = entity["pos"]
			var radius := maxf(w._vision_of(entity), CELL * 0.75)
			var x0 := maxi(0, int((pos.x - radius + half) / CELL))
			var x1 := mini(cells - 1, int((pos.x + radius + half) / CELL))
			var z0 := maxi(0, int((pos.z - radius + half) / CELL))
			var z1 := mini(cells - 1, int((pos.z + radius + half) / CELL))
			var flying := String(entity.get("role", "")) == "air"
			for z in range(z0, z1 + 1):
				for x in range(x0, x1 + 1):
					var index := z * cells + x
					if map[index] == 0:
						var spot := _center(index)
						if Vector2(spot.x - pos.x, spot.z - pos.z).length_squared() <= radius * radius:
							# Hinter einem Berg ist noch nichts erkundet; der Fels selbst muss nicht besucht werden
							if not flying and w.map_shape != null and not w._too_steep(spot.x, spot.z):
								spot.y = w._terrain_height(spot.x, spot.z) + 2.0
								if w.map_shape.blocks_line(w._eye_of(entity), spot):
									continue
							map[index] = 1
		maps[owner] = map


func searched(owner: int, spot: Vector3, radius: float) -> void:
	"""Computergegner: Was das Suchschiff abgehorcht hat, muss es nicht noch einmal anfahren."""
	if not maps.has(owner):
		return
	var map: PackedByteArray = maps[owner]
	for index in map.size():
		if map[index] == 0 and _center(index).distance_to(Vector3(spot.x, 0.0, spot.z)) <= radius:
			map[index] = 1
	maps[owner] = map


func step(id: int, entity: Dictionary, delta: float) -> void:
	var owner := int(entity["owner"])
	if not maps.has(owner):
		_new_map(owner)
	var arrived := false
	if entity.has("explore_until"):
		arrived = w.move_sys._move_entity(id, entity, entity["target"], delta, 2.0)
	entity["explore_check"] = float(entity.get("explore_check", 0.0)) - delta
	if not arrived and float(entity["explore_check"]) > 0.0:
		return
	entity["explore_check"] = CHECK
	if entity.has("explore_until"):
		var goal := int(entity.get("explore_cell", 0))
		if arrived or w.match_time > float(entity["explore_until"]):
			# Naeher geht es nicht: nicht noch einmal hierher schicken
			maps[owner][goal] = 1
		elif maps[owner][goal] == 0:
			return
	# Die Suche kostet Zeit: hoechstens eine je Bild, die anderen kommen im naechsten dran
	if searched_frame == w.frame_count:
		entity["explore_check"] = 0.0
		return
	searched_frame = w.frame_count
	var next := _next_cell(id, entity, maps[owner])
	if next < 0:
		entity.erase("explore_until")
		entity["state"] = "idle"
		entity["path"] = []
		if owner == w.local_id:
			w._show_message(Loc.t("Alles Erreichbare ist erkundet"))
		return
	var spot := _center(next)
	spot.y = w._terrain_height(spot.x, spot.z)
	entity["explore_cell"] = next
	entity["explore_until"] = w.match_time + PATIENCE + entity["pos"].distance_to(spot) / maxf(1.0, float(entity.get("speed", 4.0)))
	entity["target"] = spot
	w.move_sys._start_path(entity, spot)


func _next_cell(id: int, entity: Dictionary, map: PackedByteArray) -> int:
	"""Ringweise nach aussen suchen; andere eigene Kundschafter nehmen sich andere Gebiete vor."""
	var goals: Array[Vector3] = []
	for other_id in w.entities:
		var other: Dictionary = w.entities[other_id]
		if int(other_id) != id and String(other.get("state", "")) == "explore" and int(other.get("owner", -1)) == int(entity["owner"]) and other.has("explore_until"):
			goals.append(other["target"])
	var role := String(entity.get("role", ""))
	var clearance := 0.0
	var home := 0
	if role == "naval":
		clearance = w.naval_sys._clearance(entity)
		home = w.navigation.water_near(entity["pos"], clearance)
	elif role != "air":
		home = w.navigation.land_region(entity["pos"])
	var start := _index(entity["pos"])
	var middle := Vector2i(start % cells, start / cells)
	var best := -1
	var best_score := INF
	var found := 0
	for radius in range(0, cells):
		# Weiter aussen kann nichts Besseres mehr kommen
		if found >= CHOICES or float(radius - 1) * CELL > best_score:
			break
		for step in range(-radius, radius + 1):
			for offset in ([Vector2i(step, -radius), Vector2i(step, radius), Vector2i(-radius, step), Vector2i(radius, step)] if radius > 0 else [Vector2i.ZERO]):
				var cell: Vector2i = middle + offset
				if cell.x < 0 or cell.y < 0 or cell.x >= cells or cell.y >= cells:
					continue
				var index := cell.y * cells + cell.x
				if map[index] != 0:
					continue
				var spot := _center(index)
				if role == "naval":
					if w.navigation.water_at(spot, clearance) != home:
						continue
				elif role != "air" and (not w.navigation.is_walkable(spot) or w.navigation.land_region(spot) != home):
					continue
				found += 1
				var score := Vector2(spot.x - entity["pos"].x, spot.z - entity["pos"].z).length()
				for goal in goals:
					score += maxf(0.0, SPREAD - Vector2(spot.x - goal.x, spot.z - goal.z).length()) * 2.0
				if score < best_score:
					best_score = score
					best = index
	return best
