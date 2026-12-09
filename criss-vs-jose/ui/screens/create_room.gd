extends Screen
## Crear partida online: conecta con el servidor, crea una sala y muestra el
## código único para compartirlo con el rival.

var _status: Label
var _code_panel: PanelContainer
var _code_label: Label
var _copy_btn: Button
var _retry_btn: Button
var _t: float = 0.0


func _build() -> void:
	Game.mode = Game.Mode.ONLINE
	add_side_character("criss", true, 2.0)
	var col := UIKit.fullscreen_center(content, 18)
	col.add_child(UIKit.label("CREAR PARTIDA", 58, UITheme.GOLD, 12))

	_code_panel = UIKit.panel(Color(0.12, 0.06, 0.28, 0.92))
	var inner := VBoxContainer.new()
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(UIKit.label("CÓDIGO DE SALA", 26, Color(1, 1, 1, 0.75)))
	_code_label = UIKit.label("-----", 110, Color.WHITE, 16)
	inner.add_child(_code_label)
	inner.add_child(UIKit.label("Comparte este código con tu rival", 24, Color(1, 1, 1, 0.75)))
	_code_panel.add_child(inner)
	_code_panel.custom_minimum_size = Vector2(560, 0)
	_code_panel.visible = false
	col.add_child(_code_panel)

	_status = UIKit.label("Conectando con el servidor...", 30)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(700, 0)
	col.add_child(_status)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_copy_btn = UIKit.button("COPIAR CÓDIGO", UITheme.CYAN.darkened(0.35), Vector2(320, 72), 28)
	_copy_btn.visible = false
	_copy_btn.pressed.connect(_copy_code)
	row.add_child(_copy_btn)
	_retry_btn = UIKit.button("REINTENTAR", UITheme.PURPLE, Vector2(280, 72), 28)
	_retry_btn.visible = false
	_retry_btn.pressed.connect(_connect)
	row.add_child(_retry_btn)
	var cancel := UIKit.button("CANCELAR", UITheme.RED.darkened(0.1), Vector2(260, 72), 28)
	cancel.pressed.connect(_on_back)
	row.add_child(cancel)
	col.add_child(row)

	Net.connected_to_server.connect(_on_connected)
	Net.connection_failed.connect(_on_failed)
	Net.server_message.connect(_on_server_message)
	Net.room_updated.connect(_on_room)
	_connect()


func _connect() -> void:
	_retry_btn.visible = false
	_status.text = "Conectando con el servidor %s..." % Game.server_host
	_status.add_theme_color_override("font_color", Color.WHITE)
	if Net.is_online():
		Net.create_room()
	else:
		Net.connect_to_server(Game.server_host, Game.server_port)


func _on_connected() -> void:
	_status.text = "Creando sala..."
	Net.create_room()


func _on_failed(reason: String) -> void:
	_status.text = reason
	_status.add_theme_color_override("font_color", Color("ff7b7b"))
	_retry_btn.visible = true


func _on_server_message(msg: String) -> void:
	_status.text = msg
	_status.add_theme_color_override("font_color", Color("ffb35c"))


func _on_room(info: Dictionary) -> void:
	var code := str(info.get("code", ""))
	if code.is_empty():
		return
	if not _code_panel.visible:
		_code_panel.visible = true
		_copy_btn.visible = true
		UIKit.pop_in(_code_panel)
		Audio.play(&"shield")
	_code_label.text = code
	var players: Array = info.get("players", [])
	if players.size() >= 2:
		_status.text = "¡Rival conectado! Preparando la selección de personaje..."
		_status.add_theme_color_override("font_color", UITheme.GREEN)
		Game.goto("select")
	else:
		_status.text = "Esperando a que tu rival se una con el código..."


func _copy_code() -> void:
	DisplayServer.clipboard_set(_code_label.text)
	_copy_btn.text = "¡COPIADO!"


func _process(delta: float) -> void:
	_t += delta
	if _code_panel != null and _code_panel.visible and Net.room.get("players", []).size() < 2:
		_code_label.modulate = Color.WHITE.lerp(UITheme.GOLD, 0.5 + 0.5 * sin(_t * 3.0))


func _on_back() -> void:
	Net.leave_room()
	Net.disconnect_from_server()
	Game.goto("menu")
