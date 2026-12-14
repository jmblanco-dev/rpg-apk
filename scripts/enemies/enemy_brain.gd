class_name EnemyBrain
extends Node
## Base de la inteligencia artificial de un enemigo.
## Enemy llama a physics_tick() cada frame de física y usa la velocidad
## devuelta. Para un comportamiento nuevo, hereda de esta clase.

var enemy: Enemy


func setup(owner_enemy: Enemy) -> void:
	enemy = owner_enemy


## Devuelve la velocidad horizontal deseada.
func physics_tick(_delta: float) -> Vector3:
	return Vector3.ZERO


## El enemigo ha recibido daño (para aturdimientos, cambiar de estado…).
func on_hit() -> void:
	pass


## Aturdimiento: devuelve true si se aplicó (p. ej. no en mitad de un salto).
func stun(_duration: float) -> bool:
	return false


func on_death() -> void:
	pass


## Ventana de castigo: recuperándose de un ataque o aturdido. Los golpes que recibe
## así cuentan "con ventaja" (número amarillo y algo más de daño, PlayerCombat).
func is_exposed() -> bool:
	return false


## Si es false, Enemy no aplica retroceso (p. ej. durante un salto).
func accepts_knockback() -> bool:
	return true


func find_player() -> Player:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.health.is_dead:
		return null
	return player
