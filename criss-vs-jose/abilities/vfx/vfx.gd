class_name VFX
extends RefCounted
## Fábrica de efectos visuales (partículas y efectos dibujados).

static var _soft: Texture2D


## Textura circular suave (generada, sin archivos externos) para partículas.
static func soft_texture() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.85))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_soft = t
	return _soft


static func make_particles(c1: Color, c2: Color, amount: int, lifetime: float, size: float, additive: bool = true) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = maxi(1, amount)
	p.lifetime = lifetime
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.4
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.texture = soft_texture()
	p.scale_amount_min = size * 0.6 / 16.0
	p.scale_amount_max = size / 16.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(c2, 1.0))
	grad.set_color(1, Color(c1, 0.0))
	p.color_ramp = grad
	if additive:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = mat
	return p


static func sparks(parent: Node, pos: Vector2, color: Color, amount: int = 16, speed: float = 260.0, lifetime: float = 0.45, size: float = 6.0) -> void:
	var p := make_particles(color, color.lightened(0.5), amount, lifetime, size)
	p.one_shot = true
	p.explosiveness = 0.95
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.8
	p.damping_max = speed * 1.2
	p.position = pos
	p.z_index = 20
	parent.add_child(p)
	p.emitting = true
	parent.get_tree().create_timer(lifetime + 0.2).timeout.connect(p.queue_free)


static func _effect(parent: Node, pos: Vector2, style: VFXEffect.Style, c1: Color, c2: Color, radius: float, duration: float) -> VFXEffect:
	var e := VFXEffect.new()
	e.style = style
	e.color = c1
	e.color2 = c2
	e.radius = radius
	e.duration = duration
	e.position = pos
	parent.add_child(e)
	return e


static func burst(parent: Node, pos: Vector2, c1: Color, c2: Color, radius: float, duration: float = 0.35) -> void:
	var e := _effect(parent, pos, VFXEffect.Style.BURST, c1, c2, radius, duration)
	e.z_index = 15


static func cast_ring(parent: Node, pos: Vector2, color: Color) -> void:
	_effect(parent, pos, VFXEffect.Style.CAST_RING, color, color, 50.0, 0.3)


static func area_warning(parent: Node, pos: Vector2, radius: float, delay: float, c1: Color, c2: Color) -> VFXEffect:
	return _effect(parent, pos, VFXEffect.Style.WARNING, c1, c2, radius, maxf(delay, 0.05))


static func star_fall(parent: Node, pos: Vector2, radius: float, c1: Color, c2: Color) -> void:
	var e := _effect(parent, pos, VFXEffect.Style.STARFALL, c2, c1, radius, 0.7)
	e.z_index = 30
	sparks(parent, pos, c1, 40, 520.0, 0.7, 12.0)


static func shockwave(parent: Node, pos: Vector2, radius: float, c1: Color, c2: Color) -> void:
	_effect(parent, pos, VFXEffect.Style.SHOCKWAVE, c1, c2, radius, 0.6)
	var fire := make_particles(c1, c2, 60, 0.8, 16.0)
	fire.one_shot = true
	fire.explosiveness = 0.9
	fire.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
	fire.emission_sphere_radius = radius * 0.25
	fire.initial_velocity_min = radius * 0.8
	fire.initial_velocity_max = radius * 1.6
	fire.damping_min = radius
	fire.damping_max = radius * 1.4
	fire.position = pos
	fire.z_index = 20
	parent.add_child(fire)
	fire.emitting = true
	parent.get_tree().create_timer(1.0).timeout.connect(fire.queue_free)


static func floating_text(parent: Node, pos: Vector2, text: String, color: Color, size: int = 30, duration: float = 0.9) -> void:
	var e := _effect(parent, pos, VFXEffect.Style.TEXT, color, color, 0.0, duration)
	e.text = text
	e.font_size = size
	e.position += Vector2(randf_range(-14, 14), 0)
