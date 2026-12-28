extends SceneTree


func _time(label: String, call: Callable, count: int = 2000) -> void:
	var made: Array = []
	var start := Time.get_ticks_usec()
	for i in count:
		made.append(call.call(i))
	print("T %-34s %.3f ms je Stueck" % [label, (Time.get_ticks_usec() - start) / 1000.0 / count])
	for node in made:
		if node is Node:
			node.free()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ModelVisual = load("res://scripts/game/model_visual.gd")
	var holder := Node3D.new()
	root.add_child(holder)
	for path in ["res://assets/nature/Pine_1.gltf", "res://assets/nature/CommonTree_1.gltf", "res://assets/nature/Rock_Medium_1.gltf"]:
		if not ResourceLoader.exists(path):
			continue
		var scene: PackedScene = load(path)
		var probe := scene.instantiate()
		print("T ", path.get_file(), " Knoten: ", probe.find_children("*", "", true, false).map(func(n): return n.get_class()))
		probe.free()
		_time("nur instantiate", func(_i): return scene.instantiate())
		_time("ModelVisual komplett", func(_i):
			var v = ModelVisual.new()
			v.setup(path, "nature", 3.0, Color.WHITE, 0.0)
			holder.add_child(v)
			return v)
		var first := scene.instantiate()
		var meshes := first.find_children("*", "MeshInstance3D", true, false)
		var mesh: Mesh = meshes[0].mesh
		first.free()
		_time("ein MeshInstance3D geteilt", func(_i):
			var m := MeshInstance3D.new()
			m.mesh = mesh
			holder.add_child(m)
			return m)
	quit()
