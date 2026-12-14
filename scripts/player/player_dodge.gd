class_name PlayerDodge
extends Node
## Esquiva direccional: desplazamiento rápido con invulnerabilidad breve,
## coste de resistencia y enfriamiento. Durante la esquiva se atraviesan
## los enemigos (no las paredes).

signal dodge_started(direction: Vector3)
signal dodge_ended
## Se intentó esquivar sin resistencia suficiente (feedback en el HUD).
signal dodge_failed

## Coste base. El real lo ajustan Agilidad y talentos: get_stamina_cost().
@export var stamina_cost: float = 25.0
@export var distance: float = 3.6
@export var duration: float = 0.44
@export var invulnerability_time: float = 0.44
@export var cooldown: float = 0.3

const ENEMY_LAYER := 3

var is_active: bool = false
var direction: Vector3 = Vector3(0, 0, 1)

var _player: Player
var _time_left: float = 0.0
var _cooldown_left: float = 0.0


func setup(player: Player) -> void:
	_player = player


func try_dodge(input_direction: Vector3) -> bool:
	if is_active or _cooldown_left > 0.0:
		return false
	if not _player.consume_stamina(get_stamina_cost()):
		dodge_failed.emit()
		return false
	var dir := input_direction if input_direction.length_squared() > 0.01 else _player.facing
	direction = Vector3(dir.x, 0, dir.z).normalized()
	is_active = true
	_time_left = duration
	_cooldown_left = duration + cooldown
	# Evasión (Agilidad): la invulnerabilidad dura un poco más que el giro.
	_player.health.grant_iframes(invulnerability_time + (_player.stats.get_value(Stat.DODGE_GRACE) if _player.stats else 0.0))
	_player.set_collision_mask_value(ENEMY_LAYER, false)
	PerfMonitor.mark(&"esquiva")
	dodge_started.emit(direction)
	return true


func tick(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if not is_active:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		is_active = false
		_player.set_collision_mask_value(ENEMY_LAYER, true)
		dodge_ended.emit()


## Rodar: arranque firme que se frena con suavidad (media = distance/duration).
func get_velocity() -> Vector3:
	var t := clampf(1.0 - _time_left / duration, 0.0, 1.0)
	var speed := distance / duration * lerpf(1.3, 0.7, t)
	return direction * speed


func get_stamina_cost() -> float:
	if _player == null or _player.stats == null:
		return stamina_cost
	return stamina_cost * _player.stats.get_value(Stat.DODGE_COST)


## 0 = disponible, 1 = recién usada.
func get_cooldown_ratio() -> float:
	return clampf(_cooldown_left / (duration + cooldown), 0.0, 1.0)
