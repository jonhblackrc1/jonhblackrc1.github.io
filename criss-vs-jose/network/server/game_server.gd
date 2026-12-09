class_name GameServer
extends Node
## Servidor dedicado autoritativo y de intermediación (matchmaking por
## código de sala).
##
## - Gestiona muchas salas a la vez en un único proceso.
## - Cada sala en combate ejecuta su propio MatchSim a 60 Hz.
## - Valida todas las peticiones de los clientes (versión, nombre, código,
##   personaje, cooldowns, velocidad de movimiento, frecuencia de mensajes).
##
## Para escalar: ejecutar varios procesos/servidores y repartir los códigos
## de sala mediante un directorio HTTP (ver server/README.md).

const MAX_INPUTS_PER_SECOND := 90
const MAX_ACTIONS_PER_SECOND := 20

var net: Node
var rooms: Dictionary = {}   # code -> ServerRoom
var peers: Dictionary = {}   # peer_id -> Dictionary

var _rng := RandomNumberGenerator.new()
var _maintenance_timer := 0.0
var _rate_timer := 0.0


func setup(p_net: Node) -> void:
	net = p_net
	_rng.randomize()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	_log("Servidor CRISS VS JOSE listo (protocolo v%d)" % Protocol.VERSION)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _log(msg: String) -> void:
	print("[%s] %s" % [Time.get_time_string_from_system(), msg])


# --------------------------------------------------------------------------
# Conexiones
# --------------------------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	peers[id] = {"name": "", "room": "", "hello": false, "inputs": 0, "actions": 0}
	_log("Conectado peer %d (%d en línea)" % [id, peers.size()])


func _on_peer_disconnected(id: int) -> void:
	_leave_room(id)
	peers.erase(id)
	_log("Desconectado peer %d (%d en línea)" % [id, peers.size()])


## ¿Sigue el cliente conectado? (evita enviar a quien se está desconectando)
func _connected(id: int) -> bool:
	if not peers.has(id):
		return false
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return false
	var p := enet.get_peer(id)
	return p != null and p.get_state() == ENetPacketPeer.STATE_CONNECTED


func _kick(id: int, msg: String) -> void:
	if not _connected(id):
		return
	net._s_error.rpc_id(id, msg)
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer != null:
		peer.disconnect_peer(id)


func _rate_ok(id: int, key: String, limit: int) -> bool:
	if not peers.has(id):
		return false
	peers[id][key] += 1
	return peers[id][key] <= limit


func _room_of(id: int) -> ServerRoom:
	if not peers.has(id):
		return null
	var code: String = peers[id]["room"]
	return rooms.get(code) as ServerRoom


# --------------------------------------------------------------------------
# Peticiones de los clientes
# --------------------------------------------------------------------------

func on_hello(id: int, version, player_name) -> void:
	if not peers.has(id):
		return
	if typeof(version) != TYPE_INT or version != Protocol.VERSION:
		_kick(id, "Versión incompatible. Actualiza CRISS VS JOSE.")
		return
	peers[id]["name"] = Protocol.sanitize_name(str(player_name))
	peers[id]["hello"] = true
	net._s_welcome.rpc_id(id, id)


func on_create_room(id: int) -> void:
	if not _rate_ok(id, "actions", MAX_ACTIONS_PER_SECOND) or not peers[id]["hello"]:
		return
	if _room_of(id) != null:
		_leave_room(id)
	if rooms.size() >= Protocol.MAX_ROOMS:
		net._s_error.rpc_id(id, "El servidor está lleno. Inténtalo en unos minutos.")
		return
	var code := Protocol.random_code(_rng)
	while rooms.has(code):
		code = Protocol.random_code(_rng)
	var room := ServerRoom.new(code, _now())
	room.add_player(id, peers[id]["name"], CharacterDB.IDS[0])
	rooms[code] = room
	peers[id]["room"] = code
	_log("Sala %s creada por %s" % [code, peers[id]["name"]])
	_broadcast_room(room)


func on_join_room(id: int, code) -> void:
	if not _rate_ok(id, "actions", MAX_ACTIONS_PER_SECOND) or not peers[id]["hello"]:
		return
	var clean := Protocol.sanitize_code(str(code))
	var room := rooms.get(clean) as ServerRoom
	if room == null:
		net._s_error.rpc_id(id, "No existe ninguna sala con el código %s." % clean)
		return
	if room.has_player(id):
		_broadcast_room(room)
		return
	if room.is_full():
		net._s_error.rpc_id(id, "La sala %s ya está completa." % clean)
		return
	if room.state != Protocol.RoomState.LOBBY:
		net._s_error.rpc_id(id, "La partida de la sala %s ya empezó." % clean)
		return
	if _room_of(id) != null:
		_leave_room(id)
	room.add_player(id, peers[id]["name"], room.free_character_for(id))
	room.last_activity = _now()
	peers[id]["room"] = clean
	_log("%s se unió a la sala %s" % [peers[id]["name"], clean])
	_broadcast_room(room)


func on_pick(id: int, char_id) -> void:
	if not _rate_ok(id, "actions", MAX_ACTIONS_PER_SECOND):
		return
	var room := _room_of(id)
	if room == null or room.state != Protocol.RoomState.LOBBY:
		return
	var c := str(char_id)
	if not CharacterDB.is_valid(c):
		return
	if room.char_taken_by_other(id, c):
		net._s_error.rpc_id(id, "Ese personaje ya lo eligió tu rival.")
		return
	var entry := room.get_entry(id)
	entry["char"] = c
	entry["ready"] = false
	room.last_activity = _now()
	_broadcast_room(room)


func on_ready(id: int, ready) -> void:
	if not _rate_ok(id, "actions", MAX_ACTIONS_PER_SECOND):
		return
	var room := _room_of(id)
	if room == null or room.state != Protocol.RoomState.LOBBY:
		return
	room.get_entry(id)["ready"] = typeof(ready) == TYPE_BOOL and ready
	room.last_activity = _now()
	_broadcast_room(room)
	if room.all_ready():
		_start_match(room)


func on_input(id: int, seq, move) -> void:
	if not _rate_ok(id, "inputs", MAX_INPUTS_PER_SECOND):
		return
	if typeof(seq) != TYPE_INT or typeof(move) != TYPE_VECTOR2:
		return
	var room := _room_of(id)
	if room != null and room.state == Protocol.RoomState.PLAYING and room.sim != null:
		room.sim.set_input(id, move, seq)


func on_cast(id: int, slot) -> void:
	if not _rate_ok(id, "actions", MAX_ACTIONS_PER_SECOND):
		return
	if typeof(slot) != TYPE_INT:
		return
	var room := _room_of(id)
	if room != null and room.state == Protocol.RoomState.PLAYING and room.sim != null:
		room.sim.try_cast(id, slot)


func on_rematch(id: int) -> void:
	var room := _room_of(id)
	if room == null or room.state != Protocol.RoomState.ENDED:
		return
	room.get_entry(id)["rematch"] = true
	if room.all_rematch():
		room.reset_to_lobby()
		_log("Revancha en la sala %s" % room.code)
	_broadcast_room(room)


func on_leave(id: int) -> void:
	_leave_room(id)


# --------------------------------------------------------------------------
# Salas
# --------------------------------------------------------------------------

func _leave_room(id: int) -> void:
	var room := _room_of(id)
	if room == null:
		return
	peers[id]["room"] = ""
	if room.state == Protocol.RoomState.PLAYING and room.sim != null:
		room.sim.forfeit(id)
		_flush_events(room)
	room.remove_player(id)
	if room.players.is_empty():
		rooms.erase(room.code)
		_log("Sala %s cerrada" % room.code)
		return
	room.reset_to_lobby()
	for pid in room.peer_ids():
		if _connected(pid):
			net._s_opponent_left.rpc_id(pid)
	_broadcast_room(room)


func _broadcast_room(room: ServerRoom) -> void:
	var info := room.to_info()
	for pid in room.peer_ids():
		if _connected(pid):
			net._s_room.rpc_id(pid, info)


func _start_match(room: ServerRoom) -> void:
	room.state = Protocol.RoomState.PLAYING
	room.tick = 0
	room.sim = MatchSim.new()
	var cfg_players: Array = []
	for p in room.players:
		var sp := room.sim.add_player(p["id"], p["name"], CharacterDB.get_stats(p["char"]))
		cfg_players.append({"id": p["id"], "name": p["name"], "char": p["char"], "slot": sp.slot})
	var cfg := {"code": room.code, "players": cfg_players, "duration": room.sim.time_left}
	for pid in room.peer_ids():
		net._s_match_start.rpc_id(pid, cfg)
	_broadcast_room(room)
	_log("Combate iniciado en la sala %s" % room.code)


func _flush_events(room: ServerRoom) -> void:
	var events := room.sim.take_events()
	if events.is_empty():
		return
	for pid in room.peer_ids():
		if _connected(pid):
			net._s_events.rpc_id(pid, events)


func _physics_process(delta: float) -> void:
	for code in rooms.keys():
		var room: ServerRoom = rooms[code]
		if room.state != Protocol.RoomState.PLAYING or room.sim == null:
			continue
		room.sim.step(delta)
		room.tick += 1
		_flush_events(room)
		if room.tick % Protocol.SNAPSHOT_EVERY_TICKS == 0:
			var snap := room.sim.snapshot()
			for pid in room.peer_ids():
				if _connected(pid):
					net._s_snapshot.rpc_id(pid, snap)
		if room.sim.phase == MatchSim.Phase.OVER and room.sim.phase_time > 0.5:
			room.state = Protocol.RoomState.ENDED
			room.last_activity = _now()
			_log("Combate terminado en la sala %s (ganador %d, %s)" % [code, room.sim.winner, room.sim.over_reason])
			_broadcast_room(room)


func _process(delta: float) -> void:
	_rate_timer -= delta
	if _rate_timer <= 0.0:
		_rate_timer = 1.0
		for id in peers:
			peers[id]["inputs"] = 0
			peers[id]["actions"] = 0
	_maintenance_timer -= delta
	if _maintenance_timer <= 0.0:
		_maintenance_timer = 10.0
		var now := _now()
		for code in rooms.keys():
			var room: ServerRoom = rooms[code]
			if room.state != Protocol.RoomState.PLAYING and now - room.last_activity > Protocol.LOBBY_IDLE_TIMEOUT:
				for pid in room.peer_ids():
					_kick(pid, "La sala %s se cerró por inactividad." % code)
				rooms.erase(code)
