class_name MenuBackground
extends Control
## Fondo animado de los menús: cielo mágico dividido en violeta (Criss) y
## naranja (Jose), estrellas, chispas flotantes y colinas.

var _t: float = 0.0
var _stars: Array[Vector3] = []
var _motes: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		_stars.append(Vector3(rng.randf(), rng.randf() * 0.7, rng.randf_range(1.0, 3.0)))
	for i in 36:
		_motes.append({"x": rng.randf(), "y": rng.randf(), "s": rng.randf_range(0.03, 0.09),
			"r": rng.randf_range(3, 9), "side": 0 if i % 2 == 0 else 1, "ph": rng.randf() * TAU})


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var s := size
	# Degradado del cielo en bandas.
	var top := Color("1a0b3d")
	var bottom := Color("3b1763")
	var bands := 24
	for i in bands:
		var k := float(i) / bands
		draw_rect(Rect2(0, s.y * k, s.x, s.y / bands + 1), top.lerp(bottom, k))
	# Mitades de color (diagonal).
	var split := s.x * 0.5 + sin(_t * 0.6) * 20.0
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(split + 120, 0), Vector2(split - 120, s.y), Vector2(0, s.y)]), Color(0.55, 0.25, 1.0, 0.16))
	draw_colored_polygon(PackedVector2Array([Vector2(split + 120, 0), Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(split - 120, s.y)]), Color(1.0, 0.45, 0.1, 0.14))
	# Estrellas.
	for st in _stars:
		var a := 0.4 + 0.6 * absf(sin(_t * 1.5 + st.x * 40.0))
		draw_circle(Vector2(st.x * s.x, st.y * s.y), st.z, Color(1, 1, 1, a * 0.8))
	# Luna/sol mágico.
	draw_circle(Vector2(s.x * 0.5, s.y * 0.2), 120, Color(1, 0.9, 0.6, 0.06))
	draw_circle(Vector2(s.x * 0.5, s.y * 0.2), 80, Color(1, 0.9, 0.6, 0.08))
	# Chispas flotantes.
	for m in _motes:
		var y := fmod(float(m["y"]) - _t * float(m["s"]) + 10.0, 1.0)
		var x := float(m["x"]) + sin(_t + float(m["ph"])) * 0.01
		var col := Color("c77dff") if int(m["side"]) == 0 else Color("ffa53d")
		var p := Vector2(x * s.x, y * s.y)
		draw_circle(p, float(m["r"]) * 2.2, Color(col, 0.12))
		draw_circle(p, float(m["r"]), Color(col, 0.7))
	# Colinas.
	_hill(s, s.y * 0.78, 0.004, 40.0, Color("2a1250"))
	_hill(s, s.y * 0.86, 0.006, 30.0, Color("1d0c3a"))


func _hill(s: Vector2, base_y: float, freq: float, amp: float, col: Color) -> void:
	var pts := PackedVector2Array([Vector2(0, s.y)])
	var steps := 32
	for i in steps + 1:
		var x := s.x * i / steps
		pts.append(Vector2(x, base_y + sin(x * freq + base_y) * amp))
	pts.append(Vector2(s.x, s.y))
	draw_colored_polygon(pts, col)
