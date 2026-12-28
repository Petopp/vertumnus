extends Node
# LAN: Gastgeber speichert und laedt waehrend der Partie; beide vergleichen den Stand.

const SaveGame := preload("res://scripts/game/save_game.gd")

var main: Node


func _ready() -> void:
	if get_tree().root.has_meta("lanload"):
		queue_free()
		return
	get_tree().root.set_meta("lanload", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	if Net.is_host:
		_host()
	else:
		_guest()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _line(who: String, label: String) -> void:
	var world: Node = main.world
	if world == null or not world.setup_done:
		print("T ", who, " ", label, " (Welt wird aufgebaut)")
		return
	var guest := 0
	for pid in world.players:
		if int(pid) != 1:
			guest = int(pid)
	var mine := 0
	var houses := 0
	for id in world.entities:
		var e: Dictionary = world.entities[id]
		if int(e["owner"]) == guest:
			mine += 1
			if e["type"] == "house":
				houses += 1
	print("T ", who, " ", label, " lokal=", world.local_id, " Gastnummer=", guest, " Objekte=", world.entities.size(),
		" Gast-Objekte=", mine, " Haeuser=", houses, " Holz=", world.players.get(guest, {}).get("wood", -1))


func _host() -> void:
	while main.world == null or not main.world.setup_done or main.world.players.size() < 2:
		await _wait(0.5)
	await _wait(10.0)
	var world: Node = main.world
	var guest := 0
	for pid in world.players:
		if int(pid) != 1:
			guest = int(pid)
	world.players[guest]["wood"] = 7777
	var spot: Vector3 = world._player_spawn(1) + Vector3(16, 0, 10)
	world._create_building("house", guest, spot, true)
	await _wait(3.0)
	_line("HOST", "vor dem Speichern")
	var path := SaveGame.write(world)
	# Nach dem Speichern verfaelschen: der Ladevorgang muss das zuruecknehmen
	world.players[guest]["wood"] = 1
	world._create_unit("citizen", guest, spot + Vector3(4, 0, 0))
	await _wait(1.0)
	_line("HOST", "verfaelscht")
	var problem: String = Net.load_game(path)
	print("T HOST Laden: '", problem, "'")
	await _wait(14.0)
	_line("HOST", "nach dem Laden")
	await _wait(10.0)
	_line("HOST", "10 s spaeter")
	SaveGame.remove(path)
	await _wait(14.0)
	print("T HOST Ende")
	QuitGuard.shutdown()


func _guest() -> void:
	for step in 10:
		await _wait(5.0)
		_line("GAST", "t=%d" % ((step + 1) * 5))
	QuitGuard.shutdown()
