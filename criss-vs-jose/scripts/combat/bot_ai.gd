class_name BotAI
extends RefCounted
## Rival controlado por la CPU para el modo local (y para las pruebas
## automáticas). Sólo usa la API pública de MatchSim: set_input y try_cast,
## igual que un jugador humano.

var sim: MatchSim
var id: int
## 0.0 = muy fácil, 1.0 = difícil.
var skill: float = 0.6

var _rng := RandomNumberGenerator.new()
var _think := 0.0
var _strafe := 1.0
var _strafe_timer := 0.0
var _move := Vector2.ZERO
var _preferred_dist := 380.0


func _init(p_sim: MatchSim, p_id: int, p_skill: float = 0.6, seed_value: int = -1) -> void:
	sim = p_sim
	id = p_id
	skill = clampf(p_skill, 0.0, 1.0)
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


func update(dt: float) -> void:
	var me := sim.get_player(id)
	var opp := sim.get_opponent(id)
	if me == null or opp == null or not me.alive:
		sim.set_input(id, Vector2.ZERO)
		return
	_strafe_timer -= dt
	if _strafe_timer <= 0.0:
		_strafe = -_strafe if _rng.randf() < 0.6 else _strafe
		_strafe_timer = _rng.randf_range(0.8, 2.2)
		_preferred_dist = _preferred_dist_for(me)

	_think -= dt
	if _think <= 0.0:
		_think = lerpf(0.35, 0.1, skill) * _rng.randf_range(0.8, 1.3)
		_decide(me, opp)
	sim.set_input(id, _move)


func _preferred_dist_for(me: MatchSim.SimPlayer) -> float:
	var basic := me.stats.get_ability(0)
	var base := basic.projectile_range * 0.55 if basic != null else 380.0
	return base * _rng.randf_range(0.8, 1.15)


func _decide(me: MatchSim.SimPlayer, opp: MatchSim.SimPlayer) -> void:
	if sim.phase != MatchSim.Phase.FIGHT or not opp.alive:
		_move = Vector2.ZERO
		return
	var to_opp := opp.pos - me.pos
	var dist := to_opp.length()
	var dir := to_opp / dist if dist > 1.0 else Vector2.RIGHT
	var perp := Vector2(-dir.y, dir.x) * _strafe

	# Distancia ideal + desplazamiento lateral para esquivar.
	var move := perp * 0.8
	if dist > _preferred_dist + 90.0:
		move += dir
	elif dist < _preferred_dist - 90.0:
		move -= dir

	# Esquiva proyectiles que se acercan.
	var threat := _incoming_threat(me)
	if threat != Vector2.ZERO and _rng.randf() < 0.35 + skill * 0.5:
		move = Vector2(-threat.y, threat.x) * _strafe * 1.5 + move * 0.3

	# Evita quedarse pegado a los bordes.
	var b := sim.geometry.bounds.grow(-120.0)
	if not b.has_point(me.pos):
		move += (b.get_center() - me.pos).normalized()
	_move = move.limit_length(1.0)

	# Habilidades.
	var abilities := me.stats.abilities
	for slot in range(abilities.size() - 1, -1, -1):
		var ab := me.stats.get_ability(slot)
		if ab == null or not sim.can_cast(id, slot):
			continue
		match ab.kind:
			AbilityData.Kind.SHIELD:
				if threat != Vector2.ZERO and _rng.randf() < 0.25 + skill * 0.5:
					sim.try_cast(id, slot)
					return
			AbilityData.Kind.AREA_SELF:
				if dist < ab.area_radius * 0.85 and _rng.randf() < 0.5 + skill * 0.4:
					sim.try_cast(id, slot)
					return
			AbilityData.Kind.AREA_TARGET:
				if dist < ab.area_range and _rng.randf() < 0.3 + skill * 0.4:
					sim.try_cast(id, slot)
					return
			AbilityData.Kind.PROJECTILE:
				var chance := 0.85 if slot == 0 else 0.35 + skill * 0.4
				if dist < ab.projectile_range * 0.95 and _rng.randf() < chance:
					sim.try_cast(id, slot)
					return


## Dirección de un proyectil enemigo cercano que viene hacia el bot.
func _incoming_threat(me: MatchSim.SimPlayer) -> Vector2:
	for pr in sim.projectiles:
		if pr.owner == id:
			continue
		var to_me := me.pos - pr.pos
		var d := to_me.length()
		if d < 320.0 and d > 1.0 and pr.dir.dot(to_me / d) > 0.85:
			return pr.dir
	for a in sim.areas:
		if a.owner != id and me.pos.distance_to(a.pos) < a.data.area_radius + 40.0:
			return (me.pos - a.pos).normalized().orthogonal()
	return Vector2.ZERO
