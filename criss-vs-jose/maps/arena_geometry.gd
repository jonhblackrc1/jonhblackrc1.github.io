class_name ArenaGeometry
extends RefCounted
## Geometría de colisión de la arena. Es lógica pura (sin nodos) para que
## el servidor, el modo local y la predicción del cliente usen exactamente
## las mismas reglas de colisión.

enum ObstacleKind { ROCK, CRYSTAL, PILLAR, STUMP }

var bounds: Rect2 = Rect2(-1000, -620, 2000, 1240)
## Obstáculos circulares: x, y = centro, z = radio.
var obstacles: Array[Vector3] = []
var obstacle_kinds: Array[int] = []
var spawn_points: Array[Vector2] = [Vector2(-700, 0), Vector2(700, 0)]


static func create_default() -> ArenaGeometry:
	var g := ArenaGeometry.new()
	g.obstacles.assign([
		Vector3(-380, -250, 62), Vector3(380, 250, 62),
		Vector3(-380, 290, 48), Vector3(380, -290, 48),
		Vector3(0, -430, 58), Vector3(0, 430, 58),
		Vector3(-770, -410, 46), Vector3(770, 410, 46),
	])
	g.obstacle_kinds.assign([
		ObstacleKind.ROCK, ObstacleKind.ROCK,
		ObstacleKind.CRYSTAL, ObstacleKind.CRYSTAL,
		ObstacleKind.PILLAR, ObstacleKind.PILLAR,
		ObstacleKind.STUMP, ObstacleKind.STUMP,
	])
	return g


## Empuja un círculo fuera de los obstáculos y lo mantiene dentro de la arena.
func resolve(pos: Vector2, radius: float) -> Vector2:
	var p := pos
	for _i in 2:
		for o in obstacles:
			var c := Vector2(o.x, o.y)
			var min_d := o.z + radius
			var d := p - c
			var l := d.length()
			if l < min_d:
				var n := d / l if l > 0.001 else Vector2.RIGHT
				p = c + n * min_d
		p.x = clampf(p.x, bounds.position.x + radius, bounds.end.x - radius)
		p.y = clampf(p.y, bounds.position.y + radius, bounds.end.y - radius)
	return p


## ¿Un proyectil en `pos` con radio `radius` choca contra un obstáculo?
func hits_obstacle(pos: Vector2, radius: float) -> bool:
	for o in obstacles:
		if pos.distance_squared_to(Vector2(o.x, o.y)) < pow(o.z + radius, 2.0):
			return true
	return false


func is_outside(pos: Vector2, margin: float = 0.0) -> bool:
	return not bounds.grow(margin).has_point(pos)


## Limita un punto objetivo a la arena.
func clamp_point(pos: Vector2, radius: float = 0.0) -> Vector2:
	return Vector2(
		clampf(pos.x, bounds.position.x + radius, bounds.end.x - radius),
		clampf(pos.y, bounds.position.y + radius, bounds.end.y - radius))
