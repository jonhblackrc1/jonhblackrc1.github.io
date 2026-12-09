extends Node
## Autoload "Game": estado global, ajustes persistentes y navegación entre
## pantallas.

signal back_requested

enum Mode { LOCAL, ONLINE }

const SETTINGS_PATH := "user://settings.cfg"
const SCENES := {
	"splash": "res://ui/screens/splash.tscn",
	"menu": "res://ui/screens/main_menu.tscn",
	"settings": "res://ui/screens/settings.tscn",
	"create": "res://ui/screens/create_room.tscn",
	"join": "res://ui/screens/join_room.tscn",
	"select": "res://ui/screens/character_select.tscn",
	"arena": "res://maps/arena.tscn",
	"result": "res://ui/screens/result.tscn",
}

var mode: Mode = Mode.LOCAL
var player_name: String = "Jugador"
var selected_char: String = "criss"
var cpu_skill: float = 0.55
var server_host: String = ""
var server_port: int = Protocol.DEFAULT_PORT
var music_volume: float = 0.6
var sfx_volume: float = 0.9
## Configuración del combate online recibida del servidor.
var match_config: Dictionary = {}
## Resultado del último combate para la pantalla de victoria/derrota.
var last_result: Dictionary = {}
## Mensaje que mostrará el menú principal (p. ej. "se perdió la conexión").
var pending_notice: String = ""
var server_mode: bool = false
## Sólo para pruebas automáticas: la CPU también controla al jugador local.
var autoplay: bool = false
## Demo automática (prueba en emulador Android): recorre menús y combate solo.
var autodemo: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	server_mode = is_server_mode()
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if "--autodemo" in args:
		autodemo = true
		autoplay = true
		print("AUTODEMO: activada")
	_setup_input_map()
	load_settings()
	if not server_mode:
		get_tree().root.theme = UITheme.build()
		_connect_net.call_deferred()


func _connect_net() -> void:
	Net.disconnected.connect(_on_net_disconnected)


static func is_server_mode() -> bool:
	if OS.has_feature("dedicated_server"):
		return true
	return "--server" in OS.get_cmdline_user_args() or "--server" in OS.get_cmdline_args()


func goto(key: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(SCENES[key])


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back_requested.emit()


func _on_net_disconnected(reason: String) -> void:
	if mode == Mode.ONLINE:
		pending_notice = reason
		goto("menu")


func start_local_match(char_id: String) -> void:
	mode = Mode.LOCAL
	selected_char = char_id
	match_config = {
		"players": [
			{"id": 1, "name": player_name, "char": char_id, "slot": 0},
			{"id": 2, "name": "CPU", "char": CharacterDB.other(char_id), "slot": 1},
		],
		"duration": MatchSim.DEFAULT_DURATION,
		"local_id": 1,
	}
	goto("arena")


# --------------------------------------------------------------------------
# Ajustes
# --------------------------------------------------------------------------

func default_server_host() -> String:
	return str(ProjectSettings.get_setting("criss_vs_jose/network/default_server_host", "127.0.0.1"))


func load_settings() -> void:
	server_host = default_server_host()
	server_port = int(ProjectSettings.get_setting("criss_vs_jose/network/default_server_port", Protocol.DEFAULT_PORT))
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	player_name = Protocol.sanitize_name(str(cfg.get_value("player", "name", player_name)))
	selected_char = str(cfg.get_value("player", "char", selected_char))
	cpu_skill = float(cfg.get_value("player", "cpu_skill", cpu_skill))
	server_host = str(cfg.get_value("network", "host", server_host))
	server_port = int(cfg.get_value("network", "port", server_port))
	music_volume = float(cfg.get_value("audio", "music", music_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx", sfx_volume))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "name", player_name)
	cfg.set_value("player", "char", selected_char)
	cfg.set_value("player", "cpu_skill", cpu_skill)
	cfg.set_value("network", "host", server_host)
	cfg.set_value("network", "port", server_port)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.save(SETTINGS_PATH)


# --------------------------------------------------------------------------
# Controles de teclado (para probar en PC; en Android se usan los táctiles)
# --------------------------------------------------------------------------

func _setup_input_map() -> void:
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("move_up", [KEY_W, KEY_UP])
	_add_keys("move_down", [KEY_S, KEY_DOWN])
	_add_keys("ability_1", [KEY_J, KEY_SPACE, KEY_1])
	_add_keys("ability_2", [KEY_K, KEY_2])
	_add_keys("ability_3", [KEY_L, KEY_3])
	_add_keys("ability_4", [KEY_I, KEY_4])


func _add_keys(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
