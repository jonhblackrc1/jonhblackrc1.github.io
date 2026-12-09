class_name HUD
extends CanvasLayer
## Interfaz de combate: barras de vida, temporizador, joystick (abajo a la
## izquierda) y los 4 botones de habilidad (abajo a la derecha).

signal ability_pressed(slot: int)
signal ability_released(slot: int)
signal pause_pressed

const OUTLINE := Color("1d0f3a")
const KEY_HINTS := ["J", "K", "L", "I"]

var joystick: TouchJoystick
var buttons: Array[AbilityButton] = []
var me_panel: PlayerPanel
var enemy_panel: PlayerPanel

var _root: Control
var _timer_label: Label
var _banner: Label
var _ping_label: Label
var _pause_btn: Button
var _indicator: Control
var _indicator_pos: Vector2 = Vector2.ZERO
var _indicator_visible: bool = false
var _indicator_color: Color = Color.RED
var _banner_tween: Tween


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_indicator = Control.new()
	_indicator.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_indicator.draw.connect(_draw_indicator)
	_root.add_child(_indicator)

	joystick = TouchJoystick.new()
	_root.add_child(joystick)

	_timer_label = Label.new()
	_timer_label.text = "90"
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_label.add_theme_font_size_override("font_size", 46)
	_timer_label.add_theme_constant_override("outline_size", 10)
	_timer_label.add_theme_color_override("font_outline_color", OUTLINE)
	_timer_label.size = Vector2(130, 70)
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.08, 0.05, 0.18, 0.78)
	tsb.set_corner_radius_all(22)
	tsb.set_border_width_all(3)
	tsb.border_color = Color(1, 0.85, 0.3, 0.6)
	_timer_label.add_theme_stylebox_override("normal", tsb)
	_root.add_child(_timer_label)

	_ping_label = Label.new()
	_ping_label.add_theme_font_size_override("font_size", 18)
	_ping_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	_ping_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ping_label.size = Vector2(160, 24)
	_root.add_child(_ping_label)

	_pause_btn = UIKit.button("II", Color(0.3, 0.25, 0.45), Vector2(64, 56), 26)
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	_root.add_child(_pause_btn)

	_banner = Label.new()
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 120)
	_banner.add_theme_constant_override("outline_size", 22)
	_banner.add_theme_color_override("font_outline_color", OUTLINE)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	_root.add_child(_banner)

	get_viewport().size_changed.connect(_layout)


func setup(abilities: Array, me_stats: CharacterStats, me_name: String, enemy_stats: CharacterStats, enemy_name: String) -> void:
	me_panel = PlayerPanel.new()
	_root.add_child(me_panel)
	me_panel.setup(me_stats, me_name, true, false)
	enemy_panel = PlayerPanel.new()
	_root.add_child(enemy_panel)
	enemy_panel.setup(enemy_stats, enemy_name, false, true)
	var radii := [82.0, 60.0, 56.0, 66.0]
	for i in abilities.size():
		var b := AbilityButton.new()
		b.setup(i, abilities[i], radii[i], KEY_HINTS[i])
		b.ability_pressed.connect(func(s: int) -> void: ability_pressed.emit(s))
		b.ability_released.connect(func(s: int) -> void: ability_released.emit(s))
		_root.add_child(b)
		buttons.append(b)
	_layout()


func _layout() -> void:
	var vs := _root.get_viewport_rect().size
	var ins := SafeMargin.get_insets(_root)
	var left := ins.x + 18.0
	var right := vs.x - ins.y - 18.0
	joystick.position = Vector2(left - 18.0, vs.y * 0.3)
	joystick.size = Vector2(vs.x * 0.46, vs.y * 0.7)
	joystick.rest_center = Vector2(170, joystick.size.y - 165)

	_timer_label.position = Vector2(vs.x * 0.5 - 65, 14)
	_ping_label.position = Vector2(vs.x * 0.5 - 80, 86)
	_pause_btn.position = Vector2(vs.x * 0.5 - 32, 112)
	_banner.position = Vector2(0, vs.y * 0.28)
	_banner.size = Vector2(vs.x, 200)
	if me_panel != null:
		var pw := minf(440.0, vs.x * 0.5 - 100.0)
		me_panel.size = Vector2(pw, 100)
		me_panel.position = Vector2(left, 12)
		me_panel._layout()
		enemy_panel.size = Vector2(pw, 100)
		enemy_panel.position = Vector2(right - pw, 12)
		enemy_panel._layout()
	var base := Vector2(right - 112.0, vs.y - 118.0)
	var offsets := [Vector2.ZERO, Vector2(-178, 28), Vector2(-142, -128), Vector2(4, -192)]
	for i in buttons.size():
		var b := buttons[i]
		b.position = base + offsets[i] - b.size * 0.5


func set_timer(seconds: float) -> void:
	var s := ceili(seconds)
	_timer_label.text = str(s)
	_timer_label.add_theme_color_override("font_color", Color("ff5d5d") if s <= 10 else Color.WHITE)


func set_ping(ms: float) -> void:
	if ms <= 0.0:
		_ping_label.text = ""
		return
	_ping_label.text = "%d ms" % int(ms)
	_ping_label.add_theme_color_override("font_color", Color("7dff9e") if ms < 90 else (Color("ffd84d") if ms < 180 else Color("ff6b6b")))


func set_cooldown(slot: int, remaining: float, total: float) -> void:
	if slot < buttons.size():
		buttons[slot].set_cooldown(remaining, total)


func is_ability_held(slot: int) -> bool:
	return slot < buttons.size() and buttons[slot].held


func show_banner(text: String, color: Color, hold: float = 0.8, size_px: int = 120) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.add_theme_font_size_override("font_size", size_px)
	_banner.visible = true
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2(2.2, 2.2)
	_banner.modulate.a = 0.0
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.15)
	if hold >= 0.0:
		_banner_tween.chain().tween_interval(hold)
		_banner_tween.chain().tween_property(_banner, "modulate:a", 0.0, 0.25)


func set_controls_visible(v: bool) -> void:
	joystick.visible = v
	for b in buttons:
		b.visible = v
	_pause_btn.visible = v


func set_offscreen_indicator(visible_flag: bool, screen_pos: Vector2 = Vector2.ZERO, color: Color = Color.RED) -> void:
	_indicator_visible = visible_flag
	_indicator_pos = screen_pos
	_indicator_color = color
	_indicator.queue_redraw()


func _draw_indicator() -> void:
	if not _indicator_visible:
		return
	var vs := _root.get_viewport_rect().size
	var center := vs * 0.5
	var dir := (_indicator_pos - center).normalized()
	var margin := 60.0
	var rect := Rect2(Vector2(margin, margin + 110), vs - Vector2(margin * 2, margin * 2 + 110))
	# Punto en el borde de la pantalla en dirección al rival.
	var t := INF
	if dir.x != 0.0:
		t = minf(t, ((rect.end.x if dir.x > 0 else rect.position.x) - center.x) / dir.x)
	if dir.y != 0.0:
		t = minf(t, ((rect.end.y if dir.y > 0 else rect.position.y) - center.y) / dir.y)
	var p := center + dir * t
	var side := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([p + dir * 26, p - dir * 8 + side * 18, p - dir * 8 - side * 18])
	_indicator.draw_colored_polygon(pts, OUTLINE)
	var inner := PackedVector2Array([p + dir * 19, p - dir * 3 + side * 12, p - dir * 3 - side * 12])
	_indicator.draw_colored_polygon(inner, _indicator_color)
