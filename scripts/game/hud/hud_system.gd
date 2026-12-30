extends RefCounted
# Ausgelagert aus world.gd (Version 0.1.5). Zugriff auf den Weltzustand ueber `w`.

var w: GameWorld

const ModelVisualScript := preload("res://scripts/game/model_visual.gd")
const Tooltips := preload("res://scripts/ui/tooltips.gd")
const UiSkinScript := preload("res://scripts/ui/ui_skin.gd")
const CostButton := preload("res://scripts/ui/cost_button.gd")


## Ton beim Abschluss einer Forschung: ein Zehntel leiser als die uebrigen Hinweise
const RESEARCH_DB := -0.92
var finds_button: Button
## Zuletzt gesehene Epoche und Zahl der Forschungen je Spieler
var progress := {}


func _init(world: GameWorld) -> void:
	w = world


func _missing_text(cost: Dictionary) -> String:
	var player: Dictionary = w.players.get(w.local_id, {})
	var parts: Array[String] = []
	for key in cost.keys():
		var lack := int(cost[key]) - int(player.get(key, 0))
		if lack > 0:
			parts.append("%d %s" % [lack, Loc.t(w.RESOURCE_NAMES.get(key, key))])
	return "" if parts.is_empty() else Loc.t("Fehlt: ") + ", ".join(parts)


func _update_affordability() -> void:
	"""Unbezahlbare Knoepfe rot abdunkeln und Verbrauch kurz einblenden."""
	for child in w.buttons_box.find_children("*", "Button", true, false):
		if not child.has_meta("cost"):
			continue
		var lack := _missing_text(child.get_meta("cost"))
		child.modulate = Color.WHITE if lack == "" else Color(1.0, 0.42, 0.38, 0.8)
		var base: String = child.get_meta("tip")
		child.tooltip_text = base if lack == "" else base + "\n" + lack
		child.set_meta("stock", w.players.get(w.local_id, {}))
	var player: Dictionary = w.players.get(w.local_id, {})
	var spent: Array[String] = []
	for key in w.RESOURCE_NAMES:
		var value := int(player.get(key, 0))
		if value < int(w.last_resources.get(key, value)):
			spent.append("-%d %s" % [int(w.last_resources[key]) - value, Loc.t(w.RESOURCE_NAMES[key])])
		w.last_resources[key] = value
	if spent.is_empty():
		return
	if w.spend_label == null:
		w.spend_label = Label.new()
		w.spend_label.add_theme_font_size_override("font_size", 20)
		w.spend_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
		w.spend_label.add_theme_color_override("font_outline_color", Color.BLACK)
		w.spend_label.add_theme_constant_override("outline_size", 6)
		w.spend_label.position = Vector2(24, 62)
		var layer := CanvasLayer.new()
		layer.layer = 20
		w.add_child(layer)
		layer.add_child(w.spend_label)
	w.spend_label.text = "   ".join(spent)
	w.spend_label.modulate.a = 1.0
	if w.spend_tween != null:
		w.spend_tween.kill()
	w.spend_tween = w.create_tween()
	w.spend_tween.tween_interval(1.8)
	w.spend_tween.tween_property(w.spend_label, "modulate:a", 0.0, 0.7)


func _update_idle_button() -> void:
	var count := 0
	for entity in w.entities.values():
		if int(entity.get("owner", -1)) == w.local_id and String(entity.get("role", "")) == "citizen" and String(entity.get("state", "idle")) == "idle":
			count += 1
	if w.idle_alert == null:
		if count == 0:
			return
		var panel := w.build_sys._hud_panel(Control.PRESET_BOTTOM_LEFT, Vector2.ZERO)
		(panel.get_parent() as MarginContainer).add_theme_constant_override("margin_bottom", 206)
		w.idle_alert = Button.new()
		w.idle_alert.icon = GameData.icon_for("citizen", "citizen")
		w.idle_alert.expand_icon = true
		w.idle_alert.custom_minimum_size = Vector2(120, 46)
		w.idle_alert.tooltip_text = Loc.t("Untätigen Bürger auswählen (Taste . oder Komma)")
		w.idle_alert.pressed.connect(func():
			w._on_idle_worker()
			w._focus_selection())
		panel.add_child(w.idle_alert)
	(w.idle_alert.get_parent() as Control).visible = count > 0
	w.idle_alert.text = Loc.t("%d frei (.)") % count


func finds() -> Array:
	"""Schilder des Geologen (eigene und die von Verbuendeten), auf denen noch nichts steht. Nahe am Haupthaus zuerst."""
	var home := w._player_center(w.local_id)
	var list: Array = w.sign_ids.keys().filter(func(id): return w.nodes.has(id))
	list.sort_custom(func(a, b): return home.distance_squared_to(w.nodes[a]["pos"]) < home.distance_squared_to(w.nodes[b]["pos"]))
	return list


func show_next_find() -> void:
	var list := finds()
	if list.is_empty():
		return
	AudioManager.play_ui("click")
	var id: int = list[(list.find(w.selected_node) + 1) % list.size()]
	w.build_menu = false
	w.tech_menu = false
	w.selected.clear()
	w.selected_node = id
	w.camera_rig.position = w.nodes[id]["pos"]
	_rebuild_commands(true)
	_update_selection_rings()


func _update_finds_button() -> void:
	"""Knopf ueber dem der freien Buerger: springt von Fund zu Fund."""
	var count: int = w.sign_ids.keys().filter(func(id): return w.nodes.has(id)).size()
	if finds_button == null:
		if count == 0:
			return
		var panel := w.build_sys._hud_panel(Control.PRESET_BOTTOM_LEFT, Vector2.ZERO)
		(panel.get_parent() as MarginContainer).add_theme_constant_override("margin_bottom", 274)
		finds_button = Button.new()
		finds_button.icon = GameData.icon_for("geologist", "citizen")
		finds_button.expand_icon = true
		finds_button.custom_minimum_size = Vector2(120, 46)
		finds_button.pressed.connect(show_next_find)
		panel.add_child(finds_button)
	(finds_button.get_parent() as Control).visible = count > 0
	if count == int(finds_button.get_meta("count", -1)):
		return
	finds_button.set_meta("count", count)
	finds_button.text = Loc.t("%d Funde (N)") % count
	var goods := {}
	for id in finds():
		goods[w.nodes[id]["ore"]] = int(goods.get(w.nodes[id]["ore"], 0)) + 1
	var lines: Array = [Loc.t("Nächsten Bodenschatz zeigen, auf dem noch nichts gebaut ist (Taste N)")]
	for ore in goods:
		lines.append("%s: %d" % [Loc.t(w.RESOURCE_NAMES[ore]), goods[ore]])
	finds_button.tooltip_text = "\n".join(PackedStringArray(lines))


func _watch_progress() -> void:
	"""Meldet auf jedem Rechner selbst, wenn ein anderer Spieler aufsteigt; Mitspielern auch den eigenen Fortschritt."""
	var lines: Array = []
	for pid in w.players:
		var player: Dictionary = w.players[pid]
		var epoch := int(player.get("epoch", 1))
		var techs: Array = player.get("techs", [])
		var before: Dictionary = progress.get(pid, {})
		progress[pid] = {"epoch": epoch, "techs": techs.size()}
		if before.is_empty():
			continue
		if int(pid) != w.local_id:
			if epoch > int(before["epoch"]):
				lines.append(Loc.t("%s steigt auf: %s") % [String(player.get("name", "?")), GameData.epoch_name(epoch)])
		elif not Net.is_host:
			# Beim Gastgeber meldet das economy_system.gd
			if epoch > int(before["epoch"]):
				lines.append(Loc.t("msg_epoch_up") % GameData.epoch_name(epoch))
				AudioManager.play_ui("epoch")
			elif techs.size() > int(before["techs"]):
				lines.append(Loc.t("msg_researched") % GameData.tech_name(String(techs[-1])))
				AudioManager.play_ui("research", RESEARCH_DB)
	if lines.is_empty():
		return
	if w.message_timer > 1.0 and w.message_label.text != "":
		# Eine noch frische Meldung nicht verdraengen
		lines.push_front(w.message_label.text.get_slice("\n", w.message_label.text.get_slice_count("\n") - 1))
	w._show_message("\n".join(PackedStringArray(lines)))


func _techs_in_progress() -> Array:
	var running: Array = []
	for entity in w.entities.values():
		if int(entity.get("owner", -1)) == w.local_id:
			for entry in entity.get("queue", []):
				if String(entry).begins_with("tech:"):
					running.append(String(entry).substr(5))
	return running


func _grey_out(button: Button, why: String) -> void:
	button.disabled = true
	button.modulate = Color(0.55, 0.55, 0.55, 0.6)
	button.tooltip_text += "\n" + why


func _update_site_labels() -> void:
	for id in w.entity_visuals.keys():
		var entry: Dictionary = w.entity_visuals[id]
		var entity: Dictionary = w.entities.get(id, {})
		if String(entity.get("kind", "")) != "building":
			continue
		var progress := float(entity.get("build_progress", 1.0))
		var scaffold: Node3D = entry.get("scaffold")
		if progress < 1.0 and scaffold == null and not w._is_barrier(String(entity["type"])):
			var epoch := int(w.players.get(int(entity["owner"]), {}).get("epoch", 1))
			var era := "stangen" if epoch <= 5 else ("balken" if epoch <= 9 else "stahl")
			scaffold = ModelVisualScript.new()
			scaffold.call("setup", "res://assets/vehicles/geruest_%s.glb" % era, "building", w._scaffold_size(entity), w._player_color(int(entity["owner"])), 0.0)
			scaffold.position = entity["pos"]
			w.visual_root.add_child(scaffold)
			(entry["root"] as Node3D).tree_exiting.connect(scaffold.queue_free)
			entry["scaffold"] = scaffold
		elif progress >= 1.0 and scaffold != null:
			scaffold.queue_free()
			entry.erase("scaffold")
		var label: Label3D = entry.get("site_label")
		if progress >= 1.0:
			if label != null:
				label.queue_free()
				entry.erase("site_label")
			continue
		if label == null:
			label = Label3D.new()
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			label.font_size = 64
			label.pixel_size = 0.012
			label.outline_size = 16
			label.position.y = w._footprint_radius(entity) + 1.6
			(entry["root"] as Node3D).add_child(label)
			entry["site_label"] = label
		label.text = "%d %%" % int(progress * 100.0)


const GOODS_FROM := {"planks": 3, "coal": 2, "metal": 5, "weapons": 5, "bricks": 3, "oil": 9, "fuel": 9, "bread": 4, "concrete": 10, "electronics": 12}
## Danach nur noch zu sehen, solange etwas davon da ist
const GOODS_UNTIL := {"planks": 9}


func _update_queue_row() -> void:
	"""Auftragsliste des gewaehlten Gebaeudes; Klick bricht einen Auftrag ab."""
	if w.queue_box == null:
		return
	var building_id := _first_selected_building()
	var building: Dictionary = w.entities.get(building_id, {})
	var queue: Array = building.get("queue", [])
	var current := "%d|%s" % [building_id, str(queue)]
	if current != w.queue_signature:
		w.queue_signature = current
		for child in w.queue_box.get_children():
			w.queue_box.remove_child(child)
			child.queue_free()
		for index in range(queue.size()):
			var unit_type := String(queue[index])
			var role := String(GameData.units.get(unit_type, {}).get("role", ""))
			var button := Button.new()
			button.custom_minimum_size = Vector2(36, 36)
			button.icon = GameData.icon_for(unit_type, role)
			if unit_type.begins_with("tech:"):
				button.icon = GameData.tech_icon(unit_type.substr(5))
			button.expand_icon = true
			var title := GameData.tech_name(unit_type.substr(5)) if unit_type.begins_with("tech:") else GameData.unit_name(unit_type)
			if unit_type == "epoch":
				var next := int(w.players.get(int(building["owner"]), {}).get("epoch", 1)) + 1
				title = Loc.t("Aufstieg: ") + GameData.epoch_name(next)
				button.icon = GameData.button_icon("epoche_%02d" % next)
				if button.icon == null:
					button.icon = GameData.icon_for("town_center", "building")
			button.tooltip_text = Loc.t("%s - Klick bricht ab") % title
			button.pressed.connect(w._on_cancel_queue.bind(building_id, index))
			w.queue_box.add_child(button)
		if not queue.is_empty():
			var progress := Label.new()
			progress.name = "Progress"
			w.queue_box.add_child(progress)
	var label := w.queue_box.get_node_or_null("Progress") as Label
	if label != null and not queue.is_empty():
		var total := maxf(0.1, w.economy_sys._queue_duration(String(queue[0]), int(building.get("owner", w.local_id))))
		var done := clampf(1.0 - float(building.get("queue_time", total)) / total, 0.0, 1.0)
		label.text = "%d %%" % int(done * 100.0)


func _update_air_markers(building: Dictionary) -> void:
	"""Je Flugzeugklasse eine beschriftete Markierung, solange der Flughafen gewaehlt ist."""
	if w.air_markers == null:
		w.air_markers = Node3D.new()
		w.add_child(w.air_markers)
		var colors := {"fighter": Color(0.4, 0.8, 1.0), "bomber": Color(1.0, 0.75, 0.2), "atom": Color(1.0, 0.3, 0.25)}
		for air_class in w.AIR_CLASSES:
			var label := Label3D.new()
			label.name = air_class
			label.text = "↓ " + Loc.t(w.AIR_CLASS_NAMES[air_class])
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			label.font_size = 56
			label.outline_size = 14
			label.pixel_size = 0.022
			label.modulate = colors[air_class]
			w.air_markers.add_child(label)
	var points: Dictionary = building.get("air_rally", {}) if w._is_airbase(building) else {}
	for index in range(w.AIR_CLASSES.size()):
		var label: Label3D = w.air_markers.get_node(w.AIR_CLASSES[index])
		label.visible = points.has(w.AIR_CLASSES[index])
		if label.visible:
			label.position = points[w.AIR_CLASSES[index]] + Vector3(0.0, 2.0 + index * 1.6, 0.0)


func _update_rally_marker() -> void:
	"""Fahne am Sammelpunkt mit Bodenring und Linie vom Gebaeude; liegt immer sichtbar obenauf."""
	if w.rally_marker == null:
		w.rally_marker = Node3D.new()
		var material := _marker_material(w._player_color(w.local_id))
		var white := _marker_material(Color(1.0, 0.97, 0.85))
		var pole_mesh := CylinderMesh.new()
		pole_mesh.top_radius = 0.12
		pole_mesh.bottom_radius = 0.12
		pole_mesh.height = 4.6
		_marker_part(w.rally_marker, pole_mesh, white, Vector3(0.0, 2.3, 0.0))
		var flag_mesh := BoxMesh.new()
		flag_mesh.size = Vector3(1.9, 1.15, 0.12)
		_marker_part(w.rally_marker, flag_mesh, material, Vector3(1.02, 3.95, 0.0))
		var ring := TorusMesh.new()
		ring.inner_radius = 0.95
		ring.outer_radius = 1.25
		_marker_part(w.rally_marker, ring, material, Vector3(0.0, 0.2, 0.0))
		var dot := SphereMesh.new()
		dot.radius = 0.22
		dot.height = 0.44
		dot.radial_segments = 8
		dot.rings = 4
		for index in range(w.RALLY_DOTS):
			_marker_part(w.rally_marker, dot, material, Vector3.ZERO).name = "dot%d" % index
		w.add_child(w.rally_marker)
	var building: Dictionary = w.entities.get(_first_selected_building(), {})
	_update_air_markers(building)
	w.rally_marker.visible = bool(building.get("rally_set", false)) and building.get("type") != "airport"
	if not w.rally_marker.visible:
		return
	var goal: Vector3 = building["rally"]
	goal.y = maxf(w._terrain_height(goal.x, goal.z), w.SEA_LEVEL)
	w.rally_marker.position = goal
	# Punktlinie vom Gebaeuderand zur Fahne
	var origin: Vector3 = building["pos"]
	var way := Vector3(goal.x - origin.x, 0.0, goal.z - origin.z)
	var skip := w._footprint_radius(building) if String(building.get("kind", "")) == "building" else 4.0
	var length := way.length() - skip - 1.5
	# Weit entfernte Fahnen: Punkte weiter auseinander, damit die Linie bis zur Fahne reicht
	var gap := maxf(2.0, length / w.RALLY_DOTS)
	for index in range(w.RALLY_DOTS):
		var dot_node := w.rally_marker.get_node("dot%d" % index) as Node3D
		var along := skip + 0.6 + float(index) * gap
		dot_node.visible = along - skip < length
		if dot_node.visible:
			var spot := origin + way.normalized() * along
			spot.y = maxf(w._terrain_height(spot.x, spot.z), w.SEA_LEVEL) + 0.35
			dot_node.position = spot - goal


func _marker_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color.r, color.g, color.b, 0.95)
	# Ueber Gebaeuden und Nebel zeichnen
	material.no_depth_test = true
	material.render_priority = 20
	return material


func _marker_part(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = at
	parent.add_child(part)
	return part


func good_icon(good: String) -> Texture2D:
	return (w.hud_labels[good].get_parent().get_child(0) as TextureRect).texture if w.hud_labels.has(good) else null


func sign_text(node: Dictionary) -> String:
	var stock: String = Loc.t("unbegrenzt") if w.infinite_resources else str(int(ceil(float(node["amount"]))))
	var advice: String = Loc.t("Hier lohnt sich eine Grube")
	if String(node["ore"]) == "oil":
		advice = Loc.t("Hier lohnt sich eine Bohrinsel") if w._terrain_height(node["pos"].x, node["pos"].z) < w.SEA_LEVEL else Loc.t("Hier lohnt sich eine Ölpumpe")
	return "\n".join([Loc.t("Bodenschatz: %s") % Loc.t(w.RESOURCE_NAMES[node["ore"]]), Loc.t("Menge: %s") % stock, advice])


func _update_node_info() -> bool:
	"""Zeigt Art und Fuellstand des angeklickten Vorkommens."""
	if w.node_ring == null:
		w.node_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.0
		torus.outer_radius = 1.14
		w.node_ring.mesh = torus
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(1.0, 0.95, 0.6)
		w.node_ring.material_override = material
		w.add_child(w.node_ring)
	if not w.selected.is_empty() or not w.nodes.has(w.selected_node):
		w.node_ring.visible = false
		return false
	var node: Dictionary = w.nodes[w.selected_node]
	w.node_ring.visible = true
	w.node_ring.position = node["pos"] + Vector3.UP * 0.15
	var kind := String(node["kind"])
	var animal_title: String = {"deer": Loc.t("Hirsch"), "elephant": Loc.t("Elefant")}.get(String(node.get("animal", "")), "")
	if node.has("farm"):
		return false
	if kind == "sign":
		w.info_icon.texture = good_icon(String(node["ore"]))
		w.info_label.text = sign_text(node)
		return true
	var title: String = animal_title if animal_title != "" else {"wood": Loc.t("Baum"), "food": Loc.t("Beerenbusch"), "gold": Loc.t("Goldvorkommen"), "stone": Loc.t("Steinvorkommen"), "iron": Loc.t("Eisenvorkommen"), "coal": Loc.t("Kohlevorkommen")}.get(kind, kind)
	var resource := String(node.get("resource", kind))
	var workers := 0
	for entity in w.entities.values():
		if int(entity.get("gather_node", 0)) == w.selected_node and int(entity.get("owner", -1)) == w.local_id and String(entity.get("state", "")) in ["to_node", "gather", "to_drop"]:
			workers += 1
	w.info_icon.texture = null
	if node.has("dead"):
		title += Loc.t(" (erlegt)")
	var stock := "%d / %d" % [int(ceil(float(node["amount"]))), int(node.get("max_amount", node["amount"]))]
	if w.infinite_resources and not node.has("animal"):
		stock = Loc.t("unbegrenzt")
	w.info_label.text = Loc.t("%s\n%s: %s\nBürger daran: %d") % [title, Loc.t(w.RESOURCE_NAMES.get(resource, resource)), stock, workers]
	return true


func _update_selected_info() -> void:
	if w.info_label == null:
		return
	var info_panel := w.info_label.get_parent().get_parent() as Control
	info_panel.visible = not w.selected.is_empty() or w.nodes.has(w.selected_node)
	if _update_node_info():
		return
	if w.selected.is_empty():
		w.info_icon.texture = null
		w.info_label.text = Loc.t("hud_no_selection")
		return
	var id := int(w.selected[0])
	var entity: Dictionary = w.entities.get(id, {})
	if entity.is_empty():
		w.info_icon.texture = null
		w.info_label.text = Loc.t("hud_no_selection")
		return
	var type_id := String(entity.get("type", ""))
	var kind := String(entity.get("kind", ""))
	var def := w._def_of(entity)
	w.info_icon.texture = GameData.icon_for(type_id, String(def.get("role", "")))
	var name := GameData.building_name(type_id)
	if kind != "building":
		name = GameData.unit_name(type_id)
	var lines: Array = [name]
	if kind == "building":
		var progress := float(entity.get("build_progress", 1.0))
		if progress < 0.999:
			lines.append(Loc.t("Baustelle: %d %%") % int(progress * 100.0))
		lines.append(Loc.t("HP: %d / %d") % [int(entity.get("hp", 0)), int(entity.get("max_hp", 0))])
		if int(def.get("attack", 0)) > 0:
			lines.append(Loc.t("Angriff: %d") % int(def.get("attack", 0)))
		if int(def.get("pop_cap", 0)) > 0:
			lines.append(Loc.t("Bevölkerung: +%d") % w.economy_sys.room_of(type_id, int(entity.get("owner", -1))))
		var queue: Array = entity.get("queue", [])
		if not queue.is_empty():
			lines.append(Loc.t("Warteschlange: %d") % queue.size())
		if w.workshop_sys.places(type_id) > 0 and progress >= 0.999:
			lines.append_array(w.workshop_sys.info_lines(entity))
		elif Tooltips.workers_text(type_id) != "":
			lines.append(Tooltips.workers_text(type_id))
		if w.power_sys.is_plant(entity) and progress >= 0.999:
			lines.append_array(w.power_sys.info_lines(entity))
		if bool(entity.get("concrete", false)):
			lines.append(Loc.t("Aus Beton gebaut: +40 % Leben"))
		if bool(entity.get("brick", false)):
			lines.append(Loc.t("Aus Ziegeln gebaut: +25 % Leben"))
		if type_id == "oil_rig" and progress >= 0.999:
			lines.append(Loc.t("Im Tank: %d / %d Öl") % [int(entity.get("store", 0.0)), int(w.oil_sys.STORE)])
			lines.append((Loc.t("Öltanker holen es ab, unbegrenzt") if w.infinite_resources else Loc.t("Öltanker holen es ab, noch %d übrig") % int(entity.get("left", 0))) if int(entity.get("left", 0)) > 0 else Loc.t("Hier liegt kein Öl, es gibt nichts zu fördern"))
		if type_id == "airport":
			lines.append(Loc.t("Flugzeuge im Hangar: %d / %d") % [w.flight_sys._hangared(id).size(), w.AIRPORT_SLOTS])
		if type_id == w.drone_sys.STATION:
			lines.append(Loc.t("Drohnen: %d / %d") % [w.drone_sys.count(int(entity.get("owner", -1))), w.drone_sys.limit(int(entity.get("owner", -1)))])
			if w.courier_sys.count(int(entity.get("owner", -1))) > 0:
				lines.append(Loc.t("Transportdrohnen: %d / %d") % [w.courier_sys.count(int(entity.get("owner", -1))), w.courier_sys.limit(int(entity.get("owner", -1)))])
		if w.drone_sys.is_base(entity):
			lines.append(Loc.t("Landeplätze belegt: %d / %d") % [w.drone_sys.landed_at(id), w.drone_sys.pads(entity).size()])
	else:
		lines.append(Loc.t("HP: %d / %d") % [int(entity.get("hp", 0)), int(entity.get("max_hp", 0))])
		if int(def.get("attack", 0)) > 0:
			lines.append(Loc.t("Angriff: %d") % int(def.get("attack", 0)))
		if float(def.get("range", 0.0)) > 2.0:
			lines.append(Loc.t("Reichweite: %.1f") % float(def.get("range", 0.0)))
		if float(def.get("splash_radius", 0.0)) > 0.0:
			lines.append(Loc.t("Flächenschaden: %.1f") % float(def.get("splash_radius", 0.0)))
		var workplace: Dictionary = w.entities.get(w.workshop_sys.workplace(entity), {})
		if workplace.is_empty():
			lines.append(Loc.t("Bevölkerung: %d") % int(def.get("pop", 1)))
		else:
			lines.append(Loc.t("Arbeitet hier: %s") % GameData.building_name(String(workplace["type"])))
			lines.append(Loc.t("Zählt dort nicht zur Bevölkerung"))
		if w._is_plane(entity):
			lines.append(Loc.t("Treibstoff: %d %%") % int(100.0 * float(entity.get("fuel", 0.0)) / w.flight_sys._flight_time(entity)))
		if type_id == w.drone_sys.SWARM:
			lines.append(Loc.t("Drohnen im Schwarm: %d / %d") % [w.drone_sys.swarm_count(entity), w.drone_sys.SWARM_SIZE])
		if bool(entity.get("armed", false)):
			lines.append(Loc.t("Gut bewaffnet: +15 % Angriff, +10 % Leben"))
		if bool(entity.get("wired", false)):
			lines.append(Loc.t("Mit Elektronik: +15 % Angriff, +10 % Leben"))
		if w.courier_sys.is_courier(entity):
			var ware := String(entity.get("ware", ""))
			if ware != "":
				lines.append(Loc.t("Bringt %s ins Lager") % Loc.t(w.RESOURCE_NAMES[ware]))
			elif String(entity.get("state", "")) == "ferry":
				lines.append(Loc.t("Holt Ware ab"))
			else:
				lines.append(Loc.t("Sucht einen Betrieb, in dem gearbeitet wird"))
		if type_id == "oil_tanker":
			lines.append(Loc.t("Ladung: %d / %d Öl") % [int(entity.get("carry", 0.0)), int(w.oil_sys.LOAD)])
		if type_id in ["geologist", "survey_ship"]:
			lines.append(Loc.t("Untersucht den Boden …") if String(entity.get("state", "")) == "survey" else Loc.t("Sucht dort, wo er stehen bleibt"))
		if w.drone_sys.is_drone(entity):
			lines.append(Loc.t("Akku: %d %%") % int(100.0 * float(entity.get("fuel", 0.0)) / w.drone_sys.battery(type_id)))
			if bool(entity.get("jammed", false)):
				lines.append(Loc.t("Funk gestört"))
			elif String(entity.get("air_state", "")) == "return":
				lines.append(Loc.t("Fliegt zum Laden"))
			elif w.drone_sys.is_docked(entity) and float(entity.get("fuel", 0.0)) < w.drone_sys.battery(type_id):
				lines.append(Loc.t("Lädt an der Station"))
		elif type_id == w.drone_sys.JAMMER:
			lines.append(Loc.t("Störradius: %d") % int(w.drone_sys.JAM_RADIUS))
	lines.append(Loc.t("Epoche: %s") % GameData.epoch_name(int(def.get("epoch", 1))))
	var cost: Dictionary = def.get("cost", {})
	if not cost.is_empty():
		lines.append(Loc.t("Kosten: ") + _cost_text(cost))
	w.info_label.text = "\n".join(lines)


func _update_health_bars() -> void:
	for raw_id in w.entity_visuals.keys():
		var id := int(raw_id)
		var entry: Dictionary = w.entity_visuals[id]
		if not entry.has("health_bg"):
			continue
		var entity: Dictionary = w.entities.get(id, {})
		if entity.is_empty():
			continue
		var hp := float(entity.get("hp", 1))
		var max_hp := maxf(1.0, float(entity.get("max_hp", 1)))
		var ratio := clampf(hp / max_hp, 0.0, 1.0)
		var bg: MeshInstance3D = entry["health_bg"]
		var fg: MeshInstance3D = entry["health_fg"]
		var material: StandardMaterial3D = entry["health_mat"]
		var visible_bar := w.selected.has(id) or ratio < 0.999
		bg.visible = visible_bar
		fg.visible = visible_bar
		if visible_bar and entry.get("bar_ratio", -1.0) != ratio:
			entry["bar_ratio"] = ratio
			# Breite im Netz selbst kuerzen: so bleibt die Leiste links buendig,
			# egal wie die Kamera gedreht ist
			var quad := fg.mesh as QuadMesh
			var width := 1.15 * maxf(0.02, ratio)
			quad.size = Vector2(width, quad.size.y)
			quad.center_offset = Vector3(-(1.15 - width) * 0.5, 0.0, 0.0)
			material.albedo_color = Color(1.0 - ratio, ratio, 0.12, 1.0)


func _update_selection_rings() -> void:
	var shop := _selected_shop()
	for raw_id in w.entity_visuals.keys():
		var id := int(raw_id)
		var visual: Dictionary = w.entity_visuals[id]
		var ring: MeshInstance3D = visual["ring"]
		# Beim Gebaeude auch die Leute zeigen, die dort arbeiten
		ring.visible = w.selected.has(id) or (shop > 0 and w.workshop_sys.workplace(w.entities.get(id, {})) == shop)


func _selected_shop() -> int:
	"""Das eine ausgewaehlte eigene Gebaeude, wenn dort Buerger arbeiten koennen, sonst 0."""
	if w.selected.size() != 1:
		return 0
	var building: Dictionary = w.entities.get(int(w.selected[0]), {})
	return int(w.selected[0]) if int(building.get("owner", -1)) == w.local_id and w.workshop_sys.places(String(building.get("type", ""))) > 0 else 0


func _select_workers(ids: Array) -> void:
	w.selected.assign(ids.filter(func(id): return w.entities.has(id)))
	_rebuild_commands(true)
	_update_selection_rings()


func _add_worker_buttons(building_id: int) -> void:
	"""Je Arbeiter ein Knopf: ein Klick waehlt ihn aus, dann laesst er sich wegschicken."""
	var workers: Array = w.workshop_sys.workers_of(building_id)
	if workers.is_empty():
		return
	for id in workers:
		var type_id := String(w.entities[id]["type"])
		var button := _add_icon_button(GameData.icon_for(type_id, "citizen"), Loc.t("Arbeitet hier. Klick: auswählen"), _select_workers.bind([id]), 46)
		button.set_meta("no_caption", true)
	if workers.size() > 1:
		_add_button(Loc.t("Alle Arbeiter auswählen"), _select_workers.bind(workers))


func _rebuild_commands(force: bool = false) -> void:
	_label_duplicate_icons.call_deferred()
	if w.command_panel != null:
		w.command_panel.visible = not w.selected.is_empty() or w.build_menu or w.tech_menu or w._clearable(w.selected_node)
	_update_selected_label()
	if w.buttons_box == null:
		return
	var player: Dictionary = w.players.get(w.local_id, {})
	var signature := "%s|%d|%d|%d|%s|%s|%s" % [
		str(w.selected), int(player.get("epoch", 1)),
		player.get("techs", []).size(), int(player.get("pop", 0)),
		w.build_mode, str(w.build_menu), str(w.tech_menu),
	]
	if w.tech_menu:
		signature += str(_techs_in_progress())
	if _selected_shop() > 0:
		signature += "w" + str(w.workshop_sys.workers_of(_selected_shop()))
	if w.selected.size() > 0:
		signature += str(bool(w.entities.get(w.selected[0], {}).get("paused", false)))
	if w.selected.is_empty() and w._clearable(w.selected_node):
		signature += "n%d" % w.selected_node
	for raw_id in w.selected:
		var carried: Dictionary = w.entities.get(raw_id, {})
		if w.TRANSPORTS.has(String(carried.get("type", ""))):
			signature += "c%d" % int(carried.get("cargo_count", carried.get("cargo", []).size()))
	if not w.selected.is_empty() and w._is_airbase(w.entities.get(w.selected[0], {})):
		signature += str(_assigned_planes(int(w.selected[0])))
	if not force and signature == w.menu_signature:
		return
	w.menu_signature = signature
	for child in w.buttons_box.get_children():
		w.buttons_box.remove_child(child)
		child.queue_free()
	w.buttons_box.columns = 10

	if w.build_menu:
		_add_icon_button(GameData.button_icon("menu_cancel"), Loc.t("hud_cancel") + " (Esc)",
			w._cancel_menu, 46)
		for type_id in GameData.buildable_buildings(int(player.get("epoch", 1))):
			var building: Dictionary = GameData.buildings[type_id]
			var cost := w._civ_cost(building.get("cost", {}), w.local_id, String(type_id))
			var hint := GameData.building_name(type_id)
			if not cost.is_empty():
				hint += "\n" + Tooltips.cost_text(cost)
			var button := _add_icon_button(_building_icon(String(type_id)),
				Tooltips.building_tooltip(String(type_id), cost), w._on_build_selected.bind(String(type_id)), 46)
			button.set_meta("hint", hint)
			button.set_meta("cost", cost)
			button.set_meta("tip", button.tooltip_text)
		return

	if w.tech_menu:
		var building_id := _first_selected_building()
		if building_id > 0:
			_add_icon_button(GameData.button_icon("menu_cancel"), Loc.t("hud_back") + " (Esc)",
				w._close_tech, 46)
			var building: Dictionary = w.entities[building_id]
			var available := GameData.techs_for_building(String(building.get("type", "")), int(player.get("epoch", 1)), player.get("techs", []))
			var running := _techs_in_progress()
			for tech_id in available:
				var tech: Dictionary = GameData.techs[tech_id]
				var tip := Tooltips.tech_tooltip(String(tech_id))
				var research_button := _add_icon_button(GameData.tech_icon(String(tech_id)), tip, w._on_research.bind(String(tech_id)), 46)
				if String(tech_id) in running:
					_grey_out(research_button, Loc.t("Wird gerade erforscht"))
					continue
				research_button.set_meta("cost", tech.get("cost", {}))
				research_button.set_meta("tip", tip)
			# Erforschtes bleibt ausgegraut am Ende stehen
			var categories: Array = GameData.buildings.get(String(building.get("type", "")), {}).get("research", [])
			for tech_id in player.get("techs", []):
				if categories.has(String(GameData.techs.get(tech_id, {}).get("category", ""))):
					_grey_out(_add_icon_button(GameData.tech_icon(String(tech_id)), Tooltips.tech_tooltip(String(tech_id)), func(): pass, 46), Loc.t("Bereits erforscht"))
		return

	if w.selected.is_empty():
		if w._clearable(w.selected_node):
			_add_button(Loc.t("Entfernen (Entf)"), w._order_clear.bind(false)).tooltip_text = Loc.t("Dieses Vorkommen zerstören, um Platz zu schaffen. Der Rohstoff geht verloren.")
			_add_button(Loc.t("Umkreis räumen (Umschalt+Entf)"), w._order_clear.bind(true)).tooltip_text = Loc.t("Alle gleichartigen Vorkommen im nahen Umkreis zerstören.")
		return

	var selected_entity: Dictionary = w.entities.get(int(w.selected[0]), {})
	if selected_entity.is_empty():
		return

	if String(selected_entity.get("kind", "")) == "building":
		var building: Dictionary = selected_entity
		var type_id := String(building.get("type", ""))
		var trainable := GameData.trains_units(type_id, int(player.get("epoch", 1)), int(player.get("epoch", 1)))
		# Neueste Epoche zuerst, sonst fallen neue Einheiten aus dem Menue
		trainable.reverse()
		if trainable.has("citizen"):
			# Der Buerger steht immer ganz vorn, vor dem Geologen
			trainable.erase("citizen")
			trainable.push_front("citizen")
		if type_id == "airport":
			_add_airport_panel(int(w.selected[0]), trainable)
		else:
			for unit_id in trainable.slice(0, 14):
				_add_train_button(String(unit_id))
		if not GameData.buildings.get(type_id, {}).get("research", []).is_empty():
			var tech_button := _add_icon_button(GameData.button_icon("act_research"),
				Loc.t("hud_techs"), w._open_tech, 46)
			tech_button.set_meta("hint", Loc.t("hud_techs"))
		if _selected_shop() > 0:
			_add_worker_buttons(_selected_shop())
		if w.workshop_sys.is_workshop(building) and float(building.get("build_progress", 1.0)) >= 1.0:
			if type_id == "lumber_camp":
				_add_plant_button(building)
			elif not w.workshop_sys.CAMPS.has(type_id):
				_add_pause_button(building)
			if type_id == "mine":
				var ore_button := _add_button(Loc.t("Rohstoff wechseln"), w._on_ore)
				ore_button.set_meta("hint", Loc.t("Eisen, Gold, Kohle oder Stein fördern"))
		if type_id == "power_plant" and float(building.get("build_progress", 1.0)) >= 1.0:
			_add_pause_button(building)
		if w.CENTER_UPGRADES.has(type_id) and float(building.get("build_progress", 1.0)) >= 1.0:
			w._add_upgrade_button(type_id)
		var next_epoch := int(player.get("epoch", 1)) + 1
		if type_id in ["settlement", "town_center", "capitol"] and GameData.button_icon("epoche_%02d" % next_epoch) != null:
			# Das Zeichen der naechsten Epoche (roemische Zahl) statt eines Gebaeudes
			var epoch_text := "%s: %s" % [Loc.t("hud_epoch"), GameData.epoch_name(next_epoch)]
			var epoch_button := _add_icon_button(GameData.button_icon("epoche_%02d" % next_epoch), epoch_text, w._on_epoch, 46)
			var epoch_cost: Dictionary = w.economy_sys._queue_cost("epoch", w.local_id)
			var needed: int = w.economy_sys.EPOCH_BUILDINGS
			var standing: int = mini(needed, w.economy_sys.finished_buildings(w.local_id))
			epoch_button.tooltip_text = "\n".join([epoch_text, Loc.t("Kosten: %s") % Tooltips.cost_text(epoch_cost),
				Loc.t("Dauer: %d Sekunden") % int(w.economy_sys._queue_duration("epoch", w.local_id)),
				Loc.t("Voraussetzung: %d fertige Gebäude (%d vorhanden)") % [needed, standing]])
			epoch_button.set_meta("hint", epoch_text + "\n" + Tooltips.cost_text(epoch_cost))
			epoch_button.set_meta("cost", epoch_cost)
			epoch_button.set_meta("tip", epoch_button.tooltip_text)
	elif w.selected.size() == 1 and String(selected_entity.get("type", "")) in w.CARRIERS:
		_add_airport_panel(int(w.selected[0]), w.flight_sys._carrier_fighters(int(player.get("epoch", 1))))
		_add_button(Loc.t("hud_stop"), w._on_stop)
	else:
		if w.selected.any(func(id): return String(w.entities.get(id, {}).get("kind", "")) == "unit" and String(w.entities[id].get("role", "")) not in ["citizen", "support", "air"]):
			var hold_button := _add_button(Loc.t("Halten (G)"), w._on_hold)
			hold_button.set_meta("hint", "Position halten: nur angreifen, was in Reichweite kommt")
		var roles := {}
		for raw_id in w.selected:
			var entity: Dictionary = w.entities.get(int(raw_id), {})
			roles[String(entity.get("role", ""))] = true
		if roles.has("citizen"):
			var build_button := _add_button(Loc.t("hud_build"), w._open_build, "citizen", "citizen")
			build_button.tooltip_text = Loc.t("hud_build")
		if w.selected.any(func(id): return w.scout_sys.can_explore(w.entities.get(id, {}))):
			var seekers: Array = w.selected.filter(func(id): return w.scout_sys.can_explore(w.entities.get(id, {})))
			var seeking: bool = seekers.all(func(id): return String(w.entities[id]["type"]) in ["geologist", "survey_ship"])
			var explore_button := _add_button(Loc.t("Suchen (K)") if seeking else Loc.t("Erkunden (K)"), w._on_explore)
			explore_button.set_meta("hint", Loc.t("Sucht selbstständig nach Bodenschätzen, bis ein anderer Befehl kommt") if seeking else Loc.t("Erkundet selbstständig unbekanntes Gebiet, bis ein anderer Befehl kommt"))
		for raw_id in w.selected:
			var kind_of := String(w.entities.get(int(raw_id), {}).get("type", ""))
			if w._upgrade_target(kind_of, w.local_id) != "":
				w._add_upgrade_button(kind_of)
				break
		if w.selected.any(func(i): return w.TRANSPORTS.has(String(w.entities.get(i, {}).get("type", "")))):
			var aboard := 0
			for raw_id in w.selected:
				aboard += int(w.entities.get(raw_id, {}).get("cargo_count", w.entities.get(raw_id, {}).get("cargo", []).size()))
			_add_button(Loc.t("Ausladen (%d)") % aboard, w._on_unload)
		if w.selected.any(func(i): return String(w.entities.get(i, {}).get("type", "")) in w.SUBMARINES):
			_add_button(Loc.t("Tauchen / Auftauchen"), w._on_dive)
		var stop_button := _add_button(Loc.t("hud_stop"), w._on_stop, "settlement", "building")
		Tooltips.action_button(stop_button, "act_stop", Loc.t("hud_stop"))


func _add_plant_button(camp: Dictionary) -> void:
	"""Nachpflanzen: Bild und Text zeigen, wie es gerade steht; ein Klick schaltet um."""
	var on := not bool(camp.get("paused", false))
	var button := _add_button(Loc.t("Nachpflanzen: an") if on else Loc.t("Nachpflanzen: aus"), w._on_workshop)
	button.icon = GameData.button_icon("act_plant" if on else "act_plant_off")
	button.expand_icon = true
	button.custom_minimum_size = Vector2(0, 46)
	button.add_theme_constant_override("icon_max_width", 38)
	button.custom_minimum_size.x = button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 72.0
	button.add_theme_color_override("font_color", Color(0.6, 1.0, 0.5) if on else Color(1.0, 0.55, 0.45))
	button.tooltip_text = (Loc.t("Die Holzfäller setzen neue Bäume im Umkreis, solange dort weniger als %d stehen.\nJunge Bäume brauchen %d Sekunden, bis man sie fällen kann.") % [w.workshop_sys.PLANT_LIMIT, int(w.workshop_sys.GROW_TIME)]
		+ "\n" + (Loc.t("Klick: nicht mehr nachpflanzen") if on else Loc.t("Klick: wieder nachpflanzen")))


func _add_pause_button(building: Dictionary) -> void:
	_add_button(Loc.t("Weiterarbeiten") if bool(building.get("paused", false)) else Loc.t("Anhalten"), w._on_workshop)


func _add_train_button(unit_id: String) -> void:
	var unit: Dictionary = GameData.units[unit_id]
	var cost := w._civ_cost(unit.get("cost", {}), w.local_id, unit_id)
	var hint := GameData.unit_name(unit_id)
	if not cost.is_empty():
		hint += "\n" + Tooltips.cost_text(cost)
	var button := _add_icon_button(GameData.icon_for(unit_id, String(unit.get("role", ""))),
		Tooltips.unit_tooltip(unit_id, cost), w._on_train.bind(unit_id), 46)
	button.set_meta("hint", hint)
	button.set_meta("cost", cost)
	button.set_meta("tip", button.tooltip_text)


func _assigned_planes(airport_id: int) -> Dictionary:
	"""Maschinen dieses Flughafens je Typ: {Typ: {"ids": [...], "parked": Anzahl}}."""
	var result := {}
	for id in w.entities.keys():
		var entity: Dictionary = w.entities[id]
		if int(entity.get("home", 0)) != airport_id or not w._is_plane(entity):
			continue
		var type_id := String(entity["type"])
		if not result.has(type_id):
			result[type_id] = {"ids": [], "parked": 0}
		result[type_id]["ids"].append(id)
		if String(entity.get("air_state", "")) == "hangar":
			result[type_id]["parked"] += 1
	return result


func _panel_title(box: Container, text: String) -> void:
	var title := Label.new()
	title.text = text
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	box.add_child(title)


func _panel_row(box: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.custom_minimum_size = Vector2(0, 46)
	box.add_child(row)
	return row


func _select_assigned(ids: Array) -> void:
	"""Nur eine Maschine waehlen (stehende zuerst); mit Umschalt oder Strg alle dieses Typs."""
	var alive: Array = ids.filter(func(i): return w.entities.has(i))
	if alive.is_empty():
		return
	if not (Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_CTRL)):
		var parked: Array = alive.filter(func(i): return String(w.entities[i].get("air_state", "")) == "hangar")
		alive = [parked[0] if not parked.is_empty() else alive[0]]
	w.selected.assign(alive)
	w._show_message(Loc.t("%d %s ausgewählt: Rechtsklick auf die Karte schickt nur diese los") % [alive.size(), GameData.unit_name(String(w.entities[alive[0]]["type"]))])
	_rebuild_commands(true)


func _add_assigned_button(row: Container, type_id: String, info: Dictionary) -> void:
	var total: int = info["ids"].size()
	var tip := Loc.t("%s: %d im Flughafen, %d unterwegs\nKlick: eine auswählen, Umschalt+Klick: alle dieses Typs") % [GameData.unit_name(type_id), info["parked"], total - int(info["parked"])]
	var ids: Array = info["ids"].duplicate()
	var button := _add_icon_button(GameData.icon_for(type_id, "air"), tip, _select_assigned.bind(ids), 46)
	button.reparent(row)
	button.set_meta("no_caption", true)
	var count := Label.new()
	count.text = "%d/%d" % [info["parked"], total]
	count.add_theme_font_size_override("font_size", 13)
	count.add_theme_color_override("font_outline_color", Color.BLACK)
	count.add_theme_constant_override("outline_size", 5)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_child(count)
	count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)


func _add_airport_panel(airport_id: int, trainable: Array) -> void:
	"""Links die zugewiesenen Maschinen mit Sammelpunkten, rechts die Baumoeglichkeiten."""
	w.buttons_box.columns = 3
	var owned := VBoxContainer.new()
	var build := VBoxContainer.new()
	w.buttons_box.add_child(owned)
	w.buttons_box.add_child(VSeparator.new())
	w.buttons_box.add_child(build)
	var assigned := _assigned_planes(airport_id)
	if String(w.entities.get(airport_id, {}).get("type", "")) in w.CARRIERS:
		_panel_title(owned, Loc.t("Auf dem Träger: %d von %d") % [w.flight_sys._based_at(airport_id), w.CARRIER_SLOTS])
	else:
		_panel_title(owned, Loc.t("Im Flughafen (da/gesamt)"))
	_panel_title(build, Loc.t("Bauen"))
	var flying := func(i): return float(GameData.units[i].get("flight_time", 0.0)) > 0.0
	var classes: Array = ["fighter"] if String(w.entities.get(airport_id, {}).get("type", "")) in w.CARRIERS else w.AIR_CLASSES
	for air_class in classes:
		var left := _panel_row(owned)
		var goal := _add_button(Loc.t("Ziel %s") % Loc.t(w.AIR_CLASS_NAMES[air_class]), w.flight_sys._start_air_rally.bind(String(air_class)))
		goal.reparent(left)
		goal.custom_minimum_size = Vector2(170, 40)
		for type_id in assigned.keys():
			if w._air_class(String(type_id)) == air_class:
				_add_assigned_button(left, String(type_id), assigned[type_id])
		var right := _panel_row(build)
		var name_label := Label.new()
		name_label.text = Loc.t(w.AIR_CLASS_NAMES[air_class])
		name_label.custom_minimum_size = Vector2(110, 0)
		right.add_child(name_label)
		for unit_id in trainable.filter(flying):
			if w._air_class(String(unit_id)) == air_class:
				_add_train_button(String(unit_id))
				w.buttons_box.get_child(w.buttons_box.get_child_count() - 1).reparent(right)
	var helicopters: Array = trainable.filter(func(i): return not flying.call(i))
	if not helicopters.is_empty():
		var right := _panel_row(build)
		var name_label := Label.new()
		name_label.text = Loc.t("Hubschrauber")
		name_label.custom_minimum_size = Vector2(110, 0)
		right.add_child(name_label)
		for unit_id in helicopters:
			_add_train_button(String(unit_id))
			w.buttons_box.get_child(w.buttons_box.get_child_count() - 1).reparent(right)
	var actions := _panel_row(owned)
	for entry in [[Loc.t("Alle starten"), w._on_launch_all], [Loc.t("Ziele löschen"), w.flight_sys._clear_air_rallies]]:
		var action := _add_button(entry[0], entry[1])
		action.reparent(actions)


func _add_button(text: String, callback: Callable, type_id: String = "", role: String = "") -> Button:
	var button := CostButton.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 34)
	button.add_theme_font_size_override("font_size", 16)
	if not type_id.is_empty():
		UiSkinScript.add_icon(button, type_id, role)
	button.pressed.connect(func():
		AudioManager.play_ui("click")
		callback.call()
	)
	w.buttons_box.add_child(button)
	return button


func _add_icon_button(icon: Texture2D, tooltip: String, callback: Callable, size: int = 46) -> Button:
	"""Baumenue-Knopf: nur Symbol, Text im Tooltip."""
	var button := CostButton.new()
	button.custom_minimum_size = Vector2(size, size)
	button.text = ""
	button.tooltip_text = tooltip
	if icon != null:
		button.icon = icon
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", size - 8)
	button.pressed.connect(func():
		AudioManager.play_ui("click")
		callback.call()
	)
	w.buttons_box.add_child(button)
	return button


func _label_duplicate_icons() -> void:
	"""Knoepfe mit gleichem Symbol bekommen eine Kurzbeschriftung."""
	var seen := {}
	for child in w.buttons_box.find_children("*", "Button", true, false):
		if child.icon != null and not child.is_queued_for_deletion() and not child.has_meta("no_caption"):
			if not seen.has(child.icon):
				seen[child.icon] = []
			seen[child.icon].append(child)
	for list in seen.values():
		if list.size() < 2:
			continue
		for button in list:
			if button.has_node("Caption"):
				continue
			var label := Label.new()
			label.name = "Caption"
			label.text = String(button.tooltip_text).get_slice("\n", 0).left(7)
			label.add_theme_font_size_override("font_size", 14)
			label.add_theme_color_override("font_outline_color", Color.BLACK)
			label.add_theme_constant_override("outline_size", 5)
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.clip_text = true
			button.add_child(label)
			label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)


func _building_icon(type_id: String) -> Texture2D:
	return GameData.icon_for(type_id, "building")


func _first_selected_building() -> int:
	for raw_id in w.selected:
		var id := int(raw_id)
		if not w.entities.has(id):
			continue
		if String(w.entities[id].get("kind", "")) == "building" or String(w.entities[id].get("type", "")) in w.CARRIERS:
			return id
	return 0


func _cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for key in w.RESOURCE_KEYS:
		if cost.has(key):
			parts.append("%d %s" % [int(cost[key]), Loc.t("res_" + key)])
	return ", ".join(parts)


func _refresh_hud() -> void:
	_update_group_bar()
	_watch_progress()
	if w.hud_labels.is_empty():
		return
	var local: Dictionary = w.players.get(w.local_id, {})
	if local.is_empty():
		local = {
			"food": 0, "wood": 0, "planks": 0, "gold": 0, "stone": 0, "iron": 0, "coal": 0, "metal": 0, "weapons": 0, "bricks": 0, "oil": 0, "fuel": 0, "bread": 0, "concrete": 0, "electronics": 0,
			"pop": 0, "pop_cap": 0, "epoch": 1,
		}
	AudioManager.play_epoch_music(int(local.get("epoch", 1)))
	# Waren erscheinen erst mit ihrer Epoche; mit vielen Waren oder schmalem Fenster nur Symbol und Zahl
	var shown: Array = w.RESOURCE_KEYS.filter(func(key): return int(local.get(key, 0)) > 0 or int(local.get("epoch", 1)) >= int(GOODS_FROM.get(key, 1)) and int(local.get("epoch", 1)) <= int(GOODS_UNTIL.get(key, 15)))
	var texts := {}
	for key in shown:
		texts[key] = "%s: %d" % [Loc.t("res_" + key), int(local.get(key, 0))]
	w.hud_labels["pop"].text = "%s: %d/%d" % [Loc.t("res_pop"), int(local.get("pop", 0)), int(local.get("pop_cap", 0))]
	w.hud_labels["epoch"].text = "%s: %s" % [
		Loc.t("res_epoch"),
		GameData.epoch_name(int(local.get("epoch", 1))),
	]
	var named := _fit_bar(shown)
	for key in w.RESOURCE_KEYS:
		w.hud_labels[key].get_parent().visible = key in shown
		w.hud_labels[key].text = String(texts[key]) if named and key in shown else str(int(local.get(key, 0)))
	_update_selected_label()


## Schriftgroessen der Titelleiste: erst eine Reihe, dann zwei Reihen Waren
const BAR_SIZES := [[1, 18], [1, 17], [1, 16], [1, 15], [1, 14], [2, 14], [2, 13], [2, 12], [2, 11]]
var bar_layout := []


func _fit_bar(shown: Array) -> bool:
	"""Groesste Schrift, mit der alle Waren samt Namen in die Leiste passen. false: selbst die kleinste ist zu breit."""
	var screen: float = w.get_viewport().get_visible_rect().size.x
	var fitting := []
	for option in BAR_SIZES:
		fitting = option
		if _bar_width(shown, option[0], option[1]) <= screen:
			break
	var layout := [fitting, shown]
	if layout != bar_layout:
		bar_layout = layout
		var gap := 18 if fitting[1] > 16 else 11
		for line in w.goods_lines.get_children():
			line.add_theme_constant_override("separation", gap)
		w.goods_lines.get_parent().add_theme_constant_override("separation", gap)
		w.goods_lines.get_child(1).visible = fitting[0] == 2
		for key in w.RESOURCE_KEYS:
			var item: Control = w.hud_labels[key].get_parent()
			item.get_parent().remove_child(item)
			w.goods_lines.get_child(_bar_line(shown, key, fitting[0])).add_child(item)
			(item.get_child(0) as Control).custom_minimum_size = Vector2.ONE * _bar_icon(fitting[0], fitting[1])
			w.hud_labels[key].add_theme_font_size_override("font_size", fitting[1])
		for key in ["pop", "epoch"]:
			w.hud_labels[key].add_theme_font_size_override("font_size", fitting[1])
	return _bar_width(shown, fitting[0], fitting[1]) <= screen


func _bar_line(shown: Array, key: String, lines: int) -> int:
	return 1 if lines == 2 and shown.find(key) >= ceili(shown.size() * 0.5) else 0


func _bar_icon(lines: int, size: int) -> float:
	return size + 8.0 if lines == 1 else size + 4.0


func _bar_width(shown: Array, lines: int, size: int) -> float:
	"""Breite der Leiste mit allen Namen; mit vierstelligen Zahlen gerechnet, damit sie beim Zaehlen nicht springt."""
	var font: Font = w.hud_labels["pop"].get_theme_font("font")
	var gap := 18.0 if size > 16 else 11.0
	var wide := func(text: String) -> float: return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var stock: Dictionary = w.players.get(w.local_id, {})
	var rows := [0.0, 0.0]
	for key in shown:
		rows[_bar_line(shown, key, lines)] += wide.call("%s: %s" % [Loc.t("res_" + key), "9".repeat(maxi(4, str(int(stock.get(key, 0))).length()))]) + _bar_icon(lines, size) + 4.0 + gap
	return 28.0 + 24.0 + maxf(rows[0], rows[1]) + gap * 3.0 + wide.call("%s: 999/999" % Loc.t("res_pop")) + wide.call(w.hud_labels["epoch"].text) + w.hud_options_button.get_combined_minimum_size().x


func _update_selected_label() -> void:
	if w.selected_label == null:
		return
	if w.selected.is_empty():
		w.selected_label.text = Loc.t("hud_nothing_selected")
		return
	var counts := {}
	for raw_id in w.selected:
		var id := int(raw_id)
		var entity: Dictionary = w.entities.get(id, {})
		var type_id := String(entity.get("type", ""))
		if type_id.is_empty():
			continue
		counts[type_id] = int(counts.get(type_id, 0)) + 1
	var parts: Array = []
	for type_id in counts.keys():
		var name := GameData.building_name(type_id)
		if GameData.units.has(type_id):
			name = GameData.unit_name(type_id)
		parts.append("%s x%d" % [name, int(counts[type_id])])
	var player: Dictionary = w.players.get(w.local_id, {})
	if not player.get("research", {}).is_empty():
		parts.append(Loc.t("hud_researching"))
	if float(player.get("advancing", 0.0)) > 0.0:
		parts.append(Loc.t("hud_advancing"))
	w.selected_label.text = " · ".join(parts)


func _update_group_bar() -> void:
	"""Links am Rand: je belegte Gruppe 1-9 und zuletzt 0 (Militaer ohne Gruppe) ein Knopf mit dem Symbol der ersten lebenden Einheit/des Gebaeudes."""
	if w.group_bar == null:
		return
	var entries: Array = []
	var signature := ""
	for group in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]:
		var alive: Array = []
		for raw_id in w.free_military() if group == w.FREE_GROUP else w.control_groups.get(group, []):
			if w.entities.has(int(raw_id)):
				alive.append(int(raw_id))
		if alive.is_empty():
			continue
		var leader: Dictionary = w.entities[alive[0]]
		entries.append([group, leader, alive.size()])
		signature += "%d:%s:%d;" % [group, String(leader.get("type", "")), alive.size()]
	if signature == w.group_sig:
		return
	w.group_sig = signature
	for child in w.group_bar.get_children():
		w.group_bar.remove_child(child)
		child.queue_free()
	for entry in entries:
		var group: int = entry[0]
		var leader: Dictionary = entry[1]
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(92, 38)
		button.text = "%d  x%d" % [group % 10, entry[2]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var role := "building" if String(leader.get("kind", "")) == "building" else String(leader.get("role", ""))
		var icon := GameData.icon_for(String(leader.get("type", "")), role)
		if icon != null:
			button.icon = icon
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 30)
		button.tooltip_text = Loc.t("Gruppe %d: %d Einheiten, Klick wählt aus, zweiter Klick springt hin") % [group % 10, entry[2]]
		if group == w.FREE_GROUP:
			button.tooltip_text = Loc.t("Militär ohne Gruppe: %d Einheiten, Klick wählt aus, zweiter Klick springt hin") % entry[2]
		button.pressed.connect(func():
			AudioManager.play_ui("click")
			w._recall_group(group))
		w.group_bar.add_child(button)
