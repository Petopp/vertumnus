extends Node
# Hinweistexte im Fenster (python3 tests/run.py hinweise): Alle Hinweise in vier Sprachen auf Rohschluessel,
# offene Platzhalter und Breite pruefen; dazu echte Mauszeiger-Hinweise ueber Befehlsknoepfen mit Bildern.

const Tooltips := preload("res://scripts/ui/tooltips.gd")

var main: Node
var world: Node
var bad := 0
var dir := OS.get_environment("SHOTDIR")


func _ready() -> void:
	if get_tree().root.has_meta("hinweise"):
		queue_free()
		return
	get_tree().root.set_meta("hinweise", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _mouse(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = Vector2(3, 0)
	get_viewport().push_input(event, true)


func _tip_window() -> Window:
	for node in get_tree().root.find_children("*", "PopupPanel", true, false):
		if node.visible and node.theme_type_variation == "TooltipPanel":
			return node
	return null


func _hover(kind: String, type_id: String, wanted: String, language: String) -> void:
	var me: int = world.local_id
	var spot: Vector3 = world._player_center(me) + Vector3(22, 0, 14)
	var id: int = world._create_building(type_id, me, spot, true)
	world.selected = [id]
	world.hud_sys._rebuild_commands(true)
	await _wait(0.4)
	var found: Button = null
	for child in world.buttons_box.get_children():
		if child is Button and child.tooltip_text.begins_with(wanted):
			found = child
	_check("%s: Knopf %s vorhanden" % [type_id, wanted], found != null)
	if found != null:
		# Echten Mauszeiger setzen: Hinweise erscheinen nur, wenn die Maus wirklich im Fenster steht
		get_window().grab_focus()
		var spot_on := found.get_global_transform_with_canvas() * (found.size * 0.5)
		get_viewport().warp_mouse(spot_on + Vector2(0, -60))
		await _wait(0.2)
		get_viewport().warp_mouse(spot_on)
		_mouse(spot_on)
		await _wait(1.0)
		var tip := _tip_window()
		_check("%s: Hinweis erscheint (%s)" % [wanted, language], tip != null, "unter der Maus: %s" % get_viewport().gui_get_hovered_control())
		if tip != null:
			var screen := get_tree().root.get_visible_rect().size
			_check("%s: Hinweis liegt ganz im Bild" % wanted, tip.position.x >= 0 and tip.position.y >= 0
				and tip.position.x + tip.size.x <= screen.x + 1 and tip.position.y + tip.size.y <= screen.y + 1,
				"%s + %s in %s" % [tip.position, tip.size, screen])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("hinweis_%s_%s_%s.png" % [kind, type_id, language]))
	world._remove_building_quietly(id)
	await _wait(0.2)


func _texts(language: String) -> void:
	var font := ThemeDB.fallback_font
	var label := Label.new()
	label.theme_type_variation = "TooltipLabel"
	world.command_panel.add_child(label)
	font = label.get_theme_font("font")
	var px := label.get_theme_font_size("font_size")
	label.queue_free()
	var all := {}
	for id in GameData.units:
		all["Einheit " + id] = Tooltips.unit_tooltip(id)
	for id in GameData.buildings:
		all["Gebaeude " + id] = Tooltips.building_tooltip(id)
	for id in GameData.techs:
		all["Forschung " + id] = Tooltips.tech_tooltip(id)
	var wide: Array = []
	var broken: Array = []
	for key in all:
		var text: String = all[key]
		if text.is_empty() or text.contains("%") and text.contains("%d") or text.contains("res_") or text.contains("null"):
			broken.append(key)
		for raw in ["infantry", "ranged", "cavalry", "siege", "naval", "armor", "cyber"]:
			if text.contains(": " + raw) or text.contains(", " + raw):
				broken.append(key + " (" + raw + ")")
		var width := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		wide.append([width, key])
	wide.sort_custom(func(a, b): return a[0] > b[0])
	_check("%s: %d Hinweise ohne leere oder rohe Texte" % [language, all.size()], broken.is_empty(), str(broken.slice(0, 6)))
	var over := wide.filter(func(w): return w[0] > 900.0)
	_check("%s: kein Hinweis breiter als 900 Punkte" % language, over.is_empty(), "%d zu breit, breiteste: %s" % [over.size(), str(wide.slice(0, 4))])


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	world = main.world
	# Hinweise als Teil des Bildes statt als eigenes Fenster, sonst fehlen sie auf dem Foto
	get_tree().root.gui_embed_subwindows = true
	for pid in world.players:
		world.players[pid]["ai"] = false
	var before := Loc.current_language
	for language in ["de", "en", "fr", "es"]:
		Loc.load_language(language)
		_texts(language)
	Loc.load_language(before)
	var me: int = world.local_id
	for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
		world.players[me][key] = 90000
	# Vollbildwechsel und Fensterwechsel abwarten, sonst geht die erste Mausbewegung verloren
	get_window().grab_focus()
	await _wait(2.0)
	for case in [[3, "archery_range", "simple_bowman"], [5, "siege_factory", "catapult"], [11, "factory", "panzer"], [14, "cyber_factory", "ares"]]:
		world.players[me]["epoch"] = case[0]
		if not GameData.buildings.has(case[1]):
			print("T Gebaeude fehlt: ", case[1], " vorhanden: ", GameData.buildings.keys())
			continue
		var list: Array = GameData.trains_units(case[1], case[0], case[0])
		var pick := String(case[2]) if list.has(case[2]) else String(list[0])
		await _hover("einheit", case[1], GameData.unit_name(pick), before)
	print("T Fehler gesamt ", bad)
	get_tree().quit()
