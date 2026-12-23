class_name SendaData
extends Resource
## Una senda: la especialización de una rama de talentos (docs/TALENTS.md). Cada arma tiene
## dos; el héroe elige una al aprender su «regla» (el primer nodo de la senda) y, mientras
## la siga, no puede aprender nodos de la otra. Se cambia gratis en la Plaza (reinicio).
## Las genera tools/progression/make_talents.gd y viven en TalentCatalog.sendas.
## Lo que la regla HACE no está aquí: está en SendaRules, por id.

@export var id: StringName
## Rama (arma) a la que pertenece.
@export var path: TalentData.Path = TalentData.Path.SWORD_SHIELD
@export var display_name: String = ""
## Su fantasía en tres o cuatro palabras («Quema y arrasa»).
@export var motto: String = ""
## Cómo se juega, en una o dos frases.
@export_multiline var description: String = ""
@export var color: Color = Color.WHITE
## Icono de UiIcons.
@export var icon: StringName = &"burst"
## Estado que deja en los enemigos (EnemyStatus.Kind) o -1 si no usa ninguno.
@export var status: int = -1
## Fila del árbol que ocupa (0 arriba, 2 abajo).
@export_range(0, 2) var lane: int = 0
## El nodo que la elige: la regla del golpe básico.
@export var rule_talent: StringName = &""
## Lo que llegará con la región 2 (formas de las demás habilidades y cumbre), para la
## pantalla de elección: se enseña en gris, no se puede aprender aún.
@export var upcoming: PackedStringArray = []
