extends Node
# Alle Sprachen im laufenden Spiel: Texte pruefen und ein Bild je Sprache.

var world: Node


func _ready() -> void:
	world = get_parent()
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	await _frames(40)
	var me: int = world.local_id
	world.players[me]["epoch"] = 10
	for key in ["food", "wood", "gold", "stone", "iron"]:
		world.players[me][key] = 5000
	var home: Vector3 = world._player_spawn(0)
	var uni: int = world._create_building("university", me, home + Vector3(14, 0, 6), true)
	world.camera_rig.position = home
	var before := String(Settings.get_value("language"))
	for code in ["en", "fr", "es", "de"]:
		Loc.load_language(code)
		Loc.language_changed.emit()
		world.selected.clear()
		world.selected.append(uni)
		world._rebuild_commands(true)
		world._open_tech()
		await _frames(12)
		var missing := 0
		for id in GameData.units:
			if GameData.unit_name(id) == id:
				missing += 1
		print("T ", code, " | ", GameData.unit_name("spear_man"), " | ", GameData.building_name("barracks"), " | ", GameData.tech_name("steam_engine"), " | ", GameData.civ_name("germany"), " | ", GameData.epoch_name(10), " | fehlend ", missing)
		print("T ", code, " Tooltip: ", Tooltips.tech_tooltip("steam_engine").replace("\n", " / "))
		print("T ", code, " Einheit: ", Tooltips.unit_tooltip("sherman").replace("\n", " / "))
		var shot := OS.get_environment("SHOT_DIR")
		if not shot.is_empty() and DisplayServer.get_name() != "headless":
			world.selected.clear()
			world.selected.append(uni)
			world._rebuild_commands(true)
			await _frames(4)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shot + "/lang_" + code + ".png")
	Loc.load_language(Loc.resolve(before))
	print("T ENDE")
	get_tree().quit()


const Tooltips := preload("res://scripts/ui/tooltips.gd")
