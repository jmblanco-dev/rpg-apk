class_name DialogueLine
extends Resource
## Una frase de diálogo: quién habla (StorySpeakers) y qué dice.

@export var speaker: StringName = &"lumo"
@export_multiline var text: String = ""


static func make(who: StringName, line: String) -> DialogueLine:
	var result := DialogueLine.new()
	result.speaker = who
	result.text = line
	return result
