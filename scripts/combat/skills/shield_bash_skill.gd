class_name ShieldBashSkill
extends WeaponSkill
## Embestida (espada y escudo): carga corta con el escudo por delante. Golpea
## una vez a cada enemigo que encuentra y lo aturde. Interrumpe los saltos
## en preparación de los slimes.

@export var distance: float = 4.5
@export var duration: float = 0.28
@export var hit_radius: float = 1.1
@export var stun_time: float = 1.0


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.direction = action.aim_direction()
	action.velocity = action.direction * distance / duration
	player.face_now(action.direction)
	player.health.grant_iframes(duration)
	CombatFX.burst(player.global_position + Vector3(0, 0.15, 0), Color(0.9, 0.8, 0.6), 10, 3.0, 0.16, 0.4, -4.0, 70.0)
	return action


class Action extends SkillAction:
	var direction: Vector3
	var _hit: Array[Enemy] = []

	func tick(delta: float) -> void:
		elapsed += delta
		var bash := skill as ShieldBashSkill
		player.facing = direction
		for enemy in player.combat.enemies_in_radius(player.global_position + direction * 0.5, bash.hit_radius):
			if enemy in _hit:
				continue
			_hit.append(enemy)
			player.combat.deal_damage(enemy, bash.damage_multiplier, bash.knockback, player.global_position)
			enemy.stun(bash.stun_time)
			CombatFX.hitstop(0.06)
			CombatFX.shake(0.35)
		if elapsed >= bash.duration:
			finished = true
