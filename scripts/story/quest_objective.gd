class_name QuestObjective
extends Resource
## Un paso de una misión. Los pasos se cumplen en orden.

enum Type { KILL, COLLECT, REACH, TALK, USE_SKILL, DEFEAT_BOSS }

@export var type: Type = Type.KILL
## Tipo de enemigo, objeto, marcador o NPC. Vacío = cualquiera.
@export var target: StringName = &""
@export var count: int = 1
## Texto del seguimiento («Derrota enemigos»).
@export var text: String = ""
## Lo que se dice al empezar este paso (opcional).
@export var intro: Array[DialogueLine] = []


func matches(event_type: Type, event_target: StringName) -> bool:
	return event_type == type and (target == &"" or target == event_target)


static func make(kind: Type, what: StringName, times: int, label: String) -> QuestObjective:
	var objective := QuestObjective.new()
	objective.type = kind
	objective.target = what
	objective.count = maxi(1, times)
	objective.text = label
	return objective
