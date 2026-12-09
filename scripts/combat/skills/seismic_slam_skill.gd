class_name SeismicSlamSkill
extends WeaponSkill
## Golpe sísmico (mandoble): se planta, levanta el arma y golpea el suelo.
## Una onda en cono daña y lanza lejos a todo lo que tiene delante.

@export var windup: float = 0.32
@export var recover: float = 0.25
@export var cone_range: float = 6.0
@export_range(20.0, 180.0) var cone_degrees: float = 75.0
@export_group("Réplicas")
## Segundos que el suelo sigue dañando tras el golpe (variante «Tierra quebrada»). 0 = sin réplicas.
@export var aftershock_duration: float = 0.0
@export var aftershock_interval: float = 0.5
@export var aftershock_multiplier: float = 0.35
@export var aftershock_radius: float = 2.4


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.direction = action.aim_direction()
	return action


class Action extends SkillAction:
	var direction: Vector3
	var _slammed := false

	func tick(delta: float) -> void:
		elapsed += delta
		var slam := skill as SeismicSlamSkill
		player.facing = direction
		if not _slammed and elapsed >= slam.windup:
			_slammed = true
			_impact(slam)
		if elapsed >= slam.windup + slam.recover:
			finished = true

	func _impact(slam: SeismicSlamSkill) -> void:
		var origin := player.global_position
		var combat := player.combat
		for enemy in combat.enemies_in_cone(origin, direction, slam.cone_range, slam.cone_degrees):
			combat.deal_damage(enemy, slam.damage_multiplier, slam.knockback, origin)
		# Onda: anillos que avanzan en el cono.
		for i in 4:
			var at := origin + direction * (1.2 + i * 1.4)
			CombatFX.shockwave(at, Color(1.0, 0.8, 0.45, 0.9 - i * 0.15), 1.0 + i * 0.35, 0.3 + i * 0.06)
			CombatFX.burst(at + Vector3(0, 0.1, 0), Color(0.75, 0.6, 0.45), 8, 4.0 + i, 0.16, 0.5, -14.0, 80.0)
		CombatFX.slash(origin, direction, slam.cone_range, slam.cone_degrees, Color(1.0, 0.75, 0.35))
		if slam.aftershock_duration > 0.0:
			LingeringField.spawn(combat, origin + direction * slam.cone_range * 0.5, slam.aftershock_radius,
				slam.aftershock_duration, slam.aftershock_interval, slam.aftershock_multiplier, Color(1.0, 0.62, 0.3))
		CombatFX.hitstop(0.08)
		CombatFX.shake(0.7)
