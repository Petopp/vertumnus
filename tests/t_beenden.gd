extends Node

## Beendet das Spiel aus dem Hauptmenue (Musik laeuft) ueber den normalen Weg (QuitGuard.shutdown)
## und, mit --direkt, hart ueber get_tree().quit(). Danach im Protokoll auf "leaked at exit" achten.

func _ready() -> void:
	var main: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(4.0).timeout
	print("T MUSIK laeuft: ", AudioManager.music_player.playing)
	if OS.get_cmdline_user_args().has("--direkt"):
		get_tree().quit()
	else:
		var before := AudioManager.music_player.stream
		AudioManager.notification(NOTIFICATION_WM_CLOSE_REQUEST)
		QuitGuard.ask()
		QuitGuard._close()
		await get_tree().process_frame
		var kept := before != null and AudioManager.music_player.stream == before and AudioManager.music_player.playing
		print("T ", "ok" if kept else "FEHLER", " Musik nach Abbruch der Beenden-Abfrage")
		before = null
		QuitGuard.shutdown()
