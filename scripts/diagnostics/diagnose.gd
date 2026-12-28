extends CanvasLayer
# Version 0.1.5: leichtgewichtige Diagnose. Standardmaessig aus; an mit F9 oder Startparameter --diagnose.
# Ohne Anzeige kostet sie nichts (die Welt misst nur, wenn diese Ebene existiert und sichtbar ist).
# Protokoll: user://logs/diagnose.log, hoechstens 1 MB (danach wird die alte Datei zu diagnose.log.1).
# Keine persoenlichen Daten, keine Wiedereinstiegskennungen im Protokoll.

const LOG_PATH := "user://logs/diagnose.log"
const LOG_LIMIT := 1024 * 1024
const LEVELS := ["DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL"]

var w: Node3D
var label: Label
var sim_ms := 0.0
var sections := {}
var frame_ms: PackedFloat32Array = PackedFloat32Array()
var refresh := 0.0
var session := ""


func _init(world: Node3D) -> void:
	w = world
	layer = 50
	name = "Diagnose"
	session = "%x" % (Time.get_ticks_usec() & 0xffffff)


func _ready() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 120)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.62)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85))
	panel.add_child(label)
	add_child(panel)
	log_event("diagnose", "INFO", "Diagnose eingeschaltet")


func measure(section: String, usec: int) -> void:
	"""Von der Welt aufgerufen: Zeit eines Teilschritts in Mikrosekunden (gleitender Mittelwert)."""
	var ms := usec / 1000.0
	sections[section] = lerpf(float(sections.get(section, ms)), ms, 0.1)


func _process(delta: float) -> void:
	frame_ms.append(delta * 1000.0)
	if frame_ms.size() > 240:
		frame_ms = frame_ms.slice(frame_ms.size() - 240)
	refresh -= delta
	if refresh > 0.0 or not visible:
		return
	refresh = 0.5
	label.text = report_text()


func report_text() -> String:
	var sorted := Array(frame_ms)
	sorted.sort()
	var mean := 0.0
	for v in sorted:
		mean += v
	mean /= maxf(1.0, sorted.size())
	var p99: float = sorted[int(sorted.size() * 0.99)] if sorted.size() > 10 else mean
	var units := 0
	var buildings := 0
	for e in w.entities.values():
		if String(e.get("kind", "")) == "unit":
			units += 1
		else:
			buildings += 1
	var lines: Array = []
	lines.append("Vertumnus – Reiche im Wandel – Diagnose (F9)")
	lines.append("FPS %6.1f   Bild %5.1f ms   P99 %5.1f ms" % [Engine.get_frames_per_second(), mean, p99])
	for key in ["Simulation", "KI", "Kampf", "Bewegung", "Sicht", "Animation", "Netz", "HUD"]:
		if sections.has(key):
			lines.append("%-12s %6.2f ms" % [key, float(sections[key])])
	lines.append("Einheiten %d   Gebäude %d   Geschosse %d" % [units, buildings, w.pending_hits.size()])
	lines.append("Knoten %d   verwaist %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	lines.append("Speicher %.0f MB   Grafik %.0f MB   Zeichenaufrufe %d" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if Net.in_lan():
		lines.append("Netz %s   Mitspieler %d   Zustand Nr. %d" % ["Gastgeber" if Net.is_host else "Gast", w.world_clients.size() if Net.is_host else Net.peers.size(),
			int(w.snap_gen) if Net.is_host else int(w.snap_seen_gen)])
		var enet := w.multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if enet != null:
			var pings: Array = []
			for id in (w.world_clients.keys() if Net.is_host else [1]):
				var link := enet.get_peer(int(id))
				if link != null:
					pings.append(int(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)))
			lines.append("Laufzeit %s ms" % str(pings))
	else:
		lines.append("Netz: Einzelspiel")
	return "\n".join(lines)


static func log_event(module: String, level: String, text: String) -> void:
	"""[Zeit] [Modul] [Stufe] Text – begrenzte Datei unter user://logs/."""
	if level not in LEVELS:
		level = "INFO"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://logs"))
	var path := LOG_PATH
	if FileAccess.file_exists(path):
		var size := FileAccess.open(path, FileAccess.READ).get_length()
		if size > LOG_LIMIT:
			DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".1"))
	var file := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line("[%s] [%s] [%s] %s" % [Time.get_datetime_string_from_system(false, true), module, level, text])
	file.close()
