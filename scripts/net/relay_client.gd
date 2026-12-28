extends Node
# Internetpartien: Verbindung zum Vermittler (vermittler/vermittler.py). Kind von Net.
#
# Gastgeber: haelt eine TCP-Verbindung zum Vermittler, bekommt den Code des Raums und fuer jeden Gast einen UDP-Port samt
# Schluessel. Gast: nennt den Code, bekommt seinen UDP-Port und das Zertifikat der Partie.
# Beide verbinden ENet nur mit dem Weiterleiter auf diesem Rechner (relay_tunnel.gd); der spricht mit dem Vermittler.
#
# Verschluesselt ist beides: die Anmeldung ueber TLS mit einem oeffentlich gueltigen Zertifikat des Vermittlers, die Spieldaten
# ueber DTLS vom Gastgeber bis zum Gast mit einem Zertifikat, das nur fuer diese Partie gilt.
# Codes und Schluessel gehoeren nicht in Protokolle.

signal room_opened(code: String)
signal ticket_received(port: int, certificate: X509Certificate)
signal failed(reason: String)
# Gastgeber: Verbindung zum Vermittler weg (false) oder wieder da (true); laufende Partien gehen weiter
signal link_changed(up: bool)

const Tunnel := preload("res://scripts/net/relay_tunnel.gd")
const PROTOCOL := 2
const DEFAULT_PORT := 27110
# Nur hierhin geht es ohne TLS: Tests mit einem Vermittler auf demselben Rechner
const PLAIN_HOST := "127.0.0.1"
# Name im Zertifikat der Partie; geprueft wird das Zertifikat selbst
const PARTY_NAME := "vertumnus-partie"
const ANSWER_TIME := 8.0
const RETRY_TIME := 3.0
const PING_TIME := 10.0

var code := ""
var _role := ""               # "", "host", "join"
var _stage := ""              # "", "resolve", "connect", "check", "secure", "wait", "open", "pause", "ticket"
var _host := ""
var _port := DEFAULT_PORT
var _ip := ""
var _game := ""
var _key := ""                # Schluessel des eigenen Raums (Gastgeber)
var _query := -1
var _tcp: StreamPeerTCP
var _tls: StreamPeerTLS       # null = ohne TLS (nur PLAIN_HOST)
# Nur Tests: diesem Zertifikat statt den oeffentlichen Stellen vertrauen
var trusted: X509Certificate
var _buffer := PackedByteArray()
var _left := 0.0
var _ping := 0.0
var _certificate := ""        # Zertifikat der eigenen Partie (Gastgeber), PEM
var _enet_port := 0           # Port von ENet auf diesem Rechner (Gastgeber)
var _tunnel: Tunnel
var _ending: Array[Tunnel] = []
# Weiterleiter frueherer Raeume dieser Partie: direkt verbundene Gaeste spielen weiter, wenn der Vermittler neu startet
var _kept: Array[Tunnel] = []
# false: nur ueber den Vermittler spielen (Tests)
var direct := true


static func split_address(text: String) -> Dictionary:
	"""'name' oder 'name:port'; leeres Ergebnis bei ungueltiger Eingabe."""
	var parts := text.strip_edges().split(":")
	if parts.size() > 2 or parts[0].is_empty() or parts[0].contains(" ") or parts[0].contains("/"):
		return {}
	if parts.size() == 1:
		return {"host": parts[0], "port": DEFAULT_PORT}
	if not parts[1].is_valid_int() or int(parts[1]) < 1 or int(parts[1]) > 65535:
		return {}
	return {"host": parts[0], "port": int(parts[1])}


static func secure_host(enet: ENetConnection) -> String:
	"""Gastgeber: Schluessel und Zertifikat nur fuer diese Partie, nur im Arbeitsspeicher. Liefert das Zertifikat, "" bei Fehler."""
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	# Weiter Zeitraum, damit eine falsch gestellte Uhr nicht stoert; das Zertifikat endet mit der Partie
	var own := crypto.generate_self_signed_certificate(key, "CN=%s,O=Vertumnus,C=DE" % PARTY_NAME, "20200101000000", "20491231235959")
	return own.save_to_string() if enet.dtls_server_setup(TLSOptions.server(key, own)) == OK else ""


static func secure_guest(enet: ENetConnection, certificate: X509Certificate) -> bool:
	"""Gast: nur genau das Zertifikat annehmen, das der Vermittler fuer diese Partie genannt hat."""
	return enet.dtls_client_setup(PARTY_NAME, TLSOptions.client(certificate)) == OK


func open_room(address: String, game: String, enet_port: int, certificate: String) -> bool:
	_enet_port = enet_port
	_certificate = certificate
	return _begin("host", address, game)


func join_room(address: String, game: String, wanted: String) -> bool:
	code = wanted
	return _begin("join", address, game)


func close() -> void:
	if _role == "host" and _stage == "open" and _tcp != null:
		_send({"op": "close"})
	_drop_tcp()
	if _query >= 0:
		IP.erase_resolve_item(_query)
		_query = -1
	_role = ""
	_stage = ""
	code = ""
	_key = ""
	_certificate = ""
	_enet_port = 0
	_end_tunnel()


func direct_ways() -> Array:
	"""[direkt verbundene Mitspieler, Mitspieler insgesamt]"""
	var result := [0, 0]
	if _tunnel != null:
		result = [_tunnel.direct_count(), _tunnel.way_count()]
	for tunnel in _kept:
		result[0] += tunnel.direct_count()
		result[1] += tunnel.direct_count()
	return result


func block_direct(blocked: bool) -> void:
	"""Nur Tests: direkten Weg stoeren."""
	for tunnel in _kept:
		tunnel.block_direct = blocked
	if _tunnel != null:
		_tunnel.block_direct = blocked


func _end_tunnel() -> void:
	for tunnel in _kept:
		tunnel.stop()
		_ending.append(tunnel)
	_kept.clear()
	if _tunnel != null:
		_tunnel.stop()
		_ending.append(_tunnel)
	_tunnel = null


func _exit_tree() -> void:
	_end_tunnel()
	for tunnel in _ending:
		tunnel.wait()
	_ending.clear()


func _begin(role: String, address: String, game: String) -> bool:
	var target := split_address(address)
	if target.is_empty():
		return false
	_role = role
	_game = game
	_host = String(target["host"])
	_port = int(target["port"])
	_connect()
	return true


func _connect() -> void:
	_drop_tcp()
	_left = ANSWER_TIME
	_stage = "resolve"
	# Im Hintergrund aufloesen, damit das Menue nicht stehen bleibt. IPv4, weil der Vermittler darauf lauscht.
	_query = IP.resolve_hostname_queue_item(_host, IP.TYPE_IPV4)
	if _query < 0:
		_lost("unreachable")


func _drop_tcp() -> void:
	if _tls != null:
		_tls.disconnect_from_stream()
	_tls = null
	if _tcp != null:
		_tcp.disconnect_from_host()
	_tcp = null
	_buffer.clear()


func _process(delta: float) -> void:
	if not _ending.is_empty():
		_ending = _ending.filter(func(tunnel): return not tunnel.finished())
	if _role == "":
		return
	# Nach einem langen Bild (Kartenaufbau) nicht sofort aufgeben
	_left -= minf(delta, 0.5)
	match _stage:
		"resolve":
			_poll_resolve()
		"connect", "check":
			_poll_connect()
		"secure":
			_poll_secure()
		"wait", "open":
			_poll_messages(delta)
		"pause":
			if _left <= 0.0:
				_connect()
	if _left <= 0.0 and _stage in ["resolve", "connect", "check", "secure", "wait"]:
		_lost("unreachable")


func _poll_resolve() -> void:
	match IP.get_resolve_item_status(_query):
		IP.RESOLVER_STATUS_DONE:
			_ip = IP.get_resolve_item_address(_query)
			IP.erase_resolve_item(_query)
			_query = -1
			_tcp = StreamPeerTCP.new()
			if _ip == "" or _tcp.connect_to_host(_ip, _port) != OK:
				_lost("unreachable")
				return
			_stage = "connect"
		IP.RESOLVER_STATUS_ERROR, IP.RESOLVER_STATUS_NONE:
			_lost("unreachable")


func _poll_connect() -> void:
	_tcp.poll()
	match _tcp.get_status():
		StreamPeerTCP.STATUS_CONNECTED:
			if _stage == "connect":
				# Eine abgelehnte Verbindung gilt in Godot ein Bild lang als verbunden: erst beim zweiten Mal glauben
				_stage = "check"
				return
			if _host == PLAIN_HOST and trusted == null:
				_greet()
				return
			_tls = StreamPeerTLS.new()
			if _tls.connect_to_stream(_tcp, _host, TLSOptions.client(trusted)) != OK:
				_lost("insecure")
				return
			_stage = "secure"
		StreamPeerTCP.STATUS_ERROR, StreamPeerTCP.STATUS_NONE:
			_lost("unreachable")


func _poll_secure() -> void:
	_tls.poll()
	match _tls.get_status():
		StreamPeerTLS.STATUS_CONNECTED:
			_greet()
		StreamPeerTLS.STATUS_HANDSHAKING:
			pass
		_:
			# Kein Rueckfall auf eine unverschluesselte Verbindung
			_lost("insecure")


func _greet() -> void:
	var hello := {"v": PROTOCOL, "op": _role, "game": _game}
	if _role == "join":
		hello["code"] = code
	else:
		hello["cert"] = _certificate
		if _key != "":
			hello["code"] = code
			hello["key"] = _key
	_stage = "wait"
	_send(hello)


func _linked() -> bool:
	if _tls != null:
		_tls.poll()
		return _tls.get_status() == StreamPeerTLS.STATUS_CONNECTED
	_tcp.poll()
	return _tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED


func _poll_messages(delta: float) -> void:
	var linked := _linked()
	var stream: StreamPeer = _tls if _tls != null else _tcp
	var waiting := stream.get_available_bytes() if linked else 0
	if waiting > 0:
		_buffer.append_array(stream.get_data(waiting)[1])
	while _tcp != null:
		var end := _buffer.find(10)
		if end < 0:
			break
		var message: Variant = JSON.parse_string(_buffer.slice(0, end).get_string_from_utf8())
		_buffer = _buffer.slice(end + 1)
		if message is Dictionary:
			_handle(message)
	if _tcp == null:
		return
	if not linked or _buffer.size() > 16384:
		_lost("unreachable")
		return
	if _stage == "open":
		_ping -= delta
		if _ping <= 0.0:
			_ping = PING_TIME
			_send({"op": "ping"})


func _handle(message: Dictionary) -> void:
	match String(message.get("op", "")):
		"room":
			var fresh := code != String(message.get("code", ""))
			code = String(message.get("code", ""))
			_key = String(message.get("key", ""))
			_stage = "open"
			_ping = PING_TIME
			if _tunnel == null:
				_tunnel = Tunnel.new(_ip, _enet_port)
			link_changed.emit(true)
			if fresh:
				room_opened.emit(code)
		"guest":
			_open_way(message, "H")
		"gone":
			if _tunnel != null:
				_tunnel.drop(int(message.get("port", 0)))
		"ticket":
			_drop_tcp()
			_stage = "ticket"
			_tunnel = Tunnel.new(_ip, 0)
			var certificate := X509Certificate.new()
			var local := _open_way(message, "G")
			if local == 0 or certificate.load_from_string(String(message.get("cert", ""))) != OK:
				_lost("protocol")
				return
			ticket_received.emit(local, certificate)
		"error":
			var why := String(message.get("why", ""))
			if _role == "host" and why == "unknown" and _key != "":
				# Vermittler neu gestartet oder Code abgelaufen: neuen Raum oeffnen
				_key = ""
				if _tunnel != null:
					_kept.append(_tunnel)
				_tunnel = null
				_connect()
			else:
				_lost(why)


func _lost(why: String) -> void:
	"""Vor dem ersten Code ist das ein Fehler; danach verbindet sich der Gastgeber im Hintergrund neu."""
	_drop_tcp()
	if _query >= 0:
		IP.erase_resolve_item(_query)
		_query = -1
	if _role == "host" and code != "":
		if _stage == "open":
			link_changed.emit(false)
		_stage = "pause"
		_left = RETRY_TIME
		return
	close()
	failed.emit(why)


func _send(message: Dictionary) -> void:
	var stream: StreamPeer = _tls if _tls != null else _tcp
	stream.put_data((JSON.stringify(message) + "\n").to_utf8_buffer())


func _open_way(message: Dictionary, role: String) -> int:
	var port := int(message.get("port", 0))
	var key := String(message.get("key", ""))
	var pair := String(message.get("pair", ""))
	var echo := int(message.get("echo", 0))
	if port <= 0 or port > 65535 or key.length() != 32 or not key.is_valid_hex_number() or _tunnel == null:
		return 0
	# Ohne gemeinsamen Schluessel (aelterer Vermittler) bleibt es beim Weg ueber den Vermittler
	if not direct or pair.length() != 32 or not pair.is_valid_hex_number():
		pair = ""
	return _tunnel.add(port, role, key.hex_decode(), pair.hex_decode(), clampi(echo, 0, 65535))
