extends RefCounted

## Verbindungsabbruch eines Mitspielers waehrend der Partie (nur Gastgeber).
## Das Volk bleibt mit Einheiten, Gebaeuden, Rohstoffen und Team erhalten; der Abbruch allein ist keine Niederlage.
## Je nach Lobby-Einstellung (config "drop_rule"):
##   ai_now  Computer uebernimmt sofort            ai_60  Computer uebernimmt nach 60 Sekunden
##   host    Gastgeber entscheidet                  pause  Partie wird angehalten, Gastgeber entscheidet
## Der Gastgeber bekommt immer ein kleines Fenster: KI jetzt, Pause/Weiter, Sicherung speichern.
## Kommt der Spieler mit seiner Wiedereinstiegskennung zurueck (network_manager.gd), endet die Computersteuerung.
## Solange er laedt, steht die Partie fuer alle still; erst seine Fertigmeldung (ready) laesst sie weiterlaufen.

const WAIT := 60.0

var world: Node
var waiting := {}      # pid -> verbleibende Sekunden bis zur KI-Uebernahme
var loading := {}      # pid -> true: wieder verbunden, laedt aber noch
var own_pause := false # Die Pause gibt es nur wegen des Ladens
var panel: CanvasLayer


func _init(owner_world: Node) -> void:
	world = owner_world


func dropped(pid: int) -> void:
	if not world.players.has(pid) or bool(world.players[pid].get("ai", false)) and not bool(world.players[pid].get("ai_temp", false)):
		return
	world.players[pid]["dropped"] = true
	var was_loading := loading.erase(pid)
	var name := String(world.players[pid].get("name", "?"))
	if bool(world.players[pid].get("out", false)):
		# Ausgeschiedener Zuschauer: nichts zu uebernehmen, keine Pause, kein Entscheidungsfenster
		world._broadcast_notice(Loc.t("%s (Zuschauer) hat die Verbindung verloren.") % name)
		return
	world._broadcast_notice(Loc.t("%s hat die Verbindung verloren.") % name)
	match String(world.config.get("drop_rule", "ai_60")):
		"ai_now":
			take(pid)
		"ai_60":
			waiting[pid] = WAIT
			world._broadcast_notice(Loc.t("%s hat die Verbindung verloren. Der Computer übernimmt in 60 Sekunden.") % name)
		"pause":
			own_pause = false
			world._set_net_pause(true, Loc.t("Partie angehalten: %s hat die Verbindung verloren.") % name)
	_show_panel(pid)
	if was_loading:
		# Beim Laden erneut getrennt: nicht weiter auf ihn warten
		_go_on()


func rejoined(pid: int) -> void:
	if not world.players.has(pid):
		return
	waiting.erase(pid)
	var player: Dictionary = world.players[pid]
	player.erase("dropped")
	if bool(player.get("ai_temp", false)):
		player["ai"] = false
		player.erase("ai_temp")
	_close_panel()
	if bool(player.get("out", false)) or world.game_over:
		world._broadcast_notice(Loc.t("%s schaut wieder zu.") % String(player.get("name", "?")))
		_go_on()
		return
	loading[pid] = true
	if not world.net_paused:
		own_pause = true
	world._set_net_pause(true, _loading_text(pid))
	_show_panel(pid)


func ready(pid: int) -> void:
	"""Der Rueckkehrer hat den ganzen Stand uebernommen und sieht das Spiel."""
	if not loading.erase(pid):
		return
	world._broadcast_notice(Loc.t("%s ist wieder im Spiel.") % String(world.players.get(pid, {}).get("name", "?")))
	_close_panel()
	_go_on()


func _go_on() -> void:
	"""Weiterspielen, sobald niemand mehr laedt und keine andere Pause gilt."""
	if not world.net_paused:
		own_pause = false
		return
	if not loading.is_empty():
		world._set_net_pause(true, _loading_text(loading.keys()[0]))
	elif own_pause or not _anyone_away():
		own_pause = false
		world._set_net_pause(false, "")
	else:
		for pid in world.players:
			if bool(world.players[pid].get("dropped", false)) and not bool(world.players[pid].get("out", false)):
				world._set_net_pause(true, Loc.t("Partie angehalten: %s hat die Verbindung verloren.") % String(world.players[pid].get("name", "?")))
				_show_panel(int(pid))
				return


func _loading_text(pid: int) -> String:
	return Loc.t("Partie angehalten: %s ist zurück und lädt noch.") % String(world.players.get(pid, {}).get("name", "?"))


func take(pid: int) -> void:
	"""Computer spielt das Volk mit dem vorhandenen Stand weiter (keine neue Basis)."""
	waiting.erase(pid)
	if not world.players.has(pid) or bool(world.players[pid].get("ai", false)):
		return
	world.players[pid]["ai"] = true
	world.players[pid]["ai_temp"] = true
	if not world.ai_state.has(pid):
		world.ai_state[pid] = {"economy": 2.0, "build": 4.0, "military": 4.0, "attack": 120.0, "wave": 1}
	world._broadcast_notice(Loc.t("Der Computer übernimmt vorübergehend das Volk von %s.") % String(world.players[pid].get("name", "?")))


func process(delta: float) -> void:
	for pid in waiting.keys():
		waiting[pid] = float(waiting[pid]) - delta
		if float(waiting[pid]) <= 0.0:
			take(int(pid))


func _anyone_away() -> bool:
	for pid in world.players:
		if bool(world.players[pid].get("dropped", false)) and not bool(world.players[pid].get("out", false)):
			return true
	return false


func _show_panel(pid: int) -> void:
	_close_panel()
	panel = CanvasLayer.new()
	panel.layer = 29
	world.add_child(panel)
	var box := PanelContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.position = Vector2(-220, 90)
	box.custom_minimum_size = Vector2(440, 0)
	panel.add_child(box)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	box.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	var label := Label.new()
	label.text = _loading_text(pid) if loading.has(pid) else Loc.t("%s hat die Verbindung verloren.") % String(world.players.get(pid, {}).get("name", "?"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	if loading.has(pid):
		# Haengt das Laden, kann der Gastgeber ohne ihn weiterspielen
		var skip := Button.new()
		skip.text = Loc.t("Ohne Warten weiterspielen")
		skip.pressed.connect(func():
			loading.clear()
			_close_panel()
			_go_on())
		column.add_child(skip)
		return
	var hint := Label.new()
	hint.text = Loc.t("Volk, Einheiten und Team bleiben erhalten. Mit seiner Kennung kann der Spieler wieder beitreten.")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	var ai := Button.new()
	ai.text = Loc.t("KI übernimmt jetzt")
	ai.pressed.connect(func(): take(pid))
	row.add_child(ai)
	var hold := Button.new()
	hold.text = Loc.t("Pause / Weiter")
	hold.pressed.connect(func():
		own_pause = false
		world._set_net_pause(not world.net_paused, Loc.t("Partie vom Gastgeber angehalten.")))
	row.add_child(hold)
	var save := Button.new()
	save.text = Loc.t("Sicherung speichern")
	save.pressed.connect(func(): world._write_save(Loc.t("Sicherung") + " " + world._default_save_name(), ""))
	row.add_child(save)
	var close := Button.new()
	close.text = "×"
	close.pressed.connect(_close_panel)
	row.add_child(close)


func _close_panel() -> void:
	if panel != null and is_instance_valid(panel):
		panel.queue_free()
	panel = null
