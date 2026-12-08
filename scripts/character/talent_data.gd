class_name TalentData
extends Resource
## Definición de un talento (dato de diseño, un .tres por talento).
## Añadir un talento = crear su .tres y añadirlo a TalentCatalog. El núcleo no cambia.

enum Path { OFFENSIVE, DEFENSIVE, MYSTIC }

@export var id: StringName
@export var display_name: String = ""
## Texto de ambientación. El efecto numérico se genera desde los modificadores.
@export_multiline var description: String = ""
@export var path: Path = Path.OFFENSIVE
## Icono dibujado por UiIcons (sword, crosshair, burst, heart, shield, wind, orb, drop, rune…).
@export var icon: StringName = &"sword"
@export var max_rank: int = 5
## Columna en el árbol de su rama (0 izquierda, 1 centro, 2 derecha).
## La fila la marca el requisito de puntos en la rama (cada umbral es un nivel del árbol).
@export_range(0, 2) var tree_column: int = 1
## Puntos por rango.
@export var cost: int = 1

@export_group("Requisitos")
@export var required_level: int = 1
## Puntos ya invertidos en OTROS talentos de este mismo camino.
@export var required_path_points: int = 0
## Talentos que deben tener al menos un rango.
@export var required_talents: Array[StringName] = []

@export_group("Efecto")
## Efecto de UN rango. El total es efecto × rango.
@export var modifiers_per_rank: Array[StatModifier] = []


func modifiers_for_rank(rank: int) -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	if rank <= 0:
		return result
	for modifier in modifiers_per_rank:
		if modifier:
			result.append(modifier.scaled(rank))
	return result


## "+4 % daño físico" (por rango) o el total para un rango concreto.
func describe_effect(rank: int = 1) -> String:
	var parts: PackedStringArray = []
	for modifier in modifiers_for_rank(maxi(1, rank)):
		parts.append(modifier.describe())
	return ", ".join(parts)


static func path_name(value: Path) -> String:
	match value:
		Path.OFFENSIVE:
			return "Ofensivo"
		Path.DEFENSIVE:
			return "Defensivo"
	return "Místico"
