class_name PlayerPanel
extends Control
## Panel superior con retrato, nombre y barra de vida de un jugador.

const OUTLINE := Color("1d0f3a")

var mirrored: bool = false
var is_local: bool = false
var stats: CharacterStats
var shield_active: bool = false

var _bar: HealthBar
var _name: Label
var _portrait: CharacterView
var _t: float = 0.0


func setup(p_stats: CharacterStats, p_name: String, p_local: bool, p_mirrored: bool) -> void:
	stats = p_stats
	is_local = p_local
	mirrored = p_mirrored
	custom_minimum_size = Vector2(440, 100)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_portrait = CharacterView.new()
	_portrait.show_overhead = false
	_portrait.show_ring = false
	_portrait.setup(stats, p_name, p_local)
	_portrait.scale = Vector2(0.62, 0.62)
	_portrait.facing = Vector2.LEFT if mirrored else Vector2.RIGHT
	add_child(_portrait)

	_name = Label.new()
	_name.text = p_name + ("  (TÚ)" if p_local else "")
	_name.add_theme_font_size_override("font_size", 26)
	_name.add_theme_constant_override("outline_size", 8)
	_name.add_theme_color_override("font_outline_color", OUTLINE)
	_name.add_theme_color_override("font_color", Color("caffdc") if p_local else Color("ffd0d4"))
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if mirrored else HORIZONTAL_ALIGNMENT_LEFT
	_name.clip_text = true
	add_child(_name)

	_bar = HealthBar.new()
	_bar.mirrored = mirrored
	_bar.fill_color = Color("4cf08a") if p_local else Color("ff5d6c")
	_bar.set_values(stats.max_hp, stats.max_hp)
	add_child(_bar)
	_layout()


func _layout() -> void:
	var portrait_x := size.x - 55.0 if mirrored else 55.0
	_portrait.position = Vector2(portrait_x, 92)
	var x0 := 10.0 if mirrored else 112.0
	_name.position = Vector2(x0, 4)
	_name.size = Vector2(size.x - 125, 34)
	_bar.position = Vector2(x0, 46)
	_bar.size = Vector2(size.x - 125, 30)


func set_hp(hp: float, max_hp: float) -> void:
	_bar.set_values(hp, max_hp)
	_portrait.set_hp(hp)


func flash_hurt() -> void:
	_portrait.play_hurt()


func set_dead() -> void:
	_portrait.play_death()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.05, 0.18, 0.78)
	sb.set_corner_radius_all(26)
	sb.set_border_width_all(3)
	sb.border_color = Color(1, 1, 1, 0.12)
	draw_style_box(sb, Rect2(Vector2(0, 0), Vector2(size.x, 88)))
	var pc := Vector2(size.x - 55.0 if mirrored else 55.0, 44)
	var ring := Color("5dff9d") if is_local else Color("ff5d6c")
	draw_circle(pc, 46, OUTLINE, true, -1.0, true)
	draw_circle(pc, 42, stats.primary_color.darkened(0.35) if stats else Color.GRAY, true, -1.0, true)
	draw_arc(pc, 42, 0, TAU, 40, ring, 4.0, true)
	if shield_active:
		var a := 0.6 + sin(_t * 8.0) * 0.3
		draw_arc(pc, 50, 0, TAU, 40, Color(0.6, 0.95, 1.0, a), 5.0, true)
