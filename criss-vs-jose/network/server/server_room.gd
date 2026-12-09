class_name ServerRoom
extends RefCounted
## Una sala de juego en el servidor: dos jugadores, un código y, durante el
## combate, su propia simulación autoritativa.

var code: String
var state: int = Protocol.RoomState.LOBBY
## Cada jugador: {"id": int, "name": String, "char": String, "ready": bool, "rematch": bool}
var players: Array = []
var sim: MatchSim = null
var tick: int = 0
var created_at: float = 0.0
var last_activity: float = 0.0


func _init(p_code: String, now: float) -> void:
	code = p_code
	created_at = now
	last_activity = now


func is_full() -> bool:
	return players.size() >= 2


func has_player(id: int) -> bool:
	return not get_entry(id).is_empty()


func get_entry(id: int) -> Dictionary:
	for p in players:
		if p["id"] == id:
			return p
	return {}


func add_player(id: int, player_name: String, char_id: String) -> void:
	players.append({"id": id, "name": player_name, "char": char_id, "ready": false, "rematch": false})


func remove_player(id: int) -> void:
	for i in players.size():
		if players[i]["id"] == id:
			players.remove_at(i)
			return


func char_taken_by_other(id: int, char_id: String) -> bool:
	for p in players:
		if p["id"] != id and p["char"] == char_id:
			return true
	return false


func free_character_for(id: int) -> String:
	for c in CharacterDB.IDS:
		if not char_taken_by_other(id, c):
			return c
	return CharacterDB.IDS[0]


func all_ready() -> bool:
	if players.size() < 2:
		return false
	for p in players:
		if not p["ready"]:
			return false
	return true


func all_rematch() -> bool:
	if players.size() < 2:
		return false
	for p in players:
		if not p["rematch"]:
			return false
	return true


func reset_to_lobby() -> void:
	state = Protocol.RoomState.LOBBY
	sim = null
	tick = 0
	for p in players:
		p["ready"] = false
		p["rematch"] = false


func peer_ids() -> Array[int]:
	var ids: Array[int] = []
	for p in players:
		ids.append(p["id"])
	return ids


func to_info() -> Dictionary:
	return {
		"code": code,
		"state": state,
		"host": players[0]["id"] if not players.is_empty() else 0,
		"players": players.duplicate(true),
	}
