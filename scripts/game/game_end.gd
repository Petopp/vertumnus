extends RefCounted

## Spielende mit Mannschaftswertung. Nur der Gastgeber wertet aus und schickt das Ergebnis an alle.
##
## Zustaende:
##   Spieler aktiv          players[pid]["out"] fehlt/false
##   Spieler ausgeschieden  players[pid]["out"] = true (keine Buerger und keine Gebaeude ausser Mauern/Aeckern mehr);
##                          er darf zuschauen (sieht weiter, was sein Team sieht) oder das Spiel verlassen
##   Team aktiv             mindestens ein Mitglied aktiv
##   Team ausgeschieden     kein Mitglied mehr aktiv
##   Spiel beendet          hoechstens noch ein aktives Team (bzw. Spieler ohne Team) uebrig
## Spieler ohne Team bilden je eine eigene Partei (teams.gd sides()). Ein Verbindungsverlust allein scheidet nicht aus.
## Gewinnt eine Partei, gewinnen alle ihre Mitglieder, auch bereits ausgeschiedene.
## Sind alle verbliebenen Parteien gleichzeitig vernichtet, endet das Spiel unentschieden.

const Teams := preload("res://scripts/game/teams.gd")


static func evaluate(players: Dictionary, alive: Array) -> Dictionary:
	"""alive: Spieler, die noch Buerger oder Gebaeude haben (world._alive_players()).
	Rueckgabe: sides (Anzahl Parteien insgesamt), newly_out (jetzt ausgeschieden), team_alive (pid -> Team lebt noch),
	state ("running", "won", "draw") und winners (Spieler der Siegerpartei)."""
	var sides: Array = Teams.sides(players)
	var newly_out: Array = []
	for raw in players.keys():
		var pid := int(raw)
		if not bool(players[raw].get("out", false)) and not alive.has(pid):
			newly_out.append(pid)
	newly_out.sort()
	var living: Array = []
	var team_alive := {}
	for side in sides:
		var any := false
		for pid in side:
			if alive.has(int(pid)):
				any = true
		for pid in side:
			team_alive[int(pid)] = any
		if any:
			living.append(side)
	var result := {"sides": sides.size(), "newly_out": newly_out, "team_alive": team_alive, "state": "running", "winners": []}
	if sides.size() < 2:
		# Sandkasten ohne Gegner: endet nie von selbst
		return result
	if living.is_empty():
		result["state"] = "draw"
	elif living.size() == 1:
		result["state"] = "won"
		result["winners"] = (living[0] as Array).duplicate()
	return result


static func summary(world: Node, verdict: Dictionary) -> Dictionary:
	"""Gemeinsame Ergebnisanzeige: Sieger, Verlierer, Ausgeschiedene, Dauer, Epochen, Einheiten und Gebaeude."""
	var counts := {}
	for entity in world.entities.values():
		var owner := int(entity.get("owner", -1))
		if not world.players.has(owner):
			continue
		if not counts.has(owner):
			counts[owner] = {"units": 0, "buildings": 0}
		counts[owner]["buildings" if String(entity.get("kind", "")) == "building" else "units"] += 1
		# Insassen von Transportern zaehlen mit
		counts[owner]["units"] += (entity.get("cargo", []) as Array).size()
	var rows: Array = []
	var ids: Array = world.players.keys()
	ids.sort()
	for raw in ids:
		var pid := int(raw)
		var player: Dictionary = world.players[raw]
		rows.append({
			"id": pid,
			"name": String(player.get("name", "")),
			"team": Teams.team_of(world.players, pid),
			"epoch": int(player.get("epoch", 1)),
			"out": bool(player.get("out", false)),
			"units": int(counts.get(pid, {}).get("units", 0)),
			"buildings": int(counts.get(pid, {}).get("buildings", 0)),
			"winner": (verdict.get("winners", []) as Array).has(pid),
		})
	return {"state": String(verdict["state"]), "winners": verdict.get("winners", []), "time": float(world.match_time), "rows": rows}


static func clock(seconds: float) -> String:
	var total := int(seconds)
	return "%d:%02d:%02d" % [total / 3600, (total / 60) % 60, total % 60] if total >= 3600 else "%d:%02d" % [total / 60, total % 60]
