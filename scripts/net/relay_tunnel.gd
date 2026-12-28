extends RefCounted
# Internetpartien: reicht die verschluesselten Pakete von ENet zwischen diesem Rechner und dem Vermittler weiter.
#
# ENet spricht nur mit 127.0.0.1. Je Gast gibt es ein Paar aus zwei Sockets: innen zu ENet, aussen zum UDP-Port des Vermittlers.
# Ueber den aeusseren gehen auch die Ausweise, die den Router oeffnen; ueber den Socket von ENet geht das nicht, sobald DTLS laeuft.
#
# Direkte Verbindung: Beide Seiten fragen den Adressdienst nach ihrer Adresse von aussen, tauschen ihre Adressen ueber den Vermittler
# aus und schicken sich gegenseitig Proben; so oeffnen sich beide Router. Kommt eine Antwort, gehen die Spieldaten direkt.
# Bleiben die Antworten aus, laufen sie sofort wieder ueber den Vermittler, dessen Weg die ganze Zeit offen bleibt.
# ENet und DTLS merken davon nichts. Adressen gehoeren nicht in Protokolle.
#
# Ein eigener Thread, damit die Verbindung auch waehrend des Kartenaufbaus offen bleibt.

const MAGIC := "VTMR"
const PROOF_BYTES := 16
const RING := 1 << 20          # Empfangspuffer je Socket in Byte
const BURST := 64              # Pakete je Socket und Durchgang, damit kein Gast die anderen aufhaelt
const REST_USEC := 1000
# Ausweis: anfangs dicht, damit Paketverlust nicht stoert, danach nur noch zum Offenhalten
const PUNCH_FAST := 250
const PUNCH_SLOW := 5000
const PUNCH_FAST_FOR := 15000
# Nach dem Ende noch kurz weiterleiten, damit die Abmeldung des Spiels ankommt
const LINGER := 300
# Direkte Verbindung, Zeiten in ms. Nachrichten: MAGIC, Art (a Adressen, p Probe, q Antwort), Rolle, Zaehler, Inhalt, Pruefwert
const HEAD_BYTES := 14
const PROBE_FAST := 200
const PROBE_SLOW := 3000
const PROBE_FAST_FOR := 15000
const KEEP := 400              # Probe auf dem direkten Weg
const LOST := 1500             # so lange ohne Antwort: zurueck zum Vermittler
const TELL_FAST := 1000
const TELL_SLOW := 15000
const ASK_EVERY := 500
const MAX_WAYS := 10

var _relay_ip := ""
var _host_port := 0            # Port von ENet beim Gastgeber; 0 = Gast, ENet meldet sich selbst
var _thread := Thread.new()
var _mutex := Mutex.new()
var _changes: Array = []       # fuer den Thread: Paar eintragen oder {"drop": Port}
var _known := {}               # UDP-Port -> Schluessel
var _stop_at := 0
var _direct := {}              # UDP-Port -> true, solange dieser Gast direkt verbunden ist
# Nur Tests: direkten Weg stoeren
var block_direct := false


func _init(relay_ip: String, host_port: int) -> void:
	_relay_ip = relay_ip
	_host_port = host_port
	_thread.start(_run)


func add(port: int, role: String, key: PackedByteArray, pair := PackedByteArray(), echo := 0) -> int:
	"""Neues Paar fuer einen UDP-Port des Vermittlers. Liefert den Port auf 127.0.0.1 fuer ENet, 0 bei Fehler.
	Mit pair (gemeinsamer Schluessel) suchen beide Seiten auch den direkten Weg."""
	if _known.get(port) == key:
		return 0
	var inner := PacketPeerUDP.new()
	var outer := PacketPeerUDP.new()
	if inner.bind(0, "127.0.0.1", RING) != OK or outer.bind(0, "0.0.0.0", RING) != OK:
		return 0
	outer.set_dest_address(_relay_ip, port)
	if _host_port > 0:
		inner.set_dest_address("127.0.0.1", _host_port)
	_known[port] = key
	var local := inner.get_local_port()
	# IPv6 braucht keinen Adressdienst und klappt oft gerade dort, wo IPv4 keinen direkten Weg zulaesst
	var outer6: PacketPeerUDP = null
	if not pair.is_empty():
		outer6 = PacketPeerUDP.new()
		if outer6.bind(0, "::", RING) != OK:
			outer6 = null
	var now := Time.get_ticks_msec()
	_change({"port": port, "inner": inner, "outer": outer, "outer6": outer6, "game": _host_port, "role": role, "key": key, "count": 0,
		"born": now, "next": 0, "pair": pair, "echo": echo, "token": Crypto.new().generate_random_bytes(16), "public": "", "ways": {},
		"friends": {}, "path": [], "path_ok": 0, "sent": 0, "heard": 0, "since": now, "next_probe": 0, "next_tell": 0, "next_ask": 0,
		"orphan": false})
	return local


func drop(port: int) -> void:
	if _known.erase(port):
		_change({"drop": port})


func stop() -> void:
	_mutex.lock()
	_stop_at = Time.get_ticks_msec() + LINGER
	_mutex.unlock()


func finished() -> bool:
	"""Nach stop() abfragen, bis der Thread aufgeraeumt ist."""
	if _thread.is_started() and not _thread.is_alive():
		_thread.wait_to_finish()
	return not _thread.is_started()


func wait() -> void:
	if _thread.is_started():
		_thread.wait_to_finish()


func direct_count() -> int:
	"""So viele Mitspieler sind gerade direkt verbunden."""
	_mutex.lock()
	var count := _direct.size()
	_mutex.unlock()
	return count


func way_count() -> int:
	return _known.size()


func _change(entry: Dictionary) -> void:
	_mutex.lock()
	_changes.append(entry)
	_mutex.unlock()


func _run() -> void:
	var links := {}
	var crypto := Crypto.new()
	while true:
		_mutex.lock()
		var changes := _changes
		_changes = []
		var stop_at := _stop_at
		_mutex.unlock()
		for entry: Dictionary in changes:
			if entry.has("drop"):
				# Der Vermittler hat den Port geschlossen: eine direkte Verbindung laeuft trotzdem weiter
				if links.has(entry["drop"]):
					links[entry["drop"]]["orphan"] = true
			else:
				links[entry["port"]] = entry
		var now := Time.get_ticks_msec()
		if stop_at > 0 and now >= stop_at:
			break
		var busy := false
		for link: Dictionary in links.values():
			if now >= int(link["next"]):
				link["next"] = now + (PUNCH_FAST if now - int(link["born"]) < PUNCH_FAST_FOR else PUNCH_SLOW)
				_punch(link, crypto)
			if not (link["pair"] as PackedByteArray).is_empty():
				_seek(link, crypto, now)
			if link["orphan"] and (link["path"] as Array).is_empty():
				_close_link(link)
				links.erase(link["port"])
				continue
			busy = _forward(link, crypto) or busy
		if not busy:
			OS.delay_usec(REST_USEC)
	for link: Dictionary in links.values():
		_close_link(link)


func _close_link(link: Dictionary) -> void:
	_set_path(link, [])
	link["inner"].close()
	link["outer"].close()
	if link["outer6"] != null:
		link["outer6"].close()


func _forward(link: Dictionary, crypto: Crypto) -> bool:
	var inner: PacketPeerUDP = link["inner"]
	var outer: PacketPeerUDP = link["outer"]
	var port: int = link["port"]
	var game: int = link["game"]
	var path: Array = link["path"]
	var target := outer
	if path.is_empty():
		outer.set_dest_address(_relay_ip, port)
	else:
		target = path[0]
		target.set_dest_address(path[1], path[2])
	var busy := false
	for i in BURST:
		if inner.get_available_packet_count() <= 0:
			break
		busy = true
		var data := inner.get_packet()
		if game == 0:
			# Gast: der erste Absender ist ENet dieses Spiels; danach zaehlt nur noch er
			game = inner.get_packet_port()
			link["game"] = game
			inner.set_dest_address("127.0.0.1", game)
		if inner.get_packet_port() == game:
			target.put_packet(data)
	busy = _receive(link, outer, crypto) or busy
	if link["outer6"] != null:
		busy = _receive(link, link["outer6"], crypto) or busy
	return busy


func _receive(link: Dictionary, outer: PacketPeerUDP, crypto: Crypto) -> bool:
	var inner: PacketPeerUDP = link["inner"]
	var direct := not (link["pair"] as PackedByteArray).is_empty()
	var busy := false
	for i in BURST:
		if outer.get_available_packet_count() <= 0:
			break
		busy = true
		var data := outer.get_packet()
		var ip := outer.get_packet_ip()
		var from := outer.get_packet_port()
		var by_relay := from == int(link["port"]) and ip == _relay_ip
		if direct and data.size() > 5 and data[0] == 86 and data.slice(0, 4).get_string_from_ascii() == MAGIC:
			if by_relay or not block_direct or (from == int(link["echo"]) and ip == _relay_ip):
				_control(link, outer, data, ip, from, crypto)
		elif int(link["game"]) > 0 and (by_relay or (not block_direct and link["friends"].has([ip, from]))):
			inner.put_packet(data)
	return busy


# ------------------------------------------------------------ direkte Verbindung

func _seek(link: Dictionary, crypto: Crypto, now: int) -> void:
	"""Eigene Adresse erfragen, Adressen mitteilen, Proben schicken, verlorenen Weg erkennen."""
	var outer: PacketPeerUDP = link["outer"]
	var path: Array = link["path"]
	if not path.is_empty() and now - int(link["path_ok"]) > LOST:
		_set_path(link, [])
		path = []
		# Vielleicht hat der Router eine neue Adresse: alles noch einmal von vorn
		link["public"] = ""
		link["since"] = now
		link["next_tell"] = 0
	var early := now - int(link["since"]) < PROBE_FAST_FOR
	if String(link["public"]) == "" and int(link["echo"]) > 0 and now >= int(link["next_ask"]):
		link["next_ask"] = now + (ASK_EVERY if early else TELL_SLOW)
		var ask := (MAGIC + "W").to_ascii_buffer() + (link["token"] as PackedByteArray)
		ask.resize(40)
		_send(outer, _relay_ip, int(link["echo"]), ask)
	if now >= int(link["next_tell"]):
		link["next_tell"] = now + (TELL_FAST if early and path.is_empty() else TELL_SLOW)
		_send(outer, _relay_ip, int(link["port"]), _message(link, "a", _own_ways(link).to_ascii_buffer(), crypto))
	if now >= int(link["next_probe"]) and not block_direct:
		if not path.is_empty():
			link["next_probe"] = now + KEEP
			_send(path[0], path[1], path[2], _message(link, "p", PackedByteArray(), crypto))
		elif not link["ways"].is_empty():
			link["next_probe"] = now + (PROBE_FAST if early else PROBE_SLOW)
			var probe := _message(link, "p", PackedByteArray(), crypto)
			for way: Array in link["ways"]:
				var socket: PacketPeerUDP = link["outer6"] if String(way[0]).contains(":") else outer
				if socket != null:
					_send(socket, way[0], way[1], probe)


func _own_ways(link: Dictionary) -> String:
	"""Eigene Adressen, je Zeile "IP Port": von aussen gesehen, im Heimnetz, IPv6."""
	var lines: Array[String] = []
	if String(link["public"]) != "":
		lines.append(link["public"])
	for ip in IP.get_local_addresses():
		if lines.size() >= MAX_WAYS:
			break
		if ip.contains(":"):
			# Nur weltweit gueltige IPv6-Adressen (2000::/3)
			if link["outer6"] != null and (ip.begins_with("2") or ip.begins_with("3")) and ip.get_slice(":", 0).length() == 4:
				lines.append("%s %d" % [ip, link["outer6"].get_local_port()])
		elif not ip.begins_with("127.") and not ip.begins_with("169.254."):
			lines.append("%s %d" % [ip, link["outer"].get_local_port()])
	return "\n".join(lines)


func _control(link: Dictionary, socket: PacketPeerUDP, data: PackedByteArray, ip: String, from: int, crypto: Crypto) -> void:
	var kind := char(data[4])
	if kind == "w":
		if ip == _relay_ip and from == int(link["echo"]) and data.size() == 27 and data.slice(5, 21) == link["token"]:
			link["public"] = "%d.%d.%d.%d %d" % [data[21], data[22], data[23], data[24], data[25] * 256 + data[26]]
			link["next_tell"] = 0
		return
	var size := data.size() - PROOF_BYTES
	var other := "G" if link["role"] == "H" else "H"
	if size < HEAD_BYTES or char(data[5]) != other or not crypto.constant_time_compare(data.slice(size), _proof(link["pair"], data.slice(0, size), crypto)):
		return
	var count := _number(data.slice(6, HEAD_BYTES))
	var body := data.slice(HEAD_BYTES, size)
	# Proben gehen gleichzeitig ueber mehrere Wege und koennen sich ueberholen; Altes gilt trotzdem nicht mehr
	if count + 64 < int(link["heard"]):
		return
	link["heard"] = maxi(count, int(link["heard"]))
	match kind:
		"a":
			_learn_ways(link, body.get_string_from_ascii())
		"p":
			_befriend(link, ip, from)
			_send(socket, ip, from, _message(link, "q", data.slice(6, HEAD_BYTES), crypto))
		"q":
			var asked := _number(body) if body.size() == 8 else 0
			if asked <= 0 or asked > int(link["sent"]) or asked + 64 < int(link["sent"]):
				return
			_befriend(link, ip, from)
			var path: Array = link["path"]
			if path.is_empty():
				_set_path(link, [socket, ip, from])
				link["path_ok"] = Time.get_ticks_msec()
			elif path[1] == ip and path[2] == from:
				link["path_ok"] = Time.get_ticks_msec()


func _learn_ways(link: Dictionary, text: String) -> void:
	var ways := {}
	for line in text.split("\n", false):
		var parts := line.split(" ")
		if ways.size() >= MAX_WAYS or parts.size() != 2 or not parts[0].is_valid_ip_address() or not parts[1].is_valid_int():
			continue
		var port := int(parts[1])
		# Nie an sich selbst (nur im Test mit einem Vermittler auf demselben Rechner), nie an Rundruf-Adressen
		var first := parts[0].get_slice(".", 0).to_int() if parts[0].contains(".") else 1
		if port < 1024 or port > 65535 or first == 0 or first >= 224 or (first == 127 and _relay_ip != "127.0.0.1"):
			continue
		ways[[parts[0], port]] = true
	link["ways"] = ways


func _befriend(link: Dictionary, ip: String, from: int) -> void:
	"""Von hier kam ein gueltiger Ausweis: Spieldaten annehmen. Der Router kann einen anderen Port zeigen als gemeldet."""
	if ip == _relay_ip and from == int(link["port"]):
		return
	if link["friends"].size() > 40:
		link["friends"].clear()
	link["friends"][[ip, from]] = true
	if link["ways"].size() < MAX_WAYS * 2:
		link["ways"][[ip, from]] = true


func _set_path(link: Dictionary, path: Array) -> void:
	link["path"] = path
	_mutex.lock()
	if path.is_empty():
		_direct.erase(link["port"])
	else:
		_direct[link["port"]] = true
	_mutex.unlock()


func _send(socket: PacketPeerUDP, ip: String, port: int, data: PackedByteArray) -> void:
	socket.set_dest_address(ip, port)
	socket.put_packet(data)


func _message(link: Dictionary, kind: String, body: PackedByteArray, crypto: Crypto) -> PackedByteArray:
	link["sent"] = int(link["sent"]) + 1
	var head := (MAGIC + kind + String(link["role"])).to_ascii_buffer()
	head.append_array(_big_endian(link["sent"], 8))
	head.append_array(body)
	return head + _proof(link["pair"], head, crypto)


func _proof(key: PackedByteArray, data: PackedByteArray, crypto: Crypto) -> PackedByteArray:
	return crypto.hmac_digest(HashingContext.HASH_SHA256, key, data).slice(0, PROOF_BYTES)


static func _number(bytes: PackedByteArray) -> int:
	var value := 0
	for byte in bytes:
		value = (value << 8) | byte
	return value


func _punch(link: Dictionary, crypto: Crypto) -> void:
	"""Ausweis: Kennung, Rolle, Zaehler, Pruefwert. Der Schluessel selbst geht nie ueber die Leitung."""
	link["count"] = int(link["count"]) + 1
	var head := (MAGIC + String(link["role"])).to_ascii_buffer()
	head.append_array(_big_endian(link["count"], 8))
	var signed := head + _big_endian(link["port"], 2)
	_send(link["outer"], _relay_ip, link["port"], head + crypto.hmac_digest(HashingContext.HASH_SHA256, link["key"], signed).slice(0, PROOF_BYTES))


static func _big_endian(value: int, size: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	for i in size:
		bytes.append((value >> (8 * (size - 1 - i))) & 0xFF)
	return bytes
