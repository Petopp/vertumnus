extends Node
# Jede Einheit, jedes Gebaeude (alle Epochen und Bauregionen), Buerger, Tiere und Symbole muessen ein eigenes oder freies Modell haben.
const ModelVisualScript := preload("res://scripts/game/model_visual.gd")
const NatureAssets := preload("res://scripts/game/nature_assets.gd")
const KNOWN := ["buildings", "fonts", "intro", "meshy", "models", "music", "nature", "oberflaeche", "shaders", "ships",
	"sounds_0ad", "sounds_elevenlabs", "terrain", "ui", "unit_voices", "vehicles", "voices_0ad"]
var bad := 0
var seen := {}


func _check(path: String, what: String) -> void:
	if seen.has(path):
		return
	seen[path] = true
	if not ResourceLoader.exists(path):
		bad += 1
		print("T FEHLER %s: Datei fehlt %s" % [what, path])
		return
	var scene := load(path) as PackedScene
	var node := scene.instantiate() if scene != null else null
	if node == null or (node.find_children("*", "MeshInstance3D", true, false).is_empty() and not node is MeshInstance3D):
		bad += 1
		print("T FEHLER %s: kein Netz in %s" % [what, path])
	if node != null:
		node.free()


func _ready() -> void:
	for id in GameData.units:
		if id == "citizen":
			continue
		_check(ModelVisualScript.unit_model(id), id)
		_check(ModelVisualScript.unit_model(id, true), id + " (Frau)")
		if GameData.icon_for(id, String(GameData.units[id].get("role", ""))) == null:
			bad += 1
			print("T FEHLER kein Symbol fuer ", id)
	print("T ok     Einheiten: ", GameData.units.size())
	for epoch in range(1, 16):
		for woman in [false, true]:
			var look: String = ModelVisualScript.citizen_look(epoch, woman)
			_check("res://assets/models/%s.gltf" % look, look)
			for task in ["chop", "mine", "farm", "build", "carry"]:
				_check("res://assets/models/%s_%s.gltf" % [look, task], look)
	print("T ok     Buerger geprueft")
	for region in GameData.building_regions:
		var civ := String(GameData.building_regions[region]["civs"][0])
		for type_id in GameData.building_models:
			for epoch in GameData.building_models[type_id]:
				_check(GameData.model_path_for(GameData.building_model_source(type_id, int(epoch)), civ), "%s %s %s" % [type_id, epoch, region])
	print("T ok     Gebaeude geprueft")
	for type_id in GameData.buildings:
		if not GameData.building_models.has(type_id):
			bad += 1
			print("T FEHLER Gebaeude ohne Modellliste: ", type_id)
		if GameData.icon_for(type_id, "building") == null:
			bad += 1
			print("T FEHLER kein Symbol fuer ", type_id)
	for tech_id in GameData.techs:
		if not GameData.tech_icons.has(tech_id) or GameData.tech_icon(tech_id) == null:
			bad += 1
			print("T FEHLER kein Symbol fuer ", tech_id)
	for name in ["tier_deer", "tier_elephant", "geruest_stangen", "geruest_balken", "geruest_stahl"]:
		_check("res://assets/vehicles/%s.glb" % name, name)
	for key in NatureAssets.TABLE:
		for pick in NatureAssets.TABLE[key][0]:
			_check("res://assets/nature/%s.gltf" % pick, key)
	for folder in DirAccess.get_directories_at("res://assets"):
		if folder not in KNOWN:
			bad += 1
			print("T FEHLER unbekannter Ordner in assets: ", folder)
	print("T %s Modelle und Symbole: %d Dateien, %d Fehler" % ["ok    " if bad == 0 else "FEHLER", seen.size(), bad])
	get_tree().quit(1 if bad else 0)
