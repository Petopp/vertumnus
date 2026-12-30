extends RefCounted
# Strom: Kraftwerke (brauchen Oel) und Solar- und Windparks versorgen eigene Betriebe im Umkreis; die arbeiten dann
# schneller. Nur beim Gastgeber gerechnet, die Kennzeichen "powered" und "running" gehen an die Mitspieler.

const RADIUS := {"power_plant": 26.0, "solar_park": 16.0}
## So viel schneller arbeitet ein Betrieb mit Strom
const BOOST := 0.3
## Oel je Sekunde, solange im Umkreis gearbeitet wird
const BURN := 0.25
## Im Wald und zwischen Felsen gibt es nichts anzutreiben
const WITHOUT := ["lumber_camp", "stonecutter"]

var w: GameWorld
var tick := 0.0


func _init(world: GameWorld) -> void:
	w = world


func is_plant(entity: Dictionary) -> bool:
	return RADIUS.has(String(entity.get("type", "")))


func in_reach(plant: Dictionary, shop: Dictionary) -> bool:
	return Vector2(plant["pos"].x - shop["pos"].x, plant["pos"].z - shop["pos"].z).length() <= float(RADIUS[plant["type"]])


func step(delta: float) -> void:
	tick += delta
	if tick < 1.0:
		return
	var passed := tick
	tick = 0.0
	var shops: Array = []
	var plants: Array = []
	for entity in w.entities.values():
		if float(entity.get("build_progress", 1.0)) < 1.0:
			continue
		if is_plant(entity):
			entity["running"] = false
			plants.append(entity)
		elif w.workshop_sys.is_workshop(entity) and String(entity["type"]) not in WITHOUT:
			entity["powered"] = false
			shops.append(entity)
	if plants.is_empty():
		return
	# Erst die Parks: Was sie versorgen, kostet kein Oel
	plants.sort_custom(func(a, b): return String(a["type"]) > String(b["type"]))
	for plant in plants:
		var owner := int(plant["owner"])
		if bool(plant.get("paused", false)):
			continue
		var customers: Array = shops.filter(func(shop): return int(shop["owner"]) == owner and not shop["powered"] and in_reach(plant, shop) and w.workshop_sys.busy(shop))
		if customers.is_empty():
			continue
		if plant["type"] == "power_plant":
			var player: Dictionary = w.players.get(owner, {})
			if int(player.get("oil", 0)) <= 0:
				continue
			var burnt := float(plant.get("burnt", 0.0)) + BURN * passed
			player["oil"] = maxi(0, int(player["oil"]) - int(burnt))
			plant["burnt"] = burnt - int(burnt)
		plant["running"] = true
		for shop in customers:
			shop["powered"] = true


func info_lines(plant: Dictionary) -> Array:
	if bool(plant.get("paused", false)):
		return [Loc.t("Angehalten")]
	if plant["type"] == "power_plant" and int(w.players.get(int(plant["owner"]), {}).get("oil", 0)) <= 0:
		return [Loc.t("Wartet auf %s") % Loc.t(w.RESOURCE_NAMES["oil"])]
	if not bool(plant.get("running", false)):
		return [Loc.t("Im Umkreis arbeitet gerade kein Betrieb")]
	var count: int = w.entities.values().filter(func(shop): return bool(shop.get("powered", false)) and int(shop.get("owner", -1)) == int(plant["owner"]) and in_reach(plant, shop)).size()
	return [Loc.t("Versorgte Betriebe: %d") % count]
