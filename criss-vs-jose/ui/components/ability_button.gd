class_name AbilityButton
extends Control
## Botón táctil circular de habilidad con indicador de cooldown.

signal ability_pressed(slot: int)
signal ability_released(slot: int)

const OUTLINE := Color("1d0f3a")

var slot: int = 0
var ability: AbilityData
var radius: float = 60.0
var cooldown_remaining: float = 0.0
var cooldown_total: float = 1.0
var key_hint: String = ""
var held: bool = false
## Si es false sólo se dibuja (p. ej. en la pantalla de selección).
var interactive: bool = true

var _touch_index: int = -1
var _t: float = 0.0
var _ready_flash: float = 0.0
var _was_ready: bool = true
var _press_scale: float = 1.0


func setup(p_slot: int, p_ability: AbilityData, p_radius: float, p_key_hint: String = "") -> void:
	slot = p_slot
	ability = p_ability
	radius = p_radius
	key_hint = p_key_hint
	custom_minimum_size = Vector2(radius, radius) * 2.0
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func is_ready() -> bool:
	return cooldown_remaining <= 0.05


func set_cooldown(remaining: float, total: float) -> void:
	cooldown_remaining = maxf(0.0, remaining)
	cooldown_total = maxf(total, 0.001)


func _process(delta: float) -> void:
	_t += delta
	var r := is_ready()
	if r and not _was_ready:
		_ready_flash = 0.4
	_was_ready = r
	_ready_flash = maxf(0.0, _ready_flash - delta)
	_press_scale = move_toward(_press_scale, 0.9 if held else 1.0, delta * 3.0)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not interactive or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var center := global_position + size * 0.5
		if touch.pressed and _touch_index < 0 and touch.position.distance_to(center) <= radius * 1.15:
			_touch_index = touch.index
			_set_held(true)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _touch_index:
			_touch_index = -1
			_set_held(false)


func _set_held(value: bool) -> void:
	if held == value:
		return
	held = value
	if held:
		ability_pressed.emit(slot)
	else:
		ability_released.emit(slot)


func _draw() -> void:
	if ability == null:
		return
	var c := size * 0.5
	var r := radius * _press_scale
	var col := ability.color
	var ready := is_ready()
	draw_circle(c + Vector2(0, 6), r, Color(0, 0, 0, 0.35), true, -1.0, true)
	draw_circle(c, r + 5, OUTLINE, true, -1.0, true)
	draw_circle(c, r, col.darkened(0.35) if ready else Color(0.25, 0.22, 0.32), true, -1.0, true)
	draw_circle(c + Vector2(0, -r * 0.08), r * 0.86, col.darkened(0.1) if ready else Color(0.33, 0.3, 0.42), true, -1.0, true)
	draw_arc(c, r * 0.86, PI * 1.1, PI * 1.6, 12, Color(1, 1, 1, 0.35), 4.0, true)
	_draw_icon(c, r * 0.5, Color.WHITE if ready else Color(1, 1, 1, 0.45))

	if not ready:
		# Sector oscuro que se va vaciando en sentido horario.
		var frac := clampf(cooldown_remaining / cooldown_total, 0.0, 1.0)
		var pts := PackedVector2Array([c])
		var steps := maxi(3, int(40 * frac))
		for i in steps + 1:
			var a := -PI * 0.5 + TAU * (1.0 - frac) + TAU * frac * i / steps
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, Color(0.05, 0.02, 0.1, 0.55))
		draw_arc(c, r + 1, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - frac), 48, Color(col.lightened(0.3), 0.95), 5.0, true)
		var f := UITheme.font()
		var txt := ("%.1f" % cooldown_remaining) if cooldown_remaining < 1.0 else str(ceili(cooldown_remaining))
		var fs := int(r * 0.62)
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos := c + Vector2(-w * 0.5, fs * 0.36)
		draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, OUTLINE)
		draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	else:
		var pulse := 0.5 + sin(_t * 5.0 + slot) * 0.5
		draw_arc(c, r + 2, 0, TAU, 48, Color(col.lightened(0.5), 0.5 + pulse * 0.4), 4.0, true)
	if _ready_flash > 0.0:
		var k := 1.0 - _ready_flash / 0.4
		draw_arc(c, r + 6 + k * 22, 0, TAU, 48, Color(1, 1, 1, 1.0 - k), 6.0, true)
	if not key_hint.is_empty() and not OS.has_feature("mobile"):
		var f2 := UITheme.font()
		draw_string_outline(f2, c + Vector2(r * 0.45, r * 0.95), key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, OUTLINE)
		draw_string(f2, c + Vector2(r * 0.45, r * 0.95), key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.8))


func _draw_icon(c: Vector2, s: float, col: Color) -> void:
	match ability.icon:
		AbilityData.Icon.ORB:
			draw_circle(c, s * 0.55, col, true, -1.0, true)
			draw_arc(c, s * 0.9, _t * 2.0, _t * 2.0 + PI * 1.2, 16, col, 4.0, true)
			draw_circle(c + Vector2(cos(_t * 2.0), sin(_t * 2.0)) * s * 0.9, 5.0, col, true, -1.0, true)
		AbilityData.Icon.BOLT:
			var pts := PackedVector2Array([c + Vector2(-0.15, -1) * s, c + Vector2(0.5, -1) * s, c + Vector2(0.1, -0.15) * s,
				c + Vector2(0.55, -0.15) * s, c + Vector2(-0.35, 1.05) * s, c + Vector2(-0.05, 0.15) * s, c + Vector2(-0.5, 0.15) * s])
			draw_colored_polygon(pts, col)
		AbilityData.Icon.SHIELD:
			var pts := PackedVector2Array([c + Vector2(0, -1) * s, c + Vector2(0.85, -0.65) * s, c + Vector2(0.75, 0.25) * s,
				c + Vector2(0, 1) * s, c + Vector2(-0.75, 0.25) * s, c + Vector2(-0.85, -0.65) * s])
			draw_colored_polygon(pts, col)
			draw_line(c + Vector2(0, -0.7) * s, c + Vector2(0, 0.7) * s, Color(ability.color.darkened(0.2), col.a), 4.0, true)
		AbilityData.Icon.STAR:
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI * 0.5 + PI * i / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * s * (1.05 if i % 2 == 0 else 0.45))
			draw_colored_polygon(pts, col)
		AbilityData.Icon.FIREBALL:
			var pts := PackedVector2Array([c + Vector2(0.1, -1.05) * s, c + Vector2(0.55, -0.35) * s, c + Vector2(0.7, 0.25) * s,
				c + Vector2(0.35, 0.75) * s, c + Vector2(-0.35, 0.75) * s, c + Vector2(-0.7, 0.25) * s, c + Vector2(-0.4, -0.45) * s,
				c + Vector2(-0.15, -0.1) * s])
			draw_colored_polygon(pts, col)
			draw_circle(c + Vector2(0, 0.3) * s, s * 0.28, Color(ability.color, col.a), true, -1.0, true)
		AbilityData.Icon.COMET:
			draw_circle(c + Vector2(0.3, -0.3) * s, s * 0.45, col, true, -1.0, true)
			for i in 3:
				var off := Vector2(-0.2, 0.2) * s + Vector2(i - 1, i - 1).orthogonal() * s * 0.22
				draw_line(c + off, c + off + Vector2(-0.7, 0.7) * s, col, 5.0, true)
		AbilityData.Icon.BURST:
			var pts := PackedVector2Array()
			for i in 16:
				var a := PI * i / 8.0 + _t * 0.5
				pts.append(c + Vector2(cos(a), sin(a)) * s * (1.05 if i % 2 == 0 else 0.55))
			draw_colored_polygon(pts, col)
			draw_circle(c, s * 0.3, Color(ability.color, col.a), true, -1.0, true)
