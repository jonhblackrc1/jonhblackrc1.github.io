class_name UIKit
extends RefCounted
## Utilidades para construir pantallas con el estilo del juego.


static func button(text: String, color: Color = UITheme.PURPLE, min_size: Vector2 = Vector2(420, 86), font_size: int = 32) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", UITheme.button_box(color))
	b.add_theme_stylebox_override("hover", UITheme.button_box(color.lightened(0.12)))
	b.add_theme_stylebox_override("pressed", UITheme.button_box(color.darkened(0.1), true))
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(func() -> void: Audio.play(&"ui_click", -4.0, 0.03))
	return b


static func label(text: String, size: int = 28, color: Color = UITheme.TEXT, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", UITheme.OUTLINE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## Título grande "CRISS VS JOSE" con los colores de cada personaje.
static func title(size: int = 84) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	box.add_child(label("CRISS", size, Color("c77dff"), 14))
	var vs := label("VS", int(size * 0.8), UITheme.GOLD, 14)
	vs.name = "VS"
	box.add_child(vs)
	box.add_child(label("JOSE", size, Color("ff8a3d"), 14))
	return box


static func panel(color: Color = UITheme.PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.panel_box(color))
	return p


## Contenedor que ocupa toda la pantalla (respetando el área segura de los
## móviles con notch) y centra su contenido.
static func fullscreen_center(parent: Control, separation: int = 20) -> VBoxContainer:
	var margin := SafeMargin.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", separation)
	center.add_child(col)
	return col


static func spacer(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c


## Animación de entrada "rebote" típica de juegos cartoon.
static func pop_in(node: CanvasItem, delay: float = 0.0) -> void:
	if not node.is_inside_tree():
		return
	node.modulate.a = 0.0
	var ctrl := node as Control
	if ctrl != null:
		ctrl.pivot_offset = ctrl.size * 0.5
		ctrl.scale = Vector2(0.6, 0.6)
	var tw := node.create_tween().set_parallel(true)
	tw.tween_property(node, "modulate:a", 1.0, 0.25).set_delay(delay)
	if ctrl != null:
		tw.tween_property(ctrl, "scale", Vector2.ONE, 0.45).set_delay(delay) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
