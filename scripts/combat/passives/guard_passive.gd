class_name GuardPassive
extends WeaponPassive
## Guardia (espada y escudo): probabilidad de bloquear por completo un golpe que llega
## por delante. Es el único bloqueo del juego: no hay bloqueo activo (prompt de combate).
## Decisiones: funciona siempre, también atacando (es pasiva); sólo de frente
## (`front_arc_degrees`); un golpe bloqueado no hace daño ni empuja.
##
## v1.0: además, la defensa del portador suma daño (`damage_per_defense`). Las otras
## cuatro pasivas suman daño y los conjuntos de las demás clases dan ataque; los del
## caballero sólo dan aguante, y tardaba entre un 35 y un 50 % más que nadie contra los
## jefes sin perder menos vida (docs/AUDIT_V1.md §46). Así su equipo también le da
## pegada, y crece con él como el ataque de los conjuntos ajenos.

@export_range(0.0, 0.9) var block_chance: float = 0.25
## Apertura del frente cubierto por el escudo, en grados.
@export_range(30.0, 360.0) var front_arc_degrees: float = 150.0
## Daño que suma cada punto de defensa (0,0025: +1 % por cada 4 puntos).
@export_range(0.0, 0.02, 0.0005) var damage_per_defense: float = 0.0025
## Tope de ese daño (0,5: +50 %), para que no se dispare con el equipo de niveles altos.
@export_range(0.0, 2.0, 0.05) var max_damage_bonus: float = 0.5


## Daño extra (0..`max_damage_bonus`) que da esa defensa.
func damage_bonus(defense: float) -> float:
	return clampf(defense * damage_per_defense, 0.0, max_damage_bonus)


func stat_damage_multiplier(stats: CharacterStats) -> float:
	return 1.0 + damage_bonus(stats.get_value(Stat.DEFENSE))


func damage_multiplier(combat: PlayerCombat) -> float:
	return stat_damage_multiplier(combat.get_player().stats)


func block_chance_against(player: Player, source_position: Vector3) -> float:
	if not is_frontal(player.global_position, player.facing, source_position, front_arc_degrees):
		return 0.0
	return block_chance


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
