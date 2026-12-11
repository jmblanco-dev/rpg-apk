class_name ShadowDanceSkill
extends WeaponSkill
## Danza de sombras (dagas): varias acometidas encadenadas que atraviesan a
## los enemigos (invulnerable durante toda la danza). Cada acometida busca al
## enemigo más cercano y lo cruza, quedando a su espalda. El recorrido queda
## dibujado como una línea quebrada morada y cada enemigo atravesado recibe un
## destello en cruz (ShadowDanceFX).

@export var dashes: int = 3
@export var dash_distance: float = 4.2
@export var dash_time: float = 0.13
@export var pause_time: float = 0.07
@export var hit_radius: float = 1.0
@export var seek_range: float = 7.0

## Color del recorrido y de los cortes.
@export var fx_color: Color = Color(0.7, 0.42, 1.0)

const ENEMY_LAYER := 3


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	player.set_collision_mask_value(ENEMY_LAYER, false)
	player.health.grant_iframes(dashes * (dash_time + pause_time) + 0.1)
	action.fx = ShadowDanceFX.spawn(fx_color)
	action.begin_dash()
	return action


class Action extends SkillAction:
	var direction: Vector3
	var _dash_index := 0
	var _dash_elapsed := 0.0
	var _hit: Array[Enemy] = []
	var _ghost := 0.0
	var fx: ShadowDanceFX

	func begin_dash() -> void:
		var dance := skill as ShadowDanceSkill
		_dash_elapsed = 0.0
		_hit.clear()
		direction = _pick_direction(dance)
		velocity = direction * dance.dash_distance / dance.dash_time
		player.facing = direction
		if fx and is_instance_valid(fx):
			fx.add_point(player.global_position)

	func tick(delta: float) -> void:
		elapsed += delta
		_dash_elapsed += delta
		var dance := skill as ShadowDanceSkill
		var dashing := _dash_elapsed < dance.dash_time
		velocity = direction * dance.dash_distance / dance.dash_time if dashing else Vector3.ZERO
		if dashing:
			for enemy in player.combat.enemies_in_radius(player.global_position, dance.hit_radius):
				if enemy in _hit:
					continue
				_hit.append(enemy)
				player.combat.deal_damage(enemy, dance.damage_multiplier, dance.knockback, player.global_position, -1, true)
				ShadowDanceFX.cut(enemy.global_position + Vector3(0, 0.9, 0), dance.fx_color)
			if fx and is_instance_valid(fx):
				fx.add_point(player.global_position)
			_ghost -= delta
			if _ghost <= 0.0:
				_ghost = 0.06
				CombatFX.afterimage(player.model, Color(0.65, 0.4, 1.0, 0.6))
		if _dash_elapsed >= dance.dash_time + dance.pause_time:
			_dash_index += 1
			if _dash_index >= dance.dashes:
				_end()
			else:
				begin_dash()

	func cancel() -> void:
		_end()

	func _end() -> void:
		finished = true
		if fx and is_instance_valid(fx):
			fx.add_point(player.global_position)
			fx.finish()
		velocity = Vector3.ZERO
		player.set_collision_mask_value(ShadowDanceSkill.ENEMY_LAYER, true)

	## Hacia el enemigo vivo más cercano no tocado aún (para atravesarlo); si no hay, al frente.
	func _pick_direction(dance: ShadowDanceSkill) -> Vector3:
		var origin := player.global_position
		var best: Enemy = null
		var best_distance := dance.seek_range
		for enemy in player.combat.enemies_in_radius(origin, dance.seek_range):
			var distance := TargetFinder.flat_distance(origin, enemy.global_position)
			if distance > 0.4 and distance < best_distance:
				best = enemy
				best_distance = distance
		if best:
			var to_enemy := best.global_position - origin
			to_enemy.y = 0.0
			return to_enemy.normalized()
		return aim_direction()
