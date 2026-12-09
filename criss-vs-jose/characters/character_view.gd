class_name CharacterView
extends Node2D
## Representación visual de un personaje (Criss o Jose) en estilo cartoon.
##
## Todo el arte se dibuja de forma procedural con _draw(), por lo que es
## 100% original, nítido en cualquier resolución y muy ligero para móviles.
## Animaciones: reposo (respiración + parpadeo), caminar, lanzar, daño,
## escudo y derrota. El origen del nodo está en los pies del personaje.

const OUTLINE := Color("1d0f3a")
const OUT_W := 3.0
const LOCAL_RING := Color("5dff9d")
const ENEMY_RING := Color("ff5d6c")

var stats: CharacterStats
var player_name: String = ""
var is_local: bool = false
var show_overhead: bool = true
var show_ring: bool = true

var facing: Vector2 = Vector2.RIGHT
var moving: bool = false
var hp: float = 1.0
var max_hp: float = 1.0
var shield_time: float = 0.0
var shield_color: Color = Color.CYAN
var alive: bool = true
## Si es false, al ser derrotado no cae al suelo (pantalla de resultados).
var fall_on_death: bool = true

var _t: float = 0.0
var _walk: float = 0.0
var _flip: float = 1.0
var _hurt: float = 0.0
var _cast: float = 0.0
var _cast_dir: Vector2 = Vector2.RIGHT
var _cast_color: Color = Color.WHITE
var _blink: float = 0.0
var _next_blink: float = 2.0
var _dead_t: float = 0.0
var _victory: bool = false
var _hp_shown: float = 1.0
var _name_label: Label


func setup(p_stats: CharacterStats, p_name: String = "", p_local: bool = false) -> void:
	stats = p_stats
	player_name = p_name
	is_local = p_local
	max_hp = stats.max_hp
	hp = max_hp
	_hp_shown = 1.0
	var shield_ab := stats.get_ability(2)
	if shield_ab != null:
		shield_color = shield_ab.color
	if show_overhead:
		_build_label()
	queue_redraw()


func _build_label() -> void:
	if _name_label != null:
		_name_label.queue_free()
	_name_label = Label.new()
	_name_label.text = ("TÚ · " if is_local else "") + player_name
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.size = Vector2(220, 30)
	_name_label.position = Vector2(-110, -162)
	_name_label.add_theme_font_size_override("font_size", 22)
	_name_label.add_theme_color_override("font_color", Color("caffdc") if is_local else Color("ffd0d4"))
	_name_label.add_theme_constant_override("outline_size", 7)
	_name_label.add_theme_color_override("font_outline_color", OUTLINE)
	add_child(_name_label)


# --------------------------------------------------------------------------
# API de animación
# --------------------------------------------------------------------------

func play_cast(slot: int, dir: Vector2) -> void:
	var ab := stats.get_ability(slot) if stats != null else null
	_cast = 0.3
	_cast_dir = dir if dir != Vector2.ZERO else facing
	_cast_color = ab.color if ab != null else Color.WHITE
	if absf(dir.x) > 0.1:
		facing = dir


func play_hurt() -> void:
	_hurt = 0.22


func play_death() -> void:
	alive = false
	_dead_t = 0.0


func play_victory() -> void:
	_victory = true


func set_hp(value: float) -> void:
	hp = value


# --------------------------------------------------------------------------
# Animación
# --------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if moving and alive:
		_walk += delta * 13.0
	else:
		_walk = lerpf(_walk, roundf(_walk / PI) * PI, minf(1.0, delta * 10.0))
	if absf(facing.x) > 0.15:
		_flip = move_toward(_flip, signf(facing.x), delta * 10.0)
	_hurt = maxf(0.0, _hurt - delta)
	_cast = maxf(0.0, _cast - delta)
	_blink -= delta
	if _blink <= -_next_blink:
		_blink = 0.12
		_next_blink = randf_range(1.8, 4.0)
	if not alive:
		_dead_t = minf(1.0, _dead_t + delta * 2.5)
	_hp_shown = move_toward(_hp_shown, hp / maxf(max_hp, 1.0), delta * 0.8)
	if _hp_shown < hp / maxf(max_hp, 1.0):
		_hp_shown = hp / maxf(max_hp, 1.0)
	var flash := _hurt / 0.22
	self_modulate = Color.WHITE.lerp(Color(1.0, 0.45, 0.45), flash)
	if not alive:
		self_modulate.a = lerpf(1.0, 0.55, _dead_t)
	queue_redraw()


# --------------------------------------------------------------------------
# Dibujo
# --------------------------------------------------------------------------

func _draw() -> void:
	if stats == null:
		return
	var step := sin(_walk)
	var bob := absf(step) * 5.0 if moving and alive else sin(_t * 3.0) * 1.2
	var jump := 0.0
	if _victory:
		jump = absf(sin(_t * 6.0)) * 22.0
		bob = 0.0

	# Sombra e indicador de jugador (no giran con el personaje).
	_ellipse(Vector2(0, 2), 34.0 - bob * 0.6 - jump * 0.3, 12.0 - bob * 0.2 - jump * 0.1, Color(0, 0, 0, 0.28))
	if show_ring and alive:
		var ring := LOCAL_RING if is_local else ENEMY_RING
		var pulse := 0.65 + sin(_t * 4.0) * 0.2
		_ellipse_line(Vector2(0, 2), 44, 17, Color(ring, pulse), 4.0)
		if is_local:
			var tip := Vector2(facing.x * 52.0, facing.y * 20.0 + 2.0)
			var n := Vector2(facing.x, facing.y * 0.4).normalized()
			var side := Vector2(-n.y, n.x) * 9.0
			draw_colored_polygon(PackedVector2Array([tip + n * 12.0, tip + side, tip - side]), Color(ring, 0.85))

	# El cuerpo gira (volteo horizontal) y cae al ser derrotado.
	var angle := 0.0
	if not alive and fall_on_death:
		angle = -PI * 0.5 * _flip * _ease_out(_dead_t)
	var sx := _flip
	if absf(sx) < 0.2:
		sx = 0.2 if sx >= 0.0 else -0.2
	draw_set_transform(Vector2(0, -jump), angle, Vector2(sx, 1.0))
	_draw_body(step, bob)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if shield_time > 0.0 and alive:
		_draw_shield()
	if show_overhead and alive:
		_draw_hp_bar()


func _draw_body(step: float, bob: float) -> void:
	var s := stats
	var by := -bob
	var primary := s.primary_color
	var secondary := s.secondary_color
	var skin := s.skin_color
	var hair := s.hair_color
	var accent := s.accent_color
	var look := Vector2(absf(_cast_dir.x), _cast_dir.y) if _cast > 0.0 else Vector2(1, clampf(facing.y, -1, 1) * 0.6)

	# Capa (Criss) o colas de la bandana (Jose) detrás del cuerpo.
	var flutter := sin(_t * 8.0 + _walk) * (5.0 if moving else 2.0)
	if s.hair_style == CharacterStats.HairStyle.STAR_PONYTAIL:
		var cape := PackedVector2Array([
			Vector2(-8, -58 + by), Vector2(8, -58 + by),
			Vector2(-6, -16 + by), Vector2(-30 - flutter, -10 + by), Vector2(-26 - flutter * 0.5, -40 + by)])
		_poly(cape, secondary.darkened(0.25))

	# Pies.
	var lift_a := maxf(0.0, step) * 5.0 if moving else 0.0
	var lift_b := maxf(0.0, -step) * 5.0 if moving else 0.0
	var boot := secondary.darkened(0.35) if s.hair_style == CharacterStats.HairStyle.STAR_PONYTAIL else Color("3b2417")
	_ellipse_outlined(Vector2(-9 + step * 7.0, -5 - lift_a), 10, 6.5, boot)
	_ellipse_outlined(Vector2(9 - step * 7.0, -5 - lift_b), 10, 6.5, boot)

	# Brazo trasero.
	var shoulder_back := Vector2(-15, -50 + by)
	var hand_back := shoulder_back + Vector2(-step * 8.0 - 3.0, 17)
	_arm(shoulder_back, hand_back, primary.darkened(0.15), skin)

	# Cuerpo.
	if s.hair_style == CharacterStats.HairStyle.STAR_PONYTAIL:
		# Túnica de hechicería.
		var robe := _bell(Vector2(0, by), 15.0, 25.0, -60.0, -12.0)
		_poly(robe, primary)
		# Fajín diagonal.
		_poly(PackedVector2Array([Vector2(-16, -40 + by), Vector2(14, -52 + by), Vector2(17, -45 + by), Vector2(-13, -33 + by)]), secondary, false)
		_star(Vector2(4, -30 + by), 7.0, 3.0, accent)
	else:
		# Chaqueta volcánica.
		var jacket := _bell(Vector2(0, by), 18.0, 24.0, -60.0, -14.0)
		_poly(jacket, primary)
		_poly(PackedVector2Array([Vector2(2, -59 + by), Vector2(10, -59 + by), Vector2(8, -18 + by), Vector2(3, -18 + by)]), Color("ffe08a"), false)
		draw_rect(Rect2(-20, -26 + by, 42, 6), Color("2a1a2e"))
		_flame(Vector2(-7, -40 + by), 8.0, accent.lerp(Color("ffcc33"), 0.6))

	# Cabeza.
	var head := Vector2(3, -80 + by)
	if s.hair_style == CharacterStats.HairStyle.STAR_PONYTAIL:
		# Coleta detrás de la cabeza.
		var tail_tip := head + Vector2(-38 - flutter, 26)
		_poly(PackedVector2Array([head + Vector2(-18, -14), head + Vector2(-34, -8), tail_tip, head + Vector2(-22, 6)]), hair.darkened(0.1))
		_circle_outlined(head + Vector2(-25, -10), 11.0, hair)
		_star(head + Vector2(-22, -20), 7.0, 3.2, accent)
	else:
		# Colas de la bandana.
		var knot := head + Vector2(-25, -6)
		_poly(PackedVector2Array([knot, knot + Vector2(-20 - flutter, 4), knot + Vector2(-16 - flutter, 12)]), accent)
		_poly(PackedVector2Array([knot, knot + Vector2(-24 - flutter * 1.3, 16), knot + Vector2(-14 - flutter, 20)]), accent.darkened(0.15))

	_circle_outlined(head, 25.0, skin)

	# Pelo.
	if s.hair_style == CharacterStats.HairStyle.STAR_PONYTAIL:
		var cap := PackedVector2Array()
		for i in 13:
			var a := lerpf(PI * 1.02, PI * 1.98, i / 12.0)
			cap.append(head + Vector2(cos(a), sin(a)) * 28.0)
		# Flequillo en zigzag sobre la frente (de derecha a izquierda).
		var bangs := [Vector2(26, -2), Vector2(18, -10), Vector2(12, 0), Vector2(4, -10), Vector2(-4, -1), Vector2(-12, -9), Vector2(-22, 2)]
		for b in bangs:
			cap.append(head + b)
		_poly(cap, hair)
		draw_arc(head + Vector2(-2, -4), 19.0, PI * 1.2, PI * 1.55, 8, hair.lightened(0.35), 3.0, true)
	else:
		var spikes := PackedVector2Array()
		var n := 9
		for i in n * 2 + 1:
			var a := lerpf(PI * 0.98, PI * 2.02, float(i) / float(n * 2))
			var r := 40.0 if i % 2 == 1 else 24.0
			var sweep := -6.0 if i % 2 == 1 else 0.0
			spikes.append(head + Vector2(cos(a) * r + sweep, sin(a) * r - 2.0))
		_poly(spikes, hair)
		# Bandana.
		draw_arc(head + Vector2(0, 1), 24.0, PI * 1.08, PI * 1.92, 14, OUTLINE, 11.0, true)
		draw_arc(head + Vector2(0, 1), 24.0, PI * 1.08, PI * 1.92, 14, accent, 7.0, true)

	_draw_face(head, look)

	# Brazo delantero (se extiende al lanzar una habilidad).
	var shoulder := Vector2(15, -50 + by)
	var hand := shoulder + Vector2(step * 8.0 + 3.0, 17)
	if _cast > 0.0:
		var k := _ease_out(clampf(_cast / 0.3, 0.0, 1.0))
		var aim := Vector2(absf(_cast_dir.x), _cast_dir.y).normalized()
		hand = shoulder.lerp(shoulder + aim * 30.0, k)
		draw_circle(hand, 16.0 * k, Color(_cast_color, 0.35), true, -1.0, true)
		draw_circle(hand, 9.0 * k, Color(_cast_color.lightened(0.5), 0.8), true, -1.0, true)
	_arm(shoulder, hand, primary.darkened(0.05), skin)


func _draw_face(head: Vector2, look: Vector2) -> void:
	var dead := not alive
	var e1 := head + Vector2(-1, 1)
	var e2 := head + Vector2(13, 1)
	# Mejillas.
	_ellipse(head + Vector2(18, 10), 5, 3, Color(1, 0.4, 0.5, 0.35))
	_ellipse(head + Vector2(-6, 10), 5, 3, Color(1, 0.4, 0.5, 0.35))
	if dead:
		for e in [e1, e2]:
			draw_line(e + Vector2(-4, -4), e + Vector2(4, 4), OUTLINE, 3.0, true)
			draw_line(e + Vector2(-4, 4), e + Vector2(4, -4), OUTLINE, 3.0, true)
	elif _blink > 0.0:
		for e in [e1, e2]:
			draw_line(e + Vector2(-5, 0), e + Vector2(5, 0), OUTLINE, 3.0, true)
	else:
		var p := Vector2(clampf(look.x, -1, 1) * 1.8, clampf(look.y, -1, 1) * 2.2)
		for e in [e1, e2]:
			_ellipse_outlined(e, 5.5, 7.5, Color.WHITE, 2.0)
			draw_circle(e + p, 3.4, Color("2b1b4a"), true, -1.0, true)
			draw_circle(e + p + Vector2(-1.2, -1.6), 1.2, Color.WHITE, true, -1.0, true)
	# Cejas: enfadadas al atacar.
	var angry := 3.0 if _cast > 0.0 or _hurt > 0.0 else 0.0
	var thick := 4.0 if stats.hair_style == CharacterStats.HairStyle.SPIKY_BANDANA else 2.5
	draw_line(e1 + Vector2(-5, -11 - angry * 0.3), e1 + Vector2(5, -11 + angry), OUTLINE, thick, true)
	draw_line(e2 + Vector2(-5, -11 + angry), e2 + Vector2(5, -11 - angry * 0.3), OUTLINE, thick, true)
	# Boca.
	var m := head + Vector2(7, 14)
	if dead:
		draw_line(m + Vector2(-4, 1), m + Vector2(4, 1), OUTLINE, 2.5, true)
	elif _hurt > 0.0 or _cast > 0.0:
		_ellipse(m + Vector2(0, 1), 4.5, 4.0 if _hurt > 0.0 else 3.0, Color("5a1630"))
	elif _victory:
		draw_arc(m, 6.0, 0.1, PI - 0.1, 10, OUTLINE, 3.0, true)
		_ellipse(m + Vector2(0, 2), 4.5, 2.5, Color("5a1630"))
	else:
		draw_arc(m + Vector2(0, -2), 5.0, 0.35, PI - 0.35, 8, OUTLINE, 2.5, true)


func _draw_shield() -> void:
	var c := Vector2(0, -48)
	var pulse := 1.0 + sin(_t * 9.0) * 0.04
	var r := 58.0 * pulse
	draw_circle(c, r, Color(shield_color, 0.16), true, -1.0, true)
	var hex := PackedVector2Array()
	for i in 7:
		var a := _t * 0.8 + TAU * i / 6.0
		hex.append(c + Vector2(cos(a), sin(a)) * r * 0.92)
	draw_polyline(hex, Color(shield_color.lightened(0.4), 0.55), 2.5, true)
	draw_arc(c, r, 0.0, TAU, 40, Color(shield_color.lightened(0.3), 0.85), 4.0, true)
	draw_arc(c, r - 8.0, PI * 1.15, PI * 1.55, 10, Color(1, 1, 1, 0.6), 4.0, true)
	if shield_time < 0.6 and fmod(_t, 0.16) < 0.08:
		draw_arc(c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.5), 2.0, true)


func _draw_hp_bar() -> void:
	var w := 84.0
	var h := 10.0
	var pos := Vector2(-w * 0.5, -128)
	var ratio := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	draw_rect(Rect2(pos - Vector2(3, 3), Vector2(w + 6, h + 6)), OUTLINE)
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0.15, 0.1, 0.2))
	draw_rect(Rect2(pos, Vector2(w * _hp_shown, h)), Color(1, 1, 1, 0.85))
	var col := Color("4cf08a") if is_local else Color("ff4f5e")
	draw_rect(Rect2(pos, Vector2(w * ratio, h)), col)
	draw_rect(Rect2(pos, Vector2(w * ratio, h * 0.4)), Color(1, 1, 1, 0.25))


# --------------------------------------------------------------------------
# Primitivas de dibujo con contorno cartoon
# --------------------------------------------------------------------------

static func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)


func _ellipse_points(c: Vector2, rx: float, ry: float, n: int = 22) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _ellipse(c: Vector2, rx: float, ry: float, color: Color) -> void:
	if rx <= 0.5 or ry <= 0.5:
		return
	draw_colored_polygon(_ellipse_points(c, rx, ry), color)


func _ellipse_line(c: Vector2, rx: float, ry: float, color: Color, width: float) -> void:
	var pts := _ellipse_points(c, rx, ry, 32)
	pts.append(pts[0])
	draw_polyline(pts, color, width, true)


func _ellipse_outlined(c: Vector2, rx: float, ry: float, color: Color, w: float = OUT_W) -> void:
	_ellipse(c, rx + w, ry + w, OUTLINE)
	_ellipse(c, rx, ry, color)


func _circle_outlined(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c, r + OUT_W, OUTLINE, true, -1.0, true)
	draw_circle(c, r, color, true, -1.0, true)


func _poly(pts: PackedVector2Array, color: Color, outline: bool = true) -> void:
	draw_colored_polygon(pts, color)
	if outline:
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, OUTLINE, OUT_W, true)


## Forma de campana (túnica / chaqueta) entre top_y y bottom_y.
func _bell(base: Vector2, top_w: float, bottom_w: float, top_y: float, bottom_y: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(base + Vector2(-top_w, top_y + 6))
	for i in 7:
		var a := lerpf(PI, TAU, i / 6.0)
		pts.append(base + Vector2(cos(a) * top_w, top_y + 6 + sin(a) * 6.0))
	pts.append(base + Vector2(top_w, top_y + 6))
	pts.append(base + Vector2(bottom_w, bottom_y - 4))
	for i in 9:
		var a := lerpf(0.0, PI, i / 8.0)
		pts.append(base + Vector2(cos(a) * bottom_w, bottom_y - 4 + sin(a) * 7.0))
	return pts


func _arm(shoulder: Vector2, hand: Vector2, sleeve: Color, skin: Color) -> void:
	draw_line(shoulder, hand, OUTLINE, 13.0, true)
	draw_circle(shoulder, 6.5, OUTLINE, true, -1.0, true)
	draw_line(shoulder, hand, sleeve, 7.0, true)
	draw_circle(shoulder, 3.5, sleeve, true, -1.0, true)
	_circle_outlined(hand, 6.0, skin)


func _star(c: Vector2, r_out: float, r_in: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + PI * i / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r_out if i % 2 == 0 else r_in))
	_poly(pts, color)


func _flame(c: Vector2, size: float, color: Color) -> void:
	var pts := PackedVector2Array([
		c + Vector2(0, -size * 1.4), c + Vector2(size * 0.5, -size * 0.5), c + Vector2(size * 0.8, size * 0.3),
		c + Vector2(size * 0.4, size), c + Vector2(-size * 0.4, size), c + Vector2(-size * 0.8, size * 0.3),
		c + Vector2(-size * 0.3, -size * 0.3)])
	_poly(pts, color)
	draw_circle(c + Vector2(0, size * 0.4), size * 0.35, Color(1, 1, 0.8, 0.9), true, -1.0, true)
