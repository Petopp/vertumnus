extends RefCounted

const UI := "res://assets/oberflaeche/"
const ICONS := "res://assets/oberflaeche/icons/"

static var _textures: Dictionary = {}
static var _themes: Dictionary = {}


static func texture(name: String) -> Texture2D:
	if _textures.has(name):
		return _textures[name]
	var path := UI + name
	if not ResourceLoader.exists(path):
		return null
	var result: Texture2D = load(path)
	_textures[name] = result
	return result


static func serif_font() -> Font:
	"""Gelasio (OFL) fuer alle Texte, auf jedem Rechner gleich."""
	return preload("res://assets/fonts/text.tres")


static func title(label: Label) -> void:
	"""Cinzel (OFL) nur fuer Ueberschriften."""
	label.add_theme_font_override("font", preload("res://assets/fonts/titel.tres"))


static func button_style(normal_name: String, pressed_name: String) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture(normal_name)
	style.texture_margin_left = 42
	style.texture_margin_right = 42
	style.texture_margin_top = 18
	style.texture_margin_bottom = 18
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return style


static func small_button_style(tint: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.72, 0.60, 0.34, 0.9)
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_left = 3
	style.corner_radius_bottom_right = 3
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


static func plain_button(button: Button, light: float = 0.13) -> void:
	"""Glatter Rahmen fuer hohe Knoepfe: die Zierlinie von button_normal.png liefe dort quer durch die Schrift."""
	for state in [["normal", light], ["hover", light + 0.12], ["pressed", light * 0.5], ["hover_pressed", light], ["disabled", 0.07]]:
		button.add_theme_stylebox_override(state[0], small_button_style(Color(state[1], state[1] + 0.04, state[1] + 0.08, 0.92)))


static func stone_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.095, 0.120, 0.96)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.58, 0.49, 0.30, 0.95)
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


static func panel_style(texture_name: String, margin: int = 24, modulate: Color = Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture(texture_name)
	style.texture_margin_left = margin
	style.texture_margin_right = margin
	style.texture_margin_top = margin
	style.texture_margin_bottom = margin
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	style.modulate_color = modulate
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return style


static func make_theme(lobby: bool = false) -> Theme:
	var key := "lobby" if lobby else "hud"
	if _themes.has(key):
		return _themes[key]
	var theme := Theme.new()
	theme.default_font = serif_font()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", Color(0.96, 0.89, 0.70))
	theme.set_color("font_shadow_color", "Label", Color(0.0, 0.0, 0.0, 0.85))
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 1)
	theme.set_color("font_color", "Button", Color(0.97, 0.90, 0.72))
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.80))
	theme.set_color("font_pressed_color", "Button", Color(1.0, 0.88, 0.55))
	theme.set_color("font_disabled_color", "Button", Color(0.55, 0.52, 0.45))
	theme.set_color("font_color", "LineEdit", Color(0.95, 0.92, 0.82))
	theme.set_color("font_color", "SpinBox", Color(0.95, 0.92, 0.82))
	theme.set_color("font_color", "OptionButton", Color(0.95, 0.92, 0.82))
	theme.set_stylebox("panel", "PanelContainer", stone_panel_style())
	theme.set_stylebox("panel", "Panel", stone_panel_style())
	theme.set_stylebox("panel", "TooltipPanel", stone_panel_style())
	theme.set_color("font_color", "TooltipLabel", Color(0.95, 0.90, 0.75))
	if lobby:
		theme.set_stylebox("normal", "Button", button_style("button_normal.png", "button_pressed.png"))
		theme.set_stylebox("normal", "OptionButton", small_button_style(Color(0.12, 0.16, 0.20, 0.96)))
		theme.set_stylebox("hover", "OptionButton", small_button_style(Color(0.20, 0.26, 0.31, 0.98)))
		theme.set_stylebox("pressed", "OptionButton", small_button_style(Color(0.08, 0.11, 0.14, 0.98)))
		# Gesperrte Auswahlfelder (z. B. fremde Plaetze in der Lobby) schlicht und gedaempft, nicht im grossen Knopfrahmen
		theme.set_stylebox("disabled", "OptionButton", small_button_style(Color(0.09, 0.11, 0.13, 0.70)))
		theme.set_color("font_disabled_color", "OptionButton", Color(0.80, 0.76, 0.66))
		theme.set_stylebox("disabled", "CheckBox", small_button_style(Color(0.09, 0.11, 0.13, 0.70)))
		theme.set_stylebox("normal", "LineEdit", small_button_style(Color(0.10, 0.13, 0.16, 0.96)))
		theme.set_stylebox("focus", "LineEdit", small_button_style(Color(0.16, 0.20, 0.24, 0.98)))
		theme.set_stylebox("normal", "SpinBox", small_button_style(Color(0.10, 0.13, 0.16, 0.96)))
		theme.set_stylebox("hover", "Button", button_style("button_normal.png", "button_pressed.png"))
		theme.set_stylebox("pressed", "Button", button_style("button_pressed.png", "button_pressed.png"))
		theme.set_stylebox("disabled", "Button", button_style("button_normal.png", "button_pressed.png"))
	else:
		theme.set_stylebox("normal", "Button", small_button_style(Color(0.14, 0.18, 0.22, 0.96)))
		theme.set_stylebox("hover", "Button", small_button_style(Color(0.22, 0.28, 0.33, 0.98)))
		theme.set_stylebox("pressed", "Button", small_button_style(Color(0.09, 0.12, 0.16, 0.98)))
		theme.set_stylebox("disabled", "Button", small_button_style(Color(0.10, 0.10, 0.10, 0.8)))
	_themes[key] = theme
	return theme


static func add_icon(button: Button, type_id: String, role: String = "") -> void:
	if button == null:
		return
	var icon := GameData.icon_for(type_id, role)
	if icon != null:
		button.icon = icon
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 28)


static func icon_rect(type_id: String, role: String = "", size: int = 28) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = GameData.icon_for(type_id, role)
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return rect
