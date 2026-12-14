class_name DistancePassive
extends WeaponPassive
## Lejanía (arco): cuanto más lejos está el enemigo, más daño. A `near` metros o
## menos, daño normal; a `far` o más, +`max_bonus`; en medio, proporcional.
## Premia mantener la distancia, que es el estilo del arco.

@export var near: float = 3.0
@export var far: float = 9.0
@export var max_bonus: float = 0.35


func damage_against(combat: PlayerCombat, enemy: Enemy) -> float:
	var player := combat.get_player()
	if player == null or enemy == null:
		return 1.0
	var distance := TargetFinder.flat_distance(player.global_position, enemy.global_position)
	return 1.0 + max_bonus * clampf(inverse_lerp(near, far, distance), 0.0, 1.0)
