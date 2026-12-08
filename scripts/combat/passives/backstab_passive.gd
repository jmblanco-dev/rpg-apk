class_name BackstabPassive
extends WeaponPassive
## Puñalada (dagas): más probabilidad de crítico golpeando por la espalda.

@export var crit_bonus_behind: float = 0.5
## Apertura de la "espalda" del enemigo, en grados.
@export_range(30.0, 300.0) var rear_arc_degrees: float = 140.0


func crit_bonus(_combat: PlayerCombat, enemy: Enemy, from_position: Vector3) -> float:
	return crit_bonus_behind if is_behind(enemy, from_position, rear_arc_degrees) else 0.0


## ¿`from_position` está a la espalda de `enemy` (según hacia dónde mira su modelo)?
static func is_behind(enemy: Enemy, from_position: Vector3, arc_degrees: float) -> bool:
	var yaw := enemy.model.rotation.y
	var back := -Vector3(sin(yaw), 0.0, cos(yaw))
	var to_attacker := from_position - enemy.global_position
	to_attacker.y = 0.0
	if to_attacker.length_squared() < 0.0001:
		return false
	return back.angle_to(to_attacker) <= deg_to_rad(arc_degrees) * 0.5
