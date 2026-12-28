extends Node
# Ruckeln beim Start messen (python3 tests/run.py start): Dauer jedes Bildes vom Programmstart ueber Intro und
# Hauptmenue bis in die ersten Spielminuten. Laeuft als Autoload in der Arbeitskopie, mit eigenem Speicherordner.

const SPIKE := 40.0   # ms: ab hier ist ein Haenger zu sehen (mehr als zwei Bilder bei 60 Hz)

var last := 0
var drawn_from := 0
var drawn_to := 0
var phase := "start"
var rows := {}
var order: Array = []
var main: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	last = Time.get_ticks_usec()
	RenderingServer.frame_pre_draw.connect(func(): drawn_from = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func(): drawn_to = Time.get_ticks_usec())
	print("T Programmstart bis Autoloads fertig: %d ms" % Time.get_ticks_msec())
	_run()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - last) / 1000.0
	var script_ms := (drawn_from - last) / 1000.0
	var draw_ms := (drawn_to - drawn_from) / 1000.0
	last = now
	var key := phase
	if phase.begins_with("laden") and main != null and main.loading_notice != null and is_instance_valid(main.loading_notice) and main.loading_notice.step_label != null:
		key = phase + ": " + main.loading_notice.step_label.text
	if not rows.has(key):
		rows[key] = []
		order.append(key)
	rows[key].append(ms)
	if ms >= SPIKE and not phase.begins_with("laden"):
		print("T HAENGER %s: %.0f ms bei %.2f s (Spiellogik %.0f ms, Zeichnen %.0f ms)" % [key, ms, now / 1000000.0, script_ms, draw_ms])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _report() -> void:
	for key in order:
		var list: Array = rows[key].duplicate()
		list.sort()
		var total := 0.0
		for v in list:
			total += v
		var bad := list.filter(func(v): return v >= SPIKE).size()
		print("T PHASE %-55s Bilder=%4d Dauer=%6.1f s Median=%5.1f ms laengstes=%6.0f ms ueber %d ms=%d" % [key, list.size(), total / 1000.0, list[list.size() / 2], list[-1], SPIKE, bad])
	rows.clear()
	order.clear()


func _game(label: String, epoch: int) -> void:
	phase = "laden " + label
	Net.map_seed = 7
	Net.start_epoch = epoch
	Net.start_skirmish("Test", "germany", 0, 3, "normal")
	var old: Node = main.world
	while main.world == null or main.world == old or not main.world.setup_done:
		await get_tree().process_frame
	# Ab hier sieht der Spieler die Welt
	var built := Time.get_ticks_msec()
	while main.loading_notice != null:
		await get_tree().process_frame
	print("T Ladebildschirm steht noch %d ms nach dem Aufbau" % (Time.get_ticks_msec() - built))
	print("T Aufbau fertig bei %.2f s" % (Time.get_ticks_msec() / 1000.0))
	phase = label + " Sekunde 0-3"
	await _wait(3.0)
	phase = label + " Sekunde 3-13"
	await _wait(10.0)
	phase = label + " Kamerafahrt"
	var rig: Node3D = main.world.camera_rig
	var from := rig.position
	for spot in [Vector3.ZERO, Vector3(-from.x, 0, from.z), from]:
		var here := rig.position
		for i in 90:
			rig.position = here.lerp(spot, (i + 1) / 90.0)
			await get_tree().process_frame
	phase = label + " danach"
	await _wait(10.0)
	_report()


func _run() -> void:
	await get_tree().process_frame
	main = get_tree().root.get_node("Main") if get_tree().root.has_node("Main") else get_tree().current_scene
	await get_tree().process_frame
	phase = "Intro"
	var intro := main.get_node_or_null("Startintro")
	print("T Intro laeuft: ", intro != null, " ", main.get_children())
	await _wait(8.0)
	if intro != null and is_instance_valid(intro):
		phase = "Wechsel ins Hauptmenue"
		intro.emit_signal("completed")
	await _wait(3.0)
	phase = "Hauptmenue"
	await _wait(3.0)
	_report()
	await _game("Partie 1 Epoche 1", 1)
	await _game("Partie 2 Epoche 8", 8)
	print("T Fehler gesamt 0")
	get_tree().quit()
