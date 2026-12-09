class_name HealthBar
extends Control
## Barra de vida cartoon con "daño retardado" (la parte blanca que se
## vacía despacio) y texto de vida.

const OUTLINE := Color("1d0f3a")

var max_value: float = 1000.0
var value: float = 1000.0
var fill_color: Color = Color("4cf08a")
var mirrored: bool = false
var show_text: bool = true

var _chip: float = 1.0
var _shake: float = 0.0


func set_values(v: float, max_v: float) -> void:
	if v < value:
		_shake = 0.25
	value = v
	max_value = maxf(1.0, max_v)


func _process(delta: float) -> void:
	var ratio := clampf(value / max_value, 0.0, 1.0)
	if _chip > ratio:
		_chip = move_toward(_chip, ratio, delta * 0.6)
	else:
		_chip = ratio
	_shake = maxf(0.0, _shake - delta)
	queue_redraw()


func _draw() -> void:
	var off := Vector2(randf_range(-3, 3), randf_range(-2, 2)) if _shake > 0.0 else Vector2.ZERO
	var rect := Rect2(off, size)
	var ratio := clampf(value / max_value, 0.0, 1.0)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(size.y * 0.5))
	sb.bg_color = OUTLINE
	draw_style_box(sb, rect.grow(4))
	sb.bg_color = Color(0.2, 0.14, 0.3)
	draw_style_box(sb, rect)
	if _chip > 0.0:
		sb.bg_color = Color(1, 1, 1, 0.9)
		draw_style_box(sb, _part(rect, _chip))
	if ratio > 0.0:
		var col := fill_color
		if ratio < 0.3:
			col = col.lerp(Color("ff3b3b"), 0.6 + sin(Time.get_ticks_msec() / 90.0) * 0.2)
		sb.bg_color = col
		draw_style_box(sb, _part(rect, ratio))
		sb.bg_color = Color(1, 1, 1, 0.28)
		var hl := _part(rect, ratio)
		hl.size.y *= 0.38
		hl.position.y += 3
		hl = hl.grow_individual(-6, 0, -6, 0)
		if hl.size.x > 4:
			draw_style_box(sb, hl)
	if show_text:
		var f := UITheme.font()
		var txt := "%d / %d" % [int(ceilf(value)), int(max_value)]
		var fs := int(size.y * 0.72)
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := off + Vector2((size.x - w) * 0.5, size.y * 0.5 + fs * 0.36)
		draw_string_outline(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, OUTLINE)
		draw_string(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _part(rect: Rect2, ratio: float) -> Rect2:
	var w := rect.size.x * ratio
	if mirrored:
		return Rect2(rect.position + Vector2(rect.size.x - w, 0), Vector2(w, rect.size.y))
	return Rect2(rect.position, Vector2(w, rect.size.y))
