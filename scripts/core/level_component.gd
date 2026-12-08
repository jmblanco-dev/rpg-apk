class_name LevelComponent
extends Node
## Nivel y experiencia del personaje en la escena. Es una fachada sobre
## ExperienceSystem (la lógica y la curva viven allí y en ProgressionConfig):
## el HUD y el generador de enemigos siguen leyendo `level` y sus señales.

signal xp_changed(xp: int, xp_to_next: int)
signal leveled_up(new_level: int)

var experience: ExperienceSystem

var level: int:
	get:
		return experience.level if experience else 1

var xp: int:
	get:
		return experience.xp if experience else 0


func bind(system: ExperienceSystem) -> void:
	if experience:
		experience.xp_changed.disconnect(_on_xp_changed)
		experience.leveled_up.disconnect(_on_leveled_up)
	experience = system
	experience.xp_changed.connect(_on_xp_changed)
	experience.leveled_up.connect(_on_leveled_up)


func xp_to_next() -> int:
	return experience.xp_to_next() if experience else 0


func get_progress() -> float:
	return experience.get_progress() if experience else 0.0


func _on_xp_changed(value: int, next: int) -> void:
	xp_changed.emit(value, next)


func _on_leveled_up(new_level: int) -> void:
	leveled_up.emit(new_level)
