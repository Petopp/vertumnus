extends Node

## Laedt alle Skripte unter res://scripts mit den Autoloads (anders als --check-only)
## und meldet Kompilierfehler. Start: Godot --headless --path . res://tests/skripte_pruefen.tscn

func _ready() -> void:
	var bad := 0
	var total := 0
	# Dazu die Testskripte (t_*.gd), damit ein Tippfehler nicht erst im langen Fensterlauf auffaellt
	var paths := _all("res://scripts")
	for name in DirAccess.get_files_at("res://tests"):
		if name.begins_with("t_") and name.ends_with(".gd"):
			paths.append("res://tests/" + name)
	for path in paths:
		total += 1
		var script: Script = load(path)
		if script == null or not script.can_instantiate():
			bad += 1
			print("T FEHLER Skript laesst sich nicht laden: ", path)
	print("T SKRIPTE %d geprueft, %d fehlerhaft" % [total, bad])
	get_tree().quit(1 if bad > 0 else 0)


func _all(dir: String) -> Array:
	var result: Array = []
	for name in DirAccess.get_files_at(dir):
		if name.ends_with(".gd"):
			result.append(dir + "/" + name)
	for sub in DirAccess.get_directories_at(dir):
		result.append_array(_all(dir + "/" + sub))
	return result
