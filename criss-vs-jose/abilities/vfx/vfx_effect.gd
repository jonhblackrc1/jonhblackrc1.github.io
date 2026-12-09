class_name VFXEffect
extends Node2D
## Efecto visual dibujado de corta duración. Se elimina solo al terminar.

enum Style { BURST, WARNING, STARFALL, SHOCKWAVE, TEXT, CAST_RING }

var style: Style = Style.BURST
var color: Color = Color.WHITE
var color2: Color = Color.WHITE
var radius: float = 50.0
var duration: float = 0.4
var text: String = ""
var font_size: int = 30

var _t: float = 0.0
var _seed: float = 0.0


func _ready() -> void:
	_seed = randf() * 100.0
	if style == Style.TEXT:
		z_index = 50
	elif style == Style.WARNING or style == Style.SHOCKWAVE:
		z_index = -1


func _process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / duration, 0.0, 1.0)
	match style:
		Style.BURST:
			var e := 1.0 - pow(1.0 - k, 3.0)
			draw_circle(Vector2.ZERO, radius * e, Color(color, 0.45 * (1.0 - k)), true, -1.0, true)
			draw_arc(Vector2.ZERO, radius * e, 0, TAU, 40, Color(color2, 1.0 - k), 6.0 * (1.0 - k) + 1.0, true)
			if k < 0.4:
				draw_circle(Vector2.ZERO, radius * 0.45 * (1.0 - k / 0.4), Color(1, 1, 1, 0.8), true, -1.0, true)
		Style.CAST_RING:
			draw_arc(Vector2.ZERO, radius * (0.5 + k), 0, TAU, 32, Color(color, 1.0 - k), 4.0, true)
		Style.WARNING:
			# Círculo de aviso que se va llenando: ¡apártate!
			var pulse := 0.5 + sin(_t * 18.0) * 0.5
			draw_circle(Vector2.ZERO, radius, Color(color, 0.12 + pulse * 0.08), true, -1.0, true)
			draw_circle(Vector2.ZERO, radius * k, Color(color, 0.28), true, -1.0, true)
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(color2, 0.9), 5.0, true)
			draw_arc(Vector2.ZERO, radius * k, 0, TAU, 48, Color(1, 1, 1, 0.7), 3.0, true)
			for i in 4:
				var a := _t * 2.0 + TAU * i / 4.0
				draw_line(Vector2(cos(a), sin(a)) * radius * 0.85, Vector2(cos(a), sin(a)) * radius * 1.1, Color(color2, 0.9), 5.0, true)
		Style.STARFALL:
			# Estrellas cayendo desde lo alto sobre el área.
			for i in 9:
				var local_t := clampf(k * 1.6 - i * 0.07, 0.0, 1.0)
				if local_t <= 0.0 or local_t >= 1.0:
					continue
				var a := _seed + i * 2.39
				var target := Vector2(cos(a), sin(a) * 0.6) * radius * fmod(0.25 + i * 0.37, 1.0)
				var start := target + Vector2(-180, -520)
				var p := start.lerp(target, local_t)
				draw_line(p, p - (target - start).normalized() * 90.0, Color(color, 0.7), 8.0, true)
				_draw_star(p, 16.0, Color(color2.lightened(0.3), 1.0))
			if k > 0.45:
				var e := (k - 0.45) / 0.55
				draw_circle(Vector2.ZERO, radius * (0.6 + e * 0.5), Color(color, 0.35 * (1.0 - e)), true, -1.0, true)
				draw_arc(Vector2.ZERO, radius * (0.6 + e * 0.5), 0, TAU, 48, Color(1, 1, 1, 1.0 - e), 6.0, true)
		Style.SHOCKWAVE:
			var e := 1.0 - pow(1.0 - k, 2.0)
			draw_circle(Vector2.ZERO, radius * e, Color(color, 0.3 * (1.0 - k)), true, -1.0, true)
			draw_arc(Vector2.ZERO, radius * e, 0, TAU, 64, Color(color2, 1.0 - k), 14.0 * (1.0 - k) + 2.0, true)
			draw_arc(Vector2.ZERO, radius * e * 0.8, 0, TAU, 64, Color(color, 0.8 * (1.0 - k)), 6.0, true)
			for i in 10:
				var a := _seed + TAU * i / 10.0
				var p1 := Vector2(cos(a), sin(a)) * radius * 0.15
				var p2 := Vector2(cos(a + 0.2), sin(a + 0.2)) * radius * e * 0.9
				draw_line(p1, p2, Color(color2.lightened(0.2), 0.9 * (1.0 - k)), 5.0, true)
		Style.TEXT:
			var f := UITheme.font()
			var y := -60.0 * (1.0 - pow(1.0 - k, 2.0))
			var alpha := 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4
			var sc := 1.0 + maxf(0.0, 0.25 - k) * 2.0
			draw_set_transform(Vector2(0, y), 0.0, Vector2(sc, sc))
			var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x
			draw_string_outline(f, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, Color(0.11, 0.06, 0.23, alpha))
			draw_string(f, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, alpha))


func _draw_star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + PI * i / 5.0 + _t * 6.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)
