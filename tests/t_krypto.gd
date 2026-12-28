extends SceneTree
# Verschluesselung der Internetpartien ohne Spiel (python3 tests/run.py krypto, gesteuert von krypto_pruefen.py).
# Benutzt die echten Dateien scripts/net/relay_client.gd und relay_tunnel.gd in einem leeren Projekt.
#   -- zertifikate ORDNER     Testzertifikate anlegen
#   -- pruefen ORDNER

const Client := preload("res://scripts/net/relay_client.gd")
const SECRET := "GEHEIM-Spielername"
var bad := 0
var folder := ""
var direct := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[1]
	if args[0] == "zertifikate":
		_make("gut", "localhost", "20491231235959")
		_make("abgelaufen", "localhost", "20210101000000")
		_make("fremder_name", "woanders.example", "20491231235959")
		quit()
	else:
		_run.call_deferred()


func _make(label: String, common: String, until: String) -> void:
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	key.save(folder.path_join(label + ".key"))
	crypto.generate_self_signed_certificate(key, "CN=%s,O=Test,C=DE" % common, "20200101000000", until).save(folder.path_join(label + ".crt"))


func _check(label: String, ok: bool, extra: Variant = "") -> void:
	bad += 0 if ok else 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", str(extra))


func _client(cert: String) -> Node:
	var client := Client.new()
	if cert != "":
		client.trusted = X509Certificate.new()
		client.trusted.load(folder.path_join(cert + ".crt"))
	client.direct = direct
	root.add_child(client)
	return client


func _until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if test.call():
			return true
		await process_frame
	return test.call()


func _host(address: String, cert: String) -> Dictionary:
	var result := {"client": _client(cert), "why": "", "code": "", "peer": ENetMultiplayerPeer.new()}
	var peer: ENetMultiplayerPeer = result["peer"]
	peer.set_bind_ip("127.0.0.1")
	peer.create_server(0, 7)
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	result["client"].failed.connect(func(why): result["why"] = why)
	result["client"].room_opened.connect(func(code): result["code"] = code)
	result["client"].open_room(address, "A", peer.host.get_local_port(), Client.secure_host(peer.host))
	await _until(func(): return result["why"] != "" or result["code"] != "", 12.0)
	return result


func _guest(address: String, cert: String, code: String) -> Dictionary:
	var result := {"client": _client(cert), "why": "", "peer": null}
	result["client"].failed.connect(func(why): result["why"] = why)
	result["client"].ticket_received.connect(func(port, certificate):
		var peer := ENetMultiplayerPeer.new()
		peer.create_client("127.0.0.1", port)
		Client.secure_guest(peer.host, certificate)
		peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
		result["peer"] = peer)
	result["client"].join_room(address, "A", code)
	await _until(func(): return result["why"] != "" or result["peer"] != null, 12.0)
	return result


func _status(peer: ENetMultiplayerPeer) -> int:
	if peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		peer.poll()
	return peer.get_connection_status()


func _echo_test(server: ENetMultiplayerPeer, guest: ENetMultiplayerPeer, amount: int) -> int:
	"""amount zuverlaessige Nachrichten zum Gast; liefert, wie viele ankamen."""
	server.set_target_peer(0)
	server.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	for i in amount:
		server.put_packet((SECRET + str(i)).repeat(20).to_utf8_buffer())
	var got := [0]
	await _until(func():
		_status(server)
		_status(guest)
		while guest.get_available_packet_count() > 0:
			guest.get_packet()
			got[0] += 1
		return got[0] >= amount, 8.0)
	return got[0]


func _signal_file(label: String) -> void:
	FileAccess.open(folder.path_join(label), FileAccess.WRITE).store_string("da")


func _direct_part() -> void:
	"""Direkte Verbindung am Vermittler 28215 mit Adressdienst; krypto_pruefen.py zaehlt, was dort noch ankommt."""
	direct = true
	var host := await _host("localhost:28215", "gut")
	var guest := await _guest("localhost:28215", "gut", host["code"])
	var server: ENetMultiplayerPeer = host["peer"]
	var peer: ENetMultiplayerPeer = guest["peer"]
	var pump := func(): _status(server); _status(peer)
	var both := func() -> bool:
		pump.call()
		return host["client"].direct_ways() == [1, 1] and guest["client"].direct_ways() == [1, 1]
	var here := [0, 0]
	server.peer_connected.connect(func(_id): here[0] += 1)
	server.peer_disconnected.connect(func(_id): here[1] += 1)
	_check("direkt: Weg gefunden", await _until(both, 8.0) and await _until(func(): pump.call(); return here[0] == 1, 8.0), [host["client"].direct_ways(), guest["client"].direct_ways()])
	_signal_file("direkt_an")
	await create_timer(0.3).timeout
	var got := await _echo_test(server, peer, 200)
	_check("direkt: Nachrichten kommen an", got == 200, got)
	_signal_file("direkt_aus")
	host["client"].block_direct(true)
	var start := Time.get_ticks_msec()
	_check("direkt gestoert: zurueck zum Vermittler", await _until(func(): pump.call(); return guest["client"].direct_ways() == [0, 1] and host["client"].direct_ways() == [0, 1], 5.0), "%d ms" % (Time.get_ticks_msec() - start))
	got = await _echo_test(server, peer, 200)
	_check("ueber den Vermittler geht es weiter", got == 200 and here[1] == 0, got)
	host["client"].block_direct(false)
	_check("direkter Weg kommt von selbst wieder", await _until(both, 8.0))
	_signal_file("vermittler_weg")
	await create_timer(1.5).timeout
	got = await _echo_test(server, peer, 200)
	_check("Vermittler ausgefallen: direkte Partie laeuft weiter", got == 200 and here[1] == 0, [got, here[1], host["client"].direct_ways()])
	for entry in [host, guest]:
		entry["peer"].close()
		entry["client"].close()


func _run() -> void:
	# Anmeldung: nur mit gueltigem Zertifikat, nie unverschluesselt
	for entry in [["abgelaufenes Zertifikat", "localhost:28211", "abgelaufen"], ["Zertifikat fuer anderen Namen", "localhost:28212", "fremder_name"],
			["unbekannter Aussteller", "localhost:28210", ""], ["Vermittler ohne TLS", "localhost:28213", ""]]:
		var refused := await _host(entry[1], entry[2])
		_check(entry[0] + ": abgelehnt", refused["why"] == "insecure" and refused["code"] == "", refused["why"])
		refused["client"].queue_free()
		refused["peer"].close()
	var absent := await _host("localhost:9", "gut")
	_check("kein Vermittler: nicht erreichbar statt unsicher", absent["why"] == "unreachable", absent["why"])
	absent["client"].queue_free()
	absent["peer"].close()
	# Partie ueber den mitgeschnittenen Weg (28220 -> 28210)
	var host := await _host("localhost:28220", "gut")
	_check("Raum ueber TLS", host["code"].length() == 6, host["why"])
	var server: ENetMultiplayerPeer = host["peer"]
	var left := [0]
	# Der Gast gilt einen Augenblick frueher als verbunden als beim Gastgeber; ein Rundruf dazwischen liesse ihn aus
	var here := [0]
	server.peer_connected.connect(func(_id): here[0] += 1)
	server.peer_disconnected.connect(func(_id): left[0] += 1)
	FileAccess.open(folder.path_join("code"), FileAccess.WRITE).store_string(host["code"])
	var guests := []
	for i in 2:
		guests.append(await _guest("localhost:28220", "gut", host["code"]))
	_check("zwei Gaeste verschluesselt verbunden", await _until(func():
		_status(server)
		var linked := 0
		for guest in guests:
			linked += int(guest["peer"] != null and _status(guest["peer"]) == MultiplayerPeer.CONNECTION_CONNECTED)
		return linked == 2 and here[0] == 2, 10.0))
	# Zuverlaessige Nachricht groesser als ein Paket, dazu viele kleine
	var big := SECRET.repeat(3000).to_utf8_buffer()
	server.set_target_peer(0)
	server.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	server.put_packet(big)
	for i in 300:
		server.put_packet((SECRET + str(i)).to_utf8_buffer())
	var got := [0, 0]
	var whole := [false, false]
	await _until(func():
		_status(server)
		for i in 2:
			var peer: ENetMultiplayerPeer = guests[i]["peer"]
			_status(peer)
			while peer.get_available_packet_count() > 0:
				whole[i] = peer.get_packet() == big or whole[i]
				got[i] += 1
		return got == [301, 301], 10.0)
	_check("alle Nachrichten vollstaendig angekommen", got == [301, 301] and whole == [true, true], got)
	# Abmeldung kommt trotz des Weiterleiters noch an
	guests[0]["peer"].close()
	guests[0]["client"].close()
	_check("Abmeldung kommt beim Gastgeber an", await _until(func():
		_status(server)
		_status(guests[1]["peer"])
		return left[0] == 1, 3.0))
	# Vertauschtes Zertifikat der Partie: Vermittler 28214 schickt jedem Gast ein fremdes
	var other := await _host("localhost:28214", "gut")
	var fooled := await _guest("localhost:28214", "gut", other["code"])
	var linked := [false]
	await _until(func():
		_status(other["peer"])
		linked[0] = linked[0] or _status(fooled["peer"]) == MultiplayerPeer.CONNECTION_CONNECTED
		return linked[0], 5.0)
	_check("vertauschtes Zertifikat der Partie: keine Verbindung", not linked[0])
	await _direct_part()
	for entry in [host, other, guests[1], fooled]:
		entry["peer"].close()
		entry["client"].close()
	await create_timer(0.8).timeout
	_check("Weiterleiter beendet", [host, other, guests[0], guests[1], fooled].all(func(entry): return entry["client"]._ending.is_empty() and entry["client"]._tunnel == null))
	print("T Fehler gesamt ", bad)
	quit()
