class_name PlayerDodge
extends Node
## Esquiva direccional: desplazamiento rápido con invulnerabilidad breve,
## coste de resistencia y enfriamiento. Durante la esquiva se atraviesan
## los enemigos (no las paredes).
##
## Con el bastón (v0.64.0) la esquiva es un parpadeo (blink): el mago se teletransporta
## un poco más lejos, casi al instante, gastando maná en lugar de resistencia y con un
## enfriamiento más largo. El mago no tiene barra de resistencia.

signal dodge_started(direction: Vector3)
signal dodge_ended
## Se intentó esquivar sin resistencia suficiente (feedback en el HUD).
signal dodge_failed

## Coste base. El real lo ajustan Agilidad y talentos: get_stamina_cost().
@export var stamina_cost: float = 25.0
@export var distance: float = 3.6
@export var duration: float = 0.44
## v1.0: 0,44 → 0,30. Cubría toda la voltereta y, con 0,3 s de enfriamiento, el héroe era
## invulnerable el 60 % del tiempo rodando sin parar. Ahora el final de la voltereta
## (cuando ya frena) se puede castigar; el talento de esquiva (DODGE_GRACE) lo alarga.
@export var invulnerability_time: float = 0.3
@export var cooldown: float = 0.3

@export_group("Parpadeo (bastón)")
## v1.0: 15 → 10. Con ~2 de maná por segundo, el bastón no podía esquivar y lanzar.
@export var blink_energy_cost: float = 10.0
@export var blink_distance: float = 4.4
@export var blink_duration: float = 0.16
## Segundos de enfriamiento tras el salto (la voltereta tiene 0,3).
@export var blink_cooldown: float = 1.6

var is_active: bool = false
var direction: Vector3 = Vector3(0, 0, 1)
## La esquiva en curso (o la última) fue un parpadeo.
var blinking: bool = false

var _player: Player
var _time_left: float = 0.0
var _cooldown_left: float = 0.0
var _cooldown_total: float = 1.0
var _length: float = 1.0


func setup(player: Player) -> void:
	_player = player


func try_dodge(input_direction: Vector3) -> bool:
	if is_active or _cooldown_left > 0.0:
		return false
	var blink := uses_blink()
	var paid := _player.consume_energy(get_energy_cost()) if blink else _player.consume_stamina(get_stamina_cost())
	if not paid:
		dodge_failed.emit()
		return false
	var dir := input_direction if input_direction.length_squared() > 0.01 else _player.facing
	direction = Vector3(dir.x, 0, dir.z).normalized()
	is_active = true
	blinking = blink
	_length = blink_duration if blink else duration
	_time_left = _length
	_cooldown_total = _length + (blink_cooldown if blink else cooldown)
	_cooldown_left = _cooldown_total
	# Evasión (Agilidad): la invulnerabilidad dura un poco más que el giro.
	var grace := _player.stats.get_value(Stat.DODGE_GRACE) if _player.stats else 0.0
	_player.health.grant_iframes((blink_duration + 0.2 if blink else invulnerability_time) + grace)
	_player.set_phasing(&"dodge", true)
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
		_player.set_phasing(&"dodge", false)
		dodge_ended.emit()


## Rodar: arranque firme que se frena con suavidad (media = distance/duration).
func get_velocity() -> Vector3:
	if blinking:
		# El parpadeo: velocidad fija (el cuerpo no se ve; los muros lo frenan igual).
		return direction * blink_distance / blink_duration
	var t := clampf(1.0 - _time_left / duration, 0.0, 1.0)
	var speed := distance / duration * lerpf(1.3, 0.7, t)
	return direction * speed


func get_stamina_cost() -> float:
	if _player == null or _player.stats == null:
		return stamina_cost
	return stamina_cost * _player.stats.get_value(Stat.DODGE_COST)


## ¿La esquiva del arma puesta es el parpadeo del mago? (bastón)
func uses_blink() -> bool:
	if _player == null or _player.equipment == null:
		return false
	var weapon := _player.equipment.get_weapon_data()
	return weapon != null and weapon.style == WeaponData.Style.STAFF


## Maná que cuesta el parpadeo (los talentos que abaratan la esquiva también cuentan).
func get_energy_cost() -> float:
	if _player == null or _player.stats == null:
		return blink_energy_cost
	return blink_energy_cost * _player.stats.get_value(Stat.DODGE_COST)


## ¿Hay resistencia (o maná, si es el parpadeo) para esquivar ahora?
func can_afford() -> bool:
	if _player == null:
		return false
	if uses_blink():
		return _player.energy >= get_energy_cost()
	return _player.stamina >= get_stamina_cost()


## 0 = disponible, 1 = recién usada.
func get_cooldown_ratio() -> float:
	return clampf(_cooldown_left / _cooldown_total, 0.0, 1.0)
