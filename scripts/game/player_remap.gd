extends RefCounted

## Zentrale Neuzuordnung der Spielernummern in einem Spielstand (z. B. LAN-Partie: Mitspieler bekommen beim
## erneuten Verbinden neue Netzwerknummern).
##
## Spielernummern (Netzwerk-/Spieler-IDs) stehen an genau diesen Stellen und werden alle umgeschrieben:
##   config.peers (Schluessel und "id"), config.starts (Reihenfolge nach Spielernummer),
##   players (Schluessel), ai_state (Schluessel und "foe"), local_id,
##   jede Einheit/jedes Gebaeude ("owner"), auch verschachtelt: Passagiere in "cargo" von Transportschiffen
##   und Transporthubschraubern (sie stehen waehrend der Fahrt nicht in entities),
##   abgefeuerte Geschosse (pending_hits[*].source.owner, samt deren Fracht).
## Einheiten-IDs (target_id, home, attacker, ship, ...) sind interne Nummern und bleiben unveraendert.
## Die Umschreibung geschieht in einem Durchgang aus den alten Werten, damit vertauschte Nummern
## (A -> B und B -> A) nicht doppelt umgeschrieben werden.

## Felder in Einheiten, die eine Spielernummer enthalten
const OWNER_FIELDS := ["owner"]
## Felder in Einheiten, die weitere Einheiten (mit eigenem Besitzer) enthalten
const NESTED_FIELDS := ["cargo"]


static func apply(data: Dictionary, moved: Dictionary) -> void:
	"""moved: alte Spielernummer -> neue. Nicht genannte Nummern bleiben."""
	if moved.is_empty():
		return
	var config: Dictionary = data["config"]
	var old_order: Array = (config.get("peers", {}) as Dictionary).keys().map(func(id): return int(id))
	old_order.sort()
	var peers := {}
	for raw in config.get("peers", {}):
		var id := _to(moved, int(raw))
		var peer: Dictionary = config["peers"][raw]
		peer["id"] = id
		peers[id] = peer
	config["peers"] = peers
	# Startplaetze sind nach Spielernummer sortiert abgelegt: Reihenfolge an die neuen Nummern anpassen
	var starts: Array = config.get("starts", [])
	if starts.size() == old_order.size() and not starts.is_empty():
		var by_new := {}
		for index in old_order.size():
			by_new[_to(moved, int(old_order[index]))] = starts[index]
		var new_order: Array = by_new.keys()
		new_order.sort()
		config["starts"] = new_order.map(func(id): return by_new[id])
	data["players"] = _rekey(data.get("players", {}), moved)
	var ai := _rekey(data.get("ai_state", {}), moved)
	for id in ai:
		var state: Dictionary = ai[id]
		if state.has("foe"):
			state["foe"] = _to(moved, int(state["foe"]))
	data["ai_state"] = ai
	for entity in (data.get("entities", {}) as Dictionary).values():
		remap_entity(entity, moved)
	for hit in data.get("pending_hits", []):
		var source: Variant = hit.get("source")
		if source is Dictionary:
			remap_entity(source, moved)
	data["local_id"] = _to(moved, int(data.get("local_id", 1)))


static func remap_entity(entity: Dictionary, moved: Dictionary) -> void:
	"""Besitzer einer Einheit umschreiben, auch die ihrer Passagiere (beliebig tief verschachtelt)."""
	for field in OWNER_FIELDS:
		if entity.has(field):
			entity[field] = _to(moved, int(entity[field]))
	for field in NESTED_FIELDS:
		var inner: Variant = entity.get(field)
		if inner is Array:
			for item in inner:
				if item is Dictionary:
					remap_entity(item, moved)


static func owners(data: Dictionary) -> Dictionary:
	"""Alle Besitzer im Spielstand mit Anzahl (zum Pruefen, auch in der Fracht): id -> Anzahl."""
	var result := {}
	for entity in (data.get("entities", {}) as Dictionary).values():
		_count(entity, result)
	return result


static func _count(entity: Dictionary, result: Dictionary) -> void:
	var owner := int(entity.get("owner", -1))
	result[owner] = int(result.get(owner, 0)) + 1
	for item in entity.get("cargo", []):
		if item is Dictionary:
			_count(item, result)


static func _rekey(source: Dictionary, moved: Dictionary) -> Dictionary:
	var result := {}
	for raw in source:
		result[_to(moved, int(raw))] = source[raw]
	return result


static func _to(moved: Dictionary, id: int) -> int:
	return int(moved.get(id, id))
