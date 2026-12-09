class_name ProjectileView
extends Node2D
## Proyectil visual. En modo online el servidor decide los impactos; el
## cliente sólo lo anima en línea recta hasta recibir "proj_end".

var proj_id: int = 0
var data: AbilityData
var dir: Vector2 = Vector2.RIGHT
var travelled: float = 0.0
var _t: float = 0.0
var _trail: CPUParticles2D


func setup(p_id: int, ab: AbilityData, pos: Vector2, p_dir: Vector2, fast_forward: float = 0.0) -> void:
	proj_id = p_id
	data = ab
	dir = p_dir.normalized()
	position = pos
	rotation = dir.angle()
	_trail = VFX.make_particles(ab.color, ab.color_secondary, 26, 0.35, ab.projectile_radius * 0.9, true)
	_trail.local_coords = false
	_trail.initial_velocity_min = 10.0
	_trail.initial_velocity_max = 40.0
	_trail.emitting = true
	add_child(_trail)
	if fast_forward > 0.0:
		_advance(fast_forward)


func _advance(delta: float) -> void:
	var step := data.projectile_speed * delta
	position += dir * step
	travelled += step


func _process(delta: float) -> void:
	_t += delta
	_advance(delta)
	# Seguridad: si se pierde el evento de fin, desaparece al superar su alcance.
	if travelled > data.projectile_range + 80.0:
		finish(position, 0.0)
		return
	queue_redraw()


func finish(pos: Vector2, explode_radius: float) -> void:
	var parent := get_parent()
	if parent != null:
		if explode_radius > 0.0:
			VFX.burst(parent, pos, data.color, data.color_secondary, explode_radius, 0.45)
			VFX.sparks(parent, pos, data.color_secondary, 30, 420.0, 0.6, 9.0)
		else:
			VFX.burst(parent, pos, data.color, data.color_secondary, data.projectile_radius * 2.6, 0.22)
			VFX.sparks(parent, pos, data.color_secondary, 10, 220.0, 0.35, 5.0)
	if _trail != null:
		# Deja que la estela se desvanezca sola.
		_trail.emitting = false
		_trail.reparent(parent)
		parent.get_tree().create_timer(_trail.lifetime + 0.1).timeout.connect(_trail.queue_free)
		_trail = null
	queue_free()


func _draw() -> void:
	var r := data.projectile_radius
	var c1 := data.color
	var c2 := data.color_secondary
	var flicker := 1.0 + sin(_t * 40.0) * 0.08
	match data.icon:
		AbilityData.Icon.BOLT:
			# Lanza de luz alargada.
			var len := 80.0
			draw_circle(Vector2.ZERO, r * 1.6, Color(c1, 0.25), true, -1.0, true)
			var body := PackedVector2Array([Vector2(r * 1.6, 0), Vector2(0, -r * 0.7), Vector2(-len, -r * 0.25),
				Vector2(-len, r * 0.25), Vector2(0, r * 0.7)])
			draw_colored_polygon(body, Color(c1, 0.85))
			var core := PackedVector2Array([Vector2(r * 1.2, 0), Vector2(0, -r * 0.3), Vector2(-len * 0.8, 0), Vector2(0, r * 0.3)])
			draw_colored_polygon(core, c2)
		AbilityData.Icon.FIREBALL, AbilityData.Icon.COMET:
			# Bola de fuego con cola de llamas.
			var tail := PackedVector2Array()
			tail.append(Vector2(0, -r))
			for i in 6:
				var k := float(i) / 5.0
				tail.append(Vector2(-r * (1.2 + k * 2.4), sin(_t * 30.0 + i) * r * 0.35 * (1.0 - k) + lerpf(-r, 0.0, k)))
			for i in range(5, -1, -1):
				var k := float(i) / 5.0
				tail.append(Vector2(-r * (1.0 + k * 2.0), cos(_t * 27.0 + i) * r * 0.35 * (1.0 - k) + lerpf(r, 0.0, k)))
			tail.append(Vector2(0, r))
			draw_colored_polygon(tail, Color(c1, 0.75))
			draw_circle(Vector2.ZERO, r * 1.45 * flicker, Color(c1, 0.35), true, -1.0, true)
			draw_circle(Vector2.ZERO, r * flicker, c1, true, -1.0, true)
			draw_circle(Vector2(r * 0.15, 0), r * 0.6, c2, true, -1.0, true)
			draw_circle(Vector2(r * 0.25, -r * 0.2), r * 0.25, Color(1, 1, 0.9), true, -1.0, true)
		_:
			# Orbe arcano.
			draw_circle(Vector2.ZERO, r * 1.8 * flicker, Color(c1, 0.22), true, -1.0, true)
			draw_circle(Vector2.ZERO, r * 1.15, c1, true, -1.0, true)
			draw_circle(Vector2.ZERO, r * 0.65, c2, true, -1.0, true)
			for i in 3:
				var a := _t * 12.0 + TAU * i / 3.0
				draw_circle(Vector2(cos(a), sin(a)) * r * 1.3, 2.5, Color.WHITE, true, -1.0, true)
