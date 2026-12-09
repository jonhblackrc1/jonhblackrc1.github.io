class_name MatchSim
extends RefCounted
## Simulación autoritativa de un combate 1 contra 1.
##
## No crea nodos ni dibuja nada: sólo reglas. La usan:
##  - el modo local (contra la CPU), que la ejecuta en el propio dispositivo;
##  - el servidor dedicado, que ejecuta una por sala y es la única autoridad
##    sobre posiciones, daño, vida y victoria (los clientes sólo envían
##    entradas y peticiones de habilidad, que aquí se validan).
## Los cambios se publican como una lista de eventos (diccionarios simples)
## que se pueden enviar por red tal cual.

enum Phase { COUNTDOWN, FIGHT, OVER }

const COUNTDOWN_TIME := 3.0
const DEFAULT_DURATION := 90.0
const KNOCKBACK_FRICTION := 2400.0
const MAX_PROJECTILES := 64


class SimPlayer:
	var id: int = 0
	var slot: int = 0
	var name: String = ""
	var stats: CharacterStats
	var pos: Vector2 = Vector2.ZERO
	var facing: Vector2 = Vector2.RIGHT
	var move_input: Vector2 = Vector2.ZERO
	var knockback: Vector2 = Vector2.ZERO
	var hp: float = 0.0
	var shield_time: float = 0.0
	var shield_reduction: float = 0.0
	var cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var cast_lock: float = 0.0
	var last_seq: int = 0
	var moving: bool = false
	var alive: bool = true
	var damage_dealt: float = 0.0
	var hits: int = 0
	var casts: int = 0


class SimProjectile:
	var id: int = 0
	var owner: int = 0
	var slot: int = 0
	var data: AbilityData
	var pos: Vector2 = Vector2.ZERO
	var dir: Vector2 = Vector2.RIGHT
	var travelled: float = 0.0
	var hit_ids: Array[int] = []


class SimArea:
	var id: int = 0
	var owner: int = 0
	var slot: int = 0
	var data: AbilityData
	var pos: Vector2 = Vector2.ZERO
	var timer: float = 0.0


var phase: int = Phase.COUNTDOWN
var phase_time: float = COUNTDOWN_TIME
var time_left: float = DEFAULT_DURATION
var tick: int = 0
## -1 = sin decidir, 0 = empate, >0 = id del ganador.
var winner: int = -1
var over_reason: String = ""
var geometry: ArenaGeometry
var players: Dictionary = {}
var player_order: Array[int] = []
var projectiles: Array[SimProjectile] = []
var areas: Array[SimArea] = []

var _next_id: int = 1
var _events: Array = []


func _init(p_geometry: ArenaGeometry = null, duration: float = DEFAULT_DURATION) -> void:
	geometry = p_geometry if p_geometry != null else ArenaGeometry.create_default()
	time_left = duration


# --------------------------------------------------------------------------
# Configuración
# --------------------------------------------------------------------------

func add_player(id: int, display_name: String, stats: CharacterStats) -> SimPlayer:
	var p := SimPlayer.new()
	p.id = id
	p.slot = player_order.size()
	p.name = display_name
	p.stats = stats
	p.hp = stats.max_hp
	p.pos = geometry.spawn_points[p.slot % geometry.spawn_points.size()]
	p.facing = Vector2.RIGHT if p.pos.x < 0.0 else Vector2.LEFT
	players[id] = p
	player_order.append(id)
	return p


func get_player(id: int) -> SimPlayer:
	return players.get(id) as SimPlayer


func get_opponent(id: int) -> SimPlayer:
	for pid in player_order:
		if pid != id:
			return players[pid] as SimPlayer
	return null


# --------------------------------------------------------------------------
# Entradas (validadas: un cliente nunca puede moverse más rápido de lo
# permitido ni saltarse un cooldown)
# --------------------------------------------------------------------------

func set_input(id: int, move: Vector2, seq: int = -1) -> void:
	var p := get_player(id)
	if p == null:
		return
	if not move.is_finite():
		move = Vector2.ZERO
	p.move_input = move.limit_length(1.0)
	if seq >= 0:
		p.last_seq = maxi(p.last_seq, seq)


func can_cast(id: int, slot: int) -> bool:
	if phase != Phase.FIGHT:
		return false
	var p := get_player(id)
	if p == null or not p.alive:
		return false
	var ab := p.stats.get_ability(slot)
	if ab == null:
		return false
	if p.cooldowns[slot] > 0.0:
		return false
	if p.cast_lock > 0.0 and ab.is_offensive():
		return false
	return true


func try_cast(id: int, slot: int) -> bool:
	if not can_cast(id, slot):
		return false
	var p := get_player(id)
	var ab := p.stats.get_ability(slot)
	p.cooldowns[slot] = ab.cooldown
	p.cast_lock = maxf(p.cast_lock, ab.cast_lock)
	p.casts += 1
	var opp := get_opponent(id)
	var aim := p.facing
	if opp != null and opp.alive and opp.pos.distance_squared_to(p.pos) > 1.0:
		aim = (opp.pos - p.pos).normalized()
	if ab.is_offensive():
		p.facing = aim
	_emit({"t": "cast", "pid": id, "slot": slot, "dir": aim})

	match ab.kind:
		AbilityData.Kind.PROJECTILE:
			var count := maxi(1, ab.projectile_count)
			for i in count:
				var offset := 0.0
				if count > 1:
					offset = deg_to_rad(ab.spread_degrees) * (float(i) / float(count - 1) - 0.5)
				_spawn_projectile(p, slot, ab, aim.rotated(offset))
		AbilityData.Kind.SHIELD:
			p.shield_time = ab.shield_duration
			p.shield_reduction = ab.shield_reduction
			_emit({"t": "shield", "pid": id, "slot": slot, "dur": ab.shield_duration})
		AbilityData.Kind.AREA_TARGET:
			var target := p.pos + aim * ab.area_range
			if opp != null and opp.alive:
				var to_opp := opp.pos - p.pos
				target = p.pos + to_opp.limit_length(ab.area_range)
			_spawn_area(p, slot, ab, geometry.clamp_point(target))
		AbilityData.Kind.AREA_SELF:
			_spawn_area(p, slot, ab, p.pos)
	return true


## Un jugador abandona: su rival gana por abandono.
func forfeit(id: int) -> void:
	if phase == Phase.OVER:
		return
	var opp := get_opponent(id)
	_finish(opp.id if opp != null else 0, "forfeit")


# --------------------------------------------------------------------------
# Paso de simulación
# --------------------------------------------------------------------------

func step(dt: float) -> void:
	tick += 1
	match phase:
		Phase.COUNTDOWN:
			phase_time -= dt
			if phase_time <= 0.0:
				phase = Phase.FIGHT
				phase_time = 0.0
				_emit({"t": "phase", "phase": Phase.FIGHT})
		Phase.FIGHT:
			time_left = maxf(0.0, time_left - dt)
			if time_left <= 0.0:
				_end_by_time()
		Phase.OVER:
			phase_time += dt

	for pid in player_order:
		_update_player(players[pid], dt)
	_separate_players()
	if phase == Phase.FIGHT:
		_update_projectiles(dt)
		_update_areas(dt)
	if phase == Phase.OVER:
		projectiles.clear()
		areas.clear()


## Movimiento compartido por servidor y predicción del cliente.
static func move_body(pos: Vector2, velocity: Vector2, radius: float, dt: float, geo: ArenaGeometry) -> Vector2:
	return geo.resolve(pos + velocity * dt, radius)


func _update_player(p: SimPlayer, dt: float) -> void:
	for i in p.cooldowns.size():
		p.cooldowns[i] = maxf(0.0, p.cooldowns[i] - dt)
	p.cast_lock = maxf(0.0, p.cast_lock - dt)
	if p.shield_time > 0.0:
		p.shield_time = maxf(0.0, p.shield_time - dt)
		if p.shield_time <= 0.0:
			p.shield_reduction = 0.0
	var dir := p.move_input
	if phase != Phase.FIGHT or not p.alive:
		dir = Vector2.ZERO
	p.moving = dir.length_squared() > 0.0025
	if p.moving and p.cast_lock <= 0.0:
		p.facing = dir.normalized()
	var vel := dir * p.stats.move_speed + p.knockback
	if vel != Vector2.ZERO:
		p.pos = move_body(p.pos, vel, p.stats.body_radius, dt, geometry)
	p.knockback = p.knockback.move_toward(Vector2.ZERO, KNOCKBACK_FRICTION * dt)


func _separate_players() -> void:
	if player_order.size() < 2:
		return
	var a: SimPlayer = players[player_order[0]]
	var b: SimPlayer = players[player_order[1]]
	if not a.alive or not b.alive:
		return
	var d := b.pos - a.pos
	var min_d := a.stats.body_radius + b.stats.body_radius
	var l := d.length()
	if l < min_d:
		var n := d / l if l > 0.001 else Vector2.RIGHT
		var push := (min_d - l) * 0.5
		a.pos = geometry.resolve(a.pos - n * push, a.stats.body_radius)
		b.pos = geometry.resolve(b.pos + n * push, b.stats.body_radius)


func _spawn_projectile(p: SimPlayer, slot: int, ab: AbilityData, dir: Vector2) -> void:
	if projectiles.size() >= MAX_PROJECTILES:
		return
	var pr := SimProjectile.new()
	pr.id = _next_id
	_next_id += 1
	pr.owner = p.id
	pr.slot = slot
	pr.data = ab
	pr.dir = dir
	pr.pos = p.pos + dir * (p.stats.body_radius + ab.projectile_radius * 0.5)
	projectiles.append(pr)
	_emit({"t": "proj", "id": pr.id, "owner": p.id, "slot": slot, "pos": pr.pos, "dir": dir})


func _spawn_area(p: SimPlayer, slot: int, ab: AbilityData, pos: Vector2) -> void:
	var a := SimArea.new()
	a.id = _next_id
	_next_id += 1
	a.owner = p.id
	a.slot = slot
	a.data = ab
	a.pos = pos
	a.timer = ab.area_delay
	areas.append(a)
	_emit({"t": "area_warn", "id": a.id, "owner": p.id, "slot": slot, "pos": pos,
		"radius": ab.area_radius, "delay": ab.area_delay})


func _update_projectiles(dt: float) -> void:
	var finished: Array[SimProjectile] = []
	for pr in projectiles:
		var ab := pr.data
		var step_len := ab.projectile_speed * dt
		pr.pos += pr.dir * step_len
		pr.travelled += step_len
		var ended := false
		for pid in player_order:
			if pid == pr.owner or pr.hit_ids.has(pid):
				continue
			var target: SimPlayer = players[pid]
			if not target.alive:
				continue
			var reach := ab.projectile_radius + target.stats.body_radius * 0.9
			if pr.pos.distance_squared_to(target.pos) <= reach * reach:
				pr.hit_ids.append(pid)
				_apply_damage(pr.owner, target, ab.damage, pr.pos, pr.slot)
				if not ab.pierce:
					ended = true
					break
		if not ended and geometry.hits_obstacle(pr.pos, ab.projectile_radius * 0.6):
			ended = true
		if not ended and (pr.travelled >= ab.projectile_range or geometry.is_outside(pr.pos, 40.0)):
			ended = true
		if ended:
			finished.append(pr)
	for pr in finished:
		projectiles.erase(pr)
		_end_projectile(pr)


func _end_projectile(pr: SimProjectile) -> void:
	var ab := pr.data
	var exploded := ab.explosion_radius > 0.0
	if exploded:
		for pid in player_order:
			if pid == pr.owner or pr.hit_ids.has(pid):
				continue
			var target: SimPlayer = players[pid]
			if target.alive and target.pos.distance_to(pr.pos) <= ab.explosion_radius + target.stats.body_radius * 0.5:
				_apply_damage(pr.owner, target, ab.damage * ab.explosion_damage_ratio, pr.pos, pr.slot)
	_emit({"t": "proj_end", "id": pr.id, "pos": pr.pos,
		"ex": ab.explosion_radius if exploded else 0.0})


func _update_areas(dt: float) -> void:
	var finished: Array[SimArea] = []
	for a in areas:
		a.timer -= dt
		if a.timer <= 0.0:
			finished.append(a)
	for a in finished:
		areas.erase(a)
		var ab := a.data
		_emit({"t": "area_hit", "id": a.id, "owner": a.owner, "slot": a.slot, "pos": a.pos,
			"radius": ab.area_radius})
		for pid in player_order:
			if pid == a.owner:
				continue
			var target: SimPlayer = players[pid]
			if not target.alive:
				continue
			var d := target.pos - a.pos
			if d.length() <= ab.area_radius + target.stats.body_radius * 0.5:
				if ab.knockback > 0.0:
					var n := d.normalized() if d.length() > 1.0 else Vector2.RIGHT.rotated(randf() * TAU)
					target.knockback += n * ab.knockback
				_apply_damage(a.owner, target, ab.damage, target.pos, a.slot)


func _apply_damage(src_id: int, target: SimPlayer, amount: float, pos: Vector2, slot: int) -> void:
	if phase != Phase.FIGHT or not target.alive:
		return
	var src := get_player(src_id)
	if src != null:
		amount *= src.stats.damage_multiplier
	amount *= 1.0 - target.stats.defense
	var shielded := target.shield_time > 0.0
	if shielded:
		amount *= 1.0 - target.shield_reduction
	amount = maxf(1.0, roundf(amount))
	target.hp = maxf(0.0, target.hp - amount)
	if src != null:
		src.damage_dealt += amount
		src.hits += 1
	_emit({"t": "dmg", "pid": target.id, "src": src_id, "slot": slot, "amount": int(amount),
		"pos": pos, "shielded": shielded, "hp": target.hp})
	if target.hp <= 0.0:
		target.alive = false
		target.moving = false
		_emit({"t": "death", "pid": target.id})
		_finish(src_id, "ko")


func _end_by_time() -> void:
	if player_order.size() < 2:
		_finish(0, "time")
		return
	var a: SimPlayer = players[player_order[0]]
	var b: SimPlayer = players[player_order[1]]
	var ra := a.hp / a.stats.max_hp
	var rb := b.hp / b.stats.max_hp
	if absf(ra - rb) < 0.0001:
		_finish(0, "time")
	else:
		_finish(a.id if ra > rb else b.id, "time")


func _finish(winner_id: int, reason: String) -> void:
	if phase == Phase.OVER:
		return
	phase = Phase.OVER
	phase_time = 0.0
	winner = winner_id
	over_reason = reason
	_emit({"t": "over", "winner": winner_id, "reason": reason, "stats": get_stats_summary()})


func get_stats_summary() -> Dictionary:
	var out := {}
	for pid in player_order:
		var p: SimPlayer = players[pid]
		out[pid] = {"dmg": int(p.damage_dealt), "hits": p.hits, "casts": p.casts,
			"hp": int(p.hp), "max_hp": int(p.stats.max_hp)}
	return out


# --------------------------------------------------------------------------
# Eventos y estado para la red
# --------------------------------------------------------------------------

func _emit(ev: Dictionary) -> void:
	_events.append(ev)


func take_events() -> Array:
	var out := _events
	_events = []
	return out


## Estado compacto que el servidor envía ~20 veces por segundo.
func snapshot() -> Array:
	var arr: Array = [tick, phase, phase_time, time_left]
	for pid in player_order:
		var p: SimPlayer = players[pid]
		arr.append([p.id, p.pos, p.facing, p.hp, p.shield_time, p.moving, p.last_seq, p.alive])
	return arr
