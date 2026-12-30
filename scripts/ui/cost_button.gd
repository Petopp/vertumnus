extends Button
# Knopf mit Preis: Fehlt etwas, zeigt sein Hinweis genau diese Ware und die fehlende Menge rot.
# "cost" und "stock" (Vorrat des Spielers) setzt scripts/game/hud/hud_system.gd.

const RED := Color(1.0, 0.36, 0.3)


func _make_custom_tooltip(text: String) -> Object:
	var cost: Dictionary = get_meta("cost", {})
	var stock: Dictionary = get_meta("stock", {})
	if stock.is_empty() or not cost.keys().any(func(key): return int(stock.get(key, 0)) < int(cost[key])):
		return null
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	var price := Loc.t("Kosten: %s").get_slice("%s", 0)
	var lack := Loc.t("Fehlt: ")
	for line in text.split("\n"):
		if not line.begins_with(price):
			box.add_child(_words(line, line.begins_with(lack)))
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		row.add_child(_words(price))
		var left := cost.size()
		for key in cost:
			left -= 1
			row.add_child(_words("%d %s" % [int(cost[key]), Loc.t("res_" + String(key))], int(stock.get(key, 0)) < int(cost[key])))
			if left > 0:
				row.add_child(_words(", "))
		box.add_child(row)
	return box


func _words(text: String, missing: bool = false) -> Label:
	var label := Label.new()
	label.theme_type_variation = "TooltipLabel"
	label.text = text
	if missing:
		label.add_theme_color_override("font_color", RED)
	return label
