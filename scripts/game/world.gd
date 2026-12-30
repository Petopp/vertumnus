extends Node3D
class_name GameWorld

# Ausgelagerte Spielsysteme (Version 0.1.5)
var flight_sys = preload("res://scripts/game/aviation/flight_system.gd").new(self)
var drone_sys = preload("res://scripts/game/aviation/drone_system.gd").new(self)

# Ausgelagerte Spielsysteme (Version 0.1.5)
var effect_sys = preload("res://scripts/game/effects/effect_system.gd").new(self)

# Ausgelagerte Spielsysteme (Version 0.1.5)
var combat_sys = preload("res://scripts/game/combat/combat_system.gd").new(self)

# Ausgelagerte Spielsysteme (Version 0.1.5)
var naval_sys = preload("res://scripts/game/naval/naval_system.gd").new(self)

# Ausgelagerte Spielsysteme (Version 0.1.5)
var economy_sys = preload("res://scripts/game/economy/economy_system.gd").new(self)

# Ausgelagerte Spielsysteme (Version 0.1.5)
var hud_sys = preload("res://scripts/game/hud/hud_system.gd").new(self)

# Ausgelagerte Spielsysteme (Version 0.1.5)
var snap_sys = preload("res://scripts/net/snapshot_system.gd").new(self)

# Ausgelagerte Spielsysteme (Version 0.1.5)
var move_sys = preload("res://scripts/game/movement/movement_system.gd").new(self)

# Selbststaendiges Erkunden (Taste K)
var scout_sys = preload("res://scripts/game/movement/scout_system.gd").new(self)
var geology_sys = preload("res://scripts/game/economy/geology_system.gd").new(self)
var oil_sys = preload("res://scripts/game/economy/oil_system.gd").new(self)
var workshop_sys = preload("res://scripts/game/economy/workshop_system.gd").new(self)
var power_sys = preload("res://scripts/game/economy/power_system.gd").new(self)
var courier_sys = preload("res://scripts/game/aviation/transport_drone_system.gd").new(self)
var reach_view = preload("res://scripts/game/view/reach_view.gd").new(self)
var cursor_view = preload("res://scripts/game/view/cursor_view.gd").new(self)
var carrier_view = preload("res://scripts/game/view/carrier_view.gd").new(self)
var model_preload = preload("res://scripts/game/view/model_preload.gd").new(self)
var workshop_view = preload("res://scripts/game/view/workshop_view.gd").new(self)

# Ausgelagerte Spielsysteme (Version 0.1.5)
var view_sys = preload("res://scripts/game/view/visibility_system.gd").new(self)
var outline_sys = preload("res://scripts/game/view/outline_system.gd").new(self)

# Ausgelagerte Spielsysteme (Version 0.1.5)
var build_sys = preload("res://scripts/game/setup/world_builder.gd").new(self)

const SyncCheck := preload("res://scripts/net/sync_check.gd")
# Diagnoseanzeige (Version 0.1.5): null = aus; F9 oder Startparameter --diagnose
const DiagnoseScript := preload("res://scripts/diagnostics/diagnose.gd")
var diag: CanvasLayer = null
const SelectionBoxScript := preload("res://scripts/ui/selection_box.gd")
const FogScript := preload("res://scripts/game/fog_of_war.gd")
const MinimapScript := preload("res://scripts/ui/minimap.gd")
const UiSkinScript := preload("res://scripts/ui/ui_skin.gd")
const UnitVisualScript := preload("res://scripts/game/unit_visual.gd")
const BuildingVisualScript := preload("res://scripts/game/building_visual.gd")
const OptionsMenuScript := preload("res://scripts/ui/options_menu.gd")
const ExplosionScript := preload("res://scripts/game/explosion_effect.gd")
const ModelVisualScript := preload("res://scripts/game/model_visual.gd")
const GateVisualScript := preload("res://scripts/game/gate_visual.gd")
const NatureAssets := preload("res://scripts/game/nature_assets.gd")
const NavigationScript := preload("res://scripts/game/navigation.gd")
const Tooltips := preload("res://scripts/ui/tooltips.gd")

# Kartenmasse: je Partie nach der gewaehlten Groesse gesetzt (_apply_map_scale)
var MAP_SIZE := 440.0
var TERRAIN_EXTENT := 800.0
var COAST_START := 160.0
var COAST_END := 196.0
const SEA_LEVEL := -1.6
const SNAPSHOT_INTERVAL := 0.1
const FOG_INTERVAL := 0.25
const RESOURCE_KEYS := ["food", "wood", "planks", "gold", "stone", "iron", "coal", "metal", "weapons", "bricks", "oil", "fuel", "bread", "concrete", "electronics"]

const PLAYER_COLORS := [
	Color(0.95, 0.25, 0.25),
	Color(0.25, 0.50, 1.00),
	Color(0.25, 0.85, 0.35),
	Color(0.95, 0.80, 0.20),
	Color(0.70, 0.35, 0.95),
	Color(0.20, 0.85, 0.85),
	Color(0.95, 0.55, 0.15),
	Color(0.90, 0.90, 0.90),
]

var config: Dictionary = {}
var entities: Dictionary = {}
var nodes: Dictionary = {}
var players: Dictionary = {}
var ai_state: Dictionary = {}

var next_entity_id := 1
var next_node_id := 1
var local_id := 1
var selected: Array = []
var build_mode := ""
var build_menu := false
var tech_menu := false
var menu_signature := ""

var visual_root: Node3D
# Eingeebneter Boden unter Gebaeuden
const TerrainPadsScript := preload("res://scripts/game/terrain_pads.gd")
# Diese stehen im Wasser oder laufen dem Gelaende nach und ebnen nichts ein
const UNLEVELED := ["wall", "gate", "dock", "naval_yard"]
const HARBORS := ["dock", "naval_yard"]
## Drehen sich beim Bauen von selbst: Haefen zum Wasser, das Bergwerk mit dem Ruecken zum Berg
const SELF_TURNING := ["dock", "naval_yard", "mine"]
var terrain_pads = TerrainPadsScript.new()
const BuildingPlateScript := preload("res://scripts/game/building_plate.gd")
var terrain_node: MeshInstance3D = null
var terrain_arrays: Array = []
var terrain_dirty: Array[Rect2] = []
var entity_visuals: Dictionary = {}
var node_visuals: Dictionary = {}
var scenery_props: Array[Node3D] = []
# Gemeinsames Zeichnen der Naturobjekte (view/nature_batch.gd)
var nature_batch: Node3D = null
var removed_nodes: Dictionary = {}
var ghost: MeshInstance3D
var ghost_model: Node3D
var ghost_panel: PanelContainer
var goods_lines: VBoxContainer
## Sichtbare Schilder des Geologen (Knotennummer -> true)
var sign_ids := {}
var ghost_icon: TextureRect
var ghost_label: Label
## Was fuer das geplante Gebaeude fehlt, rot
var ghost_lack: Label
var ghost_blocked := false
var ghost_building := ""
var map_scale := 1.0
# Wasser, Inseln und Startplaetze (null bei Spielstaenden mit der alten Kartenform)
var map_shape: RefCounted = null
var deferred_notice := ""
var world_clients := {}
var setup_done := false
var hud_options_button: Button = null
# Aus der Lobby: Vorkommen (ausser Wild) werden nicht kleiner
var infinite_resources := false
# Meldet dem Ladebildschirm den Fortschritt des Kartenaufbaus
var loading := Callable()
var terrain_resolution := 320
# Noch unerforschte Baeume, Felsen und Rohstoffe: Nebelzelle -> Knoten
var fog_hidden: Dictionary = {}
# Fremde Gebaeude, die schon einmal in Sicht waren
var seen_buildings: Dictionary = {}
# Ab so vielen Objekten machen sich Einheiten nur noch jedes zweite Bild Platz
const CROWD := 300
var separate_tick := 0
var frame_count := 0
# Ab so vielen Objekten werden Einheiten abwechselnd gerechnet
const CROWD_HALF := 450
const CROWD_THIRD := 750
const CROWD_QUARTER := 950
var crowd_stride := 1
# Figurenanimation: so viele Figuren darf die Engine je Bild hoechstens neu berechnen
const ANIM_BUDGET := 45
var anim_slices := 1
var anim_calls := 0
var crowd_phase := 0
var bar_frame := 0
# Animationen laufen nur nahe der Kamera
var cull_timer := 0.0
var wander_slice := 0
var ghost_previews: Dictionary = {}
# Feste Materialien der Bauvorschau: neu erzeugte je Bild meldeten "material is null"
var ghost_tint: StandardMaterial3D = null
var gate_tints: Array[StandardMaterial3D] = []

var camera_rig: Node3D
var camera: Camera3D
var selection_box: Control
var fog
var fog_timer := 0.0
var snapshot_timer := 0.0
var start_delay := 1.2

var hud: CanvasLayer
var hud_root: Control
var hud_labels: Dictionary = {}
var selected_label: Label
var buttons_box: GridContainer
var message_label: Label
var message_timer := 0.0
var minimap: Control
var minimap_timer := 0.0
var fog_step := 0
# In jedem Rechenschritt neu: Baustelle -> Bauende, und Vorkommen, an denen jemand sammelt
var building_crews := {}
var hunted := {}
# [Gebaeude, Epoche, Volk] -> Modelldatei
var model_paths := {}
var info_icon: TextureRect
var info_label: Label
var queue_box: GridContainer
var command_panel: PanelContainer
var spend_label: Label
var last_resources := {}
var spend_tween: Tween
var node_grid: Dictionary = {}
# Raster aller Einheiten und Gebaeude fuer die Feindsuche, je Rechenschritt neu
const SEEK_CELL := 12.0
# So oft suchen wartende und marschierende Einheiten nach Feinden (Sekunden)
const SCAN_INTERVAL := 0.3
var seek_grid: Dictionary = {}
var animal_ids: Dictionary = {}
var ghost_gate: Node3D
const NODE_CELL := 8.0
const QUEUE_LIMIT := 20
var last_alarm := -20000
var hud_timer := 0.0
var barriers: Dictionary = {}
const BARRIER_SCALE := 3.4
var idle_alert: Button
var wall_start := Vector3.INF
var wall_preview: Array[MeshInstance3D] = []
var pending_hits: Array = []
const ATTACK_PERIOD := 1.25
const WINDUP := 0.55
const PROJECTILE_SPEED := 22.0
var attack_mode := false
var selected_node := -1
var node_ring: MeshInstance3D
var paused := false
var pause_menu: CanvasLayer
var last_group := -1
# Gruppenleiste am linken Rand
var group_bar: VBoxContainer = null
var group_sig := ""
var last_group_time := 0
var queue_signature := ""
var rally_marker: Node3D
const RALLY_DOTS := 40
var sun_light: DirectionalLight3D
var sky_environment: Environment
var fog_enabled := true
var camera_base_position := Vector3(0.0, 36.0, 32.0)
var camera_lift := 0.0
var shake_time := 0.0
var shake_duration := 0.0
var shake_strength := 0.0
var active_effects := 0
var nuke_test_elapsed := 0.0
var nuke_test_stage := 0
var splash_test_done := false
var click_test_timer := 0.0
var click_test_done := false
var tooltip_test_timer := 0.0
var tooltip_test_done := false
var nav_test_done := false
var ghost_test_done := false
var patrol_mode := false
# Flugzeugklasse, fuer die gerade ein Sammelpunkt gesetzt wird
var air_rally_mode := ""
# Drehung des geplanten Gebaeudes (Taste R, in Viertelschritten)
var build_yaw := 0.0
var ai_player: RefCounted
var last_alarm_pos := Vector3.INF
var game_over := false
var end_check := 0.0
# Ergebnis vom Gastgeber (game_end.gd summary) und Anzeige dazu
var game_result := {}
var game_end_panel: CanvasLayer
# Gespielte Zeit in Sekunden (nur Gastgeber zaehlt, ohne Pausen; steht im Spielstand)
var match_time := 0.0
# Verbindungsabbrueche (Gastgeber) und Pause fuer alle (LAN)
var takeover: RefCounted
var net_paused := false
var pause_label: Label
var air_markers: Node3D = null

var noise := FastNoiseLite.new()
var detail_noise := FastNoiseLite.new()
var wetness_noise := FastNoiseLite.new()
var navigation = null
var control_groups: Dictionary = {}
var last_click_id := 0
var last_click_time := 0.0
var rng := RandomNumberGenerator.new()
var dragging := false
var drag_start := Vector2.ZERO
var drag_current := Vector2.ZERO
var debug_sync_printed := false
var debug_timer := 0.0
var screenshot_timer := 0.0
var screenshot_pending := false
var gather_test_done := false


func _apply_map_scale(factor: float) -> void:
	map_scale = clampf(factor, 1.0, 2.0)
	MAP_SIZE = 440.0 * map_scale
	TERRAIN_EXTENT = 800.0 * map_scale
	COAST_START = 160.0 * map_scale
	COAST_END = 196.0 * map_scale
	terrain_resolution = int(320.0 * map_scale)


func _on_language_changed() -> void:
	if setup_done:
		if hud_options_button != null:
			hud_options_button.text = Loc.t("options_title")
		hud_sys._refresh_hud()
		hud_sys._rebuild_commands(true)


func _progress(fraction: float, text: String) -> bool:
	"""Ladebildschirm nachfuehren; false, wenn die Partie inzwischen verlassen wurde."""
	if loading.is_valid():
		await loading.call(fraction, text)
	return is_inside_tree() and not is_queued_for_deletion()


func setup(cfg: Dictionary) -> void:
	config = cfg
	if Net.is_host and Net.in_lan():
		takeover = TakeoverScript.new(self)
		Net.player_dropped.connect(_on_player_dropped)
		multiplayer.peer_disconnected.connect(_forget_client)
		Net.player_rejoined.connect(_on_player_rejoined)
	set_process(false)
	_apply_map_scale(float(config.get("scale", 1.0)))
	infinite_resources = bool(config.get("infinite", false))
	local_id = 1
	if Net.has_session():
		# Nach einem Wiedereinstieg spielt man mit der alten Spielernummer weiter
		local_id = Net.my_pid()
		if local_id == 0:
			local_id = 1
	rng.seed = int(config.get("seed", 123456))
	noise.seed = int(config.get("seed", 123456))
	noise.frequency = 0.011
	noise.fractal_octaves = 4
	detail_noise.seed = int(config.get("seed", 123456)) + 977
	detail_noise.frequency = 0.052
	detail_noise.fractal_octaves = 2
	wetness_noise.seed = int(config.get("seed", 123456)) + 4231
	wetness_noise.frequency = 0.021
	wetness_noise.fractal_octaves = 2
	if int(config.get("shape", 1)) >= 2:
		map_shape = MapShapeScript.new()
		map_shape.setup(String(config.get("map", "continental")), int(config.get("seed", 123456)), MAP_SIZE, config.get("starts", []), int(config.get("shape", 1)))
		map_shape.build_cache()
		COAST_END = map_shape.sea_edge
		COAST_START = COAST_END - 36.0

	if not await _progress(0.05, Loc.t("Gelände wird geformt …")):
		return
	build_sys._build_environment()
	if not await _progress(0.2, Loc.t("Oberfläche wird aufgebaut …")):
		return
	build_sys._build_camera()
	build_sys._build_selection_overlay()
	build_sys._build_hud()
	build_sys._build_ghost()

	if not await _progress(0.3, Loc.t("Wege werden berechnet …")):
		return
	navigation = NavigationScript.new()
	navigation.setup(MAP_SIZE * 0.55, Callable(self, "_terrain_height"), SEA_LEVEL, Callable(self, "_too_steep"))
	navigation.setup_water(MAP_SIZE * 0.64, Callable(self, "_terrain_height"), SEA_LEVEL)

	fog = FogScript.new()
	fog.name = "FogOfWar"
	add_child(fog)
	fog.setup(TERRAIN_EXTENT, Callable(self, "_terrain_height"))
	fog.setup_mountains(map_shape)

	AudioManager.play_epoch_music(int(config.get("start_epoch", 1)))
	# Dauerhafte Umgebungsgeraeusche (dayambient) abgeschaltet: stoeren; die Angriffswarnung ist ein eigener Ton
	if not Loc.language_changed.is_connected(_on_language_changed):
		Loc.language_changed.connect(_on_language_changed)
	if not Settings.changed.is_connected(_apply_visual_settings):
		Settings.changed.connect(_apply_visual_settings)
	_apply_visual_settings()

	if not await _progress(0.4, Loc.t("Rohstoffe werden verteilt …")):
		return
	if Net.is_host:
		build_sys._build_resource_nodes()
		build_sys._spawn_initial()
		_build_ai_state()
	if not await _progress(0.48, Loc.t("Landschaft wächst …")):
		return
	build_sys._build_scenery()
	if not await _progress(0.56, Loc.t("Wälder wachsen …")):
		return
	if Net.is_host:
		build_sys._build_forests()
		geology_sys.scatter(_spawn_points())
	if not await _progress(0.63, Loc.t("Letzte Handgriffe …")):
		return
	build_sys._build_fish()
	if Net.is_host and not Net.pending_load.is_empty():
		SaveGame.apply(self, Net.pending_load)
		Net.pending_load = {}
	if not await model_preload.fill(Callable(self, "_progress"), 0.66):
		return
	if not Net.is_host:
		_request_full_state_later()

	if (OS.get_cmdline_user_args().has("--ww2") or OS.get_cmdline_user_args().has("--navy")) and Net.is_host:
		build_sys._setup_ww2_scenario.call_deferred()
	if OS.get_cmdline_user_args().has("--navy") and Net.is_host:
		build_sys._setup_navy_scenario.call_deferred()

	if OS.get_cmdline_user_args().has("--model-test") and Net.is_host:
		var model_center := _player_center(local_id)
		var model_types := ["house", "barracks", "temple", "tower", "wall", "gate", "university", "stable"]
		for index in range(model_types.size()):
			var angle := TAU * float(index) / float(model_types.size())
			_create_building(String(model_types[index]), local_id, model_center + Vector3(cos(angle) * 12.0, 0.0, sin(angle) * 12.0), true)
		_create_unit("catapult", local_id, model_center + Vector3(7.0, 0.0, 6.0))
		_create_unit("spear_man", local_id, model_center + Vector3(-7.0, 0.0, 6.0))
		camera_base_position = Vector3(0.0, 60.0, 58.0)
		camera.position = camera_base_position
		camera_rig.position = model_center

	if OS.get_cmdline_user_args().has("--screenshot-test"):
		screenshot_pending = true
		for id in entities.keys():
			if int(entities[id].get("owner", -1)) == local_id and selected.size() < 6:
				selected.append(int(id))

	var ids := _sorted_player_ids()
	var index := ids.find(local_id)
	if index < 0:
		index = 0
	camera_rig.position = _player_spawn(index)
	hud_sys._refresh_hud()
	hud_sys._rebuild_commands(true)
	setup_done = true
	if not deferred_notice.is_empty():
		_show_message(deferred_notice)
		deferred_notice = ""
	set_process(true)
	if OS.get_cmdline_user_args().has("--diagnose"):
		_toggle_diagnose()
	if _debug_log():
		print("WORLD ready local=%d host=%s entities=%d nodes=%d" % [local_id, str(Net.is_host), entities.size(), nodes.size()])


# Mindestabstand zwischen Vorkommen, damit Platz fuer Mauern und Gebaeude bleibt
const MINERAL_GAP := 13.0
const MINERALS := ["gold", "stone", "iron", "coal"]


const SCENERY_GROUPS := [
	# Waldgruppen: mehrere Ebenen, damit Waldsaende natürlich wirken
	{"model": "tree_spruce_a", "count": 34, "scale": 3.4, "wet": 0.25, "dry": 0.9, "cluster": 5},
	{"model": "tree_spruce_b", "count": 20, "scale": 3.0, "wet": 0.3, "dry": 0.9, "cluster": 4},
	{"model": "tree_spruce_c", "count": 24, "scale": 3.8, "wet": 0.2, "dry": 0.95, "cluster": 4},
	{"model": "tree_spruce_d", "count": 16, "scale": 3.2, "wet": 0.35, "dry": 0.85, "cluster": 3},
	{"model": "tree_pine", "count": 12, "scale": 3.6, "wet": 0.1, "dry": 0.95, "cluster": 3},
	{"model": "tree_fir", "count": 14, "scale": 3.0, "wet": 0.15, "dry": 0.6, "cluster": 3},
	{"model": "tree_maple_a", "count": 16, "scale": 3.2, "wet": 0.45, "dry": 0.8, "cluster": 3},
	{"model": "tree_maple_b", "count": 18, "scale": 3.6, "wet": 0.4, "dry": 0.85, "cluster": 3},
	{"model": "tree_maple_c", "count": 12, "scale": 3.0, "wet": 0.5, "dry": 0.75, "cluster": 3},
	{"model": "tree_maple_d", "count": 14, "scale": 3.8, "wet": 0.35, "dry": 0.9, "cluster": 3},
	{"model": "tree_palm_a", "count": 8, "scale": 3.6, "wet": 0.8, "dry": 0.25, "cluster": 3},
	{"model": "tree_palm_b", "count": 6, "scale": 4.0, "wet": 0.85, "dry": 0.2, "cluster": 2},
	{"model": "tree_palm_c", "count": 5, "scale": 3.4, "wet": 0.9, "dry": 0.2, "cluster": 2},
	{"model": "tree_acacia", "count": 8, "scale": 2.9, "wet": 0.15, "dry": 0.95, "cluster": 2},
	{"model": "tree_apple", "count": 7, "scale": 2.7, "wet": 0.5, "dry": 0.85, "cluster": 2},
	{"model": "tree_dead_a", "count": 6, "scale": 2.9, "wet": 0.0, "dry": 1.0, "cluster": 1},
	{"model": "tree_dead_b", "count": 5, "scale": 3.2, "wet": 0.0, "dry": 1.0, "cluster": 1},
	{"model": "prop_bush", "count": 18, "scale": 1.3, "wet": 0.4, "dry": 0.9, "cluster": 3},
	{"model": "prop_rock", "count": 7, "scale": 1.9, "wet": 0.2, "dry": 0.8, "cluster": 1},
	{"model": "prop_rocks", "count": 12, "scale": 1.6, "wet": 0.25, "dry": 0.9, "cluster": 2},
	# Mineralvorkommen als Landschaftsdetails
	{"model": "node_stone", "count": 16, "scale": 1.3, "wet": 0.15, "dry": 1.0, "cluster": 2},
	{"model": "prop_grass", "count": 22, "scale": 1.3, "wet": 0.4, "dry": 1.0, "cluster": 4},
	{"model": "prop_crabgrass", "count": 16, "scale": 1.2, "wet": 0.3, "dry": 1.0, "cluster": 3},
	{"model": "prop_cattails", "count": 10, "scale": 1.2, "wet": 1.0, "dry": 0.05, "cluster": 3},
	{"model": "prop_fern", "count": 10, "scale": 1.2, "wet": 0.85, "dry": 0.4, "cluster": 3},
	{"model": "prop_roses", "count": 8, "scale": 1.0, "wet": 0.5, "dry": 0.9, "cluster": 2},
	{"model": "prop_daisies", "count": 8, "scale": 1.0, "wet": 0.5, "dry": 0.9, "cluster": 2},
	{"model": "prop_thistles", "count": 6, "scale": 1.0, "wet": 0.4, "dry": 1.0, "cluster": 2},
	{"model": "prop_violets", "count": 6, "scale": 1.0, "wet": 0.6, "dry": 0.9, "cluster": 2},
]


# Waelder je Kartentyp: nahe jedem Start und im neutralen Gebiet
const MAP_TYPES := {
	"continental": {"per_player": 3, "neutral": 46},
	"plains": {"per_player": 2, "neutral": 20},
	"forest": {"per_player": 4, "neutral": 90},
	"mediterranean": {"per_player": 3, "neutral": 40},
	"highlands": {"per_player": 3, "neutral": 42},
	"mountains": {"per_player": 3, "neutral": 44},
	"large_islands": {"per_player": 3, "neutral": 30},
	"small_islands": {"per_player": 3, "neutral": 30},
	"tournament_islands": {"per_player": 3, "neutral": 18},
}
const FOREST_SPECIES := [
	["tree_spruce_a", "tree_spruce_b", "tree_pine"],
	["tree_maple_a", "tree_maple_b", "tree_maple_d"],
]


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_neu.gd)
func _create_node(kind: String, position: Vector3, look: Dictionary = {}) -> void:
	build_sys._create_node(kind, position, look)

func _node_cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / NODE_CELL), floori(z / NODE_CELL))


func _nodes_near(x: float, z: float, radius: float) -> Array:
	var result: Array = []
	var low := _node_cell(x - radius, z - radius)
	var high := _node_cell(x + radius, z + radius)
	for cx in range(low.x, high.x + 1):
		for cz in range(low.y, high.y + 1):
			for id in node_grid.get(Vector2i(cx, cz), []):
				if nodes.has(id):
					result.append(id)
	return result


# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/save_game.gd)
func _create_node_visual(id: int, node: Dictionary) -> void:
	build_sys._create_node_visual(id, node)

const START_STOCK := {"food": 350, "wood": 350, "gold": 250, "stone": 250, "iron": 150, "planks": 0, "coal": 0, "metal": 0, "weapons": 0, "bricks": 0, "oil": 0, "fuel": 0, "bread": 0, "concrete": 0, "electronics": 0}


func _start_epoch() -> int:
	return clampi(int(config.get("start_epoch", 1)), 1, 15)


func _max_epoch() -> int:
	return clampi(int(config.get("end_epoch", 15)), _start_epoch(), 15)


# erster Angriff (s), Abstand (s), Mindestarmee, erste Welle, Zuwachs je Welle, groesste Welle,
# Buerger, Ausbildungstakt (s), vorher noetige Epochenaufstiege
const AI_LEVELS := {
	"easy": {"first": 1500.0, "every": 360.0, "army": 8, "open": 3, "grow": 1, "wave": 8, "citizens": 8, "train": 22.0, "rise": 2},
	"normal": {"first": 1080.0, "every": 220.0, "army": 10, "open": 5, "grow": 2, "wave": 14, "citizens": 12, "train": 12.0, "rise": 1},
	"hard": {"first": 660.0, "every": 120.0, "army": 10, "open": 8, "grow": 4, "wave": 32, "citizens": 15, "train": 6.0, "rise": 1},
}


func _ai_level(pid: int = 0) -> Dictionary:
	return AI_LEVELS.get(_ai_difficulty(pid), AI_LEVELS["normal"])


func _ai_difficulty(pid: int = 0) -> String:
	"""Stufe eines Computergegners: eigene Wahl aus der Lobby, sonst die allgemeine der Partie."""
	var peer: Dictionary = config.get("peers", {}).get(pid, {})
	return String(peer.get("difficulty", config.get("ai_difficulty", "normal")))


func _build_ai_state() -> void:
	var peers: Dictionary = config.get("peers", {})
	for raw_id in peers.keys():
		var peer: Dictionary = peers[raw_id]
		if not bool(peer.get("ai", false)):
			continue
		ai_state[int(raw_id)] = {
			"economy": 2.0,
			"build": 8.0,
			"military": 6.0,
			"attack": float(_ai_level(int(raw_id))["first"]),
			"wave": 0,
		}


func _exit_tree() -> void:
	model_preload.finish()


func _process(delta: float) -> void:
	_update_camera(delta)
	_update_ghost()
	cursor_view.update(delta)
	model_preload.tick(delta)
	if not paused and not net_paused:
		workshop_sys.grow(delta)
		carrier_view.update(delta)
		workshop_view.update(delta)
		reach_view.update()

	if Net.is_host:
		if start_delay > 0.0:
			start_delay -= delta
		else:
			# Countdown bis zur KI-Uebernahme laeuft in Echtzeit, steht aber still, solange die Partie angehalten ist
			if takeover != null and not net_paused:
				takeover.process(delta)
			if not paused and not net_paused:
				var t_sim := Time.get_ticks_usec() if diag != null else 0
				_simulate(delta)
				if diag != null:
					diag.measure("Simulation", Time.get_ticks_usec() - t_sim)
			snapshot_timer += delta
			# Bei sehr vielen Einheiten seltener senden
			if snapshot_timer >= (SNAPSHOT_INTERVAL if entities.size() < 300 else SNAPSHOT_INTERVAL * 2.0):
				snapshot_timer = 0.0
				snap_sys._broadcast_snapshot()
	else:
		snap_sys._interpolate_visuals(delta)

	if fog_enabled:
		fog_timer += delta
		if fog_timer >= FOG_INTERVAL:
			fog_timer = 0.0
			# Geteilte Sicht: man sieht alles, was man selbst oder ein Verbuendeter sieht
			fog.update_visibility(Teams.allies_of(players, local_id, true) if players.has(local_id) else [local_id], entities, Callable(self, "_vision_of"))
			fog.refresh()
			fog_step = 2
		elif fog_step > 0:
			# Auf mehrere Bilder verteilt, damit keines davon ruckelt
			fog_step -= 1
			if fog_step == 1:
				view_sys._update_entity_visibility()
			else:
				view_sys._update_animal_visibility()
		view_sys._reveal_props()
	else:
		for raw_id in entity_visuals.keys():
			var visual: Dictionary = entity_visuals[raw_id]
			var root: Node3D = visual["root"]
			root.visible = not _is_hidden_from(local_id, entities.get(int(raw_id), {}))

	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0:
			message_label.text = ""

	frame_count += 1
	if frame_count % crowd_stride == 0:
		hud_sys._update_selection_rings()
	bar_frame = (bar_frame + 1) % (3 * crowd_stride)
	outline_sys.tick(delta)
	if bar_frame == 0:
		hud_sys._update_health_bars()
	hud_sys._rebuild_commands()
	var t_anim := Time.get_ticks_usec() if diag != null else 0
	view_sys._animate_visuals(delta)
	if diag != null:
		diag.measure("Animation", Time.get_ticks_usec() - t_anim)
	hud_sys._update_selected_info()
	hud_sys._update_queue_row()
	hud_sys._update_affordability()
	if frame_count % 4 == 0:
		hud_sys._update_site_labels()
	hud_sys._update_idle_button()
	hud_sys._update_finds_button()
	hud_timer -= delta
	if hud_timer <= 0.0:
		hud_timer = 0.2
		hud_sys._refresh_hud()
	_update_gates(delta)
	cull_timer -= delta
	if cull_timer <= 0.0:
		cull_timer = 0.2
		view_sys._cull_animations()
		_refresh_building_models()
	view_sys._animate_animals(delta)
	naval_sys._animate_fish(delta)
	flight_sys._animate_flight(delta)
	hud_sys._update_rally_marker()
	_check_game_end(delta)
	minimap_timer += delta
	if minimap != null and minimap_timer >= 0.25:
		minimap_timer = 0.0
		minimap.queue_redraw()
	if dragging:
		selection_box.set_drag(drag_start, drag_current)

	if OS.get_cmdline_user_args().has("--gather-test") and not gather_test_done and Net.is_host and start_delay <= 0.0:
		gather_test_done = true
		var center := _player_center(local_id)
		var citizen := _find_citizen(local_id, center)
		if citizen > 0:
			var node_id := _nearest_node(entities[citizen]["pos"])
			if node_id > 0:
				_apply_gather(local_id, [citizen], node_id)

	if screenshot_pending:
		screenshot_timer += delta
		var shot_threshold := 7.0 if OS.get_cmdline_user_args().has("--gather-test") else 4.0
		if screenshot_timer >= shot_threshold:
			screenshot_pending = false
			_capture_screenshot()

	if OS.get_cmdline_user_args().has("--tooltip-test") and Net.is_host and not tooltip_test_done and start_delay <= 0.0:
		tooltip_test_timer += delta
		if tooltip_test_timer >= 1.0:
			tooltip_test_done = true
			_open_build()
			var reported: Array[String] = []
			for child in buttons_box.get_children():
				if child is Button:
					var button := child as Button
					reported.append("%s => %s" % [button.text, button.tooltip_text.replace("\n", " | ")])
			print("TOOLTIP TEST count=", reported.size())
			for line in reported:
				print("   ", line)

	if OS.get_cmdline_user_args().has("--ghost-test") and Net.is_host and not ghost_test_done and start_delay <= 0.0:
		ghost_test_done = true
		_open_build()
		_on_build_selected("house")
		var center := _player_center(local_id)
		# Ein fertiges Haus neben die Siedlung setzen, um die Bodenlage zu pruefen
		_create_building("house", local_id, center + Vector3(8.0, 0.0, 5.0), true)
		camera_rig.position = center + Vector3(4.0, 0.0, 10.0)
		camera_base_position = Vector3(0.0, 20.0, 18.0)
		Input.warp_mouse(Vector2(get_viewport().get_visible_rect().size.x * 0.42,
			get_viewport().get_visible_rect().size.y * 0.55))
		print("GHOST TEST build_mode=", build_mode)

	if OS.get_cmdline_user_args().has("--nav-test") and not nav_test_done and start_delay <= 0.0:
		nav_test_done = true
		if navigation != null:
			var land_points: Array[Vector3] = []
			for gz in range(-50, 51, 10):
				for gx in range(-50, 51, 10):
					var p := Vector3(float(gx), 0.0, float(gz))
					p.y = _terrain_height(p.x, p.z)
					if p.y > SEA_LEVEL + 0.6 and not navigation.is_building_blocked(p):
						land_points.append(p)
			print("NAV TEST landpunkte=", land_points.size())
			var blocked_total := 0
			for gz in range(-70, 71, 10):
				for gx in range(-70, 71, 10):
					var p2 := Vector3(float(gx), 0.0, float(gz))
					if navigation.is_building_blocked(p2):
						blocked_total += 1
			print("NAV TEST wasserzellen=", blocked_total)
			var settlement := _player_center(local_id)
			print("NAV TEST gebaeudefeld belegt=", navigation.is_building_blocked(settlement))
			# Weg direkt durch das Gebaeude muss aussen herum fuehren
			var side_a := settlement + Vector3(-6.0, 0.0, 0.0)
			var side_b := settlement + Vector3(6.0, 0.0, 0.0)
			var around: Array = navigation.find_path(side_a, side_b)
			var around_length := 0.0
			var previous_around := side_a
			for step2 in around:
				around_length += previous_around.distance_to(step2)
				previous_around = step2
			print("NAV TEST um gebaeude: luftlinie=12.0 weg=%.1f punkte=%d" % [around_length, around.size()])
			if land_points.size() >= 2:
				var from_point := land_points[0]
				var to_point := land_points[land_points.size() - 1]
				var path: Array = navigation.find_path(from_point, to_point)
				print("NAV TEST pfad punkte=", path.size(), " von ", from_point, " nach ", to_point)
				var straight := (to_point - from_point).length()
				var walked := 0.0
				var previous := from_point
				for step in path:
					walked += previous.distance_to(step)
					previous = step
				print("NAV TEST luftlinie=%.1f weg=%.1f" % [straight, walked])

	if OS.get_cmdline_user_args().has("--click-test") and Net.is_host and not click_test_done and start_delay <= 0.0:
		click_test_timer += delta
		if click_test_timer >= 1.0:
			click_test_done = true
			var target_id := 0
			for id in entities.keys():
				var entity: Dictionary = entities[id]
				if int(entity.get("owner", -1)) == local_id and String(entity.get("kind", "")) == "unit":
					target_id = int(id)
					break
			if target_id > 0:
				var screen_pos := camera.unproject_position(entities[target_id]["pos"] + Vector3.UP)
				selected.clear()
				var press := InputEventMouseButton.new()
				press.button_index = MOUSE_BUTTON_LEFT
				press.pressed = true
				press.position = screen_pos
				get_viewport().push_input(press)
				var release := InputEventMouseButton.new()
				release.button_index = MOUSE_BUTTON_LEFT
				release.pressed = false
				release.position = screen_pos
				get_viewport().push_input(release)
				print("CLICK TEST screen=", screen_pos, " selected=", selected.size(), " filter=", hud_root.mouse_filter, " selbox=", selection_box.mouse_filter, " hovered=", get_viewport().gui_get_hovered_control())

	if OS.get_cmdline_user_args().has("--splash-test") and Net.is_host and start_delay <= 0.0 and not splash_test_done:
		splash_test_done = true
		var enemy_id := 2 if players.has(2) else -1
		if enemy_id > 0:
			var primary_id := _find_building(enemy_id, ["settlement", "town_center", "capitol"])
			if primary_id > 0:
				var primary: Dictionary = entities[primary_id]
				var center: Vector3 = primary["pos"]
				var attacker_id := _create_unit("catapult", local_id, center + Vector3(10.0, 0.0, 0.0))
				var attacker: Dictionary = entities[attacker_id]
				var before := {}
				for id in entities.keys():
					var entity: Dictionary = entities[id]
					if int(entity.get("owner", -1)) == enemy_id and entity["pos"].distance_to(center) <= 6.0:
						before[int(id)] = int(entity.get("hp", 0))
				print("SPLASH BEFORE ", before)
				var dead: Array = []
				combat_sys._apply_splash_damage(attacker, primary, float(_def_of(attacker).get("splash_radius", 3.5)), dead)
				var after := {}
				for id in before.keys():
					if entities.has(id):
						after[id] = int(entities[id].get("hp", 0))
				print("SPLASH AFTER ", after, " dead=", dead)

	if OS.get_cmdline_user_args().has("--nuke-test") and Net.is_host and not Net.in_lan() and start_delay <= 0.0:
		nuke_test_elapsed += delta
		if nuke_test_stage == 0 and nuke_test_elapsed >= 1.6:
			nuke_test_stage = 1
			effect_sys._nuclear_strike(camera_rig.position + Vector3(8.0, 0.0, 8.0), local_id, 0)
		elif nuke_test_stage == 1 and nuke_test_elapsed >= 1.85:
			nuke_test_stage = 2
			_capture_screenshot_to(ProjectSettings.globalize_path("res://nuke_0.png"))
		elif nuke_test_stage == 2 and nuke_test_elapsed >= 2.60:
			nuke_test_stage = 3
			_capture_screenshot_to(ProjectSettings.globalize_path("res://nuke_1.png"))
		elif nuke_test_stage == 3 and nuke_test_elapsed >= 4.00:
			nuke_test_stage = 4
			_capture_screenshot_to(ProjectSettings.globalize_path("res://nuke_2.png"))
		elif nuke_test_stage == 4 and nuke_test_elapsed >= 7.00:
			nuke_test_stage = 5
			_capture_screenshot_to(ProjectSettings.globalize_path("res://nuke_3.png"))

	if _debug_log() and Net.is_host:
		debug_timer += delta
		if debug_timer >= 10.0:
			debug_timer = 0.0
			var parts: Array = []
			for pid in players.keys():
				var player: Dictionary = players[pid]
				parts.append(Loc.t("p%d[e%d pop%d/%d units=%d]") % [
					int(pid), int(player.get("epoch", 1)),
					int(player.get("pop", 0)), int(player.get("pop_cap", 0)),
					_count_units(int(pid)),
				])
			print("STATE ", " ".join(parts), " entities=", entities.size(), " nodes=", nodes.size())


func _update_camera(delta: float) -> void:
	var zoom_factor := camera.position.y / 36.0
	var speed := 26.0 * zoom_factor
	var move := Vector3.ZERO
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	if not typing and (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)):
		move.z -= 1.0
	if not typing and (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)):
		move.z += 1.0
	if not typing and (Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)):
		move.x -= 1.0
	if not typing and (Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)):
		move.x += 1.0
	# Randscrollen wie in Echtzeitstrategie ueblich
	var mouse := get_viewport().get_mouse_position()
	var screen := get_viewport().get_visible_rect().size
	var edge := 56.0
	# Im Vollbild liegt der aeusserste Bildschirmpixel knapp neben dem Fenster:
	# Position vom Betriebssystem holen und auf das Fenster begrenzen
	var window := get_window()
	var raw := DisplayServer.mouse_get_position() - window.position
	var inside := raw.x >= -12 and raw.y >= -12 and raw.x <= window.size.x + 12 and raw.y <= window.size.y + 12
	if raw.x <= 0:
		mouse.x = 0.0
	elif raw.x >= window.size.x - 1:
		mouse.x = screen.x
	if raw.y <= 0:
		mouse.y = 0.0
	elif raw.y >= window.size.y - 1:
		mouse.y = screen.y
	mouse = mouse.clamp(Vector2.ZERO, screen)
	if inside and window.has_focus():
		var push := Vector2.ZERO
		push.x = -clampf((edge - mouse.x) / edge, 0.0, 1.0) + clampf((mouse.x - (screen.x - edge)) / edge, 0.0, 1.0)
		push.y = -clampf((edge - mouse.y) / edge, 0.0, 1.0) + clampf((mouse.y - (screen.y - edge)) / edge, 0.0, 1.0)
		# Ueber Knoepfen und Karte nur ganz am Rand scrollen
		var hovered := get_viewport().gui_get_hovered_control()
		var at_border := mouse.x < 6.0 or mouse.y < 6.0 or mouse.x > screen.x - 6.0 or mouse.y > screen.y - 6.0
		# Auch zwischen den Knoepfen im Bau- und Befehlsmenue nicht scrollen (Rand dort nur ganz unten)
		var over_menu: bool = hovered is BaseButton or hovered == minimap or (command_panel != null and command_panel.visible and command_panel.get_global_rect().grow(10.0).has_point(mouse))
		if push != Vector2.ZERO and (at_border or not over_menu):
			move += Vector3(signf(push.x) * clampf(absf(push.x) * 1.6, 0.0, 1.0), 0.0, signf(push.y) * clampf(absf(push.y) * 1.6, 0.0, 1.0))
	if move.length() > 0.0:
		move = move.normalized().rotated(Vector3.UP, camera_rig.rotation.y)
		camera_rig.position += move * speed * delta
	if not typing and Input.is_key_pressed(KEY_Q):
		camera_rig.rotation.y -= delta * 1.5
	if not typing and Input.is_key_pressed(KEY_E):
		camera_rig.rotation.y += delta * 1.5
	# Auf das Spielfeld begrenzen (Karte plus Kuestenstreifen)
	var limit := COAST_END + 36.0
	camera_rig.position.x = clampf(camera_rig.position.x, -limit, limit)
	camera_rig.position.z = clampf(camera_rig.position.z, -limit, limit)
	_lift_camera(delta)
	camera.position = camera_base_position
	view_sys._apply_detail()
	if shake_time > 0.0:
		shake_time = maxf(0.0, shake_time - delta)
		var factor := clampf(shake_time / maxf(0.001, shake_duration), 0.0, 1.0)
		camera.position += Vector3(randf_range(-1.0, 1.0), randf_range(-0.7, 0.7), 0.0) * shake_strength * factor


func _lift_camera(delta: float) -> void:
	"""Ueber Bergen nicht mithuepfen, aber nie im Berg stecken."""
	var spot := camera_rig.position
	var ground := _terrain_height(spot.x, spot.z)
	if map_shape == null or map_shape.massifs.is_empty():
		camera_rig.position.y = ground
		return
	ground -= map_shape.relief(spot.x, spot.z)
	var eye := spot + camera_base_position.rotated(Vector3.UP, camera_rig.rotation.y)
	# Auch der Hang direkt vor der Kamera soll nicht ins Bild ragen
	var top := maxf(map_shape.air_floor(eye.x, eye.z), map_shape.air_floor(lerpf(eye.x, spot.x, 0.35), lerpf(eye.z, spot.z, 0.35)))
	var wanted := maxf(0.0, top + 9.0 - camera_base_position.y)
	camera_lift = lerpf(camera_lift, wanted, minf(1.0, delta * 5.0))
	camera_rig.position.y = ground + camera_lift


func _too_steep(x: float, z: float) -> bool:
	"""Am Berg: weder begehbar noch bebaubar."""
	return map_shape != null and map_shape.too_steep(x, z)


func _mountain_between(one: Dictionary, other: Dictionary) -> bool:
	"""Berge versperren am Boden Schuss und Sicht. Was fliegt, ist darueber."""
	if map_shape == null or map_shape.massifs.is_empty():
		return false
	for entity in [one, other]:
		if String(entity.get("role", "")) == "air" and not drone_sys.is_docked(entity):
			return false
	return map_shape.blocks_line(_eye_of(one), _eye_of(other))


func _eye_of(entity: Dictionary) -> Vector3:
	return entity["pos"] + Vector3.UP * (4.0 if String(entity.get("kind", "")) == "building" else 1.8)


func _air_lift(x: float, z: float) -> float:
	"""Zusaetzliche Hoehe, mit der Flugzeuge weich ueber Berge steigen."""
	return map_shape.air_floor(x, z) - map_shape.relief(x, z) if map_shape != null and not map_shape.massifs.is_empty() else 0.0


func _request_full_state_later() -> void:
	await get_tree().create_timer(1.5).timeout
	if not Net.is_host and Net.has_session():
		_request_full_state.rpc_id(1)


func _show_ghost_gate(point: Vector3, yaw: float, blocked: bool) -> void:
	"""Vorschau in echter Groesse mit Turm und Torblatt, passend zur Mauer gedreht."""
	var epoch := _gate_epoch(local_id)
	if ghost_gate != null and int(ghost_gate.get_meta("epoch", 0)) != epoch:
		ghost_gate.queue_free()
		ghost_gate = null
	if ghost_gate == null:
		ghost_gate = Node3D.new()
		ghost_gate.set_meta("epoch", epoch)
		add_child(ghost_gate)
		var piece := ModelVisualScript.new()
		piece.call("setup", _building_model("gate", local_id), "building", 4.0, _player_color(local_id), 0.0)
		ghost_gate.add_child(piece)
		if piece.get("model_root") != null:
			_shape_gate(piece, epoch, local_id)
	if gate_tints.is_empty():
		for color in [Color(0.35, 1.0, 0.5, 0.5), Color(1.0, 0.25, 0.2, 0.5)]:
			var tint := StandardMaterial3D.new()
			tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tint.albedo_color = color
			gate_tints.append(tint)
	var material := gate_tints[1 if blocked else 0]
	for mesh in ghost_gate.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = material
	ghost_gate.visible = true
	ghost_gate.position = point
	ghost_gate.rotation.y = yaw + PI * 0.5


func _update_ghost() -> void:
	if ghost_gate != null and build_mode != "gate":
		ghost_gate.visible = false
	if build_mode != "wall":
		wall_start = Vector3.INF
	if wall_start == Vector3.INF:
		_update_wall_preview([])
	else:
		_update_wall_preview(_wall_segments(wall_start, _ground_point(get_viewport().get_mouse_position())))
	if build_mode.is_empty() or not GameData.buildings.has(build_mode):
		ghost.visible = false
		ghost_model.visible = false
		ghost_blocked = false
		ghost_panel.visible = _update_sign_panel()
		return
	var building: Dictionary = GameData.buildings.get(build_mode, {})
	var size: Array = building.get("size", [3.0, 2.0, 3.0])
	var mouse := get_viewport().get_mouse_position()
	if build_mode in ["gate", "wall"]:
		ghost.visible = false
		ghost_model.visible = false
		_update_ghost_panel(build_mode, mouse, building)
		var spot := _ground_point(mouse)
		if build_mode == "gate":
			var snapped_gate := _gate_snap(spot)
			_show_ghost_gate(snapped_gate[0], snapped_gate[1], _placement_problem("gate", snapped_gate[0], snapped_gate[1]) != "")
		elif wall_start == Vector3.INF:
			_update_wall_preview(_wall_segments(spot, spot))
		return
	var point := _ground_point(mouse)
	var turn := build_yaw
	if build_mode == "tower":
		var snapped_tower := _tower_snap(point, turn)
		point = snapped_tower[0]
		turn = snapped_tower[1]
	elif build_mode in SELF_TURNING:
		turn = _natural_yaw(build_mode, point)
	point.y = build_sys._level_height(build_mode, point, _extent(build_mode, turn))
	ghost.visible = true
	ghost.rotation.y = turn
	var blocked := _placement_problem(build_mode, point, turn) != ""
	ghost_blocked = blocked
	(ghost.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.2, 0.15, 0.45) if blocked else Color(0.3, 1.0, 0.4, 0.28)
	ghost.scale = Vector3(float(size[0]), float(size[1]), float(size[2]))
	ghost.position = point + Vector3(0.0, float(size[1]) * 0.5, 0.0)
	_update_ghost_model(build_mode, point, size)
	ghost_model.rotation.y = turn
	_update_ghost_panel(build_mode, mouse, building)


func _update_ghost_model(type_id: String, point: Vector3, size: Array) -> void:
	"""Zeigt das Modell des Gebaeudes als Vorschau in der Planphase."""
	# Vorschauen aufheben statt loeschen: das Loeschen meldete "material is null"
	var model_path := _building_model(type_id, local_id)
	var key := type_id + "|" + model_path
	if ghost_building != key:
		ghost_building = key
		if not ghost_previews.has(key):
			var preview: Node3D = null
			if ResourceLoader.exists(model_path):
				preview = ModelVisualScript.new()
				preview.call("setup", model_path, "building", maxf(float(size[0]), float(size[2])),
					_player_color(local_id), 0.30)
			elif GameData.buildings.has(type_id):
				preview = BuildingVisualScript.new()
				preview.call("setup", type_id, GameData.buildings[type_id], _player_color(local_id),
					GameData.palette_for(type_id))
			if preview != null:
				preview.set_meta("ghost_preview", true)
				ghost_model.add_child(preview)
				ghost_previews[key] = preview
		for other in ghost_previews:
			(ghost_previews[other] as Node3D).visible = other == key
	ghost_model.visible = true
	ghost_model.position = point
	# Geisterdarstellung: halbtransparent, hellblau, ohne Schatten
	if ghost_tint == null:
		ghost_tint = StandardMaterial3D.new()
		ghost_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ghost_tint.albedo_color = Color(0.42, 0.88, 1.0, 0.62)
		ghost_tint.emission_enabled = true
		ghost_tint.emission = Color(0.15, 0.55, 0.85)
		ghost_tint.emission_energy_multiplier = 0.55
	for node in ghost_model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_instance.material_override = ghost_tint


func _update_ghost_panel(type_id: String, mouse: Vector2, building: Dictionary) -> void:
	"""Symbol und Tooltip des geplanten Gebaeudes am Cursor."""
	ghost_panel.visible = true
	var icon := GameData.icon_for(type_id, "building")
	if icon != null:
		ghost_icon.texture = icon
	var text := "%s  ·  %d×%d" % [
		GameData.building_name(type_id),
		int(building.get("size", [4, 3, 4])[0]),
		int(building.get("size", [4, 3, 4])[2]),
	]
	var cost := _civ_cost(building.get("cost", {}), local_id, type_id)
	if not cost.is_empty():
		text += "\n" + Tooltips.cost_text(cost)
	ghost_lack.text = hud_sys._missing_text(cost)
	ghost_lack.visible = ghost_lack.text != ""
	if Tooltips.workers_text(type_id) != "":
		text += "\n" + Tooltips.workers_text(type_id)
	if not type_id in ["wall", "gate"] + SELF_TURNING:
		text += Loc.t("\nR: drehen")
	ghost_label.text = text
	ghost_panel.tooltip_text = Tooltips.building_tooltip(type_id)
	_place_ghost_panel(mouse)


func _update_sign_panel() -> bool:
	"""Schild des Geologen unter dem Mauszeiger: sagt ohne Klick, was dort liegt."""
	var mouse := get_viewport().get_mouse_position()
	if get_viewport().gui_get_hovered_control() != null or dragging:
		return false
	var id := _node_at(mouse, false, true)
	if id < 0:
		return false
	ghost_panel.visible = true
	ghost_icon.texture = hud_sys.good_icon(String(nodes[id]["ore"]))
	ghost_label.text = hud_sys.sign_text(nodes[id])
	ghost_lack.visible = false
	_place_ghost_panel(mouse)
	return true


func _place_ghost_panel(mouse: Vector2) -> void:
	# Klein beginnen, sonst bleibt die Tafel so gross wie ihr laengster Text
	ghost_panel.reset_size()
	var panel_size := ghost_panel.size
	if panel_size.x <= 0.0:
		panel_size = Vector2(220, 64)
	var position := mouse + Vector2(24, 18)
	position.x = clampf(position.x, 8.0, get_viewport().get_visible_rect().size.x - panel_size.x - 8.0)
	position.y = clampf(position.y, 8.0, get_viewport().get_visible_rect().size.y - panel_size.y - 8.0)
	ghost_panel.position = position


## Gruppe 0 fuellt sich von selbst: alle eigenen Militaereinheiten ohne Gruppe 1 bis 9
const FREE_GROUP := 10


func free_military() -> Array:
	var taken := {}
	for group in control_groups:
		if int(group) != FREE_GROUP:
			for id in control_groups[group]:
				taken[int(id)] = true
	return entities.keys().filter(func(id): return int(entities[id].get("owner", -1)) == local_id and not taken.has(int(id)) and _is_military(entities[id]))


func _release_from_groups(ids: Array) -> void:
	"""Strg+0: Einheiten aus ihren Gruppen nehmen, Militaer steht danach wieder in Gruppe 0."""
	for group in control_groups.keys():
		control_groups[group] = control_groups[group].filter(func(id): return int(id) not in ids)
		if control_groups[group].is_empty():
			control_groups.erase(group)


func _recall_group(group: int) -> void:
	var members: Array = free_military() if group == FREE_GROUP else control_groups.get(group, [])
	if members.is_empty() and (group == FREE_GROUP or not control_groups.has(group)):
		return
	selected.clear()
	for raw_id in members:
		var id := int(raw_id)
		if entities.has(id):
			selected.append(id)
	hud_sys._rebuild_commands(true)
	hud_sys._update_selection_rings()
	var now := Time.get_ticks_msec()
	if group == last_group and now - last_group_time < 400:
		_focus_selection()
	last_group = group
	last_group_time = now


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_gruppen.gd)
func _update_group_bar() -> void:
	hud_sys._update_group_bar()

func _unhandled_input(event: InputEvent) -> void:
	if not setup_done:
		return
	if OS.get_cmdline_user_args().has("--click-test") and event is InputEventMouseButton:
		print("UNHANDLED MOUSE ", event.position, " pressed=", event.pressed)
	# Kontrollgruppen: Strg+1..9 belegen, 1..9 abrufen; 0 sind alle ohne Gruppe, Strg+0 nimmt aus der Gruppe
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		var key: int = key_event.keycode
		if (key >= KEY_1 and key <= KEY_9) or key == KEY_0:
			var group: int = 10 if key == KEY_0 else key - KEY_0
			if key_event.ctrl_pressed or key_event.alt_pressed or key_event.meta_pressed:
				if group == FREE_GROUP:
					_release_from_groups(selected)
					_show_message(Loc.t("Aus den Gruppen genommen: %d") % selected.size())
				else:
					control_groups[group] = selected.duplicate()
					_show_message(Loc.t("Gruppe %d belegt (%d Einheiten)") % [group, selected.size()])
				group_sig = ""
				hud_sys._update_group_bar()
			else:
				_recall_group(group)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and event.keycode == KEY_P and not event.echo:
		if not selected.is_empty() and build_mode.is_empty():
			patrol_mode = true
			_show_message(Loc.t("Patrouille: Klicke den zweiten Punkt der Strecke"))
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and _hotkey(event.keycode, event.ctrl_pressed):
		get_viewport().set_input_as_handled()
		return
	# Mittlere Maustaste ziehen verschiebt die Karte
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0:
		var drag: Vector3 = Vector3(-event.relative.x, 0.0, -event.relative.y) * camera.position.y * 0.0017
		camera_rig.position += drag.rotated(Vector3.UP, camera_rig.rotation.y)
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if air_rally_mode != "":
			air_rally_mode = ""
			get_viewport().set_input_as_handled()
			return
		if not build_mode.is_empty() or build_menu or tech_menu:
			build_mode = ""
			build_menu = false
			tech_menu = false
			hud_sys._rebuild_commands(true)
			get_viewport().set_input_as_handled()
			return
		if attack_mode:
			attack_mode = false
		elif not selected.is_empty():
			selected.clear()
			hud_sys._rebuild_commands(true)
		else:
			_toggle_pause_menu()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and air_rally_mode != "":
			flight_sys._place_air_rally(event.position)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_LEFT and build_mode == "wall":
			if event.pressed:
				wall_start = _ground_point(event.position)
			elif wall_start != Vector3.INF:
				_finish_wall(_ground_point(event.position))
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging = true
				drag_start = event.position
				drag_current = event.position
			elif dragging:
				dragging = false
				selection_box.clear_drag()
				var distance := drag_start.distance_to(event.position)
				if distance < 8.0:
					if attack_mode:
						attack_mode = false
						_attack_command(event.position)
					elif not build_mode.is_empty():
						_try_place_building(_ground_point(event.position))
					else:
						_click_select(event.position, event.shift_pressed)
				else:
					var rect := Rect2(drag_start, Vector2.ZERO).expand(event.position)
					_box_select(rect, event.shift_pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if not build_mode.is_empty() or build_menu or tech_menu:
				build_mode = ""
				build_menu = false
				tech_menu = false
				hud_sys._rebuild_commands(true)
			else:
				_context_order(event.position, event.shift_pressed, Input.is_key_pressed(KEY_A))
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if camera_base_position.y > 24.0:
				var toward := _ground_point(event.position) - camera_rig.position
				camera_rig.position += Vector3(toward.x, 0.0, toward.z) * 0.12
			camera_base_position.y = maxf(24.0, camera_base_position.y - 3.0)
			camera_base_position.z = maxf(19.0, camera_base_position.z - 2.6)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			camera_base_position.y = minf(96.0, camera_base_position.y + 4.0)
			camera_base_position.z = minf(88.0, camera_base_position.z + 3.5)
	elif event is InputEventMouseMotion and dragging:
		drag_current = event.position


func _seen_at(id: int) -> Vector3:
	"""Wo die Figur im Bild zu sehen ist (Flugzeuge und Hubschrauber schweben ueber ihrer Position)."""
	var entry: Dictionary = entity_visuals.get(id, {})
	var figure = entry.get("visual")
	if figure != null and figure.get("model_root") != null:
		return (figure.get("model_root") as Node3D).global_position
	return (entry["root"] as Node3D).position


func _pick_entity(screen_pos: Vector2, own_only: bool, buildings_only: bool = false) -> int:
	"""Einheiten haben Vorrang; Gebaeude sind ueber Grundflaeche und Hoehe klickbar."""
	var best_unit := -1
	var best_unit_distance := 1.0
	var best_building := -1
	var best_building_score := 1.0
	for raw_id in entity_visuals.keys():
		var id := int(raw_id)
		var entity: Dictionary = entities.get(id, {})
		var root: Node3D = entity_visuals[id]["root"]
		if entity.is_empty() or not root.visible or (own_only and not _can_select(entity)) or (buildings_only and String(entity.get("kind", "")) != "building"):
			continue
		# Hinter der Kamera liefert die Umrechnung unsinnige Bildpunkte: solche Einheiten fingen Klicks von weit weg ab
		if camera.is_position_behind(root.position + camera.global_transform.basis.z * 2.0):
			continue
		var base := camera.unproject_position(root.position)
		# Fangbereiche in Metern statt festen Bildpunkten, sonst sind sie bei weiter Ansicht viel zu gross
		var metre := base.distance_to(camera.unproject_position(root.position + camera.global_transform.basis.x))
		var lift = entity_visuals[id]["root"].get("altitude")
		var middle := camera.unproject_position(root.position + Vector3.UP * (2.0 + (float(lift) if lift != null else 0.0)))
		if String(entity.get("role", "")) == "naval":
			# Vom Heck bis zum Bug, so breit wie der Rumpf auf dem Bildschirm
			var length := naval_sys._ship_length(String(entity.get("type", "")))
			var along := Vector3(sin(root.rotation.y), 0.0, cos(root.rotation.y)) * length * 0.5
			var stern := camera.unproject_position(root.position - along + Vector3.UP * 1.5)
			var bow := camera.unproject_position(root.position + along + Vector3.UP * 1.5)
			var beam := camera.unproject_position(root.position + camera.global_transform.basis.x * length * 0.14)
			var width := maxf(14.0, base.distance_to(beam))
			var hull := Geometry2D.get_closest_point_to_segment(screen_pos, stern, bow).distance_to(screen_pos) / width
			if hull < best_unit_distance:
				best_unit_distance = hull
				best_unit = id
		elif String(entity.get("role", "")) == "air":
			# Dort klickbar, wo man die Maschine sieht (oben), zusaetzlich am Schatten
			var body := camera.unproject_position(_seen_at(id))
			var over := body.distance_to(screen_pos) / clampf(metre * 3.5, 20.0, 60.0) * (1.5 if _is_plane(entity) else 0.8)
			# Der Schatten eines Flugzeugs darf keine Klicks auf den Boden abfangen
			var shadow := 1e9 if _is_plane(entity) else base.distance_to(screen_pos) / clampf(metre * 1.5, 12.0, 28.0)
			var score := minf(over, shadow)
			if score < best_unit_distance:
				best_unit_distance = score
				best_unit = id
		elif String(entity.get("kind", "")) == "unit":
			var distance := Geometry2D.get_closest_point_to_segment(screen_pos, base, middle).distance_to(screen_pos)
			# So breit wie die Figur bzw. das Fahrzeug, mit etwas Spielraum
			var score := distance / maxf(12.0, metre * maxf(0.9, move_sys._body_radius(entity) + 0.4))
			if score < best_unit_distance:
				best_unit_distance = score
				best_unit = id
		else:
			var radius := _footprint_radius(entity)
			var side: Vector3 = camera.global_transform.basis.x * radius
			var reach := maxf(14.0, base.distance_to(camera.unproject_position(root.position + side)))
			var top := camera.unproject_position(root.position + Vector3.UP * radius)
			var score := Geometry2D.get_closest_point_to_segment(screen_pos, base, top).distance_to(screen_pos) / reach
			if score < best_building_score:
				best_building_score = score
				best_building = id
	return best_unit if best_unit >= 0 else best_building


func _click_select(screen_pos: Vector2, additive: bool) -> void:
	build_menu = false
	tech_menu = false
	var best_id := _pick_entity(screen_pos, true)
	selected_node = _node_at(screen_pos) if best_id < 0 else -1
	if nodes.has(selected_node):
		var picked: Dictionary = nodes[selected_node]
		if picked.get("animal", "") == "elephant" and not picked.has("dead"):
			AudioManager.play_3d("elephant_select", picked["pos"], 0.0)
		else:
			AudioManager.play_ui("select_" + String(picked["kind"]), -4.0)
	if not additive:
		selected.clear()
	# Doppelklick waehlt alle Einheiten desselben Typs auf dem Bildschirm
	var now := Time.get_ticks_msec() / 1000.0
	if best_id >= 0 and best_id == last_click_id and now - last_click_time < 0.35:
		var chosen: Dictionary = entities.get(best_id, {})
		var type_id := String(chosen.get("type", ""))
		var owner := int(chosen.get("owner", -1))
		var screen_rect := get_viewport().get_visible_rect()
		for raw_id in entities.keys():
			var id := int(raw_id)
			var entity: Dictionary = entities[id]
			if String(entity.get("type", "")) != type_id or int(entity.get("owner", -1)) != owner:
				continue
			if not _can_select(entity):
				continue
			if camera.is_position_behind(entity["pos"]):
				continue
			var sp := camera.unproject_position(entity["pos"] + Vector3.UP)
			if not screen_rect.has_point(sp):
				continue
			if not selected.has(id):
				selected.append(id)
	last_click_id = best_id
	last_click_time = now
	if best_id >= 0 and not selected.has(best_id):
		selected.append(best_id)
	if best_id >= 0:
		var chosen2: Dictionary = entities.get(best_id, {})
		if String(chosen2.get("kind", "")) == "unit":
			if int(chosen2.get("owner", -1)) == local_id:
				_play_order_sound([best_id], "select")
			else:
				AudioManager.play_3d("select", chosen2["pos"], -6.0)
	hud_sys._rebuild_commands(true)


func _box_select(rect: Rect2, additive: bool) -> void:
	if not additive:
		selected.clear()
	var before := selected.duplicate()
	for raw_id in entity_visuals.keys():
		var id := int(raw_id)
		var entity: Dictionary = entities.get(id, {})
		if entity.is_empty() or not _can_select(entity):
			continue
		var visual: Dictionary = entity_visuals[id]
		var root: Node3D = visual["root"]
		if not root.visible or camera.is_position_behind(root.position):
			continue
		var sp := camera.unproject_position(_seen_at(int(id)) if String(entities.get(id, {}).get("role", "")) == "air" else root.position + Vector3.UP)
		if rect.has_point(sp) and not selected.has(id):
			selected.append(id)
	var units := selected.filter(func(id): return String(entities.get(id, {}).get("kind", "")) == "unit")
	if not units.is_empty():
		var grounded := units.filter(func(id): return not _is_plane(entities[id]))
		selected.assign(grounded if not grounded.is_empty() else units)
	# Liegen Buerger und Militaer im Rahmen, zaehlt nur das Militaer; mit Umschalt bleibt bereits Gewaehltes erhalten
	var fresh := selected.filter(func(id): return not before.has(id))
	if fresh.any(func(id): return _is_military(entities.get(id, {}))):
		selected.assign(selected.filter(func(id): return before.has(id) or _is_military(entities.get(id, {}))))
	hud_sys._rebuild_commands(true)


func _is_military(entity: Dictionary) -> bool:
	"""Alles ausser Buergern, Fischerbooten und Gebaeuden."""
	return String(entity.get("kind", "")) == "unit" and String(entity.get("role", "")) != "citizen" and not naval_sys._is_fishing_boat(entity) and String(entity.get("type", "")) not in ["geologist", "survey_ship", "oil_tanker", "transport_drone"]


func _can_select(entity: Dictionary) -> bool:
	return int(entity.get("owner", -1)) == local_id


func _context_order(screen_pos: Vector2, queue_waypoint: bool = false, attack_move: bool = false) -> void:
	if selected.is_empty():
		return
	if air_rally_mode != "":
		flight_sys._place_air_rally(screen_pos)
		return
	if patrol_mode:
		patrol_mode = false
		_order_patrol(selected.duplicate(), _ground_point(screen_pos))
		return
	# Nur ein Flughafen gewaehlt: Ziele werden bewusst ueber die Ziel-Knoepfe gesetzt
	if selected.size() == 1 and entities.get(selected[0], {}).get("type") == "airport":
		_show_message(Loc.t("Ziel über „Ziel Jäger / Bomber / Atombomber“ setzen"))
		return
	# Nur Gebaeude gewaehlt: Rechtsklick setzt den Sammelpunkt
	if selected.all(func(id): return String(entities.get(id, {}).get("kind", "")) == "building"):
		var point := _ground_point(screen_pos)
		var resource_id := _node_at(screen_pos, true)
		var harbors: bool = selected.all(func(id): return String(entities[id].get("type", "")) in HARBORS)
		# Das Vorkommen ist nur der Auftrag fuer neue Arbeiter. Die Fahne bleibt genau dort, wohin geklickt wurde
		var with_citizens: bool = selected.any(func(id): return String(entities[id].get("type", "")) in ["settlement", "town_center", "capitol"])
		if resource_id >= 0:
			var kind := String(nodes[resource_id].get("kind", ""))
			if kind == "sign" or (kind != "fish" if harbors else not with_citizens):
				resource_id = -1
		for raw_id in selected:
			if Net.is_host:
				economy_sys._set_rally(local_id, int(raw_id), point, resource_id)
			else:
				_request_rally.rpc_id(1, int(raw_id), point, resource_id)
		_show_message(Loc.t("Sammelpunkt gesetzt"))
		return
	# Auf ein eigenes Transportschiff klicken: einsteigen
	var ship_under := _entity_at(screen_pos)
	var escort_target: Dictionary = entities.get(ship_under, {})
	# Begleitschutz nur beim Klick auf den Rumpf selbst, nicht schon auf das Wasser daneben
	if not attack_move and escort_target.get("owner") == local_id and escort_target.get("role") == "naval" and _on_hull(ship_under, screen_pos):
		var guards := selected.filter(func(i): return i != ship_under and entities.get(i, {}).get("role") == "naval" and entities[i].attack > 0)
		if not guards.is_empty():
			if Net.is_host:
				naval_sys._guard_fleet(local_id, guards, ship_under)
			else:
				_request_guard.rpc_id(1, guards, ship_under)
			_order_marker(escort_target.pos, Color.SKY_BLUE)
			return
	if not attack_move and escort_target.get("owner") == local_id and _escortable(escort_target):
		var fighters := selected.filter(func(i): return _fighter(entities.get(i, {})))
		if not fighters.is_empty():
			if Net.is_host:
				_escort(local_id, fighters, ship_under)
			else:
				_request_escort.rpc_id(1, fighters, ship_under)
			_order_marker(escort_target["pos"], Color(0.3, 0.8, 1.0))
			return
	if ship_under >= 0 and not attack_move and TRANSPORTS.has(String(entities.get(ship_under, {}).get("type", ""))) and int(entities[ship_under]["owner"]) == local_id:
		var passengers: Array = selected.filter(func(i): return naval_sys._can_board(entities.get(i, {})))
		if not passengers.is_empty():
			_order_board(passengers, ship_under)
			return
	# Beladene Transporter mit Klick aufs Land: hinfahren und ausladen
	if not attack_move and selected.all(func(i): return TRANSPORTS.has(String(entities.get(i, {}).get("type", ""))) and not naval_sys._is_air_transport(entities.get(i, {}))):
		var ground := _ground_point(screen_pos)
		if ground.y > SEA_LEVEL + 0.3 and selected.any(func(i): return int(entities[i].get("cargo_count", entities[i].get("cargo", []).size())) > 0):
			_order_unload(ground)
			_order_marker(ground, Color(0.3, 0.8, 1.0))
			return
	# Angriffsbefehl geht immer vor (Feind anklicken)
	var target_entity := _entity_at(screen_pos)
	if target_entity >= 0 and not attack_move:
		var entity: Dictionary = entities.get(target_entity, {})
		var reaches := selected.any(func(i): return combat_sys._can_attack_target(entities.get(i, {}), entity))
		if int(entity.get("owner", -1)) != local_id and reaches:
			_order_attack(selected.duplicate(), target_entity)
			return
		if int(entity.get("owner", -1)) != local_id:
			# Kann niemand angreifen (Verbuendeter, Fischerboot gewaehlt): einfach dorthin fahren oder gehen
			target_entity = -1
	var site := _site_at(screen_pos) if not attack_move and not _selected_citizens().is_empty() else -1
	if site >= 0:
		# Baustelle geht vor: davor stehende Bauarbeiter oder Baeume fangen den Klick nicht mehr ab
		target_entity = site
	if target_entity >= 0 and not attack_move:
		var own: Dictionary = entities.get(target_entity, {})
		var helpers := _selected_citizens()
		if String(own.get("kind", "")) == "building" and _needs_work(own) and not helpers.is_empty():
			_play_order_sound(helpers, "build")
			_order_marker(own["pos"], Color(1.0, 0.9, 0.25), _footprint_radius(own))
			if Net.is_host:
				_apply_build_order(local_id, helpers, target_entity)
			else:
				_request_assist.rpc_id(1, helpers, target_entity)
			return
	if site < 0 and not attack_move and not _selected_citizens().is_empty():
		# Ebenso beim Zuweisen: Wer vor dem Betrieb steht, faengt den Klick nicht ab
		var standing := String(entities.get(target_entity, {}).get("kind", "")) == "unit"
		var shop := _workplace_at(screen_pos, not standing)
		if shop >= 0:
			target_entity = shop
	if target_entity >= 0 and not attack_move and not _selected_citizens().is_empty():
		var farm: Dictionary = entities.get(target_entity, {})
		if nodes.has(int(farm.get("farm_node", 0))):
			_order_gather(_selected_citizens(), int(farm["farm_node"]))
			return
	if target_entity >= 0 and _is_airbase(entities.get(target_entity, {})) and selected.any(func(i): return _is_plane(entities.get(i, {}))):
		if Net.is_host:
			flight_sys._land_planes(local_id, selected.duplicate(), target_entity)
		else:
			_request_land.rpc_id(1, selected.duplicate(), target_entity)
		_show_message(Loc.t("Landeanflug"))
		return
	if target_entity >= 0 and drone_sys.is_base(entities.get(target_entity, {})) and selected.any(func(i): return drone_sys.is_drone(entities.get(i, {}))):
		if Net.is_host:
			flight_sys._land_planes(local_id, selected.duplicate(), target_entity)
		else:
			_request_land.rpc_id(1, selected.duplicate(), target_entity)
		_show_message(Loc.t("Landeanflug"))
		return
	var node_id := _node_at(screen_pos, true)
	if node_id >= 0 and not attack_move and String(nodes[node_id].get("kind", "")) != "sign":
		# Nur wer hier wirklich sammeln kann, bekommt den Sammelbefehl; alle anderen gehen einfach hin
		var fish: bool = String(nodes[node_id].get("kind", "")) == "fish"
		var workers := selected.filter(func(i): return naval_sys._is_fishing_boat(entities.get(i, {})) if fish else String(entities.get(i, {}).get("role", "")) == "citizen")
		if not workers.is_empty():
			var others := selected.filter(func(i): return not workers.has(i))
			if not others.is_empty():
				_order_move(others, _ground_point(screen_pos), queue_waypoint)
			_order_gather(workers, node_id)
			return
	if attack_move:
		_order_attack_move(selected.duplicate(), _ground_point(screen_pos))
	else:
		_order_move(selected.duplicate(), _ground_point(screen_pos), queue_waypoint)


func _entity_at(screen_pos: Vector2) -> int:
	return _pick_entity(screen_pos, false)


func _on_hull(id: int, screen_pos: Vector2) -> bool:
	"""Trifft der Klick das Schiff selbst (und nicht nur das Wasser in der Naehe)?"""
	var ship: Dictionary = entities.get(id, {})
	if ship.is_empty() or not entity_visuals.has(id):
		return false
	var root: Node3D = entity_visuals[id]["root"]
	var offset := _ground_point(screen_pos) - root.position
	var along := Vector3(sin(root.rotation.y), 0.0, cos(root.rotation.y))
	var length := naval_sys._ship_length(String(ship.get("type", "")))
	return absf(offset.dot(along)) < length * 0.5 + 1.0 and absf(offset.dot(Vector3(along.z, 0.0, -along.x))) < length * 0.2 + 1.5


func _workplace_at(screen_pos: Vector2, exact: bool = false) -> int:
	"""Eigenes Gebaeude mit Arbeitsplaetzen unter dem Mauszeiger, auch wenn Leute davorstehen.
	exact: nur die Grundflaeche zaehlt, nicht Dach und Waende."""
	var point := _ground_point(screen_pos)
	for raw_id in entities:
		var building: Dictionary = entities[raw_id]
		if int(building.get("owner", -1)) != local_id or not nodes.has(int(building.get("farm_node", 0))):
			continue
		var half := _extent(String(building["type"]), float(building.get("yaw", 0.0)))
		if absf(point.x - building["pos"].x) <= half.x + 0.6 and absf(point.z - building["pos"].z) <= half.y + 0.6:
			return int(raw_id)
	var above := -1 if exact else _pick_entity(screen_pos, true, true)
	return above if nodes.has(int(entities.get(above, {}).get("farm_node", 0))) else -1


func _site_at(screen_pos: Vector2) -> int:
	"""Eigene Baustelle (oder beschaedigtes Gebaeude) unter dem Mauszeiger, auch wenn jemand davorsteht."""
	var point := _ground_point(screen_pos)
	for raw_id in entities:
		var building: Dictionary = entities[raw_id]
		if String(building.get("kind", "")) != "building" or int(building.get("owner", -1)) != local_id or not _needs_work(building):
			continue
		var half := _extent(String(building["type"]), float(building.get("yaw", 0.0)))
		if absf(point.x - building["pos"].x) <= half.x + 0.4 and absf(point.z - building["pos"].z) <= half.y + 0.4:
			return int(raw_id)
	return -1


func _node_at(screen_pos: Vector2, exact: bool = false, signs_only: bool = false, among: Array = []) -> int:
	"""Vorkommen unter dem Mauszeiger. exact: fuer Befehle muss es wirklich getroffen sein, daneben ist freie Flaeche. among: nur diese pruefen."""
	var result := -1
	var best := 1.0
	for raw_id in among if not among.is_empty() else sign_ids.keys() if signs_only else node_visuals.keys():
		var id := int(raw_id)
		if not node_visuals.has(id):
			sign_ids.erase(id)
			continue
		var kind := String(nodes.get(id, {}).get("kind", ""))
		var root: Node3D = node_visuals[id]["root"]
		if not root.visible or camera.is_position_behind(root.position + camera.global_transform.basis.z * 2.0):
			continue
		var height := 3.5 if kind == "wood" else (2.4 if kind == "sign" else 1.4)
		var base := camera.unproject_position(root.position)
		var top := camera.unproject_position(root.position + Vector3.UP * height)
		var closest := Geometry2D.get_closest_point_to_segment(screen_pos, base, top)
		var reach := maxf(28.0, base.distance_to(top) * 0.35)
		if exact:
			# So breit wie das Vorkommen auf dem Bildschirm, in Metern gerechnet
			var wide := 2.4 if kind == "fish" else (0.9 if kind == "wood" else 1.4)
			reach = maxf(12.0, base.distance_to(camera.unproject_position(root.position + camera.global_transform.basis.x * wide)))
		var score := closest.distance_to(screen_pos) / reach
		if kind == "sign":
			# Schilder sind schmal und stehen oft zwischen Baeumen
			score *= 0.5
		if score < best:
			best = score
			result = id
	return result


func _gather_voice(node_id: int) -> String:
	var node: Dictionary = nodes.get(node_id, {})
	if node.has("animal"):
		return "hunt"
	var shop := String(node.get("workshop", ""))
	if shop in ["pit", "mine"]:
		# Nach dem, was dort gefoerdert wird; ohne Fund ein allgemeiner Bergmannsspruch
		var ore: String = workshop_sys.good_of(entities.get(int(node["farm"]), {"type": shop}))
		return ore if ore != "" else "dig"
	if shop != "":
		return workshop_sys.CAMPS.get(shop, shop)
	return String(node.get("kind", "wood")) if not node.has("farm") else "food"


func _play_order_sound(ids: Array, action: String = "move") -> void:
	for raw_id in ids:
		var entity: Dictionary = entities.get(int(raw_id), {})
		if String(entity.get("kind", "")) != "unit" or int(entity.get("owner", -1)) != local_id:
			continue
		var civil := String(entity.get("role", "")) in ["citizen", "support"]
		AudioManager.play_unit_voice(civil, action, ModelVisualScript.is_woman(String(entity.get("type", "")), int(raw_id)))
		return


func _order_marker(position: Vector3, color: Color, radius: float = 0.9) -> void:
	"""Kurz aufblinkender Ring am Ziel eines Befehls."""
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius
	torus.outer_radius = radius + 0.18
	ring.mesh = torus
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.no_depth_test = true
	ring.material_override = material
	ring.position = position + Vector3.UP * 0.2
	add_child(ring)
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector3.ONE * 0.45, 0.22)
	tween.tween_property(ring, "scale", Vector3.ONE, 0.22)
	tween.tween_property(ring, "scale", Vector3.ONE * 0.45, 0.22)
	tween.tween_callback(ring.queue_free)


func _order_move(ids: Array, target: Vector3, queue_waypoint: bool = false) -> void:
	_play_order_sound(ids)
	_order_marker(target, Color(0.35, 1.0, 0.4))
	if Net.is_host:
		_apply_move(local_id, ids, target, queue_waypoint)
	else:
		_order_move_rpc.rpc_id(1, ids, target, queue_waypoint)


func _order_attack_move(ids: Array, target: Vector3) -> void:
	_play_order_sound(ids, "attack")
	_order_marker(target, Color(1.0, 0.3, 0.2))
	if Net.is_host:
		_apply_attack_move(local_id, ids, target)
	else:
		_order_attack_move_rpc.rpc_id(1, ids, target)


func _order_patrol(ids: Array, destination: Vector3) -> void:
	_play_order_sound(ids)
	if Net.is_host:
		_apply_patrol(local_id, ids, destination)
	else:
		_order_patrol_rpc.rpc_id(1, ids, destination)


func _order_gather(ids: Array, node_id: int) -> void:
	_play_order_sound(ids, _gather_voice(node_id))
	if nodes.has(node_id):
		_order_marker(nodes[node_id]["pos"], Color(1.0, 0.9, 0.25))
	if Net.is_host:
		_apply_gather(local_id, ids, node_id)
	else:
		_order_gather_rpc.rpc_id(1, ids, node_id)


func _order_attack(ids: Array, target_id: int) -> void:
	_play_order_sound(ids, "attack")
	if entities.has(target_id):
		_order_marker(entities[target_id]["pos"], Color(1.0, 0.2, 0.15), 1.1)
	if Net.is_host:
		_apply_attack(local_id, ids, target_id)
	else:
		_order_attack_rpc.rpc_id(1, ids, target_id)


@rpc("any_peer", "call_remote", "reliable")
func _order_move_rpc(ids: Array, target: Vector3, queue_waypoint: bool) -> void:
	if not Net.is_host:
		return
	_apply_move(Net.pid_of(multiplayer.get_remote_sender_id()), ids, target, queue_waypoint)


@rpc("any_peer", "call_remote", "reliable")
func _order_attack_move_rpc(ids: Array, target: Vector3) -> void:
	if not Net.is_host:
		return
	_apply_attack_move(Net.pid_of(multiplayer.get_remote_sender_id()), ids, target)


@rpc("any_peer", "call_remote", "reliable")
func _order_patrol_rpc(ids: Array, destination: Vector3) -> void:
	if not Net.is_host:
		return
	_apply_patrol(Net.pid_of(multiplayer.get_remote_sender_id()), ids, destination)


@rpc("any_peer", "call_remote", "reliable")
func _order_gather_rpc(ids: Array, node_id: int) -> void:
	if not Net.is_host:
		return
	_apply_gather(Net.pid_of(multiplayer.get_remote_sender_id()), ids, node_id)


@rpc("any_peer", "call_remote", "reliable")
func _order_attack_rpc(ids: Array, target_id: int) -> void:
	if not Net.is_host:
		return
	_apply_attack(Net.pid_of(multiplayer.get_remote_sender_id()), ids, target_id)


func _fighter(entity: Dictionary) -> bool:
	return _is_plane(entity) and _air_class(String(entity["type"])) == "fighter"


func _escortable(entity: Dictionary) -> bool:
	return naval_sys._is_air_transport(entity) or (_is_plane(entity) and not _fighter(entity))


func _clear_wing(entity: Dictionary) -> void:
	entity.erase("wing_leader")
	entity.erase("wing_slot")
	entity.erase("escort")


func _form_wing(ids: Array) -> void:
	var planes := ids.filter(func(i): return _is_plane(entities[i]))
	for index in range(1, planes.size()):
		var plane: Dictionary = entities[planes[index]]
		plane["wing_leader"] = planes[0]
		plane["wing_slot"] = index


@rpc("any_peer", "call_remote", "reliable")
func _request_escort(ids: Array, target: int) -> void:
	if Net.is_host:
		_escort(Net.pid_of(multiplayer.get_remote_sender_id()), ids, target)


func _escort(owner: int, ids: Array, target: int) -> void:
	var leader: Dictionary = entities.get(target, {})
	if leader.get("owner") != owner or not _escortable(leader):
		return
	var slot := 0
	for id in ids:
		var plane: Dictionary = entities.get(id, {})
		if plane.get("owner") != owner or not _fighter(plane) or not flight_sys._plane_order(plane):
			continue
		slot += 1
		plane["wing_leader"] = target
		plane["wing_slot"] = slot
		plane["escort"] = true
		plane["state"] = "idle"
		plane["target_id"] = 0


func _wing_goal(plane: Dictionary, leader: Dictionary) -> Vector3:
	var slot := int(plane["wing_slot"])
	var row := ceilf(slot / 2.0)
	var offset := Vector3(9.0 if slot % 2 else -9.0, 0.0, -7.0) * row
	return leader["pos"] + offset.rotated(Vector3.UP, float(leader.get("heading", 0.0)))


func _apply_move(owner: int, ids: Array, target: Vector3, queue_waypoint: bool = false) -> void:
	var units: Array = []
	for raw_id in workshop_sys.release(owner, ids):
		var id := int(raw_id)
		if not entities.has(id):
			continue
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) == owner and not flight_sys._plane_order(entity):
			continue
		if int(entity.get("owner", -1)) != owner or entity.get("kind") != "unit":
			continue
		units.append(id)
	if units.is_empty():
		return
	_form_wing(units)
	var slots := move_sys._march_slots(target, units, queue_waypoint)
	for index in range(units.size()):
		var id := int(units[index])
		var entity: Dictionary = entities[id]
		entity.erase("hold")
		if queue_waypoint and String(entity.get("state", "")) == "move":
			# Wegpunkt an die bestehende Bewegung anhaengen
			var waypoints: Array = entity.get("waypoints", [])
			waypoints.append(slots[index])
			entity["waypoints"] = waypoints
			continue
		entity.erase("halt")
		entity["state"] = "move"
		entity["target"] = slots[index]
		entity["target_id"] = 0
		entity["gather_node"] = 0
		entity.erase("resume_move")
		entity["waypoints"] = []
		move_sys._start_path(entity, slots[index])


func _apply_attack_move(owner: int, ids: Array, target: Vector3) -> void:
	var units: Array = []
	for raw_id in workshop_sys.release(owner, ids):
		var id := int(raw_id)
		if not entities.has(id):
			continue
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) == owner and not flight_sys._plane_order(entity):
			continue
		if int(entity.get("owner", -1)) != owner or entity.get("kind") != "unit":
			continue
		units.append(id)
	if units.is_empty():
		return
	_form_wing(units)
	var slots := move_sys._march_slots(target, units)
	for index in range(units.size()):
		var id := int(units[index])
		var entity: Dictionary = entities[id]
		entity.erase("hold")
		entity["state"] = "attack_move"
		entity["target"] = slots[index]
		entity["target_id"] = 0
		entity["gather_node"] = 0
		entity["waypoints"] = []
		move_sys._start_path(entity, slots[index])


func _apply_patrol(owner: int, ids: Array, destination: Vector3) -> void:
	"""Patrouille: Einheiten pendeln zwischen Startpunkt und Ziel und greifen
	Feindliches auf dem Weg an."""
	var units: Array = []
	for raw_id in workshop_sys.release(owner, ids):
		var id := int(raw_id)
		if not entities.has(id):
			continue
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) != owner or entity.get("kind") != "unit":
			continue
		if flight_sys._plane_order(entity):
			units.append(id)
	if units.is_empty():
		return
	_form_wing(units)
	var slots := move_sys._march_slots(destination, units)
	for index in range(units.size()):
		var id := int(units[index])
		var entity: Dictionary = entities[id]
		entity["state"] = "patrol"
		entity["patrol_a"] = entity["pos"]
		entity["patrol_b"] = slots[index]
		entity["patrol_dir"] = 1
		entity["target"] = slots[index]
		entity["target_id"] = 0
		entity["gather_node"] = 0
		entity["waypoints"] = []
		move_sys._start_path(entity, slots[index])


func _apply_gather(owner: int, ids: Array, node_id: int) -> void:
	if not nodes.has(node_id) or String(nodes[node_id].get("kind", "")) == "sign":
		return
	var node_position: Vector3 = nodes[node_id]["pos"]
	var units: Array = []
	ids = workshop_sys.hire(owner, ids, node_id) if nodes[node_id].has("farm") else workshop_sys.release(owner, ids)
	for raw_id in ids:
		var id := int(raw_id)
		if not entities.has(id):
			continue
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) != owner or entity.get("kind") != "unit":
			continue
		if String(nodes[node_id].get("kind", "")) == "fish":
			if naval_sys._is_fishing_boat(entity):
				naval_sys._start_fishing(entity, node_id)
			continue
		if String(entity.get("role", "")) != "citizen":
			continue
		units.append(id)
	# Sammelstellen rund um den Knoten verteilen
	for index in range(units.size()):
		var id := int(units[index])
		var entity: Dictionary = entities[id]
		var angle := TAU * float(index) / float(maxi(1, units.size()))
		var offset := Vector3(cos(angle), 0.0, sin(angle)) * ((5.0 if nodes[node_id].has("animal") else 2.2) + 0.6 * float(index / 6))
		var spot := node_position + offset
		spot.y = _terrain_height(spot.x, spot.z)
		entity["state"] = "to_node"
		entity["gather_node"] = node_id
		workshop_sys.assign(entity, node_id)
		entity["gather_type"] = String(nodes[node_id].get("resource", "wood"))
		entity["target"] = spot
		entity["target_id"] = 0
		move_sys._start_path(entity, spot)


func _apply_attack(owner: int, ids: Array, target_id: int) -> void:
	var target: Dictionary = entities.get(target_id, {})
	if target.is_empty():
		return
	for raw_id in workshop_sys.release(owner, ids):
		var id := int(raw_id)
		if not entities.has(id):
			continue
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) != owner or entity.get("kind") != "unit" or not combat_sys._can_attack_target(entity, target) or not flight_sys._plane_order(entity):
			continue
		entity.erase("hold")
		entity["state"] = "attack"
		entity["target_id"] = target_id
		entity["gather_node"] = 0
		move_sys._start_path(entity, target["pos"])


const GATE_DOOR_END := 1.2  # lokales x: links davon liegt die Durchfahrt


func _barrier_blocks(owner: int, point: Vector3, slipping: bool = false) -> bool:
	"""Steht dort eine Mauer? Durch die eigene Torduerchfahrt darf man gehen."""
	for id in barriers.keys():
		var entity: Dictionary = entities.get(id, {})
		if entity.is_empty():
			barriers.erase(id)
			continue
		var offset: Vector3 = point - entity["pos"]
		if absf(offset.x) > 7.0 or absf(offset.z) > 7.0:
			continue
		# Baustellen sperren noch nicht; Festsitzende duerfen durch die eigene Mauer
		if float(entity.get("build_progress", 1.0)) < 1.0 or (slipping and int(entity["owner"]) == owner):
			continue
		var yaw := float(entity.get("yaw", 0.0))
		var along := offset.x * cos(yaw) - offset.z * sin(yaw)
		var across := offset.x * sin(yaw) + offset.z * cos(yaw)
		var size: Array = GameData.buildings[entity["type"]]["size"]
		if absf(along) > float(size[0]) * 0.5 + 0.15 or absf(across) > float(size[2]) * (0.5 if entity["type"] == "wall" else 0.3) + 0.35:
			continue
		if entity["type"] == "gate" and int(entity["owner"]) == owner and along < GATE_DOOR_END and float(entity.get("build_progress", 1.0)) >= 1.0:
			continue
		return true
	return false


func _block_barrier(entity: Dictionary, solid: bool) -> void:
	"""Mauern im Wegenetz sperren (bei Toren nur den Turm)."""
	if navigation == null:
		return
	var yaw := float(entity.get("yaw", 0.0))
	var axis := Vector3(cos(yaw), 0.0, -sin(yaw))
	var samples: Array = [-1.2, 0.0, 1.2] if entity["type"] == "wall" else [3.0, 4.6]
	for along in samples:
		navigation.set_blocked_rect(entity["pos"] + axis * float(along), Vector2(0.5, 0.5), solid)


func _update_gates(delta: float) -> void:
	for id in barriers.keys():
		var entity: Dictionary = entities.get(id, {})
		if entity.is_empty() or entity["type"] != "gate" or not entity_visuals.has(id):
			continue
		var door: Node3D = entity_visuals[id].get("door")
		if door == null:
			continue
		var yaw := float(entity.get("yaw", 0.0))
		var passage: Vector3 = entity["pos"] + Vector3(cos(yaw), 0.0, -sin(yaw)) * -2.1
		var open := false
		for other in entities.values():
			if other.get("kind") == "unit" and int(other.get("owner", -1)) == int(entity["owner"]) and other["pos"].distance_to(passage) < 6.0:
				open = true
				break
		var goal := -4.5 if open and float(entity.get("build_progress", 1.0)) >= 1.0 else 0.0
		if float(entity_visuals[id].get("door_goal", 0.0)) != goal:
			entity_visuals[id]["door_goal"] = goal
			AudioManager.play_3d("gate_open" if goal < 0.0 else "gate_close", entity["pos"], -2.0)
		door.position.y = move_toward(door.position.y, goal, delta * 4.0)


func _setup_barrier(id: int, entity: Dictionary, visual: Node3D) -> void:
	"""Mauer, Turm und Torblatt im selben Massstab aufbauen."""
	barriers[id] = true
	var gate: bool = entity["type"] == "gate"
	var model: Node3D = visual.get("model_root")
	if model == null:
		return
	if not gate:
		var scale_value := Vector3.ONE * BARRIER_SCALE
		visual.set("base_scale", scale_value)
		model.scale = scale_value
		visual.call("center_horizontally")
		return
	var owner := int(entity.get("owner", -1))
	var door := _shape_gate(visual, _gate_epoch(owner), owner)
	entity_visuals[id]["door"] = door


func _gate_epoch(owner: int) -> int:
	"""Torbauart: Holz, Stein, Backstein (ab Imperium), Stahl (ab Atomzeitalter), Nano."""
	var result := 2
	for candidate in [2, 4, 6, 8, 10, 14]:
		if candidate <= int(players.get(owner, {}).get("epoch", 1)):
			result = candidate
	return result


func _shape_gate(visual: Node3D, epoch: int, owner: int) -> Node3D:
	var civ := _civ_of(owner)
	var leaf := GameData.model_path_for("res://assets/models/bld_gate_leaf_%02d.gltf" % epoch, civ)
	return GateVisualScript.attach(visual, epoch, _player_color(owner), _building_model("gate", owner), leaf)


func _extent(type_id: String, yaw: float) -> Vector2:
	"""Halbe Grundflaeche, bei gedrehten Mauern entsprechend gedreht."""
	var size: Array = GameData.buildings.get(type_id, {}).get("size", [4.0, 3.0, 4.0])
	var half := Vector2(float(size[0]), float(size[2])) * 0.5
	return Vector2(absf(cos(yaw)) * half.x + absf(sin(yaw)) * half.y, absf(sin(yaw)) * half.x + absf(cos(yaw)) * half.y)


func _is_barrier(type_id: String) -> bool:
	return type_id in ["wall", "gate"]


func _placement_problem(type_id: String, point: Vector3, yaw: float = 0.0, owner: int = -1) -> String:
	"""Leerer Text = Bauplatz ist frei."""
	if type_id in SELF_TURNING:
		yaw = _natural_yaw(type_id, point)
	var half := _extent(type_id, yaw)
	if absf(point.x) + half.x > MAP_SIZE * 0.5 or absf(point.z) + half.y > MAP_SIZE * 0.5:
		return Loc.t("Ausserhalb der Karte")
	var low := INF
	var high := -INF
	for dx in [-1.0, 0.0, 1.0]:
		for dz in [-1.0, 0.0, 1.0]:
			var height := _terrain_height(point.x + half.x * dx, point.z + half.y * dz)
			low = minf(low, height)
			high = maxf(high, height)
	if type_id in ["dock", "naval_yard"]:
		# Muss am Ufer stehen: Mitte begehbar, offenes Wasser in der Naehe
		if _terrain_height(point.x, point.z) < SEA_LEVEL - 0.9:
			return Loc.t("Zu weit im Wasser")
		if _terrain_height(point.x, point.z) > SEA_LEVEL + 1.4:
			return Loc.t("Näher ans Wasser")
		var reach := maxf(half.x, half.y) + 6.0
		var wet := false
		for k in range(16):
			var probe := Vector2(point.x, point.z) + Vector2.from_angle(TAU * k / 16.0) * reach
			if _terrain_height(probe.x, probe.y) < SEA_LEVEL - 0.4:
				wet = true
		if not wet:
			return Loc.t("Nur am Ufer baubar")
		var shore := _shore_problem(point, half, owner if owner >= 0 else local_id)
		if shore != "":
			return shore
	elif type_id == "oil_rig":
		if high > SEA_LEVEL - 0.4:
			return Loc.t("Nur im offenen Wasser baubar")
	else:
		if low < SEA_LEVEL + 0.2:
			return Loc.t("Nicht im Wasser baubar")
		if high - low > 2.5 or _too_steep(point.x, point.z):
			return Loc.t("Gelaende zu steil")
		if type_id == "mine" and (map_shape == null or not map_shape.at_foot(point.x, point.z)):
			return Loc.t("Nur am Fuß eines Berges baubar")
	for entity in entities.values():
		if String(entity.get("kind", "")) != "building":
			continue
		var other := _extent(String(entity["type"]), float(entity.get("yaw", 0.0)))
		var pos: Vector3 = entity["pos"]
		# Mauern, Tore und Tuerme duerfen aneinanderstossen
		var fort_gap := _fort_gap(type_id, entity, owner if owner >= 0 else local_id)
		if fort_gap >= 0.0:
			if Vector2(pos.x - point.x, pos.z - point.z).length() < fort_gap:
				return Loc.t("Hier steht schon ein Gebaeude")
			continue
		if absf(pos.x - point.x) < half.x + other.x + 0.4 and absf(pos.z - point.z) < half.y + other.y + 0.4:
			return Loc.t("Hier steht schon ein Gebaeude")
	for node_id in _nodes_near(point.x, point.z, maxf(half.x, half.y) + 1.0):
		var node: Dictionary = nodes[node_id]
		if node.has("farm") or String(node.get("kind", "")) in ["fish", "sign"]:
			continue
		var spot: Vector3 = node["pos"]
		if absf(spot.x - point.x) < half.x + 0.3 and absf(spot.z - point.z) < half.y + 0.3:
			return Loc.t("Rohstoff oder Baum im Weg")
	return ""


func _natural_yaw(type_id: String, point: Vector3) -> float:
	if type_id != "mine":
		return _harbor_yaw(point)
	var uphill := Vector2.ZERO
	if map_shape != null:
		for k in 24:
			var direction := Vector2.from_angle(TAU * k / 24.0)
			for reach in [5.0, 8.0, 12.0, 16.0]:
				uphill += direction * minf(6.0, map_shape.relief(point.x + direction.x * reach, point.z + direction.y * reach))
	return snappedf(atan2(-uphill.x, -uphill.y), PI / 12.0) if uphill.length() > 0.5 else 0.0


func _harbor_yaw(point: Vector3) -> float:
	"""Haefen oeffnen sich immer zum Wasser: Richtung, in der ringsum am meisten offenes Wasser liegt."""
	var pull := Vector2.ZERO
	var best := Vector2(0.0, 1.0)
	var most := -1.0
	for k in 24:
		var direction := Vector2.from_angle(TAU * k / 24.0)
		var wet := 0.0
		for reach in [5.0, 8.0, 11.0, 15.0, 20.0, 26.0]:
			if _terrain_height(point.x + direction.x * reach, point.z + direction.y * reach) < SEA_LEVEL - 0.4:
				wet += 1.0
		pull += direction * wet
		if wet > most:
			most = wet
			best = direction
	# Wasser auf gegenueberliegenden Seiten hebt sich auf: dann zaehlt die nasseste Richtung
	if pull.length() > 3.0:
		best = pull
	return snappedf(atan2(best.x, best.y), PI / 12.0)


func _shore_problem(point: Vector3, half: Vector2, owner: int) -> String:
	"""Ein Hafen braucht Boden unter dem Landende, und die eigenen Buerger muessen dorthin laufen koennen."""
	var land := 0
	for dx in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for dz in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			if _terrain_height(point.x + half.x * dx, point.z + half.y * dz) > SEA_LEVEL - 0.1:
				land += 1
	if land < 7:
		return Loc.t("Nur am Ufer baubar")
	if navigation == null:
		return ""
	var homes := {}
	for entity in entities.values():
		if int(entity.get("owner", -1)) == owner and String(entity.get("role", "")) == "citizen":
			homes[navigation.land_region(entity["pos"])] = true
	return "" if not _shore_spots(point, half, homes).is_empty() else Loc.t("Arbeiter kommen hier nicht hin")


func _shore_spots(point: Vector3, half: Vector2, regions: Dictionary) -> Array:
	"""Stellen rund um einen Hafen, an denen ein Arbeiter stehen und bauen kann (leeres 'regions' = jedes Land)."""
	var result: Array = []
	# Zellen, die der Hafen selbst in der Wegsuche belegt
	var low: Vector2i = navigation.world_to_cell(point - Vector3(half.x, 0.0, half.y))
	var high: Vector2i = navigation.world_to_cell(point + Vector3(half.x, 0.0, half.y))
	for reach in [1.6, 1.9]:
		for k in range(32):
			var around := Vector2.from_angle(TAU * k / 32.0) * (maxf(half.x, half.y) + float(reach))
			var probe := point + Vector3(around.x, 0.0, around.y)
			var cell: Vector2i = navigation.world_to_cell(probe)
			if cell.x >= low.x and cell.x <= high.x and cell.y >= low.y and cell.y <= high.y:
				continue
			if _terrain_height(probe.x, probe.z) > SEA_LEVEL + 0.25 and navigation.is_walkable(probe) \
					and (regions.is_empty() or regions.has(navigation.land_region(probe))):
				probe.y = _terrain_height(probe.x, probe.z)
				result.append(probe)
	return result


func _hotkey(key: int, ctrl: bool) -> bool:
	if key == KEY_R and not build_mode.is_empty() and not build_mode in ["wall", "gate"] + SELF_TURNING:
		build_yaw = wrapf(build_yaw + (-PI * 0.5 if Input.is_key_pressed(KEY_SHIFT) else PI * 0.5), -PI, PI)
		return true
	if key == KEY_B and not _selected_citizens().is_empty():
		_open_build()
	elif key == KEY_X and not selected.is_empty():
		_on_stop()
	elif key == KEY_F and not selected.is_empty():
		attack_mode = true
		_show_message(Loc.t("Angriffsbewegung: Ziel anklicken"))
	elif key == KEY_U and not selected.is_empty():
		_on_upgrade()
	elif key == KEY_G and not selected.is_empty():
		_on_hold()
	elif key == KEY_K and not selected.is_empty():
		_on_explore()
	elif key == KEY_N:
		hud_sys.show_next_find()
	elif key == KEY_F5:
		_save_game()
	elif key == KEY_BACKSPACE:
		_jump_to_alarm()
	elif key == KEY_L:
		_select_idle_aircraft()
	elif key == KEY_H:
		_select_home()
	elif key == KEY_PERIOD or key == KEY_COMMA:
		_on_idle_worker()
		_focus_selection()
	elif key == KEY_SPACE and not selected.is_empty():
		_focus_selection()
	elif key == KEY_F2 or (ctrl and key == KEY_A):
		_select_army()
	elif key == KEY_DELETE and selected.is_empty() and nodes.has(selected_node):
		_order_clear(Input.is_key_pressed(KEY_SHIFT))
	elif key == KEY_DELETE and not selected.is_empty():
		for raw_id in selected.duplicate():
			if Net.is_host:
				_destroy_own(local_id, int(raw_id))
			else:
				_request_destroy.rpc_id(1, int(raw_id))
	elif key == KEY_F10 or key == KEY_PAUSE:
		_toggle_pause_menu()
	elif key == KEY_F9:
		_toggle_diagnose()
	else:
		return false
	return true


func _attack_command(screen_pos: Vector2) -> void:
	var target := _entity_at(screen_pos)
	if target >= 0 and not _is_ally(local_id, int(entities.get(target, {}).get("owner", -1))):
		_order_attack(selected.duplicate(), target)
	else:
		_order_attack_move(selected.duplicate(), _ground_point(screen_pos))


func _focus_selection() -> void:
	var sum := Vector3.ZERO
	var count := 0
	for id in selected:
		if entities.has(id):
			sum += entities[id]["pos"]
			count += 1
	if count > 0:
		camera_rig.position = sum / float(count)


func _select_home() -> void:
	for id in entities.keys():
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) == local_id and String(entity.get("type", "")) in ["settlement", "town_center", "capitol"]:
			selected.assign([id])
			_focus_selection()
			hud_sys._rebuild_commands(true)
			return


func _jump_to_alarm() -> void:
	if last_alarm_pos != Vector3.INF:
		camera_rig.position = Vector3(last_alarm_pos.x, _terrain_height(last_alarm_pos.x, last_alarm_pos.z), last_alarm_pos.z)


func _minimap_order(point: Vector3, queued: bool) -> void:
	"""Rechtsklick auf die Uebersichtskarte: ausgewaehlte Einheiten dorthin schicken."""
	var ids: Array = selected.filter(func(id): return String(entities.get(id, {}).get("kind", "")) == "unit" and int(entities[id].get("owner", -1)) == local_id)
	if ids.is_empty():
		return
	if Input.is_key_pressed(KEY_A) or attack_mode:
		attack_mode = false
		_order_attack_move(ids, point)
	else:
		_order_move(ids, point, queued)


func _on_hold() -> void:
	"""Position halten: nur schiessen, was in Reichweite kommt, nicht verfolgen."""
	var ids: Array = selected.filter(func(id): return String(entities.get(id, {}).get("kind", "")) == "unit")
	if ids.is_empty():
		return
	if Net.is_host:
		_apply_hold(local_id, ids)
	else:
		_request_hold.rpc_id(1, ids)
	_show_message(Loc.t("Position halten"))


func _apply_hold(owner: int, ids: Array) -> void:
	for raw_id in workshop_sys.release(owner, ids):
		var entity: Dictionary = entities.get(int(raw_id), {})
		if int(entity.get("owner", -1)) != owner or String(entity.get("kind", "")) != "unit" or _is_plane(entity):
			continue
		entity["state"] = "idle"
		entity["target_id"] = 0
		entity["gather_node"] = 0
		entity["waypoints"] = []
		entity["path"] = []
		entity.erase("resume_move")
		entity["hold"] = true


@rpc("any_peer", "call_remote", "reliable")
func _request_hold(ids: Array) -> void:
	if Net.is_host:
		_apply_hold(Net.pid_of(multiplayer.get_remote_sender_id()), ids)


func _on_explore() -> void:
	"""Auswahl erkundet die Karte selbststaendig, bis ein anderer Befehl kommt oder alles gesehen ist."""
	var ids: Array = selected.filter(func(id): return scout_sys.can_explore(entities.get(id, {})) and int(entities[id].get("owner", -1)) == local_id)
	if ids.is_empty():
		return
	if Net.is_host:
		_apply_explore(local_id, ids)
	else:
		_request_explore.rpc_id(1, ids)
	_play_order_sound(ids, "move")
	_show_message(Loc.t("Einheiten erkunden die Karte"))


func _apply_explore(owner: int, ids: Array) -> void:
	for raw_id in workshop_sys.release(owner, ids):
		var entity: Dictionary = entities.get(int(raw_id), {})
		if int(entity.get("owner", -1)) == owner and scout_sys.can_explore(entity):
			scout_sys.start(entity)


@rpc("any_peer", "call_remote", "reliable")
func _request_explore(ids: Array) -> void:
	if Net.is_host:
		_apply_explore(Net.pid_of(multiplayer.get_remote_sender_id()), ids)


func _select_army() -> void:
	selected.assign(entities.keys().filter(func(id): return int(entities[id].get("owner", -1)) == local_id and String(entities[id].get("kind", "")) == "unit" and String(entities[id].get("role", "")) != "citizen"))
	hud_sys._rebuild_commands(true)


func _destroy_own(pid: int, id: int) -> void:
	if int(entities.get(id, {}).get("owner", -1)) == pid:
		_collect_dead([id])


@rpc("any_peer", "call_remote", "reliable")
func _request_destroy(id: int) -> void:
	if Net.is_host:
		_destroy_own(Net.pid_of(multiplayer.get_remote_sender_id()), id)


const CLEAR_RADIUS := 8.0


func _clearable(node_id: int) -> bool:
	"""Baeume, Straeucher und Erz duerfen zerstoert werden; Tiere, Fische und Aecker nicht."""
	var node: Dictionary = nodes.get(node_id, {})
	return not node.is_empty() and String(node.get("kind", "")) in ["wood", "food", "gold", "stone", "iron", "coal"] and not node.has("animal") and not node.has("farm")


func _clear_problem(pid: int, point: Vector3) -> String:
	"""Raeumen nur im eigenen Bereich, damit niemand dem Gegner aus der Ferne die Rohstoffe nimmt."""
	var near := false
	for entity in entities.values():
		var distance: float = Vector2(entity["pos"].x - point.x, entity["pos"].z - point.z).length()
		if int(entity.get("owner", -1)) == pid:
			if distance < (35.0 if String(entity.get("kind", "")) == "building" else 15.0):
				near = true
		elif String(entity.get("kind", "")) == "building" and distance < 25.0:
			return "Zu nah an fremden Gebäuden"
	return "" if near else "Nur in der Nähe eigener Gebäude oder Einheiten möglich"


func _order_clear(area: bool) -> void:
	if not _clearable(selected_node):
		return
	if not area:
		var why := _clear_problem(local_id, nodes[selected_node]["pos"])
		if why != "":
			_show_message(Loc.t(why))
			AudioManager.play_ui("alarm_invalid")
			return
	if Net.is_host:
		_clear_nodes(local_id, selected_node, area)
	else:
		_request_clear.rpc_id(1, selected_node, area)


@rpc("any_peer", "call_remote", "reliable")
func _request_clear(node_id: int, area: bool) -> void:
	if Net.is_host:
		_clear_nodes(Net.pid_of(multiplayer.get_remote_sender_id()), node_id, area)


func _clear_nodes(pid: int, node_id: int, area: bool) -> int:
	if not players.has(pid) or not _clearable(node_id):
		return 0
	var first: Dictionary = nodes[node_id]
	var center: Vector3 = first["pos"]
	var kind := String(first["kind"])
	var targets: Array = [node_id]
	if area:
		for other in _nodes_near(center.x, center.z, CLEAR_RADIUS):
			if other != node_id and _clearable(other) and String(nodes[other]["kind"]) == kind \
					and Vector2(nodes[other]["pos"].x - center.x, nodes[other]["pos"].z - center.z).length() <= CLEAR_RADIUS:
				targets.append(other)
	var removed := 0
	var problem := ""
	for target in targets:
		var spot: Vector3 = nodes[target]["pos"]
		var why := _clear_problem(pid, spot)
		if why != "":
			problem = why
			continue
		effect_sys._spawn_effect("dust", spot, 1.2)
		economy_sys._remove_node(int(target))
		removed += 1
	if removed == 0 and problem != "":
		if pid == local_id:
			_show_message(Loc.t(problem))
	elif removed > 0:
		AudioManager.play_3d("chop" if kind in ["wood", "food"] else "mine", center, -4.0)
	if not nodes.has(selected_node):
		selected_node = -1
		hud_sys._rebuild_commands(true)
	return removed


func _alive_players() -> Array:
	"""Wer noch Buerger oder ein Gebaeude (ausser Mauern und Aeckern) hat."""
	var alive := {}
	for entity in entities.values():
		var owner := int(entity.get("owner", -1))
		if not players.has(owner) or alive.has(owner):
			continue
		if String(entity.get("kind", "")) == "building":
			if not String(entity.get("type", "")) in ["wall", "gate", "farm"]:
				alive[owner] = true
		elif String(entity.get("role", "")) == "citizen":
			alive[owner] = true
	return alive.keys()


func _check_game_end(delta: float) -> void:
	"""Nur der Gastgeber wertet aus (Mannschaftswertung in game_end.gd) und verteilt das Ergebnis."""
	end_check += delta
	if game_over or end_check < 3.0:
		return
	end_check = 0.0
	if not Net.is_host or not setup_done or start_delay > 0.0 or entities.is_empty():
		return
	var verdict := GameEndScript.evaluate(players, _alive_players())
	if int(verdict["sides"]) < 2:
		return
	for pid in verdict["newly_out"]:
		players[pid]["out"] = true
		players[pid]["out_at"] = match_time
		var fights := bool(verdict["team_alive"].get(pid, false)) and String(verdict["state"]) == "running"
		_player_out(int(pid), fights)
		if Net.in_lan():
			for recipient in world_clients:
				_player_out_rpc.rpc_id(int(recipient), int(pid), fights, players[pid])
	if String(verdict["state"]) != "running":
		var summary := GameEndScript.summary(self, verdict)
		if Net.in_lan():
			for recipient in world_clients:
				_game_result_rpc.rpc_id(int(recipient), summary)
		_show_game_end(summary)


@rpc("authority", "call_remote", "reliable")
func _player_out_rpc(pid: int, team_fights: bool, data: Dictionary) -> void:
	if players.has(pid):
		players[pid] = data
	_player_out(pid, team_fights)


func _player_out(pid: int, team_fights: bool) -> void:
	if pid == local_id:
		selected.clear()
		if game_end_panel == null or not is_instance_valid(game_end_panel):
			game_end_panel = GameEndPanelScript.new(self)
			add_child(game_end_panel)
		game_end_panel.show_out(team_fights)
		AudioManager.play_ui("alarm_attack")
		_watch_ally()
	else:
		_show_message(Loc.t("%s wurde besiegt.") % String(players.get(pid, {}).get("name", "?")))


func _watch_ally() -> void:
	"""Zuschauer: Kamera zur Basis eines noch aktiven Verbuendeten (die eigene ist zerstoert)."""
	for ally in Teams.allies_of(players, local_id):
		if Teams.is_active(players, int(ally)):
			var center: Vector3 = _player_center(int(ally))
			if center != Vector3.ZERO:
				camera_rig.position = Vector3(center.x, _terrain_height(center.x, center.z), center.z)
				return


@rpc("authority", "call_remote", "reliable")
func _game_result_rpc(summary: Dictionary) -> void:
	_show_game_end(summary)


func _show_game_end(summary: Dictionary) -> void:
	"""Endergebnis (fuer alle gleich); wird nur einmal angezeigt."""
	if game_over:
		return
	game_over = true
	game_result = summary
	AudioManager.play_ui("research" if (summary.get("winners", []) as Array).has(local_id) else "alarm_attack")
	if game_end_panel == null or not is_instance_valid(game_end_panel):
		game_end_panel = GameEndPanelScript.new(self)
		add_child(game_end_panel)
	game_end_panel.show_result(summary)


func _save_game() -> void:
	if not Net.is_host:
		_show_message(Loc.t("Speichern kann nur der Gastgeber."))
		return
	# F5: in den Spielstand dieser Partie; beim ersten Mal entsteht ein neuer
	_write_save(save_name if save_name != "" else _default_save_name(), save_path)


func _default_save_name() -> String:
	var title: String = MapShapeScript.TITLES.get(String(config.get("map", "continental")), "Kontinental")
	return "%s %s" % [Loc.t(title), Time.get_datetime_string_from_system(false, true).substr(5, 11)]


func _write_save(wanted: String, path: String) -> bool:
	var written := SaveGame.write(self, wanted, path)
	if written == "":
		_show_message(Loc.t("Speichern fehlgeschlagen."))
		return false
	save_path = written
	save_name = wanted
	_show_message(Loc.t("Spiel gespeichert.") + "  " + wanted)
	AudioManager.play_ui("click")
	return true


func _save_from_menu() -> void:
	if not Net.is_host:
		_show_message(Loc.t("Speichern kann nur der Gastgeber."))
		return
	var menu = LoadMenuScript.new()
	menu.save_world = self
	pause_menu.add_child(menu)


func _toggle_pause_menu() -> void:
	"""Menue statt sofortigem Verlassen; ohne Mitspieler wird pausiert."""
	if pause_menu != null:
		pause_menu.queue_free()
		pause_menu = null
		paused = false
		return
	paused = bool(config.get("local", false))
	pause_menu = CanvasLayer.new()
	pause_menu.layer = 30
	add_child(pause_menu)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)
	var title := Label.new()
	title.text = Loc.t("Pause") if paused else Loc.t("Menü")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	UiSkinScript.title(title)
	column.add_child(title)
	var entries: Array = [[Loc.t("Weiterspielen"), _toggle_pause_menu]]
	if Net.is_host:
		entries.append([Loc.t("Spiel speichern … (F5 schnell)"), _save_from_menu])
	for entry in entries + [[Loc.t("Vollbild an/aus (F11)"), Settings.toggle_fullscreen], [Loc.t("Zum Hauptmenü"), func(): Net.leave_session()], [Loc.t("Spiel beenden"), func(): QuitGuard.ask()]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(260, 44)
		button.pressed.connect(entry[1])
		column.add_child(button)
	var keys := Label.new()
	keys.text = Loc.t("B Bauen · R Gebäude drehen · F Angriffsbewegung · X Stopp · G Position halten · K Erkunden\nH Haupthaus · . freier Bürger · N Funde des Geologen · Rücktaste zum Angriff · Rechtsklick auf die Karte: Befehl\nF2 Armee · Leertaste zur Auswahl · Entf auflösen · Umschalt mehrfach bauen\nMittlere Maustaste Karte ziehen · Strg/Opt+Zahl Gruppe")
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(keys)


func _snap_wall_end(point: Vector3) -> Vector3:
	"""Nahe Enden bestehender Mauern und Tore werden angedockt."""
	var best := point
	var best_distance := 3.5
	for entity in entities.values():
		if String(entity.get("type", "")) == "tower" and int(entity.get("owner", -1)) == local_id:
			var gap: float = Vector2(entity["pos"].x - point.x, entity["pos"].z - point.z).length()
			if gap < best_distance:
				best_distance = gap
				best = entity["pos"]
	if best != point:
		return best
	best_distance = 3.0
	for id in barriers.keys():
		var entity: Dictionary = entities.get(id, {})
		if entity.is_empty() or int(entity.get("owner", -1)) != local_id:
			continue
		var yaw := float(entity.get("yaw", 0.0))
		var half := float(GameData.buildings[entity["type"]]["size"][0]) * 0.5 * float(entity.get("stretch", 1.0))
		for side in [-1.0, 1.0]:
			var end: Vector3 = entity["pos"] + Vector3(cos(yaw), 0.0, -sin(yaw)) * half * side
			var distance := Vector2(end.x - point.x, end.z - point.z).length()
			if distance < best_distance:
				best_distance = distance
				best = end
	return best


func _wall_segments(from: Vector3, to: Vector3) -> Array:
	"""Mitte, Drehung und Streckung der Stuecke, die die Linie lueckenlos fuellen.
	Eigene Tuerme und Tore auf der Linie werden eingebunden."""
	from = _snap_wall_end(from)
	to = _snap_wall_end(to)
	var line := Vector2(to.x - from.x, to.z - from.z)
	var step := float(GameData.buildings["wall"]["size"][0])
	if line.length() < step * 0.6:
		var single := from
		single.y = _terrain_height(single.x, single.z)
		return [[single, 0.0, 1.0]]
	# Stuetzpunkte: [Stelle, belegte halbe Laenge]
	var stops: Array = []
	for entity in entities.values():
		var type_id := String(entity.get("type", ""))
		if type_id not in ["tower", "gate"] or int(entity.get("owner", -1)) != local_id:
			continue
		var at := Vector2(entity["pos"].x - from.x, entity["pos"].z - from.z)
		var along := at.dot(line.normalized())
		if along < -0.5 or along > line.length() + 0.5 or absf(at.cross(line.normalized())) > 2.2:
			continue
		if type_id == "gate":
			# Nur Tore, die in Richtung der Mauer stehen
			var axis := Vector2(cos(float(entity.get("yaw", 0.0))), -sin(float(entity.get("yaw", 0.0))))
			if absf(axis.dot(line.normalized())) < 0.85:
				continue
		stops.append([entity["pos"], 5.2 if type_id == "gate" else 1.6, along])
	stops.sort_custom(func(x, y): return float(x[2]) < float(y[2]))
	if stops.is_empty() or Vector2(stops[0][0].x - from.x, stops[0][0].z - from.z).length() > 0.6:
		stops.push_front([from, 0.0, 0.0])
	if Vector2(stops[-1][0].x - to.x, stops[-1][0].z - to.z).length() > 0.6:
		stops.append([to, 0.0, line.length()])
	var result: Array = []
	for index in range(stops.size() - 1):
		var a: Vector3 = stops[index][0]
		var b: Vector3 = stops[index + 1][0]
		var direction := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var length := direction.length() - float(stops[index][1]) - float(stops[index + 1][1])
		if length < 0.5 or result.size() >= 60:
			continue
		direction = direction.normalized()
		var start := a + direction * float(stops[index][1])
		var yaw := atan2(-direction.z, direction.x)
		var count := clampi(int(round(length / step)), 1, 50)
		var spacing := length / float(count)
		for piece in range(count):
			var point := start + direction * spacing * (float(piece) + 0.5)
			point.y = _terrain_height(point.x, point.z)
			result.append([point, yaw, spacing / step])
	return result


func _finish_wall(end: Vector3) -> void:
	var segments := _wall_segments(wall_start, end)
	wall_start = Vector3.INF
	_update_wall_preview([])
	var builders := _selected_citizens()
	if not Input.is_key_pressed(KEY_SHIFT):
		build_mode = ""
	hud_sys._rebuild_commands(true)
	for index in range(segments.size()):
		var queued := index > 0
		if Net.is_host:
			_place_building(local_id, "wall", segments[index][0], builders, queued, segments[index][1], segments[index][2])
		else:
			_request_build.rpc_id(1, "wall", segments[index][0], builders, queued, segments[index][1], segments[index][2])


func _update_wall_preview(segments: Array) -> void:
	while wall_preview.size() < segments.size():
		var piece := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(3.5, 3.3, 1.3)
		piece.mesh = box
		var material := StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		piece.material_override = material
		add_child(piece)
		wall_preview.append(piece)
	for index in range(wall_preview.size()):
		var piece := wall_preview[index]
		piece.visible = index < segments.size()
		if piece.visible:
			var point: Vector3 = segments[index][0]
			piece.position = point + Vector3.UP * 1.65
			piece.rotation.y = segments[index][1]
			var blocked := _placement_problem("wall", point, segments[index][1]) != ""
			(piece.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.2, 0.15, 0.45) if blocked else Color(0.3, 1.0, 0.4, 0.4)


func _gate_snap(point: Vector3) -> Array:
	"""Ein Tor rastet auf der eigenen Mauer ein und uebernimmt deren Richtung."""
	var best := -1
	var best_distance := 4.0
	for id in entities.keys():
		var entity: Dictionary = entities[id]
		if String(entity.get("type", "")) != "wall" or int(entity.get("owner", -1)) != local_id:
			continue
		var distance := Vector2(entity["pos"].x - point.x, entity["pos"].z - point.z).length()
		if distance < best_distance:
			best_distance = distance
			best = id
	if best >= 0:
		return [entities[best]["pos"], float(entities[best].get("yaw", 0.0))]
	# Neben einem eigenen Turm schliesst das Tor buendig an
	for entity in entities.values():
		if String(entity.get("type", "")) != "tower" or int(entity.get("owner", -1)) != local_id:
			continue
		var away := Vector2(point.x - entity["pos"].x, point.z - entity["pos"].z)
		if away.length() > 3.0 and away.length() < 10.0:
			var yaw := snappedf(atan2(-away.y, away.x), PI / 12.0)
			var spot: Vector3 = entity["pos"] + Vector3(cos(yaw), 0.0, -sin(yaw)) * 6.8
			spot.y = _terrain_height(spot.x, spot.z)
			return [spot, yaw]
	return [point, 0.0]


func _tower_snap(point: Vector3, yaw: float) -> Array:
	"""Ein Turm rastet auf der eigenen Mauer oder am Ende eines Tores ein."""
	var best: Array = [point, yaw]
	var best_distance := 2.8
	for entity in entities.values():
		var type_id := String(entity.get("type", ""))
		if type_id not in ["wall", "gate"] or int(entity.get("owner", -1)) != local_id:
			continue
		var turn := float(entity.get("yaw", 0.0))
		var spots: Array = [entity["pos"]]
		if type_id == "gate":
			var axis := Vector3(cos(turn), 0.0, -sin(turn)) * 6.8
			spots = [entity["pos"] + axis, entity["pos"] - axis]
		for spot in spots:
			var gap := Vector2(spot.x - point.x, spot.z - point.z).length()
			if gap < best_distance:
				best_distance = gap
				best = [Vector3(spot.x, _terrain_height(spot.x, spot.z), spot.z), turn]
	return best


func _fort_gap(type_id: String, other: Dictionary, owner: int) -> float:
	"""Mindestabstand, mit dem Mauern, Tore und Tuerme ineinandergreifen duerfen; -1 = normale Regel."""
	var other_type := String(other.get("type", ""))
	if type_id not in ["wall", "gate", "tower"] or other_type not in ["wall", "gate", "tower"]:
		return -1.0
	if type_id == "tower" and other_type == "tower":
		return -1.0
	if "tower" not in [type_id, other_type]:
		return 0.0 if type_id == "gate" and other_type == "wall" else 1.2
	if "gate" in [type_id, other_type]:
		return 4.5
	# Turm auf eigener Mauer ersetzt das Stueck darunter
	if type_id == "tower" and int(other.get("owner", -1)) == owner:
		return 0.0
	return 1.6


# Starteinheit je Start-Epoche (1 bis 15)
const START_FIGHTERS := ["club_man", "club_man", "mace_man", "short_sword", "short_sword", "long_sword", "arquebus", "musketeer", "grenadier", "doughboy", "marine", "marine", "sentinel", "guardian", "guardian"]
const LANCERS := ["horseman", "bronze_cavalry", "knight"]
const CivBonus := preload("res://scripts/game/civ_bonus.gd")
const Teams := preload("res://scripts/game/teams.gd")
const CombatRules := preload("res://scripts/game/combat_rules.gd")
const GameEndScript := preload("res://scripts/game/game_end.gd")
const GameEndPanelScript := preload("res://scripts/ui/game_end_panel.gd")
const TakeoverScript := preload("res://scripts/game/takeover.gd")
const SaveGame := preload("res://scripts/game/save_game.gd")
const LoadMenuScript := preload("res://scripts/ui/load_menu.gd")
var save_path := ""
var save_name := ""
const MapShapeScript := preload("res://scripts/game/map_shape.gd")
const AiPlayerScript := preload("res://scripts/game/ai_player.gd")
# Einzelstuecke ohne Nachfolger: werden nicht aufgewertet, der Computergegner bildet sie nicht aus
const NO_SUCCESSOR := ["wall_breaker", "survey_ship", "oil_tanker", "transport_drone"]


func _upgrade_target(unit_type: String, owner: int) -> String:
	"""Neueste Einheit derselben Art und Waffe, die der Besitzer erreicht hat."""
	var unit: Dictionary = GameData.units.get(unit_type, {})
	if unit.is_empty() or NO_SUCCESSOR.has(unit_type) or String(unit.get("role", "")) in ["citizen", "support"]:
		return ""
	var current := int(players.get(owner, {}).get("epoch", 1))
	# Zuerst der Nachfolger aus der festen Abfolge
	for line in GameData.unit_lines:
		var at: int = line.find(unit_type)
		if at < 0:
			continue
		var newest := ""
		for index in range(at + 1, line.size()):
			if int(GameData.units[line[index]].get("epoch", 1)) <= current:
				newest = line[index]
		return newest
	# Grossroboter sind eigene Typen und werden nicht ineinander umgebaut
	if String(unit.get("role", "")) == "cyber":
		return ""
	var best := ""
	var best_epoch := int(unit.get("epoch", 1))
	for id in GameData.units.keys():
		var other: Dictionary = GameData.units[id]
		var epoch := int(other.get("epoch", 1))
		if NO_SUCCESSOR.has(id) or epoch <= best_epoch or epoch > current:
			continue
		if other.get("role") == unit.get("role") and other.get("weapon") == unit.get("weapon"):
			best = id
			best_epoch = epoch
	return best


# Ausbau der Hauptgebaeude: [Ziel, ab Epoche]
const CENTER_UPGRADES := {"settlement": ["town_center", 2], "town_center": ["capitol", 6]}


func _center_upgrade(type_id: String, owner: int) -> String:
	"""Naechste Ausbaustufe von Siedlung oder Stadtzentrum, leer wenn (noch) keine."""
	var step: Array = CENTER_UPGRADES.get(type_id, [])
	return String(step[0]) if not step.is_empty() and int(players.get(owner, {}).get("epoch", 1)) >= int(step[1]) else ""


func _upgrade_cost(target: String) -> Dictionary:
	if target == "town_center":
		return {"wood": 120, "stone": 140}
	if target == "capitol":
		return GameData.buildings[target]["cost"].duplicate()
	var result := {}
	var cost: Dictionary = GameData.units.get(target, {}).get("cost", {})
	for key in cost.keys():
		result[key] = int(ceil(float(cost[key]) * 0.5))
	return result


func _convert_entity(entity: Dictionary, target: String) -> void:
	var is_building := String(entity.get("kind", "")) == "building"
	var health := float(entity["hp"]) / maxf(1.0, float(entity["max_hp"]))
	var def: Dictionary = (GameData.buildings if is_building else GameData.units)[target]
	entity["type"] = target
	entity.erase("plane")
	entity["max_hp"] = int(def.get("hp", entity["max_hp"]))
	entity["hp"] = maxi(1, int(float(entity["max_hp"]) * health))
	for key in ["attack", "range", "vision", "speed", "pop", "pop_cap", "role"]:
		if def.has(key) and not is_building or (is_building and key == "pop_cap" and def.has(key)):
			entity[key] = def[key]
	if is_building:
		entity["attack"] = int(def.get("attack", 0))
		entity["range"] = float(def.get("range", 0.0))
	var maximum := int(entity["max_hp"])
	_apply_civ(entity)
	entity["hp"] = maxi(1, int(float(entity["hp"]) * float(entity["max_hp"]) / maxf(1.0, float(maximum))))


func _upgrade(owner: int, id: int) -> bool:
	var entity: Dictionary = entities.get(id, {})
	if entity.is_empty() or int(entity.get("owner", -1)) != owner:
		return false
	var center := CENTER_UPGRADES.has(String(entity.get("type", "")))
	var target := _center_upgrade(String(entity["type"]), owner) if center else _upgrade_target(String(entity.get("type", "")), owner)
	if target.is_empty() or (center and float(entity.get("build_progress", 1.0)) < 1.0):
		return false
	var cost := _upgrade_cost(target)
	if not economy_sys._can_afford(owner, cost):
		if owner == local_id:
			_show_message(Loc.t("msg_not_enough") + "  " + hud_sys._missing_text(cost))
		return false
	economy_sys._pay(owner, cost)
	_convert_entity(entity, target)
	if center:
		# Die Grundflaeche waechst mit
		if navigation != null:
			navigation.set_blocked_rect(entity["pos"], _extent(target, float(entity.get("yaw", 0.0))) * 2.0, true)
		move_sys._evict_units(entity)
	economy_sys._recalc_player(owner)
	return true


@rpc("any_peer", "call_remote", "reliable")
func _request_upgrade(id: int) -> void:
	if Net.is_host:
		_upgrade(Net.pid_of(multiplayer.get_remote_sender_id()), id)


func _on_upgrade() -> void:
	for id in selected.duplicate():
		if Net.is_host:
			_upgrade(local_id, int(id))
		else:
			_request_upgrade.rpc_id(1, int(id))
	hud_sys._rebuild_commands(true)


func _add_upgrade_button(type_id: String) -> void:
	var center := CENTER_UPGRADES.has(type_id)
	var target := _center_upgrade(type_id, local_id) if center else _upgrade_target(type_id, local_id)
	if target.is_empty():
		return
	var title := GameData.building_name(target) if center else GameData.unit_name(target)
	var cost := _upgrade_cost(target)
	var button := hud_sys._add_icon_button(GameData.button_icon("upgrade_unit"),
		Loc.t("Aufwerten zu %s (U)\n%s") % [title, hud_sys._cost_text(cost)], _on_upgrade, 46)
	if center:
		button.tooltip_text += "\n" + Loc.t("Mehr Lebenspunkte und Bevölkerung, stärkere Verteidigung")
	button.set_meta("cost", cost)
	button.set_meta("tip", button.tooltip_text)


func _try_place_building(position: Vector3) -> void:
	if build_mode.is_empty():
		return
	var type_id := build_mode
	var yaw := 0.0 if type_id == "wall" else build_yaw
	if type_id == "gate":
		var snapped_gate := _gate_snap(position)
		position = snapped_gate[0]
		yaw = snapped_gate[1]
	elif type_id == "tower":
		var snapped_tower := _tower_snap(position, yaw)
		position = snapped_tower[0]
		yaw = snapped_tower[1]
	elif type_id in SELF_TURNING:
		yaw = _natural_yaw(type_id, position)
	var problem := _placement_problem(type_id, position, yaw)
	if problem != "":
		_show_message(problem)
		AudioManager.play_ui("alarm_invalid")
		return
	var builders := _selected_citizens()
	var queued := Input.is_key_pressed(KEY_SHIFT)
	# Mit Umschalt bleibt der Bauplan fuer weitere Gebaeude aktiv
	if not queued:
		build_mode = ""
	hud_sys._rebuild_commands(true)
	if Net.is_host:
		_place_building(local_id, type_id, position, builders, queued, yaw)
	else:
		_request_build.rpc_id(1, type_id, position, builders, queued, yaw)


@rpc("any_peer", "call_remote", "reliable")
func _request_build(type_id: String, position: Vector3, builders: Array = [], queued: bool = false, yaw: float = 0.0, stretch: float = 1.0) -> void:
	if not Net.is_host:
		return
	_place_building(Net.pid_of(multiplayer.get_remote_sender_id()), type_id, position, builders, queued, yaw, stretch)


func _place_building(owner: int, type_id: String, position: Vector3, builders: Array = [], queued: bool = false, yaw: float = 0.0, stretch: float = 1.0) -> bool:
	if not players.has(owner) or not GameData.buildings.has(type_id):
		return false
	var player: Dictionary = players[owner]
	var building: Dictionary = GameData.buildings[type_id]
	if int(building.get("epoch", 1)) > int(player.get("epoch", 1)):
		if owner == local_id:
			_show_message(Loc.t("msg_epoch_locked"))
		return false
	var cost := _civ_cost(building.get("cost", {}), owner, type_id)
	if type_id in SELF_TURNING:
		yaw = _natural_yaw(type_id, position)
	if _placement_problem(type_id, position, yaw, owner) != "":
		return false
	if not economy_sys._can_afford(owner, cost):
		if owner == local_id:
			_show_message(Loc.t("msg_not_enough") + "  " + hud_sys._missing_text(cost))
		return false
	economy_sys._pay(owner, cost)
	var point := Vector3(position.x, _terrain_height(position.x, position.z), position.z)
	if type_id in ["gate", "tower"]:
		# Mauerstuecke unter Tor oder Turm entfernen
		var covered := 4.4 if type_id == "gate" else 2.4
		for other_id in entities.keys():
			var other: Dictionary = entities[other_id]
			if String(other.get("type", "")) == "wall" and int(other.get("owner", -1)) == owner and Vector2(other["pos"].x - point.x, other["pos"].z - point.z).length() < covered:
				_remove_building_quietly(int(other_id))
	var building_id := _create_building(type_id, owner, point, false, yaw, stretch)
	economy_sys.brick_up(entities[building_id])
	if type_id == "oil_rig":
		# Stellt sich auf dem Meer selbst auf (oil_system.gd)
		builders = []
	elif builders.is_empty():
		var nearest := _find_citizen(owner, point)
		if nearest > 0:
			builders = [nearest]
	if queued:
		# Wer schon baut, nimmt sich die neue Baustelle danach vor
		builders = builders.filter(func(id): return String(entities.get(int(id), {}).get("state", "")) not in ["build", "to_build"])
	if type_id != "oil_rig":
		_apply_build_order(owner, builders, building_id)
	if owner == local_id:
		_show_message(Loc.t("msg_placed") % GameData.building_name(type_id))
		AudioManager.play_3d("build", point, -3.0)
	return true


func _selected_citizens() -> Array:
	return selected.filter(func(id): return String(entities.get(id, {}).get("role", "")) == "citizen")


func _needs_work(building: Dictionary) -> bool:
	return float(building.get("build_progress", 1.0)) < 1.0 or int(building.get("hp", 0)) < int(building.get("max_hp", 0))


func _apply_build_order(owner: int, ids: Array, building_id: int) -> void:
	"""Buerger zum Bauen oder Reparieren schicken, rund um das Gebaeude verteilt."""
	var building: Dictionary = entities.get(building_id, {})
	if building.is_empty() or int(building.get("owner", -1)) != owner or not _needs_work(building) or String(building["type"]) == "oil_rig":
		return
	var center: Vector3 = building["pos"]
	# Haeuser duerfen auch Arbeiter bauen, sonst kaeme man bei voller Bevoelkerung nicht mehr weiter
	var room := int(GameData.buildings.get(String(building["type"]), {}).get("pop_cap", 0)) > 0
	for raw_id in ids if room else workshop_sys.release(owner, ids):
		var id := int(raw_id)
		var entity: Dictionary = entities.get(id, {})
		if int(entity.get("owner", -1)) != owner or String(entity.get("role", "")) != "citizen":
			continue
		var away: Vector3 = entity["pos"] - center
		away.y = 0.0
		if away.length() < 0.1:
			away = Vector3.RIGHT
		var spot := center + away.normalized().rotated(Vector3.UP, rng.randf_range(-0.5, 0.5)) * (_footprint_radius(building) + 0.9)
		if String(building.get("type", "")) in ["dock", "naval_yard"] and navigation != null:
			# Beim Hafen nur von Land aus: die naechsten begehbaren Uferstellen
			var shore := _shore_spots(center, _extent(String(building["type"]), float(building.get("yaw", 0.0))), {navigation.land_region(entity["pos"]): true})
			if not shore.is_empty():
				var from: Vector3 = entity["pos"]
				shore.sort_custom(func(a, b): return a.distance_squared_to(from) < b.distance_squared_to(from))
				# Der Hafen selbst kann ein Stueck Ufer abschneiden: nur Stellen nehmen, zu denen ein Weg fuehrt
				var first := rng.randi() % mini(4, shore.size())
				spot = shore[first]
				for choice in [first] + range(shore.size()):
					if navigation.reaches(from, shore[choice]):
						spot = shore[choice]
						break
		spot.y = _terrain_height(spot.x, spot.z)
		entity["state"] = "to_build"
		entity["target_id"] = building_id
		entity["target"] = spot
		entity["gather_node"] = 0
		entity["waypoints"] = []
		move_sys._start_path(entity, spot)


@rpc("any_peer", "call_remote", "reliable")
func _request_assist(ids: Array, building_id: int) -> void:
	if Net.is_host:
		_apply_build_order(Net.pid_of(multiplayer.get_remote_sender_id()), ids, building_id)


func _next_building_site(id: int, entity: Dictionary) -> void:
	"""Nach getaner Arbeit zur naechsten eigenen Baustelle in der Naehe."""
	var best := -1
	var best_distance := 30.0
	for other_id in entities.keys():
		var other: Dictionary = entities[other_id]
		if String(other.get("kind", "")) != "building" or int(other.get("owner", -1)) != int(entity["owner"]):
			continue
		if float(other.get("build_progress", 1.0)) >= 1.0:
			continue
		var distance: float = entity["pos"].distance_to(other["pos"])
		if distance < best_distance:
			best_distance = distance
			best = other_id
	entity["state"] = "idle"
	if best >= 0:
		_apply_build_order(int(entity["owner"]), [id], best)


func _builders_at(building_id: int, building: Dictionary) -> Array:
	var reach := maxf(5.0, _footprint_radius(building) + 2.5)
	if String(building.get("type", "")) in ["dock", "naval_yard"]:
		reach = _footprint_radius(building) + 5.5
	var result: Array = []
	for id in building_crews.get(building_id, []):
		var entity: Dictionary = entities.get(id, {})
		if String(entity.get("state", "")) == "build" and int(entity.get("target_id", 0)) == building_id and entity["pos"].distance_to(building["pos"]) < reach:
			result.append(id)
	return result


func _find_citizen(owner: int, position: Vector3) -> int:
	var best := -1
	var best_distance := 1.0e9
	for id in entities.keys():
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) != owner:
			continue
		if String(entity.get("role", "")) != "citizen":
			continue
		var d: float = entity["pos"].distance_to(position)
		if d < best_distance:
			best_distance = d
			best = id
	return best


func _civ_of(owner: int) -> String:
	# Vor dem ersten Stand vom Gastgeber gilt die Lobby
	return String(players.get(owner, config.get("peers", {}).get(owner, {})).get("civ", ""))


func _civ_group(type_id: String) -> String:
	if GameData.buildings.has(type_id):
		return "buildings"
	if type_id in NO_SUCCESSOR or drone_sys.battery(type_id) > 0.0:
		return ""
	var role := String(GameData.units.get(type_id, {}).get("role", ""))
	var air := ""
	if role == "air":
		air = _air_class(type_id) if float(GameData.units[type_id].get("flight_time", 0.0)) > 0.0 else "helicopter"
	return CivBonus.category(type_id, "unit", role, air)


func _civ_bonus(owner: int, type_id: String, stat: String) -> float:
	return CivBonus.value(_civ_of(owner), _civ_group(type_id), stat)


func _apply_civ(entity: Dictionary) -> void:
	"""Voelkerbonus auf die Grundwerte (nach dem Erschaffen oder Aufwerten)."""
	var owner := int(entity.get("owner", -1))
	var type_id := String(entity.get("type", ""))
	if not players.has(owner):
		return
	var health := (1.0 + _civ_bonus(owner, type_id, "hp")) * economy_sys.tech_factor(entity, "hp")
	entity["max_hp"] = int(round(float(entity["max_hp"]) * health))
	entity["hp"] = int(round(float(entity["hp"]) * health))
	entity["attack"] = int(round(float(entity.get("attack", 0)) * (1.0 + _civ_bonus(owner, type_id, "attack")) * economy_sys.tech_factor(entity, "attack")))
	entity["speed"] = float(entity.get("speed", 0.0)) * (1.0 + _civ_bonus(owner, type_id, "speed"))
	# Nahkaempfer bekommen keine Reichweite
	if float(entity.get("range", 0.0)) > 2.5:
		entity["range"] = float(entity["range"]) * (1.0 + _civ_bonus(owner, type_id, "range"))


func _civ_cost(cost: Dictionary, owner: int, type_id: String) -> Dictionary:
	var cheaper := _civ_bonus(owner, type_id, "cost")
	if cheaper <= 0.0:
		return cost
	var result := {}
	for key in cost.keys():
		result[key] = int(round(float(cost[key]) * (1.0 - cheaper)))
	return result


func _attack_period(entity: Dictionary, base: float = ATTACK_PERIOD) -> float:
	return base / (1.0 + _civ_bonus(int(entity.get("owner", -1)), String(entity.get("type", "")), "fire_rate"))


func _create_unit(type_id: String, owner: int, position: Vector3) -> int:
	if not GameData.units.has(type_id):
		return 0
	var def: Dictionary = GameData.units[type_id]
	var id := next_entity_id
	next_entity_id += 1
	var pos := Vector3(position.x, _terrain_height(position.x, position.z), position.z)
	if String(def.get("role", "")) == "naval":
		pos = navigation.launch_water(_nearest_water(pos), naval_sys._ship_length(type_id) * 0.5 + 1.0)
		pos.y = SEA_LEVEL
	var hp := int(def.get("hp", 100))
	entities[id] = {
		"id": id,
		"owner": owner,
		"type": type_id,
		"kind": "unit",
		"role": String(def.get("role", "infantry")),
		"submerged": type_id in SUBMARINES,
		"pos": pos,
		"target": pos,
		"target_id": 0,
		"state": "idle",
		"speed": float(def.get("speed", 5.0)),
		"attack": int(def.get("attack", 0)),
		"range": float(def.get("range", 1.5)),
		"vision": float(def.get("vision", 8.0)),
		"hp": hp,
		"max_hp": hp,
		"pop": int(def.get("pop", 1)),
		"attack_cd": 0.0,
		"gather_node": 0,
		"carry": 0.0,
		"carry_type": "",
		"gather_type": "",
		"sound_cd": 0.0,
		"nuke_cd": 0.0,
		"build_progress": 1.0,
	}
	_apply_civ(entities[id])
	_create_entity_visual(id, entities[id])
	if players.has(owner):
		players[owner]["pop"] = int(players[owner].get("pop", 0)) + int(def.get("pop", 1))
	return id


func _open_farm(building: Dictionary) -> void:
	"""Ein fertiger Hof ist ein unerschoepflicher Acker, auf dem Buerger arbeiten."""
	if int(building.get("farm_node", 0)) > 0 and nodes.has(int(building["farm_node"])):
		return
	var node_id := next_node_id
	build_sys._create_node("food", building["pos"], {"farm": int(building["id"])})
	nodes[node_id]["amount"] = 1000000
	nodes[node_id]["max_amount"] = 1000000
	building["farm_node"] = node_id
	workshop_sys.announce(node_id)


func _add_field(visual: Node3D, owner: int) -> void:
	"""Acker mit Reihen von Halmen rund um den Hof."""
	var soil := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(7.8, 0.12, 7.8)
	soil.mesh = plane
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color(0.36, 0.24, 0.13)
	earth.roughness = 1.0
	soil.material_override = earth
	soil.position.y = 0.04
	visual.add_child(soil)
	var stalk := BoxMesh.new()
	stalk.size = Vector3(0.12, 0.55, 0.12)
	var straw := StandardMaterial3D.new()
	straw.albedo_color = Color(0.86, 0.72, 0.24)
	stalk.material = straw
	var crops := MultiMesh.new()
	crops.transform_format = MultiMesh.TRANSFORM_3D
	crops.mesh = stalk
	var spots: Array[Vector3] = []
	var field_rng := RandomNumberGenerator.new()
	field_rng.seed = int(visual.position.x * 31.0 + visual.position.z)
	for row in range(9):
		for k in range(22):
			var x := -3.5 + row * 0.87
			var z := -3.6 + k * 0.34
			# Platz fuer die Scheune in einer Ecke
			if x > 0.6 and z > 0.6:
				continue
			spots.append(Vector3(x + field_rng.randf_range(-0.08, 0.08), 0.36 + field_rng.randf_range(-0.07, 0.07), z))
	crops.instance_count = spots.size()
	for index in range(spots.size()):
		crops.set_instance_transform(index, Transform3D(Basis(), spots[index]))
	var field := MultiMeshInstance3D.new()
	field.multimesh = crops
	visual.add_child(field)


func _remove_building_quietly(id: int) -> void:
	var entity: Dictionary = entities.get(id, {})
	if entity.is_empty():
		return
	if navigation != null:
		_block_barrier(entity, false)
	entities.erase(id)
	if entity_visuals.has(id):
		(entity_visuals[id]["root"] as Node3D).queue_free()
		entity_visuals.erase(id)
	selected.erase(id)


func _create_building(type_id: String, owner: int, position: Vector3, complete: bool, yaw: float = 0.0, stretch: float = 1.0) -> int:
	if not GameData.buildings.has(type_id):
		return 0
	var def: Dictionary = GameData.buildings[type_id]
	var id := next_entity_id
	next_entity_id += 1
	var size: Array = def.get("size", [4.0, 3.0, 4.0])
	var pos := Vector3(position.x, build_sys._level_height(type_id, position, _extent(type_id, yaw)), position.z)
	var hp := int(def.get("hp", 1000))
	var rally := pos + Vector3(float(size[0]) * 0.5 + 3.0, 0.0, 0.0)
	entities[id] = {
		"id": id,
		"owner": owner,
		"type": type_id,
		"kind": "building",
		"role": "building",
		"pos": pos,
		"target": pos,
		"target_id": 0,
		"state": "idle",
		"speed": 0.0,
		"attack": int(def.get("attack", 0)),
		"range": float(def.get("range", 0.0)),
		"vision": float(def.get("vision", 8.0)),
		"hp": hp if complete else maxi(1, int(hp * 0.2)),
		"max_hp": hp,
		"pop": 0,
		"pop_cap": int(def.get("pop_cap", 0)),
		"build_progress": 1.0 if complete else 0.0,
		"queue": [],
		"queue_time": 0.0,
		"yaw": yaw,
		"stretch": stretch,
		"rally": rally,
		"attack_cd": 0.0,
	}
	_apply_civ(entities[id])
	if not complete:
		entities[id]["hp"] = maxi(1, int(int(entities[id]["max_hp"]) * 0.2))
	_create_entity_visual(id, entities[id])
	if not _is_barrier(type_id):
		move_sys._evict_units(entities[id])
	if type_id == "farm" and complete:
		_open_farm(entities[id])
	if navigation != null:
		if _is_barrier(type_id):
			_block_barrier(entities[id], true)
		elif type_id != "farm":
			navigation.set_blocked_rect(pos, _extent(type_id, yaw) * 2.0, true)
	if complete and workshop_sys.is_workshop(entities[id]):
		workshop_sys.open(entities[id])
	if complete and players.has(owner):
		players[owner]["pop_cap"] = int(players[owner].get("pop_cap", 0)) + economy_sys.room_of(type_id, owner)
	return id


func _footprint_ground(position: Vector3, size_x: float, size_z: float) -> float:
	"""Hoechste Gelaendestelle unter der Grundflaeche, damit nichts versinkt."""
	var half_x := maxf(size_x, 1.0) * 0.5
	var half_z := maxf(size_z, 1.0) * 0.5
	var highest := -INF
	for dx in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for dz in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			highest = maxf(highest, _terrain_height(position.x + half_x * dx, position.z + half_z * dz))
	return maxf(highest, SEA_LEVEL + 0.2)


func _footprint_lowest(position: Vector3, size_x: float, size_z: float) -> float:
	var half_x := maxf(size_x, 1.0) * 0.5
	var half_z := maxf(size_z, 1.0) * 0.5
	var best := _terrain_height(position.x, position.z)
	for sx in [-1.0, 0.0, 1.0]:
		for sz in [-1.0, 0.0, 1.0]:
			var h := _terrain_height(position.x + sx * half_x, position.z + sz * half_z)
			if h < best:
				best = h
	return best


func _add_foundation(id: int, position: Vector3, size_x: float, size_z: float, top: float) -> void:
	"""Sockel unter dem Gebaeude, damit keine Luecke zum Gelaende bleibt."""
	var lowest := _footprint_lowest(position, size_x, size_z)
	var depth := maxf(0.35, top - lowest + 0.35)
	var plate := MeshInstance3D.new()
	plate.name = "Foundation"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size_x * 0.98, depth, size_z * 0.98)
	plate.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.30, 0.27, 0.22)
	material.roughness = 1.0
	plate.material_override = material
	plate.position = Vector3(position.x, top - depth * 0.5 + 0.06, position.z)
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	visual_root.add_child(plate)
	var visual_entry: Dictionary = entity_visuals.get(id, {})
	if not visual_entry.is_empty():
		visual_entry["foundation"] = plate


## Einheiten mit dem Aussehen der Buerger je Epoche
const LIKE_CITIZENS := ["citizen", "geologist"]


func _citizen_look(owner: int, id: int) -> String:
	"""Kleidung passt zum Zeitalter des Besitzers; Frau oder Mann folgt aus der Nummer, bei allen Mitspielern gleich."""
	return ModelVisualScript.citizen_look(int(players.get(owner, {}).get("epoch", 1)), ModelVisualScript.is_woman("citizen", id))


func _vehicle_length(type_id: String, source: String) -> float:
	"""Laenge in Spieleinheiten (Mensch = 1,8): an der Wirklichkeit orientiert, bei Grossem gestaucht."""
	# Je Einheit nach Vorbildmassen (tools/unit_sizes.py); die Regeln darunter nur als Ersatz
	if GameData.unit_sizes.has(type_id):
		return float(GameData.unit_sizes[type_id])
	var role := String(GameData.units.get(type_id, {}).get("role", ""))
	var flies := float(GameData.units.get(type_id, {}).get("flight_time", 0.0)) > 0.0
	if source.begins_with("air_"):
		if not flies and (type_id.begins_with("helicopter") or type_id.contains("sea_king") or type_id.contains("gunship") or type_id.contains("spectre")):
			# Rumpflaenge; die Rotoren ragen darueber hinaus
			return 7.0 if type_id.contains("transport") else 5.5
		if type_id in ["b_52", "b_29"]:
			return 17.0
		if type_id in BOMBERS or _air_class(type_id) == "atom":
			return 14.0
		return 8.5 if int(GameData.units.get(type_id, {}).get("epoch", 11)) <= 11 else 11.0
	if source.begins_with("nav_"):
		for entry in [["carrier", 54.0], ["battleship", 30.0], ["capital_ship", 30.0], ["bismarck", 30.0], ["dreadnought", 26.0], ["transport", 18.0], ["fishing", 8.0], ["raft", 7.0], ["sub", 17.0], ["boat", 8.0]]:
			if type_id.contains(entry[0]) or source.contains(entry[0]):
				return entry[1]
		return 18.0
	if role == "armor":
		return 7.0
	if role == "cyber":
		return 4.5
	return 5.2


func _building_model(type_id: String, owner: int, epoch_wanted: int = 0) -> String:
	if type_id == "gate":
		return GameData.model_path_for(GameData.building_model_source(type_id, _gate_epoch(owner)), _civ_of(owner))
	# Das Modell richtet sich nach der erreichten Epoche und dem Volk des Besitzers.
	var epochs: Array = GameData.building_models.get(type_id, [])
	if epochs.is_empty():
		return "res://assets/models/%s.gltf" % type_id
	var current := epoch_wanted if epoch_wanted > 0 else int(players.get(owner, {}).get("epoch", 1))
	var key := [type_id, current, _civ_of(owner)]
	var known: Variant = model_paths.get(key)
	if known != null:
		return known
	var best := int(epochs[0])
	for epoch in epochs:
		if int(epoch) <= current:
			best = int(epoch)
	var path := GameData.model_path_for(GameData.building_model_source(type_id, best), _civ_of(owner))
	model_paths[key] = path
	return path


func _refresh_building_models() -> void:
	"""Nach einem Epochenaufstieg wechseln die Gebaeude ihr Aussehen, nach und nach statt alle in einem Bild."""
	var began := Time.get_ticks_usec()
	for id in entity_visuals.keys():
		var entry: Dictionary = entity_visuals[id]
		var entity: Dictionary = entities.get(id, {})
		if entity.is_empty():
			continue
		var same_type: bool = entry.get("type", entity["type"]) == entity["type"]
		var same_look: bool = not entry.has("look") or entry["look"] == _citizen_look(int(entity["owner"]), id)
		if same_type and same_look and (not entry.has("model_path") or _building_model(String(entity["type"]), int(entity["owner"])) == entry["model_path"]):
			continue
		# Erst wechseln, wenn das neue Modell im Hintergrund geladen ist
		if same_type and not same_look and not model_preload.citizen_ready(_citizen_look(int(entity["owner"]), id)):
			continue
		if same_type and same_look:
			if not model_preload.can_show(_building_model(String(entity["type"]), int(entity["owner"]))):
				continue
		(entry["root"] as Node3D).queue_free()
		entity_visuals.erase(id)
		_create_entity_visual(id, entity)
		if Time.get_ticks_usec() - began > 8000:
			return


func _create_entity_visual(id: int, entity: Dictionary) -> void:
	if entity_visuals.has(id):
		return
	var type_id := String(entity.get("type", ""))
	var kind := String(entity.get("kind", ""))
	var owner := int(entity.get("owner", -1))
	var visual: Node3D = null
	var model_path := "res://assets/models/%s.gltf" % type_id
	if kind == "building":
		build_sys._level_ground(id, entity)
		var building_def: Dictionary = GameData.buildings.get(type_id, {})
		var building_size: Array = building_def.get("size", [4.0, 3.0, 4.0])
		model_path = _building_model(type_id, owner)
		if ResourceLoader.exists(model_path):
			visual = ModelVisualScript.new()
			visual.set("civ", _civ_of(owner))
			visual.call("setup", model_path, "building", maxf(float(building_size[0]), float(building_size[2])), _player_color(owner), 0.0)
		else:
			visual = BuildingVisualScript.new()
			visual.call("setup", type_id, building_def, _player_color(owner), GameData.palette_for(type_id))
		visual_root.add_child(visual)
		visual.position = entity.get("pos", Vector3.ZERO)
		BuildingPlateScript.add(visual, type_id, int(players.get(owner, {}).get("epoch", 1)))
		if not _is_barrier(type_id):
			visual.rotation.y = float(entity.get("yaw", 0.0))
	else:
		var unit_def: Dictionary = GameData.units.get(type_id, {})
		model_path = ModelVisualScript.unit_model(type_id, ModelVisualScript.is_woman(type_id, id))
		var look := _citizen_look(owner, id) if type_id in LIKE_CITIZENS else ""
		if look != "" and ResourceLoader.exists("res://assets/models/%s.gltf" % look):
			model_path = "res://assets/models/%s.gltf" % look
		if ResourceLoader.exists(model_path):
			# Modell ohne eigene Bewegung: statische Pose mit prozeduraler Lauf-/Arbeitsbewegung
			visual = ModelVisualScript.new()
			# men_-Modelle sind Figuren, alles andere Fahrzeuge, Schiffe und Flugzeuge
			var source := String(GameData.unit_models.get(type_id, [""])[0])
			var figure := source.begins_with("men_")
			visual.call("setup", model_path, "unit" if figure else "vehicle", 0.0 if figure else _vehicle_length(type_id, source), _player_color(owner), 0.0)
			if source.begins_with("air_"):
				var flies := float(unit_def.get("flight_time", 0.0)) > 0.0
				visual.call("set_altitude", CRUISE_HEIGHT if flies else (drone_sys.FLY_HEIGHT if unit_def.has("battery") else HELICOPTER_HEIGHT))
				# Flugzeuge haben Treibstoff, Hubschrauber nicht und stehen in der Luft
				visual.set("hover", float(unit_def.get("flight_time", 0.0)) <= 0.0)
			visual.call("apply_scale", ModelVisualScript.extra_scale(type_id, model_path))
			var own_figure := model_path.get_file().begins_with("soldier_")
			if figure and not own_figure and not type_id.contains("elephant") and not type_id.contains("chariot") and String(unit_def.get("role", "")) == "cavalry":
				var height := float(visual.call("model_height"))
				# Lanzenreiter bekommen mehr Hoehe, sonst schrumpft die Lanze das Pferd
				var limit := 4.4 if type_id in LANCERS else 3.5
				if height > limit:
					visual.call("apply_scale", limit / height)
			if String(unit_def.get("role", "")) == "naval":
				var tall := float(visual.call("model_height"))
				visual.set("floating", true)
				if model_path.begins_with("res://assets/ships/"):
					# Eigene und angepasste Rümpfe haben ihre Wasserlinie bereits auf y = 0.
					visual.set_meta("dive_depth", tall * 0.72)
				else:
					visual.call("set_altitude", -tall * (0.38 if type_id in SUBMARINES else 0.1))
					visual.set_meta("dive_depth", tall * 0.3)
				if type_id in SUBMARINES:
					effect_sys._add_sub_marker(visual, naval_sys._ship_length(type_id), _player_color(owner))
				effect_sys._add_wake(visual, naval_sys._ship_length(type_id))
			visual.set("mounted", String(unit_def.get("role", "")) == "cavalry" and not own_figure)  # neue Reiter haben eigene Angriffe
		else:
			visual = UnitVisualScript.new()
			visual.call("setup", type_id, unit_def, _player_color(owner))
		visual_root.add_child(visual)
		visual.position = entity.get("pos", Vector3.ZERO)
		if type_id == "geologist":
			var pack := ModelVisualScript.new()
			pack.setup("res://assets/vehicles/gepaeck_geologe.glb", "cargo", 10.0, _player_color(owner), 0.0)
			pack.name = "Gepaeck"
			visual.add_child(pack)
		if type_id in LIKE_CITIZENS and visual.has_method("add_variant"):
			for task in ModelVisualScript.CITIZEN_TASKS:
				visual.call("add_variant", task, "res://assets/models/%s_%s.gltf" % [look if look != "" else "citizen", task])

	var radius := 0.8
	if kind == "building":
		var size: Array = GameData.buildings.get(type_id, {}).get("size", [4.0, 3.0, 4.0])
		radius = maxf(float(size[0]), float(size[2])) * 0.5 + 0.35
		visual.call("set_progress", float(entity.get("build_progress", 1.0)))

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius
	torus.outer_radius = radius + 0.14
	ring.mesh = torus
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = Color(1.0, 0.9, 0.25)
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = ring_material
	ring.position.y = 0.08
	ring.visible = false
	visual.add_child(ring)

	var bar_height := 2.5
	var lift = visual.get("altitude")
	if lift != null:
		bar_height += float(lift)
	if kind == "building":
		var size_bar: Array = GameData.buildings.get(type_id, {}).get("size", [4.0, 3.0, 4.0])
		bar_height = float(size_bar[1]) + 0.9
	var bar_root := Node3D.new()
	bar_root.position = Vector3(0.0, bar_height, 0.0)
	visual.add_child(bar_root)
	var bg := MeshInstance3D.new()
	var bg_mesh := QuadMesh.new()
	bg_mesh.size = Vector2(1.25, 0.16)
	bg.mesh = bg_mesh
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.billboard_keep_scale = true
	bg_mat.no_depth_test = true
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.render_priority = 20
	bg_mat.albedo_color = Color(0.05, 0.05, 0.05, 0.9)
	bg.material_override = bg_mat
	bar_root.add_child(bg)
	var fg := MeshInstance3D.new()
	var fg_mesh := QuadMesh.new()
	fg_mesh.size = Vector2(1.15, 0.10)
	fg.mesh = fg_mesh
	var fg_mat := StandardMaterial3D.new()
	fg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fg_mat.billboard_keep_scale = true
	fg_mat.no_depth_test = true
	fg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fg_mat.render_priority = 21
	fg_mat.albedo_color = Color(0.25, 0.85, 0.25, 1.0)
	fg.material_override = fg_mat
	bar_root.add_child(fg)
	entity_visuals[id] = {
		"root": visual, "ring": ring, "visual": visual,
		"health_root": bar_root, "health_bg": bg, "health_fg": fg, "health_mat": fg_mat,
	}
	entity_visuals[id]["type"] = type_id
	if type_id in LIKE_CITIZENS:
		entity_visuals[id]["look"] = _citizen_look(owner, id)
	if type_id == "farm" and kind == "building":
		# Scheune klein in die Ecke, davor der Acker
		var barn: Node3D = visual.get("model_root")
		if barn != null:
			var small: Vector3 = visual.get("base_scale") * 0.42
			visual.set("base_scale", small)
			barn.scale = small
			barn.position += Vector3(2.2, 0.0, 2.2)
		_add_field(visual, owner)
	if kind == "building":
		entity_visuals[id]["model_path"] = model_path
		if _is_barrier(type_id):
			# Mauermodelle liegen entlang Z, die Spiellogik erwartet X
			visual.rotation.y = float(entity.get("yaw", 0.0)) + PI * 0.5
			_setup_barrier(id, entity, visual)
			var stretch := float(entity.get("stretch", 1.0))
			if stretch != 1.0 and visual.get("model_root") != null:
				var stretched: Vector3 = visual.get("base_scale") * Vector3(1.0, 1.0, stretch)
				visual.set("base_scale", stretched)
				(visual.get("model_root") as Node3D).scale = stretched
	if setup_done and fog != null and fog_enabled and entity_visuals.has(id):
		view_sys._apply_visibility(id, entity)


func _build_seek_grid() -> void:
	seek_grid.clear()
	building_crews.clear()
	hunted.clear()
	for id in entities:
		var entity: Dictionary = entities[id]
		# Gleich mit merken, wer wo baut oder sammelt: sonst sucht jede Baustelle in jedem Bild alle Einheiten ab
		match entity.get("state", ""):
			"build":
				var site := int(entity.get("target_id", 0))
				if building_crews.has(site):
					building_crews[site].append(id)
				else:
					building_crews[site] = [id]
			"to_node", "gather":
				hunted[int(entity.get("gather_node", 0))] = true
		var pos: Vector3 = entity["pos"]
		var cell := Vector2i(floori(pos.x / SEEK_CELL), floori(pos.z / SEEK_CELL))
		if not seek_grid.has(cell):
			seek_grid[cell] = {}
		var groups: Dictionary = seek_grid[cell]
		var owner := int(entity["owner"])
		if not groups.has(owner):
			groups[owner] = []
		groups[owner].append(id)


func _seek_candidates(center: Vector3, radius: float, skip_owner: Variant = null) -> Array:
	"""Eigene Truppen bei der Feindsuche schon zellenweise auslassen."""
	if seek_grid.is_empty():
		return entities.keys()
	var reach := ceili(radius / SEEK_CELL)
	var result: Array = []
	var middle := Vector2i(floori(center.x / SEEK_CELL), floori(center.z / SEEK_CELL))
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var groups: Dictionary = seek_grid.get(middle + Vector2i(dx, dz), {})
			for owner in groups:
				if owner != skip_owner and not (skip_owner != null and _is_ally(int(skip_owner), int(owner))):
					result.append_array(groups[owner])
	return result


func _scan_due(id: int, entity: Dictionary, delta: float) -> bool:
	var left := float(entity.get("scan_cd", float(id % 10) * SCAN_INTERVAL * 0.1)) - delta
	if left > 0.0:
		entity["scan_cd"] = left
		return false
	entity["scan_cd"] = SCAN_INTERVAL
	return true


func _simulate(delta: float) -> void:
	match_time += delta
	_build_seek_grid()
	drone_sys.begin()
	scout_sys.tick(delta)
	for entity in entities.values():
		if entity["type"] in ["jammer", "drone_station", "charging_pad"]:
			drone_sys.note(entity)
		if entity.has("runway_wait") and not flight_sys._landing_active(entity):
			var wait := float(entity["runway_wait"]) - delta
			if wait > 0.0:
				entity["runway_wait"] = wait
			else:
				entity.erase("runway_wait")
	var crowd := entities.size()
	crowd_stride = 4 if crowd > CROWD_QUARTER else (3 if crowd > CROWD_THIRD else (2 if crowd > CROWD_HALF else 1))
	crowd_phase = (crowd_phase + 1) % crowd_stride
	# Je langsamer die Bilder, desto kleiner muss der Sprung bleiben
	var long_step := minf(delta * float(crowd_stride), maxf(delta, 0.16))
	var dead: Array = []
	for id in entities.keys():
		if not entities.has(id):
			continue
		var entity: Dictionary = entities[id]
		if String(entity.get("kind", "")) == "unit":
			if crowd_stride == 1 or _is_plane(entity):
				_simulate_unit(id, entity, delta)
			elif int(id) % crowd_stride == crowd_phase:
				_simulate_unit(id, entity, long_step)
		else:
			_simulate_building(id, entity, delta, dead)
	var t_diag := Time.get_ticks_usec() if diag != null else 0
	combat_sys._resolve_hits(delta)
	if diag != null:
		diag.measure("Kampf", Time.get_ticks_usec() - t_diag)
		t_diag = Time.get_ticks_usec()
	separate_tick = (separate_tick + 1) % (maxi(2, crowd_stride) if entities.size() >= CROWD else 1)
	if separate_tick == 0:
		move_sys._separate_units(delta)
	move_sys._wander_animals(delta)
	economy_sys.support(delta)
	geology_sys.step(delta)
	oil_sys.step(delta)
	workshop_sys.step(delta)
	power_sys.step(delta)
	if diag != null:
		diag.measure("Bewegung", Time.get_ticks_usec() - t_diag)
		t_diag = Time.get_ticks_usec()
	for pid in players.keys():
		_simulate_player(int(pid), delta)
		if not bool(players[pid].get("ai", false)):
			continue
		_simulate_ai(int(pid), delta, true)
	if diag != null:
		diag.measure("KI", Time.get_ticks_usec() - t_diag)
	_collect_dead(dead)


const AIRPORT_SLOTS := 15
const ORBIT_RADIUS := 17.0
const PLANE_SPEED := 1.55
# Ueber allen Gebaeuden, damit die Wegplanung sie in der Luft nicht beachten muss
const CRUISE_HEIGHT := 16.0
const HELICOPTER_HEIGHT := 17.0
const BOMB_DROP_TIME := 0.9
# Drehrate in Bogenmass je Sekunde: schwere Maschinen fliegen weite Boegen
const TURN_RATES := {"fighter": 0.62, "bomber": 0.34, "atom": 0.30}
# Anflug: so weit vor der Bahn beginnt der gerade Endanflug
const APPROACH_LENGTH := 34.0
# Hoehe, auf die sich der Reiseflug bezieht (unabhaengig vom Gelaende, sonst ruckelt der Flug)
const AIR_BASE := 3.5
const AIR_CLASSES := ["fighter", "bomber", "atom"]
# Traeger nehmen nur Jaeger auf
const CARRIERS := ["enterprise_carrier", "supercarrier"]
const CARRIER_SLOTS := 10
const CARRIER_PLANES := ["corsair", "f_14", "carrier_fighter"]
const AIR_CLASS_NAMES := {"fighter": "Jäger", "bomber": "Bomber", "atom": "Atombomber"}
const BOMBERS := ["gotha", "he_111", "b_17", "b_2", "f_117", "stealth_bomber"]


func _is_plane(entity: Dictionary) -> bool:
	"""Starrfluegler mit begrenzter Flugzeit; Hubschrauber schweben und tanken nie."""
	var known: Variant = entity.get("plane")
	if known == null:
		known = float(GameData.units.get(String(entity.get("type", "")), {}).get("flight_time", 0.0)) > 0.0 and String(entity.get("role", "")) == "air"
		entity["plane"] = known
	return known


func _air_class(type_id: String) -> String:
	if float(GameData.units.get(type_id, {}).get("attack", 0.0)) >= 2000.0:
		return "atom"
	return "bomber" if type_id in BOMBERS else "fighter"


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_air.gd)
func _cruise_speed(entity: Dictionary) -> float:
	return flight_sys._cruise_speed(entity)

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_nachladen.gd)
func _flight_time(entity: Dictionary) -> float:
	return flight_sys._flight_time(entity)

func _is_airbase(entity: Dictionary) -> bool:
	if String(entity.get("type", "")) in CARRIERS:
		return true
	return entity.get("type") == "airport" and float(entity.get("build_progress", 1.0)) >= 1.0


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_air.gd, tests/t_flug.gd, tests/t_phase15.gd, tests/t_speicher.gd, tests/t_sync.gd)
func _park_plane(entity: Dictionary, airport_id: int) -> void:
	flight_sys._park_plane(entity, airport_id)

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_nachladen.gd)
func _launch(entity: Dictionary) -> void:
	flight_sys._launch(entity)

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_air.gd)
func _simulate_plane(id: int, entity: Dictionary, delta: float) -> void:
	flight_sys._simulate_plane(id, entity, delta)

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_air.gd, tests/t_flug.gd, tests/t_stress.gd)
func _land_planes(owner: int, ids: Array, airport_id: int) -> void:
	flight_sys._land_planes(owner, ids, airport_id)

@rpc("any_peer", "call_remote", "reliable")
func _request_land(ids: Array, airport_id: int) -> void:
	if Net.is_host:
		flight_sys._land_planes(Net.pid_of(multiplayer.get_remote_sender_id()), ids, airport_id)


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_stress.gd)
func _set_air_rally(owner: int, airport_id: int, air_class: String, point: Variant) -> void:
	flight_sys._set_air_rally(owner, airport_id, air_class, point)

@rpc("any_peer", "call_remote", "reliable")
func _request_air_rally(airport_id: int, air_class: String, point: Variant) -> void:
	if Net.is_host:
		flight_sys._set_air_rally(Net.pid_of(multiplayer.get_remote_sender_id()), airport_id, air_class, point)


func _order_air_rally(airport_id: int, air_class: String, point: Variant) -> void:
	if Net.is_host:
		flight_sys._set_air_rally(local_id, airport_id, air_class, point)
	else:
		_request_air_rally.rpc_id(1, airport_id, air_class, point)


func _selected_airbases() -> Array:
	"""Alle gewaehlten eigenen Flughaefen und Traeger (Strg/Opt+Zahl-Gruppe oder Rahmen)."""
	var result: Array = []
	for raw_id in selected:
		var id := int(raw_id)
		var entity: Dictionary = entities.get(id, {})
		if not entity.is_empty() and _is_airbase(entity) and int(entity.get("owner", -1)) == local_id:
			result.append(id)
	return result


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_stress.gd)
func _launch_all(owner: int, airport_id: int) -> void:
	flight_sys._launch_all(owner, airport_id)

@rpc("any_peer", "call_remote", "reliable")
func _request_launch(airport_id: int) -> void:
	if Net.is_host:
		flight_sys._launch_all(Net.pid_of(multiplayer.get_remote_sender_id()), airport_id)


func _on_launch_all() -> void:
	for airport in _selected_airbases():
		if Net.is_host:
			flight_sys._launch_all(local_id, airport)
		else:
			_request_launch.rpc_id(1, airport)


func _select_idle_aircraft() -> void:
	var idle := entities.keys().filter(func(i): return int(entities[i].get("owner", -1)) == local_id and _is_plane(entities[i]) and String(entities[i].get("state", "idle")) == "idle" and String(entities[i].get("air_state", "")) != "return")
	if idle.is_empty():
		_show_message(Loc.t("Keine freien Flugzeuge"))
		return
	for id in idle:
		entities[id]["grounded"] = false
		flight_sys._launch(entities[id])
	selected.assign(idle)
	_focus_selection()
	hud_sys._rebuild_commands(true)


func _simulate_unit(id: int, entity: Dictionary, delta: float) -> void:
	if _is_plane(entity):
		flight_sys._simulate_plane(id, entity, delta)
		return
	if drone_sys.is_drone(entity) and drone_sys.step(id, entity, delta):
		return
	entity["attack_cd"] = maxf(0.0, float(entity.get("attack_cd", 0.0)) - delta)
	entity["nuke_cd"] = maxf(0.0, float(entity.get("nuke_cd", 0.0)) - delta)
	var state := String(entity.get("state", "idle"))
	if String(entity.get("type", "")) in CARRIERS:
		economy_sys._process_queue(entity, delta)
	if bool(entity.get("unload_on_arrival", false)) and state != "move":
		entity["unload_on_arrival"] = false
		entity.erase("beach")
	match state:
		"guard":
			naval_sys._guard_step(entity, delta)
		"board":
			naval_sys._simulate_boarding(id, entity, delta)
		"fish", "fish_return":
			naval_sys._simulate_fishing(id, entity, delta)
		"idle":
			if geology_sys.is_geologist(entity):
				geology_sys.rest(entity)
			elif oil_sys.is_tanker(entity):
				oil_sys.rest(entity, delta)
			elif courier_sys.is_courier(entity):
				courier_sys.rest(entity, delta)
			elif String(entity.get("role", "")) not in ["citizen", "support"] and _scan_due(id, entity, delta):
				combat_sys._auto_attack(id, entity)
		"move":
			if move_sys._move_entity(id, entity, entity["target"], delta, 0.4):
				var waypoints: Array = entity.get("waypoints", [])
				if not waypoints.is_empty():
					var next_target: Vector3 = waypoints.pop_front()
					entity["waypoints"] = waypoints
					entity["target"] = next_target
					move_sys._start_path(entity, next_target)
				else:
					entity["state"] = "idle"
					if entity.erase("unload_on_arrival"):
						naval_sys._unload(int(entity.owner), id)
		"attack_move":
			# Waehrend der Bewegung alles Feindliche in Reichweite angreifen
			var scan_dead: Array = []
			var found_enemy := combat_sys._find_enemy(entity, combat_sys._acquire_range(entity), scan_dead) if _scan_due(id, entity, delta) else -1
			if found_enemy > 0:
				entity["resume_move"] = entity["target"]
				entity["state"] = "attack"
				entity["target_id"] = found_enemy
			elif move_sys._move_entity(id, entity, entity["target"], delta, 0.4):
				entity["state"] = "idle"
		"patrol":
			# Zwischen zwei Punkten pendeln und Feindliches angreifen
			var patrol_dead: Array = []
			var patrol_enemy := combat_sys._find_enemy(entity, combat_sys._acquire_range(entity), patrol_dead) if _scan_due(id, entity, delta) else -1
			if patrol_enemy > 0:
				entity["state"] = "attack"
				entity["target_id"] = patrol_enemy
			elif move_sys._move_entity(id, entity, entity["target"], delta, 0.4):
				var direction := int(entity.get("patrol_dir", 1))
				entity["patrol_dir"] = -direction
				var next_point: Vector3 = entity["patrol_a"] if direction > 0 else entity["patrol_b"]
				entity["target"] = next_point
				move_sys._start_path(entity, next_point)
		"explore":
			if not geology_sys.is_geologist(entity) or not geology_sys.on_the_way(entity):
				scout_sys.step(id, entity, delta)
		"survey":
			geology_sys.survey(entity, delta)
		"haul", "haul_home":
			oil_sys.haul(id, entity, delta)
		"ferry", "ferry_home":
			courier_sys.haul(id, entity, delta)
		"to_node":
			var node_id := int(entity.get("gather_node", 0))
			if not nodes.has(node_id):
				economy_sys._continue_gathering(id, entity)
				return
			var node: Dictionary = nodes[node_id]
			var work_distance := 5.5 if node.has("animal") and not node.has("dead") else (2.6 if node.has("workshop") else 2.0)
			var close_enough: bool = Vector2(entity["pos"].x - node["pos"].x, entity["pos"].z - node["pos"].z).length() <= work_distance
			if close_enough or move_sys._move_entity(id, entity, node["pos"], delta, work_distance):
				entity["path"] = []
				entity["state"] = "gather"
		"gather":
			# Zehnmal je Sekunde genuegt; die vergangene Zeit wird mitgezaehlt
			var worked := float(entity.get("worked", 0.0)) + delta
			if worked < 0.1:
				entity["worked"] = worked
			else:
				entity["worked"] = 0.0
				economy_sys._gather_resource(id, entity, worked)
		"to_drop":
			if move_sys._move_entity(id, entity, entity["target"], delta, 3.0):
				economy_sys._deposit(entity)
		"to_build":
			var site: Dictionary = entities.get(int(entity.get("target_id", 0)), {})
			var reach := 3.2 if site.is_empty() else _footprint_radius(site) + 1.2
			if move_sys._move_entity(id, entity, entity["target"], delta, reach):
				entity["state"] = "build"
		"build":
			var building_id := int(entity.get("target_id", 0))
			var building: Dictionary = entities.get(building_id, {})
			if building.is_empty() or not _needs_work(building):
				_next_building_site(id, entity)
		"attack":
			combat_sys._attack_state(id, entity, delta)


func _simulate_building(id: int, entity: Dictionary, delta: float, dead: Array) -> void:
	if _needs_work(entity):
		var helpers := _builders_at(id, entity)
		if not helpers.is_empty():
			var def: Dictionary = GameData.buildings.get(String(entity["type"]), {})
			var build_time := maxf(1.0, float(def.get("build_time", 25.0))) * (1.0 - _civ_bonus(int(entity["owner"]), String(entity["type"]), "build_time"))
			var power := (1.0 + 0.55 * float(helpers.size() - 1)) * (1.0 + economy_sys.effect(int(entity["owner"]), "build_speed"))
			power *= economy_sys.work_factor(entities[helpers[0]])
			entity["dust_time"] = float(entity.get("dust_time", 0.0)) - delta
			if float(entity["dust_time"]) <= 0.0:
				entity["dust_time"] = 0.7
				var helper: Dictionary = entities[helpers[rng.randi() % helpers.size()]]
				var side: Vector3 = (helper["pos"] - entity["pos"]).normalized()
				effect_sys._spawn_effect("dust", entity["pos"] + side * _footprint_radius(entity), 1.0)
				if int(entity["owner"]) == local_id:
					_work_sound("build", entity["pos"], -12.0)
			if float(entity.get("build_progress", 1.0)) >= 1.0:
				# Reparatur: in der halben Bauzeit von 0 auf voll
				entity["repair"] = float(entity.get("repair", 0.0)) + float(entity["max_hp"]) * delta * power / (build_time * 0.5)
				var healed := int(entity["repair"])
				entity["repair"] = float(entity["repair"]) - healed
				entity["hp"] = mini(int(entity["max_hp"]), int(entity["hp"]) + healed)
			else:
				entity["build_progress"] = minf(1.0, float(entity["build_progress"]) + delta * power / build_time)
				var visual_entry: Dictionary = entity_visuals.get(id, {})
				if not visual_entry.is_empty():
					var visual_node: Node3D = visual_entry.get("visual")
					visual_node.call("set_progress", float(entity["build_progress"]))
				if float(entity["build_progress"]) >= 1.0:
					entity["hp"] = int(entity["max_hp"])
					if _is_barrier(String(entity["type"])):
						move_sys._evict_units(entity)
					elif String(entity["type"]) == "farm":
						_open_farm(entity)
					elif workshop_sys.is_workshop(entity):
						workshop_sys.open(entity)
					economy_sys._recalc_player(int(entity["owner"]))
					if int(entity["owner"]) == local_id:
						_show_message(Loc.t("msg_completed") % GameData.building_name(String(entity["type"])))
						AudioManager.play_ui("complete_" + String(entity["type"]), -2.0)
		if float(entity.get("build_progress", 1.0)) < 1.0:
			return

	economy_sys._process_queue(entity, delta)

	if int(entity.get("attack", 0)) > 0:
		entity["attack_cd"] = maxf(0.0, float(entity.get("attack_cd", 0.0)) - delta)
		if float(entity["attack_cd"]) <= 0.0:
			var target := combat_sys._find_enemy(entity, float(entity.get("range", 0.0)), dead)
			if target > 0:
				var laser: bool = entity["type"] == drone_sys.LASER
				if laser:
					combat_sys.shoot_beam(entity, entities[target])
				combat_sys._damage(entity, entities[target], dead)
				entity["attack_cd"] = _attack_period(entity, 0.7 if laser else 1.4)
			else:
				entity["attack_cd"] = SCAN_INTERVAL


# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/ai_player.gd)
func _queue_cost(entry: String, pid: int = -1) -> Dictionary:
	return economy_sys._queue_cost(entry, pid)

func _simulate_player(pid: int, delta: float) -> void:
	var player: Dictionary = players.get(pid, {})
	if player.is_empty():
		return


func _simulate_ai(pid: int, delta: float, spread: bool = false) -> void:
	if ai_player == null:
		ai_player = AiPlayerScript.new(self)
	ai_player.step(pid, delta, spread)


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_phase15.gd)
func _bomb_impact(source: Dictionary, point: Vector3, dead: Array) -> void:
	combat_sys._bomb_impact(source, point, dead)

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_air.gd)
func _resolve_hits(delta: float) -> void:
	combat_sys._resolve_hits(delta)

const MAX_SHOTS := 90
var flying_shots := 0
var shot_meshes: Dictionary = {}


@rpc("authority", "call_remote", "unreliable")
func _spawn_projectile_rpc(from: Vector3, to: Vector3, duration: float, weapon: String, track: int) -> void:
	if not setup_done:
		return
	combat_sys._spawn_projectile(from, to, duration, weapon, track)


const SUBMARINES := ["u_boat", "nautilus", "trident", "hunter_submarine", "missile_submarine"]
# Diese Einheiten spueren getauchte U-Boote auf und koennen sie bekaempfen
const SUB_HUNTERS := ["u_boat", "nautilus", "trident", "hunter_submarine", "missile_submarine", "frigate_world_war", "dardo_cruiser", "missile_frigate", "air_defense_cruiser", "sea_king", "submarine_hunter_helicopter"]
const SONAR_RANGE := 24.0
const FISH_SPOTS := 70
var fish_ids := {}


const TRANSPORTS := {"transport_raft": 8, "transport_copper": 12, "transport_bronze": 14, "transport_imperial": 18, "transport_atomic": 24, "heavy_transport_ship": 30,
	"helicopter_transport": 5, "heavy_transport_helicopter": 10}
# Transporthubschrauber: nehmen ueberall auf und setzen ueberall an Land ab
const AIR_TRANSPORTS := ["helicopter_transport", "heavy_transport_helicopter"]


# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/ai_player.gd)
func _is_air_transport(entity: Dictionary) -> bool:
	return naval_sys._is_air_transport(entity)

# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/ai_player.gd)
func _can_board(entity: Dictionary) -> bool:
	return naval_sys._can_board(entity)

func _order_board(ids: Array, ship_id: int) -> void:
	_play_order_sound(ids, "move")
	if Net.is_host:
		naval_sys._apply_board(local_id, ids, ship_id)
	else:
		_request_board.rpc_id(1, ids, ship_id)
	_show_message(Loc.t("Einsteigen"))


@rpc("any_peer", "call_remote", "reliable")
func _request_board(ids: Array, ship_id: int) -> void:
	if Net.is_host:
		naval_sys._apply_board(Net.pid_of(multiplayer.get_remote_sender_id()), ids, ship_id)


# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/ai_player.gd, tests/t_ground_fleet.gd, tests/t_heli.gd, tests/t_stress.gd)
func _apply_board(owner: int, ids: Array, ship_id: int) -> void:
	naval_sys._apply_board(owner, ids, ship_id)

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_island.gd)
func _landing_spot(ship: Dictionary) -> Variant:
	return naval_sys._landing_spot(ship)

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_phase15.gd, tests/t_stress.gd)
func _unload(owner: int, ship_id: int) -> void:
	naval_sys._unload(owner, ship_id)

@rpc("any_peer", "call_remote", "reliable")
func _request_unload(ids: Array, point: Variant) -> void:
	if Net.is_host:
		naval_sys._apply_unload(Net.pid_of(multiplayer.get_remote_sender_id()), ids, point)


# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/ai_player.gd, tests/t_ground_fleet.gd, tests/t_heli.gd, tests/t_stress.gd)
func _apply_unload(owner: int, ids: Array, point: Variant) -> void:
	naval_sys._apply_unload(owner, ids, point)

func _order_unload(point: Variant) -> void:
	if Net.is_host:
		naval_sys._apply_unload(local_id, selected.duplicate(), point)
	else:
		_request_unload.rpc_id(1, selected.duplicate(), point)


func _on_unload() -> void:
	_order_unload(null)


@rpc("any_peer", "call_remote", "reliable")
func _request_guard(ids: Array, flagship: int) -> void:
	if Net.is_host:
		naval_sys._guard_fleet(Net.pid_of(multiplayer.get_remote_sender_id()), ids, flagship)


func _is_hidden_from(viewer: int, entity: Dictionary) -> bool:
	"""Getauchte U-Boote sieht der Gegner nur mit einem Sonar-Traeger in der Naehe."""
	if not bool(entity.get("submerged", false)) or _is_ally(viewer, int(entity.get("owner", -1))):
		return false
	for other in entities.values():
		if _is_ally(viewer, int(other.get("owner", -1))) and String(other.get("type", "")) in SUB_HUNTERS and other.get("hp", 0) > 0 and not _plane_off_field(other) and other["pos"].distance_to(entity["pos"]) < SONAR_RANGE:
			return false
	return true


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_stress.gd)
func _toggle_dive(owner: int, ids: Array) -> void:
	naval_sys._toggle_dive(owner, ids)

@rpc("any_peer", "call_remote", "reliable")
func _request_dive(ids: Array) -> void:
	if Net.is_host:
		naval_sys._toggle_dive(Net.pid_of(multiplayer.get_remote_sender_id()), ids)


func _on_dive() -> void:
	if Net.is_host:
		naval_sys._toggle_dive(local_id, selected.duplicate())
	else:
		_request_dive.rpc_id(1, selected.duplicate())
	_show_message(Loc.t("U-Boote: Tauchen / Auftauchen"))


func _plane_off_field(entity: Dictionary) -> bool:
	var mode := String(entity.get("air_state", ""))
	return mode == "hangar" or (mode == "takeoff" and float(entity.get("air_time", 0.0)) < 0.0)


func _is_ally(a: int, b: int) -> bool:
	"""Gleicher Spieler oder gleiches Team (siehe teams.gd)."""
	return a == b or Teams.are_allies(players, a, b)


func _is_enemy(a: int, b: int) -> bool:
	"""Verschiedene Spieler ohne gemeinsames Team; Tiere und Herrenloses (owner -1) zaehlen nicht."""
	return Teams.are_enemies(players, a, b)


func _is_active(pid: int) -> bool:
	"""Spieler noch im Spiel (nicht ausgeschieden)."""
	return Teams.is_active(players, pid)


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_air.gd, tests/t_ground_fleet.gd, tests/t_phase15.gd)
func _can_attack_target(attacker: Dictionary, target: Dictionary) -> bool:
	return combat_sys._can_attack_target(attacker, target)

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_phase15.gd)
func _find_enemy(entity: Dictionary, max_range: float, dead: Array, units_only: bool = false) -> int:
	return combat_sys._find_enemy(entity, max_range, dead, units_only)

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_phase15.gd)
func _damage(attacker: Dictionary, target: Dictionary, dead: Array) -> void:
	combat_sys._damage(attacker, target, dead)

# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/combat_rules.gd)
func _apply_hit(attacker: Dictionary, target: Dictionary, falloff: float, dead: Array) -> void:
	combat_sys._apply_hit(attacker, target, falloff, dead)

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_phase15.gd)
func _apply_splash_damage(attacker: Dictionary, primary: Dictionary, radius: float, dead: Array) -> void:
	combat_sys._apply_splash_damage(attacker, primary, radius, dead)

# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/ai_player.gd)
func _damage_multiplier(weapon: String, target_role: String) -> float:
	return combat_sys._damage_multiplier(weapon, target_role)

func _collect_dead(dead: Array, spawn_effects: bool = true) -> void:
	for raw_id in dead:
		var id := int(raw_id)
		if not entities.has(id):
			continue
		var entity: Dictionary = entities[id]
		var owner := int(entity.get("owner", -1))
		var death_position: Vector3 = entity["pos"]
		var death_kind := String(entity.get("kind", "unit"))
		if int(entity.get("farm_node", 0)) > 0:
			economy_sys._remove_node(int(entity["farm_node"]))
		if death_kind == "building" and navigation != null:
			if _is_barrier(String(entity.get("type", ""))):
				_block_barrier(entity, false)
			else:
				navigation.set_blocked_rect(death_position, _extent(String(entity.get("type", "")), float(entity.get("yaw", 0.0))) * 2.0, false)
		var living := death_kind == "unit" and String(entity.get("role", "")) in ["infantry", "ranged", "cavalry", "citizen", "support"]
		entities.erase(id)
		if not living:
			if owner == local_id or (fog != null and fog.is_cell_visible(death_position)):
				# Holzschiffe und Katapulte bersten, Fahrzeuge und Maschinen explodieren
				var wooden := int(GameData.units.get(String(entity.get("type", "")), {}).get("epoch", 1)) <= 6
				AudioManager.play_3d("collapse" if death_kind == "building" else "drone_crash" if drone_sys.is_drone(entity) else ("siege" if wooden else "explosion"), death_position, -4.0)
			if spawn_effects and _is_plane(entity):
				effect_sys._falling_plane(id, entity)
			elif spawn_effects:
				if entity.get("role") == "naval":
					effect_sys._sink_ship(id)
				effect_sys._spawn_effect("building" if death_kind == "building" else "unit", death_position, 1.0)
		if living and (owner == local_id or (fog != null and fog.is_cell_visible(death_position))):
			AudioManager.play_3d("death", death_position, -3.0)
		if entity_visuals.has(id) and living and effect_sys._leave_corpse(id):
			pass
		elif entity_visuals.has(id):
			var visual: Dictionary = entity_visuals[id]
			var root: Node3D = visual["root"]
			root.queue_free()
			var foundation: Node3D = visual.get("foundation")
			if foundation != null and is_instance_valid(foundation):
				foundation.queue_free()
			entity_visuals.erase(id)
		if selected.has(id):
			selected.erase(id)
		if players.has(owner):
			economy_sys._recalc_player(owner)


func _surface_height(entity: Dictionary, x: float, z: float) -> float:
	var height := _terrain_height(x, z)
	return SEA_LEVEL if String(entity.get("role", "")) == "naval" else height


func _face_task(body: Node3D, entity: Dictionary, state: String) -> void:
	"""Dreht stehende Einheiten zu dem, woran sie arbeiten oder wen sie angreifen."""
	var focus: Dictionary = {}
	if state == "gather":
		focus = nodes.get(int(entity.get("gather_node", 0)), {})
	elif state in ["attack", "build"]:
		focus = entities.get(int(entity.get("target_id", 0)), {})
	if not focus.is_empty():
		var direction: Vector3 = focus["pos"] - body.position
		direction.y = 0.0
		_face_direction(body, direction)


func _scaffold_size(entity: Dictionary) -> float:
	"""Quadratisches Geruest: bei langen Gebaeuden (Flughafen 11 x 28) nicht nach der langen Seite richten."""
	var size: Array = GameData.buildings.get(String(entity.get("type", "")), {}).get("size", [4.0, 3.0, 4.0])
	var longer := maxf(float(size[0]), float(size[2]))
	var shorter := minf(float(size[0]), float(size[2]))
	return minf(longer, shorter * 1.3) * 1.05


func _footprint_radius(entity: Dictionary) -> float:
	var size: Array = GameData.buildings.get(String(entity.get("type", "")), {}).get("size", [4.0, 3.0, 4.0])
	return maxf(float(size[0]), float(size[2])) * 0.5


func _face_direction(root: Node3D, direction: Vector3) -> void:
	"""Dreht die Einheit weich in die Laufrichtung."""
	if direction.length() < 0.01:
		return
	var target_yaw := atan2(direction.x, direction.z)
	root.rotation.y = lerp_angle(root.rotation.y, target_yaw, 0.22)


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_neu.gd, tests/t_shot.gd)
func _remove_node(id: int) -> void:
	economy_sys._remove_node(id)

func _player_center(pid: int) -> Vector3:
	for id in entities.keys():
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) == pid and String(entity.get("type", "")) in ["settlement", "town_center", "capitol"]:
			return entity["pos"]
	return Vector3.ZERO


func _count_role(pid: int, role: String) -> int:
	var count := 0
	for id in entities.keys():
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) == pid and String(entity.get("role", "")) == role:
			count += 1
	return count


func _count_type(pid: int, type_id: String) -> int:
	var count := 0
	for id in entities.keys():
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) == pid and String(entity.get("type", "")) == type_id:
			count += 1
	return count


func _count_units(pid: int) -> int:
	var count := 0
	for id in entities.keys():
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) == pid and String(entity.get("kind", "")) == "unit":
			count += 1
	return count


func _military_count(pid: int) -> int:
	var count := 0
	for id in entities.keys():
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) != pid:
			continue
		if String(entity.get("kind", "")) != "unit":
			continue
		if String(entity.get("role", "")) in ["citizen", "support"]:
			continue
		count += 1
	return count


func _nearest_node(position: Vector3) -> int:
	var best := -1
	var best_distance := 1.0e9
	for id in nodes.keys():
		if String(nodes[id].get("kind", "")) in ["fish", "sign"] or nodes[id].has("farm"):
			continue
		var node: Dictionary = nodes[id]
		if float(node.get("amount", 0.0)) <= 0.0:
			continue
		var d: float = position.distance_to(node["pos"])
		if d < best_distance:
			best_distance = d
			best = id
	return best


func _nearest_enemy_building(pid: int) -> int:
	var best := 0
	var best_distance := 1.0e9
	var center := _player_center(pid)
	for id in entities.keys():
		var entity: Dictionary = entities[id]
		var owner := int(entity.get("owner", -1))
		# Nur Gebaeude aktiver Gegner, nie Verbuendete, Herrenloses oder schon Zerstoertes
		if String(entity.get("kind", "")) != "building" or int(entity.get("hp", 0)) <= 0:
			continue
		if not _is_enemy(pid, owner) or not _is_active(owner):
			continue
		var d: float = center.distance_to(entity["pos"])
		# Mauern und Aecker nur, wenn sonst nichts bleibt
		if String(entity.get("type", "")) in ["wall", "gate", "farm"]:
			d += 400.0
		if d < best_distance:
			best_distance = d
			best = id
	return best


func _first_unit_for_role(role: String, epoch: int) -> String:
	for id in GameData.units.keys():
		var unit: Dictionary = GameData.units[id]
		if String(unit.get("role", "")) == role and int(unit.get("epoch", 1)) <= epoch:
			return String(id)
	return ""


func _find_building(pid: int, types: Array) -> int:
	for id in entities.keys():
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) != pid:
			continue
		if String(entity.get("kind", "")) != "building":
			continue
		if float(entity.get("build_progress", 1.0)) < 1.0:
			continue
		if types.has(String(entity.get("type", ""))):
			return int(id)
	return 0


# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/ai_player.gd)
func _can_afford(pid: int, cost: Dictionary) -> bool:
	return economy_sys._can_afford(pid, cost)

# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/ai_player.gd)
func _has_pop_space(pid: int, amount: int) -> bool:
	return economy_sys._has_pop_space(pid, amount)

# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/ai_player.gd, tests/t_phase2.gd, tests/t_play.gd, tests/t_speicher.gd, tests/t_stress.gd)
func _train(pid: int, building_id: int, unit_type: String) -> bool:
	return economy_sys._train(pid, building_id, unit_type)

# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/ai_player.gd, tests/t_phase2.gd, tests/t_stress.gd)
func _research(pid: int, building_id: int, tech_id: String) -> bool:
	return economy_sys._research(pid, building_id, tech_id)

# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/ai_player.gd, tests/t_phase2.gd, tests/t_play.gd, tests/t_stress.gd, tests/t_todo.gd)
func _advance_epoch(pid: int, building_id: int) -> bool:
	return economy_sys._advance_epoch(pid, building_id)

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_neu.gd, tests/t_phase2.gd, tests/t_shot.gd, tests/t_stress.gd)
func _set_rally(pid: int, building_id: int, point: Vector3, resource_id: int) -> void:
	economy_sys._set_rally(pid, building_id, point, resource_id)

@rpc("any_peer", "call_remote", "reliable")
func _request_rally(building_id: int, point: Vector3, resource_id: int) -> void:
	if Net.is_host:
		economy_sys._set_rally(Net.pid_of(multiplayer.get_remote_sender_id()), building_id, point, resource_id)


func _nearest_water(from: Vector3) -> Vector3:
	for radius in range(0, 150, 2):
		for k in range(maxi(1, radius * 2)):
			var angle := TAU * float(k) / float(maxi(1, radius * 2))
			var point := from + Vector3(cos(angle), 0.0, sin(angle)) * float(radius)
			if _terrain_height(point.x, point.z) < SEA_LEVEL - 0.4:
				return point
	return from


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_stress.gd)
func _cancel_queue(pid: int, building_id: int, index: int) -> void:
	economy_sys._cancel_queue(pid, building_id, index)

@rpc("any_peer", "call_remote", "reliable")
func _request_cancel(building_id: int, index: int) -> void:
	if Net.is_host:
		economy_sys._cancel_queue(Net.pid_of(multiplayer.get_remote_sender_id()), building_id, index)


func _on_cancel_queue(building_id: int, index: int) -> void:
	AudioManager.play_ui("click")
	if Net.is_host:
		economy_sys._cancel_queue(local_id, building_id, index)
	else:
		_request_cancel.rpc_id(1, building_id, index)


@rpc("any_peer", "call_remote", "reliable")
func _request_train(building_id: int, unit_type: String) -> void:
	if not Net.is_host:
		return
	economy_sys._train(Net.pid_of(multiplayer.get_remote_sender_id()), building_id, unit_type)


@rpc("any_peer", "call_remote", "reliable")
func _request_research(building_id: int, tech_id: String) -> void:
	if not Net.is_host:
		return
	economy_sys._research(Net.pid_of(multiplayer.get_remote_sender_id()), building_id, tech_id)


@rpc("any_peer", "call_remote", "reliable")
func _request_epoch(building_id: int) -> void:
	if not Net.is_host:
		return
	economy_sys._advance_epoch(Net.pid_of(multiplayer.get_remote_sender_id()), building_id)


@rpc("any_peer", "call_remote", "reliable")
func _request_stop(ids: Array) -> void:
	if not Net.is_host:
		return
	_apply_stop(Net.pid_of(multiplayer.get_remote_sender_id()), ids)


func _apply_stop(owner: int, ids: Array) -> void:
	for raw_id in workshop_sys.release(owner, ids):
		var entity: Dictionary = entities.get(int(raw_id), {})
		if int(entity.get("owner", -1)) != owner:
			continue
		entity["state"] = "idle"
		entity["target_id"] = 0
		entity["gather_node"] = 0
		# Ein angehaltener Geologe faengt nicht gleich wieder an
		entity["surveyed"] = entity["pos"]
		entity["halt"] = true
		if _is_plane(entity):
			_clear_wing(entity)
			entity["rally_patrol"] = false
			entity["grounded"] = true
			entity["hold"] = true
			entity.erase("resume_move")
			entity.erase("patrol_a")
			entity["waypoints"] = []
			if entity.get("air_state") == "fly":
				entity["orbit"] = entity["pos"]


func _forget_client(peer: int) -> void:
	world_clients.erase(peer)


@rpc("any_peer", "call_remote", "reliable")
func _request_full_state() -> void:
	if not Net.is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	# Erst antworten, wenn die Welt fertig aufgebaut (und ein Spielstand eingesetzt) ist
	while not setup_done:
		await get_tree().process_frame
	# Erst die fertig aufgebaute Welt kann Nachrichten an Main/World empfangen.
	if not Net.in_lan() or not multiplayer.get_peers().has(sender):
		return
	var seat: Dictionary = Net.peers.get(Net.pid_of(sender), {})
	if seat.is_empty() or seat.get("ai", false):
		return
	_send_full_state.rpc_id(sender, nodes, entities, players)
	world_clients[sender] = true
	# Einmalige Ereignisse waehrend der Trennung nach dem Weltzustand nachreichen.
	if game_over:
		_game_result_rpc.rpc_id(sender, game_result)
		return
	var pid := Net.pid_of(sender)
	if players.has(pid) and not Teams.is_active(players, pid):
		var fights := false
		for ally in Teams.allies_of(players, pid):
			if Teams.is_active(players, int(ally)):
				fights = true
				break
		_player_out_rpc.rpc_id(sender, pid, fights, players[pid])
	if net_paused:
		_net_pause_rpc.rpc_id(sender, true, pause_label.text)


@rpc("any_peer", "call_remote", "reliable")
func _client_ready_rpc() -> void:
	"""Mitspieler: Der ganze Stand ist uebernommen. Nach einem Wiedereinstieg geht die Partie dann weiter."""
	if Net.is_host and takeover != null:
		takeover.ready(Net.pid_of(multiplayer.get_remote_sender_id()))


@rpc("authority", "call_remote", "reliable")
func _send_full_state(full_nodes: Dictionary, full_entities: Dictionary, full_players: Dictionary) -> void:
	if _debug_log():
		print("FULL STATE received nodes=%d entities=%d" % [full_nodes.size(), full_entities.size()])
	nodes = full_nodes.duplicate(true)
	entities = full_entities.duplicate(true)
	players = full_players.duplicate(true)
	for id in node_visuals.keys():
		var visual: Dictionary = node_visuals[id]
		if is_instance_valid(visual["root"]):
			visual["root"].queue_free()
	node_visuals.clear()
	for id in nodes.keys():
		build_sys._create_node_visual(int(id), nodes[id])
	for id in entity_visuals.keys():
		var visual: Dictionary = entity_visuals[id]
		if is_instance_valid(visual["root"]):
			visual["root"].queue_free()
	entity_visuals.clear()
	for id in entities.keys():
		_create_entity_visual(int(id), entities[id])
	hud_sys._refresh_hud()
	hud_sys._rebuild_commands(true)
	full_state_msec = Time.get_ticks_msec()
	# Erst fertig melden, wenn auch das erste Bild steht
	for frame in 2:
		await get_tree().process_frame
	if Net.in_lan() and multiplayer.get_peers().has(1):
		_client_ready_rpc.rpc_id(1)


# Gast: Zeitpunkt (ms seit Programmstart), an dem der vollstaendige Zustand uebernommen wurde (Messung/Diagnose)
var full_state_msec := 0
const SNAP_BYTES := 1000
var snap_gen := 0


@rpc("authority", "call_remote", "unreliable")
func _sync_animals(positions: Dictionary, dead_ids: Array = []) -> void:
	if not setup_done:
		return
	for id in dead_ids:
		if nodes.has(int(id)):
			nodes[int(id)]["dead"] = true
	for id in positions.keys():
		if nodes.has(int(id)):
			nodes[int(id)]["pos"] = positions[id]


# Gastgeber: Objekte der letzten Momentaufnahme (fuer die gesicherte Entfernungsmeldung)
var broadcast_ids := {}
# Gast: gesichert gemeldete Entfernungen (Objekt -> Generation), damit verspaetete Teile sie nicht zurueckholen
var removed_at := {}


@rpc("authority", "call_remote", "reliable")
func _sync_removed(gen: int, ids: Array) -> void:
	if not setup_done:
		return
	for raw_id in ids:
		var id := int(raw_id)
		removed_at[id] = gen
		if entities.has(id):
			snap_sys._drop_synced_entity(id)
	if removed_at.size() > 4000:
		for id in removed_at.keys():
			if int(removed_at[id]) < gen - 200:
				removed_at.erase(id)
	hud_sys._refresh_hud()
	hud_sys._rebuild_commands()


# Stand der gerade zusammengesetzten Momentaufnahme (auf dem Gast)
var snap_seen_gen := -1
var snap_got := {}
var snap_ids := {}


@rpc("authority", "call_remote", "unreliable")
func _sync_state(gen: int, index: int, total: int, snap: Dictionary) -> void:
	if not setup_done or gen < snap_seen_gen:
		return
	if gen > snap_seen_gen:
		snap_seen_gen = gen
		snap_got.clear()
		snap_ids.clear()
	if snap_got.has(index):
		return
	snap_got[index] = true
	if _debug_log() and not debug_sync_printed and not snap.is_empty():
		debug_sync_printed = true
		print("SNAPSHOT received part=%d/%d entities=%d" % [index + 1, total, snap.size()])
	snap_sys._apply_snapshot_part(snap, gen)
	for raw_id in snap.keys():
		snap_ids[int(raw_id)] = true
	# Verschwundenes erst loeschen, wenn alle Teile da sind; sonst wuerde ein verlorenes Stueck Einheiten loeschen
	if snap_got.size() == total:
		snap_sys._finish_snapshot()


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_air.gd)
func _apply_snapshot_part(snap: Dictionary, gen: int = 0) -> void:
	snap_sys._apply_snapshot_part(snap, gen)

@rpc("authority", "call_remote", "unreliable")
func _sync_player(pid: int, data: Dictionary, gen: int = 0) -> void:
	if not setup_done:
		return
	players[pid] = data
	if SyncCheck.enabled():
		# Spielerwerte derselben Generation vollstaendig? Dann wie beim Gastgeber protokollieren
		sync_player_gen[pid] = gen
		# Erst vergleichen, wenn alle Spieler der Partie bekannt sind (gleich nach dem Start kennt der Gast nur sich)
		var expected := maxi(players.size(), (config.get("peers", {}) as Dictionary).size())
		if sync_player_gen.size() >= expected and sync_player_gen.values().all(func(g): return int(g) == gen):
			SyncCheck.log_players("G", gen, players)


var sync_player_gen := {}


@rpc("authority", "call_remote", "reliable")
func _sync_new_node(id: int, node: Dictionary) -> void:
	"""Gast: waehrend der Partie entstandenes Vorkommen (Hof, Betrieb, gepflanzter Baum)."""
	if not setup_done or nodes.has(id) or removed_nodes.has(id):
		return
	nodes[id] = node
	build_sys._create_node_visual(id, node)


@rpc("any_peer", "call_remote", "reliable")
func _request_workshop(id: int) -> void:
	if Net.is_host:
		workshop_sys.toggle(Net.pid_of(multiplayer.get_remote_sender_id()), id)


@rpc("any_peer", "call_remote", "reliable")
func _request_ore(id: int) -> void:
	if Net.is_host:
		workshop_sys.change_ore(Net.pid_of(multiplayer.get_remote_sender_id()), id)


func _on_ore() -> void:
	for id in selected:
		if Net.is_host:
			workshop_sys.change_ore(local_id, int(id))
		else:
			_request_ore.rpc_id(1, int(id))


func _on_workshop() -> void:
	for id in selected:
		if Net.is_host:
			workshop_sys.toggle(local_id, int(id))
		else:
			_request_workshop.rpc_id(1, int(id))


@rpc("authority", "call_remote", "unreliable")
func _sync_nodes(amounts: Dictionary) -> void:
	if not setup_done:
		return
	for raw_id in amounts.keys():
		var id := int(raw_id)
		if nodes.has(id):
			nodes[id]["amount"] = int(amounts[raw_id])
			if int(amounts[raw_id]) <= 0:
				economy_sys._remove_node(id)


# Uebergang fuer Aufrufer ausserhalb der Welt (scripts/game/save_game.gd)
func _update_prop_visibility() -> void:
	view_sys._update_prop_visibility()

func _in_fog(point: Vector3) -> bool:
	return fog_enabled and fog != null and not fog.is_cell_visible(point)


const RESOURCE_NAMES := {"food": "Nahrung", "wood": "Holz", "planks": "Bretter", "gold": "Gold", "stone": "Stein", "iron": "Eisen", "coal": "Kohle", "metal": "Metall", "weapons": "Waffen", "bricks": "Ziegel", "oil": "Öl", "fuel": "Treibstoff", "bread": "Brot", "concrete": "Beton", "electronics": "Elektronik"}


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_stress.gd)
func _update_selection_rings() -> void:
	hud_sys._update_selection_rings()

# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_neu.gd, tests/t_stress.gd)
func _rebuild_commands(force: bool = false) -> void:
	hud_sys._rebuild_commands(force)

func _on_idle_worker() -> void:
	"""Waehlt den naechsten arbeitslosen Buerger des lokalen Spielers aus."""
	AudioManager.play_ui("click")
	var best := -1
	var best_distance := 1e9
	var center := _player_center(local_id)
	for raw_id in entities.keys():
		var id := int(raw_id)
		var entity: Dictionary = entities[id]
		if int(entity.get("owner", -1)) != local_id or String(entity.get("kind", "")) != "unit":
			continue
		if String(entity.get("role", "")) != "citizen":
			continue
		if String(entity.get("state", "idle")) != "idle":
			continue
		var d: float = entity["pos"].distance_to(center)
		if d < best_distance:
			best_distance = d
			best = id
	if best >= 0:
		selected.clear()
		selected.append(best)
		camera_rig.position = entities[best]["pos"]
		hud_sys._rebuild_commands(true)
		hud_sys._update_selection_rings()
	else:
		_show_message(Loc.t("msg_no_idle"))
		AudioManager.play_ui("alarm_noidle")


func _open_build() -> void:
	build_mode = ""
	build_menu = true
	tech_menu = false
	hud_sys._rebuild_commands(true)


func _cancel_menu() -> void:
	build_mode = ""
	build_menu = false
	tech_menu = false
	hud_sys._rebuild_commands(true)


func _close_tech() -> void:
	tech_menu = false
	hud_sys._rebuild_commands(true)


func _open_tech() -> void:
	tech_menu = true
	build_mode = ""
	build_menu = false
	hud_sys._rebuild_commands(true)


func _on_build_selected(type_id: String) -> void:
	build_mode = type_id
	build_menu = false
	tech_menu = false
	hud_sys._rebuild_commands(true)


func _least_busy_building() -> int:
	"""Von mehreren gleichen Gebaeuden das mit der kuerzesten Warteschlange."""
	var first := hud_sys._first_selected_building()
	if first <= 0:
		return 0
	var best := first
	for id in selected:
		var other: Dictionary = entities.get(id, {})
		if String(other.get("type", "")) != String(entities[first]["type"]) or float(other.get("build_progress", 1.0)) < 1.0:
			continue
		if other.get("queue", []).size() < entities[best].get("queue", []).size() or float(entities[best].get("build_progress", 1.0)) < 1.0:
			best = id
	return best


func _on_train(unit_type: String) -> void:
	var building_id := _least_busy_building()
	if building_id <= 0:
		return
	if Net.is_host:
		economy_sys._train(local_id, building_id, unit_type)
	else:
		_request_train.rpc_id(1, building_id, unit_type)
	hud_sys._rebuild_commands(true)


func _on_research(tech_id: String) -> void:
	var building_id := hud_sys._first_selected_building()
	if building_id <= 0:
		return
	if Net.is_host:
		economy_sys._research(local_id, building_id, tech_id)
	else:
		_request_research.rpc_id(1, building_id, tech_id)
	hud_sys._rebuild_commands(true)


func _on_epoch() -> void:
	var building_id := hud_sys._first_selected_building()
	if building_id <= 0:
		return
	if Net.is_host:
		economy_sys._advance_epoch(local_id, building_id)
	else:
		_request_epoch.rpc_id(1, building_id)
	hud_sys._rebuild_commands(true)


func _on_stop() -> void:
	if Net.is_host:
		_apply_stop(local_id, selected)
	else:
		_request_stop.rpc_id(1, selected.duplicate())
	hud_sys._rebuild_commands(true)


func _capture_screenshot() -> void:
	_capture_screenshot_to(ProjectSettings.globalize_path("res://screenshot.png"))


func _capture_screenshot_to(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(path)
	print("SCREENSHOT ", path)


func _debug_log() -> bool:
	var args := OS.get_cmdline_user_args()
	return args.has("--host-test") or args.has("--join-test") or args.has("--skirmish-test")


func _on_player_dropped(pid: int) -> void:
	# Net meldet den Ausfall vor dem peer_disconnected-Handler der Welt.
	# Keine Nachricht zur KI-Uebernahme mehr an die getrennte Verbindung schicken.
	var connected := multiplayer.get_peers()
	for peer in world_clients.keys():
		if not connected.has(peer):
			world_clients.erase(peer)
	if takeover != null:
		takeover.dropped(pid)


func _on_player_rejoined(pid: int) -> void:
	if takeover != null:
		takeover.rejoined(pid)


func _broadcast_notice(text: String) -> void:
	"""Meldung bei allen (Gastgeber zeigt sie selbst und schickt sie an alle Mitspieler)."""
	_show_message(text)
	if Net.in_lan() and Net.is_host:
		for recipient in world_clients:
			_notice_rpc.rpc_id(int(recipient), text)


@rpc("authority", "call_remote", "reliable")
func _notice_rpc(text: String) -> void:
	if not setup_done:
		deferred_notice = text
		return
	_show_message(text)


func _set_net_pause(on: bool, reason: String) -> void:
	"""Partie fuer alle anhalten oder fortsetzen (nur Gastgeber entscheidet)."""
	if not Net.is_host:
		return
	_apply_net_pause(on, reason)
	if Net.in_lan():
		for recipient in world_clients:
			_net_pause_rpc.rpc_id(int(recipient), on, reason)


@rpc("authority", "call_remote", "reliable")
func _net_pause_rpc(on: bool, reason: String) -> void:
	_apply_net_pause(on, reason)


func _apply_net_pause(on: bool, reason: String) -> void:
	net_paused = on
	if pause_label == null or not is_instance_valid(pause_label):
		var layer := CanvasLayer.new()
		layer.layer = 27
		add_child(layer)
		pause_label = Label.new()
		pause_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		pause_label.position = Vector2(-300, 60)
		pause_label.custom_minimum_size = Vector2(600, 0)
		pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pause_label.add_theme_font_size_override("font_size", 22)
		pause_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		layer.add_child(pause_label)
	pause_label.text = (reason if reason != "" else Loc.t("Partie angehalten.")) if on else ""


func _tell(pid: int, text: String, parts: Array = []) -> void:
	"""Gastgeber: Hinweis an einen Spieler, bei jedem in seiner Sprache."""
	if pid == local_id:
		_notice(text, parts)
	elif multiplayer.multiplayer_peer != null and Net.peer_of(pid) in world_clients:
		_notice.rpc_id(Net.peer_of(pid), text, parts)


@rpc("authority", "call_remote", "reliable")
func _notice(text: String, parts: Array) -> void:
	if not setup_done:
		return
	var words: Array = parts.map(func(part): return Loc.t(String(part)))
	if words.size() > 1 and text.count("%s") == 1:
		words = [", ".join(PackedStringArray(words))]
	_show_message(Loc.t(text) if words.is_empty() else Loc.t(text) % words)


func _show_message(text: String) -> void:
	message_label.text = text
	message_timer = 4.0


func _apply_visual_settings() -> void:
	if sun_light != null:
		view_sys._apply_detail()
	fog_enabled = bool(Settings.get_value("fog_of_war"))
	if fog != null:
		fog.visible = fog_enabled
		view_sys._update_prop_visibility()
	if not fog_enabled:
		for raw_id in entity_visuals.keys():
			var visual: Dictionary = entity_visuals[raw_id]
			var root: Node3D = visual["root"]
			root.visible = true


func _open_options() -> void:
	AudioManager.play_ui("click")
	var menu = OptionsMenuScript.new()
	menu.name = "OptionsMenu"
	hud_root.add_child(menu)


@rpc("authority", "call_remote", "unreliable")
func _effect_rpc(effect_kind: String, effect_position: Vector3, effect_scale: float) -> void:
	if not setup_done:
		return
	effect_sys._spawn_effect_local(effect_kind, effect_position, effect_scale)


# Uebergang fuer Aufrufer ausserhalb der Welt (tests/t_phase15.gd, tests/t_sync.gd)
func _nuclear_strike(strike_position: Vector3, owner: int, source_id: int) -> void:
	effect_sys._nuclear_strike(strike_position, owner, source_id)

func _def_of(entity: Dictionary) -> Dictionary:
	if String(entity.get("kind", "")) == "building":
		return GameData.buildings.get(String(entity.get("type", "")), {})
	return GameData.units.get(String(entity.get("type", "")), {})


func _work_sound(event: String, position: Vector3, volume_db: float) -> void:
	"""Abbau, Ablegen und Bauen hoert man nur, wenn die Stelle gerade im Bild ist."""
	if camera != null and camera.is_position_in_frustum(position + Vector3.UP):
		AudioManager.play_3d(event, position, volume_db)


func _vision_of(entity: Dictionary) -> float:
	var base := float(entity.get("vision", _def_of(entity).get("vision", 8.0)))
	var owner := int(entity.get("owner", -1))
	# Die weite Sicht von Tuermen und Festungen gilt erst, wenn sie fertig gebaut sind
	if String(entity.get("kind", "")) == "building" and float(entity.get("build_progress", 1.0)) < 1.0:
		return _footprint_radius(entity) + 5.0
	if String(entity.get("kind", "")) == "building":
		# Ein Gebaeude sieht mindestens ein Stueck ueber seine eigenen Mauern hinaus
		base = maxf(base, _footprint_radius(entity) + 5.0) + economy_sys.effect(owner, "building_los")
	return base


func _player_color(owner: int) -> Color:
	var peers: Dictionary = config.get("peers", {})
	var peer: Dictionary = peers.get(owner, {})
	var index := int(peer.get("color", owner - 1))
	return PLAYER_COLORS[index % PLAYER_COLORS.size()]


func _sorted_player_ids() -> Array:
	var peers: Dictionary = config.get("peers", {})
	var ids: Array = peers.keys()
	ids.sort()
	return ids


func _spawn_points() -> Array:
	var points: Array = []
	var count := maxi(1, _sorted_player_ids().size())
	for i in range(count):
		points.append(_player_spawn(i))
	return points


func _player_spawn(index: int) -> Vector3:
	if map_shape != null and index >= 0 and index < map_shape.starts.size():
		var point: Vector2 = map_shape.starts[index]
		return Vector3(point.x, _terrain_height(point.x, point.y), point.y)
	var count := maxi(1, _sorted_player_ids().size())
	var angle := TAU * float(index) / float(count)
	var radius := MAP_SIZE * 0.30
	var x := cos(angle) * radius
	var z := sin(angle) * radius
	return Vector3(x, _terrain_height(x, z), z)


func _terrain_height(x: float, z: float) -> float:
	if map_shape != null:
		return terrain_pads.apply(x, z, map_shape.height(x, z))
	# Jenseits der Kueste ist der Meeresboden flach: kein Rauschen noetig
	if maxf(absf(x), absf(z)) >= COAST_END:
		return terrain_pads.apply(x, z, -2.2)
	var base := noise.get_noise_2d(x, z) * 2.6
	base += detail_noise.get_noise_2d(x, z) * 0.7
	base += 2.4
	var shore := _shore_factor(x, z)
	return terrain_pads.apply(x, z, base * (1.0 - shore) - shore * 2.2)


func _shore_factor(x: float, z: float) -> float:
	"""0 im Landesinneren, 1 im offenen Meer."""
	if map_shape != null:
		return map_shape.water(x, z)
	var distance := maxf(absf(x), absf(z))
	return smoothstep(COAST_START, COAST_END, distance)


func _inland_factor(x: float, z: float) -> float:
	return 1.0 - _shore_factor(x, z)


func _ground_point(screen_pos: Vector2) -> Vector3:
	"""Schnittpunkt des Mausstrahls mit dem Gelaende (nicht mit einer Ebene)."""
	var from := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	if direction.y > -0.0001:
		return Vector3.ZERO
	var near := 0.0
	var far := 0.0
	while far < 900.0:
		far += 1.5
		var probe := from + direction * far
		if probe.y <= maxf(_terrain_height(probe.x, probe.z), SEA_LEVEL):
			break
		near = far
	for step in range(10):
		var middle := (near + far) * 0.5
		var probe := from + direction * middle
		if probe.y <= maxf(_terrain_height(probe.x, probe.z), SEA_LEVEL):
			far = middle
		else:
			near = middle
	var point := from + direction * far
	point.y = _terrain_height(point.x, point.z)
	return point




func _toggle_diagnose() -> void:
	"""Diagnoseanzeige ein/aus (F9). Ohne Anzeige wird nichts gemessen."""
	if diag != null:
		diag.queue_free()
		diag = null
		return
	diag = DiagnoseScript.new(self)
	add_child(diag)
