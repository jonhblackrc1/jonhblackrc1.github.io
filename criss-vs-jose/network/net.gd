extends Node
## Autoload "Net": capa de red basada en ENetMultiplayerPeer.
##
## El mismo script se ejecuta en el cliente (móvil) y en el servidor
## dedicado, porque las RPC de Godot necesitan que el nodo exista con la
## misma ruta (/root/Net) en ambos lados.
##
## Arquitectura cliente-servidor con autoridad del servidor:
##  * Los clientes NUNCA se conectan entre sí. Ambos se conectan (conexión
##    saliente UDP) a un servidor público, que actúa como intermediario
##    (relay) y como árbitro. Así funciona detrás de NAT/4G/Wi-Fi sin abrir
##    puertos en los móviles.
##  * El cliente sólo envía entradas (joystick) y peticiones de habilidad.
##  * El servidor simula el combate (MatchSim) y envía instantáneas y eventos.

signal connected_to_server
signal connection_failed(reason: String)
signal disconnected(reason: String)
signal room_updated(info: Dictionary)
signal server_message(text: String)
signal match_started(cfg: Dictionary)
signal snapshot_received(snap: Array)
signal events_received(events: Array)
signal opponent_left

enum State { OFFLINE, CONNECTING, CONNECTED, SERVER }

var state: State = State.OFFLINE
var my_id: int = 0
var room: Dictionary = {}
var ping_ms: float = 0.0
var server: GameServer = null

var _connect_timer: float = 0.0
var _ping_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func is_online() -> bool:
	return state == State.CONNECTED


func is_server() -> bool:
	return state == State.SERVER


func _process(delta: float) -> void:
	match state:
		State.CONNECTING:
			_connect_timer -= delta
			if _connect_timer <= 0.0:
				_reset_peer()
				connection_failed.emit("El servidor no responde. Revisa la dirección en Ajustes y tu conexión a Internet.")
		State.CONNECTED:
			_ping_timer -= delta
			if _ping_timer <= 0.0:
				_ping_timer = 1.0
				_c_ping.rpc_id(1, Time.get_ticks_msec())


# ==========================================================================
# Servidor
# ==========================================================================

func start_server(port: int) -> Error:
	_reset_peer()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, Protocol.MAX_CLIENTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	var scene_mp := multiplayer as SceneMultiplayer
	if scene_mp != null:
		scene_mp.server_relay = false
	state = State.SERVER
	server = GameServer.new()
	server.name = "GameServer"
	add_child(server)
	server.setup(self)
	return OK


# ==========================================================================
# Cliente: API pública
# ==========================================================================

func connect_to_server(host: String, port: int) -> void:
	_reset_peer()
	var address := host.strip_edges()
	if address.is_empty():
		_fail_deferred("Configura la dirección del servidor en Ajustes.")
		return
	if not address.is_valid_ip_address():
		address = IP.resolve_hostname(address, IP.TYPE_IPV4)
		if address.is_empty():
			_fail_deferred("No se encontró el servidor «%s». Revisa la dirección o tu conexión." % host)
			return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		_fail_deferred("No se pudo iniciar la conexión (error %d)." % err)
		return
	multiplayer.multiplayer_peer = peer
	state = State.CONNECTING
	_connect_timer = Protocol.CONNECT_TIMEOUT


func disconnect_from_server() -> void:
	if state == State.CONNECTED or state == State.CONNECTING:
		_reset_peer()


func create_room() -> void:
	if is_online():
		_c_create_room.rpc_id(1)


func join_room(code: String) -> void:
	if is_online():
		_c_join_room.rpc_id(1, Protocol.sanitize_code(code))


func pick_character(char_id: String) -> void:
	if is_online():
		_c_pick.rpc_id(1, char_id)


func set_ready(ready: bool) -> void:
	if is_online():
		_c_ready.rpc_id(1, ready)


func send_input(seq: int, move: Vector2) -> void:
	if is_online():
		_c_input.rpc_id(1, seq, move)


func request_cast(slot: int) -> void:
	if is_online():
		_c_cast.rpc_id(1, slot)


func request_rematch() -> void:
	if is_online():
		_c_rematch.rpc_id(1)


func leave_room() -> void:
	if is_online():
		_c_leave.rpc_id(1)
	room = {}


func get_room_player(peer_id: int) -> Dictionary:
	for p in room.get("players", []):
		if int(p["id"]) == peer_id:
			return p
	return {}


func get_room_opponent() -> Dictionary:
	for p in room.get("players", []):
		if int(p["id"]) != my_id:
			return p
	return {}


# ==========================================================================
# Cliente: eventos de conexión
# ==========================================================================

func _on_connected() -> void:
	_c_hello.rpc_id(1, Protocol.VERSION, Game.player_name)


func _on_connection_failed() -> void:
	_reset_peer()
	connection_failed.emit("No se pudo conectar con el servidor.")


func _on_server_disconnected() -> void:
	var was_connected := state == State.CONNECTED
	_reset_peer()
	if was_connected:
		disconnected.emit("Se perdió la conexión con el servidor.")
	else:
		connection_failed.emit("El servidor cerró la conexión.")


func _reset_peer() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if state != State.SERVER:
		state = State.OFFLINE
	my_id = 0
	room = {}


func _fail_deferred(msg: String) -> void:
	connection_failed.emit.call_deferred(msg)


# ==========================================================================
# RPC cliente -> servidor (el servidor valida todo lo que recibe)
# ==========================================================================

@rpc("any_peer", "call_remote", "reliable")
func _c_hello(version, player_name) -> void:
	if server != null:
		server.on_hello(multiplayer.get_remote_sender_id(), version, player_name)


@rpc("any_peer", "call_remote", "reliable")
func _c_create_room() -> void:
	if server != null:
		server.on_create_room(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _c_join_room(code) -> void:
	if server != null:
		server.on_join_room(multiplayer.get_remote_sender_id(), code)


@rpc("any_peer", "call_remote", "reliable")
func _c_pick(char_id) -> void:
	if server != null:
		server.on_pick(multiplayer.get_remote_sender_id(), char_id)


@rpc("any_peer", "call_remote", "reliable")
func _c_ready(ready) -> void:
	if server != null:
		server.on_ready(multiplayer.get_remote_sender_id(), ready)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _c_input(seq, move) -> void:
	if server != null:
		server.on_input(multiplayer.get_remote_sender_id(), seq, move)


@rpc("any_peer", "call_remote", "reliable")
func _c_cast(slot) -> void:
	if server != null:
		server.on_cast(multiplayer.get_remote_sender_id(), slot)


@rpc("any_peer", "call_remote", "reliable")
func _c_rematch() -> void:
	if server != null:
		server.on_rematch(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _c_leave() -> void:
	if server != null:
		server.on_leave(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "unreliable")
func _c_ping(t) -> void:
	if server != null:
		_s_pong.rpc_id(multiplayer.get_remote_sender_id(), t)


# ==========================================================================
# RPC servidor -> cliente
# ==========================================================================

@rpc("authority", "call_remote", "reliable")
func _s_welcome(peer_id: int) -> void:
	my_id = peer_id
	state = State.CONNECTED
	_ping_timer = 0.0
	connected_to_server.emit()


@rpc("authority", "call_remote", "reliable")
func _s_error(msg: String) -> void:
	server_message.emit(msg)


@rpc("authority", "call_remote", "reliable")
func _s_room(info: Dictionary) -> void:
	room = info
	room_updated.emit(info)


@rpc("authority", "call_remote", "reliable")
func _s_opponent_left() -> void:
	opponent_left.emit()


@rpc("authority", "call_remote", "reliable")
func _s_match_start(cfg: Dictionary) -> void:
	match_started.emit(cfg)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _s_snapshot(snap: Array) -> void:
	snapshot_received.emit(snap)


@rpc("authority", "call_remote", "reliable")
func _s_events(events: Array) -> void:
	events_received.emit(events)


@rpc("authority", "call_remote", "unreliable")
func _s_pong(t: int) -> void:
	var rtt := float(Time.get_ticks_msec() - t)
	ping_ms = rtt if ping_ms <= 0.0 else lerpf(ping_ms, rtt, 0.3)
