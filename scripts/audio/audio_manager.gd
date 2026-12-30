extends Node

const MUSIC_DIR := "res://assets/music/"

const UNIT_VOICE_DIR := "res://assets/unit_voices/"
const UNIT_VOICE_VARIANTS := 6
# civ = Buergerin, civm = Buerger, mil = Soldat, milw = Soldatin
const UNIT_VOICE_ACTIONS := {
	"civ": ["select", "move", "build", "wood", "food", "mine", "hunt"],
	"civm": ["select", "move", "build", "wood", "food", "mine", "hunt"],
	"mil": ["select", "move", "attack"],
	"milw": ["select", "move", "attack"],
}

const MAX_3D_SOUNDS := 24
var playing_3d := 0
var cache: Dictionary = {}
var ui_players: Array[AudioStreamPlayer] = []
var music_player: AudioStreamPlayer
var ambient_player: AudioStreamPlayer
var voice_player: AudioStreamPlayer
var voice_random := RandomNumberGenerator.new()
var last_voice_variant: Dictionary = {}
var work_voices: Dictionary = {}
var spoken := 0
var current_music := ""
var current_ambient := ""
var current_music_volume_db := -14.0
var current_ambient_volume_db := -24.0
# Spielmusik je Epoche (data/music.json); fehlende Dateien werden uebersprungen
var music_group := ""
var playlist: Array = []
var playlist_index := 0


func _notification(what: int) -> void:
	# Programmende (auch get_tree().quit() ohne Sicherheitsabfrage): laufende Musik und Klaenge freigeben,
	# sonst haelt der Audioserver die MP3-/OGG-Wiedergabe fest ("ObjectDB instances leaked at exit").
	# Die Fensteranfrage oeffnet erst den Bestaetigungsdialog und kann abgebrochen werden.
	if what == NOTIFICATION_PREDELETE:
		release_all()


func release_all() -> void:
	for player in find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	for player in find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
		player.stream = null
	cache.clear()


func _exit_tree() -> void:
	release_all()


func _ready() -> void:
	# Viele Treffer gleichzeitig sollen nicht uebersteuern
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for _i in range(10):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		ui_players.append(player)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Master"
	music_player.volume_db = -14.0
	add_child(music_player)
	ambient_player = AudioStreamPlayer.new()
	ambient_player.bus = "Master"
	ambient_player.volume_db = -24.0
	add_child(ambient_player)
	voice_player = AudioStreamPlayer.new()
	add_child(voice_player)
	music_player.finished.connect(_next_track)
	Settings.changed.connect(refresh_volumes)
	Loc.language_changed.connect(voice_player.stop)
	if _debug():
		print("AUDIO DEVICE=", AudioServer.get_output_device())
		print("AUDIO DEVICES=", AudioServer.get_output_device_list())


func _stream(path: String) -> AudioStream:
	if cache.has(path):
		return cache[path]
	if not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path)
	if stream != null:
		cache[path] = stream
	return stream


func _voice_enabled() -> bool:
	return not bool(Settings.get_value("muted")) and float(Settings.get_value("voice")) > 0.0


func play_unit_voice(civil: bool, action: String, woman: bool = false) -> void:
	if not _voice_enabled():
		return
	var language: String = Loc.current_language
	var role := ("civ" if woman else "civm") if civil else ("milw" if woman else "mil")
	# Fehlen Aufnahmen einer Stimme, spricht die andere Stimme derselben Rolle
	if not ResourceLoader.exists("%s%s/%s/select_01.mp3" % [UNIT_VOICE_DIR, language, role]):
		role = "civ" if civil else "mil"
	if civil and _play_work_voice(language, role, action):
		return
	var spoken_action := action if action in UNIT_VOICE_ACTIONS[role] else "move"
	var key := "%s%s/%s/%s" % [UNIT_VOICE_DIR, language, role, spoken_action]
	var previous: int = last_voice_variant.get(key, 0)
	# Unter den anderen Varianten gleichverteilt wählen.
	var variant := voice_random.randi_range(1, UNIT_VOICE_VARIANTS - int(previous > 0))
	if previous > 0 and variant >= previous:
		variant += 1
	var stream := _stream("%s_%02d.mp3" % [key, variant])
	if stream == null:
		return
	last_voice_variant[key] = variant
	_speak(stream)


func _speak(stream: AudioStream, from: float = 0.0, until: float = 0.0) -> void:
	"""Eine Stimme zur Zeit, damit schnelle Befehle nicht durcheinanderrufen. until: hier endet der Spruch in einer langen Aufnahme."""
	voice_player.stream = stream
	voice_player.volume_db = Settings.volume_db("master") + Settings.volume_db("voice") + 3.0
	voice_player.play(from)
	spoken += 1
	if until > from:
		get_tree().create_timer(until - from).timeout.connect(_hush.bind(spoken))


func _hush(number: int) -> void:
	if number == spoken and voice_player != null:
		voice_player.stop()


func _play_work_voice(language: String, role: String, action: String) -> bool:
	"""Sprueche der Arbeiter: je Stimme eine Aufnahme, darin liegen alle hintereinander (tools/arbeiterstimmen.py)."""
	if work_voices.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/worker_voices.json"))
		work_voices = parsed if parsed is Dictionary else {"": {}}
	var spans: Array = work_voices.get(language, {}).get(role, {}).get(action, [])
	if spans.is_empty():
		return false
	var stream := _stream("%s%s/%s/work.mp3" % [UNIT_VOICE_DIR, language, role])
	if stream == null:
		return false
	var key := "%s/%s/%s" % [language, role, action]
	var pick := voice_random.randi_range(0, spans.size() - 1)
	if last_voice_variant.get(key, -1) == pick:
		pick = (pick + 1) % spans.size()
	last_voice_variant[key] = pick
	_speak(stream, float(spans[pick][0]), float(spans[pick][1]))
	return true


# Geraeusche: Ereignis -> Dateien in data/sounds.json
const EFFECT_DIR := "res://assets/sounds_0ad/"
var effect_index: Dictionary = {}


func _pick(event: String) -> AudioStream:
	if effect_index.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/sounds.json"))
		effect_index = parsed if parsed is Dictionary else {"": []}
	var effects: Array = effect_index.get(event, [])
	if not effects.is_empty():
		var file := String(effects[randi() % effects.size()])
		var effect := _stream(file if file.begins_with("res://") else EFFECT_DIR + file)
		if effect != null:
			return effect
	return null


func play_ui(event: String, volume_db: float = 0.0) -> void:
	if bool(Settings.get_value("muted")):
		return
	var stream := _pick(event)
	if stream == null:
		if _debug():
			print("AUDIO MISSING ui ", event)
		return
	if _debug():
		print("AUDIO ui ", event, " ", stream.resource_path)
	var player: AudioStreamPlayer = null
	for candidate in ui_players:
		if not candidate.playing:
			player = candidate
			break
	if player == null:
		player = ui_players[0]
	player.stream = stream
	player.volume_db = Settings.volume_db("master") + Settings.volume_db("sfx") + volume_db
	player.pitch_scale = randf_range(0.96, 1.04)
	player.play()


# Ausgleich in Dezibel fuer Aufnahmen, die leiser oder lauter sind als die uebrigen
const EVENT_GAIN := {"arrow": 14.0, "sword": 6.0, "gun": -6.0, "tank_gun": 4.0, "gate_open": 12.0, "gate_close": 12.0,
	"drone_crash": 9.0, "drone_pop": 9.0, "drone_start": 5.0, "drone_dive": 4.0}


func play_3d(event: String, position: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if bool(Settings.get_value("muted")):
		return
	var stream := _pick(event)
	if stream == null:
		if _debug():
			print("AUDIO MISSING 3d ", event)
		return
	if _debug():
		print("AUDIO 3d ", event, " ", stream.resource_path)
	# In grossen Schlachten hoert man mehr ohnehin nicht heraus
	if playing_3d >= MAX_3D_SOUNDS and event != "nuke":
		return
	playing_3d += 1
	var player := AudioStreamPlayer3D.new()
	player.tree_exited.connect(func(): playing_3d -= 1)
	player.stream = stream
	player.volume_db = Settings.volume_db("master") + Settings.volume_db("sfx") + volume_db + float(EVENT_GAIN.get(event, 0.0))
	player.pitch_scale = pitch * randf_range(0.94, 1.06)
	# Die Kamera steht im Normalfall 48 Meter vom Geschehen entfernt; bis dorthin darf kaum etwas verloren gehen
	player.unit_size = 40.0
	player.max_distance = 240.0
	player.attenuation_filter_cutoff_hz = 20500.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(player)
	player.global_position = position
	player.play()
	player.finished.connect(player.queue_free)


func loop_3d(event: String, parent: Node3D, pitch: float = 1.0) -> AudioStreamPlayer3D:
	"""Dauerton an einem Ort, etwa summende Drohnen. Er gehoert dem Aufrufer und endet mit dessen Knoten."""
	var stream := _pick(event) as AudioStreamWAV
	if stream == null:
		return null
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.pitch_scale = pitch
	player.unit_size = 30.0
	player.max_distance = 160.0
	player.attenuation_filter_cutoff_hz = 20500.0
	player.volume_db = -80.0
	parent.add_child(player)
	player.play(randf() * stream.get_length())
	return player


func set_loop_volume(player: AudioStreamPlayer3D, volume_db: float) -> void:
	player.volume_db = -80.0 if bool(Settings.get_value("muted")) else Settings.volume_db("master") + Settings.volume_db("sfx") + volume_db


func play_epoch_music(epoch: int, volume_db: float = -10.0) -> void:
	var groups = JSON.parse_string(FileAccess.get_file_as_string("res://data/music.json"))
	if not groups is Array:
		play_music("battle_theme_a.mp3", volume_db)
		return
	for group in groups:
		if epoch > int(group["until"]):
			continue
		var name := String(group["name"])
		if name == music_group:
			return
		var found: Array = group["tracks"].filter(func(path): return ResourceLoader.exists(path))
		if found.is_empty():
			found = [MUSIC_DIR + "battle_theme_a.mp3"].filter(func(path): return ResourceLoader.exists(path))
		music_group = name
		if found == playlist and music_player.playing:
			return
		playlist = found
		playlist_index = randi() % maxi(1, playlist.size())
		current_music_volume_db = volume_db
		_start_track()
		return


func _start_track() -> void:
	if playlist.is_empty():
		return
	var path := String(playlist[playlist_index % playlist.size()])
	var stream: AudioStream = load(path)
	if stream == null:
		return
	if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis:
		# Bei mehreren Stuecken nicht wiederholen, damit das naechste folgt
		stream.loop = playlist.size() == 1
	music_player.stream = stream
	music_player.volume_db = Settings.volume_db("master") + Settings.volume_db("music") + current_music_volume_db
	music_player.play()
	current_music = path


func _next_track() -> void:
	if not playlist.is_empty():
		playlist_index = (playlist_index + 1) % playlist.size()
		_start_track()


func play_music(track: String, volume_db: float = -14.0) -> void:
	if current_music == track and music_player.playing:
		return
	playlist = []
	music_group = ""
	var path := MUSIC_DIR + track
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream == null:
		return
	if stream is AudioStreamMP3:
		stream.loop = true
		current_music_volume_db = volume_db
		if _debug():
			print("AUDIO music ", track, " ", stream.resource_path)
		music_player.stream = stream
		music_player.volume_db = Settings.volume_db("master") + Settings.volume_db("music") + volume_db
		music_player.play()
		current_music = track
		if _debug():
			print("AUDIO MUSIC PLAYING=", music_player.playing, " LEN=", stream.get_length(), " VOL=", music_player.volume_db)


func stop_music() -> void:
	playlist = []
	music_group = ""
	music_player.stop()
	current_music = ""


func play_ambient(track: String, volume_db: float = -24.0) -> void:
	if current_ambient == track and ambient_player.playing:
		return
	var path := EFFECT_DIR + track
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream == null:
		return
	if stream is AudioStreamWAV:
		if _debug():
			print("AUDIO ambient ", track, " ", stream.resource_path)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	ambient_player.stream = stream
	current_ambient_volume_db = volume_db
	ambient_player.volume_db = Settings.volume_db("master") + Settings.volume_db("ambient") + volume_db
	ambient_player.play()
	current_ambient = track
	if _debug():
		print("AUDIO AMBIENT PLAYING=", ambient_player.playing, " LEN=", stream.get_length(), " VOL=", ambient_player.volume_db)


func stop_ambient() -> void:
	ambient_player.stop()
	current_ambient = ""


func _debug() -> bool:
	return OS.get_cmdline_user_args().has("--audio-test")


func replay_current() -> void:
	if current_music != "":
		var track := current_music
		var volume := current_music_volume_db
		current_music = ""
		music_player.stop()
		play_music(track, volume)
	if current_ambient != "":
		var ambient := current_ambient
		var ambient_volume := current_ambient_volume_db
		current_ambient = ""
		ambient_player.stop()
		play_ambient(ambient, ambient_volume)


func test_sound() -> void:
	play_ui("select", 8.0)
	# Zum Vergleich auch eine Stimme
	await get_tree().create_timer(0.8).timeout
	play_unit_voice(false, "select")


func refresh_volumes() -> void:
	if music_player.playing:
		music_player.volume_db = Settings.volume_db("master") + Settings.volume_db("music") + current_music_volume_db
	if ambient_player.playing:
		ambient_player.volume_db = Settings.volume_db("master") + Settings.volume_db("ambient") + current_ambient_volume_db
	if voice_player.playing:
		if _voice_enabled():
			voice_player.volume_db = Settings.volume_db("master") + Settings.volume_db("voice") + 3.0
		else:
			voice_player.stop()


func toggle_mute() -> void:
	Settings.set_value("muted", not bool(Settings.get_value("muted")))
	Settings.apply_audio()
	Settings.save()
