class_name LevelRewards
extends RefCounted
## Lo que concede una subida de nivel (para avisos y lógica que reaccione).

var level: int = 1
var attribute_points: int = 0
var talent_points: int = 0
## Funciones del juego que se abren en este nivel.
var unlocked: Array[StringName] = []
