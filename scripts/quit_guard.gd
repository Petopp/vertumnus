extends Node
# Beenden nur nach Sicherheitsabfrage: gilt fuer Cmd+Q / Alt+F4 / Fensterkreuz und die Knoepfe.

var _dialog: ConfirmationDialog = null
var _shutting_down := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false


func _exit_tree() -> void:
	preload("res://scripts/game/view/cursor_view.gd").release()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		ask()


func ask() -> void:
	if _shutting_down:
		return
	if _dialog != null and is_instance_valid(_dialog):
		_dialog.grab_focus()
		return
	_dialog = ConfirmationDialog.new()
	_dialog.title = Loc.t("Spiel beenden")
	_dialog.dialog_text = Loc.t("Spiel wirklich beenden?\nNicht gespeicherter Fortschritt geht verloren.")
	_dialog.ok_button_text = Loc.t("Beenden")
	_dialog.cancel_button_text = Loc.t("Abbrechen")
	_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	_dialog.confirmed.connect(shutdown)
	_dialog.canceled.connect(_close)
	_dialog.close_requested.connect(_close)
	get_tree().root.add_child(_dialog)
	_dialog.popup_centered(Vector2i(420, 150))
	# Sicherheitshalber der Abbrechen-Knopf zuerst: Enter beendet nicht aus Versehen
	_dialog.get_cancel_button().grab_focus()


func _close() -> void:
	if _dialog != null and is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null


func shutdown(exit_code: int = 0) -> void:
	if _shutting_down:
		return
	_shutting_down = true
	# Signalverbindungen und Szenenobjekte noch im laufenden Szenenbaum abbauen.
	if Net.in_lan():
		Net._reset()
	var scene := get_tree().current_scene
	if is_instance_valid(scene):
		scene.queue_free()
		await scene.tree_exited
		await get_tree().process_frame
	# Erst nach dem Szenenabbau koennen keine neuen Spielgeraeusche mehr starten.
	AudioManager.stop_music()
	AudioManager.stop_ambient()
	AudioManager.release_all()
	# Der Audio-Thread gibt gestoppte Wiedergaben erst beim naechsten Mischschritt frei
	for _i in 3:
		await get_tree().create_timer(0.2, true, false, true).timeout
		if AudioServer.get_bus_peak_volume_left_db(0, 0) <= -200.0:
			break
	await get_tree().process_frame
	get_tree().quit(exit_code)
