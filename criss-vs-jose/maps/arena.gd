class_name Arena
extends Node2D
## Escena de combate. Une la lógica (MatchSim), la red, los gráficos y el HUD.
##
## - Modo LOCAL: ejecuta MatchSim en el dispositivo contra la CPU (BotAI).
## - Modo ONLINE: el servidor ejecuta MatchSim; aquí se envían las entradas,
##   se predice el movimiento propio (con reconciliación) y se interpola el
##   del rival a partir de las instantáneas del servidor.

const INTERP_DELAY := 0.1
const SNAP_CORRECTION := 160.0

@onready var map: ArenaMap = $World/Map
@onready var ground_fx: Node2D = $World/GroundFX
@onready var entities: Node2D = $World/Entities
@onready var projectiles_layer: Node2D = $World/Projectiles
@onready var fx: Node2D = $World/Effects
@onready var camera: Camera2D = $Camera
@onready var hud: HUD = $HUD

var online: bool = false
var geometry: ArenaGeometry
var sim: MatchSim
var bot: BotAI
var _autoplay_bot: BotAI
var my_id: int = 1
var enemy_id: int = 2
var player_cfg: Dictionary = {}
var stats_by_id: Dictionary = {}
var views: Dictionary = {}
var projectile_views: Dictionary = {}
var area_views: Dictionary = {}
var hp: Dictionary = {}
var phase: int = MatchSim.Phase.COUNTDOWN
var phase_time: float = MatchSim.COUNTDOWN_TIME
var time_left: float = MatchSim.DEFAULT_DURATION
var over: bool = false
var cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
var cast_pending: Array[float] = [0.0, 0.0, 0.0, 0.0]

var _shake: float = 0.0
var _last_count: int = -1
var _pause_layer: CanvasLayer

# Red
var _input_seq: int = 0
var _pred_pos: Vector2 = Vector2.ZERO
var _pred_history: Array = []
var _remote_buffer: Array = []
var _my_alive: bool = true


func _ready() -> void:
	online = Game.mode == Game.Mode.ONLINE
	Game.last_result = {}
	geometry = ArenaGeometry.create_default()
	map.setup(geometry)
	var cfg := Game.match_config
	my_id = Net.my_id if online else int(cfg.get("local_id", 1))
	var my_cfg := {}
	var enemy_cfg := {}
	for p in cfg.get("players", []):
		var id := int(p["id"])
		player_cfg[id] = p
		var st := CharacterDB.get_stats(str(p["char"]))
		stats_by_id[id] = st
		hp[id] = st.max_hp
		if id == my_id:
			my_cfg = p
		else:
			enemy_id = id
			enemy_cfg = p
		var v := CharacterView.new()
		entities.add_child(v)
		v.setup(st, str(p["name"]), id == my_id)
		v.position = geometry.spawn_points[int(p["slot"]) % geometry.spawn_points.size()]
		v.facing = Vector2.RIGHT if v.position.x < 0 else Vector2.LEFT
		views[id] = v

	var my_stats: CharacterStats = stats_by_id[my_id]
	hud.setup(my_stats.abilities, my_stats, str(my_cfg.get("name", "")),
		stats_by_id[enemy_id], str(enemy_cfg.get("name", "")))
	hud.ability_pressed.connect(_try_cast)
	hud.pause_pressed.connect(_open_pause)
	Game.back_requested.connect(_open_pause)

	_setup_camera()
	if online:
		_pred_pos = views[my_id].position
		Net.snapshot_received.connect(_on_snapshot)
		Net.events_received.connect(_on_events)
		Net.opponent_left.connect(_on_opponent_left)
	else:
		sim = MatchSim.new(geometry, float(cfg.get("duration", MatchSim.DEFAULT_DURATION)))
		var ordered: Array = cfg.get("players", []).duplicate()
		ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
		for p in ordered:
			sim.add_player(int(p["id"]), str(p["name"]), stats_by_id[int(p["id"])])
		bot = BotAI.new(sim, enemy_id, Game.cpu_skill)
		if Game.autoplay:
			_autoplay_bot = BotAI.new(sim, my_id, 0.7)
	Audio.play_music("battle")
	if Game.autodemo:
		print("AUTODEMO: arena iniciada (online=%s)" % online)


func _setup_camera() -> void:
	var b := geometry.bounds.grow(150)
	camera.limit_left = int(b.position.x)
	camera.limit_top = int(b.position.y)
	camera.limit_right = int(b.end.x)
	camera.limit_bottom = int(b.end.y)
	camera.position = views[my_id].position
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	_update_zoom()
	get_viewport().size_changed.connect(_update_zoom)
	camera.reset_smoothing()


func _update_zoom() -> void:
	var vs := get_viewport_rect().size
	var z := clampf(vs.y / 900.0, 0.55, 1.2)
	camera.zoom = Vector2(z, z)


# ==========================================================================
# Entradas
# ==========================================================================

func _read_move_input() -> Vector2:
	if Game.autoplay and online:
		return _autoplay_move()
	var v := hud.joystick.output
	var k := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if k.length() > v.length():
		v = k
	return v.limit_length(1.0)


## Movimiento automático para las pruebas online (mantiene distancia y
## se mueve en círculos alrededor del rival).
func _autoplay_move() -> Vector2:
	var me: CharacterView = views[my_id]
	var enemy: CharacterView = views[enemy_id]
	var to_enemy := enemy.position - me.position
	var dist := to_enemy.length()
	var dir := to_enemy / dist if dist > 1.0 else Vector2.RIGHT
	var t := Time.get_ticks_msec() / 1000.0
	var v := dir.orthogonal() * (1.0 if fmod(t, 4.0) < 2.0 else -1.0)
	if dist > 420.0:
		v += dir
	elif dist < 250.0:
		v -= dir
	return v.limit_length(1.0)


func _try_cast(slot: int) -> void:
	if over or phase != MatchSim.Phase.FIGHT:
		return
	if online:
		if cooldowns[slot] > 0.05 or cast_pending[slot] > 0.0 or not _my_alive:
			return
		cast_pending[slot] = 0.25
		Net.request_cast(slot)
	else:
		sim.try_cast(my_id, slot)


func _physics_process(delta: float) -> void:
	var move := _read_move_input() if not over else Vector2.ZERO
	for slot in 4:
		if hud.is_ability_held(slot) or Input.is_action_pressed("ability_%d" % (slot + 1)):
			_try_cast(slot)
	if Game.autoplay and online and randf() < 0.08:
		_try_cast([0, 0, 0, 1, 2, 3][randi() % 6])
	if online:
		_physics_online(delta, move)
	else:
		_physics_local(delta, move)


func _physics_local(delta: float, move: Vector2) -> void:
	sim.set_input(my_id, move)
	if _autoplay_bot != null:
		_autoplay_bot.update(delta)
	bot.update(delta)
	sim.step(delta)
	for ev in sim.take_events():
		_handle_event(ev)
	phase = sim.phase
	phase_time = sim.phase_time
	time_left = sim.time_left
	for pid in sim.player_order:
		var p := sim.get_player(pid)
		var v: CharacterView = views[pid]
		v.position = p.pos
		v.facing = p.facing
		v.moving = p.moving
		v.hp = p.hp
		v.shield_time = p.shield_time
		hp[pid] = p.hp
	var me := sim.get_player(my_id)
	for i in 4:
		cooldowns[i] = me.cooldowns[i]


# ==========================================================================
# Red: predicción, reconciliación e interpolación
# ==========================================================================

func _physics_online(delta: float, move: Vector2) -> void:
	_input_seq += 1
	Net.send_input(_input_seq, move)
	var st: CharacterStats = stats_by_id[my_id]
	if phase == MatchSim.Phase.FIGHT and _my_alive and not over:
		_pred_pos = MatchSim.move_body(_pred_pos, move * st.move_speed, st.body_radius, delta, geometry)
	_pred_history.append([_input_seq, _pred_pos])
	if _pred_history.size() > 180:
		_pred_history.pop_front()
	var me: CharacterView = views[my_id]
	me.position = _pred_pos
	me.moving = move.length() > 0.05 and phase == MatchSim.Phase.FIGHT and _my_alive
	if me.moving:
		me.facing = move.normalized()
	for i in 4:
		cooldowns[i] = maxf(0.0, cooldowns[i] - delta)
		cast_pending[i] = maxf(0.0, cast_pending[i] - delta)
	if phase == MatchSim.Phase.FIGHT and not over:
		time_left = maxf(0.0, time_left - delta)
	elif phase == MatchSim.Phase.COUNTDOWN:
		phase_time = maxf(0.0, phase_time - delta)
	_interpolate_remote()


func _on_snapshot(snap: Array) -> void:
	if snap.size() < 4:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if int(snap[1]) != MatchSim.Phase.OVER or not over:
		phase = int(snap[1])
	phase_time = float(snap[2])
	time_left = float(snap[3])
	for i in range(4, snap.size()):
		var e: Array = snap[i]
		var pid := int(e[0])
		if not views.has(pid):
			continue
		var v: CharacterView = views[pid]
		v.hp = float(e[3])
		v.shield_time = float(e[4])
		hp[pid] = v.hp
		if pid == my_id:
			_my_alive = bool(e[7])
			_reconcile(e[1], int(e[6]))
		else:
			_remote_buffer.append({"t": now, "pos": e[1], "facing": e[2], "moving": bool(e[5])})
			if _remote_buffer.size() > 40:
				_remote_buffer.pop_front()


func _reconcile(server_pos: Vector2, acked_seq: int) -> void:
	while not _pred_history.is_empty() and int(_pred_history[0][0]) < acked_seq:
		_pred_history.pop_front()
	var base := _pred_pos
	if not _pred_history.is_empty() and int(_pred_history[0][0]) == acked_seq:
		base = _pred_history[0][1]
	elif not _pred_history.is_empty():
		return
	var err := server_pos - base
	var correction := Vector2.ZERO
	if err.length() > SNAP_CORRECTION:
		correction = err
	elif err.length() > 1.5:
		correction = err * 0.35
	if correction == Vector2.ZERO:
		return
	_pred_pos += correction
	for h in _pred_history:
		h[1] += correction


func _interpolate_remote() -> void:
	if _remote_buffer.is_empty() or not views.has(enemy_id):
		return
	var v: CharacterView = views[enemy_id]
	var render_t := Time.get_ticks_msec() / 1000.0 - INTERP_DELAY
	var newest: Dictionary = _remote_buffer[_remote_buffer.size() - 1]
	if render_t >= float(newest["t"]) or _remote_buffer.size() == 1:
		v.position = v.position.lerp(newest["pos"], 0.5)
		v.facing = newest["facing"]
		v.moving = newest["moving"]
		return
	for i in range(_remote_buffer.size() - 1, 0, -1):
		var a: Dictionary = _remote_buffer[i - 1]
		var b: Dictionary = _remote_buffer[i]
		if float(a["t"]) <= render_t:
			var span := maxf(0.001, float(b["t"]) - float(a["t"]))
			var k := clampf((render_t - float(a["t"])) / span, 0.0, 1.0)
			v.position = (a["pos"] as Vector2).lerp(b["pos"], k)
			v.facing = b["facing"]
			v.moving = b["moving"]
			return


func _on_events(events: Array) -> void:
	for ev in events:
		if ev is Dictionary:
			_handle_event(ev)


func _on_opponent_left() -> void:
	Game.last_result["opponent_left"] = true
	if not over:
		hud.show_banner("RIVAL DESCONECTADO", UITheme.GOLD, 1.5, 64)


# ==========================================================================
# Eventos de combate (iguales en local y online)
# ==========================================================================

func _latency() -> float:
	return clampf(Net.ping_ms / 2000.0, 0.0, 0.25) if online else 0.0


func _ability(owner_id: int, slot: int) -> AbilityData:
	var st: CharacterStats = stats_by_id.get(owner_id)
	return st.get_ability(slot) if st != null else null


func _handle_event(ev: Dictionary) -> void:
	match str(ev.get("t", "")):
		"phase":
			if int(ev["phase"]) == MatchSim.Phase.FIGHT:
				phase = MatchSim.Phase.FIGHT
				hud.show_banner("¡A LUCHAR!", UITheme.GOLD, 0.5)
				Audio.play(&"fight")
		"cast":
			var pid := int(ev["pid"])
			var slot := int(ev["slot"])
			var ab := _ability(pid, slot)
			if ab == null or not views.has(pid):
				return
			var v: CharacterView = views[pid]
			v.play_cast(slot, ev["dir"])
			VFX.cast_ring(fx, v.position + Vector2(0, -48), ab.color)
			Audio.play(ab.cast_sound, -2.0 if pid != my_id else 0.0)
			if pid == my_id:
				cooldowns[slot] = maxf(0.0, ab.cooldown - _latency())
				cast_pending[slot] = 0.0
		"proj":
			var ab := _ability(int(ev["owner"]), int(ev["slot"]))
			if ab == null:
				return
			var pv := ProjectileView.new()
			projectiles_layer.add_child(pv)
			pv.setup(int(ev["id"]), ab, ev["pos"], ev["dir"], _latency())
			projectile_views[int(ev["id"])] = pv
		"proj_end":
			var id := int(ev["id"])
			var pv: Variant = projectile_views.get(id)
			projectile_views.erase(id)
			if is_instance_valid(pv):
				(pv as ProjectileView).finish(ev["pos"], float(ev["ex"]))
			if float(ev["ex"]) > 0.0:
				Audio.play(&"explosion")
				_add_shake(0.35)
		"dmg":
			var pid := int(ev["pid"])
			var ab := _ability(int(ev["src"]), int(ev["slot"]))
			hp[pid] = float(ev["hp"])
			if views.has(pid):
				var v: CharacterView = views[pid]
				v.play_hurt()
				v.hp = hp[pid]
				var shielded := bool(ev["shielded"])
				var col := Color("8fe9ff") if shielded else (Color("ffef5a") if pid != my_id else Color("ff6b6b"))
				var text := str(ev["amount"])
				VFX.floating_text(fx, v.position + Vector2(0, -110), text, col, 40 if int(ev["amount"]) >= 100 else 32)
				if ab != null:
					VFX.sparks(fx, v.position + Vector2(0, -45), ab.color_secondary, 14, 300.0, 0.4, 7.0)
				Audio.play(&"hit_shield" if shielded else (ab.impact_sound if ab != null else &"hit"))
				var panel := hud.me_panel if pid == my_id else hud.enemy_panel
				panel.flash_hurt()
				if pid == my_id:
					_add_shake(0.25 if int(ev["amount"]) < 100 else 0.5)
					Input.vibrate_handheld(40)
		"shield":
			var pid := int(ev["pid"])
			var ab := _ability(pid, int(ev["slot"]))
			if views.has(pid):
				var v: CharacterView = views[pid]
				v.shield_time = float(ev["dur"])
				if ab != null:
					VFX.burst(fx, v.position + Vector2(0, -48), ab.color, Color.WHITE, 80.0, 0.35)
		"area_warn":
			var ab := _ability(int(ev["owner"]), int(ev["slot"]))
			if ab == null:
				return
			var w := VFX.area_warning(ground_fx, ev["pos"], float(ev["radius"]), float(ev["delay"]) - _latency(), ab.color, ab.color_secondary)
			area_views[int(ev["id"])] = w
			if ab.kind == AbilityData.Kind.AREA_TARGET:
				Audio.play(&"warn")
		"area_hit":
			var id := int(ev["id"])
			var w: Variant = area_views.get(id)
			area_views.erase(id)
			if is_instance_valid(w):
				(w as Node).queue_free()
			var ab := _ability(int(ev["owner"]), int(ev["slot"]))
			if ab == null:
				return
			if ab.kind == AbilityData.Kind.AREA_TARGET:
				VFX.star_fall(fx, ev["pos"], float(ev["radius"]), ab.color, ab.color_secondary)
			else:
				VFX.shockwave(fx, ev["pos"], float(ev["radius"]), ab.color, ab.color_secondary)
			Audio.play(ab.impact_sound)
			_add_shake(0.6)
		"death":
			var pid := int(ev["pid"])
			if views.has(pid):
				views[pid].play_death()
			var panel := hud.me_panel if pid == my_id else hud.enemy_panel
			panel.set_dead()
			if pid == my_id:
				_my_alive = false
			Audio.play(&"ko")
		"over":
			_on_over(ev)


func _on_over(ev: Dictionary) -> void:
	if over:
		return
	over = true
	phase = MatchSim.Phase.OVER
	var winner := int(ev["winner"])
	var reason := str(ev["reason"])
	for pv in projectile_views.values():
		if is_instance_valid(pv):
			pv.finish(pv.position, 0.0)
	projectile_views.clear()
	var left_flag: bool = Game.last_result.get("opponent_left", false)
	Game.last_result = {
		"winner": winner, "my_id": my_id, "enemy_id": enemy_id, "reason": reason,
		"stats": ev.get("stats", {}), "players": player_cfg.duplicate(true),
		"mode": Game.mode, "opponent_left": left_flag or reason == "forfeit",
	}
	if views.has(winner):
		views[winner].play_victory()
	hud.set_controls_visible(false)
	var text := "K.O."
	var col := UITheme.GOLD
	if reason == "time":
		text = "¡TIEMPO!"
	elif reason == "forfeit":
		text = "¡ABANDONO!"
	if winner == 0:
		text = "¡EMPATE!"
	hud.show_banner(text, col, -1.0, 130)
	if Game.autodemo:
		print("AUTODEMO: combate terminado ganador=%d motivo=%s" % [winner, reason])
	Engine.time_scale = 0.5 if reason == "ko" else 1.0
	get_tree().create_timer(1.2, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)
	get_tree().create_timer(3.0, true, false, true).timeout.connect(func() -> void: Game.goto("result"))


# ==========================================================================
# Presentación
# ==========================================================================

func _add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	var me: CharacterView = views.get(my_id)
	if me != null:
		# La cámara sigue al jugador, adelantándose un poco hacia el rival para
		# que no quede oculto tras los botones.
		var look := Vector2.ZERO
		var foe: CharacterView = views.get(enemy_id)
		if foe != null:
			look = ((foe.position - me.position) * 0.3).limit_length(220.0)
		camera.position = me.position + look + Vector2(0, -40)
	_shake = maxf(0.0, _shake - delta * 2.5)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * _shake * 22.0

	hud.set_timer(time_left)
	if online:
		hud.set_ping(Net.ping_ms)
	var my_stats: CharacterStats = stats_by_id[my_id]
	for i in 4:
		var ab := my_stats.get_ability(i)
		if ab != null:
			hud.set_cooldown(i, cooldowns[i], ab.cooldown)
	hud.me_panel.set_hp(hp[my_id], my_stats.max_hp)
	hud.enemy_panel.set_hp(hp[enemy_id], stats_by_id[enemy_id].max_hp)
	hud.me_panel.shield_active = views[my_id].shield_time > 0.0
	hud.enemy_panel.shield_active = views[enemy_id].shield_time > 0.0
	if online:
		for pid in views:
			var v: CharacterView = views[pid]
			v.shield_time = maxf(0.0, v.shield_time - delta)

	if phase == MatchSim.Phase.COUNTDOWN:
		var n := ceili(phase_time)
		if n != _last_count and n > 0:
			_last_count = n
			hud.show_banner(str(n), Color.WHITE, 0.45, 150)
			Audio.play(&"count")

	# Flecha hacia el rival si está fuera de la pantalla.
	var enemy: CharacterView = views.get(enemy_id)
	if enemy != null and not over:
		var sp := get_viewport().get_canvas_transform() * (enemy.global_position + Vector2(0, -50))
		var vr := get_viewport_rect().grow(-30)
		hud.set_offscreen_indicator(not vr.has_point(sp), sp, CharacterView.ENEMY_RING)
	else:
		hud.set_offscreen_indicator(false)


# ==========================================================================
# Pausa / salir
# ==========================================================================

func _open_pause() -> void:
	if over or _pause_layer != null:
		return
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 50
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(dim)
	var col := UIKit.fullscreen_center(dim, 22)
	col.add_child(UIKit.label("PAUSA" if not online else "MENÚ", 72, UITheme.GOLD, 14))
	if online:
		col.add_child(UIKit.label("El combate sigue en marcha", 26, Color(1, 1, 1, 0.8)))
	else:
		get_tree().paused = true
	var resume := UIKit.button("CONTINUAR", UITheme.GREEN.darkened(0.2))
	resume.pressed.connect(_close_pause)
	col.add_child(resume)
	var quit := UIKit.button("RENDIRSE Y SALIR" if online else "SALIR AL MENÚ", UITheme.RED)
	quit.pressed.connect(_quit_match)
	col.add_child(quit)


func _close_pause() -> void:
	get_tree().paused = false
	if _pause_layer != null:
		_pause_layer.queue_free()
		_pause_layer = null


func _quit_match() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if online:
		Net.leave_room()
		Net.disconnect_from_server()
	Game.goto("menu")


func _exit_tree() -> void:
	Engine.time_scale = 1.0
