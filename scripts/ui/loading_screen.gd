extends CanvasLayer

## Ladebildschirm mit eigenem Hintergrund, Balken und Hinweis. Der Kartenaufbau laeuft in Schritten,
## zwischen denen jeweils ein Bild gezeichnet wird.

const UiSkin := preload("res://scripts/ui/ui_skin.gd")
const BackdropScript := preload("res://scripts/ui/backdrop.gd")

var TIPS := [
	Loc.t("Rechtsklick auf die Übersichtskarte schickt die Auswahl dorthin."),
	Loc.t("G: Einheiten halten ihre Stellung und laufen niemandem nach."),
	Loc.t("R dreht ein Gebäude vor dem Bauen, Umschalt+R in die andere Richtung."),
	Loc.t("Rücktaste springt zum Ort des letzten Angriffs."),
	Loc.t("Mauern schützen, Tore lassen die eigenen Truppen durch."),
	Loc.t("Jedes Volk hat eigene Stärken – ein Blick auf den Hinweis in der Auswahl lohnt sich."),
	Loc.t("Wer zuerst die nächste Epoche erreicht, bekommt bessere Einheiten."),
	Loc.t("F: Angriffsbewegung. Die Einheiten greifen alles an, was ihnen unterwegs begegnet."),
]

var bar: ProgressBar
var step_label: Label


func _ready() -> void:
	layer = 100
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiSkin.make_theme(true)
	add_child(root)

	var back = BackdropScript.new()
	back.setup(preload("res://assets/ui/backgrounds/flusstal_laden.png"))
	root.add_child(back)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.04, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)

	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -330.0
	box.offset_right = 330.0
	box.offset_top = -190.0
	box.offset_bottom = -34.0
	box.add_theme_constant_override("separation", 10)
	root.add_child(box)

	step_label = Label.new()
	step_label.text = Loc.t("Karte wird aufgebaut …")
	step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step_label.add_theme_font_size_override("font_size", 28)
	step_label.add_theme_color_override("font_color", Color(1.0, 0.87, 0.52))
	step_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.02, 0.95))
	step_label.add_theme_constant_override("outline_size", 5)
	box.add_child(step_label)

	bar = ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 20)
	var empty := StyleBoxFlat.new()
	empty.bg_color = Color(0.05, 0.06, 0.07, 0.92)
	empty.border_color = Color(0.72, 0.62, 0.35)
	empty.set_border_width_all(2)
	empty.set_corner_radius_all(3)
	var filled := StyleBoxFlat.new()
	filled.bg_color = Color(0.86, 0.68, 0.27)
	filled.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", empty)
	bar.add_theme_stylebox_override("fill", filled)
	box.add_child(bar)

	var tip := Label.new()
	tip.text = String(TIPS[randi() % TIPS.size()])
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 18)
	tip.add_theme_color_override("font_color", Color(0.93, 0.92, 0.86))
	tip.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.04, 0.9))
	tip.add_theme_constant_override("outline_size", 4)
	box.add_child(tip)


func progress(fraction: float, text: String) -> void:
	if bar == null:
		return
	bar.value = clampf(fraction, 0.0, 1.0)
	step_label.text = text
	# Erst nach einem fertigen Bild ist die Aenderung auf dem Schirm
	await get_tree().process_frame
	await get_tree().process_frame
