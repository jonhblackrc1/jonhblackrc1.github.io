extends Screen
## Menú principal.

var _name_edit: LineEdit


func _build() -> void:
	Game.mode = Game.Mode.LOCAL
	Net.disconnect_from_server()
	add_side_character("criss", true, 2.2)
	add_side_character("jose", false, 2.2)
	var col := UIKit.fullscreen_center(content, 14)
	col.add_child(UIKit.title(72))

	if not Game.pending_notice.is_empty():
		col.add_child(notice_panel(Game.pending_notice))
		Game.pending_notice = ""

	var name_row := HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", 12)
	name_row.add_child(UIKit.label("Tu nombre:", 28))
	_name_edit = LineEdit.new()
	_name_edit.text = Game.player_name
	_name_edit.max_length = Protocol.MAX_NAME_LENGTH
	_name_edit.custom_minimum_size = Vector2(300, 60)
	_name_edit.placeholder_text = "Escribe tu nombre"
	_name_edit.text_changed.connect(_on_name_changed)
	name_row.add_child(_name_edit)
	col.add_child(name_row)

	var b_cpu := UIKit.button("JUGAR CONTRA LA CPU", UITheme.GREEN.darkened(0.25), Vector2(460, 74))
	b_cpu.pressed.connect(func() -> void:
		_save_name()
		Game.mode = Game.Mode.LOCAL
		Game.goto("select"))
	col.add_child(b_cpu)

	var b_create := UIKit.button("CREAR PARTIDA ONLINE", UITheme.PURPLE, Vector2(460, 74))
	b_create.pressed.connect(func() -> void:
		_save_name()
		Game.goto("create"))
	col.add_child(b_create)

	var b_join := UIKit.button("UNIRSE CON CÓDIGO", UITheme.ORANGE.darkened(0.15), Vector2(460, 74))
	b_join.pressed.connect(func() -> void:
		_save_name()
		Game.goto("join"))
	col.add_child(b_join)

	var b_settings := UIKit.button("AJUSTES", Color(0.3, 0.27, 0.45), Vector2(460, 64), 28)
	b_settings.pressed.connect(func() -> void:
		_save_name()
		Game.goto("settings"))
	col.add_child(b_settings)

	_animate_in.call_deferred(col)
	if Game.autodemo:
		print("AUTODEMO: menú principal")
		get_tree().create_timer(2.0).timeout.connect(func() -> void: Game.start_local_match("criss"))


func _animate_in(col: Control) -> void:
	var i := 0
	for c in col.get_children():
		UIKit.pop_in(c, 0.05 * i)
		i += 1


func _on_name_changed(_t: String) -> void:
	Game.player_name = Protocol.sanitize_name(_name_edit.text)


func _save_name() -> void:
	Game.player_name = Protocol.sanitize_name(_name_edit.text)
	Game.save_settings()


func _on_back() -> void:
	get_tree().quit()
