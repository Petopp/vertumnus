extends "res://scripts/ui/citizen_gallery.gd"
# Soldaten-Schau: je Einheit mit neuer Figur eine Reihe, Spalten sind die Bewegungen.

const MOVES := [
	["Stehen", "idle", false, ""],
	["Gehen", "move", true, ""],
	["Kämpfen", "attack", false, ""],
	["Sterben", "die", false, ""],
]


func _init() -> void:
	super()
	mark_file = "res://soldaten_markiert.txt"


func _build_models() -> void:
	var types := GameData.units.keys().filter(func(id): return ModelVisualScript.unit_model(id).contains("/soldier_"))
	types.sort_custom(func(a, b):
		var first := int(GameData.units[a]["epoch"])
		var second := int(GameData.units[b]["epoch"])
		return first < second or (first == second and String(a) < String(b)))
	# Je Einheit eine Reihe, darunter die Soldatin, falls es sie gibt
	var rows: Array = []
	for type_id in types:
		rows.append([type_id, ModelVisualScript.unit_model(type_id), ""])
		var other: String = ModelVisualScript.unit_model(type_id, true)
		if other != rows[-1][1]:
			rows[-1][2] = " (%s)" % Loc.t("Mann")
			rows.append([type_id, other, " (%s)" % Loc.t("Frau")])
	var depth := 0.0
	for row in rows.size():
		var type_id: String = rows[row][0]
		var path: String = rows[row][1]
		var epoch := int(GameData.units[type_id]["epoch"])
		var title := "%d  %s, %s%s" % [epoch, GameData.epoch_name(epoch), GameData.unit_name(type_id), rows[row][2]]
		# Reiter, Elefanten und Wagen brauchen mehr Platz
		var riding := String(GameData.units[type_id].get("role", "")) == "cavalry"
		if riding:
			depth += 2.5
		_add_label(title.replace(", ", "\n"), Vector3(-STEP_X, 0.9, depth), 80)
		for column in MOVES.size():
			var task: Array = MOVES[column]
			var place := Vector3(column * STEP_X * (1.5 if riding else 1.0), 0.0, depth)
			var visual := ModelVisualScript.new()
			visual.setup(path, "unit", 0.0, OWNER_COLOR, 0.0)
			visual.apply_scale(ModelVisualScript.extra_scale(type_id, path))
			add_child(visual)
			visual.position = place
			if task[1] == "die":
				visual.die()
			var label := _add_label(Loc.t(task[0]), place + Vector3(0.0, 0.1, 1.5), 48)
			entries.append({"number": entries.size() + 1, "title": title, "type": type_id, "look": task[0], "path": path,
				"position": place, "label": label, "row": row, "column": column, "visual": visual, "task": task})
		depth += STEP_Z + (2.5 if riding else 0.0)


func _help_text() -> String:
	return super().replace(Loc.t("Pfeile links/rechts: Tätigkeit · hoch/runter: Epoche · Linksklick: ansehen"),
		Loc.t("Pfeile links/rechts: Bewegung · hoch/runter: Einheit · Linksklick: ansehen"))
