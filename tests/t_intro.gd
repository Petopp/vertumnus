extends Node

var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _input(event: InputEvent) -> void:
	# Zeigt, ob jemand im sichtbaren Testfenster tippt oder klickt und das Intro so vorzeitig beendet
	if event is InputEventKey or event is InputEventMouseButton:
		print("T EINGABE %s, gedrueckt %s, bei %.2f s" % [event.get_class(), event.is_pressed(), Time.get_ticks_msec() / 1000.0])


func _check(label: String, ok: bool) -> void:
	if not ok:
		failures += 1
	print("T ", "ok " if ok else "FEHLER ", label)


func _until(condition: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return condition.call()


func _new_main() -> Node:
	var main: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	return main


func _at_menu(main: Node) -> bool:
	return main.get_node_or_null("Startintro") == null and main.get_node_or_null("Hauptmenue") != null


func _shot(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	var image := get_viewport().get_texture().get_image()
	var out := OS.get_environment("EE_INTRO_SHOTS")
	_check("Fensteraufnahme " + filename, not image.is_empty() and image.save_png(out.path_join(filename)) == OK)


func _skip_key() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _skip_click(button: Button) -> void:
	var position := button.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = position
		event.global_position = position
		get_viewport().push_input(event, true)


func _measure_playback(player: VideoStreamPlayer) -> void:
	var started := Time.get_ticks_usec()
	var previous_frame := started
	var first_position := player.stream_position
	var frames: Array[float] = []
	var long_frames := 0
	while Time.get_ticks_usec() - started < 6000000 and player.is_playing():
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - previous_frame) / 1000.0
		previous_frame = now
		frames.append(ms)
		if ms > 50.0:
			long_frames += 1
	frames.sort()
	if not frames.is_empty():
		print("T MESSUNG Intro in 6 s: %d Bilder, P95 %.1f ms, P99 %.1f ms, %d über 50 ms, Video %.2f s vorgerückt" % [
			frames.size(), frames[floori((frames.size() - 1) * 0.95)], frames[floori((frames.size() - 1) * 0.99)],
			long_frames, player.stream_position - first_position])


func _run() -> void:
	_check("Sichtbares Spielfenster", DisplayServer.get_name() != "headless")
	Loc.load_language("de")
	var started := Time.get_ticks_msec()
	var main := _new_main()
	var intro = main.get_node_or_null("Startintro")
	_check("Beim Programmstart spielt das Video vor dem Hauptmenü",
		is_instance_valid(intro) and intro.player.is_playing() and main.get_node_or_null("Hauptmenue") == null)
	_check("Intro-Decodierung hat die ersten Sekunden erreicht", await _until(
		func(): return is_instance_valid(intro) and intro.player.stream_position >= 2.0, 5.0))
	await _shot("startintro_flusstal.png")
	if is_instance_valid(intro):
		await _measure_playback(intro.player)
	_check("Titelkarte erreicht", await _until(
		func(): return is_instance_valid(intro) and intro.player.stream_position >= 22.0, 30.0))
	await _shot("startintro_titel.png")
	_check("Nach dem Video öffnet sich das Hauptmenü", await _until(func(): return _at_menu(main), 10.0))
	print("T MESSUNG Intro bis Hauptmenü: %.2f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	await _shot("startintro_hauptmenue.png")
	main.queue_free()
	await get_tree().process_frame

	main = _new_main()
	intro = main.get_node_or_null("Startintro")
	_check("Intro kann per Tastatur übersprungen werden", is_instance_valid(intro))
	_skip_key()
	_check("Escape öffnet das Hauptmenü", await _until(func(): return _at_menu(main), 2.0))
	main.queue_free()
	await get_tree().process_frame

	main = _new_main()
	intro = main.get_node_or_null("Startintro")
	await get_tree().process_frame
	_check("Überspringen-Schaltfläche sichtbar",
		is_instance_valid(intro) and intro.skip_button.is_visible_in_tree() and intro.skip_button.text == "Überspringen")
	if is_instance_valid(intro):
		_skip_click(intro.skip_button)
	_check("Klick öffnet das Hauptmenü", await _until(func(): return _at_menu(main), 2.0))
	main.show_view("mp")
	await get_tree().process_frame
	main.show_view("start")
	await get_tree().process_frame
	_check("Menüwechsel startet das Intro nicht erneut", _at_menu(main))

	# Jede Sprache bekommt ihr eigenes Video, eine unbekannte das englische
	for entry in [["de", ""], ["en", "_en"], ["es", "_es"], ["fr", "_fr"], ["pt", "_en"]]:
		var video: VideoStream = main._load_startup_intro(entry[0])
		_check("Intro fuer Sprache " + entry[0], video != null and video.resource_path == "res://assets/intro/vertumnus_startintro%s.ogv" % entry[1])
	main.queue_free()
	await get_tree().process_frame
	for language in ["en", "es", "fr"]:
		Loc.load_language(language)
		main = _new_main()
		intro = main.get_node_or_null("Startintro")
		_check("Video laeuft in " + language, is_instance_valid(intro) and intro.stream.resource_path.ends_with("_%s.ogv" % language)
			and await _until(func(): return intro.player.stream_position >= 1.0, 5.0))
		main.queue_free()
		await get_tree().process_frame
	Loc.load_language("de")

	print("T Fehler gesamt ", failures)
	QuitGuard.shutdown(failures)
