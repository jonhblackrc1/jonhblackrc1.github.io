extends Screen
## Unirse a una partida introduciendo el código de sala.

var _code: LineEdit
var _status: Label
var _join_btn: Button
var _pending_code: String = ""


func _build() -> void:
	Game.mode = Game.Mode.ONLINE
	add_side_character("jose", false, 2.0)
	var col := UIKit.fullscreen_center(content, 20)
	col.add_child(UIKit.label("UNIRSE A PARTIDA", 58, UITheme.GOLD, 12))
	col.add_child(UIKit.label("Escribe el código que te envió tu rival", 28, Color(1, 1, 1, 0.85)))

	_code = LineEdit.new()
	_code.max_length = Protocol.ROOM_CODE_LENGTH
	_code.placeholder_text = "ABCDE"
	_code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code.custom_minimum_size = Vector2(420, 110)
	_code.add_theme_font_size_override("font_size", 80)
	_code.text_changed.connect(_on_code_changed)
	_code.text_submitted.connect(func(_t: String) -> void: _join())
	col.add_child(_code)

	_status = UIKit.label("", 28)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(700, 0)
	col.add_child(_status)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_join_btn = UIKit.button("UNIRSE", UITheme.ORANGE.darkened(0.15), Vector2(300, 76))
	_join_btn.pressed.connect(_join)
	row.add_child(_join_btn)
	var back := UIKit.button("VOLVER", Color(0.3, 0.27, 0.45), Vector2(240, 76))
	back.pressed.connect(_on_back)
	row.add_child(back)
	col.add_child(row)

	Net.connected_to_server.connect(_on_connected)
	Net.connection_failed.connect(_on_failed)
	Net.server_message.connect(_on_server_message)
	Net.room_updated.connect(_on_room)


func _on_code_changed(t: String) -> void:
	var clean := Protocol.sanitize_code(t)
	if clean != t:
		var caret := _code.caret_column
		_code.text = clean
		_code.caret_column = mini(caret, clean.length())


func _join() -> void:
	var code := Protocol.sanitize_code(_code.text)
	if code.length() != Protocol.ROOM_CODE_LENGTH:
		_set_status("El código tiene %d caracteres." % Protocol.ROOM_CODE_LENGTH, Color("ffb35c"))
		return
	_pending_code = code
	_join_btn.disabled = true
	if Net.is_online():
		_set_status("Buscando la sala %s..." % code, Color.WHITE)
		Net.join_room(code)
	else:
		_set_status("Conectando con el servidor...", Color.WHITE)
		Net.connect_to_server(Game.server_host, Game.server_port)


func _on_connected() -> void:
	if not _pending_code.is_empty():
		_set_status("Buscando la sala %s..." % _pending_code, Color.WHITE)
		Net.join_room(_pending_code)


func _on_failed(reason: String) -> void:
	_join_btn.disabled = false
	_set_status(reason, Color("ff7b7b"))


func _on_server_message(msg: String) -> void:
	_join_btn.disabled = false
	_set_status(msg, Color("ffb35c"))


func _on_room(info: Dictionary) -> void:
	for p in info.get("players", []):
		if int(p["id"]) == Net.my_id:
			_set_status("¡Te uniste a la sala %s!" % info.get("code", ""), UITheme.GREEN)
			Game.goto("select")
			return


func _set_status(t: String, c: Color) -> void:
	_status.text = t
	_status.add_theme_color_override("font_color", c)


func _on_back() -> void:
	Net.leave_room()
	Net.disconnect_from_server()
	Game.goto("menu")
