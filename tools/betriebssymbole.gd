extends SceneTree
## Schneidet die Knopfsymbole der Betriebe, vieler Einheiten und einiger Forschungen aus den sechs gemalten Boegen (ElevenLabs, 30.12.2026):
##   Godot --headless --path . -s tools/betriebssymbole.gd
## Leere Namen sind Felder, die das Spiel nicht braucht.

const ICONS := "res://assets/oberflaeche/icons/"
const SHEETS := [
	["lumber_camp", "sawmill", "mine", "pit", "charcoal_kiln", "smelter", "armory", "warehouse", "brickworks", "oil_pump", "refinery", "oil_rig"],
	["bakery", "concrete_plant", "electronics_plant", "power_plant", "solar_park", "charging_pad", "geologist", "transport_drone", "survey_ship", "oil_tanker", "", ""],
	["stonecutter", "act_plant", "act_plant_off", ""],
	["culverin_cannon", "basilisk_cannon", "serpentine_cannon", "57mm_at_gun", "howitzer_cannon", "120mm_at_gun", "pulse_at_gun", "siege_howitzer", "plasma_at_gun", "heavy_ram", "heavy_mortar", "wheel", "polished_stone", "printing_press", "jet_engines", ""],
	["wall_breaker", "pilum", "long_sword", "carabineer", "grenade_launcher", "guardian", "bronze_cavalry", "persian_cavalry", "cuirassier", "amphibious_walker_ii", "hover_walker", "tank_hunter_walker_ii", "hover_walker_ii", "", "", ""],
	["f_117", "helicopter_transport", "helicopter_at", "heavy_atomic_bomber", "heavy_transport_helicopter", "battle_helicopter", "tank_hunter_helicopter", "submarine_hunter_helicopter", "plasma_fighter"]]
const COLUMNS := [4, 4, 2, 4, 4, 3]
const SIZE := 64
## Der Flugzeugbogen hat ungleich hohe Zeilen: Oberkanten und Kantenlaenge der Felder
const UNEVEN := {5: [[2, 164, 328], 155]}


func _initialize() -> void:
	for number in SHEETS.size():
		var sheet := Image.load_from_file(ProjectSettings.globalize_path("res://tools/betriebssymbole_vorlage_%d.jpg" % (number + 1)))
		sheet.convert(Image.FORMAT_RGB8)
		var cell := sheet.get_width() / int(COLUMNS[number])
		for index in SHEETS[number].size():
			var id: String = SHEETS[number][index]
			if id == "":
				continue
			# Ein schmaler Rand faellt weg, dort laufen die Nachbarfelder ineinander
			var edge := cell / 40
			var icon := sheet.get_region(Rect2i(Vector2i(index % COLUMNS[number], index / COLUMNS[number]) * cell + Vector2i.ONE * edge, Vector2i.ONE * (cell - 2 * edge)))
			if UNEVEN.has(number):
				var side: int = UNEVEN[number][1]
				icon = sheet.get_region(Rect2i(index % COLUMNS[number] * cell + (cell - side) / 2, UNEVEN[number][0][index / COLUMNS[number]], side, side))
			icon.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
			icon.save_png(ProjectSettings.globalize_path(ICONS + id + ".png"))
	quit()
