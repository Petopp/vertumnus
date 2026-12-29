extends Node

const SaveGame := preload("res://scripts/game/save_game.gd")
const MapShape := preload("res://scripts/game/map_shape.gd")
const Teams := preload("res://scripts/game/teams.gd")
const AiPlayer := preload("res://scripts/game/ai_player.gd")
const StartLayout := preload("res://scripts/game/start_layout.gd")

signal lobby_changed
signal game_started(config: Dictionary)
signal session_ended
signal status(text: String)
# Nur die Pings haben sich geaendert (die Tabelle muss nicht neu aufgebaut werden)
signal pings_changed
# Start-Countdown: verbleibende Sekunden, -1 = abgebrochen bzw. keiner
signal countdown_changed(seconds: int)
# Waehrend der Partie (nur Gastgeber): Mitspieler weg / mit seiner Wiedereinstiegskennung zurueck
signal player_dropped(pid: int)
signal player_rejoined(pid: int)

const PORT := 27100
const MAX_PLAYERS := 8

var peers: Dictionary = {}
var is_host := false
var local_name := "Spieler"
var local_civ := "german"
var local_color := 0
# 0 = kein Team, 1 bis 8 = Team (siehe teams.gd)
var local_team := 0

# Spielerplaetze der Lobby (Gastgeber bestimmt, alle anderen bekommen Kopien).
# Jeder Platz: state ("open", "closed", "human", "ai"), id (Spielernummer im Spiel), name, civ, color,
# team, difficulty (nur Computer), ready (nur Mitspieler), ping (ms, -1 = unbekannt).
# Aus den belegten Plaetzen entsteht 'peers' (Spielernummer -> Eintrag) wie bisher fuer Welt und Spielstaende.
const DIFFICULTIES := ["easy", "normal", "hard"]
var slots: Array = []
# Gastgeber sperrt Volk, Farbe und Team der Mitspieler
var settings_locked := false
var in_game := false
var _ping_timer: Timer
# Mitspieler duerfen ihr Team nicht selbst wechseln
var teams_locked := false
# Volk oder Spielstil "random" wird erst beim Start ausgewuerfelt
const RANDOM := "random"
# Startvorrat als Vielfaches des normalen (350 Nahrung, 350 Holz, ...)
const START_RESOURCES := {"low": 0.5, "standard": 1.0, "high": 2.0, "very_high": 5.0}
# Hoechstbevoelkerung je Spieler (0 = keine Grenze, wie bisher)
const POP_LIMITS := [0, 100, 200, 400, 800]
const COUNTDOWN := 5.0
const CombatRules := preload("res://scripts/game/combat_rules.gd")
# Zuletzt benutzte Lobby (Plaetze, Spieloptionen, Name, Host-IP); Tests (EE_TEST) schreiben nichts hinein
const SETTINGS_PATH := "user://lobby_einstellungen.cfg"
# Hauptmenue 0.2: Tests duerfen eine eigene Einstellungsdatei benutzen (EE_LOBBYDATEI), die des Spielers bleibt unberuehrt
var settings_path := ("user://" + OS.get_environment("EE_LOBBYDATEI")) if OS.has_environment("EE_LOBBYDATEI") else SETTINGS_PATH
# Abschnitt fuer Einzelspiel-Einstellungen (Schnellspiel, Partie einrichten). Eine LAN-Lobby schreibt nur in "lobby",
# damit das Eroeffnen oder Beitreten die eigene Einzelspiel-Aufstellung nicht ueberschreibt.
const SINGLE_SECTION := "einzel"
var start_resources := "standard"
var pop_limit := 0
# Teammitglieder starten nebeneinander / Reihenfolge der Startplaetze auswuerfeln
var team_starts := true
var random_starts := false
var countdown := -1.0
# Verbuendetenschaden (siehe combat_rules.gd) und Verhalten bei Verbindungsverlust (siehe takeover.gd)
var friendly_fire := CombatRules.DEFAULT_FRIENDLY
var nuke_friendly := CombatRules.DEFAULT_NUKE
const DROP_RULES := ["ai_now", "ai_60", "host", "pause"]
var drop_rule := "ai_60"
var saved_ip := "127.0.0.1"
# Kennung dieses Spielers (zufaellig, einmal je Rechner gemerkt) fuer die Zuordnung beim Laden von LAN-Spielstaenden.
# Keine Berechtigung: wer welches Volk uebernimmt, bestaetigt der Gastgeber im Zuordnungsdialog.
var player_uid := ""
const UID_PATH := "user://spielerkennung.cfg"
# Wiedereinstieg in eine laufende Partie. Der Gastgeber vergibt je Mitspieler und Partie eine geheime Zufallskennung
# (Crypto, 16 Byte) und schickt sie nur diesem Mitspieler. Nur wer sie vorzeigt, bekommt sein altes Volk zurueck;
# der Name allein berechtigt zu nichts.
const REJOIN_PATH := "user://wiedereinstieg.cfg"
var rejoin_tokens := {}        # Gastgeber: Spielernummer -> Kennung
var aliases := {}              # Gastgeber: neue Netzwerknummer -> alte Spielernummer (nach Wiedereinstieg)
var dropped := {}              # Gastgeber: Spielernummern, deren Verbindung abgebrochen ist
var game_config := {}          # Gastgeber: Konfiguration der laufenden Partie (fuer Wiedereinsteiger)
var rejoin := {}               # Mitspieler: {"ip", "token", "pid"} der letzten Partie
var rejoin_pid := 0            # Mitspieler nach dem Wiedereinstieg: eigene (alte) Spielernummer
var last_ip := ""
# Internetpartie ueber den Vermittler (relay_client.gd). Fuer den Wiedereinstieg steht in last_ip "internet:CODE" statt einer Adresse.
const RelayClient := preload("res://scripts/net/relay_client.gd")
const INTERNET := "internet:"
const DEFAULT_RELAY := "vertumnus.petop.eu"
# Bei jeder Aenderung am Netzwerkverhalten oder an den Spielregeln erhoehen: nur gleiche Fassungen spielen im Internet zusammen
const GAME_VERSION := "0.5"
# Nur Internetpartien: spart rund zwei Drittel der Daten (28.12.2026 gemessen: 513 -> 183 kB/s je Gast bei 600 Objekten).
# zlib spart etwas mehr, kostet den Gastgeber aber deutlich Bildrate. Beide Seiten brauchen dasselbe Verfahren.
const COMPRESSION := ENetConnection.COMPRESS_RANGE_CODER
var relay: Node
var relay_address := DEFAULT_RELAY
var saved_code := ""
# Diese Sitzung laeuft ueber den Vermittler (Gastgeber und Gast, auch solange noch keine Verbindung steht)
var internet := false
var relay_up := false
# Meldung fuer die naechste Lobby (z. B. Gastgeber ausgefallen, waehrend das Spielfenster offen war)
var pending_notice := ""
var _settings_loaded := false


func _load_uid() -> void:
	if OS.has_environment("EE_TEST"):
		# Tests laufen in mehreren Fenstern auf einem Rechner: eigene Kennung je Fenster
		player_uid = Crypto.new().generate_random_bytes(8).hex_encode()
		return
	var file := ConfigFile.new()
	if file.load(UID_PATH) == OK:
		player_uid = String(file.get_value("spieler", "kennung", ""))
	if player_uid.length() < 16:
		player_uid = Crypto.new().generate_random_bytes(8).hex_encode()
		file.set_value("spieler", "kennung", player_uid)
		file.save(UID_PATH)


func _ready() -> void:
	_load_uid()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	relay = RelayClient.new()
	relay.name = "Vermittler"
	add_child(relay)
	relay.room_opened.connect(_on_room_opened)
	relay.ticket_received.connect(_on_ticket)
	relay.failed.connect(_on_relay_failed)
	relay.link_changed.connect(_on_relay_link)
	_ping_timer = Timer.new()
	_ping_timer.wait_time = 1.0
	_ping_timer.timeout.connect(_measure_pings)
	add_child(_ping_timer)
	_ping_timer.start()


func has_session() -> bool:
	return multiplayer.multiplayer_peer != null


func in_lan() -> bool:
	# Beim Programmstart steckt ein Platzhalter-Peer in multiplayer; nur ENet zaehlt als LAN
	return multiplayer.multiplayer_peer is ENetMultiplayerPeer


func leave_session() -> void:
	_reset()
	_settings_loaded = false
	session_ended.emit()


var map_type := "continental"
# Kantenlaenge der Karte als Vielfaches von 440
var map_scale := 1.0
# Erste und letzte Epoche der Partie
var start_epoch := 1
var end_epoch := 15
# Rohstoffvorkommen versiegen nie
var infinite_resources := false
# Aus der Kartenvorschau: fester Seed (0 = zufaellig) und von Hand gesetzte Startplaetze
var map_seed := 0
var custom_starts: Array = []
# Von Hand gesetzte Startplaetze gelten nur fuer die Aufstellung, fuer die sie gesetzt wurden (start_key()).
# Aendert sich danach etwas (Spieler, Teams, Karte, Groesse, Teamstart), zeigt die Lobby einen Hinweis:
# der Gastgeber behaelt sie (keep_custom_starts) oder laesst neu verteilen (drop_custom_starts).
var custom_key := ""
# Wird beim naechsten Weltaufbau eingesetzt (nur beim Gastgeber bzw. im Einzelspiel)
var pending_load: Dictionary = {}


func host_game(pname: String, civ: String, color: int, team: int = 0, only_local := false) -> int:
	"""LAN-Spiel eroeffnen. only_local: nur fuer diesen Rechner erreichbar (Internetpartie hinter dem Weiterleiter). Die im Menue eingerichteten Plaetze (Computer, geschlossene Plaetze) bleiben."""
	var keep := slots.duplicate(true)
	_reset()
	local_name = pname
	local_civ = civ
	local_color = color
	local_team = Teams.normalize(team)
	var peer := ENetMultiplayerPeer.new()
	if only_local:
		peer.set_bind_ip("127.0.0.1")
	var err := peer.create_server(0 if only_local else PORT, MAX_PLAYERS)
	if err != OK:
		setup_local_slots()
		return err
	multiplayer.multiplayer_peer = peer
	is_host = true
	slots = keep if keep.size() == MAX_PLAYERS else []
	if slots.is_empty():
		setup_local_slots(false)
	slots[0] = _human_slot(1, pname, civ, color, local_team)
	_publish()
	status.emit(tf("lobby_hosting", [PORT]))
	return OK


# ---------------------------------------------------------------- Internet (Vermittler)

func game_version() -> String:
	"""Kennung der Spielfassung: Versionsnummer und Pruefsumme der Spielwerte."""
	var sums := ""
	for file in ["units", "buildings", "techs", "civilizations", "epochs"]:
		sums += FileAccess.get_md5("res://data/%s.json" % file)
	return "%s-%s" % [GAME_VERSION, sums.md5_text().left(12)]


static func clean_code(text: String) -> String:
	"""Eingetippter Code ohne Leerzeichen und Striche, in Grossbuchstaben."""
	var result := ""
	for letter in text.to_upper():
		if (letter >= "A" and letter <= "Z") or (letter >= "0" and letter <= "9"):
			result += letter
	return result


static func show_code(code: String) -> String:
	return code.left(3) + "-" + code.substr(3) if code.length() == 6 else code


func host_internet(pname: String, civ: String, color: int, team: int = 0) -> int:
	"""Wie host_game, dazu ein Raum beim Vermittler. Der Code kommt kurz danach (relay.code)."""
	if RelayClient.split_address(relay_address).is_empty():
		return ERR_INVALID_PARAMETER
	var err := host_game(pname, civ, color, team, true)
	if err != OK:
		return err
	internet = true
	var enet := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).host
	enet.compress(COMPRESSION)
	var certificate := RelayClient.secure_host(enet)
	if certificate == "":
		# Lieber keine Partie als eine unverschluesselte
		_reset()
		setup_local_slots()
		return ERR_CANT_CREATE
	relay.open_room(relay_address, game_version(), enet.get_local_port(), certificate)
	lobby_changed.emit()
	status.emit(Loc.t("Der Vermittler wird nach einem Code gefragt …"))
	return OK


func join_internet(code: String, pname: String, civ: String, color: int, team: int = 0) -> int:
	"""Partie mit Code beitreten: erst den Vermittler fragen, dann verbinden (_on_ticket)."""
	if RelayClient.split_address(relay_address).is_empty():
		return ERR_INVALID_PARAMETER
	_reset()
	pending_notice = ""
	local_name = pname
	local_civ = civ
	local_color = color
	local_team = Teams.normalize(team)
	internet = true
	last_ip = INTERNET + clean_code(code)
	relay.join_room(relay_address, game_version(), clean_code(code))
	status.emit(Loc.t("Der Vermittler sucht die Partie …"))
	return OK


func cancel_internet() -> void:
	"""Beitritt abbrechen, solange der Vermittler noch sucht."""
	if internet and not in_lan():
		relay.close()
		internet = false


func _on_ticket(port: int, certificate: X509Certificate) -> void:
	"""Verschluesselt ueber den Weiterleiter auf diesem Rechner (relay_tunnel.gd) zum Gastgeber."""
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client("127.0.0.1", port) != OK or not RelayClient.secure_guest(peer.host, certificate):
		_on_relay_failed("unreachable")
		return
	peer.host.compress(COMPRESSION)
	multiplayer.multiplayer_peer = peer
	is_host = false
	slots = []
	_rebuild_peers()
	lobby_changed.emit()
	status.emit(t("lobby_connecting"))


func _on_room_opened(code: String) -> void:
	lobby_changed.emit()
	status.emit(Loc.t("Die Partie ist im Internet erreichbar. Gib deinen Mitspielern den Code %s.") % show_code(code))


func _on_relay_link(up: bool) -> void:
	relay_up = up
	lobby_changed.emit()
	if not up and not in_game:
		status.emit(Loc.t("Die Verbindung zum Vermittler ist unterbrochen und wird neu aufgebaut. Neue Mitspieler können gerade nicht beitreten."))


func _on_relay_failed(reason: String) -> void:
	var text := relay_problem(reason)
	_reset()
	pending_notice = text
	status.emit(text)
	session_ended.emit()


func relay_problem(reason: String) -> String:
	match reason:
		"unknown":
			return Loc.t("Diesen Code gibt es nicht (mehr). Bitte prüfe die Eingabe oder frage den Gastgeber nach dem aktuellen Code.")
		"version":
			return Loc.t("Der Gastgeber hat eine andere Spielversion. Bitte spielt beide mit derselben Fassung.")
		"away":
			return Loc.t("Der Gastgeber ist gerade nicht mit dem Vermittler verbunden. Bitte versuche es gleich noch einmal.")
		"full":
			return Loc.t("In dieser Partie ist kein Platz mehr frei.")
		"busy":
			return Loc.t("Der Vermittler ist ausgelastet. Bitte versuche es später noch einmal.")
		"limit":
			return Loc.t("Zu viele Versuche von diesem Internetanschluss. Bitte warte zehn Minuten.")
		"insecure":
			return Loc.t("Mit dem Vermittler %s kam keine sichere Verbindung zustande. Bitte prüfe die Adresse und die Uhrzeit dieses Rechners.") % relay_address
		"protocol":
			return Loc.t("Der Vermittler passt nicht zu dieser Spielversion.")
	return Loc.t("Der Vermittler %s ist nicht erreichbar. Besteht eine Internetverbindung?") % relay_address


func set_relay_address(text: String) -> bool:
	"""Eigenen Vermittler eintragen; leer = der voreingestellte. Falsch bei ungueltiger Adresse."""
	var wanted := text.strip_edges()
	if wanted == "":
		wanted = DEFAULT_RELAY
	if RelayClient.split_address(wanted).is_empty():
		return false
	relay_address = wanted
	store_settings()
	return true


func join_game(address: String, pname: String, civ: String, color: int, team: int = 0, port: int = PORT) -> int:
	_reset()
	pending_notice = ""
	local_name = pname
	local_civ = civ
	local_color = color
	local_team = Teams.normalize(team)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	is_host = false
	last_ip = address
	slots = []
	_rebuild_peers()
	lobby_changed.emit()
	status.emit(t("lobby_connecting"))
	return OK


func start_game() -> void:
	"""LAN-Partie starten (nur Gastgeber, wenn alle bereit sind): erst 5 Sekunden Countdown fuer alle."""
	if not is_host or start_problem() != "" or countdown >= 0.0:
		return
	countdown = COUNTDOWN
	_announce_countdown(ceili(countdown), "")


func cancel_countdown(reason: String = "") -> void:
	"""Countdown abbrechen (Gastgeber-Knopf, geaenderte Einstellung, Verbindungsverlust)."""
	if countdown < 0.0 or not is_host:
		return
	countdown = -1.0
	_announce_countdown(-1, reason if reason != "" else Loc.t("Start abgebrochen."))


func _announce_countdown(seconds: int, reason: String) -> void:
	countdown_changed.emit(seconds)
	if reason != "":
		status.emit(reason)
	if in_lan() and is_host:
		_sync_countdown.rpc(seconds, reason)


func _process(delta: float) -> void:
	if countdown < 0.0 or not is_host:
		return
	var before := ceili(countdown)
	countdown -= delta
	if countdown <= 0.0:
		countdown = -1.0
		_launch()
	elif ceili(countdown) != before:
		_announce_countdown(ceili(countdown), "")


func _launch() -> void:
	"""Nach dem Countdown: Konfiguration bauen und an alle schicken."""
	var problem := start_problem()
	if problem != "":
		_announce_countdown(-1, problem)
		return
	_rebuild_peers()
	var config := {
		"peers": _resolve_random(peers),
		"infinite": infinite_resources,
		"port": PORT,
		"ai_difficulty": "normal",
	}
	config.merge(_game_options())
	config.merge(_map_setup(config["peers"]))
	_start_game.rpc(config)
	_apply_start(config)


func start_local() -> void:
	"""Einzelspiel mit den Plaetzen aus der Tabelle (offene und geschlossene Plaetze bleiben leer)."""
	# in_game: schneller Doppelklick auf Schnellspiel/Starten darf keine zweite Welt bauen
	if in_lan() or in_game or start_problem() != "":
		return
	store_settings()
	_rebuild_peers()
	is_host = true
	var config := {
		"peers": _resolve_random(peers),
		"infinite": infinite_resources,
		"local": true,
		"ai_difficulty": "normal",
	}
	config.merge(_game_options())
	config.merge(_map_setup(config["peers"]))
	_apply_start(config)


func _resolve_random(source: Dictionary) -> Dictionary:
	"""Kopie der Spielerliste mit ausgewuerfeltem Volk bzw. Spielstil, wo "Zufaellig" gewaehlt ist."""
	var result: Dictionary = source.duplicate(true)
	var civs: Array = GameData.civs.keys()
	var styles: Array = AiPlayer.STYLES.keys()
	for id in result.keys():
		var entry: Dictionary = result[id]
		if not GameData.civs.has(String(entry.get("civ", ""))):
			entry["civ"] = String(civs[randi() % civs.size()])
		if bool(entry.get("ai", false)) and not AiPlayer.STYLES.has(String(entry.get("style", ""))):
			entry["style"] = String(styles[randi() % styles.size()])
	return result


func _game_options() -> Dictionary:
	"""Spieloptionen, die die Welt liest (Startvorrat, Bevoelkerungsgrenze)."""
	return {"start_resources": float(START_RESOURCES.get(start_resources, 1.0)), "pop_limit": pop_limit,
		"friendly_fire": friendly_fire, "nuke_friendly": nuke_friendly, "drop_rule": drop_rule}


func start_problem() -> String:
	"""Warum noch nicht gestartet werden kann ("" = alles bereit). Verstaendlich fuer die Lobby formuliert."""
	var players := {}
	var waiting: Array = []
	for slot in slots:
		if String(slot["state"]) in ["human", "ai"]:
			players[int(slot["id"])] = {"team": Teams.normalize(slot.get("team", 0))}
		if String(slot["state"]) == "human" and int(slot["id"]) != 1 and not bool(slot.get("ready", false)):
			waiting.append(String(slot["name"]))
	if players.size() < 2:
		return Loc.t("Es braucht mindestens zwei Spieler.")
	if Teams.sides(players).size() < 2:
		return Loc.t("Alle Spieler sind im selben Team. Es braucht mindestens zwei gegnerische Parteien.")
	if end_epoch < start_epoch:
		return Loc.t("Die End-Epoche liegt vor der Start-Epoche.")
	if not waiting.is_empty():
		return Loc.t("Noch nicht bereit: %s") % ", ".join(waiting)
	return ""


func start_skirmish(pname: String, civ: String, color: int, ai_count: int, difficulty: String,
		team: int = 0, ai_teams: Array = []) -> void:
	"""ai_teams: Teamnummer je Computergegner in der Reihenfolge KI 1, KI 2, ... (fehlend = kein Team)."""
	_reset()
	local_name = pname
	local_civ = civ
	local_color = color
	local_team = Teams.normalize(team)
	is_host = true
	peers.clear()
	peers[1] = _make_peer(1, pname, civ, color, local_team)
	var count := clampi(ai_count, 1, MAX_PLAYERS - 1)
	for i in range(count):
		var id := 2 + i
		peers[id] = {
			"id": id,
			"name": Loc.t("KI %d") % (i + 1),
			# Jeder Computergegner spielt ein zufaelliges Volk
			"civ": String(GameData.civs.keys().pick_random()),
			"color": (color + i + 1) % 8,
			"ready": true,
			"ai": true,
			"team": Teams.normalize(ai_teams[i] if i < ai_teams.size() else Teams.NONE),
			"difficulty": difficulty,
		}
	var config := {
		"peers": peers.duplicate(true),
		"infinite": infinite_resources,
		"local": true,
		"ai_difficulty": difficulty,
	}
	config.merge(_game_options())
	config.merge(_map_setup(peers))
	_apply_start(config)


func _map_setup(players: Dictionary) -> Dictionary:
	"""Karte fuer die neue Partie: Seed, Art, Groesse und Startplaetze (aus der Vorschau von Hand gesetzt,
	sonst nach Teams verteilt, siehe start_layout.gd)."""
	var seed_value := map_seed if map_seed != 0 else randi() % 1000000 + 1
	var starts := custom_starts.duplicate()
	if custom_state() != "ok" or StartLayout.nearest_gap(starts) < StartLayout.MIN_SPACE * map_scale * 0.6:
		# Veraltet oder zu eng: automatisch nach den aktuellen Regeln verteilen
		starts = []
	if starts.size() != players.size():
		starts = StartLayout.arrange(map_type, 440.0 * map_scale, players, MapShape.turn_of(seed_value),
			team_starts, random_starts, seed_value)
	map_seed = 0
	custom_starts = []
	custom_key = ""
	return {"seed": seed_value, "map": map_type, "scale": map_scale, "shape": 3, "starts": starts,
		"start_epoch": start_epoch, "end_epoch": maxi(start_epoch, end_epoch)}


func load_present() -> Dictionary:
	"""Die jetzt anwesenden Menschen fuer die Zuordnung beim Laden: Netzwerknummer -> {name, uid}."""
	if not in_lan():
		return {1: {"name": local_name, "uid": player_uid}}
	var result := {}
	for id in peers:
		if not bool(peers[id].get("ai", false)):
			result[int(id)] = {"name": String(peers[id].get("name", "")), "uid": String(peers[id].get("uid", ""))}
	return result


func load_game(path: String, moved: Variant = null) -> String:
	"""Laedt einen Spielstand. moved: alte Spielernummer -> anwesender Mensch (aus dem Zuordnungsdialog);
	ohne Angabe gilt die automatische Vorauswahl (save_game.gd auto_assign). Rueckgabe: Fehlermeldung oder leer."""
	var read := SaveGame.read_checked(path)
	if String(read["error"]) != "":
		return String(read["error"])
	var data: Dictionary = read["data"]
	var lan := in_lan()
	if lan and not is_host:
		return Loc.t("Nur der Gastgeber kann einen Spielstand laden.")
	var present := load_present()
	if not lan:
		# Einzelspiel: man selbst uebernimmt den gespeicherten Platz des Speichernden
		present = {1: {"name": String(data["players"].get(data["local_id"], {}).get("name", local_name)), "uid": player_uid}}
	if present.size() > SaveGame.human_slots(data).size() and moved == null:
		return Loc.t("In diesem Spielstand gibt es nur %d Plätze für Menschen.") % SaveGame.human_slots(data).size()
	var assignment: Dictionary = moved if moved is Dictionary else SaveGame.auto_assign(data, present)["moved"]
	if not lan and assignment.is_empty():
		assignment = {int(data["local_id"]): 1}
	var problem := SaveGame.check_assignment(data, assignment, present)
	if problem != "":
		return problem
	if not lan:
		_reset()
		is_host = true
	SaveGame.remap(data, assignment, present)
	data["path"] = path
	var config: Dictionary = data["config"].duplicate(true)
	config["local"] = not lan
	map_type = String(config.get("map", "continental"))
	map_scale = float(config.get("scale", 1.0))
	infinite_resources = bool(config.get("infinite", false))
	pending_load = data
	if lan:
		_start_game.rpc(config)
	_apply_start(config)
	return ""


func _issue_rejoin_tokens(config: Dictionary) -> void:
	"""Gastgeber, Partiebeginn: jede menschliche Mitspielerin bekommt ihre eigene geheime Kennung."""
	game_config = config.duplicate(true)
	# Wer schon einmal wieder eingestiegen ist, hat eine neue Netznummer, behaelt aber seine Spielernummer.
	# Diese Zuordnung muss einen neuen Partiestart (z. B. Laden eines Spielstands) ueberleben, sonst werden
	# seine Befehle keinem Spieler mehr zugeordnet und seine neue Kennung ginge an eine tote Verbindung.
	var connected := multiplayer.get_peers() if in_lan() else PackedInt32Array()
	var current := {}
	for sender in aliases:
		if connected.has(int(sender)):
			current[int(aliases[sender])] = int(sender)
	rejoin_tokens.clear()
	aliases.clear()
	dropped.clear()
	if not in_lan():
		return
	var crypto := Crypto.new()
	for raw in config.get("peers", {}):
		var pid := int(raw)
		if pid == 1 or bool(config["peers"][raw].get("ai", false)):
			continue
		var link := int(current.get(pid, pid))
		if link != pid:
			aliases[link] = pid
		rejoin_tokens[pid] = crypto.generate_random_bytes(16).hex_encode()
		if connected.has(link):
			_rejoin_token.rpc_id(link, rejoin_tokens[pid], pid)


@rpc("authority", "call_remote", "reliable")
func _rejoin_token(token: String, pid: int) -> void:
	rejoin = {"ip": last_ip, "token": token, "pid": pid}
	_store_rejoin()


func _store_rejoin() -> void:
	if OS.has_environment("EE_TEST"):
		return
	var file := ConfigFile.new()
	file.set_value("partie", "ip", String(rejoin.get("ip", "")))
	file.set_value("partie", "kennung", String(rejoin.get("token", "")))
	file.set_value("partie", "spieler", int(rejoin.get("pid", 0)))
	file.save(REJOIN_PATH)


func _load_rejoin() -> void:
	if not rejoin.is_empty() or OS.has_environment("EE_TEST"):
		return
	var file := ConfigFile.new()
	if file.load(REJOIN_PATH) == OK:
		rejoin = {"ip": String(file.get_value("partie", "ip", "")), "token": String(file.get_value("partie", "kennung", "")),
			"pid": int(file.get_value("partie", "spieler", 0))}


@rpc("any_peer", "call_remote", "reliable")
func _request_rejoin(token: String, pname: String, civ: String, color: int, team: int, uid: String) -> void:
	"""Gastgeber: Wiedereinstieg pruefen. Nur eine gueltige Kennung eines gerade getrennten Spielers zaehlt."""
	if not is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	if not in_game:
		# Keine laufende Partie: ganz normal beitreten
		_join_slot(sender, pname, civ, color, team, uid)
		return
	var pid := 0
	for raw in rejoin_tokens:
		if token.length() == 32 and String(rejoin_tokens[raw]) == token:
			pid = int(raw)
	if pid == 0 or not dropped.has(pid):
		_refuse(sender, Loc.t("Die Partie läuft bereits. Wiedereinstieg nicht möglich (unbekannte oder schon benutzte Kennung)."))
		return
	dropped.erase(pid)
	aliases[sender] = pid
	peers[pid] = game_config.get("peers", {}).get(pid, {}).duplicate(true)
	_be_patient(sender)
	# Neue Kennung fuer den naechsten Abbruch; die alte ist damit verbraucht
	rejoin_tokens[pid] = Crypto.new().generate_random_bytes(16).hex_encode()
	_rejoin_accepted.rpc_id(sender, game_config, pid, rejoin_tokens[pid])
	player_rejoined.emit(pid)


@rpc("authority", "call_remote", "reliable")
func _rejoin_accepted(config: Dictionary, pid: int, token: String) -> void:
	rejoin = {"ip": last_ip, "token": token, "pid": pid}
	_store_rejoin()
	rejoin_pid = pid
	var resumed := config.duplicate(true)
	resumed["rejoin"] = true
	status.emit(Loc.t("Wiedereinstieg in die laufende Partie ..."))
	_apply_start(resumed)


func _refuse(id: int, reason: String) -> void:
	_rejected.rpc_id(id, reason)
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	get_tree().create_timer(0.3).timeout.connect(func():
		if enet != null and enet.get_peer(id) != null:
			enet.get_peer(id).peer_disconnect_later())


func _reset() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	if relay != null:
		relay.close()
	internet = false
	relay_up = false
	peers.clear()
	slots = []
	settings_locked = false
	teams_locked = false
	countdown = -1.0
	in_game = false
	is_host = false
	pending_load = {}
	rejoin_tokens.clear()
	aliases.clear()
	dropped.clear()
	game_config = {}
	rejoin_pid = 0
	# Hauptmenue 0.2: nach einer Sitzung (auch nach Abbruch durch den Gastgeber) wieder die eigenen Einzelspiel-
	# Einstellungen benutzen, nicht die zuletzt vom Gastgeber uebernommenen
	_settings_loaded = false


func _make_peer(id: int, pname: String, civ: String, color: int, team: int = 0) -> Dictionary:
	return {
		"id": id,
		"name": pname,
		"civ": civ,
		"color": color,
		"ready": false,
		"team": Teams.normalize(team),
	}


func set_local_team(team: int) -> void:
	"""Eigenes Team wechseln (wie request_slot auf dem eigenen Platz)."""
	local_team = Teams.normalize(team)
	var index := my_slot()
	if index >= 0:
		request_slot(index, "team", local_team)


# ---------------------------------------------------------------- Spielerplaetze

func _empty_slot(state: String = "open") -> Dictionary:
	return {"state": state, "id": 0, "name": "", "civ": "", "color": -1, "team": Teams.NONE,
		"difficulty": "normal", "style": RANDOM, "ready": false, "ping": -1, "uid": ""}


func _human_slot(id: int, pname: String, civ: String, color: int, team: int) -> Dictionary:
	var slot := _empty_slot("human")
	slot["id"] = id
	slot["name"] = pname
	slot["civ"] = civ if GameData.civs.has(civ) or civ == RANDOM else String(GameData.civs.keys()[0])
	slot["color"] = clampi(color, 0, MAX_PLAYERS - 1)
	slot["team"] = Teams.normalize(team)
	return slot


func setup_local_slots(with_computer: bool = true) -> void:
	"""Tabelle fuers Hauptmenue: zuletzt benutzte Aufstellung, sonst Platz 1 man selbst, Platz 2 ein Computer."""
	slots = []
	var stored := _stored_slots() if with_computer else []
	if stored.size() == MAX_PLAYERS:
		slots = stored
		var me: Dictionary = slots[0]
		slots[0] = _human_slot(1, local_name, String(me.get("civ", local_civ)), int(me.get("color", local_color)), int(me.get("team", local_team)))
		slots[0]["uid"] = player_uid
	else:
		for i in MAX_PLAYERS:
			slots.append(_empty_slot())
		slots[0] = _human_slot(1, local_name, local_civ, local_color, local_team)
		slots[0]["uid"] = player_uid
		if with_computer:
			_fill_computer(1)
	_rebuild_peers()
	lobby_changed.emit()


# ---------------------------------------------------------------- Einstellungen merken

func _may_store() -> bool:
	return _settings_file_allowed() and is_authority()


func _settings_file_allowed() -> bool:
	"""Tests (EE_TEST) lesen und schreiben die Einstellungen des Spielers nicht; nur eine eigene Testdatei ist erlaubt."""
	return not OS.has_environment("EE_TEST") or OS.has_environment("EE_LOBBYDATEI")


func _stored_section(file: ConfigFile) -> String:
	"""Einzelspiel-Abschnitt; fehlt er (Einstellungen aus 0.2 und frueher), gilt die zuletzt benutzte Lobby."""
	return SINGLE_SECTION if file.has_section(SINGLE_SECTION) else "lobby"


func restore_settings() -> void:
	"""Beim Oeffnen der Lobby: Spieloptionen, Name und Host-IP der letzten Lobby wieder einsetzen (einmal je Programmstart
	bzw. nach dem Verlassen einer Lobby)."""
	if _settings_loaded or not _settings_file_allowed():
		return
	_settings_loaded = true
	var file := ConfigFile.new()
	if file.load(settings_path) != OK:
		return
	var section := _stored_section(file)
	_set_options(file.get_value(section, "options", {}))
	local_name = String(file.get_value("player", "name", local_name))
	saved_ip = String(file.get_value("player", "ip", saved_ip))
	saved_code = String(file.get_value("player", "code", saved_code))
	relay_address = String(file.get_value("player", "relay", relay_address))
	settings_locked = bool(file.get_value(section, "locked", false))


func prepare_single() -> void:
	"""Einzelspiel-Einstellungen und Aufstellung fuer Startseite, Schnellspiel und Partie einrichten bereitstellen."""
	in_game = false
	restore_settings()
	if local_name in ["", "Spieler"]:
		local_name = default_name()
	if slots.size() != MAX_PLAYERS:
		setup_local_slots()


func prepare_lan() -> void:
	"""Vor dem Eroeffnen: Plaetze und Regeln der zuletzt eroeffneten LAN-Lobby, sonst die des Einzelspiels."""
	if in_lan() or not _settings_file_allowed():
		return
	var file := ConfigFile.new()
	if file.load(settings_path) != OK or not file.has_section("lobby"):
		return
	_set_options(file.get_value("lobby", "options", {}))
	settings_locked = bool(file.get_value("lobby", "locked", false))
	var stored := _stored_slots("lobby")
	if stored.size() == MAX_PLAYERS:
		slots = stored
		slots[0]["uid"] = player_uid


func default_name() -> String:
	for key in ["USERNAME", "USER"]:
		if OS.get_environment(key) != "":
			return OS.get_environment(key)
	return Loc.t("lobby_default_name")


func _stored_slots(section: String = "") -> Array:
	if not _settings_file_allowed():
		return []
	var file := ConfigFile.new()
	if file.load(settings_path) != OK:
		return []
	var single := section == ""
	if single:
		section = _stored_section(file)
	var stored: Variant = file.get_value(section, "slots", [])
	if not stored is Array or (stored as Array).size() != MAX_PLAYERS:
		return []
	var result: Array = []
	for raw in stored:
		var slot := _empty_slot()
		if raw is Dictionary:
			for key in slot.keys():
				if (raw as Dictionary).has(key):
					slot[key] = raw[key]
		# Mitspieler kommen beim naechsten Mal neu dazu: ihre Plaetze sind wieder offen
		if String(slot["state"]) == "human" and int(slot["id"]) != 1:
			slot = _empty_slot()
		if not String(slot["state"]) in ["open", "closed", "human", "ai"]:
			slot = _empty_slot()
		if not String(slot["difficulty"]) in DIFFICULTIES:
			slot["difficulty"] = "normal"
		slot["civ"] = GameData.current_civ(String(slot["civ"]))
		slot["ready"] = String(slot["state"]) == "ai"
		slot["ping"] = -1
		result.append(slot)
	if String(result[0]["state"]) != "human":
		return []
	# Aeltere Datei, zuletzt nur fuer eine LAN-Lobby ohne Computer benutzt: keine Einzelspiel-Aufstellung
	if single and section == "lobby" and not result.any(func(s): return String(s["state"]) == "ai"):
		return []
	return result


func store_settings(ip: String = "") -> void:
	if not _may_store() or slots.size() != MAX_PLAYERS:
		return
	if ip != "":
		saved_ip = ip
	var file := ConfigFile.new()
	file.load(settings_path)
	var keep: Array = []
	for slot in slots:
		keep.append(slot.duplicate(true) if not (String(slot["state"]) == "human" and int(slot["id"]) != 1) else _empty_slot())
	# Im Menue: Einzelspiel-Aufstellung; als Gastgeber im LAN: die Lobby (Einzelspiel bleibt, wie es war)
	var section := "lobby" if in_lan() else SINGLE_SECTION
	file.set_value(section, "slots", keep)
	file.set_value(section, "options", _options())
	file.set_value(section, "locked", settings_locked)
	file.set_value("player", "name", local_name)
	file.set_value("player", "ip", saved_ip)
	file.set_value("player", "code", saved_code)
	# Nur ein eigener Vermittler wird gemerkt, damit eine neue Voreinstellung spaeter wirkt
	if relay_address == DEFAULT_RELAY:
		if file.has_section_key("player", "relay"):
			file.erase_section_key("player", "relay")
	else:
		file.set_value("player", "relay", relay_address)
	file.save(settings_path)


# ---------------------------------------------------------------- Spieloptionen (Gastgeber bestimmt)

func _options() -> Dictionary:
	return {"map": map_type, "scale": map_scale, "start_epoch": start_epoch, "end_epoch": end_epoch,
		"infinite": infinite_resources, "start_resources": start_resources, "pop_limit": pop_limit,
		"team_starts": team_starts, "random_starts": random_starts, "teams_locked": teams_locked,
		"friendly_fire": friendly_fire, "nuke_friendly": nuke_friendly, "drop_rule": drop_rule}


func _set_options(values: Variant) -> void:
	if not values is Dictionary:
		return
	var data: Dictionary = values
	if String(data.get("map", map_type)) in MapShape.TYPES:
		map_type = String(data.get("map", map_type))
	if float(data.get("scale", map_scale)) in [1.0, 1.5, 2.0]:
		map_scale = float(data.get("scale", map_scale))
	start_epoch = clampi(int(data.get("start_epoch", start_epoch)), 1, 15)
	end_epoch = clampi(int(data.get("end_epoch", end_epoch)), 1, 15)
	infinite_resources = bool(data.get("infinite", infinite_resources))
	if START_RESOURCES.has(String(data.get("start_resources", start_resources))):
		start_resources = String(data.get("start_resources", start_resources))
	if int(data.get("pop_limit", pop_limit)) in POP_LIMITS:
		pop_limit = int(data.get("pop_limit", pop_limit))
	team_starts = bool(data.get("team_starts", team_starts))
	random_starts = bool(data.get("random_starts", random_starts))
	teams_locked = bool(data.get("teams_locked", teams_locked))
	if String(data.get("friendly_fire", "")) in CombatRules.FRIENDLY_FIRE:
		friendly_fire = String(data["friendly_fire"])
	if String(data.get("nuke_friendly", "")) in CombatRules.NUKE_MODES:
		nuke_friendly = String(data["nuke_friendly"])
	if String(data.get("drop_rule", "")) in DROP_RULES:
		drop_rule = String(data["drop_rule"])


func set_option(key: String, value: Variant) -> void:
	"""Spieloption aendern (nur Gastgeber bzw. im Menue). Wird sofort an alle verteilt; ein laufender Countdown endet."""
	if not is_authority() or in_game:
		return
	var before := _options()
	if not before.has(key):
		return
	var wanted := before.duplicate()
	wanted[key] = value
	if key == "start_epoch" and int(value) > int(wanted["end_epoch"]):
		wanted["end_epoch"] = int(value)
	if key == "end_epoch" and int(value) < int(wanted["start_epoch"]):
		wanted["start_epoch"] = int(value)
	_set_options(wanted)
	if key in ["map", "scale"]:
		custom_starts = []
	if _options() != before:
		# Neue Spielregeln: alle Mitspieler muessen erneut bereit melden
		_unready_all()
		_publish()


func _unready_all() -> void:
	for slot in slots:
		if String(slot["state"]) == "human" and int(slot["id"]) != 1:
			slot["ready"] = false


func start_key() -> String:
	"""Alles, wovon eine Startaufstellung abhaengt."""
	var parts: Array = []
	var ids: Array = peers.keys().map(func(id): return int(id))
	ids.sort()
	for id in ids:
		parts.append("%d:%d" % [id, Teams.normalize(peers[id].get("team", 0))])
	return "%s|%s|%s|%s" % [map_type, str(map_scale), str(team_starts), ",".join(parts)]


func custom_state() -> String:
	"""'' = keine eigenen Startplaetze, 'ok' = passen zur Aufstellung, 'stale' = Aufstellung hat sich geaendert."""
	if custom_starts.is_empty():
		return ""
	return "ok" if custom_key == start_key() and custom_starts.size() == peers.size() else "stale"


func keep_custom_starts() -> void:
	if is_authority() and not custom_starts.is_empty() and custom_starts.size() == peers.size():
		custom_key = start_key()
		_publish()


func drop_custom_starts() -> void:
	if is_authority():
		custom_starts = []
		custom_key = ""
		_publish()


func share_options() -> void:
	"""Nach Aenderungen ausserhalb der Lobby (Kartenvorschau): Stand an alle verteilen."""
	if is_authority():
		_publish()


func randomize_teams(count: int) -> void:
	"""Alle Spieler zufaellig auf 'count' Teams verteilen: Menschen zuerst, dann Computer,
	jeweils ins kleinste Team (Groessen unterscheiden sich hoechstens um 1)."""
	if not is_authority():
		return
	var humans: Array = []
	var computers: Array = []
	for i in slots.size():
		match String(slots[i]["state"]):
			"human":
				humans.append(i)
			"ai":
				computers.append(i)
	var total := humans.size() + computers.size()
	count = clampi(count, 2, mini(Teams.MAX_TEAM, maxi(2, total)))
	humans.shuffle()
	computers.shuffle()
	var sizes: Array = []
	sizes.resize(count)
	sizes.fill(0)
	for index in humans + computers:
		var smallest := INF
		for size in sizes:
			smallest = minf(smallest, float(size))
		var choices: Array = []
		for team in count:
			if float(sizes[team]) == smallest:
				choices.append(team)
		var pick: int = choices[randi() % choices.size()]
		sizes[pick] = int(sizes[pick]) + 1
		slots[index]["team"] = pick + 1
	_unready_all()
	_publish()


func kick_slot(index: int) -> void:
	"""Mitspieler aus der Lobby entfernen; der Platz wird wieder offen."""
	request_slot(index, "state", "open")


func update_local_player(pname: String) -> void:
	"""Name aus dem Menue in den eigenen Platz uebernehmen (nur vor dem Beitritt bzw. als Gastgeber)."""
	local_name = pname
	if not in_lan() or is_host:
		var index := my_slot()
		if index >= 0 and String(slots[index]["name"]) != pname:
			slots[index]["name"] = pname
			_publish()


func local_addresses() -> Array:
	"""Eigene IPv4-Adressen im Netzwerk (ohne 127.x und ohne automatische 169.254.x)."""
	var result: Array = []
	for address in IP.get_local_addresses():
		if address.contains(":") or address.begins_with("127.") or address.begins_with("169.254."):
			continue
		result.append(address)
	result.sort()
	return result


func address_text() -> String:
	"""Zeile fuer Lobby und Spiel: unter welcher Adresse andere beitreten koennen."""
	if internet:
		if relay.code == "":
			return Loc.t("Internet-Code wird angefordert …")
		var line := Loc.t("Internet-Code: %s") % show_code(relay.code)
		var ways: Array = relay.direct_ways()
		if ways[1] > 0:
			line += " " + Loc.t("(direkt verbunden: %d von %d)") % ways
		return line if relay_up else line + " " + Loc.t("(Vermittler gerade nicht verbunden)")
	var list := local_addresses()
	if list.is_empty():
		return Loc.t("Keine Netzwerkverbindung gefunden")
	return Loc.t("Deine IP-Adresse: %s (Port %d)") % [", ".join(list), PORT]


func my_id() -> int:
	return multiplayer.get_unique_id() if in_lan() else 1


func my_pid() -> int:
	"""Eigene Spielernummer in der Partie (nach einem Wiedereinstieg die alte)."""
	return rejoin_pid if rejoin_pid != 0 else my_id()


func pid_of(sender: int) -> int:
	"""Gastgeber: zu welchem Spieler gehoert ein Netzwerkabsender? (Wiedereinsteiger haben eine neue Netzwerknummer.)"""
	return int(aliases.get(sender, sender))


func peer_of(pid: int) -> int:
	for sender in aliases:
		if int(aliases[sender]) == pid:
			return int(sender)
	return pid


func my_slot() -> int:
	var me := my_id()
	for i in slots.size():
		if String(slots[i]["state"]) == "human" and int(slots[i]["id"]) == me:
			return i
	return -1


func is_authority() -> bool:
	return not in_lan() or is_host


func color_taken(color: int, except_index: int = -1) -> bool:
	for i in slots.size():
		if i != except_index and String(slots[i]["state"]) in ["human", "ai"] and int(slots[i]["color"]) == color:
			return true
	return false


func _free_color(prefer: int = 0) -> int:
	for k in MAX_PLAYERS:
		var color := (prefer + k) % MAX_PLAYERS
		if not color_taken(color):
			return color
	return prefer


func _fill_computer(index: int) -> void:
	var number := 1
	for slot in slots:
		if String(slot["state"]) == "ai":
			number += 1
	var slot := _empty_slot("ai")
	slot["id"] = _free_ai_id()
	slot["name"] = Loc.t("KI %d") % number
	slot["civ"] = String(GameData.civs.keys().pick_random())
	slot["color"] = _free_color(index)
	slot["ready"] = true
	slots[index] = slot


func _free_ai_id() -> int:
	"""Computer bekommen kleine Nummern ab 2 (wie im Einzelspiel), ohne mit Menschen zusammenzustossen."""
	var used := {}
	for slot in slots:
		used[int(slot["id"])] = true
	var id := 2
	while used.has(id):
		id += 1
	return id


func request_slot(index: int, field: String, value: Variant) -> void:
	"""Aenderung an einem Platz wuenschen. Der Gastgeber (oder im Menue man selbst) entscheidet sofort,
	Mitspieler fragen beim Gastgeber an; das Ergebnis kommt mit der naechsten Lobby-Verteilung."""
	if is_authority():
		if _apply_request(my_id(), index, field, value):
			_publish()
	else:
		_request_slot.rpc_id(1, index, field, value)


func set_settings_locked(value: bool) -> void:
	if not is_authority():
		return
	settings_locked = value
	_publish()


func set_teams_locked(value: bool) -> void:
	set_option("teams_locked", value)


func _apply_request(sender: int, index: int, field: String, value: Variant) -> bool:
	"""Prueft und uebernimmt eine Aenderung. Rueckgabe: ob sich etwas geaendert hat."""
	if index < 0 or index >= slots.size() or in_game:
		# Nach dem Spielstart aendert die Lobby nichts mehr
		return false
	var slot: Dictionary = slots[index]
	var host := sender == 1
	var own := String(slot["state"]) == "human" and int(slot["id"]) == sender
	var may_edit := host or (own and not settings_locked)
	match field:
		"state":
			var wanted := String(value)
			if not host or not wanted in ["open", "closed", "ai"] or String(slot["state"]) == wanted:
				return false
			if String(slot["state"]) == "human":
				if int(slot["id"]) == 1:
					return false
				_kick(int(slot["id"]))
			if wanted == "ai":
				_fill_computer(index)
			else:
				slots[index] = _empty_slot(wanted)
			# Andere Besetzung: alle muessen erneut bereit melden
			_unready_all()
			return true
		"civ":
			if not may_edit or not String(slot["state"]) in ["human", "ai"] or not (GameData.civs.has(String(value)) or String(value) == RANDOM):
				return false
			slot["civ"] = String(value)
		"color":
			var color := int(value)
			if not may_edit or color < 0 or color >= MAX_PLAYERS or color_taken(color, index):
				return false
			slot["color"] = color
		"team":
			if not (host or (own and not settings_locked and not teams_locked)) or not String(slot["state"]) in ["human", "ai"]:
				return false
			if Teams.normalize(value) != int(slot["team"]):
				# Neue Teamaufteilung betrifft alle
				_unready_all()
			slot["team"] = Teams.normalize(value)
		"style":
			if not host or String(slot["state"]) != "ai" or not (String(value) == RANDOM or AiPlayer.STYLES.has(String(value))):
				return false
			slot["style"] = String(value)
		"difficulty":
			if not host or String(slot["state"]) != "ai" or not String(value) in DIFFICULTIES:
				return false
			slot["difficulty"] = String(value)
		"ready":
			if not own or host:
				return false
			slot["ready"] = bool(value)
			return true
		_:
			return false
	# Wer etwas an einem Mitspieler aendert, nimmt dessen Bereitschaft zurueck
	if String(slot["state"]) == "human" and int(slot["id"]) != 1:
		slot["ready"] = false
	return true


func _rebuild_peers() -> void:
	"""'peers' (Spielernummer -> Eintrag) aus den belegten Plaetzen; Welt und Spielstaende lesen nur das."""
	peers = {}
	for i in slots.size():
		var slot: Dictionary = slots[i]
		if not String(slot["state"]) in ["human", "ai"]:
			continue
		var id := int(slot["id"])
		peers[id] = {
			"id": id,
			"name": String(slot["name"]),
			"civ": String(slot["civ"]),
			"color": int(slot["color"]),
			"ready": bool(slot["ready"]) or String(slot["state"]) == "ai",
			"team": Teams.normalize(slot["team"]),
			"slot": i,
			"uid": String(slot.get("uid", "")),
		}
		if String(slot["state"]) == "ai":
			peers[id]["ai"] = true
			peers[id]["difficulty"] = String(slot["difficulty"])
			peers[id]["style"] = String(slot.get("style", RANDOM))


func _publish() -> void:
	"""Plaetze und Optionen uebernehmen, merken und an alle Mitspieler senden. Jede Aenderung beendet einen Countdown."""
	_rebuild_peers()
	cancel_countdown(Loc.t("Start abgebrochen: Die Einstellungen haben sich geändert."))
	store_settings()
	lobby_changed.emit()
	if in_lan() and is_host:
		for id in peers.keys():
			if int(id) != 1 and not bool(peers[id].get("ai", false)):
				_sync_lobby.rpc_id(int(id), slots, settings_locked, _options())


func _kick(id: int) -> void:
	"""Mitspieler aus der Lobby entfernen (Platz geschlossen oder geoeffnet)."""
	if not in_lan() or not is_host:
		return
	_kicked.rpc_id(id)
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	get_tree().create_timer(0.3).timeout.connect(func():
		if enet != null and enet.get_peer(id) != null:
			enet.get_peer(id).peer_disconnect_later())


func _measure_pings() -> void:
	"""Gastgeber misst jede Sekunde die Laufzeit zu jedem Mitspieler und verteilt sie."""
	if not is_host or in_game or not in_lan():
		return
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return
	var pings: Array = []
	var changed := false
	for slot in slots:
		var ping := -1
		if String(slot["state"]) == "human" and int(slot["id"]) != 1:
			var link := enet.get_peer(int(slot["id"]))
			if link != null:
				ping = int(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
		if ping != int(slot.get("ping", -1)):
			changed = true
		slot["ping"] = ping
		pings.append(ping)
	if changed:
		pings_changed.emit()
		for id in peers.keys():
			if int(id) != 1 and not bool(peers[id].get("ai", false)):
				_sync_pings.rpc_id(int(id), pings)


@rpc("any_peer", "call_remote", "reliable")
func _request_slot(index: int, field: String, value: Variant) -> void:
	if not is_host:
		return
	if _apply_request(multiplayer.get_remote_sender_id(), index, field, value):
		_publish()
	else:
		# Abgelehnt: dem Anfragenden den gueltigen Stand zuruecksenden
		_sync_lobby.rpc_id(multiplayer.get_remote_sender_id(), slots, settings_locked, _options())


@rpc("authority", "call_remote", "reliable")
func _sync_pings(pings: Array) -> void:
	for i in mini(pings.size(), slots.size()):
		slots[i]["ping"] = int(pings[i])
	pings_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _kicked() -> void:
	pending_notice = Loc.t("Der Gastgeber hat dich aus der Lobby entfernt.")
	status.emit(pending_notice)


@rpc("authority", "call_remote", "reliable")
func _rejected(reason: String) -> void:
	pending_notice = reason
	status.emit(reason)


func t(key: String) -> String:
	return Loc.t(key)


func tf(key: String, args: Array) -> String:
	return Loc.tf(key, args)


func _be_patient(id: int) -> void:
	# Beim Kartenaufbau steht der Rechner sekundenlang: nicht gleich trennen
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet != null and enet.get_peer(id) != null:
		enet.get_peer(id).set_timeout(32, 45000, 90000)


func _on_connected_to_server() -> void:
	_be_patient(1)
	_load_rejoin()
	if String(rejoin.get("ip", "")) == last_ip and String(rejoin.get("token", "")) != "":
		# Vorher in einer Partie dieses Gastgebers: Wiedereinstieg versuchen (sonst normal beitreten)
		_request_rejoin.rpc_id(1, String(rejoin["token"]), local_name, local_civ, local_color, local_team, player_uid)
	else:
		_register_player.rpc_id(1, local_name, local_civ, local_color, local_team, player_uid)
	status.emit(t("lobby_connected"))


func _on_connection_failed() -> void:
	_reset()
	# Das Menue wird neu aufgebaut: Meldung aufheben, bis die Mehrspielerauswahl sie zeigen kann
	if last_ip.begins_with(INTERNET):
		pending_notice = Loc.t("Der Vermittler kennt die Partie, aber der Gastgeber antwortet nicht. Bitte versuche es noch einmal.")
	else:
		pending_notice = Loc.t("Der Gastgeber unter %s antwortet nicht. Stimmt die IP-Adresse, und hat er das Spiel schon erstellt?") % last_ip
	status.emit(pending_notice)
	session_ended.emit()


func _on_server_disconnected() -> void:
	var playing := in_game
	_reset()
	var text := Loc.t("Die Verbindung zum Gastgeber ist abgebrochen. Die Partie ist beendet; du kannst ihr wieder beitreten, sobald der Gastgeber erneut eröffnet.") if playing else Loc.t("Die Verbindung zur Lobby ist beendet. Der Gastgeber hat sie geschlossen oder ist nicht mehr erreichbar.")
	# Die Lobby wird nach dem Spiel neu aufgebaut: Meldung aufheben, bis sie angezeigt werden kann
	# Eine genauere Meldung (entfernt, abgelehnt) bleibt stehen
	if pending_notice == "" or playing:
		pending_notice = text
	status.emit(pending_notice)
	session_ended.emit()


func _on_peer_connected(id: int) -> void:
	if is_host:
		_be_patient(id)


func _on_peer_disconnected(id: int) -> void:
	if not is_host:
		return
	for i in slots.size():
		if String(slots[i]["state"]) == "human" and int(slots[i]["id"]) == id:
			slots[i] = _empty_slot()
	cancel_countdown(Loc.t("Start abgebrochen: Ein Mitspieler hat die Verbindung verloren."))
	if in_game:
		# Volk, Einheiten und Team bleiben; was weiter geschieht, regelt die Welt (takeover.gd)
		var pid := pid_of(id)
		aliases.erase(id)
		peers.erase(pid)
		if game_config.get("peers", {}).has(pid):
			dropped[pid] = true
			player_dropped.emit(pid)
		return
	_publish()


@rpc("any_peer", "call_remote", "reliable")
func _register_player(pname: String, civ: String, color: int, team: int, uid: String = "") -> void:
	"""Neuer Mitspieler: erster offener Platz, Farbe notfalls die naechste freie."""
	if not is_host:
		return
	_join_slot(multiplayer.get_remote_sender_id(), pname, civ, color, team, uid)


func _join_slot(id: int, pname: String, civ: String, color: int, team: int, uid: String) -> void:
	var index := -1
	for i in slots.size():
		if String(slots[i]["state"]) == "open":
			index = i
			break
	if in_game:
		_refuse(id, Loc.t("Die Partie läuft bereits."))
		return
	if index < 0:
		_refuse(id, Loc.t("Die Lobby ist voll."))
		return
	var slot := _human_slot(id, pname, civ, color, team)
	slot["uid"] = uid.substr(0, 64)
	if color_taken(int(slot["color"])):
		slot["color"] = _free_color(int(slot["color"]))
	if settings_locked or teams_locked:
		slot["team"] = Teams.NONE
	slots[index] = slot
	_publish()


@rpc("authority", "call_remote", "reliable")
func _sync_lobby(data: Array, locked: bool, options: Dictionary) -> void:
	slots = data
	settings_locked = locked
	_set_options(options)
	_rebuild_peers()
	lobby_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _sync_countdown(seconds: int, reason: String) -> void:
	countdown = float(seconds)
	countdown_changed.emit(seconds)
	if reason != "":
		status.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _start_game(config: Dictionary) -> void:
	_apply_start(config)


func _apply_start(config: Dictionary) -> void:
	if is_host:
		_issue_rejoin_tokens(config)
	peers = config.get("peers", {}).duplicate(true)
	countdown = -1.0
	in_game = true
	game_started.emit(config)
