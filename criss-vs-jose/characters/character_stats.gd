class_name CharacterStats
extends Resource
## Estadísticas y apariencia configurables de un personaje.

enum HairStyle { STAR_PONYTAIL, SPIKY_BANDANA }

@export var id: StringName = &"criss"
@export var display_name: String = "Criss"
@export var title: String = ""
@export_multiline var description: String = ""

@export_group("Estadísticas")
@export var max_hp: float = 1000.0
@export var move_speed: float = 290.0
@export var body_radius: float = 30.0
@export var damage_multiplier: float = 1.0
@export_range(0.0, 0.9) var defense: float = 0.0

@export_group("Apariencia")
@export var primary_color: Color = Color("7b3fe4")
@export var secondary_color: Color = Color("36d6e7")
@export var skin_color: Color = Color("ffd7b8")
@export var hair_color: Color = Color("5b2bb5")
@export var accent_color: Color = Color("ffd84d")
@export var hair_style: HairStyle = HairStyle.STAR_PONYTAIL

@export_group("Habilidades")
## Exactamente 4 habilidades: básica, especial, defensa y definitiva.
@export var abilities: Array = []


func get_ability(slot: int) -> AbilityData:
	if slot < 0 or slot >= abilities.size():
		return null
	return abilities[slot] as AbilityData
