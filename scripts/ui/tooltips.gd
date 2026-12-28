extends RefCounted

const TOOLTIP_ASSETS := "res://assets/oberflaeche/icons/"

static var _icon_cache: Dictionary = {}


static func icon_for(stem: String) -> Texture2D:
	if stem == "":
		return null
	var key := stem.to_lower()
	if _icon_cache.has(key):
		return _icon_cache[key]
	var result: Texture2D = null
	var candidates := [
		"res://assets/oberflaeche/icons/%s.png" % key,
	]
	for candidate in candidates:
		if ResourceLoader.exists(candidate):
			result = load(candidate)
			break
	_icon_cache[key] = result
	return result


static func button_icon_for(asset_stem: String) -> Texture2D:
	"""Symbol zu einem Namen."""
	if asset_stem == "":
		return null
	return icon_for(asset_stem)


static func action_button(button: Button, key: String, text: String) -> void:
	"""Versieht einen Knopf mit Symbol und Text aus den Sprachdateien."""
	if button == null:
		return
	button.tooltip_text = text
	var icon := icon_for(key)
	if icon != null:
		button.icon = icon
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 24)


static func unit_tooltip(unit_id: String) -> String:
	"""Beschreibungstext einer Einheit."""
	var def: Dictionary = GameData.units.get(unit_id, {})
	if def.is_empty():
		return ""
	var lines: Array[String] = []
	lines.append(GameData.unit_name(unit_id))
	var epoch := int(def.get("epoch", 1))
	lines.append(Loc.t("Epoche %d") % epoch)
	lines.append(Loc.t("Lebenspunkte: %d") % int(def.get("hp", 0)))
	var attack := int(def.get("attack", 0))
	if attack > 0:
		lines.append(Loc.t("Angriff: %d") % attack)
	var range_value := float(def.get("range", 0.0))
	if range_value > 0.0:
		lines.append(Loc.t("Reichweite: %.0f") % range_value)
	var speed := float(def.get("speed", 0.0))
	if speed > 0.0:
		lines.append(Loc.t("Geschwindigkeit: %.1f") % speed)
	var pop := int(def.get("pop", 1))
	if pop > 1:
		lines.append(Loc.t("Bevölkerung: %d") % pop)
	var cost: Dictionary = def.get("cost", {})
	if not cost.is_empty():
		lines.append(Loc.t("Kosten: %s") % cost_text(cost))
	var build_time := float(def.get("build_time", 0.0))
	if build_time > 0.0:
		lines.append(Loc.t("Bauzeit: %.0f") % build_time)
	var special := String(def.get("special", ""))
	if not special.is_empty():
		lines.append(Loc.text_of("special", special))
	return "\n".join(lines)


# Aufgaben, die sich nicht aus den Werten ablesen lassen (Zahlen: scripts/game/economy/economy_system.gd)
const DUTIES := {
	"house": "Wohnraum: 5 Plätze, 7 ab Epoche 6, 10 ab Epoche 10. Bestehende Häuser wachsen mit.",
	"temple": "Bürger im Umkreis arbeiten 10 % schneller, der Epochenaufstieg kostet 5 % weniger. Mehrere Tempel zählen einmal.",
	"hospital": "Heilt Bürger, Fußsoldaten und Reiter im Umkreis.",
	"university": "Alle Forschungen laufen 15 % schneller. Mehrere Universitäten zählen einmal.",
}


# Einheitengruppen in der Reihenfolge der Anzeige
const GROUPS := {
	"citizen": "Bürger", "infantry": "Fußsoldaten", "ranged": "Fernkämpfer", "cavalry": "Reiter", "siege": "Belagerungswaffen",
	"armor": "Panzer", "cyber": "Kampfroboter", "naval": "Schiffe", "air": "Flugzeuge",
}


static func _trained_groups(building_id: String) -> Array[String]:
	"""Gruppen, die das Gebaeude wirklich ausbildet (aus den Einheiten, nicht aus der Liste des Gebaeudes)."""
	if building_id == "drone_station":
		return [Loc.t("Drohnen")]
	var place := "town_center" if building_id == "settlement" else building_id
	var roles := {}
	for unit_id in GameData.units:
		var unit: Dictionary = GameData.units[unit_id]
		if unit.get("trained_at", []).has(place):
			roles[String(unit.get("role", ""))] = true
	var names: Array[String] = []
	for role in GROUPS:
		if roles.has(role):
			names.append(Loc.t(GROUPS[role]))
	return names


static func building_tooltip(building_id: String) -> String:
	var def: Dictionary = GameData.buildings.get(building_id, {})
	if def.is_empty():
		return ""
	var lines: Array[String] = []
	lines.append(GameData.building_name(building_id))
	lines.append(Loc.t("Epoche %d") % int(def.get("epoch", 1)))
	lines.append(Loc.t("Lebenspunkte: %d") % int(def.get("hp", 0)))
	var cost: Dictionary = def.get("cost", {})
	if not cost.is_empty():
		lines.append(Loc.t("Kosten: %s") % cost_text(cost))
	var build_time := float(def.get("build_time", 0.0))
	if build_time > 0.0:
		lines.append(Loc.t("Bauzeit: %.0f") % build_time)
	var pop_cap := int(def.get("pop_cap", 0))
	if pop_cap > 0 and building_id != "house":
		lines.append(Loc.t("Bevölkerungskapazität: %d") % pop_cap)
	var vision := float(def.get("vision", 0.0))
	if vision > 0.0:
		lines.append(Loc.t("Sichtweite: %.0f") % vision)
	var size: Array = def.get("size", [0, 0, 0])
	if size.size() >= 3:
		lines.append(Loc.t("Grundfläche: %d x %d") % [int(size[0]), int(size[2])])
	var trains := _trained_groups(building_id)
	if not trains.is_empty():
		lines.append(Loc.t("Trainiert: %s") % ", ".join(trains))
	var research: Array = def.get("research", [])
	if not research.is_empty():
		var fields: Array[String] = []
		for field in research:
			fields.append(Loc.name_of("category", String(field), String(field)))
		lines.append(Loc.t("Forschung: %s") % ", ".join(fields))
	if DUTIES.has(building_id):
		# Je Satz eine Zeile, sonst wird der Hinweis breiter als der halbe Bildschirm
		lines.append(Loc.t(DUTIES[building_id]).replace(". ", ".\n"))
	return "\n".join(lines)


static func tech_tooltip(tech_id: String) -> String:
	var def: Dictionary = GameData.techs.get(tech_id, {})
	if def.is_empty():
		return ""
	var lines: Array[String] = []
	lines.append(GameData.tech_name(tech_id))
	lines.append(Loc.t("Kategorie: %s") % Loc.name_of("category", String(def.get("category", "")), String(def.get("category", ""))))
	lines.append(Loc.t("Epoche %d") % int(def.get("epoch", 1)))
	var cost: Dictionary = def.get("cost", {})
	if not cost.is_empty():
		lines.append(Loc.t("Kosten: %s") % cost_text(cost))
	var time := float(def.get("time", 0.0))
	if time > 0.0:
		lines.append(Loc.t("Forschungszeit: %.0f") % time)
	var requires: Array = def.get("requires", [])
	if not requires.is_empty():
		lines.append(Loc.t("Voraussetzungen: %s") % _list_names(requires))
	var text := String(def.get("text", ""))
	if not text.is_empty():
		lines.append(Loc.text_of("effect", text))
	return "\n".join(lines)


static func _list_names(ids: Array) -> String:
	var names: Array[String] = []
	for entry in ids:
		var id := String(entry)
		names.append(GameData.tech_name(id))
	return ", ".join(names)


static func cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for key in cost.keys():
		var id := String(key)
		var label := Loc.t("res_" + id)
		parts.append("%d %s" % [int(cost[key]), label])
	return ", ".join(parts)


static func attach(button: Control, text: String, icon_stem: String = "") -> void:
	"""Hängt Tooltip-Text und Symbol an einen Knopf."""
	if button == null or text.is_empty():
		return
	button.tooltip_text = text
	if not icon_stem.is_empty():
		var icon := icon_for(icon_stem)
		if icon != null:
			button.icon = icon
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 28)
