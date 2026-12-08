class_name EtherOrbSkill
extends WeaponSkill
## Esfera de Éter (bastón): gasta energía y lanza un orbe lento que atraviesa
## a los enemigos dañando periódicamente a todo lo que toca.

@export var cast_time: float = 0.25
@export var orb: ProjectileData


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.direction = action.aim_direction()
	return action


class Action extends SkillAction:
	var direction: Vector3
	var _cast := false

	func tick(delta: float) -> void:
		elapsed += delta
		var ether := skill as EtherOrbSkill
		player.facing = direction
		if not _cast and elapsed >= ether.cast_time * 0.6:
			_cast = true
			var origin := player.global_position + direction * 0.6
			MagicProjectile.launch(player.combat, ether.orb, origin, direction, ether.damage_multiplier, ether.knockback, CharacterStats.DamageKind.ELEMENTAL)
			CombatFX.burst(origin + Vector3(0, 1.0, 0), ether.color * 1.4, 14, 4.0, 0.14, 0.4, 0.0, 180.0)
		if elapsed >= ether.cast_time:
			finished = true
