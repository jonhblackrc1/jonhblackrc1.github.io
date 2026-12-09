extends Node
## Autoload "Audio": efectos de sonido y música.
## Los sonidos son archivos WAV originales generados por tools/gen_audio.py.

const SFX_DIR := "res://audio/sfx/"
const MUSIC := {
	"menu": "res://audio/music/menu_theme.wav",
	"battle": "res://audio/music/battle_theme.wav",
}
const POOL_SIZE := 12

var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _cache: Dictionary = {}
var _current_music := ""
var _enabled := true
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_enabled = not Game.is_server_mode() and DisplayServer.get_name() != "headless"
	if not _enabled:
		return
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_music.finished.connect(func() -> void:
		if not _current_music.is_empty():
			_music.play())


func _get_stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


func play(sfx_name: StringName, volume_db: float = 0.0, pitch_jitter: float = 0.06) -> void:
	if not _enabled or sfx_name == &"":
		return
	var stream := _get_stream(SFX_DIR + String(sfx_name) + ".wav")
	if stream == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db + linear_to_db(maxf(Game.sfx_volume, 0.0001))
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


func play_music(track: String) -> void:
	if not _enabled or track == _current_music:
		return
	_current_music = track
	var stream := _get_stream(MUSIC.get(track, ""))
	_music.stop()
	if stream == null:
		return
	_music.stream = stream
	_apply_music_volume()
	_music.play()


func stop_music() -> void:
	_current_music = ""
	if _music != null:
		_music.stop()


func _apply_music_volume() -> void:
	if _music != null:
		_music.volume_db = linear_to_db(maxf(Game.music_volume * 0.55, 0.0001))


func refresh_volume() -> void:
	_apply_music_volume()
