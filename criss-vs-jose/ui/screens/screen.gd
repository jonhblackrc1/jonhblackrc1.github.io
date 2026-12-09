class_name Screen
extends Control
## Base de todas las pantallas de menú: fondo animado, botón "atrás" de
## Android y utilidades comunes.

var background: MenuBackground
var content: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background = MenuBackground.new()
	add_child(background)
	content = SafeMargin.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(content)
	Game.back_requested.connect(_on_back)
	Audio.play_music("menu")
	_build()


## Las pantallas construyen aquí su interfaz.
func _build() -> void:
	pass


## Botón atrás de Android / tecla Escape.
func _on_back() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_on_back()


## Personaje decorativo animado a un lado de la pantalla.
func add_side_character(char_id: String, left_side: bool, scale_factor: float = 2.4) -> CharacterView:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if left_side else Control.PRESET_BOTTOM_RIGHT)
	add_child(holder)
	move_child(holder, 1)
	var v := CharacterView.new()
	v.show_overhead = false
	v.show_ring = false
	v.setup(CharacterDB.get_stats(char_id))
	v.scale = Vector2(scale_factor, scale_factor)
	v.facing = Vector2.RIGHT if left_side else Vector2.LEFT
	holder.add_child(v)
	var place := func() -> void:
		var vs := get_viewport_rect().size
		holder.position = Vector2(vs.x * (0.13 if left_side else 0.87), vs.y - 40)
	place.call()
	get_viewport().size_changed.connect(place)
	return v


func notice_panel(text: String, color: Color = UITheme.GOLD) -> PanelContainer:
	var p := UIKit.panel(Color(0.25, 0.05, 0.12, 0.9))
	var l := UIKit.label(text, 24, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(520, 0)
	p.add_child(l)
	return p
