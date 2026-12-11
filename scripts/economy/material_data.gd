class_name MaterialData
extends Resource
## Un material (de monstruo, de región o de forja). Se acumula en la cartera por cantidad.

## Mejora: subir de nivel y afinar piezas. Ascenso: subir de calidad y fabricar armas avanzadas.
enum Group { UPGRADE, ASCENSION }

const GROUP_NAMES := {Group.UPGRADE: "Mejora", Group.ASCENSION: "Ascenso"}

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var color: Color = Color(0.5, 0.85, 0.55)
## Icono de UiIcons.
@export var icon: StringName = &"ore"
@export var group: Group = Group.UPGRADE


func group_name() -> String:
	return GROUP_NAMES.get(group, "")
