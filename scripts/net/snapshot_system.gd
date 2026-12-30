extends RefCounted
# Ausgelagert aus world.gd (Version 0.1.5). Zugriff auf den Weltzustand ueber `w`.

var w: GameWorld
## Ja-Nein-Angaben der spaeten Warenketten: Kuerzel -> Feld
const FLAGS := {"pw": "powered", "rn": "running", "fd": "fed", "bt": "concrete", "wd": "wired", "dp": "dip"}

const SyncCheck := preload("res://scripts/net/sync_check.gd")


func _init(world: GameWorld) -> void:
	w = world


func _entity_snapshot(entity: Dictionary) -> Dictionary:
	"""Nur das Noetige: Werte, die dem Standard entsprechen, werden weggelassen."""
	var info := {
		"o": int(entity.get("owner", -1)),
		"t": String(entity.get("type", "")),
		"k": String(entity.get("kind", "")),
		"p": entity["pos"],
		"hp": int(entity.get("hp", 0)),
		"mp": int(entity.get("max_hp", 0)),
	}
	var progress := float(entity.get("build_progress", 1.0))
	if progress != 1.0:
		info["bp"] = progress
	var state := String(entity.get("state", "idle"))
	if state != "idle":
		info["s"] = state
	var gather := String(entity.get("gather_type", ""))
	if gather != "":
		info["g"] = gather
	var swing := int(entity.get("swing", 0))
	if swing != 0:
		info["sw"] = swing
	var air_state := String(entity.get("air_state", ""))
	if air_state != "":
		info["as"] = air_state
		var turn := float(entity.get("turn_now", 0.0))
		if not is_zero_approx(turn):
			info["tr"] = turn
		if entity.has("combat_lift"):
			info["cl"] = entity["combat_lift"]
	var heading := float(entity.get("heading", 0.0))
	if heading != 0.0:
		info["h"] = heading
	if bool(entity.get("submerged", false)):
		info["sm"] = true
	var cargo: int = entity.get("cargo", []).size()
	if cargo != 0:
		info["cg"] = cargo
	var home := int(entity.get("home", 0))
	if home != 0:
		info["hm"] = home
	var air_time := float(entity.get("air_time", 0.0))
	if air_time != 0.0:
		info["at"] = air_time
	var fuel := float(entity.get("fuel", 0.0))
	if fuel != 0.0:
		info["fu"] = fuel
	if bool(entity.get("jammed", false)):
		info["jm"] = true
	var yaw := float(entity.get("yaw", 0.0))
	if yaw != 0.0:
		info["y"] = yaw
	var stretch := float(entity.get("stretch", 1.0))
	if stretch != 1.0:
		info["st"] = stretch
	if bool(entity.get("engaged", false)):
		if entity.get("role") == "armor":
			info["aim"] = entity.get("target_id", 0)
		info["en"] = true
	if String(entity.get("kind", "")) == "building" or String(entity.get("type", "")) in w.CARRIERS:
		info["q"] = entity.get("queue", [])
		info["qt"] = float(entity.get("queue_time", 0.0))
		info["r"] = entity.get("rally", entity["pos"])
		info["rs"] = bool(entity.get("rally_set", false))
		info["ar"] = entity.get("air_rally", {})
	if int(entity.get("farm_node", 0)) > 0:
		info["fn"] = int(entity["farm_node"])
	var workplace: int = w.workshop_sys.workplace(entity)
	if workplace > 0:
		info["wp"] = workplace
	if int(entity.get("workers", 0)) > 0:
		info["wk"] = int(entity["workers"])
	if bool(entity.get("paused", false)):
		info["ps"] = true
	if String(entity.get("type", "")) in ["mine", "pit", "oil_pump", "oil_rig"]:
		info["or"] = String(entity.get("ore", ""))
		info["lf"] = int(entity.get("left", 0))
	if String(entity.get("type", "")) == "oil_rig":
		info["st"] = int(entity.get("store", 0.0))
	elif String(entity.get("type", "")) == "oil_tanker":
		info["st"] = int(entity.get("carry", 0.0))
	if bool(entity.get("armed", false)):
		info["am"] = true
	if bool(entity.get("brick", false)):
		info["br"] = true
	for key in FLAGS:
		if bool(entity.get(FLAGS[key], false)):
			info[key] = true
	if float(entity.get("served", 0.0)) > 0.0:
		info["sv"] = true
	if String(entity.get("ware", "")) != "":
		info["wa"] = entity["ware"]
	return info


func _animal_positions() -> Dictionary:
	var result := {}
	for id in w.nodes.keys():
		if w.nodes[id].has("animal"):
			result[id] = w.nodes[id]["pos"]
	return result


func _apply_snapshot_part(snap: Dictionary, gen: int = 0) -> void:
	for raw_id in snap.keys():
		var id := int(raw_id)
		# Schon gesichert als entfernt gemeldet: ein verspaetetes aelteres Teil holt es nicht zurueck
		if w.removed_at.has(id) and int(w.removed_at[id]) >= gen:
			continue
		var info: Dictionary = snap[raw_id]
		if not w.entity_visuals.has(id):
			w._create_entity_visual(id, {
				"id": id, "owner": int(info["o"]), "type": String(info["t"]),
				"kind": String(info["k"]), "pos": info["p"], "build_progress": float(info.get("bp", 1.0)), "yaw": float(info.get("y", 0.0)), "stretch": float(info.get("st", 1.0)),
			})
		var entity: Dictionary = w.entities.get(id, {})
		var type_changed := String(entity.get("type", "")) != String(info["t"])
		entity["id"] = id
		entity["owner"] = int(info["o"])
		entity["type"] = String(info["t"])
		entity["kind"] = String(info["k"])
		entity["pos"] = info["p"]
		entity["hp"] = int(info["hp"])
		entity["max_hp"] = int(info["mp"])
		entity["build_progress"] = float(info.get("bp", 1.0))
		entity["target_pos"] = info["p"]
		entity["yaw"] = float(info.get("y", 0.0))
		entity["stretch"] = float(info.get("st", 1.0))
		entity["state"] = String(info.get("s", "idle"))
		entity["gather_type"] = String(info.get("g", ""))
		entity["swing"] = int(info.get("sw", 0))
		entity["air_state"] = String(info.get("as", ""))
		entity["turn_now"] = float(info.get("tr", 0.0))
		entity["combat_lift"] = float(info.get("cl", 0.0))
		entity["heading"] = float(info.get("h", 0.0))
		entity["submerged"] = bool(info.get("sm", false))
		entity["cargo_count"] = int(info.get("cg", 0))
		entity["home"] = int(info.get("hm", 0))
		entity["farm_node"] = int(info.get("fn", 0))
		entity["workers"] = int(info.get("wk", 0))
		entity["workplace"] = int(info.get("wp", 0))
		entity["paused"] = bool(info.get("ps", false))
		if info.has("or"):
			entity["ore"] = info["or"]
			entity["left"] = info["lf"]
		if info.has("st"):
			entity["store" if String(entity["type"]) == "oil_rig" else "carry"] = info["st"]
		entity["armed"] = bool(info.get("am", false))
		entity["brick"] = bool(info.get("br", false))
		for key in FLAGS:
			entity[FLAGS[key]] = bool(info.get(key, false))
		entity["served"] = 45.0 if info.has("sv") else 0.0
		entity["ware"] = String(info.get("wa", ""))
		if info.has("ar"):
			entity["air_rally"] = info["ar"]
		entity["air_time"] = float(info.get("at", 0.0))
		entity["fuel"] = float(info.get("fu", 0.0))
		entity["jammed"] = bool(info.get("jm", false))
		if entity.get("role") == "armor":
			entity["target_id"] = info.get("aim", 0)
		entity["engaged"] = bool(info.get("en", false))
		if info.has("q"):
			entity["queue"] = info["q"]
			entity["queue_time"] = info["qt"]
			entity["rally"] = info["r"]
			entity["rally_set"] = info["rs"]
		if type_changed or not entity.has("attack"):
			var def := w._def_of(entity)
			entity["role"] = def.get("role", "building")
			entity["attack"] = def.get("attack", 0)
			entity["range"] = def.get("range", 1.5)
			entity.erase("plane")
		w.entities[id] = entity
		var visual: Dictionary = w.entity_visuals[id]
		var root: Node3D = visual["root"]
		if String(info["k"]) == "building":
			var visual_node: Node3D = visual.get("visual")
			if visual_node != null:
				visual_node.call("set_progress", float(info.get("bp", 1.0)))


func _finish_snapshot() -> void:
	for id in w.entities.keys():
		if not w.snap_ids.has(id):
			_drop_synced_entity(id)
	for raw_id in w.selected.duplicate():
		if not w.snap_ids.has(int(raw_id)):
			w.selected.erase(int(raw_id))
	w.hud_sys._refresh_hud()
	w.hud_sys._rebuild_commands()
	if SyncCheck.enabled():
		SyncCheck.log_generation("G", w.snap_seen_gen, w.entities, true)


func _drop_synced_entity(id: int) -> void:
	"""Beim Gast: Objekt ist beim Gastgeber verschwunden (zerstoert, eingestiegen, abgebaut)."""
	if w._is_plane(w.entities[id]):
		w.effect_sys._falling_plane(id, w.entities[id])
	elif w.entities[id].get("role") == "naval":
		w.effect_sys._sink_ship(id)
	w.entities.erase(id)
	w.selected.erase(id)
	if w.entity_visuals.has(id) and not w.effect_sys._leave_corpse(id):
		var lost: Dictionary = w.entity_visuals[id]
		var lost_root: Node3D = lost["root"]
		lost_root.queue_free()
		w.entity_visuals.erase(id)


func _interpolate_visuals(delta: float) -> void:
	for raw_id in w.entity_visuals.keys():
		var id := int(raw_id)
		var entity: Dictionary = w.entities.get(id, {})
		if not entity.has("target_pos"):
			continue
		var visual: Dictionary = w.entity_visuals[id]
		var root: Node3D = visual["root"]
		var target: Vector3 = entity["target_pos"]
		root.position = root.position.lerp(target, minf(1.0, delta * 10.0))
		if w._is_plane(entity) or String(entity.get("role", "")) == "naval":
			root.rotation.y = lerp_angle(root.rotation.y, float(entity.get("heading", 0.0)), minf(1.0, delta * 8.0))


func _broadcast_snapshot() -> void:
	"""Zustand in Stuecken unter der Paketgroesse des Netzes verschicken (sonst gehen Teile verloren)."""
	if not Net.in_lan() or w.multiplayer.get_peers().is_empty():
		return
	w.snap_gen += 1
	if SyncCheck.enabled():
		SyncCheck.log_generation("H", w.snap_gen, w.entities, false)
		SyncCheck.log_players("H", w.snap_gen, w.players)
	var parts: Array = []
	var part := {}
	var used := 0
	for id in w.entities.keys():
		var info := _entity_snapshot(w.entities[id])
		var cost := var_to_bytes(info).size() + 8
		if used + cost > w.SNAP_BYTES and not part.is_empty():
			parts.append(part)
			part = {}
			used = 0
		part[id] = info
		used += cost
	parts.append(part)
	# Entfernte Objekte zusaetzlich gesichert melden: bei Paketverlust kommt eine vollstaendige Momentaufnahme
	# grosser Partien selten an, und nur sie entfernt sonst Verschwundenes beim Gast
	var gone: Array = []
	for id in w.broadcast_ids:
		if not w.entities.has(id):
			gone.append(id)
	w.broadcast_ids.clear()
	for id in w.entities.keys():
		w.broadcast_ids[id] = true
	if not gone.is_empty():
		for recipient in w.world_clients:
			w._sync_removed.rpc_id(int(recipient), w.snap_gen, gone)
	for index in parts.size():
		for recipient in w.world_clients:
			w._sync_state.rpc_id(int(recipient), w.snap_gen, index, parts.size(), parts[index])
	for pid in w.players.keys():
		for recipient in w.world_clients:
			w._sync_player.rpc_id(int(recipient), int(pid), w.players[pid], w.snap_gen)
	# Nur angebrochene und abgebaute Knoten senden
	var amounts := {}
	for nid in w.nodes.keys():
		var amount := float(w.nodes[nid].get("amount", 0.0))
		if amount < float(w.nodes[nid].get("max_amount", amount)):
			amounts[nid] = int(amount)
	for nid in w.removed_nodes.keys():
		amounts[nid] = 0
	var chunk := {}
	for nid in amounts.keys():
		chunk[nid] = amounts[nid]
		if chunk.size() >= 60:
			for recipient in w.world_clients:
				w._sync_nodes.rpc_id(int(recipient), chunk)
			chunk = {}
	if not chunk.is_empty():
		for recipient in w.world_clients:
			w._sync_nodes.rpc_id(int(recipient), chunk)
	var herd := {}
	for animal_id in w.animal_ids.keys():
		if w.nodes.has(animal_id) and w.nodes[animal_id].has("animal"):
			herd[animal_id] = w.nodes[animal_id]["pos"]
			if herd.size() >= 40:
				for recipient in w.world_clients:
					w._sync_animals.rpc_id(int(recipient), herd, [])
				herd = {}
	if not herd.is_empty():
		for recipient in w.world_clients:
			w._sync_animals.rpc_id(int(recipient), herd, [])
	var dead_ids: Array = w.nodes.keys().filter(func(i): return w.nodes[i].has("dead"))
	for first in range(0, dead_ids.size(), 120):
		for recipient in w.world_clients:
			w._sync_animals.rpc_id(int(recipient), {}, dead_ids.slice(first, first + 120))
