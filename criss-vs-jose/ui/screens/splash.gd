extends Screen
## Pantalla de inicio.

var _hint: Label
var _vs: Label
var _t: float = 0.0
var _left: CharacterView
var _right: CharacterView


func _build() -> void:
	_left = add_side_character("criss", true, 2.8)
	_right = add_side_character("jose", false, 2.8)
	var col := UIKit.fullscreen_center(content, 16)
	var title := UIKit.title(120)
	col.add_child(title)
	_vs = title.get_node("VS")
	var sub := UIKit.label("DUELO EN LA ARENA ARCANA", 30, Color(1, 1, 1, 0.85), 8)
	col.add_child(sub)
	col.add_child(UIKit.spacer(60))
	_hint = UIKit.label("TOCA PARA EMPEZAR", 36, UITheme.GOLD, 10)
	col.add_child(_hint)
	var ver := UIKit.label("v" + str(ProjectSettings.get_setting("application/config/version", "0.1")), 18, Color(1, 1, 1, 0.5))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = Vector2(-120, -40)
	add_child(ver)
	await get_tree().process_frame
	UIKit.pop_in(title, 0.1)
	UIKit.pop_in(sub, 0.35)
	if Game.autodemo:
		print("AUTODEMO: pantalla de inicio")
		await get_tree().create_timer(2.0).timeout
		Game.goto("menu")


func _process(delta: float) -> void:
	_t += delta
	if _hint != null:
		_hint.modulate.a = 0.55 + 0.45 * sin(_t * 4.0)
	if _vs != null:
		_vs.pivot_offset = _vs.size * 0.5
		_vs.rotation = sin(_t * 3.0) * 0.08
	# Los personajes "se preparan" lanzando de vez en cuando.
	if fmod(_t, 2.6) < 0.02 and _left != null:
		_left.play_cast(0, Vector2.RIGHT)
	if fmod(_t + 1.3, 2.6) < 0.02 and _right != null:
		_right.play_cast(0, Vector2.LEFT)


func _input(event: InputEvent) -> void:
	var go := false
	if event is InputEventScreenTouch and event.pressed:
		go = true
	elif event is InputEventKey and event.pressed and not event.echo:
		go = true
	if go and _t > 0.4:
		set_process_input(false)
		Audio.play(&"ui_click")
		Game.goto("menu")


func _on_back() -> void:
	get_tree().quit()
