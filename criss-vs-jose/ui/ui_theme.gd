class_name UITheme
extends RefCounted
## Tema visual cartoon de toda la interfaz (fuente, botones, paneles...).

const FONT_PATH := "res://assets/fonts/LilitaOne-Regular.woff"

const PURPLE := Color("7b3fe4")
const CYAN := Color("36d6e7")
const ORANGE := Color("ff7a1a")
const RED := Color("e8341e")
const GOLD := Color("ffd84d")
const GREEN := Color("3ddc84")
const DARK := Color("140c29")
const PANEL := Color(0.11, 0.07, 0.24, 0.88)
const TEXT := Color("fff8ec")
const OUTLINE := Color("1d0f3a")

static var _font: Font


static func font() -> Font:
	if _font == null:
		_font = load(FONT_PATH) as Font
		if _font == null:
			_font = ThemeDB.fallback_font
	return _font


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 28

	# Botones.
	t.set_stylebox("normal", "Button", button_box(PURPLE))
	t.set_stylebox("hover", "Button", button_box(PURPLE.lightened(0.12)))
	t.set_stylebox("pressed", "Button", button_box(PURPLE.darkened(0.1), true))
	t.set_stylebox("disabled", "Button", button_box(Color(0.35, 0.33, 0.45)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.55))
	t.set_color("font_outline_color", "Button", OUTLINE)
	t.set_constant("outline_size", "Button", 6)
	t.set_font_size("font_size", "Button", 32)

	# Etiquetas.
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", OUTLINE)
	t.set_constant("outline_size", "Label", 0)

	# Campos de texto.
	var le := StyleBoxFlat.new()
	le.bg_color = Color(0.05, 0.03, 0.12, 0.85)
	le.set_corner_radius_all(18)
	le.set_border_width_all(4)
	le.border_color = Color(1, 1, 1, 0.25)
	le.content_margin_left = 20
	le.content_margin_right = 20
	le.content_margin_top = 10
	le.content_margin_bottom = 10
	var le_focus := le.duplicate() as StyleBoxFlat
	le_focus.border_color = GOLD
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_stylebox("read_only", "LineEdit", le)
	t.set_font_size("font_size", "LineEdit", 32)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(1, 1, 1, 0.35))
	t.set_color("caret_color", "LineEdit", GOLD)

	# Paneles.
	t.set_stylebox("panel", "PanelContainer", panel_box(PANEL))
	t.set_stylebox("panel", "Panel", panel_box(PANEL))

	# Deslizadores.
	var slider := StyleBoxFlat.new()
	slider.bg_color = Color(1, 1, 1, 0.18)
	slider.set_corner_radius_all(8)
	slider.content_margin_top = 6
	slider.content_margin_bottom = 6
	var fill := slider.duplicate() as StyleBoxFlat
	fill.bg_color = GOLD
	t.set_stylebox("slider", "HSlider", slider)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	return t


static func button_box(color: Color, pressed: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(22)
	sb.border_color = color.darkened(0.45)
	sb.border_width_bottom = 2 if pressed else 8
	sb.border_width_top = 6 if pressed else 0
	sb.border_width_left = 0
	sb.border_width_right = 0
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 0 if pressed else 6
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	return sb


static func panel_box(color: Color, radius: int = 28) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(4)
	sb.border_color = Color(1, 1, 1, 0.14)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 10
	return sb
