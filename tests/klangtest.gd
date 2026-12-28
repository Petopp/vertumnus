extends "res://scripts/main.gd"
# Klangtest: Einheiten schiessen nacheinander auf ein unzerstoerbares Ziel; eingeblendet werden Einheit, Ton und Datei.
# Anhoeren:  Godot --path . res://tests/klangtest.tscn
# Pruefen:   Godot --headless --path . res://tests/klangtest.tscn -- --pruefen --teil=1/4
# Nur ein Ton: -- --ton=nuke (Namen siehe TITLES)
# Legt keine Spielstaende an. "Passt nicht" schreibt nach tests/klangtest_notizen.txt.

const NOTES := "res://tests/klangtest_notizen.txt"
const TITLES := {
	"sword": "Nahkampf", "arrow": "Bogen und Armbrust", "siege": "Katapult und Rammbock", "gun": "Muskete",
	"cannon": "Alte Kanone", "rifle": "Gewehr", "machinegun": "Maschinengewehr", "mortar": "Mörser",
	"tank_gun": "Panzerkanone", "artillery": "Artillerie", "flak": "Flak", "rocket": "Rakete", "flame": "Flammenwerfer",
	"laser": "Laser", "plasma": "Plasma", "torpedo": "Torpedo", "bomb": "Fliegerbombe", "explosion": "Fahrzeugexplosion",
	"laser_heavy": "Schwerer Laser", "laser_beam": "Laserabwehr", "drone_rocket": "Angriffsdrohne", "drone_pop": "Drohnenschwarm",
	"nuke": "Atombombe", "ui": "Bedienung und Meldungen",
}
const UI_SOUNDS := {"click": "Klick", "select": "Auswahl", "deposit": "Rohstoffe abliefern", "trained": "Einheit ausgebildet",
	"research": "Forschung fertig", "epoch": "Neue Epoche", "alarm_attack": "Angriff", "alarm_invalid": "Bauplatz ungültig",
	"drone_start": "Drohne startet", "drone_fly": "Kleine Drohne summt", "drone_heavy": "Große Drohne summt", "drone_swarm": "Drohnenschwarm summt",
	"drone_dive": "Kamikazedrohne stürzt sich herab", "drone_crash": "Drohne stürzt ab", "drone_jam": "Drohne gestört"}
const SHORT := 3
const ENDLESS := 100000000

var checking := false
var show_all := false
var auto := true
var entries: Array = []
var current := -1
var sounds: Dictionary = {}
var spawned: Array = []
var attacker := 0
var target := 0
var elapsed := 0.0
var last_shot := 0.0
var heard: Array = []
var last_file := ""
var focus := Vector3.ZERO
var land := Vector3.ZERO
var sea := Vector3.ZERO
var running := false
var bad := 0
var title: Label
var detail: Label
var file_label: Label
var auto_button: Button
var all_button: Button


func _ready() -> void:
	checking = OS.get_cmdline_user_args().has("--pruefen")
	show_all = checking
	sounds = JSON.parse_string(FileAccess.get_file_as_string("res://data/sounds.json"))
	Net.game_started.connect(_on_game_started)
	AudioManager.child_entered_tree.connect(_on_sound)
	Net.map_type = _test_arg(OS.get_cmdline_user_args(), "--karte=", "mediterranean")
	Net.map_seed = 7
	Net.map_scale = float(_test_arg(OS.get_cmdline_user_args(), "--groesse=", "1.0"))
	Net.start_epoch = 14
	Net.end_epoch = 15
	Net.start_skirmish("Klangtest", "germany", 0, 1, "easy")
	while world == null or not world.setup_done:
		await get_tree().process_frame
	world.ai_state.clear()
	for pid in world.players:
		world.players[pid]["ai"] = false
	world.start_delay = 0.0
	var center: Vector3 = world._player_center(world.local_id)
	land = _dry_land(center)
	for id in world._nodes_near(land.x, land.z, 30.0):
		if world.nodes[id]["pos"].distance_to(land) < 26.0:
			world.economy_sys._remove_node(id)
	sea = _open_sea()
	_build_panel()
	_collect()
	running = true
	if checking:
		Engine.time_scale = 5.0
		var part := _test_arg(OS.get_cmdline_user_args(), "--teil=", "1/1").split("/")
		var mine: Array = []
		for i in entries.size():
			if i % int(part[1]) == int(part[0]) - 1:
				mine.append(entries[i])
		entries = mine
	_go(0)


func _dry_land(center: Vector3) -> Vector3:
	"""Trockener Platz neben der Basis, im Umkreis von 16 Metern ohne Wasser."""
	for radius in range(30, 200, 6):
		for k in 24:
			var spot := center + Vector3(cos(TAU * k / 24.0), 0.0, sin(TAU * k / 24.0)) * float(radius)
			var dry := true
			for ring in [0.0, 5.0, 10.0, 16.0]:
				for j in 12:
					var p := spot + Vector3(cos(TAU * j / 12.0), 0.0, sin(TAU * j / 12.0)) * float(ring)
					dry = dry and world._terrain_height(p.x, p.z) > world.SEA_LEVEL + 0.6
			if dry:
				return spot
	print("T HINWEIS kein trockener Platz gefunden")
	return center


func _open_sea() -> Vector3:
	"""Naechste Stelle mit freiem Wasser im Umkreis von 24 Metern."""
	for radius in range(20, 400, 8):
		for k in 32:
			var spot := land + Vector3(cos(TAU * k / 32.0), 0.0, sin(TAU * k / 32.0)) * float(radius)
			var free := true
			for ring in [0.0, 8.0, 16.0, 24.0]:
				for j in 12:
					var p := spot + Vector3(cos(TAU * j / 12.0), 0.0, sin(TAU * j / 12.0)) * float(ring)
					if maxf(absf(p.x), absf(p.z)) > world.MAP_SIZE * 0.5 or world._terrain_height(p.x, p.z) > world.SEA_LEVEL - 0.15:
						free = false
						break
				if not free:
					break
			if free:
				print("T HINWEIS offene See bei ", spot)
				return spot
	print("T HINWEIS keine offene See gefunden, Kuestenende ", world.COAST_END, ", Kartengroesse ", world.MAP_SIZE)
	return land


func _collect() -> void:
	"""Stationen aus den Spieldaten: je Tongruppe alle Einheiten oder die ersten drei."""
	var groups := {}
	for key in TITLES:
		groups[key] = []
	for type in GameData.units:
		var def: Dictionary = GameData.units[type]
		if float(def.get("attack", 0)) <= 0.0:
			continue
		var probe := {"type": type, "kind": "unit", "owner": world.local_id, "role": def.get("role", "")}
		var weapon := String(def.get("weapon", "")).to_upper()
		var plane: bool = world._is_plane(probe)
		if world.effect_sys._is_nuclear_attacker(probe) or (plane and world._air_class(type) == "atom"):
			groups["nuke"].append({"type": type, "at": "see" if def.role == "naval" else "land"})
			continue
		if plane and weapon in ["B", "AB", "F/B"]:
			groups["bomb"].append({"type": type, "at": "land"})
		if plane and world._air_class(type) == "fighter":
			groups[world.combat_sys.weapon_sound(probe, {"role": "air"})].append({"type": type, "at": "luft"})
		elif type == world.drone_sys.INTERCEPTOR:
			groups[world.combat_sys.weapon_sound(probe, {"role": "air"})].append({"type": type, "at": "luft"})
		elif not plane:
			var at := "see" if def.role == "naval" else "land"
			groups[world.combat_sys.weapon_sound(probe, {"role": "naval" if at == "see" else "infantry"})].append({"type": type, "at": at})
	for key in groups:
		groups[key].sort_custom(func(a, b): return int(GameData.units[a.type].epoch) < int(GameData.units[b.type].epoch))
	for step in [["arrow", "tower", 3], ["cannon", "tower", 8], ["tank_gun", "tower", 11], ["laser", "tower", 13]]:
		groups[step[0]].append({"type": step[1], "at": "land", "building": true, "epoch": step[2]})
	groups["flak"].append({"type": "aa_gun", "at": "luft", "building": true, "epoch": 11})
	groups["laser_beam"].append({"type": "laser_defense", "at": "luft", "building": true, "epoch": 14})
	groups["laser_heavy"].append({"type": "space_turret", "at": "luft", "building": true, "epoch": 15})
	groups["explosion"].append({"type": "panzer", "at": "land", "victim": "sherman"})
	for key in UI_SOUNDS:
		groups["ui"].append({"ui": key})
	entries.clear()
	var only := _test_arg(OS.get_cmdline_user_args(), "--ton=", "")
	for key in groups:
		if only != "" and key != only:
			continue
		var list: Array = groups[key]
		if not show_all and key != "ui":
			list = list.slice(0, SHORT)
		for i in list.size():
			var entry: Dictionary = list[i]
			entry["sound"] = key
			entry["place"] = "%d von %d" % [i + 1, list.size()]
			entries.append(entry)


func _name_of(entry: Dictionary) -> String:
	if entry.has("ui"):
		return UI_SOUNDS[entry.ui]
	if entry.has("building"):
		return "%s in Epoche %d" % [GameData.building_name(entry.type), entry.epoch]
	if entry.has("victim"):
		return "%s zerstört %s" % [GameData.unit_name(entry.type), GameData.unit_name(entry.victim)]
	return "%s (Epoche %d)" % [GameData.unit_name(entry.type), int(GameData.units[entry.type].epoch)]


func _clear() -> void:
	world.pending_hits.clear()
	world.selected.clear()
	for id in spawned:
		var entity: Dictionary = world.entities.get(id, {})
		if entity.get("kind") == "building":
			var size: Array = GameData.buildings[entity.type].get("size", [4.0, 3.0, 4.0])
			world.navigation.set_blocked_rect(entity.pos, Vector2(float(size[0]), float(size[2])), false)
		world.entities.erase(id)
		if world.entity_visuals.has(id):
			world.entity_visuals[id]["root"].queue_free()
			world.entity_visuals.erase(id)
	spawned.clear()
	attacker = 0
	target = 0


func _spawn(type: String, owner: int, spot: Vector3) -> int:
	var id: int = world._create_unit(type, owner, spot)
	spawned.append(id)
	return id


func _go(index: int) -> void:
	_clear()
	current = posmod(index, entries.size())
	elapsed = 0.0
	last_shot = 0.0
	heard.clear()
	var entry: Dictionary = entries[current]
	title.text = "%s  ·  %s" % [TITLES[entry.sound], entry.place]
	detail.text = _name_of(entry)
	focus = land
	if entry.has("ui"):
		AudioManager.play_ui(entry.ui)
		return
	var me: int = world.local_id
	var foe := 0
	for pid in world.players:
		if pid != me:
			foe = pid
	var epoch := int(entry.get("epoch", GameData.units.get(entry.type, {}).get("epoch", 1)))
	world.players[me]["epoch"] = epoch
	var enemy := "phalanx" if epoch < 10 else "panzer"
	if entry.at == "see":
		enemy = "transport_bronze" if epoch < 10 else "transport_atomic"
	elif entry.at == "luft":
		enemy = "helicopter_transport"
	enemy = entry.get("victim", enemy)
	target = _spawn(enemy, foe, (sea if entry.at == "see" else land) + Vector3(5.0, 0.0, 0.0))
	var victim: Dictionary = world.entities[target]
	victim["attack"] = 0
	victim["speed"] = 0.0
	victim["hp"] = 1 if entry.has("victim") else ENDLESS
	victim["max_hp"] = ENDLESS
	var spot: Vector3 = victim.pos + Vector3(-10.0, 0.0, 0.0)
	if entry.has("building"):
		attacker = world._create_building(entry.type, me, land + Vector3(-3.0, 0.0, 0.0), true)
		spawned.append(attacker)
	else:
		if world._is_plane({"type": entry.type, "role": GameData.units[entry.type].role, "kind": "unit"}):
			spot = victim.pos + Vector3(-34.0, 0.0, 0.0)
		attacker = _spawn(entry.type, me, spot)
		var shooter: Dictionary = world.entities[attacker]
		shooter["hp"] = ENDLESS
		shooter["max_hp"] = ENDLESS
		shooter["fuel"] = 100000.0
		shooter["vision"] = 40.0
		if entry.sound == "nuke":
			shooter["nuke_cd"] = 0.0
	focus = victim.pos
	_attack()


func _attack() -> void:
	if world.entities.has(attacker) and world.entities.has(target) and world.entities[attacker].kind == "unit":
		world._apply_attack(world.local_id, [attacker], target)


func _on_sound(player: Node) -> void:
	if not player is AudioStreamPlayer3D or not running:
		return
	var path: String = player.stream.resource_path
	if checking:
		player.queue_free()
	last_file = path.get_file()
	if file_label != null:
		file_label.text = "Datei: " + last_file
	for file in sounds.get(entries[current].sound, []):
		if path.ends_with(file):
			heard.append(last_file)
			last_shot = elapsed
			return


func _process(delta: float) -> void:
	if not running:
		return
	elapsed += delta
	var entry: Dictionary = entries[current]
	world.camera_rig.position = focus
	world.camera_base_position = Vector3(0.0, 24.0, 21.0)
	if entry.has("ui"):
		if checking or (auto and elapsed > 3.5):
			_next()
		return
	if world.entities.has(attacker) and String(world.entities[attacker].get("state", "")) == "idle":
		_attack()
	# Ohne Fenster zeichnet das Spiel keine Explosion und spielt deren Ton nicht: hier zaehlt der Einschlag
	if DisplayServer.get_name() == "headless" and entry.sound == "nuke" and int(world.entities.get(target, {}).get("hp", ENDLESS)) < ENDLESS:
		heard.append("Einschlag")
	var enough := 1 if checking or entry.sound in ["nuke", "explosion"] or entry.get("type", "") == world.drone_sys.KAMIKAZE else 3
	var rest := 0.0 if checking else (8.0 if entry.sound == "nuke" else 1.8)
	var limit := 60.0 if checking else 25.0
	if heard.size() >= enough and elapsed - last_shot >= rest or elapsed > limit:
		if heard.is_empty():
			bad += 1
			print("T FEHLER ", entry.sound, " ", _name_of(entry), " ohne passenden Ton, zuletzt ", last_file, " ", _state())
			detail.text = _name_of(entry) + "  –  kein passender Ton gehört"
		if checking or auto:
			_next()


func _state() -> String:
	var a: Dictionary = world.entities.get(attacker, {})
	var b: Dictionary = world.entities.get(target, {})
	return "Zustand %s, Schuetze %s, Ziel %s, Reichweite %s, Ziel-TP %s" % [a.get("state", "weg"), a.get("pos"), b.get("pos"), a.get("range"), b.get("hp", "weg")]


func _next() -> void:
	if checking and current == entries.size() - 1:
		running = false
		_clear()
		print("T KLANGTEST ", entries.size(), " Stationen, Fehler ", bad)
		AudioManager.release_all()
		get_tree().quit()
		return
	_go(current + 1)


func _next_group() -> void:
	var index := current
	while entries[index].sound == entries[current].sound:
		index = (index + 1) % entries.size()
	_go(index)


func _mark() -> void:
	"""Letzten Ton als unpassend notieren."""
	if last_file == "" and not entries[current].has("ui"):
		return
	var name_text: String = "Meldung " + String(entries[current].ui) if entries[current].has("ui") else last_file
	var old := FileAccess.get_file_as_string(NOTES) if FileAccess.file_exists(NOTES) else ""
	var file := FileAccess.open(NOTES, FileAccess.WRITE)
	file.store_string(old + "%s | %s | %s\n" % [name_text, TITLES[entries[current].sound], _name_of(entries[current])])
	file.close()
	file_label.text = "Notiert: " + name_text


func _toggle_auto() -> void:
	auto = not auto
	auto_button.text = "Automatik: an" if auto else "Automatik: aus"


func _toggle_all() -> void:
	show_all = not show_all
	all_button.text = "Zeige: alle Einheiten" if show_all else "Zeige: Kurzliste"
	_collect()
	_go(0)


func _input(event: InputEvent) -> void:
	if not running or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_SPACE: _go(current + 1)
		KEY_BACKSPACE: _go(current - 1)
		KEY_TAB: _next_group()
		KEY_R: _go(current)
		KEY_X: _mark()
		KEY_P: _toggle_auto()
		_: return
	get_viewport().set_input_as_handled()


func _button(row: HBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	row.add_child(button)
	return button


func _build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = 120.0
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 26)
	detail = Label.new()
	detail.add_theme_font_size_override("font_size", 20)
	file_label = Label.new()
	for label in [title, detail, file_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	if bool(Settings.get_value("muted")) or float(Settings.get_value("sfx")) <= 0.0:
		file_label.text = "Achtung: Der Ton ist in den Einstellungen ausgeschaltet."
	var row := HBoxContainer.new()
	box.add_child(row)
	_button(row, "Zurück (Rücktaste)", func(): _go(current - 1))
	_button(row, "Nochmal (R)", func(): _go(current))
	_button(row, "Weiter (Leertaste)", func(): _go(current + 1))
	_button(row, "Nächster Ton (Tab)", _next_group)
	_button(row, "Passt nicht (X)", _mark)
	auto_button = _button(row, "Automatik: an", _toggle_auto)
	all_button = _button(row, "Zeige: Kurzliste", _toggle_all)
