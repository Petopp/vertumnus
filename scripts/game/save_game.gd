extends RefCounted

## Spielstaende: speichern, auflisten, lesen und in eine frisch aufgebaute Welt einsetzen.
## Die Karte entsteht beim Laden wieder aus dem Seed; danach werden Einheiten, Gebaeude,
## Rohstoffe, Spieler, Computergegner und der erkundete Nebel aus dem Spielstand uebernommen.
## Teams stehen in players[*]["team"] und config["peers"][*]["team"]; aeltere Spielstaende
## ohne diese Angaben laden weiter, alle Spieler sind dann ohne Team.

const Teams := preload("res://scripts/game/teams.gd")
const PlayerRemap := preload("res://scripts/game/player_remap.gd")

const DIR := "user://saves/"
const ENDING := ".vsave"
const READABLE := "save"  # auch die Endung aelterer Spielstaende
## 2: Spielzeit, Spielerkennung (uid), ausgeschiedene Spieler, Verbuendetenschaden; aeltere werden beim Lesen ergaenzt
const TEMP_ENDING := ".tmp"
const BACKUP_ENDING := ".bak"
# Nur fuer Tests: kontrollierter Abbruch an einer Stelle des Schreibens ("vor_ersetzen", "nach_sicherung", "beim_ersetzen")
static var _fail_at := ""
const VERSION := 2
const OLDEST := 1
const REQUIRED := ["config", "players", "entities", "nodes", "removed_nodes", "next_entity_id", "next_node_id", "ai_state", "local_id"]


static func collect(world: Node) -> Dictionary:
	var config: Dictionary = world.config.duplicate(true)
	return {
		"version": VERSION,
		"saved": Time.get_datetime_string_from_system(false, true),
		"config": config,
		"local_id": world.local_id,
		"players": world.players.duplicate(true),
		"entities": world.entities.duplicate(true),
		"pending_hits": world.pending_hits.duplicate(true),
		"nodes": world.nodes.duplicate(true),
		"removed_nodes": world.removed_nodes.duplicate(true),
		"deposits": world.geology_sys.deposits.duplicate(true),
		"next_entity_id": world.next_entity_id,
		"next_node_id": world.next_node_id,
		"ai_state": world.ai_state.duplicate(true),
		"explored": world.fog.explored.duplicate() if world.fog != null else PackedByteArray(),
		"camera": world.camera_rig.position,
		"camera_turn": world.camera_rig.rotation.y,
		"camera_zoom": world.camera_base_position,
		"groups": world.control_groups.duplicate(true),
		"seen": world.seen_buildings.duplicate(),
		"match_time": world.match_time,
	}


static func write(world: Node, title: String = "", over: String = "") -> String:
	"""Schreibt einen neuen Spielstand oder ueberschreibt 'over'; gibt den Pfad zurueck ("" bei Fehler)."""
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := over
	if path == "":
		var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
		path = DIR + stamp + ENDING
		var number := 2
		while FileAccess.file_exists(path):
			path = "%s%s_%d%s" % [DIR, stamp, number, ENDING]
			number += 1
	# Ablauf (Version 0.2): 1. neue Daten in <pfad>.tmp schreiben und pruefen. 2. vorhandenen Stand nach
	# <pfad>.bak umbenennen (nicht loeschen). 3. <pfad>.tmp nach <pfad> umbenennen und pruefen. 4. .bak loeschen.
	# Scheitert 3. oder 4., wird .bak sofort zurueckbenannt. Bricht das Programm dazwischen ab, stellt
	# recover() den letzten gueltigen Stand beim naechsten list()/read_checked() wieder her.
	var temp := path + TEMP_ENDING
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return ""
	var data := collect(world)
	data["name"] = title
	file.store_var(data)
	var written := file.get_error() == OK
	file.close()
	if not written or String(_read_raw(temp)["error"]) != "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return ""
	if _fail_at == "vor_ersetzen":
		return ""
	var backup := path + BACKUP_ENDING
	var had_old := FileAccess.file_exists(path)
	if had_old:
		if FileAccess.file_exists(backup):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(backup))
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(backup)) != OK:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
			return ""
	if _fail_at == "nach_sicherung":
		return ""
	var moved := _fail_at != "beim_ersetzen" and DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path)) == OK
	if not moved or String(_read_raw(path)["error"]) != "":
		if FileAccess.file_exists(path) and had_old:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if had_old:
			DirAccess.rename_absolute(ProjectSettings.globalize_path(backup), ProjectSettings.globalize_path(path))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return ""
	if had_old:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(backup))
	return path


static func recover(path: String) -> String:
	"""Raeumt Reste eines abgebrochenen Schreibvorgangs auf. Rueckgabe: was getan wurde (fuer Tests/Protokoll).
	- <pfad> fehlt, <pfad>.bak vorhanden: .bak wird wieder zu <pfad> (letzter gueltiger Stand).
	- beide vorhanden: ist <pfad> gueltig, wird .bak geloescht, sonst ersetzt .bak den defekten <pfad>.
	- uebrig gebliebene .tmp-Datei wird geloescht (sie war nie der gueltige Stand)."""
	var done := ""
	var backup := path + BACKUP_ENDING
	var temp := path + TEMP_ENDING
	if FileAccess.file_exists(backup):
		if not FileAccess.file_exists(path):
			DirAccess.rename_absolute(ProjectSettings.globalize_path(backup), ProjectSettings.globalize_path(path))
			done = "wiederhergestellt"
		elif String(_read_raw(path)["error"]) == "":
			DirAccess.remove_absolute(ProjectSettings.globalize_path(backup))
			done = "sicherung entfernt"
		elif String(_read_raw(backup)["error"]) == "":
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			DirAccess.rename_absolute(ProjectSettings.globalize_path(backup), ProjectSettings.globalize_path(path))
			done = "defekten stand ersetzt"
	if FileAccess.file_exists(temp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		done += (" + " if done != "" else "") + "zwischendatei entfernt"
	return done


static func recover_all() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for name in DirAccess.get_files_at(DIR):
		if name.ends_with(READABLE + BACKUP_ENDING):
			recover(DIR + name.trim_suffix(BACKUP_ENDING))
		elif name.ends_with(READABLE + TEMP_ENDING) and not FileAccess.file_exists(DIR + name.trim_suffix(TEMP_ENDING) + BACKUP_ENDING):
			recover(DIR + name.trim_suffix(TEMP_ENDING))


static func read(path: String) -> Dictionary:
	return read_checked(path)["data"]


static func read_checked(path: String) -> Dictionary:
	"""Wie _read_raw, stellt aber vorher einen durch Abbruch verwaisten Stand wieder her.
	"""
	if not path.ends_with(TEMP_ENDING) and not path.ends_with(BACKUP_ENDING):
		recover(path)
	return _read_raw(path)


static func _read_raw(path: String) -> Dictionary:
	"""Liest einen Spielstand; Rueckgabe {"data": ..., "error": verstaendliche Meldung oder ""}.
	Aeltere Fassungen werden im Speicher ergaenzt (die Datei selbst wird nicht ungefragt ueberschrieben)."""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"data": {}, "error": Loc.t("Der Spielstand wurde nicht gefunden.")}
	if file.get_length() < 8:
		return {"data": {}, "error": Loc.t("Der Spielstand ist leer oder beschädigt.")}
	var data: Variant = file.get_var()
	file.close()
	if not data is Dictionary:
		return {"data": {}, "error": Loc.t("Der Spielstand ist beschädigt.")}
	var version := int(data.get("version", 0))
	if version > VERSION:
		return {"data": {}, "error": Loc.t("Der Spielstand stammt aus einer neueren Spielversion.")}
	if version < OLDEST:
		return {"data": {}, "error": Loc.t("Der Spielstand ist zu alt oder beschädigt.")}
	for key in REQUIRED:
		if not data.has(key):
			return {"data": {}, "error": Loc.t("Der Spielstand ist unvollständig (%s fehlt).") % key}
	if not (data["config"] is Dictionary and data["players"] is Dictionary and data["entities"] is Dictionary):
		return {"data": {}, "error": Loc.t("Der Spielstand ist beschädigt.")}
	migrate(data)
	return {"data": data, "error": ""}


static func migrate(data: Dictionary) -> void:
	"""Fehlende Felder aelterer Spielstaende mit Werten fuellen, die das bisherige Verhalten erhalten."""
	var config: Dictionary = data["config"]
	if not config.has("peers") or not config["peers"] is Dictionary:
		config["peers"] = {}
	for raw in config["peers"]:
		var peer: Dictionary = config["peers"][raw]
		peer["uid"] = String(peer.get("uid", ""))
		if peer.has("civ"):
			peer["civ"] = GameData.current_civ(String(peer["civ"]))
	# Ohne Angabe: Verbuendete bekommen vollen Schaden (combat_rules.gd LEGACY_*), wie vor Version 2
	Teams.fill_missing(data["players"], config["peers"])
	for raw in data["players"]:
		var player: Dictionary = data["players"][raw]
		player["out"] = bool(player.get("out", false))
		if player.has("civ"):
			player["civ"] = GameData.current_civ(String(player["civ"]))
		for key in player:
			if key != "name":
				player[key] = _current_units(player[key])
	for key in ["entities", "pending_hits", "ai_state"]:
		data[key] = _current_units(data.get(key, [] if key == "pending_hits" else {}))
	_drop_unknown_units(data["entities"])
	_refresh_pop(data["entities"])
	data["match_time"] = float(data.get("match_time", 0.0))
	data["pending_hits"] = data.get("pending_hits", [])
	data["version"] = VERSION


static func _drop_unknown_units(entities: Dictionary) -> void:
	"""Einheiten, die es nicht mehr gibt (Helden bis 28.12.2026), aus Feld, Ladung und Warteschlangen nehmen."""
	for id in entities.keys():
		var entity: Dictionary = entities[id]
		if String(entity.get("kind", "")) == "unit" and not GameData.units.has(String(entity.get("type", ""))):
			entities.erase(id)
			continue
		if entity.has("cargo"):
			entity["cargo"] = entity["cargo"].filter(func(passenger): return GameData.units.has(String(passenger.get("type", ""))))
		if entity.has("queue"):
			var first := String(entity["queue"][0]) if not entity["queue"].is_empty() else ""
			entity["queue"] = entity["queue"].filter(func(entry): return String(entry) == "epoch" or String(entry).begins_with("tech:") or GameData.units.has(String(entry)))
			if not entity["queue"].is_empty() and String(entity["queue"][0]) != first:
				entity["queue_time"] = float(GameData.units.get(String(entity["queue"][0]), {}).get("build_time", 12.0))


static func _refresh_pop(entities: Dictionary) -> void:
	"""Bevoelkerungsbedarf nach heutigen Werten (vor dem 28.12.2026 zaehlte fast jede Einheit 1)."""
	for entity in entities.values():
		for unit in [entity] + entity.get("cargo", []):
			if String(unit.get("kind", "unit")) == "unit" and GameData.units.has(String(unit.get("type", ""))):
				unit["pop"] = int(GameData.units[String(unit["type"])].get("pop", 1))


static func _current_units(value: Variant) -> Variant:
	"""Fruehere Einheitenkennungen in Werten, Listen und Schluesseln durch die heutigen ersetzen."""
	if value is String:
		return GameData.current_unit(value)
	if value is Array:
		for index in value.size():
			value[index] = _current_units(value[index])
	elif value is Dictionary:
		for key in value.keys():
			value[key] = _current_units(value[key])
			var now: Variant = GameData.current_unit(key) if key is String else key
			if key is String and now != key:
				value[now] = value[key]
				value.erase(key)
	return value


static func list() -> Array:
	"""Alle Spielstaende, neueste zuerst."""
	var result: Array = []
	if not DirAccess.dir_exists_absolute(DIR):
		return result
	recover_all()
	for name in DirAccess.get_files_at(DIR):
		if not name.ends_with(READABLE):
			continue
		var checked := read_checked(DIR + name)
		var data: Dictionary = checked["data"]
		if data.is_empty():
			result.append({"path": DIR + name, "name": name, "error": String(checked["error"]),
				"saved": Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(DIR + name), true)})
			continue
		var config: Dictionary = data["config"]
		var local: Dictionary = data["players"].get(data["local_id"], {})
		result.append({
			"path": DIR + name,
			"name": String(data.get("name", "")),
			"saved": String(data["saved"]),
			"map": String(config.get("map", "continental")),
			"scale": float(config.get("scale", 1.0)),
			"epoch": int(local.get("epoch", 1)),
			"players": data["players"].size(),
		})
	result.sort_custom(func(a, b): return a["saved"] > b["saved"])
	return result


static func remove(path: String) -> void:
	DirAccess.remove_absolute(path)
	for extra in [BACKUP_ENDING, TEMP_ENDING]:
		if FileAccess.file_exists(path + extra):
			DirAccess.remove_absolute(path + extra)


static func human_slots(data: Dictionary) -> Array:
	"""Nummern der von Menschen gespielten Plaetze, Gastgeber zuerst."""
	var result: Array = []
	var peers: Dictionary = data["config"].get("peers", {})
	for id in peers:
		if not bool(peers[id].get("ai", false)):
			result.append(int(id))
	result.sort()
	return result


static func saved_players(data: Dictionary) -> Array:
	"""Fuer den Zuordnungsdialog: alle gespeicherten Spieler mit Name, Volk, Farbe, Team, Art und Zustand."""
	var result: Array = []
	var peers: Dictionary = data["config"].get("peers", {})
	var ids: Array = data["players"].keys().map(func(id): return int(id))
	ids.sort()
	for pid in ids:
		var player: Dictionary = data["players"].get(pid, {})
		var peer: Dictionary = peers.get(pid, {})
		result.append({
			"id": pid,
			"name": String(peer.get("name", player.get("name", ""))),
			"civ": String(player.get("civ", peer.get("civ", ""))),
			"color": int(peer.get("color", 0)),
			"team": Teams.normalize(player.get("team", peer.get("team", 0))),
			"ai": bool(peer.get("ai", player.get("ai", false))),
			"uid": String(peer.get("uid", "")),
			"out": bool(player.get("out", false)),
		})
	return result


static func auto_assign(data: Dictionary, present: Dictionary) -> Dictionary:
	"""Vorauswahl: welcher anwesende Mensch (present: Netzwerknummer -> {name, uid}) uebernimmt welchen gespeicherten
	Menschenplatz. Reihenfolge: 1. eindeutige Spielerkennung, 2. eindeutiger Name, 3. Rest nach Beitrittsreihenfolge
	(als "order" markiert, der Gastgeber soll das pruefen). Rueckgabe {"moved": alt -> neu, "how": alt -> Art}."""
	var saved := human_slots(data)
	var peers: Dictionary = data["config"].get("peers", {})
	var humans: Array = present.keys().map(func(id): return int(id))
	humans.sort()
	var moved := {}
	var how := {}
	var taken := {}
	# 1. Spielerkennung (nur wenn auf beiden Seiten eindeutig; mehrere Fenster auf einem Rechner teilen sie)
	for old in saved:
		var uid := String(peers[old].get("uid", ""))
		if uid == "" or saved.filter(func(o): return String(peers[o].get("uid", "")) == uid).size() != 1:
			continue
		var match: Array = humans.filter(func(h): return String(present[h].get("uid", "")) == uid and not taken.has(h))
		if match.size() == 1:
			moved[old] = int(match[0])
			taken[int(match[0])] = true
			how[old] = "uid"
	# 2. Name
	for old in saved:
		if moved.has(old):
			continue
		var name := String(peers[old].get("name", "")).strip_edges().to_lower()
		if name == "" or saved.filter(func(o): return String(peers[o].get("name", "")).strip_edges().to_lower() == name).size() != 1:
			continue
		var match: Array = humans.filter(func(h): return String(present[h].get("name", "")).strip_edges().to_lower() == name and not taken.has(h))
		if match.size() == 1:
			moved[old] = int(match[0])
			taken[int(match[0])] = true
			how[old] = "name"
	# 3. Rest der Reihe nach
	var rest: Array = humans.filter(func(h): return not taken.has(h))
	for old in saved:
		if moved.has(old) or rest.is_empty():
			continue
		moved[old] = int(rest.pop_front())
		how[old] = "order"
	return {"moved": moved, "how": how}


static func check_assignment(data: Dictionary, moved: Dictionary, present: Dictionary) -> String:
	"""Fehler in einer Zuordnung (leer = in Ordnung): jeder Mensch genau einmal, nur gespeicherte Plaetze."""
	var seen := {}
	for old in moved:
		if not data["players"].has(int(old)):
			return Loc.t("Unbekannter Spielerplatz im Spielstand.")
		var who := int(moved[old])
		if not present.has(who):
			return Loc.t("Ein zugeordneter Spieler ist nicht mehr verbunden.")
		if seen.has(who):
			return Loc.t("%s ist mehreren Völkern zugeordnet.") % String(present[who].get("name", "?"))
		seen[who] = true
	for who in present:
		if not seen.has(int(who)):
			return Loc.t("%s hat noch kein Volk.") % String(present[who].get("name", "?"))
	return ""


static func remap(data: Dictionary, moved: Dictionary, present: Dictionary) -> Dictionary:
	"""Setzt die Zuordnung um: zugeordnete Plaetze spielen die anwesenden Menschen, alle uebrigen der Computer
	(er uebernimmt den gespeicherten Stand, keine neue Basis). Alle Spielernummern im Spielstand werden zentral
	umgeschrieben (player_remap.gd). Nummern, die mit einer neuen kollidieren, bekommen eine freie Nummer."""
	var full := {}
	var targets := {}
	for old in moved:
		full[int(old)] = int(moved[old])
		targets[int(moved[old])] = true
	var used := {}
	for raw in data["players"]:
		used[int(raw)] = true
	for who in present:
		used[int(who)] = true
	var spare := 2
	for raw in data["players"]:
		var old := int(raw)
		if full.has(old) or not targets.has(old):
			continue
		while used.has(spare) or targets.has(spare):
			spare += 1
		full[old] = spare
		used[spare] = true
	var peers: Dictionary = data["config"]["peers"]
	for raw in data["players"]:
		var old := int(raw)
		var player: Dictionary = data["players"][raw]
		var peer: Dictionary = peers.get(old, peers.get(raw, {}))
		if peer.is_empty():
			peer = {"id": old, "name": String(player.get("name", "")), "civ": String(player.get("civ", "")), "color": 0, "team": player.get("team", 0)}
			peers[old] = peer
		if moved.has(old):
			var who := int(moved[old])
			peer["ai"] = false
			peer.erase("ai_takeover")
			peer["name"] = String(present.get(who, {}).get("name", peer.get("name", "")))
			peer["uid"] = String(present.get(who, {}).get("uid", peer.get("uid", "")))
			player["name"] = peer["name"]
			player["ai"] = false
			data["ai_state"].erase(old)
			data["ai_state"].erase(raw)
		elif not bool(peer.get("ai", false)):
			# Nicht besetzter Menschenplatz: der Computer spielt mit dem gespeicherten Stand weiter
			peer["ai"] = true
			peer["ai_takeover"] = true
			peer["difficulty"] = String(peer.get("difficulty", "normal"))
			player["ai"] = true
	for raw in data["players"]:
		var old := int(raw)
		if bool(data["players"][raw].get("ai", false)) and not data["ai_state"].has(old) and not data["ai_state"].has(raw):
			data["ai_state"][old] = {"economy": 2.0, "build": 8.0, "military": 6.0, "attack": 300.0, "wave": 1}
	PlayerRemap.apply(data, full)
	return data["config"]["peers"]


static func apply(world: Node, data: Dictionary) -> void:
	"""Ersetzt den frisch erzeugten Anfangszustand durch den gespeicherten (nur beim Gastgeber)."""
	world.selected.clear()
	world.pending_hits = data.get("pending_hits", []).duplicate(true)
	for hit in world.pending_hits:
		if hit.has("origin"):
			hit["redraw"] = true
	for id in world.entities.keys():
		var entity: Dictionary = world.entities[id]
		if String(entity.get("kind", "")) == "building":
			world._remove_building_quietly(id)
		else:
			if world.entity_visuals.has(id):
				(world.entity_visuals[id]["root"] as Node3D).queue_free()
				world.entity_visuals.erase(id)
			world.entities.erase(id)

	var saved: Dictionary = data["entities"]
	var ids: Array = saved.keys()
	ids.sort()
	# Erst alle Gebaeude (sie ebnen den Boden und schieben Einheiten beiseite), dann die Einheiten
	for kind in ["building", "unit"]:
		for id in ids:
			var info: Dictionary = saved[id]
			if String(info.get("kind", "")) != kind:
				continue
			world.next_entity_id = int(id)
			var made := 0
			if kind == "building":
				made = world._create_building(String(info["type"]), int(info["owner"]), info["pos"],
					float(info.get("build_progress", 1.0)) >= 1.0, float(info.get("yaw", 0.0)), float(info.get("stretch", 1.0)))
			else:
				made = world._create_unit(String(info["type"]), int(info["owner"]), info["pos"])
			if made != int(id) or not world.entities.has(made):
				continue
			var entity: Dictionary = world.entities[made]
			entity.merge(info.duplicate(true), true)
			if world.entity_visuals.has(made):
				var visual: Dictionary = world.entity_visuals[made]
				(visual["root"] as Node3D).position = entity["pos"]
				if kind == "building" and visual.get("visual") != null:
					(visual["visual"] as Node).call("set_progress", float(entity.get("build_progress", 1.0)))

	# Rohstoffe: alles Erzeugte (auch neue Aecker) weg, dann genau die gespeicherten
	for id in world.node_visuals:
		var root: Variant = world.node_visuals[id]["root"]
		if is_instance_valid(root):
			root.queue_free()
	world.node_visuals.clear()
	world.node_grid.clear()
	world.animal_ids.clear()
	world.fish_ids.clear()
	world.nodes = (data["nodes"] as Dictionary).duplicate(true)
	world.removed_nodes = (data["removed_nodes"] as Dictionary).duplicate(true)
	# Aeltere Staende kennen keine Bodenschaetze: dort gelten die frisch verteilten
	if data.has("deposits"):
		world.geology_sys.deposits = (data["deposits"] as Array).duplicate(true)
	for id in world.nodes:
		if String(world.nodes[id].get("kind", "")) == "fish":
			world.fish_ids[id] = true
		world._create_node_visual(int(id), world.nodes[id])

	world.players = (data["players"] as Dictionary).duplicate(true)
	Teams.fill_missing(world.players, data.get("config", {}).get("peers", {}))
	world.economy_sys.adopt_old_techs()
	for pid in world.players.keys():
		world.economy_sys._recalc_player(int(pid))
	world.ai_state = (data["ai_state"] as Dictionary).duplicate(true)
	world.next_entity_id = int(data["next_entity_id"])
	world.next_node_id = int(data["next_node_id"])
	world.control_groups = (data.get("groups", {}) as Dictionary).duplicate(true)
	world.seen_buildings = (data.get("seen", {}) as Dictionary).duplicate()
	world.save_path = String(data.get("path", ""))
	world.save_name = String(data.get("name", ""))
	world.match_time = float(data.get("match_time", 0.0))

	var explored: PackedByteArray = data.get("explored", PackedByteArray())
	if world.fog != null and explored.size() == world.fog.explored.size():
		world.fog.explored = explored.duplicate()
		for index in explored.size():
			if explored[index] == 1:
				world.fog.shades[index] = world.fog.ALPHA_EXPLORED
		world.fog.dirty = true
		world.fog.update_visibility(world.local_id, world.entities, Callable(world, "_vision_of"))
		world.fog.refresh()
	world._update_prop_visibility()
	world.camera_rig.position = data.get("camera", world.camera_rig.position)
	world.camera_rig.rotation.y = float(data.get("camera_turn", 0.0))
	world.camera_base_position = data.get("camera_zoom", world.camera_base_position)
	AudioManager.play_epoch_music(int(world.players.get(world.local_id, {}).get("epoch", 1)))
