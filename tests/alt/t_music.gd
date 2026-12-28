extends SceneTree


func _initialize() -> void:
	var groups = JSON.parse_string(FileAccess.get_file_as_string("res://data/music.json"))
	var bad := 0
	for group in groups:
		var line := "T %s bis E%d:" % [group["name"], int(group["until"])]
		for path in group["tracks"]:
			var stream = load(path) if ResourceLoader.exists(path) else null
			if stream == null or stream.get_length() < 5.0:
				bad += 1
				line += " FEHLT " + path.get_file()
			else:
				line += " %s(%ds)" % [path.get_file(), int(stream.get_length())]
		print(line)
	print("T Fehler ", bad)
	quit()
