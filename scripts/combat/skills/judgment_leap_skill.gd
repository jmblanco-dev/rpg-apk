class_name JudgmentLeapSkill
extends WeaponSkill
## Salto del Juicio (espada y escudo, principal): salta hacia el objetivo y cae
## golpeando el suelo con la espada. Daña y aturde a todos alrededor.
## Invulnerable durante el salto.

@export var max_distance: float = 6.0
@export var jump_time: float = 0.45
@export var recover: float = 0.25
@export var impact_radius: float = 3.2
@export var stun_time: float = 1.5


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	var direction := action.aim_direction()
	var distance := max_distance
	if player.combat.has_valid_target():
		distance = minf(max_distance, TargetFinder.flat_distance(player.global_position, player.combat.target.global_position) - 0.6)
	distance = maxf(0.0, distance)
	action.direction = direction
	action.velocity = direction * distance / jump_time
	player.facing = direction
	player.health.grant_iframes(jump_time + 0.1)
	player.set_collision_mask_value(ShadowDanceSkill.ENEMY_LAYER, false)
	CombatFX.burst(player.global_position + Vector3(0, 0.15, 0), Color(0.9, 0.8, 0.6), 12, 3.5, 0.16, 0.4, -4.0, 70.0)
	return action


class Action extends SkillAction:
	var direction: Vector3
	var _landed := false

	func tick(delta: float) -> void:
		elapsed += delta
		var leap := skill as JudgmentLeapSkill
		player.facing = direction
		if not _landed and elapsed >= leap.jump_time:
			_landed = true
			velocity = Vector3.ZERO
			player.set_collision_mask_value(ShadowDanceSkill.ENEMY_LAYER, true)
			_impact(leap)
		if elapsed >= leap.jump_time + leap.recover:
			finished = true

	func cancel() -> void:
		finished = true
		player.set_collision_mask_value(ShadowDanceSkill.ENEMY_LAYER, true)

	func _impact(leap: JudgmentLeapSkill) -> void:
		var origin := player.global_position
		for enemy in player.combat.enemies_in_radius(origin, leap.impact_radius):
			player.combat.deal_damage(enemy, leap.damage_multiplier, leap.knockback, origin)
			enemy.stun(leap.stun_time)
		CombatFX.shockwave(origin, Color(1.0, 0.9, 0.5, 0.95), leap.impact_radius, 0.4)
		CombatFX.shockwave(origin, Color(1.0, 1.0, 1.0, 0.8), leap.impact_radius * 0.6, 0.25)
		CombatFX.burst(origin + Vector3(0, 0.3, 0), Color(1.5, 1.3, 0.6), 26, 7.0, 0.14, 0.6, -10.0, 70.0)
		CombatFX.hitstop(0.1)
		CombatFX.shake(0.85)
