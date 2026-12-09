class_name Protocol
extends RefCounted
## Constantes compartidas entre cliente y servidor.

## Se incrementa cuando cambia el protocolo; el servidor rechaza clientes
## con una versión distinta.
const VERSION := 1
const DEFAULT_PORT := 7777
const MAX_CLIENTS := 512
const MAX_ROOMS := 256
const ROOM_CODE_LENGTH := 5
## Sin letras ni números ambiguos (0/O, 1/I).
const ROOM_CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const MAX_NAME_LENGTH := 14
const SNAPSHOT_EVERY_TICKS := 3      # 60 Hz / 3 = 20 instantáneas por segundo
const LOBBY_IDLE_TIMEOUT := 900.0    # segundos que una sala vacía/esperando puede vivir
const CONNECT_TIMEOUT := 8.0

enum RoomState { LOBBY, PLAYING, ENDED }

# Canales ENet: 0 = fiable (eventos), 1 = entradas, 2 = instantáneas.
const CHANNEL_INPUT := 1
const CHANNEL_SNAPSHOT := 2


static func sanitize_name(n: String) -> String:
	var clean := ""
	for c in n.strip_edges():
		if c.unicode_at(0) >= 32 and c != "\n":
			clean += c
	clean = clean.substr(0, MAX_NAME_LENGTH).strip_edges()
	return clean if not clean.is_empty() else "Jugador"


static func sanitize_code(code: String) -> String:
	var out := ""
	for c in code.to_upper():
		if ROOM_CODE_CHARS.contains(c):
			out += c
	return out.substr(0, ROOM_CODE_LENGTH)


static func random_code(rng: RandomNumberGenerator) -> String:
	var s := ""
	for _i in ROOM_CODE_LENGTH:
		s += ROOM_CODE_CHARS[rng.randi_range(0, ROOM_CODE_CHARS.length() - 1)]
	return s
