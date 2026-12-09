class_name TouchJoystick
extends Control
## Joystick virtual flotante para movimiento en 360 grados.
## - Se activa tocando cualquier punto de su zona (mitad izquierda inferior).
## - Soporta multitáctil: sigue su propio dedo (índice de toque) mientras el
##   otro dedo pulsa los botones de habilidad.

signal moved(vector: Vector2)

@export var base_radius: float = 105.0
@export var knob_radius: float = 46.0
@export_range(0.0, 0.5) var dead_zone: float = 0.12

## Dirección resultante, longitud entre 0 y 1.
var output: Vector2 = Vector2.ZERO
var rest_center: Vector2 = Vector2(180, 540)

var _touch_index: int = -1
var _center: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center = rest_center


func is_active() -> bool:
	return _touch_index >= 0


func _process(delta: float) -> void:
	_t += delta
	if _touch_index < 0:
		_center = _center.lerp(rest_center, minf(1.0, delta * 12.0))
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch_index < 0 and get_global_rect().has_point(touch.position):
			_touch_index = touch.index
			_center = _clamp_center(touch.position - global_position)
			_update_knob(touch.position - global_position)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _touch_index:
			release()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_update_knob(drag.position - global_position)
			get_viewport().set_input_as_handled()


func release() -> void:
	_touch_index = -1
	_knob = Vector2.ZERO
	output = Vector2.ZERO
	moved.emit(output)


func _clamp_center(p: Vector2) -> Vector2:
	var m := base_radius + 10.0
	return Vector2(clampf(p.x, m, maxf(m, size.x - m)), clampf(p.y, m, maxf(m, size.y - m)))


func _update_knob(local_pos: Vector2) -> void:
	var d := local_pos - _center
	_knob = d.limit_length(base_radius)
	var v := _knob / base_radius
	if v.length() < dead_zone:
		output = Vector2.ZERO
	else:
		# Reescala para que fuera de la zona muerta la respuesta sea suave.
		output = v.normalized() * inverse_lerp(dead_zone, 1.0, v.length())
	moved.emit(output)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release()


func _draw() -> void:
	var active := _touch_index >= 0
	var a := 1.0 if active else 0.55
	var outline := Color(0.11, 0.06, 0.23, 0.8 * a)
	draw_circle(_center, base_radius + 5, outline, true, -1.0, true)
	draw_circle(_center, base_radius, Color(1, 1, 1, 0.16 * a), true, -1.0, true)
	draw_arc(_center, base_radius - 6, 0, TAU, 48, Color(1, 1, 1, 0.35 * a), 3.0, true)
	# Flechas indicadoras.
	for i in 4:
		var ang := TAU * i / 4.0
		var dir := Vector2(cos(ang), sin(ang))
		var side := Vector2(-dir.y, dir.x)
		var tip := _center + dir * (base_radius - 14)
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * 14 + side * 10, tip - dir * 14 - side * 10]), Color(1, 1, 1, 0.45 * a))
	if not active:
		var pulse := 0.5 + sin(_t * 3.0) * 0.15
		draw_arc(_center, base_radius + 12, 0, TAU, 48, Color(1, 1, 1, 0.12 * pulse), 4.0, true)
	var k := _center + _knob
	draw_circle(k + Vector2(0, 5), knob_radius, Color(0, 0, 0, 0.3 * a), true, -1.0, true)
	draw_circle(k, knob_radius + 4, outline, true, -1.0, true)
	draw_circle(k, knob_radius, Color(1, 0.97, 0.9, 0.95 * a), true, -1.0, true)
	draw_circle(k + Vector2(-knob_radius * 0.3, -knob_radius * 0.3), knob_radius * 0.35, Color(1, 1, 1, 0.9 * a), true, -1.0, true)
	draw_arc(k, knob_radius * 0.7, 0, TAU, 32, Color(0.48, 0.25, 0.89, 0.5 * a), 3.0, true)
