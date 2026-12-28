extends Node
# Prueft die Teamverwaltung: Regeln in teams.gd, Lobby-Eintraege, Weltstart, Spielstaende mit und ohne Teams.

const Teams := preload("res://scripts/game/teams.gd")
const SaveGame := preload("res://scripts/game/save_game.gd")

var main: Node
var world: Node
var bad := 0


func _ready() -> void:
	if get_tree().root.has_meta("teams"):
		queue_free()
		return
	get_tree().root.set_meta("teams", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _rules() -> void:
	# 1 und 2 ohne Team, 3 bis 5 in Team 2 (Mensch 3, Computer 4 und 5), 6 in Team 7
	var players := {
		1: {"team": 0}, 2: {}, 3: {"team": 2}, 4: {"team": 2, "ai": true}, 5: {"team": 2.0, "ai": true}, 6: {"team": 7},
	}
	_check("normalize: gueltig", Teams.normalize(8) == 8 and Teams.normalize(1) == 1)
	_check("normalize: ungueltig wird kein Team", Teams.normalize(9) == 0 and Teams.normalize(-1) == 0 and Teams.normalize("2") == 0 and Teams.normalize(null) == 0)
	_check("ohne Team untereinander Gegner", Teams.are_enemies(players, 1, 2) and not Teams.are_allies(players, 1, 2))
	_check("gleiches Team verbuendet (Mensch und Computer)", Teams.are_allies(players, 3, 4) and Teams.are_allies(players, 4, 5))
	_check("verschiedene Teams Gegner", Teams.are_enemies(players, 3, 6))
	_check("ohne Team gegen Team Gegner", Teams.are_enemies(players, 1, 3))
	_check("mit sich selbst verbuendet, nie Gegner", Teams.are_allies(players, 1, 1) and not Teams.are_enemies(players, 1, 1))
	_check("Herrenlos (-1) ist weder Freund noch Gegner", not Teams.are_enemies(players, 1, -1) and not Teams.are_allies(players, 1, -1))
	_check("Verbuendete von 3", Teams.allies_of(players, 3) == [4, 5], str(Teams.allies_of(players, 3)))
	_check("Gegner von 4", Teams.enemies_of(players, 4) == [1, 2, 6], str(Teams.enemies_of(players, 4)))
	_check("Mitglieder Team 2", Teams.members(players, 2) == [3, 4, 5], str(Teams.members(players, 2)))
	_check("Parteien", Teams.sides(players) == [[1], [2], [3, 4, 5], [6]], str(Teams.sides(players)))
	_check("Auswahlliste: kein Team und 8 Teams", Teams.options().size() == 9)


func _lobby() -> void:
	var peer: Dictionary = Net._make_peer(5, "Gast", "germany", 2, 3)
	_check("Lobby-Eintrag mit Team", int(peer.get("team", -1)) == 3)
	_check("Lobby-Eintrag ungueltiges Team", int(Net._make_peer(6, "Gast", "germany", 2, 12)["team"]) == 0)
	_check("Lobby-Eintrag ohne Angabe", int(Net._make_peer(7, "Gast", "germany", 2)["team"]) == 0)
	_check("Einzelspiel: alle Lobby-Eintraege haben ein Team", Net.peers.values().all(func(p): return p.has("team")), str(Net.peers))


func _world_start() -> void:
	_check("Weltstart: jeder Spieler hat ein Team", world.players.values().all(func(p): return p.has("team")), str(world.players.keys()))
	var ids: Array = world.players.keys()
	_check("Weltstart ohne Teamwahl: alle Gegner", Teams.are_enemies(world.players, int(ids[0]), int(ids[1])))


func _saves() -> void:
	var me := int(world.local_id)
	var other := 0
	for pid in world.players.keys():
		if int(pid) != me:
			other = int(pid)
	world.players[me]["team"] = 4
	world.players[other]["team"] = 4
	var path: String = SaveGame.write(world, "Teamtest")
	_check("Spielstand geschrieben", path != "", path)
	var data := SaveGame.read(path)
	SaveGame.remove(path)
	_check("Teams im Spielstand", int(data["players"][me].get("team", -1)) == 4 and int(data["players"][other].get("team", -1)) == 4)
	SaveGame.remap(data, {me: me}, {me: {"name": "Test"}})
	_check("Teams nach dem Verteilen der Plaetze", int(data["players"][me]["team"]) == 4 and int(data["players"][other]["team"]) == 4)

	# Alter Spielstand: weder bei den Spielern noch in der Lobby ein Team
	var old := SaveGame.collect(world)
	for pid in old["players"]:
		old["players"][pid].erase("team")
	for pid in old["config"]["peers"]:
		old["config"]["peers"][pid].erase("team")
	SaveGame.remap(old, {me: me}, {me: {"name": "Test"}})
	SaveGame.apply(world, old)
	_check("Alter Spielstand laedt, alle ohne Team", world.players.values().all(func(p): return int(p.get("team", -1)) == 0))
	_check("Alter Spielstand: Gegner bleiben Gegner", Teams.are_enemies(world.players, me, other))

	# Zwischenform: Team nur in der Lobby gespeichert
	var mixed := SaveGame.collect(world)
	for pid in mixed["players"]:
		mixed["players"][pid].erase("team")
	for pid in mixed["config"]["peers"]:
		mixed["config"]["peers"][pid]["team"] = 6
	SaveGame.apply(world, mixed)
	_check("Team aus der Lobby uebernommen", Teams.are_allies(world.players, me, other))


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	_rules()
	_lobby()
	_world_start()
	_saves()
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()
