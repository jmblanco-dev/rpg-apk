class_name BurstSkill
extends WeaponSkill
## Habilidad de datos: un estallido alrededor del héroe (o un poco por delante).
## Sirve para tajos giratorios, gritos, novas y muros: daña, puede aturdir, curar y
## dejar un efecto temporal en el héroe (`buff_modifiers` durante `buff_duration`).

@export var cast_time: float = 0.25
@export var recover: float = 0.2
@export var radius: float = 3.0
## Distancia por delante del héroe a la que se centra (0: alrededor).
@export var forward_offset: float = 0.0
## Se centra en el objetivo si está a `target_range` m o menos (lluvia de flechas).
@export var at_target: bool = false
@export var target_range: float = 12.0
@export var stun_time: float = 0.0
## Daño elemental (Intelecto, efectos) en lugar del del arma.
@export var elemental: bool = false
## Fracción de la vida máxima que cura.
@export var heal_fraction: float = 0.0
@export var buff_modifiers: Array[StatModifier] = []
@export var buff_duration: float = 0.0
## Dibuja un tajo circular (tajo giratorio) además de la onda.
@export var slash_ring: bool = false
@export var fx_color: Color = Color(1.0, 0.8, 0.4)


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.direction = action.aim_direction()
	player.face_now(action.direction)
	return action


class Action extends SkillAction:
	var direction: Vector3
	var _done := false

	func tick(delta: float) -> void:
		elapsed += delta
		var burst := skill as BurstSkill
		player.facing = direction
		if not _done and elapsed >= burst.cast_time:
			_done = true
			_release(burst)
		if elapsed >= burst.cast_time + burst.recover:
			finished = true

	func _release(burst: BurstSkill) -> void:
		var center := player.global_position + direction * burst.forward_offset
		var combat_target := player.combat.target
		if burst.at_target and player.combat.has_valid_target() and TargetFinder.flat_distance(player.global_position, combat_target.global_position) <= burst.target_range:
			center = combat_target.global_position
			center.y = 0.0
		var combat := player.combat
		var kind := CharacterStats.DamageKind.ELEMENTAL if burst.elemental else -1
		var hits := 0
		if burst.damage_multiplier > 0.0:
			for enemy in combat.enemies_in_radius(center, burst.radius):
				combat.deal_damage(enemy, burst.damage_multiplier, burst.knockback, center, kind, true)
				if burst.stun_time > 0.0:
					enemy.stun(burst.stun_time * player.stats.get_value(Stat.IMPACT))
				hits += 1
		if burst.heal_fraction > 0.0:
			player.health.heal(roundi(player.health.max_health * burst.heal_fraction))
		if burst.buff_duration > 0.0:
			player.add_buff(burst.id if burst.id != &"" else &"burst", burst.buff_modifiers, burst.buff_duration)
		CombatFX.shockwave(center, Color(burst.fx_color, 0.9), burst.radius, 0.35)
		CombatFX.burst(center + Vector3(0, 0.8, 0), burst.fx_color * 1.4, 18, 4.5, 0.14, 0.45, 0.0, 180.0)
		if burst.slash_ring:
			CombatFX.slash(player.global_position, direction, burst.radius, 359.0, burst.fx_color)
		if hits > 0:
			CombatFX.hitstop(0.05)
			CombatFX.shake(0.35)
