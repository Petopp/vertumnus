extends RefCounted

const ModelVisualScript := preload("res://scripts/game/model_visual.gd")
const BARRIER_SCALE := 3.4
const GATE_STRETCH := 1.23

static var gate_materials := {}


static func attach(visual: Node3D, epoch: int, color: Color, tower_path: String, leaf_path: String) -> Node3D:
	"""Torbau am geladenen Turmmodell ausrichten; liefert den Knoten, der beim Oeffnen versinkt."""
	var model: Node3D = visual.get("model_root")
	var holder := Node3D.new()
	if epoch in [8, 10]:
		# Neuzeit: Turm der Epoche, Gegenpfosten, Traeger und Stahlschiebetor
		var tall := Vector3(2.45, 1.95, 2.45)
		visual.set("base_scale", tall)
		model.scale = tall
		visual.call("center_horizontally")
		model.position.z += 3.3
		var post := ModelVisualScript.new()
		post.set("civ", visual.get("civ"))
		post.call("setup", tower_path, "building", 4.0, color, 0.0)
		var post_model: Node3D = post.get("model_root")
		if post_model != null:
			var small := Vector3(1.15, 1.3, 1.15)
			post.set("base_scale", small)
			post_model.scale = small
			post.call("center_horizontally")
			post_model.position.z -= 5.1
		visual.add_child(post)
		var steel := Color(0.34, 0.37, 0.4) if epoch == 10 else Color(0.24, 0.22, 0.2)
		_gate_box(visual, Vector3(0.5, 0.5, 7.2), Vector3(0.0, 4.7, -1.8), steel)
		_gate_box(visual, Vector3(0.56, 0.2, 7.2), Vector3(0.0, 5.05, -1.8), color)
		for bar in range(13):
			_gate_box(holder, Vector3(0.2, 3.7, 0.18), Vector3(0.0, 2.05, -4.55 + bar * 0.49), steel.lightened(0.25))
		for height in [0.35, 2.15, 3.85]:
			_gate_box(holder, Vector3(0.32, 0.3, 6.2), Vector3(0.0, height, -1.6), steel)
		if epoch == 8:
			# Eisenband mit Nietkoepfen
			var iron := Color(0.13, 0.12, 0.12)
			_gate_box(holder, Vector3(0.34, 0.42, 6.2), Vector3(0.0, 1.05, -1.6), iron)
			for rivet in range(12):
				_gate_box(holder, Vector3(0.44, 0.16, 0.16), Vector3(0.0, 1.05, -4.45 + rivet * 0.52), iron.lightened(0.3))
		# Warnstreifen
		for stripe in range(12 if epoch == 10 else 0):
			_gate_box(holder, Vector3(0.36, 0.42, 0.5), Vector3(0.0, 1.05, -4.45 + stripe * 0.52), Color(0.95, 0.75, 0.05) if stripe % 2 == 0 else Color(0.06, 0.06, 0.06))
	else:
		# Turm und Torblatt haben denselben Ursprung; beide gemeinsam zentrieren
		var stretched := Vector3(BARRIER_SCALE, BARRIER_SCALE, BARRIER_SCALE * GATE_STRETCH)
		visual.set("base_scale", stretched)
		model.scale = stretched
		var shift := Vector3(0.0, 0.0, 0.755 * BARRIER_SCALE * GATE_STRETCH)
		model.position += shift
		var door := ModelVisualScript.new()
		door.set("civ", visual.get("civ"))
		door.call("setup", leaf_path, "building", 4.0, color, 0.0)
		if door.get("model_root") != null:
			# Das ganze Blatt muss beim Absenken um 4,5 Einheiten unter die Geländeoberfläche passen.
			var door_scale := Vector3(BARRIER_SCALE * 1.5, BARRIER_SCALE * 1.48, BARRIER_SCALE * GATE_STRETCH)
			door.set("base_scale", door_scale)
			(door.get("model_root") as Node3D).scale = door_scale
			(door.get("model_root") as Node3D).position = shift
		holder.add_child(door)
	visual.add_child(holder)
	return holder


static func _gate_box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var key := "gate_" + color.to_html()
	if not gate_materials.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.metallic = 0.4
		made.roughness = 0.55
		gate_materials[key] = made
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = gate_materials[key]
	part.position = at
	parent.add_child(part)
