class_name SafeMargin
extends MarginContainer
## Márgenes que respetan el área segura de la pantalla (notch, barras
## redondeadas de Android) además de un margen mínimo.

@export var min_margin: int = 24


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update()
	get_viewport().size_changed.connect(_update)


func _update() -> void:
	var insets := SafeMargin.get_insets(self)
	add_theme_constant_override("margin_left", min_margin + int(insets.x))
	add_theme_constant_override("margin_right", min_margin + int(insets.y))
	add_theme_constant_override("margin_top", min_margin)
	add_theme_constant_override("margin_bottom", min_margin)


## Devuelve los recortes laterales (izquierda, derecha) en unidades del viewport.
static func get_insets(node: CanvasItem) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var screen := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if screen.x <= 0 or safe.size.x <= 0:
		return Vector2.ZERO
	var vp_w := node.get_viewport_rect().size.x
	var k := vp_w / float(screen.x)
	return Vector2(safe.position.x * k, (screen.x - safe.end.x) * k)
