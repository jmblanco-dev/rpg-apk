class_name HealthComponent
extends Node
## Vida reutilizable para jugador y enemigos.
## La invulnerabilidad puede venir de una bandera (p. ej. un estado) o de
## "i-frames" temporales (esquiva, tras recibir un golpe).

signal damaged(amount: int, source_position: Vector3)
signal healed(amount: int)
signal health_changed(current: int, maximum: int)
signal died

@export var max_health: int = 100

var current: int = 0
var is_dead: bool = false
## Invulnerabilidad mantenida por otro sistema mientras esté activa.
var invulnerable: bool = false
## La vida no baja de aquí (p. ej. 1 en los muñecos de entrenamiento: nunca caen).
var min_health: int = 0

## Segundos de invulnerabilidad que quedan (v0.80.0: tiempo de juego, no reloj real: con
## la cámara lenta del remate o el juego en pausa no se gastan).
var _iframes_left: float = 0.0


func _physics_process(delta: float) -> void:
	if _iframes_left > 0.0:
		_iframes_left = maxf(0.0, _iframes_left - delta)


func _ready() -> void:
	current = max_health


func setup(maximum: int) -> void:
	max_health = maxi(1, maximum)
	current = max_health
	is_dead = false
	health_changed.emit(current, max_health)


## Cambia el máximo. Si heal_to_full es falso conserva el porcentaje actual.
func set_max_health(maximum: int, heal_to_full: bool) -> void:
	var ratio := get_ratio()
	max_health = maxi(1, maximum)
	current = max_health if heal_to_full else maxi(1, roundi(max_health * ratio))
	health_changed.emit(current, max_health)


func can_be_damaged() -> bool:
	return not is_dead and not invulnerable and _iframes_left <= 0.0


## Devuelve true si el daño se aplicó.
func take_damage(amount: int, source_position: Vector3 = Vector3.ZERO) -> bool:
	if not can_be_damaged():
		return false
	var applied := maxi(1, amount)
	current = maxi(min_health, current - applied)
	damaged.emit(applied, source_position)
	health_changed.emit(current, max_health)
	if current == 0:
		is_dead = true
		died.emit()
	return true


func heal(amount: int) -> void:
	if is_dead or amount <= 0:
		return
	var before := current
	current = mini(max_health, current + amount)
	if current != before:
		healed.emit(current - before)
		health_changed.emit(current, max_health)


func grant_iframes(seconds: float) -> void:
	_iframes_left = maxf(_iframes_left, seconds)


func get_ratio() -> float:
	return float(current) / float(max_health) if max_health > 0 else 0.0
