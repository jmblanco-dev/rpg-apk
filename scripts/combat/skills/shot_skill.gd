class_name ShotSkill
extends WeaponSkill
## Habilidad de datos: dispara uno o varios proyectiles en abanico (cuchillos,
## flechas perforantes, flecha helada, flecha estelar). El daño es el del arma
## (físico) salvo `elemental`.

@export var cast_time: float = 0.3
@export var recover: float = 0.15
@export var projectile: ProjectileData
@export var count: int = 1
@export var spread_degrees: float = 0.0
@export var elemental: bool = false


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.direction = action.aim_direction()
	player.face_now(action.direction)
	return action


class Action extends SkillAction:
	var direction: Vector3
	var _fired := false

	func tick(delta: float) -> void:
		elapsed += delta
		var shot := skill as ShotSkill
		player.facing = direction
		if not _fired and elapsed >= shot.cast_time:
			_fired = true
			var kind := CharacterStats.DamageKind.ELEMENTAL if shot.elemental else CharacterStats.DamageKind.PHYSICAL
			var origin := player.global_position + direction * 0.6
			for i in shot.count:
				var t := 0.5 if shot.count == 1 else float(i) / float(shot.count - 1)
				var aim := direction.rotated(Vector3.UP, deg_to_rad(lerpf(-shot.spread_degrees * 0.5, shot.spread_degrees * 0.5, t)))
				var fired := MagicProjectile.launch(player.combat, shot.projectile, origin, aim, shot.damage_multiplier, shot.knockback, kind)
				if fired:
					fired.from_skill = true
			CombatFX.burst(origin + Vector3(0, 1.0, 0), shot.color * 1.4, 10, 3.5, 0.12, 0.35, 0.0, 180.0)
		if elapsed >= shot.cast_time + shot.recover:
			finished = true
