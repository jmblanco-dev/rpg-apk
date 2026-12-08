class_name SteelStormSkill
extends WeaponSkill
## Tormenta de acero (mandoble, principal): gira sin parar unos segundos
## dañando a todo lo que está alrededor. Puedes moverte despacio mientras giras.

@export var duration: float = 2.4
@export var tick_interval: float = 0.25
@export var radius: float = 3.0
## Velocidad del joystick mientras gira.
@export_range(0.0, 1.0) var move_multiplier: float = 0.55


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.locks_movement = false
	action.move_multiplier = move_multiplier
	return action


class Action extends SkillAction:
	var _tick_left := 0.0

	func tick(delta: float) -> void:
		elapsed += delta
		var storm := skill as SteelStormSkill
		_tick_left -= delta
		if _tick_left <= 0.0:
			_tick_left = storm.tick_interval
			var origin := player.global_position
			var hits := 0
			for enemy in player.combat.enemies_in_radius(origin, storm.radius):
				player.combat.deal_damage(enemy, storm.damage_multiplier, storm.knockback, origin)
				hits += 1
			CombatFX.slash(origin, player.facing.rotated(Vector3.UP, elapsed * 9.0), storm.radius, 220.0, Color(1.0, 0.75, 0.45))
			if hits > 0:
				CombatFX.shake(0.18)
		if elapsed >= storm.duration:
			finished = true
