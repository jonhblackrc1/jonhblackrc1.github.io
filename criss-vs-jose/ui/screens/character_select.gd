extends Screen
## Selección de personaje (modo local y online).
## En online cada personaje sólo puede elegirlo un jugador y la partida
## empieza cuando ambos pulsan "¡LISTO!".

const OUTLINE := Color("1d0f3a")

var online: bool = false
var selected: String = "criss"
var _cards: Dictionary = {}
var _tags: Dictionary = {}
var _previews: Dictionary = {}
var _details: VBoxContainer
var _status: Label
var _action: Button
var _my_ready: bool = false


func _build() -> void:
	online = Game.mode == Game.Mode.ONLINE
	selected = Game.selected_char if CharacterDB.is_valid(Game.selected_char) else "criss"

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	content.add_child(root)

	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 24)
	header.add_child(UIKit.label("ELIGE PERSONAJE", 50, UITheme.GOLD, 12))
	_status = UIKit.label("", 24, Color(1, 1, 1, 0.9))
	header.add_child(_status)
	root.add_child(header)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 22)
	root.add_child(body)

	for id in CharacterDB.IDS:
		body.add_child(_make_card(id))

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.custom_minimum_size = Vector2(500, 0)
	body.add_child(right)
	var details_panel := UIKit.panel()
	details_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(details_panel)
	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 6)
	details_panel.add_child(_details)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	right.add_child(buttons)
	var back := UIKit.button("VOLVER", Color(0.3, 0.27, 0.45), Vector2(170, 74), 28)
	back.pressed.connect(_on_back)
	buttons.add_child(back)
	_action = UIKit.button("¡LISTO!" if online else "¡A LUCHAR!", UITheme.GREEN.darkened(0.2), Vector2(310, 74), 34)
	_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action.pressed.connect(_on_action)
	buttons.add_child(_action)

	if online:
		Net.room_updated.connect(_on_room)
		Net.match_started.connect(_on_match_started)
		Net.server_message.connect(_on_server_message)
		Net.opponent_left.connect(_on_opponent_left)
		_on_room(Net.room)
	_refresh()


func _make_card(id: String) -> Control:
	var st := CharacterDB.get_stats(id)
	var card := Button.new()
	card.custom_minimum_size = Vector2(270, 520)
	card.focus_mode = Control.FOCUS_NONE
	card.pressed.connect(_on_card.bind(id))
	_cards[id] = card

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 14
	box.offset_right = -14
	box.offset_top = 12
	box.offset_bottom = -12
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)

	var tag := UIKit.label("", 22, UITheme.GOLD, 6)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tag)
	_tags[id] = tag

	var preview := Control.new()
	preview.custom_minimum_size = Vector2(240, 230)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(preview)
	var v := CharacterView.new()
	v.show_overhead = false
	v.show_ring = false
	v.setup(st)
	v.scale = Vector2(2.0, 2.0)
	v.position = Vector2(120, 222)
	v.facing = Vector2.RIGHT if id == "criss" else Vector2.LEFT
	preview.add_child(v)
	_previews[id] = v

	var name_l := UIKit.label(st.display_name.to_upper(), 46, st.primary_color.lightened(0.45), 10)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_l)
	var title_l := UIKit.label(st.title, 22, Color(1, 1, 1, 0.8))
	title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title_l)

	var basic := st.get_ability(0)
	var ult := st.get_ability(3)
	box.add_child(_stat_bar("Vida", st.max_hp / 1200.0, UITheme.GREEN))
	box.add_child(_stat_bar("Velocidad", st.move_speed / 330.0, UITheme.CYAN))
	box.add_child(_stat_bar("Alcance", (basic.projectile_range if basic else 500.0) / 800.0, UITheme.GOLD))
	box.add_child(_stat_bar("Poder", ((ult.damage if ult else 200.0) / 280.0), UITheme.ORANGE))
	return card


func _stat_bar(label_text: String, ratio: float, color: Color) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UIKit.label(label_text, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(100, 26)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(130, 26)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void:
		var r := Rect2(Vector2(0, 7), Vector2(bar.size.x, 13))
		bar.draw_rect(r.grow(2), OUTLINE)
		bar.draw_rect(r, Color(1, 1, 1, 0.12))
		bar.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.05, 1.0), r.size.y)), color))
	row.add_child(bar)
	return row


func _refresh() -> void:
	var rival_char := ""
	var rival_ready := false
	if online:
		var opp := Net.get_room_opponent()
		rival_char = str(opp.get("char", ""))
		rival_ready = bool(opp.get("ready", false))
	for id in _cards:
		var card: Button = _cards[id]
		var st := CharacterDB.get_stats(id)
		var is_sel: bool = id == selected
		var is_rival: bool = id == rival_char
		var sb := UITheme.panel_box(Color(0.1, 0.06, 0.24, 0.9) if not is_sel else st.primary_color.darkened(0.45), 26)
		sb.border_color = UITheme.GOLD if is_sel else (Color("ff5d6c") if is_rival else Color(1, 1, 1, 0.15))
		sb.set_border_width_all(6 if is_sel or is_rival else 3)
		for s in ["normal", "hover", "pressed", "disabled"]:
			card.add_theme_stylebox_override(s, sb)
		var tag: Label = _tags[id]
		if is_sel and is_rival:
			tag.text = "TÚ"
		elif is_sel:
			tag.text = "TÚ" + (" · ¡LISTO!" if _my_ready else "")
		elif is_rival:
			tag.text = "RIVAL" + (" · ¡LISTO!" if rival_ready else "")
		else:
			tag.text = ""
		tag.add_theme_color_override("font_color", Color("ff8a95") if is_rival and not is_sel else UITheme.GOLD)
		var v: CharacterView = _previews[id]
		v.modulate = Color(1, 1, 1, 1) if is_sel or is_rival else Color(0.75, 0.75, 0.85, 0.9)
	_fill_details()
	if online:
		_action.text = "CANCELAR LISTO" if _my_ready else "¡LISTO!"
		var players: Array = Net.room.get("players", [])
		if players.size() < 2:
			_status.text = "Esperando rival · Código %s" % Net.room.get("code", "")
		elif _my_ready and not rival_ready:
			_status.text = "Esperando a que el rival esté listo..."
		elif rival_ready and not _my_ready:
			_status.text = "¡El rival está listo!"
		else:
			_status.text = "Sala %s" % Net.room.get("code", "")


func _fill_details() -> void:
	for c in _details.get_children():
		c.queue_free()
	var st := CharacterDB.get_stats(selected)
	var head := UIKit.label(st.display_name.to_upper() + " · " + st.title, 30, st.primary_color.lightened(0.5), 8)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_details.add_child(head)
	var desc := UIKit.label(st.description, 20, Color(1, 1, 1, 0.85))
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(430, 0)
	_details.add_child(desc)
	var kinds := ["BÁSICO", "ESPECIAL", "DEFENSA", "DEFINITIVA"]
	for i in st.abilities.size():
		var ab := st.get_ability(i)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var icon := AbilityButton.new()
		icon.interactive = false
		icon.setup(i, ab, 27.0)
		row.add_child(icon)
		var txt := VBoxContainer.new()
		txt.add_theme_constant_override("separation", -2)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var n := UIKit.label("%s  ·  %s" % [ab.display_name, kinds[i]], 22, ab.color.lightened(0.35))
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		txt.add_child(n)
		var info := "Daño %d · Recarga %ss" % [int(ab.damage), str(snappedf(ab.cooldown, 0.01))] if ab.is_offensive() \
			else "Reduce %d%% el daño · Recarga %ss" % [int(ab.shield_reduction * 100), str(snappedf(ab.cooldown, 0.01))]
		var d := UIKit.label(info, 17, Color(1, 1, 1, 0.75))
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		txt.add_child(d)
		row.add_child(txt)
		_details.add_child(row)


func _on_card(id: String) -> void:
	if online:
		var opp := Net.get_room_opponent()
		if str(opp.get("char", "")) == id:
			_status.text = "Ese personaje ya lo eligió tu rival."
			return
		Net.pick_character(id)
		_my_ready = false
	selected = id
	Game.selected_char = id
	Game.save_settings()
	var v: CharacterView = _previews[id]
	v.play_cast(0, Vector2.RIGHT if id == "criss" else Vector2.LEFT)
	_refresh()


func _on_action() -> void:
	if online:
		if Net.room.get("players", []).size() < 2:
			_status.text = "Todavía no hay rival en la sala."
			return
		Net.set_ready(not _my_ready)
	else:
		Game.start_local_match(selected)


func _on_room(info: Dictionary) -> void:
	if info.is_empty():
		return
	var me := Net.get_room_player(Net.my_id)
	if not me.is_empty():
		selected = str(me["char"])
		_my_ready = bool(me["ready"])
	_refresh()


func _on_match_started(cfg: Dictionary) -> void:
	Game.match_config = cfg
	Game.goto("arena")


func _on_server_message(msg: String) -> void:
	_status.text = msg


func _on_opponent_left() -> void:
	_status.text = "Tu rival salió de la sala. Esperando a otro rival..."


func _on_back() -> void:
	if online:
		Net.leave_room()
		Net.disconnect_from_server()
	Game.goto("menu")
