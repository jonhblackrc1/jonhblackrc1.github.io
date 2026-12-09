extends Node
## Cliente de prueba online. Lanza el runner en /root.
## Uso: godot --headless --path . res://tests/net_test_client.tscn -- --role=create|join|intruder --code-file=/tmp/x --port=7777

func _ready() -> void:
	var runner := Node.new()
	runner.name = "NetTestRunner"
	runner.set_script(load("res://tests/net_test_runner.gd"))
	get_tree().root.add_child.call_deferred(runner)
