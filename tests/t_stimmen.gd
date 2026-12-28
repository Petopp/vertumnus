extends Node

const Options := preload("res://scripts/ui/options_menu.gd")
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	if not ok:
		failures += 1
	print("T ", "ok " if ok else "FEHLER ", label)


func _speech_is(language: String, role: String, action: String) -> bool:
	var player := AudioManager.voice_player
	var prefix := "%s%s/%s/%s_" % [AudioManager.UNIT_VOICE_DIR, language, role, action]
	return player.playing and player.stream != null and player.stream.resource_path.begins_with(prefix)


func _shot(file: String) -> void:
	var out := OS.get_environment("EE_VOICE_SHOTS")
	if out.is_empty():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	var captured := get_viewport().get_texture().get_image()
	_check("Fensteraufnahme " + file, not captured.is_empty() and captured.save_png(out.path_join(file)) == OK)


func _click(control: Control) -> void:
	var position := control.get_global_rect().get_center()
	var hover := InputEventMouseMotion.new()
	hover.position = position
	hover.global_position = position
	get_viewport().push_input(hover, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.global_position = position
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _run() -> void:
	_check("Sichtbares Spielfenster", DisplayServer.get_name() != "headless")
	Settings.set_value("muted", false)
	Settings.set_value("voice", 0.8)
	Settings.apply_audio()
	Loc.load_language("de")
	var main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	var until := Time.get_ticks_msec() + 120000
	while (main.world == null or not main.world.setup_done or is_instance_valid(main.loading_notice)) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	var world: GameWorld = main.world
	_check("Partie aufgebaut", is_instance_valid(world) and world.setup_done)
	if not is_instance_valid(world) or not world.setup_done:
		QuitGuard.shutdown(1)
		return

	var me := world.local_id
	var home := world._player_center(me)
	var citizen := world._create_unit("citizen", me, home + Vector3(7, 0, 0))
	var soldier := world._create_unit("short_sword", me, home + Vector3(4, 0, 0))
	# Je ein Buerger und eine Buergerin, ein Soldat und eine Soldatin
	const MV := preload("res://scripts/game/model_visual.gd")
	var people := {}
	for type_id in ["citizen", "marine"]:
		var row := 4 if type_id == "citizen" else 6
		for k in 6:
			var id := world._create_unit(type_id, me, home + Vector3(5 + k, 0, row))
			var woman := MV.is_woman(type_id, id)
			people[("civ" if woman else "civm") if type_id == "citizen" else ("milw" if woman else "mil")] = id
	_check("Mann und Frau bei Bürgern und Soldaten vorhanden", people.size() == 4)
	for role in ["milw", "civ"]:
		if not people.has(role):
			continue
		var shown: Node = world.entity_visuals[people[role]]["root"]
		var model: Node = shown.get("model_root")
		_check("Figur ist eine Frau: " + role, model != null and model.scene_file_path.get_basename().ends_with("w"))
	var citizen_role := "civ" if MV.is_woman("citizen", citizen) else "civm"
	_check("Zivile und militärische Testeinheit", world.entities.has(citizen) and world.entities.has(soldier))
	var total := 0
	for language in ["de", "en", "es", "fr"]:
		Loc.load_language(language)
		world.players[me]["civ"] = "classical_greece"
		world.players[me]["epoch"] = 1
		world._order_move([citizen], home + Vector3(9, 0, 0))
		_check(language + " Bewegung einer zivilen Einheit in der Frühzeit", _speech_is(language, citizen_role, "move"))
		world.players[me]["civ"] = "germany"
		world.players[me]["epoch"] = 15
		world._order_attack_move([soldier], home + Vector3(12, 0, 0))
		_check(language + " Angriffsbewegung einer militärischen Einheit im späten Zeitalter", _speech_is(language, "mil", "attack"))
		for role in people:
			world._play_order_sound([people[role]], "move")
			_check(language + " passende Stimme " + role, _speech_is(language, role, "move"))
		await get_tree().create_timer(0.25).timeout
		_check(language + " Audio wird abgespielt", AudioManager.voice_player.get_playback_position() > 0.0)

		for role in AudioManager.UNIT_VOICE_ACTIONS:
			for action in AudioManager.UNIT_VOICE_ACTIONS[role]:
				for take in range(1, AudioManager.UNIT_VOICE_VARIANTS + 1):
					var path := "%s%s/%s/%s_%02d.mp3" % [AudioManager.UNIT_VOICE_DIR, language, role, action, take]
					var clip := AudioManager._stream(path)
					if clip != null and clip.get_length() > 0.0:
						total += 1
	_check("Alle 480 MP3-Clips in Godot ladbar", total == 480)

	# Feste Testfolge mit eigenem Zufallsgenerator. Der Spielstand benutzt ihn nicht.
	AudioManager.voice_random.seed = 2701
	for role in people:
		var previous := ""
		var heard := {}
		var repeated := false
		for i in 80:
			world._play_order_sound([people[role]], "select")
			var path: String = AudioManager.voice_player.stream.resource_path
			repeated = repeated or path == previous
			heard[path] = true
			previous = path
		_check("Sechs zufällige Varianten ohne direkte Wiederholung: " + role, heard.size() == 6 and not repeated)

	Loc.load_language("de")
	await _shot("stimmen_spiel.png")
	var options := Options.new()
	add_child(options)
	var slider: HSlider = options.volume_sliders["voice"]
	var tab := slider.get_parent() as Node
	while tab != null and not (tab.get_parent() is TabContainer):
		tab = tab.get_parent()
	var tabs := tab.get_parent() as TabContainer
	tabs.current_tab = tab.get_index()
	var music_volume := AudioManager.music_player.volume_db
	world._play_order_sound([citizen], "select")
	var previous_volume := AudioManager.voice_player.volume_db
	slider.value = 25.0
	_check("Sprachregler wirkt auf laufenden Clip", AudioManager.voice_player.volume_db < previous_volume)
	slider.value = 0.0
	world._play_order_sound([soldier], "attack")
	_check("0 Prozent stoppt und unterdrückt Stimmen", not AudioManager.voice_player.playing)
	_check("Musiklautstärke bleibt gleich", is_equal_approx(music_volume, AudioManager.music_player.volume_db))
	slider.value = 80.0
	await get_tree().process_frame
	for node in tab.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == Loc.t("options_test_sound"):
			_click(button)
			break
	await get_tree().create_timer(0.95).timeout
	_check("Ton testen verwendet die gewählte Spielsprache", _speech_is("de", "mil", "select"))
	Settings.set_value("muted", true)
	_check("Stumm stoppt Stimmen", not AudioManager.voice_player.playing)
	Settings.set_value("muted", false)
	await _shot("stimmen_einstellungen.png")

	print("T Fehler gesamt ", failures)
	QuitGuard.shutdown(failures)
