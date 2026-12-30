extends RefCounted
# Zustandsvergleich Gastgeber/Gast (nur fuer Tests, Umgebungsvariable EE_SYNC=1).
#
# Der Gastgeber schreibt fuer jede Momentaufnahme (Generation) eine Pruefsumme ueber die spielentscheidenden
# Werte aller Objekte, der Gast dieselbe Pruefsumme ueber seinen Stand, sobald er diese Generation vollstaendig
# erhalten hat. Beide Seiten beziehen sich damit auf denselben Simulationsstand; Interpolation der Grafik
# spielt keine Rolle, weil nur die Spieldaten verglichen werden. In festen Abstaenden schreiben beide zusaetzlich
# alle Einzelwerte, damit tests/sync_vergleich.py Abweichungen bis auf die Einheit genau benennen kann.
# Zeilen: "SYNC <H|G> gen=<n> n=<Objekte> d=<Pruefsumme>", "SYNCPL <H|G> gen=<n> p=<Spielerpruefsumme>"
#         "SYNCE <H|G> gen=<n> <id> <Werte...>"   (Einzelwerte)

const DETAIL_EVERY := 50
const DETAIL_SPAN := 3


static func enabled() -> bool:
	return OS.has_environment("EE_SYNC")


static func entity_line(id: int, entity: Dictionary, guest: bool) -> String:
	var pos: Vector3 = entity.get("pos", Vector3.ZERO)
	var cargo := int(entity.get("cargo_count", 0)) if guest else int(entity.get("cargo", []).size())
	return "%d %d %s %d,%d,%d %d/%d %d %s %d %d %s" % [
		id, int(entity.get("owner", -1)), String(entity.get("type", "")),
		roundi(pos.x * 10.0), roundi(pos.y * 10.0), roundi(pos.z * 10.0),
		int(entity.get("hp", 0)), int(entity.get("max_hp", 0)),
		roundi(float(entity.get("build_progress", 1.0)) * 100.0),
		String(entity.get("state", "idle")), cargo,
		roundi(float(entity.get("yaw", 0.0)) * 100.0),
		String(entity.get("air_state", "")),
	]


static func player_line(pid: int, data: Dictionary) -> String:
	var parts := [str(pid), str(int(data.get("team", 0))), str(int(data.get("epoch", 1)))]
	for key in ["food", "wood", "stone", "gold", "iron", "planks", "coal", "metal", "weapons", "bricks", "oil", "fuel", "bread", "concrete", "electronics"]:
		parts.append(str(int(data.get(key, 0))))
	parts.append(str(int(data.get("pop", 0))))
	parts.append("out" if bool(data.get("out", false)) else "in")
	parts.append(str(data.get("techs", []).size()))
	parts.append(str(data.get("research", {}).size()))
	return " ".join(parts)


static func log_generation(side: String, gen: int, entities: Dictionary, guest: bool) -> void:
	var ids: Array = entities.keys()
	ids.sort()
	var lines := PackedStringArray()
	for id in ids:
		lines.append(entity_line(int(id), entities[id], guest))
	print("SYNC %s gen=%d n=%d d=%08x" % [side, gen, ids.size(), hash("\n".join(lines)) & 0xffffffff])
	if gen % DETAIL_EVERY < DETAIL_SPAN:
		for line in lines:
			print("SYNCE %s gen=%d %s" % [side, gen, line])


static func log_players(side: String, gen: int, players: Dictionary) -> void:
	var pids: Array = players.keys()
	pids.sort()
	var lines := PackedStringArray()
	for pid in pids:
		lines.append(player_line(int(pid), players[pid]))
	print("SYNCPL %s gen=%d p=%08x" % [side, gen, hash("\n".join(lines)) & 0xffffffff])
	if gen % DETAIL_EVERY < DETAIL_SPAN:
		for line in lines:
			print("SYNCP %s gen=%d %s" % [side, gen, line])
