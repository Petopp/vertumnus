extends RefCounted
# Transportdrohnen: holen Waren von selbst am Betrieb ab und bringen sie ins naechste Lager. Ein Betrieb je Drohne; der
# arbeitet eine Weile schneller ("served"), und dort fahren keine Lastwagen mehr. Die Ware selbst steht schon im Vorrat,
# getragen wird nur das Bild davon. Akku, Laden und Landen: drone_system.gd. Nur beim Gastgeber gerechnet.

const TYPE := "transport_drone"
## Je fertige Drohnenstation so viele, insgesamt hoechstens MOST je Spieler; zaehlt nicht zu den Kampfdrohnen
const PER_STATION := 4
const MOST := 12
const BOOST := 0.5
## So viele Sekunden wirkt eine Abholung
const SERVED := 45.0
const LOADING := 2.4
const JOBS := ["ferry", "ferry_home"]
## Flughoehe beim Auf- und Abladen
const DIP := 6.0
const WITHOUT := ["lumber_camp", "stonecutter"]
const FOLDER := "res://assets/vehicles/%s.glb"
const ModelVisualScript := preload("res://scripts/game/model_visual.gd")

var w: GameWorld


func _init(world: GameWorld) -> void:
	w = world


func is_courier(entity: Dictionary) -> bool:
	return String(entity.get("type", "")) == TYPE


func count(owner: int) -> int:
	"""Eigene Transportdrohnen einschliesslich der bestellten."""
	var total := 0
	for entity in w.entities.values():
		if int(entity.get("owner", -1)) != owner:
			continue
		if is_courier(entity):
			total += 1
		elif String(entity.get("type", "")) == w.drone_sys.STATION:
			total += entity.get("queue", []).count(TYPE)
	return total


func limit(owner: int) -> int:
	return mini(MOST, w.drone_sys.stations_of(owner) * PER_STATION)


func serves(shop: Dictionary) -> bool:
	return float(shop.get("served", 0.0)) > 0.0


func rest(entity: Dictionary, delta: float) -> void:
	"""Unbeschaeftigt: Betrieb suchen, sonst heim zur Station. Angehalten ("halt") bleibt sie, wo sie ist."""
	if bool(entity.get("halt", false)):
		return
	entity["haul_wait"] = float(entity.get("haul_wait", 0.0)) - delta
	if float(entity["haul_wait"]) > 0.0:
		return
	entity["haul_wait"] = 2.0 + float(int(entity["id"]) % 5) * 0.2
	var shop := _find_shop(entity)
	if shop > 0:
		_order(entity, "ferry", shop)
	elif not w.drone_sys.is_docked(entity) and String(entity.get("air_state", "")) != "return":
		w.drone_sys.recall(int(entity["owner"]), [int(entity["id"])], 0)


func _wants(shop: Dictionary, owner: int) -> bool:
	return not shop.is_empty() and int(shop.get("owner", -1)) == owner and w.workshop_sys.is_workshop(shop) and String(shop["type"]) not in WITHOUT \
		and float(shop.get("build_progress", 1.0)) >= 1.0 and w.workshop_sys.busy(shop)


func _find_shop(entity: Dictionary) -> int:
	"""Naechster arbeitender Betrieb, um den sich noch keine andere Drohne kuemmert."""
	var owner := int(entity["owner"])
	var taken := {}
	for other in w.entities.values():
		if is_courier(other) and int(other["id"]) != int(entity["id"]) and String(other.get("state", "")) in JOBS:
			taken[int(other.get("shop", 0))] = true
	var best := 0
	var best_distance := INF
	for id in w.entities:
		var shop: Dictionary = w.entities[id]
		if taken.has(int(id)) or not _wants(shop, owner):
			continue
		var distance: float = entity["pos"].distance_to(shop["pos"])
		if distance < best_distance:
			best_distance = distance
			best = int(id)
	return best


func _order(entity: Dictionary, state: String, berth: int) -> void:
	entity["state"] = state
	entity["berth"] = berth
	if state == "ferry":
		entity["shop"] = berth
	entity["target_id"] = 0
	entity["path"] = []
	entity["loading"] = 0.0
	entity["dip"] = false


func _stop(entity: Dictionary) -> void:
	entity["state"] = "idle"
	entity["shop"] = 0
	entity["ware"] = ""
	entity["dip"] = false
	entity["haul_wait"] = 0.0


func haul(id: int, entity: Dictionary, delta: float) -> void:
	var berth: Dictionary = w.entities.get(int(entity.get("berth", 0)), {})
	var fetching := String(entity["state"]) == "ferry"
	if berth.is_empty() or int(berth.get("owner", -1)) != int(entity["owner"]) or (fetching and not bool(entity.get("dip", false)) and not _wants(berth, int(entity["owner"]))):
		_stop(entity)
		return
	if not bool(entity.get("dip", false)):
		if not w.move_sys._move_entity(id, entity, berth["pos"], delta, 0.8):
			return
		entity["dip"] = true
		entity["loading"] = LOADING
	entity["loading"] = float(entity["loading"]) - delta
	if float(entity["loading"]) > 0.0:
		return
	if fetching:
		entity["ware"] = w.workshop_sys.good_of(berth)
		berth["served"] = SERVED
		var store: Dictionary = w.carrier_view._store_for(berth)
		if store.is_empty():
			_stop(entity)
			return
		_order(entity, "ferry_home", int(store["id"]))
		return
	entity["ware"] = ""
	var shop: Dictionary = w.entities.get(int(entity.get("shop", 0)), {})
	if _wants(shop, int(entity["owner"])):
		_order(entity, "ferry", int(entity["shop"]))
	else:
		_stop(entity)


# --- Darstellung (auch beim Mitspieler) ---

func show_ware(entry: Dictionary, entity: Dictionary, height: float) -> void:
	"""Ware haengt unter der Drohne; beim Abladen verschwindet sie."""
	var ware := String(entity.get("ware", ""))
	if String(entry.get("ware", "")) != ware:
		entry["ware"] = ware
		if entry.has("ware_model"):
			(entry["ware_model"] as Node3D).queue_free()
			entry.erase("ware_model")
		if w.carrier_view.LOAD.has(ware):
			var goods := ModelVisualScript.new()
			goods.setup(FOLDER % w.carrier_view.LOAD[ware], "cargo", 10.0, Color.WHITE, 0.0)
			goods.scale = Vector3.ONE * 1.5
			(entry["root"] as Node3D).add_child(goods)
			entry["ware_model"] = goods
	if entry.has("ware_model"):
		(entry["ware_model"] as Node3D).position.y = height - 0.5
