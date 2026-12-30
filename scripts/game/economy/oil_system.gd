extends RefCounted
# Oel aus dem Meer: Bohrinseln foerdern in ihren eigenen Tank, Oeltanker fahren es selbststaendig in den naechsten Hafen.
# Nur beim Gastgeber gerechnet. Ohne Tanker kommt nichts an Land. Oel an Land: workshop_system.gd ("oil_pump").

const RIG := "oil_rig"
const TANKER := "oil_tanker"
## Tank der Bohrinsel, Foerderung je Sekunde, Ladung eines Tankers und Tempo beim Umladen
const STORE := 200.0
const FLOW := 1.3
const LOAD := 120.0
const PUMP := 40.0
## Lebenspunkte je Sekunde, die eine beschaedigte Bohrinsel selbst wiederherstellt
const MEND := 3.0
## So nah am Ziel wird umgeladen, zusaetzlich zur halben Schiffslaenge
const REACH := 14.0

var w: GameWorld
var tick := 0.0


func _init(world: GameWorld) -> void:
	w = world


func is_tanker(entity: Dictionary) -> bool:
	return String(entity.get("type", "")) == TANKER


func step(delta: float) -> void:
	tick += delta
	if tick < 0.5:
		return
	var passed := tick
	tick = 0.0
	for entity in w.entities.values():
		if String(entity.get("type", "")) == RIG:
			_rig(entity, passed)


func _rig(rig: Dictionary, passed: float) -> void:
	if float(rig.get("build_progress", 1.0)) < 1.0:
		# Kein Buerger kommt hierher: Die Insel wird fertig angeliefert und stellt sich selbst auf
		var time := float(GameData.buildings[RIG]["build_time"])
		var part := minf(1.0 - float(rig["build_progress"]), passed / time)
		rig["build_progress"] = float(rig["build_progress"]) + part
		rig["hp"] = mini(int(rig["max_hp"]), int(rig["hp"]) + ceili(float(rig["max_hp"]) * 0.8 * part))
		if float(rig["build_progress"]) > 0.999:
			rig["build_progress"] = 1.0
			w._tell(int(rig["owner"]), "Bohrinsel ist fertig")
			if int(rig["owner"]) == w.local_id:
				AudioManager.play_ui("complete_" + RIG, -2.0)
	if float(rig["build_progress"]) < 1.0:
		return
	if int(rig["hp"]) < int(rig["max_hp"]):
		# Buerger kommen nicht hin: Die Mannschaft repariert selbst, langsam
		rig["mend"] = float(rig.get("mend", 0.0)) + MEND * passed
		rig["hp"] = mini(int(rig["max_hp"]), int(rig["hp"]) + int(rig["mend"]))
		rig["mend"] = fmod(float(rig["mend"]), 1.0)
	if not rig.has("site") or int(rig["site"]) < 0 or float(w.geology_sys.deposits[int(rig["site"])]["amount"]) <= 0.0:
		w.workshop_sys._look_for_ore(rig)
	if int(rig["site"]) < 0:
		return
	var site: Dictionary = w.geology_sys.deposits[int(rig["site"])]
	var amount := minf(FLOW * passed * (1.0 + w.economy_sys.effect(int(rig["owner"]), "gather_all")), STORE - float(rig.get("store", 0.0)))
	if not w.infinite_resources:
		amount = minf(amount, float(site["amount"]))
		site["amount"] = float(site["amount"]) - amount
	rig["left"] = int(site["amount"])
	rig["store"] = float(rig.get("store", 0.0)) + amount


# --- Tanker ---

func rest(entity: Dictionary, delta: float) -> void:
	"""Unbeschaeftigt: naechste Fahrt suchen, ausser der Spieler hat das Schiff angehalten."""
	if bool(entity.get("halt", false)):
		return
	entity["haul_wait"] = float(entity.get("haul_wait", 0.0)) - delta
	if float(entity["haul_wait"]) > 0.0:
		return
	entity["haul_wait"] = 3.0
	if float(entity.get("carry", 0.0)) >= LOAD * 0.5:
		_to_harbor(entity)
		return
	var rig := _rig_for(entity)
	if rig > 0:
		_sail(entity, "haul", rig)
	elif float(entity.get("carry", 0.0)) > 0.0:
		_to_harbor(entity)


func _rig_for(entity: Dictionary) -> int:
	var best := 0
	var best_distance := INF
	for id in w.entities:
		var rig: Dictionary = w.entities[id]
		if String(rig.get("type", "")) != RIG or int(rig["owner"]) != int(entity["owner"]) or float(rig.get("build_progress", 1.0)) < 1.0:
			continue
		var waiting := float(rig.get("store", 0.0))
		for other in w.entities.values():
			if is_tanker(other) and int(other["id"]) != int(entity["id"]) and String(other["state"]) == "haul" and int(other.get("berth", 0)) == int(id):
				waiting -= LOAD
		if waiting < 20.0:
			continue
		var distance: float = entity["pos"].distance_to(rig["pos"])
		if distance < best_distance:
			best_distance = distance
			best = int(id)
	return best


func _to_harbor(entity: Dictionary) -> void:
	var harbor: int = w.naval_sys._home_harbor(entity)
	if harbor > 0:
		_sail(entity, "haul_home", harbor)
	else:
		entity["state"] = "idle"
		entity["haul_wait"] = 20.0
		w._tell(int(entity["owner"]), "Zum Abliefern wird ein Hafen gebraucht")


func _sail(entity: Dictionary, state: String, berth: int) -> void:
	entity["state"] = state
	entity["berth"] = berth
	entity["target"] = w.navigation.nearest_water(w.entities[berth]["pos"], w.naval_sys._clearance(entity), entity["pos"])
	w.move_sys._start_path(entity, entity["target"])


func haul(id: int, entity: Dictionary, delta: float) -> void:
	var berth: Dictionary = w.entities.get(int(entity.get("berth", 0)), {})
	if berth.is_empty() or int(berth["owner"]) != int(entity["owner"]):
		entity["state"] = "idle"
		entity["haul_wait"] = 0.0
		return
	if entity["pos"].distance_to(berth["pos"]) > w.naval_sys._ship_length(TANKER) * 0.5 + REACH:
		if not w.move_sys._move_entity(id, entity, entity["target"], delta, 2.0):
			return
	entity["speed_now"] = 0.0
	if String(entity["state"]) == "haul":
		var room := LOAD - float(entity.get("carry", 0.0))
		var amount := minf(PUMP * delta, minf(room, float(berth.get("store", 0.0))))
		berth["store"] = float(berth.get("store", 0.0)) - amount
		entity["carry"] = float(entity.get("carry", 0.0)) + amount
		if room - amount <= 0.01 or float(berth["store"]) <= 0.01:
			_to_harbor(entity)
		return
	var ashore := minf(PUMP * delta, float(entity.get("carry", 0.0)))
	entity["carry"] = float(entity["carry"]) - ashore
	entity["ashore"] = float(entity.get("ashore", 0.0)) + ashore
	var whole := int(float(entity["ashore"]) + 0.001)
	entity["ashore"] = float(entity["ashore"]) - whole
	if w.players.has(int(entity["owner"])):
		w.economy_sys.credit(int(entity["owner"]), "oil", whole)
	if float(entity["carry"]) <= 0.001:
		entity["carry"] = 0.0
		entity["state"] = "idle"
		entity["haul_wait"] = 0.0
