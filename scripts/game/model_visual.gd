extends Node3D

static var _tinted := {}
const CIV_SHADER := preload("res://assets/shaders/gebaeude.gdshader")
# Volk des Besitzers, vor setup() setzen: Gebaeude mancher Voelker haben eigene Farbtoene
var civ := ""
# Geladene Modelle festhalten: sonst wird die Datei fuer jeden Baum neu gelesen
static var _scenes := {}
# Gemeinsame Animationsbilder fuer grosse Gruppen identischer Figuren.
static var _poses := {}
# Je Modell irgendeine fertige Pose, fuer Figuren, die auf ihre erste noch warten
static var _any_pose := {}
# Neue Posen berechnen kostet: hoechstens so viele Millisekunden je Bild (EE_POSEN_ZEIT zum Vergleich)
static var pose_budget := float(OS.get_environment("EE_POSEN_ZEIT")) if OS.has_environment("EE_POSEN_ZEIT") else 3.0
static var pose_frame := -1
static var pose_spent := 0.0
static var pose_total := 0.0
# Ab wie vielen Animationsscheiben der Posen-Zwischenspeicher statt der Engine-Formschluessel-Animation
# genutzt wird. 0.1.5: 3 (erst ab etwa 91 animierten Figuren). Messung 0.2 (PERFORMANCE.md): schon 15 sichtbare
# Figuren mit Formschluessel-Animation kosten im Fenster rund 35 ms je Bild, daher immer (1).
# Umgebung EE_POSEN_AB=3 stellt zum Vergleich das alte Verhalten her.
static var pose_from_slices := int(OS.get_environment("EE_POSEN_AB")) if OS.has_environment("EE_POSEN_AB") else 1
var pose_body: MeshInstance3D
var pose_view: MeshInstance3D
var pose_time := 0.0
var pose_clip := ""

var model_root: Node3D = null
var animation_player: AnimationPlayer = null
var animation_name := ""
var animation_names: Array[String] = []
var base_scale := Vector3.ONE
var kind := "building"
var owner_color := Color.WHITE
var tint_strength := 0.30
var anim_time := 0.0
var base_y := 0.0
var variants := {}
var active_variant := ""
var dead := false
# Alte Buerger stehen im Bergwerk zu aufrecht und werden gestaucht; neue bringen die Bewegung mit
var stoops := true
# Animation wird vom Spiel nach Zeitbudget vorgerechnet (siehe advance_animation)
var anim_pending := 0.0
var anim_wait := 0
var mounted := false
var lunge_time := -1.0
var altitude := 0.0
# Drehende Teile (Rotoren, Propeller): [Knoten, Bogenmass je Sekunde]
var rotors: Array = []
# Hubschrauber schweben und neigen sich im Vorwaertsflug
var hover := false
# Drohnen aendern ihre Hoehe beim Landen und Abtauchen
var hover_shift := 0.0
var hover_sway := 0.22
# Schiffe liegen im Wasser und wiegen sich; U-Boote koennen abtauchen
var floating := false
var dive := 0.0
var dive_goal := 0.0
# Ruder der Galeeren: [Knoten, Seite (-1/1), Versatz im Takt]
var oars: Array = []
var oar_time := 0.0
var oar_power := 0.0
const OAR_RATE := 3.0

const UNIT_SCALE := 1.85
const MAX_LENGTH := 7.5
# Buerger aus tools/zeroad_buerger.py
const OWN_CITIZENS := ["citizen_e02", "citizen_e03", "citizen_e05", "citizen_e07", "citizen_e09", "citizen_e11", "citizen_e13", "citizen_e14"]
const CITIZEN_TASKS := ["chop", "mine", "farm", "build", "carry", "hunt"]


static func citizen_look(epoch: int, woman: bool = false) -> String:
	"""Aussehen der Buerger je Epoche, fuer Spiel und Buerger-Schau; Frauen haben ein w am Ende."""
	var first := 2
	for start in [3, 5, 7, 9, 11, 13, 14]:
		if epoch >= start:
			first = start
	return "citizen_e%02d%s" % [first, "w" if woman else ""]


static func is_woman(type_id: String, id: int) -> bool:
	"""Frau oder Mann folgt aus der Nummer der Einheit: bei allen Mitspielern und nach dem Laden gleich."""
	if type_id in ["citizen", "geologist"]:
		return id % 2 == 1
	return id % 3 == 0 and ResourceLoader.exists("res://assets/models/soldier_%sw.gltf" % type_id)


static func unit_model(type_id: String, woman: bool = false) -> String:
	if type_id in ["citizen", "geologist"]:
		return "res://assets/models/citizen_e02.gltf"  # im Spiel waehlt world.gd das Aussehen nach Epoche
	if String(GameData.units.get(type_id, {}).get("role", "")) == "naval":
		var own_hull := "res://assets/ships/%s.glb" % type_id
		if ResourceLoader.exists(own_hull):
			return own_hull
	var own_machine := "res://assets/vehicles/%s.glb" % type_id
	if ResourceLoader.exists(own_machine):
		return own_machine
	if woman and ResourceLoader.exists("res://assets/models/soldier_%sw.gltf" % type_id):
		return "res://assets/models/soldier_%sw.gltf" % type_id
	return "res://assets/models/soldier_%s.gltf" % type_id


static func is_machine(path: String) -> bool:
	"""Eigene Fahrzeuge, Laeufer, Flugzeuge und Tiere aus tools/textured_machines.py: laengste Grundkante genau 10."""
	return path.begins_with("res://assets/vehicles/")


static func extra_scale(type_id: String, path: String) -> float:
	"""Ausgleich fuer zu kleine alte Modelle; die neuen Figuren haben schon die richtige Groesse."""
	if path.get_file().begins_with("soldier_") or path.begins_with("res://assets/ships/") or is_machine(path):
		return 1.0
	return float(GameData.unit_scale.get(type_id, 1.0))


func setup(path: String, kind_value: String, target_size: float, color: Color, tint: float = 0.30) -> void:
	kind = kind_value
	owner_color = color
	tint_strength = tint
	stoops = path.get_file().left(11) not in OWN_CITIZENS
	var scene: PackedScene = _scenes.get(path)
	if scene == null:
		if not ResourceLoader.exists(path):
			return
		scene = load(path)
		if scene == null:
			return
		_scenes[path] = scene
	var instance := scene.instantiate() as Node3D
	if instance == null:
		return
	model_root = instance
	model_root.name = "Model"
	add_child(model_root)
	var meshes := model_root.find_children("*", "MeshInstance3D", true, false)
	if not meshes.is_empty():
		var mesh_instance := meshes[0] as MeshInstance3D
		var machine := is_machine(path)
		# Naturobjekte sind zahlreich: fertige AABB statt Vertexdaten kopieren
		var bounds := mesh_instance.mesh.get_aabb() if kind == "nature" or machine else _base_bounds(mesh_instance.mesh)
		var factor := 1.0
		if machine:
			factor = target_size / 10.0
		elif kind in ["unit", "vehicle"] and target_size <= 0.0:
			# Proportionen des Modells behalten; nur sehr grosse Schiffe und Bomber begrenzen
			var longest := maxf(bounds.size.x, bounds.size.z)
			factor = UNIT_SCALE
			if kind == "vehicle" and longest * factor > MAX_LENGTH:
				factor = MAX_LENGTH / longest
		elif kind in ["building", "vehicle"]:
			var footprint := maxf(bounds.size.x, bounds.size.z)
			if footprint > 0.001:
				factor = target_size / footprint
		else:
			if bounds.size.y > 0.001:
				factor = target_size / bounds.size.y
		base_scale = Vector3.ONE * factor
		model_root.scale = base_scale
	if kind == "nature":
		_setup_nature_materials()
		return
	if is_machine(path):
		var own_turret := model_root.find_child("Turret", true, false)
		if own_turret != null:
			set_meta("turret", own_turret)
	elif kind == "vehicle":
		_split_turret(path.get_file().get_basename())
	_tint_meshes()
	_find_rotors()
	for node in model_root.find_children("Oars*", "MeshInstance3D", true, false):
		var row := int(String(node.name).right(1))
		oars.append([node, -1.0 if String(node.name).begins_with("OarsL") else 1.0, 0.35 * float(row - 1)])
	if path.contains("/meshy/") or path.begins_with("res://assets/ships/kenney/"):
		_add_owner_flag()
	if kind in ["unit", "vehicle"]:
		# Die Modelle schauen nach -Z, die Spiellogik erwartet +Z.
		model_root.rotation.y = PI
		_setup_unit_animation()
		base_y = model_root.position.y
		return
	var players := model_root.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animation_player = players[0] as AnimationPlayer
		for entry in animation_player.get_animation_list():
			animation_names.append(String(entry))
		if not animation_names.is_empty():
			animation_name = animation_names[0]
			animation_player.play(animation_name)
	base_y = model_root.position.y


func _row(delta: float, moving: bool) -> void:
	"""Ruderschlag: im Wasser nach hinten durchziehen, angehoben wieder nach vorn. Eine Scherung ab der Bordwand
	schwenkt alle Ruder einer Seite gemeinsam, ohne dass jedes ein eigener Knoten sein muss."""
	if not moving and oar_power <= 0.0:
		return
	oar_power = move_toward(oar_power, 1.0 if moving else 0.0, delta * 1.5)
	oar_time += delta * OAR_RATE
	for oar in oars:
		var beat: float = oar_time - oar[2]
		var sweep := sin(beat) * 0.42 * oar_power
		var lift := maxf(-0.04, -cos(beat) * 0.34) * oar_power
		# Der Bug zeigt im Modell nach -Z: nach hinten heisst +Z
		(oar[0] as Node3D).basis = Basis(Vector3(1.0, lift * oar[1], sweep * oar[1]), Vector3.UP, Vector3.BACK)


func _find_rotors() -> void:
	# Namensmuster: orbital_<Richtung>_<Umdrehungen>_<Nr>
	for node in model_root.find_children("orbital_*", "Node3D", true, false):
		var parts := String(node.name).split("_")
		var speed := float(parts[2]) if parts.size() > 2 else 300.0
		var direction := -1.0 if parts.size() > 1 and parts[1] == "cw" else 1.0
		rotors.append([node, direction * speed / 60.0 * TAU * 0.45])
	set_process(not rotors.is_empty())


func _ready() -> void:
	# Godot schaltet _process von selbst ein; bei zehntausenden Baeumen kostet das viel
	set_process(not rotors.is_empty())


func _process(delta: float) -> void:
	if dead:
		return
	for rotor in rotors:
		(rotor[0] as Node3D).rotate_object_local(Vector3.UP, rotor[1] * delta)


func _add_owner_flag() -> void:
	"""Erzeugte Modelle haben keine Spielerflaechen: kleine Fahne in Spielerfarbe."""
	var mesh_instance := model_root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var bounds := _base_bounds(mesh_instance.mesh)
	var height := bounds.size.y * 0.85
	var corner := Vector3(bounds.size.x * 0.40, 0.0, bounds.size.z * 0.30)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = owner_color
	cloth.roughness = 0.8
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.25, 0.18, 0.1)
	var thick := bounds.size.x * 0.018
	for part in [[Vector3(thick, height, thick), Vector3(0.0, height * 0.5, 0.0), wood],
			[Vector3(bounds.size.x * 0.17, height * 0.22, thick * 0.5), Vector3(bounds.size.x * 0.085, height * 0.88, 0.0), cloth]]:
		var box := BoxMesh.new()
		box.size = part[0]
		var piece := MeshInstance3D.new()
		piece.mesh = box
		piece.material_override = part[2]
		piece.position = corner + part[1]
		model_root.add_child(piece)


static func _lighten_nature(mesh: Mesh) -> void:
	"""Einmal je Modell: Aufwand weglassen, den man aus der Spielhoehe nicht sieht (feines Relief, durchsichtige Staemme)."""
	if mesh.has_meta("lightened"):
		return
	mesh.set_meta("lightened", true)
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface) as BaseMaterial3D
		if material == null:
			continue
		material.normal_enabled = false
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		if material.albedo_texture != null and "Bark" in material.albedo_texture.resource_path:
			material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED


func _setup_nature_materials() -> void:
	# Materialien bleiben geteilt; nur Erzbrocken bekommen eine eigene Farbe.
	for node in model_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		# Ferne Baeume nicht zeichnen (grosse Karte)
		mesh_instance.set_meta("nature", true)
		mesh_instance.visibility_range_end = 230.0
		_lighten_nature(mesh_instance.mesh)
		if base_scale.y * mesh_instance.mesh.get_aabb().size.y < 1.0:
			# Gras und Blumen sind weiter weg nur noch einzelne Punkte
			mesh_instance.visibility_range_end = 100.0
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if owner_color == Color.WHITE:
			continue
		var key := "%s|%s" % [mesh_instance.mesh.get_rid().get_id(), owner_color]
		for surface in range(mesh_instance.mesh.get_surface_count()):
			if not _tinted.has(key + str(surface)):
				var material := mesh_instance.mesh.surface_get_material(surface).duplicate() as BaseMaterial3D
				material.albedo_color = owner_color
				material.metallic = 0.35
				material.roughness = 0.5
				_tinted[key + str(surface)] = material
			mesh_instance.set_surface_override_material(surface, _tinted[key + str(surface)])


func apply_scale(factor: float) -> void:
	if model_root == null:
		return
	base_scale *= factor
	model_root.scale = base_scale


func restart_swing(period: float) -> void:
	"""Schlag neu beginnen, damit Treffer und Bewegung zusammenfallen."""
	if mounted:
		lunge_time = 0.0
	if dead or animation_player == null or not animation_player.has_animation("action"):
		return
	animation_name = "action"
	pose_clip = ""
	animation_player.stop()
	animation_player.play("action")
	animation_player.speed_scale = animation_player.current_animation_length / period


func center_horizontally() -> void:
	"""Mauern und Tore mittig auf ihren Platz setzen."""
	if model_root == null:
		return
	var mesh: Mesh = (model_root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	var middle := _base_bounds(mesh).get_center() * base_scale
	model_root.position.x = -middle.x
	model_root.position.z = -middle.z


func model_height() -> float:
	if model_root == null:
		return 0.0
	var mesh: Mesh = (model_root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	return _base_bounds(mesh).size.y * base_scale.y


func set_altitude(height: float) -> void:
	altitude = height
	if model_root != null:
		model_root.position.y += height
		base_y += height


func set_flight(height: float, pitch: float, bank: float) -> void:
	"""Flughoehe, Nickwinkel und Querlage um den Mittelpunkt des Modells."""
	if model_root == null:
		return
	model_root.position.y = base_y - altitude + height
	# Die Grunddrehung um PI kehrt die lokalen Nick- und Rollachsen um.
	model_root.rotation.x = -pitch
	model_root.rotation.z = -bank


func add_variant(key: String, path: String) -> void:
	"""Weiteres Modell fuer eine Taetigkeit, im selben Massstab wie das Grundmodell."""
	if model_root == null or not ResourceLoader.exists(path):
		return
	var variant: Node3D = get_script().new()
	add_child(variant)
	variant.setup(path, kind, 1.0, owner_color, tint_strength)
	if variant.model_root == null:
		variant.queue_free()
		return
	variant.base_scale = base_scale
	variant.model_root.scale = base_scale
	variant.visible = false
	variants[key] = variant


func _variant_for(state: String, gather_type: String) -> String:
	if state == "build":
		return "build"
	if state == "to_drop":
		return "carry"
	if state == "survey":
		return "mine"
	if state == "gather":
		if gather_type in ["wood", "planks"]:
			return "chop"
		if gather_type == "wait":
			return ""
		# Jagen nutzt den Wurf des Grundmodells, Sammeln die Erntebewegung
		if gather_type == "hunt":
			return ""
		if gather_type == "food":
			return "farm"
		return "mine"
	return ""


func _base_bounds(mesh: Mesh) -> AABB:
	"""Groesse in der Grundhaltung. Nur Modelle mit Posen muessen dafuer gemessen werden, und nur einmal: Die Eckpunkte
	kommen aus dem Grafikspeicher zurueck, und das haelt das Bild an."""
	if mesh.get_blend_shape_count() == 0:
		return mesh.get_aabb()
	if mesh.has_meta("base_bounds"):
		return mesh.get_meta("base_bounds")
	var bounds := AABB()
	var first := true
	for surface in range(mesh.get_surface_count()):
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			if first:
				bounds = AABB(vertex, Vector3.ZERO)
				first = false
			else:
				bounds = bounds.expand(vertex)
	mesh.set_meta("base_bounds", bounds)
	return bounds


func _setup_unit_animation() -> void:
	var players := model_root.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var player := players[0] as AnimationPlayer
	if not player.has_animation("walk"):
		return
	animation_player = player
	var meshes := model_root.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() == 1 and meshes[0].get_blend_shape_count() > 0 and meshes[0].has_method("bake_mesh_from_current_blend_shape_mix"):
		pose_body = meshes[0]
	# Die Engine rechnet nicht jedes Bild jede Figur: das Spiel ruft advance_animation auf
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim_wait = get_instance_id() % 6
	for entry in player.get_animation_list():
		player.get_animation(entry).loop_mode = Animation.LOOP_NONE if entry == "die" else Animation.LOOP_LINEAR
	_stand()


func die() -> bool:
	"""Spielt die Sterbeanimation; false, wenn das Modell keine hat."""
	if animation_player == null or not animation_player.has_animation("die"):
		return false
	dead = true
	_restore_model()
	animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	for key in variants:
		variants[key].visible = false
	model_root.visible = true
	model_root.scale = base_scale
	animation_name = "die"
	animation_player.speed_scale = 1.0
	animation_player.play("die")
	return true


func _stand() -> void:
	animation_name = ""
	animation_player.speed_scale = 1.0
	if animation_player.has_animation("idle"):
		animation_player.play("idle")
		return
	animation_player.play("walk")
	animation_player.seek(0.0, true)
	animation_player.pause()


static func civ_material(texture: Texture2D, civ_id: String) -> ShaderMaterial:
	"""Ein gemeinsames Material je Texturtafel und Volk; null, wenn das Volk keine eigenen Farbtoene hat."""
	if texture == null:
		return null
	var tones := GameData.civ_tones_for(civ_id, texture.resource_path.get_file().get_basename())
	if tones.is_empty():
		return null
	var key := "%s|%s" % [texture.resource_path, civ_id]
	if not _tinted.has(key):
		var made := ShaderMaterial.new()
		made.shader = CIV_SHADER
		made.set_shader_parameter("board", texture)
		made.set_shader_parameter("tones", tones)
		_tinted[key] = made
	return _tinted[key]


func _tint_meshes() -> void:
	for node in model_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.get_active_material(surface)
			if material is BaseMaterial3D:
				if kind == "building" and tint_strength <= 0.0 and "player" not in String(material.resource_name).to_lower():
					var own := civ_material((material as BaseMaterial3D).albedo_texture, civ)
					if own != null:
						mesh_instance.set_surface_override_material(surface, own)
						continue
				var duplicate := material.duplicate() as BaseMaterial3D
				var material_name := String(duplicate.resource_name).to_lower()
				if "player" in material_name:
					duplicate.albedo_color = owner_color
				elif tint_strength > 0.0:
					duplicate.albedo_color = Color(1.0, 1.0, 1.0).lerp(owner_color, tint_strength)
				if kind == "resource":
					# Impostor-Billboards: harte Alpha-Kante,
					# kein Tiefensortieren, keine Schatten
					duplicate.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					duplicate.alpha_scissor_threshold = 0.4
					duplicate.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_OFF
					duplicate.cull_mode = BaseMaterial3D.CULL_DISABLED
					duplicate.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
					duplicate.roughness = 1.0
					duplicate.metallic = 0.0
					duplicate.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				elif kind == "tree":
					# Echte 3D-Baeume: weiche Kanten, weiche Schatten, leichte Randaufhellung
					duplicate.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					duplicate.cull_mode = BaseMaterial3D.CULL_BACK
					duplicate.roughness = 0.88
					duplicate.metallic = 0.0
					duplicate.specular_mode = BaseMaterial3D.SPECULAR_TOON
					duplicate.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					duplicate.rim_enabled = true
					duplicate.rim = 0.22
					duplicate.rim_tint = 0.55
					mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				elif kind == "rock":
					# Gestein und Erze: matt, keine Glanzlichter
					duplicate.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					duplicate.cull_mode = BaseMaterial3D.CULL_BACK
					duplicate.roughness = 1.0
					duplicate.metallic = 0.05
					duplicate.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
					duplicate.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				mesh_instance.set_surface_override_material(surface, duplicate)


func set_progress(value: float) -> void:
	if kind != "building" or model_root == null:
		return
	model_root.scale = Vector3(base_scale.x, base_scale.y * maxf(0.15, value), base_scale.z)


func _pick_clip(state: String, moving: bool) -> String:
	"""Waehlt die passende Animation fuer den aktuellen Zustand."""
	if animation_names.is_empty():
		return ""
	match state:
		"attack":
			if animation_names.size() > 1:
				return animation_names[animation_names.size() - 1]
			return animation_names[0]
		"gather", "build":
			if animation_names.size() > 1:
				return animation_names[1]
			return animation_names[0]
		_:
			return animation_names[0]


func _restore_model() -> void:
	if pose_view != null and pose_view.visible:
		pose_view.hide()
		pose_body.show()
		pose_clip = ""


func _show_pose(step: float) -> bool:
	var clip := animation_player.current_animation
	if clip.is_empty() or animation_player.current_animation_length <= 0.0:
		return false
	if clip != pose_clip:
		pose_clip = clip
		pose_time = animation_player.current_animation_position
	var length := animation_player.current_animation_length
	pose_time = fposmod(pose_time + step * animation_player.speed_scale, length)
	var frames := maxi(2, ceili(length * 12.0))
	var index := floori(pose_time * frames / length)
	var key := [pose_body.mesh.get_instance_id(), clip, index]
	var shown: Mesh = _poses.get(key)
	if shown == null:
		if pose_frame != Engine.get_process_frames():
			pose_frame = Engine.get_process_frames()
			pose_spent = 0.0
		# Ist die Zeit fuer dieses Bild verbraucht, bleibt die bisherige Pose noch kurz stehen
		if pose_spent >= pose_budget:
			shown = pose_view.mesh if pose_view != null else _any_pose.get(key[0])
		if shown == null:
			var began := Time.get_ticks_usec()
			animation_player.seek(length * index / frames, true)
			shown = pose_body.call("bake_mesh_from_current_blend_shape_mix")
			if shown == null:
				return false
			_poses[key] = shown
			_any_pose[key[0]] = shown
			var spent := (Time.get_ticks_usec() - began) / 1000.0
			pose_spent += spent
			pose_total += spent
	if pose_view == null:
		pose_view = MeshInstance3D.new()
		pose_body.get_parent().add_child(pose_view)
		pose_view.transform = pose_body.transform
		pose_view.mesh = shown
		for surface in pose_body.mesh.get_surface_count():
			pose_view.set_surface_override_material(surface, pose_body.get_active_material(surface))
		pose_body.hide()
	elif pose_view.mesh != shown:
		pose_view.mesh = shown
	pose_view.show()
	pose_body.hide()
	return true


func advance_animation(step: float, slices: int) -> void:
	"""Figur nur bei jedem `slices`-ten Aufruf wirklich animieren (die Engine-Animation ist teuer)."""
	if dead:
		return
	var target: Node3D = self
	if active_variant != "" and variants.has(active_variant):
		target = variants[active_variant]
	var player: AnimationPlayer = target.animation_player
	if player == null:
		return
	if target.pose_body != null and slices >= pose_from_slices and DisplayServer.get_name() != "headless":
		if target._show_pose(step):
			return
	target._restore_model()
	target.anim_pending = minf(target.anim_pending + step, 1.0)
	target.anim_wait -= 1
	if target.anim_wait > 0:
		return
	target.anim_wait = slices
	player.advance(target.anim_pending)
	target.anim_pending = 0.0


func animate(delta: float, state: String, moving: bool, gather_type: String) -> void:
	anim_time += delta
	if dead:
		return
	if floating and model_root != null:
		# Auch grosse Boote sind nach hoechstens sechs Sekunden unten
		dive = move_toward(dive, dive_goal, delta * maxf(1.2, float(get_meta("dive_depth", 0.0)) / 6.0))
		var phase := float(get_instance_id() % 628) * 0.01
		model_root.position.y = base_y - dive + sin(anim_time * 1.4 + phase) * 0.07
		model_root.rotation.z = sin(anim_time * 0.9 + phase) * 0.025
		model_root.rotation.x = sin(anim_time * 1.1 + phase) * 0.012
		if not oars.is_empty():
			_row(delta, moving)
		return
	if hover and model_root != null:
		model_root.position.y = base_y + hover_shift + sin(anim_time * 2.3) * hover_sway
		model_root.rotation.x = lerpf(model_root.rotation.x, 0.2 if moving else 0.0, minf(1.0, delta * 2.5))
		return
	if lunge_time >= 0.0 and model_root != null:
		# Berittene haben keine brauchbare Schlagfolge: Ausfall nach vorn mit Aufbaeumen
		lunge_time += delta
		var push := sin(clampf(lunge_time / 0.8, 0.0, 1.0) * PI)
		model_root.position.z = push * 0.9
		model_root.rotation.x = push * 0.22
		if lunge_time >= 0.8:
			lunge_time = -1.0
			model_root.position.z = 0.0
	if not variants.is_empty():
		var wanted_variant := _variant_for(state, gather_type)
		if not variants.has(wanted_variant):
			wanted_variant = ""
		if wanted_variant != active_variant:
			active_variant = wanted_variant
			model_root.visible = wanted_variant == ""
			for key in variants:
				variants[key].visible = key == wanted_variant
		if active_variant != "":
			variants[active_variant].animate(delta, state, moving, gather_type)
			return
	if kind == "unit" and model_root != null and lunge_time < 0.0:
		model_root.rotation.x = 0.0
	if kind in ["unit", "vehicle"] and animation_player != null:
		var clip := ""
		if moving:
			clip = "walk"
		elif state in ["attack", "gather", "build", "survey"] and gather_type != "wait" and animation_player.has_animation("action"):
			clip = "action"
		if clip == "":
			if animation_name != "":
				_stand()
			# Ruhig stehen mit leichtem Atmen
			model_root.scale = base_scale * Vector3(1.0, 1.0 + sin(anim_time * 2.1) * 0.012, 1.0) if kind == "unit" else base_scale
		else:
			model_root.scale = base_scale
			if clip != animation_name:
				animation_name = clip
				animation_player.play(clip)
			# Im Kampf ein Schlag je Angriffsintervall (1 Sekunde)
			if not (state == "attack" and clip == "action"):
				animation_player.speed_scale = 1.0
			# Im Bergwerk geduckt hauen
			if stoops and state == "gather" and gather_type in ["gold", "stone", "iron", "coal"]:
				model_root.scale = base_scale * Vector3(1.0, 0.8, 1.0)
		return
	if animation_player != null and not animation_names.is_empty():
		var wanted := _pick_clip(state, moving)
		if wanted != animation_name or not animation_player.is_playing():
			animation_name = wanted
			animation_player.play(animation_name)
		var speed := 0.85
		if state in ["gather", "build"]:
			speed = 1.0
		elif state == "attack":
			speed = 1.1
		elif moving:
			speed = 1.0
		animation_player.speed_scale = speed
		return
	if model_root == null:
		return
	if kind in ["unit", "vehicle"]:
		# Prozedurale Bewegung: Lauf-Wippe, Arbeits-Schaukeln, Kampf-Vorlage
		var bob := 0.0
		var lean := 0.0
		if moving:
			bob = absf(sin(anim_time * 9.0)) * 0.06
			lean = 0.16 if kind == "unit" else 0.0
		elif state in ["gather", "build"]:
			bob = absf(sin(anim_time * 7.0)) * 0.04
			lean = 0.18
		elif state == "attack":
			lean = 0.24 + sin(anim_time * 10.0) * 0.05
		else:
			bob = sin(anim_time * 2.0) * 0.012
		model_root.position.y = base_y + bob
		model_root.rotation.x = lerpf(model_root.rotation.x, lean, minf(1.0, delta * 8.0))
		return
	var bob := 0.0
	if moving:
		bob = absf(sin(anim_time * 8.0)) * 0.04
	elif state in ["gather", "build"]:
		bob = absf(sin(anim_time * 6.0)) * 0.03
	else:
		bob = sin(anim_time * 2.0) * 0.01
	model_root.position.y = base_y + bob


# Trennhoehe am Turmkranz in lokalen Modellkoordinaten.
const TURRET_BASE := {"panzer": 0.48, "sherman": 0.51, "m1": 0.23, "leopard": 0.23, "heavy_laser_tank": 0.39, "laser_tank": 0.42}
static var tank_parts := {}


func _split_turret(type_id: String) -> void:
	if not TURRET_BASE.has(type_id):
		return
	var meshes := model_root.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() != 1:
		return
	var hull := meshes[0] as MeshInstance3D
	var source := hull.mesh
	if not tank_parts.has(source):
		var parts := [ArrayMesh.new(), ArrayMesh.new()]
		for surface in source.get_surface_count():
			var data := source.surface_get_arrays(surface)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var groups := [PackedInt32Array(), PackedInt32Array()]
			for i in range(0, indices.size(), 3):
				var triangle := indices.slice(i, i + 3)
				var center := (vertices[triangle[0]] + vertices[triangle[1]] + vertices[triangle[2]]) / 3.0
				groups[int(center.y > TURRET_BASE[type_id])].append_array(triangle)
			for i in 2:
				if groups[i].is_empty():
					continue
				data[Mesh.ARRAY_INDEX] = groups[i]
				var part: ArrayMesh = parts[i]
				part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
				part.surface_set_material(part.get_surface_count() - 1, source.surface_get_material(surface))
		if parts[0].get_surface_count() == 0 or parts[1].get_surface_count() == 0:
			return
		tank_parts[source] = parts
	hull.mesh = tank_parts[source][0]
	var turret := MeshInstance3D.new()
	turret.name = "Turret"
	turret.mesh = tank_parts[source][1]
	hull.add_child(turret)
	set_meta("turret", turret)
