extends "res://scripts/ui/gallery.gd"
# Buerger-Schau: je Epoche eine Reihe Maenner und eine Reihe Frauen, je Taetigkeit eine Figur in Bewegung.
# Modelle, Varianten und Bewegungen laufen ueber dieselben Aufrufe wie im Spiel.

const STEP_X := 4.2
const STEP_Z := 5.5
const REST_AFTER_DEATH := 1.5
# Ueberschrift, Zustand, geht, Sammelart; "die" laeuft gesondert
const TASKS := [
	["Stehen", "idle", false, ""],
	["Gehen", "move", true, ""],
	["Holz hacken", "gather", false, "wood"],
	["Bergbau", "gather", false, "stone"],
	["Feldarbeit", "gather", false, "food"],
	["Bauen", "build", false, ""],
	["Tragen", "to_drop", true, "wood"],
	["Jagen und Kämpfen", "gather", false, "hunt"],
	["Sterben", "die", false, ""],
]

var death_wait := {}


func _init() -> void:
	mark_file = "res://buerger_markiert.txt"
	near_zoom = 7.0
	far_zoom = 48.0
	closest = 2.5
	look_height = 1.0
	click_reach = 2.5


func _build_models() -> void:
	for row in 30:
		var epoch := row / 2 + 1
		var woman := row % 2 == 1
		var look: String = ModelVisualScript.citizen_look(epoch, woman)
		var title := "%d  %s, %s" % [epoch, GameData.epoch_name(epoch), Loc.t("Frau") if woman else Loc.t("Mann")]
		_add_label(title.replace(", ", "\n"), Vector3(-STEP_X, 0.9, row * STEP_Z), 80)
		for column in TASKS.size():
			var task: Array = TASKS[column]
			var path := "res://assets/models/%s.gltf" % look
			var place := Vector3(column * STEP_X, 0.0, row * STEP_Z)
			var visual := ModelVisualScript.new()
			visual.setup(path, "unit", 0.0, OWNER_COLOR, 0.0)
			add_child(visual)
			visual.position = place
			for variant in ModelVisualScript.CITIZEN_TASKS:
				# Nur die Variante laden, die diese Figur wirklich zeigt
				if variant == visual._variant_for(task[1], task[3]) or (variant == "hunt" and task[3] == "hunt"):
					visual.add_variant(variant, "res://assets/models/%s_%s.gltf" % [look, variant])
			if task[1] == "die":
				visual.die()
			var label := _add_label(Loc.t(task[0]), place + Vector3(0.0, 0.1, 1.5), 48)
			entries.append({"number": entries.size() + 1, "title": title, "type": look, "look": task[0], "path": path,
				"position": place, "label": label, "row": row, "column": column, "visual": visual, "task": task})


func _add_label(text: String, place: Vector3, font_size: int) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = font_size
	label.outline_size = 14
	label.pixel_size = 0.005
	label.position = place
	add_child(label)
	return label


func _help_text() -> String:
	return Loc.t("Pfeile links/rechts: Tätigkeit · hoch/runter: Epoche · Linksklick: ansehen") + "\n" \
		+ Loc.t("Q/E oder rechte Maustaste ziehen: drehen · Mausrad: Zoom · WASD: schieben") + "\n" \
		+ Loc.t("M: als schlecht markieren · O: Übersicht · Esc: zurück zum Menü")


func _refresh_info() -> void:
	var entry: Dictionary = entries[current]
	var bad := marked.keys().map(func(n): return str(n))
	info.text = Loc.t("Nr. %d von %d: %s, %s") % [entry["number"], entries.size(), entry["title"], Loc.t(entry["look"])] \
		+ ("   [%s]" % Loc.t("SCHLECHT") if marked.has(entry["number"]) else "") \
		+ "\n" + Loc.t("Markiert: %s") % (", ".join(bad) if not bad.is_empty() else Loc.t("nichts"))


func _load_marks() -> void:
	# Mehrere Epochen teilen sich ein Aussehen, daher zaehlt hier die Nummer
	if not FileAccess.file_exists(mark_file):
		return
	for line in FileAccess.get_file_as_string(mark_file).split("\n", false):
		var number := int(line.get_slice(";", 0))
		if number >= 1 and number <= entries.size():
			marked[number] = true
			(entries[number - 1]["label"] as Label3D).modulate = Color(1.0, 0.35, 0.3)


func _process(delta: float) -> void:
	super(delta)
	for entry in entries:
		var visual: Node3D = entry["visual"]
		if not camera.is_position_in_frustum(visual.global_position + Vector3.UP):
			continue
		var task: Array = entry["task"]
		if task[1] != "die":
			visual.animate(delta, task[1], task[2], task[3])
			visual.advance_animation(delta, 1)
			continue
		# Umfallen, kurz liegen bleiben, von vorn
		var player: AnimationPlayer = visual.animation_player
		if player == null or player.is_playing():
			continue
		var number: int = entry["number"]
		death_wait[number] = death_wait.get(number, 0.0) + delta
		if death_wait[number] >= REST_AFTER_DEATH:
			death_wait[number] = 0.0
			player.play("die")
