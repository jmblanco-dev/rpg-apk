class_name SteelStormSkill
extends WeaponSkill
## Tormenta de acero (mandoble, principal): gira sin parar unos segundos
## dañando a todo lo que está alrededor. Puedes moverte despacio mientras giras.
## Se ve como un remolino de acero continuo (WhirlwindFX) con la estela de la hoja
## alargada; cada enemigo alcanzado suelta chispas.

@export var duration: float = 2.4
@export var tick_interval: float = 0.25
@export var radius: float = 3.0
## Velocidad del joystick mientras gira.
@export_range(0.0, 1.0) var move_multiplier: float = 0.55
## Color del remolino. Propio de la habilidad, no del arma: con armas de tajo
## pálido o verdoso se perdía. Las armas elementales podrán darle el suyo.
@export var fx_color: Color = Color(1.0, 0.45, 0.1)


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.locks_movement = false
	action.move_multiplier = move_multiplier
	return action


class Action extends SkillAction:
	var _tick_left := 0.0
	var _fx: WhirlwindFX

	func _init() -> void:
		trail_boost = 2.6

	func tick(delta: float) -> void:
		var storm := skill as SteelStormSkill
		if elapsed == 0.0:
			_fx = WhirlwindFX.spawn(player, storm.radius, storm.fx_color)
		elapsed += delta
		_tick_left -= delta
		if _tick_left <= 0.0:
			_tick_left = storm.tick_interval
			var origin := player.global_position
			var hits := 0
			for enemy in player.combat.enemies_in_radius(origin, storm.radius):
				player.combat.deal_damage(enemy, storm.damage_multiplier, storm.knockback, origin, -1, true)
				hits += 1
			if hits > 0:
				CombatFX.shake(0.18)
		if elapsed >= storm.duration:
			finished = true
			_end_fx()

	func cancel() -> void:
		super.cancel()
		_end_fx()

	func _end_fx() -> void:
		if _fx and is_instance_valid(_fx):
			_fx.stop()
		_fx = null
