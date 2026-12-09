class_name ArenaMap
extends Node2D
## Dibujo del escenario "Arena del Bosque Arcano".
## Se dibuja una sola vez (Godot guarda el resultado), así que es barato.

const OUTLINE := Color("1d0f3a")

var geometry: ArenaGeometry
var _trees: Array[Vector3] = []
var _decor: Array[Dictionary] = []
var _torches: Array[Vector2] = []


func setup(geo: ArenaGeometry) -> void:
	geometry = geo
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var b := geo.bounds
	var outer := b.grow(900)
	# Árboles alrededor de la arena.
	var tries := 0
	while _trees.size() < 150 and tries < 4000:
		tries += 1
		var p := Vector2(rng.randf_range(outer.position.x, outer.end.x), rng.randf_range(outer.position.y, outer.end.y))
		if b.grow(130).has_point(p):
			continue
		_trees.append(Vector3(p.x, p.y, rng.randf_range(55, 95)))
	_trees.sort_custom(func(a: Vector3, c: Vector3) -> bool: return a.y < c.y)
	# Decoración del suelo (hierba, flores, piedritas).
	for i in 170:
		var p := Vector2(rng.randf_range(b.position.x + 40, b.end.x - 40), rng.randf_range(b.position.y + 40, b.end.y - 40))
		if p.length() < 250.0 or geo.hits_obstacle(p, 20.0):
			continue
		var kind := rng.randi_range(0, 9)
		_decor.append({"p": p, "k": kind, "r": rng.randf_range(0.7, 1.3), "c": rng.randi_range(0, 3)})
	var inset := 70.0
	_torches = [
		b.position + Vector2(inset, inset), Vector2(b.end.x - inset, b.position.y + inset),
		Vector2(b.position.x + inset, b.end.y - inset), b.end - Vector2(inset, inset),
		Vector2(0, b.position.y + 30), Vector2(0, b.end.y - 30)]
	for t in _torches:
		_add_torch_fire(t)
	queue_redraw()


func _add_torch_fire(pos: Vector2) -> void:
	var glow := Node2D.new()
	glow.set_script(load("res://maps/torch_glow.gd"))
	glow.position = pos + Vector2(0, -34)
	add_child(glow)
	var fire := CPUParticles2D.new()
	fire.position = pos + Vector2(0, -36)
	fire.amount = 18
	fire.lifetime = 0.6
	fire.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 6.0
	fire.direction = Vector2.UP
	fire.spread = 18.0
	fire.gravity = Vector2(0, -60)
	fire.initial_velocity_min = 30.0
	fire.initial_velocity_max = 70.0
	fire.texture = VFX.soft_texture()
	fire.scale_amount_min = 0.5
	fire.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.1))
	fire.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.95, 0.5, 1))
	grad.set_color(1, Color(1, 0.25, 0.05, 0))
	fire.color_ramp = grad
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fire.material = mat
	add_child(fire)


func _draw() -> void:
	if geometry == null:
		return
	var b := geometry.bounds
	var outer := b.grow(1000)
	draw_rect(outer, Color("1c4527"))
	# Manchas de luz en el bosque.
	for t in _trees:
		draw_circle(Vector2(t.x + 18, t.y + 26), t.z * 1.05, Color(0, 0, 0, 0.22), true, -1.0, true)

	# Suelo de la arena: baldosas en damero.
	var tile := 80.0
	var x0 := floorf(b.position.x / tile) * tile
	var y0 := floorf(b.position.y / tile) * tile
	var x := x0
	while x < b.end.x:
		var y := y0
		while y < b.end.y:
			var even := int(roundf(x / tile + y / tile)) % 2 == 0
			draw_rect(Rect2(x, y, tile, tile), Color("74c25d") if even else Color("6ab554"))
			y += tile
		x += tile

	# Camino de tierra que cruza la arena.
	var path := StyleBoxFlat.new()
	path.bg_color = Color("c9a46a")
	path.set_corner_radius_all(60)
	draw_style_box(path, Rect2(b.position.x + 60, -70, b.size.x - 120, 140))
	path.bg_color = Color("d8b57c")
	draw_style_box(path, Rect2(b.position.x + 80, -52, b.size.x - 160, 104))

	# Decoración del suelo.
	var flower_cols := [Color("ff6fa8"), Color("ffe066"), Color("9fd8ff"), Color("ffffff")]
	for d in _decor:
		var p: Vector2 = d["p"]
		var r: float = d["r"]
		match d["k"]:
			0, 1, 2, 3:
				for i in 3:
					var a := -PI * 0.5 + (i - 1) * 0.45
					draw_line(p, p + Vector2(cos(a), sin(a)) * 14.0 * r, Color("3f8f3a"), 3.0, true)
			4, 5:
				var fc: Color = flower_cols[d["c"]]
				for i in 5:
					var a := TAU * i / 5.0
					draw_circle(p + Vector2(cos(a), sin(a)) * 5.0 * r, 4.0 * r, fc, true, -1.0, true)
				draw_circle(p, 3.0 * r, Color("ffb22e"), true, -1.0, true)
			_:
				draw_circle(p + Vector2(2, 3), 7.0 * r, Color(0, 0, 0, 0.15), true, -1.0, true)
				draw_circle(p, 7.0 * r, Color("a9a3b8"), true, -1.0, true)
				draw_circle(p + Vector2(-2, -2), 3.0 * r, Color("cfcadb"), true, -1.0, true)

	_draw_center_emblem()

	# Muro de piedra alrededor (cubre las esquinas de las baldosas).
	var wall := StyleBoxFlat.new()
	wall.draw_center = false
	wall.set_border_width_all(56)
	wall.set_corner_radius_all(110)
	wall.border_color = OUTLINE
	draw_style_box(wall, b.grow(62))
	wall.set_border_width_all(50)
	wall.border_color = Color("6f6887")
	draw_style_box(wall, b.grow(56))
	wall.set_border_width_all(14)
	wall.border_color = Color("8f88a8")
	draw_style_box(wall, b.grow(56))
	# Bloques del muro.
	var step := 70.0
	var bx := b.position.x + 60
	while bx < b.end.x - 60:
		for yy in [b.position.y - 30, b.end.y + 30]:
			draw_line(Vector2(bx, yy - 22), Vector2(bx, yy + 22), Color("4e4864"), 3.0)
		bx += step
	var byy := b.position.y + 60
	while byy < b.end.y - 60:
		for xx in [b.position.x - 30, b.end.x + 30]:
			draw_line(Vector2(xx - 22, byy), Vector2(xx + 22, byy), Color("4e4864"), 3.0)
		byy += step

	# Antorchas.
	for t in _torches:
		draw_circle(t + Vector2(4, 6), 16, Color(0, 0, 0, 0.3), true, -1.0, true)
		draw_circle(t, 15, OUTLINE, true, -1.0, true)
		draw_circle(t, 12, Color("6b4a2e"), true, -1.0, true)
		draw_line(t, t + Vector2(0, -30), OUTLINE, 10.0, true)
		draw_line(t, t + Vector2(0, -30), Color("8a5f3a"), 6.0, true)
		draw_circle(t + Vector2(0, -32), 8, OUTLINE, true, -1.0, true)
		draw_circle(t + Vector2(0, -32), 6, Color("ffb347"), true, -1.0, true)

	# Obstáculos.
	for i in geometry.obstacles.size():
		var o := geometry.obstacles[i]
		var kind := geometry.obstacle_kinds[i] if i < geometry.obstacle_kinds.size() else 0
		_draw_obstacle(Vector2(o.x, o.y), o.z, kind, i)

	# Copas de los árboles.
	for t in _trees:
		var c := Vector2(t.x, t.y)
		draw_circle(c, t.z + 4, OUTLINE, true, -1.0, true)
		draw_circle(c, t.z, Color("2f7a3c"), true, -1.0, true)
		draw_circle(c + Vector2(-t.z * 0.22, -t.z * 0.25), t.z * 0.62, Color("3f9a4a"), true, -1.0, true)
		draw_circle(c + Vector2(-t.z * 0.35, -t.z * 0.4), t.z * 0.25, Color("5bbd5e"), true, -1.0, true)


func _draw_center_emblem() -> void:
	var r := 230.0
	draw_circle(Vector2(6, 10), r + 14, Color(0, 0, 0, 0.18), true, -1.0, true)
	draw_circle(Vector2.ZERO, r + 14, OUTLINE, true, -1.0, true)
	draw_circle(Vector2.ZERO, r + 10, Color("b9b1cc"), true, -1.0, true)
	draw_circle(Vector2.ZERO, r - 8, Color("9c93b3"), true, -1.0, true)
	# Mitad Criss (violeta) / mitad Jose (naranja).
	var left := PackedVector2Array([Vector2(0, -(r - 26))])
	var right := PackedVector2Array([Vector2(0, -(r - 26))])
	for i in 25:
		var a := -PI * 0.5 - PI * i / 24.0
		left.append(Vector2(cos(a), sin(a)) * (r - 26))
		right.append(Vector2(cos(-PI * 0.5 + PI * i / 24.0), sin(-PI * 0.5 + PI * i / 24.0)) * (r - 26))
	draw_colored_polygon(left, Color(0.55, 0.3, 0.95, 0.55))
	draw_colored_polygon(right, Color(1.0, 0.45, 0.15, 0.55))
	# Runas alrededor.
	for i in 16:
		var a := TAU * i / 16.0
		var p := Vector2(cos(a), sin(a)) * (r - 2)
		draw_circle(p, 6, Color("efe8ff"), true, -1.0, true)
	draw_arc(Vector2.ZERO, r - 26, 0, TAU, 64, OUTLINE, 4.0, true)
	draw_arc(Vector2.ZERO, 70, 0, TAU, 48, Color(1, 1, 1, 0.5), 5.0, true)
	# Rayo central "VS".
	var bolt := PackedVector2Array([Vector2(-14, -70), Vector2(26, -70), Vector2(6, -14), Vector2(30, -14),
		Vector2(-22, 72), Vector2(-6, 8), Vector2(-30, 8)])
	draw_colored_polygon(bolt, Color("ffd84d"))
	var closed := bolt.duplicate()
	closed.append(bolt[0])
	draw_polyline(closed, OUTLINE, 4.0, true)


func _draw_obstacle(c: Vector2, r: float, kind: int, index: int) -> void:
	draw_circle(c + Vector2(10, 14), r * 1.02, Color(0, 0, 0, 0.28), true, -1.0, true)
	match kind:
		ArenaGeometry.ObstacleKind.ROCK:
			var pts := PackedVector2Array()
			var rng := RandomNumberGenerator.new()
			rng.seed = 99 + index
			for i in 11:
				var a := TAU * i / 11.0
				pts.append(c + Vector2(cos(a), sin(a) * 0.92) * r * rng.randf_range(0.92, 1.12))
			_poly(pts, Color("8b86a0"))
			var top := PackedVector2Array()
			for p in pts:
				top.append(c + (p - c) * 0.62 + Vector2(-8, -12))
			draw_colored_polygon(top, Color("a9a4bd"))
			draw_line(c + Vector2(-r * 0.3, r * 0.1), c + Vector2(r * 0.1, r * 0.4), Color("5e5975"), 3.0, true)
			draw_line(c + Vector2(r * 0.25, -r * 0.2), c + Vector2(r * 0.5, r * 0.05), Color("5e5975"), 3.0, true)
		ArenaGeometry.ObstacleKind.CRYSTAL:
			draw_circle(c, r + 3, OUTLINE, true, -1.0, true)
			draw_circle(c, r, Color("5d5677"), true, -1.0, true)
			draw_circle(c, r * 1.5, Color(0.5, 0.9, 1.0, 0.08), true, -1.0, true)
			var cols := [Color("7ff3ff"), Color("c77dff"), Color("a8f7ff")]
			var offs := [Vector2(-r * 0.35, 0), Vector2(r * 0.35, -r * 0.05), Vector2(0, -r * 0.2)]
			var heights := [r * 1.2, r * 1.0, r * 1.6]
			for i in 3:
				var base: Vector2 = c + offs[i]
				var h: float = heights[i]
				var w := r * 0.32
				var cr := PackedVector2Array([base + Vector2(0, -h), base + Vector2(w, -h * 0.55), base + Vector2(w * 0.8, w * 0.4),
					base + Vector2(-w * 0.8, w * 0.4), base + Vector2(-w, -h * 0.55)])
				_poly(cr, cols[i])
				draw_line(base + Vector2(0, -h), base + Vector2(0, w * 0.3), Color(1, 1, 1, 0.55), 3.0, true)
		ArenaGeometry.ObstacleKind.PILLAR:
			draw_circle(c, r + 3, OUTLINE, true, -1.0, true)
			draw_circle(c, r, Color("aaa2c2"), true, -1.0, true)
			draw_circle(c, r * 0.78, Color("c6bfdc"), true, -1.0, true)
			draw_arc(c, r * 0.78, 0, TAU, 32, Color("7d7698"), 3.0, true)
			draw_circle(c, r * 0.35, Color("ffd84d"), true, -1.0, true)
			draw_arc(c, r * 0.35, 0, TAU, 24, OUTLINE, 3.0, true)
			draw_circle(c + Vector2(r * 0.55, r * 0.45), r * 0.22, Color("5fae4f"), true, -1.0, true)
		_:
			draw_circle(c, r + 3, OUTLINE, true, -1.0, true)
			draw_circle(c, r, Color("8a5a35"), true, -1.0, true)
			draw_circle(c, r * 0.82, Color("d6a86a"), true, -1.0, true)
			for k in 3:
				draw_arc(c, r * (0.2 + k * 0.2), 0, TAU, 24, Color("a8794a"), 2.5, true)


func _poly(pts: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(pts, color)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, OUTLINE, 3.5, true)
