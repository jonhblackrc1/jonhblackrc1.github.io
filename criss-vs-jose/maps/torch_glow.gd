extends Node2D
## Resplandor parpadeante de una antorcha (mezcla aditiva, sin luces 2D
## para que sea barato en móviles).

var _t := randf() * 10.0


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var f := 1.0 + sin(_t * 11.0) * 0.06 + sin(_t * 7.3) * 0.05
	draw_circle(Vector2.ZERO, 70.0 * f, Color(1.0, 0.5, 0.15, 0.08))
	draw_circle(Vector2.ZERO, 40.0 * f, Color(1.0, 0.6, 0.2, 0.12))
	draw_circle(Vector2.ZERO, 18.0 * f, Color(1.0, 0.85, 0.4, 0.25))
