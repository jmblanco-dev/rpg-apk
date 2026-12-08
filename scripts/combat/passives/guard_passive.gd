class_name GuardPassive
extends WeaponPassive
## Guardia (espada y escudo): reduce el daño frontal mientras no atacas.

@export_range(0.0, 0.9) var reduction: float = 0.25
## Apertura del frente cubierto por el escudo, en grados.
@export_range(30.0, 360.0) var front_arc_degrees: float = 120.0


func incoming_multiplier(player: Player, source_position: Vector3) -> float:
	if player.combat.is_attacking or player.skills.is_active():
		return 1.0
	if not is_frontal(player.global_position, player.facing, source_position, front_arc_degrees):
		return 1.0
	return 1.0 - reduction


## ¿`source` está delante de quien está en `position` mirando hacia `facing`?
static func is_frontal(position: Vector3, facing: Vector3, source: Vector3, arc_degrees: float) -> bool:
	var to_source := source - position
	to_source.y = 0.0
	if to_source.length_squared() < 0.0001:
		return true
	var flat_facing := Vector3(facing.x, 0.0, facing.z)
	if flat_facing.length_squared() < 0.0001:
		return false
	return flat_facing.angle_to(to_source) <= deg_to_rad(arc_degrees) * 0.5
