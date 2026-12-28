extends Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for i in 5:
		await get_tree().process_frame
	var w := get_parent()
	var keys: Array = w.prof.keys()
	keys.sort_custom(func(a, b): return w.prof[a] > w.prof[b])
	for k in keys.slice(0, 16):
		print("T %-24s %.1fs" % [k, w.prof[k] / 1000000.0])
	get_tree().quit()
