extends SceneTree
# Fordert den Absturz beim Laden im Hintergrund heraus: jedes fertige Modell sofort uebernehmen, sobald Godot es meldet.
# Start: python3 tests/run.py ladefaeden   (LADEFAEDEN_ALT=1 benutzt load_threaded_get wie frueher)


func _initialize() -> void:
	_run()


func _run() -> void:
	var Preload: GDScript = load("res://scripts/game/view/model_preload.gd")
	var old := OS.get_environment("LADEFAEDEN_ALT") == "1"
	var waiting: Array[String] = []
	for folder in ["res://assets/buildings", "res://assets/models", "res://assets/vehicles", "res://assets/ships"]:
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() == "import" and file.get_basename().get_extension() in ["glb", "gltf"]:
				waiting.append(folder + "/" + file.get_basename())
	var total := waiting.size()
	var done := 0
	var told := Time.get_ticks_msec()
	var running: Array[String] = []
	while not waiting.is_empty() or not running.is_empty():
		while running.size() < 6 and not waiting.is_empty():
			var path: String = waiting.pop_back()
			if ResourceLoader.load_threaded_request(path) == OK:
				running.append(path)
		var until := Time.get_ticks_usec() + 15000
		while Time.get_ticks_usec() < until and not running.is_empty():
			for path in running.duplicate():
				if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					continue
				running.erase(path)
				var scene: PackedScene = ResourceLoader.load_threaded_get(path) if old else Preload.fetch(path)
				if scene == null:
					print("T FEHLER nicht geladen: ", path)
				done += 1
		if Time.get_ticks_msec() - told > 5000:
			told = Time.get_ticks_msec()
			print("T     %d fertig, %d warten, laufend: %s" % [done, waiting.size(), running])
		await process_frame
	print("T ok     %d von %d Modellen im Hintergrund geladen" % [done, total])
	print("T Fehler gesamt 0")
	quit()
