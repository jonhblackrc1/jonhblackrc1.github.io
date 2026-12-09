extends SceneTree
## Pruebas automáticas de la lógica de combate.
## Uso: godot --headless --path criss-vs-jose --script res://tests/test_sim.gd

var _failures := 0


func _initialize() -> void:
	_test_stats_load()
	_test_validation()
	_test_shield_reduces_damage()
	_test_projectile_hits()
	_test_bot_matches()
	if _failures == 0:
		print("TEST_SIM: OK")
		quit(0)
	else:
		print("TEST_SIM: %d FALLOS" % _failures)
		quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FALLO: " + msg)
		print("  FALLO: " + msg)


func _new_sim(swap: bool = false) -> MatchSim:
	var sim := MatchSim.new()
	if swap:
		sim.add_player(2, "Jose", CharacterDB.get_stats("jose"))
		sim.add_player(1, "Criss", CharacterDB.get_stats("criss"))
	else:
		sim.add_player(1, "Criss", CharacterDB.get_stats("criss"))
		sim.add_player(2, "Jose", CharacterDB.get_stats("jose"))
	return sim


func _skip_countdown(sim: MatchSim) -> void:
	while sim.phase == MatchSim.Phase.COUNTDOWN:
		sim.step(1.0 / 60.0)


func _test_stats_load() -> void:
	for id in CharacterDB.IDS:
		var st := CharacterDB.get_stats(id)
		_check(st != null, "carga de stats %s" % id)
		_check(st.abilities.size() == 4, "%s tiene 4 habilidades" % id)
		for i in 4:
			var ab := st.get_ability(i)
			_check(ab != null and ab.cooldown > 0.0, "%s habilidad %d válida" % [id, i])
	print("  stats OK")


func _test_validation() -> void:
	var sim := _new_sim()
	_check(not sim.try_cast(1, 0), "no se puede atacar durante la cuenta atrás")
	_skip_countdown(sim)
	_check(sim.try_cast(1, 0), "ataque básico permitido")
	_check(not sim.try_cast(1, 0), "cooldown respetado")
	_check(not sim.try_cast(1, 7), "slot inválido rechazado")
	_check(not sim.try_cast(99, 0), "jugador inexistente rechazado")
	# Entradas tramposas: vector enorme o NaN.
	var p := sim.get_player(1)
	var start := p.pos
	sim.set_input(1, Vector2(1000, 0))
	sim.step(1.0)
	var moved := p.pos.distance_to(start)
	_check(moved <= p.stats.move_speed + 1.0, "velocidad limitada (%.1f)" % moved)
	sim.set_input(1, Vector2(NAN, NAN))
	sim.step(1.0 / 60.0)
	_check(p.pos.is_finite(), "entrada NaN ignorada")
	print("  validación OK")


func _test_shield_reduces_damage() -> void:
	var sim := _new_sim()
	_skip_countdown(sim)
	var jose := sim.get_player(2)
	var criss := sim.get_player(1)
	# Acercar a los jugadores para que el disparo impacte.
	criss.pos = Vector2(-150, 0)
	jose.pos = Vector2(150, 0)
	_check(sim.try_cast(2, 2), "escudo de Jose")
	sim.take_events()
	sim.try_cast(1, 0)
	var dmg_event := {}
	for _i in 60:
		sim.step(1.0 / 60.0)
		for ev in sim.take_events():
			if ev["t"] == "dmg":
				dmg_event = ev
		if not dmg_event.is_empty():
			break
	_check(not dmg_event.is_empty(), "el orbe impacta")
	if not dmg_event.is_empty():
		_check(dmg_event["shielded"], "impacto marcado como bloqueado")
		var expected := roundf(52.0 * (1.0 - 0.05) * (1.0 - 0.65))
		_check(int(dmg_event["amount"]) == int(expected), "daño reducido por escudo (%d vs %d)" % [dmg_event["amount"], expected])
	print("  escudo OK")


func _test_projectile_hits() -> void:
	var sim := _new_sim()
	_skip_countdown(sim)
	sim.get_player(1).pos = Vector2(-200, 0)
	sim.get_player(2).pos = Vector2(200, 0)
	var hp_before := sim.get_player(2).hp
	sim.try_cast(1, 1)  # Rayo prismático
	for _i in 60:
		sim.step(1.0 / 60.0)
	_check(sim.get_player(2).hp < hp_before, "el rayo prismático hace daño")
	print("  proyectiles OK")


func _test_bot_matches() -> void:
	var results := {}
	var matches := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--matches="):
			matches = int(a.get_slice("=", 1))
	for m in matches:
		var sim := _new_sim(m % 2 == 1)
		var a := BotAI.new(sim, 1, 0.7, m * 2 + 1)
		var b := BotAI.new(sim, 2, 0.7, m * 2 + 2)
		var steps := 0
		var events := 0
		while sim.phase != MatchSim.Phase.OVER and steps < 60 * 120:
			a.update(1.0 / 60.0)
			b.update(1.0 / 60.0)
			sim.step(1.0 / 60.0)
			events += sim.take_events().size()
			steps += 1
		_check(sim.phase == MatchSim.Phase.OVER, "la partida %d termina" % m)
		_check(events > 10, "la partida %d genera eventos" % m)
		for pid in sim.player_order:
			var p := sim.get_player(pid)
			_check(p.pos.is_finite() and sim.geometry.bounds.has_point(p.pos), "posición válida")
			_check(p.hp >= 0.0 and p.hp <= p.stats.max_hp, "vida en rango")
		var key := ("Criss" if sim.winner == 1 else ("Jose" if sim.winner == 2 else "Empate")) + " (" + sim.over_reason + ")"
		results[key] = results.get(key, 0) + 1
		if matches <= 10:
			print("  partida %d: ganador=%d motivo=%s duración=%.1fs" % [m, sim.winner, sim.over_reason, steps / 60.0])
	print("  resultados: ", results)
