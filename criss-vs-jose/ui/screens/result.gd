extends Screen
## Pantalla de victoria / derrota / empate.

var _status: Label
var _rematch: Button
var _won: bool = false
var _draw: bool = false
var _t: float = 0.0
var _confetti: CPUParticles2D


func _build() -> void:
	var r := Game.last_result
	var my_id := int(r.get("my_id", 1))
	var enemy_id := int(r.get("enemy_id", 2))
	var winner := int(r.get("winner", -1))
	_won = winner == my_id
	_draw = winner == 0
	var players: Dictionary = r.get("players", {})
	var my_char := str(players.get(my_id, {}).get("char", Game.selected_char))
	var enemy_char := str(players.get(enemy_id, {}).get("char", CharacterDB.other(my_char)))

	# Personajes: el ganador salta de alegría, el perdedor queda K.O.
	var me := add_side_character(my_char, true, 2.6)
	var enemy := add_side_character(enemy_char, false, 2.6)
	me.fall_on_death = false
	enemy.fall_on_death = false
	if _won:
		me.play_victory()
		enemy.play_death()
	elif not _draw:
		enemy.play_victory()
		me.play_death()

	var col := UIKit.fullscreen_center(content, 14)
	var title_text := "¡VICTORIA!" if _won else ("¡EMPATE!" if _draw else "DERROTA")
	var title_col := UITheme.GOLD if _won else (Color.WHITE if _draw else Color("ff6b7a"))
	var title := UIKit.label(title_text, 110, title_col, 18)
	col.add_child(title)
	var reason := str(r.get("reason", ""))
	var sub := ""
	match reason:
		"ko":
			sub = "¡Por K.O.!" if _won else "Has caído en combate..."
		"time":
			sub = "Se acabó el tiempo: gana quien conserva más vida."
		"forfeit":
			sub = "Tu rival abandonó la partida." if _won else "Abandonaste la partida."
	col.add_child(UIKit.label(sub, 28, Color(1, 1, 1, 0.85), 6))

	var stats: Dictionary = r.get("stats", {})
	var mine: Dictionary = stats.get(my_id, {})
	var theirs: Dictionary = stats.get(enemy_id, {})
	var panel := UIKit.panel()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 36)
	grid.add_theme_constant_override("v_separation", 6)
	panel.add_child(grid)
	for cell in ["", "TÚ", "RIVAL",
			"Daño causado", str(mine.get("dmg", 0)), str(theirs.get("dmg", 0)),
			"Impactos", str(mine.get("hits", 0)), str(theirs.get("hits", 0)),
			"Vida final", "%d / %d" % [int(mine.get("hp", 0)), int(mine.get("max_hp", 0))],
			"%d / %d" % [int(theirs.get("hp", 0)), int(theirs.get("max_hp", 0))]]:
		grid.add_child(UIKit.label(cell, 26))
	col.add_child(panel)

	_status = UIKit.label("", 24, UITheme.GOLD)
	col.add_child(_status)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_rematch = UIKit.button("REVANCHA", UITheme.GREEN.darkened(0.2), Vector2(280, 76))
	_rematch.pressed.connect(_on_rematch)
	row.add_child(_rematch)
	if Game.mode == Game.Mode.LOCAL:
		var change := UIKit.button("PERSONAJE", UITheme.PURPLE, Vector2(260, 76))
		change.pressed.connect(func() -> void: Game.goto("select"))
		row.add_child(change)
	var menu := UIKit.button("MENÚ", Color(0.3, 0.27, 0.45), Vector2(200, 76))
	menu.pressed.connect(_on_back)
	row.add_child(menu)
	col.add_child(row)

	if Game.mode == Game.Mode.ONLINE:
		Net.room_updated.connect(_on_room)
		Net.opponent_left.connect(_on_opponent_left)
		if bool(r.get("opponent_left", false)):
			_on_opponent_left()

	if _won:
		_spawn_confetti()
		Audio.play(&"victory")
	elif _draw:
		Audio.play(&"count")
	else:
		Audio.play(&"defeat")
	Audio.stop_music()
	_animate_in.call_deferred(col)
	if Game.autodemo:
		print("AUTODEMO: resultado ganador=%d motivo=%s" % [winner, reason])
		get_tree().create_timer(4.0).timeout.connect(func() -> void: Game.goto("menu"))


func _animate_in(col: Control) -> void:
	var i := 0
	for c in col.get_children():
		UIKit.pop_in(c, 0.08 * i)
		i += 1


func _spawn_confetti() -> void:
	_confetti = CPUParticles2D.new()
	_confetti.amount = 120
	_confetti.lifetime = 4.0
	_confetti.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_confetti.emission_rect_extents = Vector2(get_viewport_rect().size.x * 0.5, 10)
	_confetti.position = Vector2(get_viewport_rect().size.x * 0.5, -20)
	_confetti.direction = Vector2.DOWN
	_confetti.spread = 25.0
	_confetti.gravity = Vector2(0, 160)
	_confetti.initial_velocity_min = 60.0
	_confetti.initial_velocity_max = 180.0
	_confetti.angular_velocity_min = -360.0
	_confetti.angular_velocity_max = 360.0
	_confetti.scale_amount_min = 6.0
	_confetti.scale_amount_max = 12.0
	var g := Gradient.new()
	g.set_color(0, Color("ffd84d"))
	g.set_color(1, Color("c77dff"))
	g.add_point(0.33, Color("ff7a1a"))
	g.add_point(0.66, Color("36d6e7"))
	_confetti.color_initial_ramp = g
	add_child(_confetti)
	_confetti.emitting = true


func _process(delta: float) -> void:
	_t += delta


func _on_rematch() -> void:
	if Game.mode == Game.Mode.LOCAL:
		Game.start_local_match(Game.selected_char)
		return
	if not Net.is_online():
		_status.text = "Sin conexión con el servidor."
		return
	Net.request_rematch()
	_rematch.disabled = true
	_status.text = "Esperando a que tu rival acepte la revancha..."


func _on_room(info: Dictionary) -> void:
	var state := int(info.get("state", -1))
	if state == Protocol.RoomState.LOBBY and info.get("players", []).size() >= 2:
		Game.goto("select")
		return
	for p in info.get("players", []):
		if int(p["id"]) != Net.my_id and bool(p.get("rematch", false)):
			_status.text = "¡Tu rival quiere la revancha!"


func _on_opponent_left() -> void:
	_rematch.disabled = true
	_status.text = "Tu rival salió de la sala."


func _on_back() -> void:
	if Game.mode == Game.Mode.ONLINE:
		Net.leave_room()
		Net.disconnect_from_server()
	Game.goto("menu")
