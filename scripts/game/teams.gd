extends RefCounted

## Teams: wer gehoert zu wem? Nur statische Funktionen, damit Lobby, Netzwerk, Welt,
## Computergegner und Spielstaende dieselben Regeln benutzen.
##
## Jeder Spieler (Mensch oder Computer) hat ein Feld "team":
##   0      = kein Team (alle anderen sind Gegner)
##   1 .. 8 = Team; Spieler mit derselben Nummer sind verbuendet
## Das Feld steht in den Lobby-Eintraegen (Net.peers / config["peers"]) und in world.players.
## world.players wird vom Gastgeber laufend an alle Mitspieler gesendet (_sync_player),
## damit kennen alle dieselben Teams.

const NONE := 0
const MAX_TEAM := 8


static func normalize(value: Variant) -> int:
	"""Ungueltige oder fehlende Angaben werden zu 'kein Team'."""
	if not (value is int or value is float):
		return NONE
	var team := int(value)
	return team if team >= 1 and team <= MAX_TEAM else NONE


static func label(team: int) -> String:
	team = normalize(team)
	return Loc.t("Kein Team") if team == NONE else Loc.t("Team %d") % team


static func options() -> Array:
	"""Auswahlliste fuer Menues: Index = Teamnummer (0 = kein Team)."""
	var result: Array = []
	for team in range(MAX_TEAM + 1):
		result.append(label(team))
	return result


static func team_of(players: Dictionary, pid: int) -> int:
	return normalize(players.get(pid, {}).get("team", NONE))


static func are_allies(players: Dictionary, a: int, b: int) -> bool:
	"""Ein Spieler ist mit sich selbst verbuendet; sonst nur bei gleicher Teamnummer (nicht 0)."""
	if not players.has(a) or not players.has(b):
		return false
	if a == b:
		return true
	var team := team_of(players, a)
	return team != NONE and team == team_of(players, b)


static func are_enemies(players: Dictionary, a: int, b: int) -> bool:
	"""Zwei verschiedene Spieler, die nicht verbuendet sind. Herrenlose Dinge (Tiere, owner -1) zaehlen nicht."""
	if a == b or not players.has(a) or not players.has(b):
		return false
	return not are_allies(players, a, b)


static func allies_of(players: Dictionary, pid: int, include_self: bool = false) -> Array:
	var result: Array = []
	for other in players.keys():
		var id := int(other)
		if (id != pid or include_self) and are_allies(players, pid, id):
			result.append(id)
	result.sort()
	return result


static func enemies_of(players: Dictionary, pid: int) -> Array:
	var result: Array = []
	for other in players.keys():
		if are_enemies(players, pid, int(other)):
			result.append(int(other))
	result.sort()
	return result


static func members(players: Dictionary, team: int) -> Array:
	var result: Array = []
	team = normalize(team)
	if team == NONE:
		return result
	for pid in players.keys():
		if team_of(players, int(pid)) == team:
			result.append(int(pid))
	result.sort()
	return result


static func sides(players: Dictionary) -> Array:
	"""Alle Parteien der Partie: je Team eine Liste, Spieler ohne Team jeweils allein.
	Grundlage fuer spaetere Siegbedingungen (gewonnen hat, wessen Seite als letzte uebrig ist)."""
	var by_team := {}
	var result: Array = []
	var ids := players.keys()
	ids.sort()
	for raw in ids:
		var pid := int(raw)
		var team := team_of(players, pid)
		if team == NONE:
			result.append([pid])
		elif by_team.has(team):
			by_team[team].append(pid)
		else:
			by_team[team] = [pid]
			result.append(by_team[team])
	return result


static func fill_missing(players: Dictionary, peers: Dictionary) -> void:
	"""Aeltere Spielstaende ohne Teams: Wert aus der Lobby uebernehmen, sonst 'kein Team'."""
	for pid in players.keys():
		var entry: Dictionary = players[pid]
		var team: Variant = entry.get("team", peers.get(int(pid), peers.get(pid, {})).get("team", NONE))
		entry["team"] = normalize(team)


static func relation(players: Dictionary, a: int, b: int) -> String:
	"""Wie steht Spieler a zu Besitzer b? "self", "ally", "enemy" oder "neutral"
	(Tiere, Rohstoffe, Herrenloses mit owner -1 und unbekannte Besitzer).
	Nur Zugehoerigkeit: Steuern duerfen Spieler trotzdem nur ihre eigenen Einheiten."""
	if a == b and players.has(a):
		return "self"
	if not players.has(a) or not players.has(b):
		return "neutral"
	return "ally" if are_allies(players, a, b) else "enemy"


static func is_active(players: Dictionary, pid: int) -> bool:
	"""Spieler ist noch im Spiel (nicht ausgeschieden)."""
	return players.has(pid) and not bool(players[pid].get("out", false))
