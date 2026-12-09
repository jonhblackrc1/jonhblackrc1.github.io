class_name AbilityData
extends Resource
## Definición configurable de una habilidad.
## Todos los valores de daño, cooldown, alcance y efectos se editan desde el
## inspector de Godot (archivos .tres de cada personaje) sin tocar código.

enum Kind {
	PROJECTILE,   ## Lanza uno o varios proyectiles hacia el rival.
	SHIELD,       ## Escudo temporal que reduce el daño recibido.
	AREA_TARGET,  ## Golpe en área sobre la posición del rival (con aviso previo).
	AREA_SELF,    ## Onda expansiva centrada en el lanzador.
}

enum Icon { ORB, BOLT, SHIELD, STAR, FIREBALL, COMET, BURST }

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var kind: Kind = Kind.PROJECTILE
@export var damage: float = 50.0
@export var cooldown: float = 0.5
## Tiempo tras lanzar en el que no se puede lanzar otra habilidad ofensiva.
@export var cast_lock: float = 0.15

@export_group("Proyectil")
@export var projectile_speed: float = 900.0
@export var projectile_radius: float = 14.0
@export var projectile_range: float = 700.0
@export var projectile_count: int = 1
@export var spread_degrees: float = 0.0
@export var pierce: bool = false
@export var explosion_radius: float = 0.0
## Porcentaje del daño que reciben los afectados sólo por la explosión.
@export_range(0.0, 1.0) var explosion_damage_ratio: float = 0.7

@export_group("Escudo")
@export var shield_duration: float = 0.0
@export_range(0.0, 1.0) var shield_reduction: float = 0.0

@export_group("Área")
@export var area_radius: float = 0.0
@export var area_delay: float = 0.0
@export var area_range: float = 0.0
@export var knockback: float = 0.0

@export_group("Visual y audio")
@export var color: Color = Color.WHITE
@export var color_secondary: Color = Color.WHITE
@export var icon: Icon = Icon.ORB
@export var cast_sound: StringName = &""
@export var impact_sound: StringName = &"hit"


func is_offensive() -> bool:
	return kind != Kind.SHIELD


## Alcance efectivo usado por la IA y la interfaz.
func effective_range() -> float:
	match kind:
		Kind.PROJECTILE:
			return projectile_range
		Kind.AREA_TARGET:
			return area_range + area_radius * 0.5
		Kind.AREA_SELF:
			return area_radius
	return 0.0
