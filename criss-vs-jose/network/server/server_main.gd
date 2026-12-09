extends Node
## Punto de entrada del servidor dedicado.
## Uso: godot --headless --path . -- --server [--port=7777]

func _ready() -> void:
	var port := Protocol.DEFAULT_PORT
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--port="):
			port = int(arg.get_slice("=", 1))
	var env_port := OS.get_environment("CVJ_PORT")
	if not env_port.is_empty():
		port = int(env_port)
	var err := Net.start_server(port)
	if err != OK:
		printerr("No se pudo abrir el puerto UDP %d (error %d)" % [port, err])
		get_tree().quit(1)
		return
	print("CRISS VS JOSE - servidor escuchando en UDP %d" % port)
