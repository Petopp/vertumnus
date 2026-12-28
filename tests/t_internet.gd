extends Node
# Internetpartie ueber den Vermittler, bedient ueber die Knoepfe des Menues (python3 tests/run.py internet menue).
# Laeuft als Autoload, damit der Test Menue, Lobby und Partie ueberlebt. EE_ROLLE=host oder gast, EE_SIGNALE = Ordner fuer
# Absprachen zwischen beiden Prozessen (dort steht auch der Code), EE_VERMITTLER = Adresse des Testvermittlers.
# Ablauf: Gastgeber eroeffnet, Gast probiert Fehlerfaelle, tritt mit Code bei, Partie laeuft, der Vermittler trennt
# einmal die Steuerverbindung des Gastgebers, Gast verlaesst die Partie und steigt mit demselben Code wieder ein.

var bad := 0
var role := OS.get_environment("EE_ROLLE")
var folder := OS.get_environment("EE_SIGNALE")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _wait(1.0)
	Net.relay_address = OS.get_environment("EE_VERMITTLER")
	Net.relay.trusted = X509Certificate.new()
	Net.relay.trusted.load(OS.get_environment("EE_ZERTIFIKAT"))
	if role == "host":
		await _host()
	else:
		await _guest()
	print("T Fehler gesamt ", bad)
	QuitGuard.shutdown()


func _check(label: String, ok: bool, extra: Variant = "") -> void:
	bad += 0 if ok else 1
	print("T ", "ok    " if ok else "FEHLER", " [", role, "] ", label, " ", str(extra))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if test.call():
			return true
		await _wait(0.1)
	return test.call()


func _signal(key: String, text: String = "da") -> void:
	var file := FileAccess.open(folder.path_join(key + ".neu"), FileAccess.WRITE)
	file.store_string(text)
	file.close()
	DirAccess.rename_absolute(folder.path_join(key + ".neu"), folder.path_join(key))


func _expect(key: String, seconds: float) -> String:
	var path := folder.path_join(key)
	if not await _until(func(): return FileAccess.file_exists(path), seconds):
		_check("Gegenseite meldet " + key, false)
		return ""
	return FileAccess.get_file_as_string(path)


func _main() -> Node:
	return get_tree().current_scene


func _menu(page: String) -> bool:
	return _main().menu != null and _main().menu.page == page


func _world_ready() -> bool:
	return _main().world != null and _main().world.setup_done and _main().world.entities.size() >= 8


func _press(key: String) -> void:
	_main().menu.buttons[key].pressed.emit()


func _guest_ready() -> bool:
	# Verbunden allein genuegt nicht: Bis zur Anmeldung des Gastes ginge es schon gegen den Computergegner los,
	# und die Anmeldung braeche den Countdown wieder ab
	return Net.slots.any(func(slot): return String(slot["state"]) == "human" and int(slot["id"]) != 1 and bool(slot["ready"]))


func _host() -> void:
	var rejoined := [0]
	Net.player_rejoined.connect(func(_pid): rejoined[0] += 1)
	_press("mp")
	# Vermittler nicht da: verstaendliche Meldung, zurueck im Menue
	_press("relay")
	_main().menu.relay_edit.text = "keine adresse/hier"
	_press("save_relay")
	_check("ungueltiger Vermittler abgelehnt", _menu("relay") and _main().menu.status_label.visible)
	_main().menu.relay_edit.text = "127.0.0.1:9"
	_press("save_relay")
	_press("host_net")
	_check("kein Vermittler: Menue mit Meldung", await _until(func(): return _menu("mp") and not Net.in_lan() and _main().menu.status_label.text.contains("127.0.0.1:9"), 15.0), _main().menu.status_label.text if _main().menu != null else "")
	Net.relay_address = OS.get_environment("EE_VERMITTLER")
	_press("host_net")
	_check("Lobby offen", await _until(func(): return _main().lobby != null and Net.in_lan(), 10.0))
	_check("Code da", await _until(func(): return Net.relay.code.length() == 6, 10.0))
	var code: String = Net.relay.code
	await _wait(0.3)
	var table: Node = _main().lobby.slot_table
	_check("Code in der Lobby, Kopierknopf sichtbar", table.address.text.contains(Net.show_code(code)) and table.copy_button.visible, table.address.text.replace(Net.show_code(code), "***"))
	_signal("code", code)
	_check("Gast in der Lobby und bereit", await _until(func(): return _guest_ready() and Net.start_problem() == "", 90.0), Net.start_problem())
	Net.start_game()
	_check("Partie laeuft", await _until(_world_ready, 120.0))
	await _expect("im_spiel", 90.0)
	_check("Vermittler trennt einmal, Gastgeber meldet sich zurueck", await _until(func(): return FileAccess.file_exists(folder.path_join("getrennt")), 60.0)
		and await _until(func(): return Net.relay_up, 20.0) and Net.relay.code == code)
	_check("Gast noch verbunden", Net.multiplayer.get_peers().size() == 1)
	_signal("wieder_verbunden")
	_check("Wiedereinstieg angekommen", await _until(func(): return rejoined[0] == 1, 90.0))
	await _expect("fertig", 90.0)
	Net.leave_session()
	_check("Vermittler abgemeldet", Net.relay.code == "" and not Net.internet)
	await _wait(1.5)


func _enter(code: String) -> void:
	if not _menu("join_net"):
		if not _menu("mp"):
			_press("mp")
		_press("join_net")
	_main().menu.code_edit.text = code
	_press("connect_net")


func _guest() -> void:
	var code := await _expect("code", 60.0)
	_enter("12")
	_check("zu kurzer Code: Hinweis", _menu("join_net") and _main().menu.status_label.visible and not Net.internet)
	_enter("222222")
	_check("falscher Code: Meldung", await _until(func(): return not Net.internet and _menu("join_net") and _main().menu.status_label.text == Net.relay_problem("unknown"), 15.0), _main().menu.status_label.text if _main().menu != null else "")
	# Suche abbrechen
	_enter(code)
	_main().menu._go_back()
	await _wait(1.5)
	_check("Abbrechen: zurueck in der Auswahl, keine Verbindung", _menu("mp") and not Net.in_lan() and not Net.internet and Net.slots.size() == 8)
	# Kleinbuchstaben und Strich sind erlaubt
	_enter(Net.show_code(code).to_lower())
	_check("Beitritt mit Code", await _until(func(): return Net.my_slot() >= 0 and Net.in_lan() and _main().lobby != null, 45.0), Net.pending_notice)
	var table: Node = _main().lobby.slot_table
	_check("Gast sieht keinen Kopierknopf", not table.copy_button.visible)
	Net.request_slot(Net.my_slot(), "ready", true)
	_check("Partie laeuft", await _until(_world_ready, 150.0))
	var pid: int = Net.my_pid()
	_signal("im_spiel")
	await _expect("wieder_verbunden", 120.0)
	await _wait(2.0)
	Net.leave_session()
	_check("Partie verlassen", await _until(func(): return _main().menu != null and not Net.in_lan(), 10.0))
	await _wait(2.0)
	_check("Code ist noch eingetragen", Net.saved_code == code)
	_enter(Net.saved_code)
	_check("Wiedereinstieg mit demselben Code", await _until(func(): return Net.in_game and _world_ready(), 120.0), Net.pending_notice)
	_check("altes Volk behalten", Net.my_pid() == pid)
	var gen: int = _main().world.snap_seen_gen if _main().world != null else 0
	await _wait(3.0)
	_check("neue Zustaende kommen an", _main().world != null and _main().world.snap_seen_gen > gen)
	_signal("fertig")
	_check("Gastgeber beendet: Meldung", await _until(func(): return _main().menu != null and not Net.in_lan(), 60.0))
