extends RefCounted
## Laedt Modelle vorab im Hintergrund, eines nach dem anderen. Sonst stockt das Bild beim ersten Auftauchen eines Modells.
## Nur eine Hilfe fuer die Anzeige: Wird ein Modell gebraucht, bevor es bereit ist, laedt model_visual.gd es wie bisher sofort.

const ModelVisualScript := preload("res://scripts/game/model_visual.gd")
const LOOK_EVERY := 0.5
# So viele Millisekunden darf der Ladebildschirm hoechstens laenger dauern; im Mehrspieler warten andere mit
const FILL_ALONE := 60000
const FILL_LAN := 15000
# So viele Modelle laedt der Ladebildschirm gleichzeitig
var AT_ONCE := int(OS.get_environment("EE_ZUGLEICH")) if OS.has_environment("EE_ZUGLEICH") else 6

# Waehrend des Spiels: so viele Sekunden Ruhe nach jedem Modell, das nur auf Vorrat geladen wird
var REST := float(OS.get_environment("EE_RUHE")) if OS.has_environment("EE_RUHE") else 0.4

var w: GameWorld
var rest := 0.0
# Was bald gebraucht wird, kommt vor dem, was vielleicht gebraucht wird
var urgent: Array[String] = []
var later: Array[String] = []
var known := {}
var loading := ""
var look_wait := 0.0
# Spieler -> Epoche, fuer die der Vorrat schon bestellt ist
var stocked := {}
# So viel Speicher darf das Spiel fuer den Vorrat belegen; dringend Gebrauchtes laedt immer
var budget := 0.0
# Ohne Bild (Pruefungen) keinen Vorrat anlegen; EE_VORRAT=1 erzwingt ihn zum Messen
# Ohne Bild benutzt Godot 4.3 einen Ersatz fuer die Grafik, der beim Laden in mehreren Faeden Modelle beschaedigt
var threads := DisplayServer.get_name() != "headless"
var stock := DisplayServer.get_name() != "headless" or OS.get_environment("EE_VORRAT") == "1"


func _init(world: GameWorld) -> void:
	w = world
	# Ein Fuenftel des eingebauten Speichers, mindestens 1,2 und hoechstens 4 GB
	budget = clampf(float(OS.get_memory_info().get("physical", 0)) * 0.2, 1.2e9, 4.0e9)


func ready(path: String) -> bool:
	return ModelVisualScript._scenes.has(path)


func can_show(path: String) -> bool:
	"""Darf ein Gebaeude auf dieses Modell wechseln? Sonst wird es bestellt. Ohne Hintergrundladen immer."""
	if not threads or ready(path) or not ResourceLoader.exists(path):
		return true
	wish(path)
	return false


func wish(path: String, soon: bool = true) -> void:
	if path == "" or ready(path) or path == loading:
		return
	if known.has(path):
		# Aus "vielleicht" wird "bald"
		if soon and later.has(path):
			later.erase(path)
			urgent.append(path)
		return
	known[path] = true
	if soon:
		urgent.append(path)
	else:
		later.append(path)


func wish_building(type_id: String, owner: int, epoch: int = 0, soon: bool = true) -> void:
	wish(w._building_model(type_id, owner, epoch), soon)


func wish_unit(type_id: String, owner: int, epoch: int = 0, soon: bool = true) -> void:
	for woman in [false, true]:
		if type_id in w.LIKE_CITIZENS:
			for path in citizen_paths(ModelVisualScript.citizen_look(epoch if epoch > 0 else int(w.players.get(owner, {}).get("epoch", 1)), woman)):
				wish(path, soon)
		else:
			wish(ModelVisualScript.unit_model(type_id, woman), soon)


func citizen_paths(look: String) -> Array:
	var paths := ["res://assets/models/%s.gltf" % look]
	for task in ModelVisualScript.CITIZEN_TASKS:
		paths.append("res://assets/models/%s_%s.gltf" % [look, task])
	return paths.filter(func(path): return ResourceLoader.exists(path))


func citizen_ready(look: String) -> bool:
	var all := true
	for path in citizen_paths(look):
		if not can_show(path):
			all = false
	return all


static func fetch(path: String) -> PackedScene:
	"""Fertiges Modell uebernehmen, ohne load_threaded_get: Godot 4.3 meldet ein Modell schon als geladen, waehrend der
	Lade-Faden noch damit arbeitet. load_threaded_get loescht dann den Auftrag unter ihm weg, und das Programm stuerzt ab.
	load() nimmt dasselbe Modell, der Auftrag bleibt bis zum Programmende bestehen (ein kleiner Eintrag je Modell)."""
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		OS.delay_msec(1)
	return load(path) as PackedScene


func tick(delta: float) -> void:
	if not w.setup_done or not threads:
		return
	look_wait -= delta
	if look_wait <= 0.0:
		look_wait = LOOK_EVERY
		_look_ahead()
	if loading != "":
		var state := ResourceLoader.load_threaded_get_status(loading)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			var scene := fetch(loading)
			if scene != null and not ready(loading):
				ModelVisualScript._scenes[loading] = scene
		loading = ""
	rest -= delta
	if urgent.is_empty() and (rest > 0.0 or later.is_empty() or _used() > budget):
		return
	while loading == "" and not (urgent.is_empty() and later.is_empty()):
		var path: String = urgent.pop_front() if not urgent.is_empty() else later.pop_front()
		if ready(path) or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path) == OK:
			loading = path
			rest = REST


func _look_ahead() -> void:
	"""Was wird gerade ausgebildet, wer steigt gleich auf, was kann der eigene Spieler bauen?"""
	var rising := {}
	for entity: Dictionary in w.entities.values():
		for entry in entity.get("queue", []):
			var owner := int(entity["owner"])
			if entry == "epoch":
				rising[owner] = int(w.players.get(owner, {}).get("epoch", 1)) + 1
			elif not String(entry).begins_with("tech:"):
				wish_unit(String(entry), owner)
	if not rising.is_empty():
		for entity: Dictionary in w.entities.values():
			var owner := int(entity.get("owner", -1))
			if rising.has(owner) and String(entity.get("kind", "")) == "building":
				wish_building(String(entity["type"]), owner, rising[owner])
		for owner in rising:
			wish_unit("citizen", owner, rising[owner])
	if stock:
		_stock_up()


func _used() -> float:
	return Performance.get_monitor(Performance.MEMORY_STATIC) + Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)


func _epoch_of(pid: Variant) -> int:
	return int(w.players.get(pid, {}).get("epoch", w._start_epoch()))


func _stock_up() -> void:
	"""Vorrat fuer alle Spieler: erst alles aus ihrer jetzigen Epoche, dann aus der naechsten; der eigene Spieler zuerst."""
	# Mitspieler kennen beim Laden nur die Lobby: Voelker und Startepoche; der wahre Stand kommt danach vom Gastgeber
	var order: Array = w._sorted_player_ids() if w.players.is_empty() else w.players.keys().filter(func(pid): return w._is_active(pid))
	order.sort_custom(func(a, b): return int(a) == w.local_id and int(b) != w.local_id)
	var changed: Array = order.filter(func(pid): return int(stocked.get(pid, 0)) != _epoch_of(pid))
	for ahead in [0, 1]:
		for pid in changed:
			var epoch := _epoch_of(pid) + int(ahead)
			stocked[pid] = _epoch_of(pid)
			if epoch > w._max_epoch():
				continue
			for type_id in GameData.buildings:
				if int(GameData.buildings[type_id].get("epoch", 1)) <= epoch and GameData.building_models.has(type_id):
					wish_building(type_id, int(pid), epoch, false)
			for type_id in GameData.units:
				var def: Dictionary = GameData.units[type_id]
				if not def.get("trained_at", []).is_empty() and epoch >= int(def.get("epoch", 1)) and epoch <= int(def.get("last_epoch", 15)):
					wish_unit(type_id, int(pid), epoch, false)


func fill(progress: Callable, from: float) -> bool:
	"""Im Ladebildschirm: den ganzen Vorrat laden, bevor es losgeht. Falsch: die Partie wurde inzwischen verlassen."""
	if not stock:
		return true
	_stock_up()
	var total := later.size()
	var began := Time.get_ticks_msec()
	var limit := FILL_LAN if Net.in_lan() else FILL_ALONE
	var running: Array[String] = []
	# Von jeder Art laedt das erste Modell allein. Sonst legen zwei Faeden denselben Shader an, und einer bleibt
	# bis zum Programmende uebrig ("shaders ... were never freed")
	var kinds := {}
	var first := ""
	while not later.is_empty() or not running.is_empty():
		var closing: bool = _used() > budget or Time.get_ticks_msec() - began > limit
		if closing and running.is_empty():
			break
		while not closing and running.size() < AT_ONCE and not later.is_empty():
			var path: String = later[0]
			var kind := path.get_base_dir() + path.get_file().get_slice("_", 0) + path.get_extension()
			if running.has(first) or not running.is_empty() and not kinds.has(kind):
				break
			later.pop_front()
			if ready(path) or not ResourceLoader.exists(path):
				continue
			if not threads:
				ModelVisualScript._scenes[path] = load(path)
				break
			if ResourceLoader.load_threaded_request(path) == OK:
				running.append(path)
				if not kinds.has(kind):
					kinds[kind] = true
					first = path
		var here: bool = await progress.call(lerpf(from, 0.99, 1.0 - float(later.size() + running.size()) / maxi(1, total)), Loc.t("Modelle werden geladen …"))
		for path in running.duplicate():
			# Wurde die Partie verlassen, die laufenden Dateien trotzdem noch abholen
			if here and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			running.erase(path)
			var scene := fetch(path)
			if scene != null:
				ModelVisualScript._scenes[path] = scene
		if not here:
			return false
	print("Vorrat: %d Modelle in %.1f s, noch offen %d, belegt %d MB" % [total - later.size(), (Time.get_ticks_msec() - began) / 1000.0, later.size(), _used() / 1048576.0])
	return true


func finish() -> void:
	"""Beim Verlassen der Partie die laufende Datei noch abholen, sonst bleibt sie haengen."""
	urgent.clear()
	later.clear()
	if loading != "":
		fetch(loading)
		loading = ""
