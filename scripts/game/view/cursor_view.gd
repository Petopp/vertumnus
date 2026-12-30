extends RefCounted
# Mauszeiger: zeigt, was der naechste Klick bewirkt (faellen, abbauen, ernten, bauen, angreifen, gehen, geht nicht ...).
# Reihenfolge wie bei den Befehlen in world.gd (_context_order). Bilder: tools/mauszeiger.gd

const FOLDER := "res://assets/oberflaeche/mauszeiger/%s.png"
const PLAIN := "pfeil"
const EVERY := 0.12
## Womit ein Betrieb arbeitet; alles andere bekommt den Hammer
const TOOLS := {"wood": "axt", "stone": "hacke", "gold": "hacke", "iron": "hacke", "coal": "hacke", "oil": "hacke", "food": "sichel", "fish": "fisch"}

static var shown := ""

var w: GameWorld
var wait := 0.0


func _init(world: GameWorld) -> void:
	w = world


static func use(name: String) -> void:
	"""Auch fuer Menue und Lobby."""
	if name == shown or DisplayServer.get_name() == "headless" or not ResourceLoader.exists(FOLDER % name):
		return
	shown = name
	var picture: Texture2D = load(FOLDER % name)
	for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
		Input.set_custom_mouse_cursor(picture, shape, Vector2(1, 1))


static func release() -> void:
	"""Beim Beenden, sonst bleibt das Bild in der Grafik haengen."""
	if shown != "":
		shown = ""
		for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
			Input.set_custom_mouse_cursor(null, shape)


func update(delta: float) -> void:
	wait -= delta
	if wait > 0.0:
		return
	wait = EVERY
	use(wanted(w.get_viewport().get_mouse_position(), w.get_viewport().gui_get_hovered_control() != null))


func wanted(at: Vector2, over_panel: bool = false) -> String:
	if over_panel or w.paused or w.dragging:
		return PLAIN
	if w.build_mode != "":
		return "verboten" if w.ghost_blocked else "hammer"
	if w.attack_mode:
		return "schwerter"
	if w.patrol_mode or w.air_rally_mode != "":
		return "fahne"
	var mine: Array = w.selected.filter(func(id): return int(w.entities.get(id, {}).get("owner", -1)) == w.local_id)
	var units: Array = mine.filter(func(id): return String(w.entities[id].get("kind", "")) == "unit")
	if units.is_empty():
		return "lupe" if w._node_at(at, false, true) >= 0 and not w.sign_ids.is_empty() else PLAIN
	return _order(at, units)


func _order(at: Vector2, units: Array) -> String:
	var citizens: Array = units.filter(func(id): return String(w.entities[id].get("role", "")) == "citizen")
	var id := w._entity_at(at)
	var target: Dictionary = w.entities.get(id, {})
	var own := int(target.get("owner", -1)) == w.local_id
	if not target.is_empty() and not own and units.any(func(i): return w.combat_sys._can_attack_target(w.entities[i], target)):
		return "schwerter"
	if own and w.TRANSPORTS.has(String(target.get("type", ""))) and units.any(func(i): return w.naval_sys._can_board(w.entities[i])):
		return "steuerrad"
	if not citizens.is_empty():
		if w._site_at(at) >= 0 or own and String(target.get("kind", "")) == "building" and w._needs_work(target):
			return "hammer"
		var shop := w._workplace_at(at, String(target.get("kind", "")) != "unit")
		if shop >= 0:
			return _job(shop, citizens)
	var point := w._ground_point(at)
	var near := w._nodes_near(point.x, point.z, 7.0)
	var node: Dictionary = {} if near.is_empty() else w.nodes.get(w._node_at(at, true, false, near), {})
	var kind := String(node.get("kind", ""))
	if kind == "sign":
		return "lupe"
	if kind == "fish":
		if units.any(func(i): return w.naval_sys._is_fishing_boat(w.entities[i])):
			return "fisch"
	elif kind != "" and not citizens.is_empty():
		return "bogen" if node.has("animal") else TOOLS.get(String(node.get("resource", kind)), "sichel")
	if own:
		return PLAIN
	return "steuerrad" if units.all(func(i): return String(w.entities[i].get("role", "")) == "naval") else "stiefel"


func _job(shop: int, citizens: Array) -> String:
	var building: Dictionary = w.entities[shop]
	if w.workshop_sys.free_places(shop) <= 0 and not citizens.any(func(i): return w.workshop_sys.workplace(w.entities[i]) == shop):
		return "verboten"
	if building["type"] == "farm":
		return "sichel"
	return "hacke" if building["type"] in ["pit", "mine"] else TOOLS.get(String(w.workshop_sys.CAMPS.get(building["type"], "")), "hammer")
