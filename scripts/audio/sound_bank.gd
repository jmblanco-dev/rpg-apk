class_name SoundBank
extends Resource
## Tabla de sonidos del juego. Cambiar o añadir un sonido = editar el .tres, sin código.

@export var events: Array[SoundEvent] = []


func find(id: StringName) -> SoundEvent:
	for event in events:
		if event and event.id == id:
			return event
	return null
