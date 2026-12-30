extends Node
# Prueft Arbeitsplaetze: Zuweisen, Bevoelkerung, Obergrenze des Lagers, Hoefe, Schilder, Titelleiste, Hinweise und Sprueche.

const SaveGame := preload("res://scripts/game/save_game.gd")
const Tooltips := preload("res://scripts/ui/tooltips.gd")

var main: Node
var world: Node
var bad := 0
var made: Array = []


func _ready() -> void:
	if get_tree().root.has_meta("arbeiter"):
		queue_free()
		return
	get_tree().root.set_meta("arbeiter", true)
	_start.call_deferred()


func _start() -> void:
	main = get_parent().get_parent()
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seconds(seconds: float) -> void:
	var done := 0.0
	while done < seconds:
		await get_tree().process_frame
		done += get_process_delta_time()


func _feedback() -> void:
	"""Rueckmeldungen vom 30.12.2026: Reihenfolge, Aufstieg der anderen, Funde, Forschung, Symbole."""
	var me: int = world.local_id
	var p: Dictionary = world.players[me]
	var hud = world.hud_sys
	var before := {"selected": world.selected.duplicate(), "techs": p.get("techs", []).duplicate(), "camera": world.camera_rig.position}
	for key in world.RESOURCE_KEYS:
		p[key] = 5000
	# Siedlung: Buerger vor Geologe
	var home_id := -1
	for id in world.entities:
		if int(world.entities[id].get("owner", -1)) == me and String(world.entities[id]["type"]) in ["settlement", "town_center", "capitol"]:
			home_id = id
	world.selected.assign([home_id])
	hud._rebuild_commands(true)
	var pictures: Array = world.buttons_box.get_children().filter(func(b): return b is Button).map(func(b): return b.icon)
	_check("Siedlung: Buerger ganz vorn, dann der Geologe", pictures.find(GameData.icon_for("citizen")) == 0 and pictures.find(GameData.icon_for("geologist")) == 1, "%d %d" % [pictures.find(GameData.icon_for("citizen")), pictures.find(GameData.icon_for("geologist"))])
	# Forschung: laufende und fertige ausgegraut
	world._open_tech()
	var open: Array = world.buttons_box.get_children().filter(func(b): return b is Button and b.has_meta("cost"))
	var first: String = GameData.techs_for_building(String(world.entities[home_id]["type"]), int(p["epoch"]), p.get("techs", []))[0]
	var grey := func(why: String): return world.buttons_box.get_children().filter(func(b): return b is Button and b.disabled and why in b.tooltip_text and GameData.tech_name(first) in b.tooltip_text).size()
	world.economy_sys._research(me, home_id, first)
	hud._rebuild_commands()
	_check("Laufende Forschung ist ausgegraut", grey.call(Loc.t("Wird gerade erforscht")) == 1, first)
	world.entities[home_id]["queue"] = []
	world.economy_sys._complete_research(me, first)
	hud._rebuild_commands()
	_check("Erforschtes bleibt ausgegraut stehen", grey.call(Loc.t("Bereits erforscht")) == 1 and grey.call(Loc.t("Wird gerade erforscht")) == 0, "%d offen vorher" % open.size())
	world.tech_menu = false
	# Aufstieg eines anderen
	hud._watch_progress()
	world.message_timer = 0.0
	world.message_label.text = ""
	world.economy_sys._complete_epoch(me + 1)
	hud._watch_progress()
	_check("Aufstieg des Gegners wird gemeldet", String(world.players[me + 1]["name"]) in world.message_label.text and GameData.epoch_name(int(world.players[me + 1]["epoch"])) in world.message_label.text, world.message_label.text)
	# Funde durchklicken
	var geo = world.geology_sys
	var known: Array = geo.deposits.filter(func(d): return not d.get("sea", false) and not geo._built_over(d["pos"])).slice(0, 3)
	for deposit in known:
		if me not in deposit["known"]:
			deposit["known"].append(me)
	geo._signs()
	hud._update_finds_button()
	var total: int = hud.finds().size()
	_check("Knopf zeigt die Funde", total >= 3 and hud.finds_button.is_visible_in_tree() and str(total) in hud.finds_button.text, hud.finds_button.text)
	var seen := {}
	for click in total:
		hud.show_next_find()
		seen[world.selected_node] = true
		_check("Fund %d: Kamera steht dort" % click, world.camera_rig.position.distance_to(world.nodes[world.selected_node]["pos"]) < 0.1)
	_check("Durchklicken zeigt jeden Fund einmal", seen.size() == total, str(seen.size()))
	var pit: int = world._create_building("pit", me, known[0]["pos"], true)
	geo._signs()
	hud._update_finds_button()
	_check("Bebauter Fund faellt weg", hud.finds().size() == total - 1, hud.finds_button.text)
	world.entities.erase(pit)
	for deposit in known:
		deposit["known"].erase(me)
		world.economy_sys._remove_node(int(deposit["signs"].get(me, 0)))
		deposit["signs"].erase(me)
	hud._update_finds_button()
	_check("Ohne Funde kein Knopf", not hud.finds_button.is_visible_in_tree() or not hud.finds().is_empty())
	# Jede Einheit, jedes Gebaeude und jede Forschung hat ein eigenes Bild
	for list in [[GameData.units, "Einheiten"], [GameData.buildings, "Gebaeude"], [GameData.techs, "Forschungen"]]:
		var used := {}
		var wrong: Array = []
		for id in list[0]:
			var picture: Texture2D = GameData.tech_icon(id) if list[1] == "Forschungen" else GameData.icon_for(id)
			if picture == null or used.has(picture):
				wrong.append(id)
			used[picture] = true
		_check("%s: jede hat ein eigenes Symbol" % list[1], wrong.is_empty(), str(wrong))
	p["techs"] = before["techs"]
	world.selected_node = -1
	world.selected.assign(before["selected"])
	world.camera_rig.position = before["camera"]
	hud._rebuild_commands(true)


func _check(label: String, ok: bool, extra: String = "") -> void:
	if not ok:
		bad += 1
	print("T ", "ok    " if ok else "FEHLER", " ", label, " ", extra)


func _await_world(old: Node) -> void:
	var waited := 0
	while (main.world == null or main.world == old or not main.world.setup_done) and waited < 6000:
		await get_tree().process_frame
		waited += 1
	world = main.world


func _new_game(map: String, seed_value: int, foes: int) -> void:
	Net.map_type = map
	Net.map_seed = seed_value
	var old: Node = main.world
	Net.start_skirmish("Test", "germany", 0, foes, "normal")
	await _await_world(old)
	for pid in world.players.keys():
		world.players[pid]["ai"] = false


func _rich(pid: int) -> void:
	for key in ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel"]:
		world.players[pid][key] = 5000


func _center(pid: int) -> int:
	for id in world.entities:
		if int(world.entities[id].get("owner", -1)) == pid and world.entities[id]["type"] in ["settlement", "town_center", "capitol"]:
			return id
	return 0


func _run() -> void:
	while main.world == null or not main.world.setup_done:
		await get_tree().process_frame
	Net.start_epoch = 6
	await _new_game("continental", 21, 1)
	var me: int = world.local_id
	var p: Dictionary = world.players[me]
	var shops = world.workshop_sys
	var eco = world.economy_sys
	var home: Vector3 = world._player_spawn(0)
	_rich(me)
	world.start_delay = 0.0
	var kiln := _spot("charcoal_kiln", me, home)
	var farm := _spot("farm", me, home)
	var second := _spot("farm", me, home)
	var pit := _spot("pit", me, home)
	for id in world.entities.keys():
		if int(world.entities[id].get("owner", -1)) == me and world.entities[id]["kind"] == "unit":
			world._apply_stop(me, [id])
	eco._recalc_player(me)
	# --- Zuweisen und Bevoelkerung
	var used := int(p["pop"])
	var people: Array = []
	for i in 3:
		people.append(world._create_unit("citizen", me, world.navigation.walkable_goal(world.entities[kiln]["pos"] + Vector3(4 + i, 0, 4))))
	eco._recalc_player(me)
	_check("Freie Buerger zaehlen", int(p["pop"]) == used + 3, "%s %s" % [used, p["pop"]])
	world._apply_gather(me, people, int(world.entities[kiln]["farm_node"]))
	eco._recalc_player(me)
	_check("Zwei Plaetze, der dritte bleibt frei", shops.staff(kiln) == 2 and int(p["pop"]) == used + 1 and int(p["employed"]) == 2, "%s %s" % [shops.staff(kiln), p["pop"]])
	var crew: Array = shops.workers_of(kiln)
	# Wer ohne Befehl stehen geblieben ist, laesst sich wieder zuweisen
	world.entities[crew[0]]["state"] = "idle"
	_check("Untaetiger gilt nicht als Arbeiter", shops.staff(kiln) == 1)
	world._apply_gather(me, [crew[0]], int(world.entities[kiln]["farm_node"]))
	_check("Untaetiger wird wieder eingestellt", shops.staff(kiln) == 2)
	# Bevoelkerung voll: niemand geht
	while int(p["pop"]) < int(p["pop_cap"]):
		world._create_unit("citizen", me, home + Vector3(6, 0, 6))
		eco._recalc_player(me)
	world._apply_move(me, crew, home)
	_check("Volle Bevoelkerung haelt Arbeiter fest", shops.staff(kiln) == 2)
	world._apply_stop(me, crew)
	_check("Auch Stopp entlaesst dann niemanden", shops.staff(kiln) == 2)
	world._apply_gather(me, [crew[0]], int(world.entities[pit]["farm_node"]))
	_check("Wechsel des Arbeitsplatzes geht immer", shops.staff(kiln) == 1 and shops.staff(pit) == 1)
	var idle: Array = world.entities.keys().filter(func(id): return world.entities[id].get("role", "") == "citizen" and int(world.entities[id]["owner"]) == me and shops.workplace(world.entities[id]) == 0)
	world.entities.erase(idle[0])
	world._apply_move(me, [crew[0], crew[1]], home)
	_check("Ein freier Platz: genau einer geht", shops.staff(kiln) + shops.staff(pit) == 1, "%s %s" % [shops.staff(kiln), shops.staff(pit)])
	# --- Hof
	var many: Array = world.entities.keys().filter(func(id): return world.entities[id].get("role", "") == "citizen" and int(world.entities[id]["owner"]) == me and shops.workplace(world.entities[id]) == 0).slice(0, 8)
	world._apply_gather(me, many, int(world.entities[farm]["farm_node"]))
	_check("Hof nimmt fuenf", many.size() < 6 or shops.staff(farm) == 5, "%s von %s" % [shops.staff(farm), many.size()])
	_check("Voller Hof nimmt niemanden mehr", not shops.open_to(world.nodes[int(world.entities[farm]["farm_node"])], me) and shops.open_to(world.nodes[int(world.entities[second]["farm_node"])], me))
	_check("Fremde duerfen nicht auf den Hof", not shops.open_to(world.nodes[int(world.entities[second]["farm_node"])], me + 1))
	await _seconds(2.0)
	world.selected.assign([farm])
	world.hud_sys._rebuild_commands(true)
	world.hud_sys._update_selected_info()
	_check("Hof zeigt Besetzung", "5 / 5" in world.info_label.text, world.info_label.text)
	_check("Hof zeigt seine Arbeiter als Knoepfe", world.buttons_box.get_child_count() >= 6, str(world.buttons_box.get_child_count()))
	world.hud_sys._update_selection_rings()
	_check("Arbeiter des Hofs sind umringt", shops.workers_of(farm).all(func(id): return world.entity_visuals[id]["ring"].visible))
	var hand: int = shops.workers_of(farm)[0]
	world.selected.assign([hand])
	world.hud_sys._update_selected_info()
	_check("Buerger nennt seinen Arbeitsplatz", GameData.building_name("farm") in world.info_label.text, world.info_label.text)
	# --- Klick auf das Gebaeude, auch wenn jemand davorsteht
	world._apply_stop(me, shops.workers_of(kiln))
	for target in [kiln, pit, second]:
		world.camera_rig.position = world.entities[target]["pos"]
		await _frames(5)
		world.camera_rig.position = world.entities[target]["pos"]
		var pos: Vector3 = world.entities[target]["pos"]
		var half: Vector2 = world._extent(world.entities[target]["type"], float(world.entities[target].get("yaw", 0.0)))
		var hits := 0
		for at in [Vector2.ZERO, Vector2(0.8, 0.8), Vector2(-0.8, 0.8), Vector2(0.8, -0.8), Vector2(-0.8, -0.8)]:
			var spot := pos + Vector3(at.x * half.x, 0.0, at.y * half.y)
			spot.y = world._terrain_height(spot.x, spot.z)
			hits += int(world._workplace_at(world.camera.unproject_position(spot)) == target)
		_check("Klick irgendwo auf %s trifft" % world.entities[target]["type"], hits == 5, str(hits))
	# --- Lager
	p["gold"] = 9990
	eco.credit(me, "gold", 50)
	_check("Lager endet bei 9999", int(p["gold"]) == 9999)
	p["gold"] = 12000
	eco.credit(me, "gold", 50)
	_check("Hoeherer alter Bestand bleibt", int(p["gold"]) == 12000)
	p["coal"] = 9999
	_check("Koehlerei wartet bei vollem Lager", shops.stocked_up(world.entities[kiln]) and not shops.stocked_up(world.entities[pit]))
	# --- Unbegrenzt
	world.infinite_resources = true
	var index: int = world.geology_sys.nearest(home, 300.0)
	var deposit: Dictionary = world.geology_sys.deposits[index]
	world.entities[pit]["site"] = index
	world.entities[pit]["ore"] = deposit["ore"]
	world.entities[pit]["left"] = int(deposit["amount"])
	var before: float = deposit["amount"]
	shops._dig(world.entities[pit], deposit, 40.0)
	_check("Unbegrenzt: Bodenschatz nimmt nicht ab", float(deposit["amount"]) == before)
	_check("Unbegrenzt: Grube sagt es", "unbegrenzt" in "\n".join(shops.info_lines(world.entities[pit])), str(shops.info_lines(world.entities[pit])))
	# --- Schild
	world.build_sys._create_node("sign", deposit["pos"], {"ore": deposit["ore"], "owner": me, "deposit": index})
	var sign_id: int = world.next_node_id - 1
	_check("Schild ist sichtbar, auch wo noch Nebel liegt", world.node_visuals[sign_id]["root"].visible)
	world.camera_rig.position = deposit["pos"]
	await _frames(5)
	var tip: Vector2 = world.camera.unproject_position(world.node_visuals[sign_id]["root"].position + Vector3.UP)
	_check("Schild ist anklickbar", world._node_at(tip) == sign_id and world._node_at(tip, false, true) == sign_id)
	_check("Schild nennt Fund und Menge", "unbegrenzt" in world.hud_sys.sign_text(world.nodes[sign_id]), world.hud_sys.sign_text(world.nodes[sign_id]))
	# --- Epochenknopf, Gebaeudehinweise
	world.selected.assign([_center(me)])
	world.hud_sys._rebuild_commands(true)
	var tips: Array = world.buttons_box.find_children("*", "Button", true, false).map(func(b): return b.tooltip_text)
	_check("Epochenknopf nennt Kosten und Voraussetzung", tips.any(func(t): return "Voraussetzung: 2" in t and "Kosten: " in t and "Dauer: " in t), str(tips))
	_check("Jedes Gebaeude sagt, ob es Arbeiter braucht", GameData.buildings.keys().all(func(id): return id in ["wall", "gate"] or "Arbeiter" in Tooltips.building_tooltip(id)))
	# --- Titelleiste
	var language: String = Loc.current_language
	for tongue in ["de", "en", "fr", "es"]:
		Loc.load_language(tongue)
		for epoch in range(1, 16):
			p["epoch"] = epoch
			var goods: Array = world.RESOURCE_KEYS.filter(func(key): return epoch >= int(world.hud_sys.GOODS_FROM.get(key, 1)) and epoch <= int(world.hud_sys.GOODS_UNTIL.get(key, 15)))
			world.hud_labels["epoch"].text = "%s: %s" % [Loc.t("res_epoch"), GameData.epoch_name(epoch)]
			var need := INF
			for option in world.hud_sys.BAR_SIZES:
				need = minf(need, world.hud_sys._bar_width(goods, option[0], option[1]))
			if need > 1280.0:
				_check("Titelleiste passt in 1280 Punkte: %s Epoche %d" % [tongue, epoch], false, str(need))
	Loc.load_language(language)
	p["epoch"] = 13
	world.hud_sys._refresh_hud()
	await _frames(3)
	var bar: Control = world.goods_lines.get_parent().get_parent().get_parent()
	_check("Titelleiste bleibt im Bild", bar.get_combined_minimum_size().x <= world.get_viewport().get_visible_rect().size.x, "%s von %s, Schrift %s" % [bar.get_combined_minimum_size(), world.get_viewport().get_visible_rect().size, world.hud_sys.bar_layout[0]])
	print("T     Leiste: ", bar.size, " Reihen ", world.goods_lines.get_children().map(func(l): return l.get_combined_minimum_size()), " Knopf ", world.hud_options_button.get_combined_minimum_size(), " Teile ", world.goods_lines.get_child(0).get_child(0).get_children().map(func(c): return c.get_combined_minimum_size()))
	# --- Sprueche
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/worker_voices.json"))
	var actions := ["dig", "gold", "iron", "coal", "stone"]
	for type_id in shops.TYPES:
		if type_id not in ["pit", "mine", "lumber_camp", "stonecutter"]:
			actions.append(type_id)
	for tongue in ["de", "en", "fr", "es"]:
		for role in ["civ", "civm"]:
			var stream: AudioStream = load("res://assets/unit_voices/%s/%s/work.mp3" % [tongue, role])
			_check("Sprueche %s %s" % [tongue, role], stream != null and actions.all(func(a): return table[tongue][role].get(a, []).size() >= 2 and float(table[tongue][role][a][-1][1]) <= stream.get_length() + 0.1))
	world.entities[pit]["ore"] = "iron"
	_check("Grube und Hof haben eigene Sprueche", world._gather_voice(int(world.entities[pit]["farm_node"])) in ["iron", "gold", "coal"] and world._gather_voice(int(world.entities[farm]["farm_node"])) == "food")
	await _camps(me, home)
	print("T Fehler gesamt ", bad)
	get_tree().quit()


func _spot(type_id: String, pid: int, home: Vector3) -> int:
	for ring in range(12, 60, 2):
		for step in 24:
			var at: Vector3 = home + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 24.0) * ring
			at.y = world._terrain_height(at.x, at.z)
			if world._placement_problem(type_id, at, 0.0, pid) == "":
				return world._create_building(type_id, pid, at, true)
	_check("Platz fuer " + type_id, false)
	return 0


func _camps(me: int, home: Vector3) -> void:
	"""Steinmetz, Nachpflanzen, rote Preise, Reihenfolge der Knoepfe und Mauszeiger."""
	var shops = world.workshop_sys
	var hud = world.hud_sys
	var p: Dictionary = world.players[me]
	world.infinite_resources = false
	p["pop_cap"] = 200
	_rich(me)
	p["epoch"] = 6
	var hut := _spot("stonecutter", me, home)
	var middle: Vector3 = world.entities[hut]["pos"]
	for id in world._nodes_near(middle.x, middle.z, shops.RADIUS + 2.0):
		if world.nodes[id]["kind"] == "stone" and not world.nodes[id].has("farm"):
			world._remove_node(id)
	await _seconds(1.5)
	_check("Steinmetz ohne Felsen sagt es", "Keine Felsen" in "\n".join(shops.info_lines(world.entities[hut])))
	var rock := 0
	for step in 40:
		var at: Vector3 = middle + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 40.0) * 11.0
		at.y = world._terrain_height(at.x, at.z)
		if world.navigation.is_walkable(at) and world.navigation.land_region(at) == world.navigation.land_region(home):
			rock = world.next_node_id
			world.build_sys._create_node("stone", at, {})
			world.nodes[rock]["amount"] = 30.0
			break
	var crew: Array = []
	for i in 3:
		crew.append(world._create_unit("citizen", me, world.navigation.walkable_goal(middle + Vector3(4 + i, 0, 4))))
	p["stone"] = 100
	world._apply_gather(me, crew, int(world.entities[hut]["farm_node"]))
	_check("Steinmetz nimmt drei Arbeiter", shops.staff(hut) == 3)
	_check("Steinmetz spricht von Stein", world._gather_voice(int(world.entities[hut]["farm_node"])) == "stone")
	await _seconds(45.0)
	_check("Steinmetz baut den Felsen ab und liefert", int(p["stone"]) >= 125 and not world.nodes.has(rock), str(p["stone"]))
	_check("Danach warten die Arbeiter an der Huette", shops.staff(hut) == 3)
	# --- Nachpflanzen
	var camp := _spot("lumber_camp", me, home)
	await _seconds(1.2)
	for on in [true, false]:
		world.selected.assign([camp])
		hud._rebuild_commands()
		var words: String = "Nachpflanzen: an" if on else "Nachpflanzen: aus"
		var button: Button = null
		for child in world.buttons_box.get_children():
			if child is Button and child.text == words:
				button = child
		_check("Knopf zeigt " + words, button != null and button.icon != null)
		_check("Info zeigt " + words, words in "\n".join(shops.info_lines(world.entities[camp])), str(shops.info_lines(world.entities[camp])))
		shops.toggle(me, camp)
	world.reach_view.update()
	_check("Umkreis der Huette ist zu sehen", world.reach_view.ring != null and world.reach_view.ring.visible)
	for id in world._nodes_near(world.entities[camp]["pos"].x, world.entities[camp]["pos"].z, shops.RADIUS + 1.0):
		if world.nodes[id]["kind"] == "wood" and not world.nodes[id].has("farm"):
			world._remove_node(id)
	shops._plant(world.entities[camp])
	_check("Gepflanzter Baum steht im Umkreis", shops.stand(world.entities[camp]) == Vector2i(1, 1), str(shops.stand(world.entities[camp])))
	# --- Rote Preise
	for key in world.RESOURCE_KEYS:
		p[key] = 0
	p["wood"] = 5000
	world.selected.assign([crew[0]])
	world.build_menu = true
	hud._rebuild_commands(true)
	hud._update_affordability()
	var red := 0
	var plain := 0
	for child in world.buttons_box.get_children():
		if not child.has_meta("cost"):
			continue
		var box: Object = child._make_custom_tooltip(child.tooltip_text)
		var poor: bool = child.get_meta("cost").keys().any(func(key): return int(p.get(key, 0)) < int(child.get_meta("cost")[key]))
		if box == null:
			plain += int(not poor)
			continue
		var marked: Array = box.find_children("*", "Label", true, false).filter(func(l): return l.has_theme_color_override("font_color")).map(func(l): return l.text)
		red += int(poor and marked.size() >= 2 and not marked.any(func(text): return "Holz" in text))
		box.free()
	_check("Fehlendes steht rot im Hinweis, Vorhandenes nicht", red >= 10 and plain >= 1, "%d rot, %d bezahlbar" % [red, plain])
	world.build_menu = false
	hud._rebuild_commands(true)
	var names: Array = world.buttons_box.get_children().filter(func(b): return b is Button).map(func(b): return b.text)
	_check("Bauen steht vor Erkunden", names.find(Loc.t("hud_build")) >= 0 and names.find(Loc.t("hud_build")) < names.find("Erkunden (K)"), str(names))
	await _feedback()
	# --- Mauszeiger
	var cursor = world.cursor_view
	for picture in ["pfeil"] + cursor.TOOLS.values() + ["hammer", "schwerter", "stiefel", "fahne", "lupe", "steuerrad", "verboten", "bogen"]:
		_check("Zeiger %s ladbar" % picture, load(cursor.FOLDER % picture) is Texture2D)
	var aim := func(spot: Vector3) -> Vector2:
		world.camera_rig.position = spot
		await _frames(5)
		world.camera_rig.position = spot
		return world.camera.unproject_position(spot)
	_check("Zeiger ueber Leisten ist der Pfeil", cursor.wanted(Vector2(5, 5), true) == "pfeil")
	world.selected.assign([])
	_check("Ohne Auswahl der Pfeil", cursor.wanted(Vector2(5, 5)) == "pfeil")
	world.selected.assign([crew[0]])
	var foe: int = world._create_unit("citizen", me + 1, world.navigation.walkable_goal(middle + Vector3(-9, 0, 9)))
	var at_foe: Vector2 = await aim.call(world.entities[foe]["pos"])
	_check("Gegner: Schwerter", cursor.wanted(at_foe) == "schwerter", cursor.wanted(at_foe))
	world.entities.erase(foe)
	var at_camp: Vector2 = await aim.call(world.entities[camp]["pos"])
	_check("Holzfaellerhuette: Axt", cursor.wanted(at_camp) == "axt", cursor.wanted(at_camp))
	var at_hut: Vector2 = await aim.call(middle)
	_check("Volle Steinmetzhuette, eigener Arbeiter: Hacke", cursor.wanted(at_hut) == "hacke", cursor.wanted(at_hut))
	world.selected.assign([world._create_unit("citizen", me, world.navigation.walkable_goal(home))])
	_check("Volle Steinmetzhuette: verboten", cursor.wanted(at_hut) == "verboten", cursor.wanted(at_hut))
	var tree := 0
	for id in world.nodes:
		if world.nodes[id]["kind"] == "wood" and not world.nodes[id].has("farm") and world.node_visuals[id]["root"].visible and world.nodes[id]["pos"].distance_to(home) < 90.0:
			tree = id
			break
	if tree > 0:
		var at_tree: Vector2 = await aim.call(world.nodes[tree]["pos"])
		_check("Baum: Axt", cursor.wanted(at_tree) == "axt", cursor.wanted(at_tree))
	var started := Time.get_ticks_usec()
	for i in 20:
		cursor.wanted(at_hut + Vector2(i * 7, i * 5))
	var spent := (Time.get_ticks_usec() - started) / 20000.0
	_check("Mauszeiger kostet wenig", spent < 4.0, "%.2f ms" % spent)
	world.attack_mode = true
	_check("Angriffsbefehl: Schwerter", cursor.wanted(at_hut) == "schwerter")
	world.attack_mode = false
	world.build_mode = "house"
	world.ghost_blocked = true
	_check("Bauplatz gesperrt: verboten", cursor.wanted(at_hut) == "verboten")
	world.ghost_blocked = false
	_check("Bauplatz frei: Hammer", cursor.wanted(at_hut) == "hammer")
	world.build_mode = ""
