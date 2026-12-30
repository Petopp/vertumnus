extends Node

const LobbyScript := preload("res://scripts/ui/lobby.gd")
const MainMenuScript := preload("res://scripts/ui/main_menu.gd")
const WorldScript := preload("res://scripts/game/world.gd")
const GalleryScript := preload("res://scripts/ui/gallery.gd")
const CitizenGalleryScript := preload("res://scripts/ui/citizen_gallery.gd")
const SoldierGalleryScript := preload("res://scripts/ui/soldier_gallery.gd")
const LoadingScript := preload("res://scripts/ui/loading_screen.gd")
const IntroScript := preload("res://scripts/ui/startup_intro.gd")
const STARTUP_INTROS := {
	"de": "res://assets/intro/vertumnus_startintro.ogv",
	"en": "res://assets/intro/vertumnus_startintro_en.ogv",
	"es": "res://assets/intro/vertumnus_startintro_es.ogv",
	"fr": "res://assets/intro/vertumnus_startintro_fr.ogv",
}
# Gemessene mittlere Lautstaerke gegenueber der deutschen Fassung; bei neuen Videos neu messen
const STARTUP_INTRO_GAIN := {"en": 3.6, "es": 4.1, "fr": 3.0}

var lobby: Control = null
# Startseite mit den vier Hauptaktionen. Welche Ansicht nach einer Partie oder Sitzung erscheint, steht in menu_view:
# "start" = Startseite, "mp" = Mehrspielerauswahl, "join" = Beitreten (IP-Eingabe), "join_net" = mit Code beitreten, "relay" = Vermittler einstellen, "setup" = Partie einrichten (Spielertabelle und Regeln)
var menu: Control = null
var menu_view := "start"
# Aeltere Fenstertests bedienen die ausfuehrliche Lobby direkt
var direct_lobby := false
var world: Node3D = null
var gallery: Node3D = null
# Version 0.1.5: aktueller Ladebildschirm. Wird die Welt waehrend des Aufbaus ersetzt (z. B. Gastgeber laedt einen
# Spielstand, waehrend ein Mitspieler noch aufbaut), kehrt deren setup() nie zurueck; der neue Start raeumt ihn ab.
var loading_notice: CanvasLayer = null


func _ready() -> void:
	preload("res://scripts/game/view/cursor_view.gd").use("pfeil")
	Net.game_started.connect(_on_game_started)
	Net.session_ended.connect(_on_session_ended)
	var args := OS.get_cmdline_user_args()
	for arg in args:
		for flag in ["--lobby-test", "--mp-test", "--lobby-screenshot", "--options-screenshot"]:
			if arg.begins_with(flag):
				direct_lobby = true
	if args.has("--skirmish-test"):
		Net.start_skirmish("Test", "germany", 0, 1, "normal")
		return
	# --relay-cert=Datei: im Test dem Zertifikat des Testvermittlers vertrauen
	var relay_cert := _test_arg(args, "--relay-cert=", "")
	if relay_cert != "":
		Net.relay.trusted = X509Certificate.new()
		Net.relay.trusted.load(relay_cert)
	# --relay-only: Internetpartie nur ueber den Vermittler; --direct-cut=S:D: direkten Weg nach S Sekunden D Sekunden lang stoeren
	Net.relay.direct = not args.has("--relay-only")
	var cut := _test_arg(args, "--direct-cut=", "")
	if cut != "":
		get_tree().create_timer(float(cut.get_slice(":", 0))).timeout.connect(func():
			print("T DIREKT gestoert, vorher ", Net.relay.direct_ways())
			Net.relay.block_direct(true)
			await get_tree().create_timer(float(cut.get_slice(":", 1))).timeout
			print("T DIREKT wieder frei, waehrenddessen ", Net.relay.direct_ways())
			Net.relay.block_direct(false))
	if args.has("--host-test"):
		Net.local_name = "HostTest"
		Net.setup_local_slots(false)
		# --relay=Adresse:Port: ueber einen (Test-)Vermittler; der Code steht nur im Test im Protokoll
		Net.relay_address = _test_arg(args, "--relay=", Net.relay_address)
		if _test_arg(args, "--relay=", "") == "":
			Net.host_game("HostTest", "germany", 0)
		else:
			Net.relay.room_opened.connect(func(code): print("TESTCODE ", code))
			Net.host_internet("HostTest", "germany", 0)
		# Starten, sobald der Test-Gast da und bereit ist (hoechstens 20 s warten,
		# mit --host-wait=Sekunden laenger, z. B. fuer einen Gast auf einem anderen Rechner)
		await get_tree().create_timer(3.2).timeout
		var left := float(_test_arg(args, "--host-wait=", "20"))
		# --host-guests=Zahl: auf so viele Gaeste warten
		var guests := int(_test_arg(args, "--host-guests=", "1"))
		while (Net.start_problem() != "" or multiplayer.get_peers().size() < guests) and left > 0.0:
			await get_tree().create_timer(0.2).timeout
			left -= 0.2
		Net.start_game()
		return
	if args.has("--join-test"):
		await get_tree().create_timer(0.8).timeout
		# --join-ip=Adresse: Gastgeber auf einem anderen Rechner; --join-wait=Sekunden: so lange
		# wird der Beitritt wiederholt, falls der Gastgeber noch nicht bereit ist
		var address := _test_arg(args, "--join-ip=", "127.0.0.1")
		var wait := float(_test_arg(args, "--join-wait=", "15"))
		# --join-port=: z. B. ueber den Test-Vermittler tests/netz_proxy.py (schlechte Leitung)
		var port := int(_test_arg(args, "--join-port=", str(Net.PORT)))
		# --relay= und --join-code=: ueber einen (Test-)Vermittler
		Net.relay_address = _test_arg(args, "--relay=", Net.relay_address)
		var code := _test_arg(args, "--join-code=", "")
		var enter := func():
			if code == "":
				Net.join_game(address, "ClientTest", "great_britain", 1, 0, port)
			else:
				Net.join_internet(code, "ClientTest", "great_britain", 1)
		var retry := 0.0
		var ready_for := 0
		enter.call()
		# Bis zum Spielstart: Verbindung halten, Platz abwarten, bereit melden. Endet eine
		# Sitzung vor dem Start (z. B. der vorige Testgastgeber schliesst), neu beitreten.
		while not Net.in_game and wait > 0.0:
			await get_tree().create_timer(0.2).timeout
			wait -= 0.2
			retry += 0.2
			var peer := multiplayer.multiplayer_peer
			var linked := peer is ENetMultiplayerPeer and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
			if not linked:
				ready_for = 0
				if retry >= 5.0:
					retry = 0.0
					print("T GAST neuer Beitrittsversuch zu ", address)
					enter.call()
			elif Net.my_slot() >= 0 and ready_for != multiplayer.get_unique_id():
				ready_for = multiplayer.get_unique_id()
				Net.request_slot(Net.my_slot(), "ready", true)
		return
	if args.has("--gallery") or args.has("--citizens") or args.has("--soldiers"):
		_show_gallery("citizens" if args.has("--citizens") else ("soldiers" if args.has("--soldiers") else "buildings"))
		return
	if _should_show_intro(args) and _start_intro():
		return
	_show_lobby()


func _should_show_intro(args: PackedStringArray) -> bool:
	return DisplayServer.get_name() != "headless" and not direct_lobby and not args.has("--skip-intro") \
		and (not OS.has_environment("EE_TEST") or args.has("--intro-test"))


func _start_intro() -> bool:
	var video := _load_startup_intro(Loc.current_language)
	if video == null:
		return false
	var intro := IntroScript.new()
	intro.name = "Startintro"
	intro.stream = video
	# Nach der geladenen Datei, nicht nach der Sprache: Ersatz fuer eine fehlende Fassung ist ein anderes Video
	intro.gain_db = STARTUP_INTRO_GAIN.get(STARTUP_INTROS.find_key(video.resource_path), 0.0)
	intro.completed.connect(_finish_intro.bind(intro), CONNECT_ONE_SHOT)
	add_child(intro)
	return true


func _load_startup_intro(language: String) -> VideoStream:
	var paths := [String(STARTUP_INTROS.get(language, STARTUP_INTROS["en"])), STARTUP_INTROS["en"], STARTUP_INTROS["de"]]
	for path in paths:
		if ResourceLoader.exists(path, "VideoStream"):
			var stream := load(path) as VideoStream
			if stream != null:
				return stream
	return null


func _finish_intro(intro: Control) -> void:
	intro.queue_free()
	_show_lobby.call_deferred()


func _show_lobby() -> void:
	if world != null:
		world.queue_free()
		world = null
	# Version 0.2: Wurde die Welt waehrend des Ladens verlassen (z. B. Trennung beim Laden eines Spielstands),
	# kehrt _on_game_started nie zurueck und raeumt den Ladebildschirm nicht mehr ab.
	if loading_notice != null and is_instance_valid(loading_notice):
		loading_notice.queue_free()
	loading_notice = null
	_clear_menus()
	if Net.in_lan() or direct_lobby or menu_view == "setup":
		lobby = LobbyScript.new()
		lobby.name = "Lobby"
		add_child(lobby)
		return
	menu = MainMenuScript.new()
	menu.name = "Hauptmenue"
	menu.page = menu_view if menu_view in ["mp", "join", "join_net", "relay", "extras", "credits"] else "start"
	menu.connect("gallery_requested", _show_gallery)
	add_child(menu)


func _clear_menus() -> void:
	# Umbenennen, damit der Nachfolger im selben Bild seinen festen Namen (Lobby, Hauptmenue) bekommt
	for old in [lobby, menu]:
		if old != null and is_instance_valid(old):
			old.visible = false
			old.name = "Alt"
			old.queue_free()
	lobby = null
	menu = null


func show_view(view: String, notice: String = "") -> void:
	"""Menueansicht wechseln (verzoegert, weil der Aufruf aus einem Knopf der alten Ansicht kommt)."""
	menu_view = view
	if notice != "":
		Net.pending_notice = notice
	_show_lobby.call_deferred()


func reload_lobby(with_options: bool = true) -> void:
	if lobby == null and menu == null:
		return
	_show_lobby()
	if with_options:
		(lobby if lobby != null else menu).open_options()


func _show_gallery(which: String = "buildings") -> void:
	_clear_menus()
	gallery = {"citizens": CitizenGalleryScript, "soldiers": SoldierGalleryScript}.get(which, GalleryScript).new()
	gallery.name = "Gallery"
	gallery.connect("closed", _close_gallery)
	add_child(gallery)


func _close_gallery() -> void:
	gallery.queue_free()
	gallery = null
	_show_lobby()


func _on_game_started(config: Dictionary) -> void:
	if Net.has_session():
		print("GAME STARTED local=%d host=%s" % [multiplayer.get_unique_id(), str(Net.is_host)])
	_clear_menus()
	# Nach einer lokalen Partie erscheint die Startseite, nach einer LAN-Partie die Mehrspielerauswahl
	menu_view = "mp" if Net.in_lan() else "start"
	if world != null:
		# Umbenennen, damit die neue Welt im selben Bild den festen Namen "World" bekommt
		world.name = "Alt"
		world.queue_free()
		world = null
	if loading_notice != null and is_instance_valid(loading_notice):
		loading_notice.queue_free()
	var notice := LoadingScript.new()
	loading_notice = notice
	add_child(notice)
	# Beim Gast muss Main/World bereits im selben Bild wieder da sein: Nachrichten des Gastgebers sind noch unterwegs.
	if not config.get("rejoin", false) and (Net.is_host or not Net.in_lan()):
		await notice.progress(0.02, Loc.t("Spiel wird vorbereitet …"))
	var building := WorldScript.new()
	building.name = "World"
	building.loading = Callable(notice, "progress")
	world = building
	add_child(building)
	await building.setup(config)
	if is_instance_valid(building):
		building.loading = Callable()
	if is_instance_valid(notice):
		await _draw_behind(notice)
	if is_instance_valid(notice):
		notice.queue_free()
	if loading_notice == notice:
		loading_notice = null


# Die ersten Bilder einer neuen Welt dauern je rund 0,2 s: Die Grafikkarte uebernimmt Modelle, Texturen und Shader,
# kurz darauf noch einmal beim ersten Aufdecken des Nebels (gemessen mit tests/run.py start).
const SETTLE_MIN := 0.7
const SETTLE_MAX := 1.5


func _draw_behind(notice: CanvasLayer) -> void:
	"""Laesst den Ladebildschirm stehen, bis die Welt dahinter fluessig gezeichnet wird."""
	if DisplayServer.get_name() == "headless":
		return
	var began := Time.get_ticks_msec()
	var last := began
	var calm := 0
	while is_instance_valid(notice) and not notice.is_queued_for_deletion():
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		calm = calm + 1 if now - last < 35 else 0
		last = now
		var passed := (now - began) / 1000.0
		if passed >= SETTLE_MAX or (passed >= SETTLE_MIN and calm >= 8):
			return


func _test_arg(args: PackedStringArray, prefix: String, fallback: String) -> String:
	for arg in args:
		if arg.begins_with(prefix):
			return arg.substr(prefix.length())
	return fallback


func _on_session_ended() -> void:
	_show_lobby()
