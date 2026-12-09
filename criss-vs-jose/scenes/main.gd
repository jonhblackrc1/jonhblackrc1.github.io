extends Node
## Escena de arranque: decide si ejecutar el servidor dedicado o el juego.

func _ready() -> void:
	if Game.is_server_mode():
		get_tree().change_scene_to_file.call_deferred("res://network/server/server_main.tscn")
	else:
		Game.goto("splash")
