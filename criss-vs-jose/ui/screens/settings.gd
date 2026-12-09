extends Screen
## Ajustes: servidor online, dificultad de la CPU y volumen.

var _host: LineEdit
var _port: LineEdit
var _status: Label
var _skill: HSlider
var _music: HSlider
var _sfx: HSlider


func _build() -> void:
	var col := UIKit.fullscreen_center(content, 12)
	col.add_child(UIKit.label("AJUSTES", 60, UITheme.GOLD, 12))
	var panel := UIKit.panel()
	col.add_child(panel)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	panel.add_child(grid)

	grid.add_child(_row_label("Servidor"))
	_host = LineEdit.new()
	_host.text = Game.server_host
	_host.placeholder_text = "ej. 203.0.113.10 o mi-servidor.com"
	_host.custom_minimum_size = Vector2(520, 58)
	grid.add_child(_host)

	grid.add_child(_row_label("Puerto UDP"))
	_port = LineEdit.new()
	_port.text = str(Game.server_port)
	_port.custom_minimum_size = Vector2(200, 58)
	_port.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	grid.add_child(_port)

	grid.add_child(_row_label("Dificultad CPU"))
	_skill = _slider(Game.cpu_skill)
	grid.add_child(_skill)
	grid.add_child(_row_label("Música"))
	_music = _slider(Game.music_volume)
	_music.value_changed.connect(func(v: float) -> void:
		Game.music_volume = v
		Audio.refresh_volume())
	grid.add_child(_music)
	grid.add_child(_row_label("Efectos"))
	_sfx = _slider(Game.sfx_volume)
	_sfx.value_changed.connect(func(v: float) -> void: Game.sfx_volume = v)
	grid.add_child(_sfx)

	_status = UIKit.label("", 24, Color(1, 1, 1, 0.85))
	_status.custom_minimum_size = Vector2(700, 34)
	col.add_child(_status)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	var test := UIKit.button("PROBAR CONEXIÓN", UITheme.CYAN.darkened(0.35), Vector2(340, 70), 28)
	test.pressed.connect(_test_connection)
	row.add_child(test)
	var save := UIKit.button("GUARDAR", UITheme.GREEN.darkened(0.25), Vector2(260, 70), 28)
	save.pressed.connect(func() -> void:
		_apply()
		Game.goto("menu"))
	row.add_child(save)
	col.add_child(row)

	Net.connected_to_server.connect(_on_connected)
	Net.connection_failed.connect(_on_failed)


func _on_connected() -> void:
	_status.text = "¡Conexión correcta con el servidor!"
	_status.add_theme_color_override("font_color", UITheme.GREEN)
	Net.disconnect_from_server()


func _on_failed(reason: String) -> void:
	_status.text = reason
	_status.add_theme_color_override("font_color", Color("ff7b7b"))


func _row_label(t: String) -> Label:
	var l := UIKit.label(t, 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


func _slider(v: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = v
	s.custom_minimum_size = Vector2(420, 44)
	return s


func _apply() -> void:
	Game.server_host = _host.text.strip_edges()
	Game.server_port = clampi(int(_port.text), 1, 65535) if _port.text.is_valid_int() else Protocol.DEFAULT_PORT
	Game.cpu_skill = _skill.value
	Game.music_volume = _music.value
	Game.sfx_volume = _sfx.value
	Game.save_settings()


func _test_connection() -> void:
	_apply()
	_status.text = "Conectando con %s:%d..." % [Game.server_host, Game.server_port]
	_status.add_theme_color_override("font_color", Color.WHITE)
	Net.connect_to_server(Game.server_host, Game.server_port)


func _on_back() -> void:
	_apply()
	Net.disconnect_from_server()
	Game.goto("menu")
