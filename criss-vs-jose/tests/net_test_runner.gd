extends Node
## Prueba de extremo a extremo del modo online con conexiones ENet reales:
## crea/une sala con código, elige personaje, combate en la escena Arena
## real (con piloto automático), comprueba el resultado y la revancha.

var role := "create"
var code_file := "/tmp/cvj_code.txt"
var host := "127.0.0.1"
var port := 7777
var _code := ""
var _stage := "connect"
var _matches_done := 0
var _timeout := 240.0
var _shot_path := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			role = a.get_slice("=", 1)
		elif a.begins_with("--code-file="):
			code_file = a.get_slice("=", 1)
		elif a.begins_with("--port="):
			port = int(a.get_slice("=", 1))
		elif a.begins_with("--shot="):
			_shot_path = a.get_slice("=", 1)
	Game.player_name = "Test_" + role
	Game.mode = Game.Mode.ONLINE
	Game.autoplay = true
	Net.connected_to_server.connect(_on_connected)
	Net.connection_failed.connect(func(r: String) -> void: _fail("conexión fallida: " + r))
	Net.server_message.connect(_on_server_message)
	Net.room_updated.connect(_on_room)
	Net.match_started.connect(_on_match_started)
	_log("conectando a %s:%d" % [host, port])
	if role == "create":
		DirAccess.remove_absolute(code_file)
		Net.connect_to_server(host, port)
	else:
		_wait_for_code()


func _log(msg: String) -> void:
	print("[%s] %s" % [role, msg])


func _fail(msg: String) -> void:
	_log("FALLO: " + msg)
	print("NET_TEST_%s: FAIL" % role.to_upper())
	get_tree().quit(1)


func _pass() -> void:
	print("NET_TEST_%s: OK" % role.to_upper())
	Net.disconnect_from_server()
	get_tree().quit(0)


func _wait_for_code() -> void:
	var waited := 0.0
	while not FileAccess.file_exists(code_file) and waited < 30.0:
		await get_tree().create_timer(0.2).timeout
		waited += 0.2
	_code = FileAccess.get_file_as_string(code_file).strip_edges()
	if _code.is_empty():
		_fail("no se recibió el código de sala")
		return
	if role == "intruder":
		# Espera a que la sala esté llena para comprobar el rechazo.
		await get_tree().create_timer(3.0).timeout
	_log("código leído: " + _code)
	Net.connect_to_server(host, port)


func _process(delta: float) -> void:
	_timeout -= delta
	if _timeout <= 0.0:
		_fail("tiempo agotado en la etapa " + _stage)
	var scene := get_tree().current_scene
	if _stage == "fighting" and scene != null and scene.scene_file_path.ends_with("result.tscn"):
		_stage = "result"
		_check_result()


func _on_connected() -> void:
	_log("conectado, id=%d" % Net.my_id)
	match role:
		"create":
			Net.create_room()
		"join":
			# Primero un código inexistente: debe fallar con un mensaje.
			_stage = "bad_code"
			Net.join_room("ZZZZZ")
		"intruder":
			_stage = "intrude"
			Net.join_room(_code)


func _on_server_message(msg: String) -> void:
	_log("mensaje del servidor: " + msg)
	if _stage == "bad_code":
		_stage = "join"
		Net.join_room(_code)
	elif _stage == "intrude":
		if msg.contains("completa") or msg.contains("empezó"):
			_log("rechazo correcto de una tercera persona")
			_pass()
		else:
			_fail("mensaje inesperado: " + msg)


func _on_room(info: Dictionary) -> void:
	var players: Array = info.get("players", [])
	if role == "create" and _code.is_empty():
		_code = str(info["code"])
		_log("sala creada con código " + _code)
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		f.store_string(_code)
		f.close()
	if role == "intruder":
		_fail("un tercer jugador no debería poder entrar")
		return
	var state := int(info.get("state", 0))
	if players.size() == 2 and state == Protocol.RoomState.LOBBY:
		var me := Net.get_room_player(Net.my_id)
		var opp := Net.get_room_opponent()
		if me.is_empty():
			return
		if str(me["char"]) == str(opp.get("char", "")):
			_fail("ambos jugadores tienen el mismo personaje")
			return
		if not bool(me["ready"]):
			_log("en la sala %s como %s; listo" % [info["code"], me["char"]])
			Net.set_ready(true)


func _on_match_started(cfg: Dictionary) -> void:
	_log("¡combate iniciado! jugadores=%d" % cfg["players"].size())
	_stage = "fighting"
	Game.match_config = cfg
	Game.goto("arena")
	if not _shot_path.is_empty() and _matches_done == 0:
		for k in [6.0, 12.0]:
			await get_tree().create_timer(k * 0.5).timeout
			get_viewport().get_texture().get_image().save_png(_shot_path.replace(".png", "_%d.png" % int(k)))
			_log("captura guardada")


func _check_result() -> void:
	var r := Game.last_result
	_log("resultado: ganador=%s motivo=%s stats=%s" % [r.get("winner"), r.get("reason"), r.get("stats")])
	if int(r.get("winner", -1)) < 0:
		_fail("sin ganador")
		return
	var stats: Dictionary = r.get("stats", {})
	var total_hits := 0
	for k in stats:
		total_hits += int(stats[k]["hits"])
	if total_hits == 0:
		_fail("no hubo impactos en el combate")
		return
	_matches_done += 1
	if _matches_done >= 2:
		_pass()
		return
	_log("pidiendo revancha")
	_stage = "rematch"
	Net.request_rematch()
	# Cuando ambos piden revancha, la sala vuelve al lobby y _on_room marca "listo".
