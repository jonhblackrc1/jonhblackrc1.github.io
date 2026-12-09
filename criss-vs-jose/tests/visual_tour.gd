extends Node
## Recorre todas las pantallas y guarda capturas (para revisar el aspecto).
## Uso: godot --path . --rendering-driver opengl3 res://tests/visual_tour.tscn -- --out=/ruta
## Crea el "runner" en /root para que sobreviva a los cambios de escena.

func _ready() -> void:
	var runner := Node.new()
	runner.name = "TourRunner"
	runner.set_script(load("res://tests/tour_runner.gd"))
	get_tree().root.add_child.call_deferred(runner)
