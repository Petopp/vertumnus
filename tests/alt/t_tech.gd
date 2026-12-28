extends Node
# Forschungsmenue der Universitaet oeffnen und ein Bild speichern.

var world: Node


func _ready() -> void:
	world = get_parent()
	_run.call_deferred()


func _run() -> void:
	for i in 30:
		await get_tree().process_frame
	var me: int = world.local_id
	world.players[me]["epoch"] = 8
	for key in ["food", "wood", "gold", "stone", "iron"]:
		world.players[me][key] = 5000
	var home: Vector3 = world._player_spawn(0)
	var id: int = world._create_building("university", me, home + Vector3(14, 0, 6), true)
	world.camera_rig.position = home
	world.selected.clear()
	world.selected.append(id)
	world._rebuild_commands(true)
	world._open_tech()
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/forschung.png")
	var missing := 0
	for tech_id in GameData.techs:
		if GameData.tech_icons.get(tech_id, "") == "":
			missing += 1
	print("T Forschungen ohne Symbol: ", missing, " von ", GameData.techs.size())
	get_tree().quit()
