class_name ExecutionSkill
extends WeaponSkill
## Ejecución (dagas, principal): aparece a la espalda del objetivo y le asesta
## una ráfaga de puñaladas (que la Puñalada convierte en críticos). Hace el
## doble de daño a enemigos malheridos. Invulnerable durante la ráfaga.
## Se ve como humo violeta al desaparecer y al aparecer (con un rastro entre ambos),
## una ráfaga de tajos sueltos sobre el objetivo y una cruz final; si el objetivo
## está malherido, los tajos y la cruz son rojos (ShadowDanceFX).
## v0.89.0: una marca de sombra bajo el objetivo que se cierra con la ráfaga, cortes más
## grandes con motas oscuras y un remate que siempre pesa (onda, pausa y sacudida).

@export var reach: float = 8.0
@export var stabs: int = 5
@export var stab_interval: float = 0.1
@export var behind_distance: float = 1.1
## Por debajo de esta fracción de vida, el daño se multiplica por `low_health_bonus`.
@export_range(0.0, 1.0) var low_health_threshold: float = 0.35
@export var low_health_bonus: float = 2.0
## Color de los tajos; con el objetivo malherido, `execute_color`.
@export var fx_color: Color = Color(0.72, 0.45, 1.0)
@export var execute_color: Color = Color(1.0, 0.22, 0.25)


func can_start(player: Player) -> String:
	return "" if _find_target(player) != null else "Sin objetivo"


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.target = _find_target(player)
	player.set_phasing(&"skill", true)
	player.health.grant_iframes(stabs * stab_interval + 0.3)
	action.blink()
	return action


func _find_target(player: Player) -> Enemy:
	var combat := player.combat
	if combat.has_valid_target() and TargetFinder.flat_distance(player.global_position, combat.target.global_position) <= reach:
		return combat.target
	var best: Enemy = null
	var best_distance := reach
	for enemy in combat.enemies_in_radius(player.global_position, reach):
		var distance := TargetFinder.flat_distance(player.global_position, enemy.global_position)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best


class Action extends SkillAction:
	var target: Enemy
	var _stab_left := 0.0
	var _done := 0
	var _mark: MeshInstance3D

	## Teletransporte a la espalda del objetivo.
	func blink() -> void:
		var execution := skill as ExecutionSkill
		var from := player.global_position
		ShadowDanceFX.smoke(from, execution.fx_color)
		CombatFX.afterimage(player.model, Color(0.65, 0.4, 1.0, 0.7))
		player.global_position = _landing(execution)
		var to_target := target.global_position - player.global_position
		to_target.y = 0.0
		player.facing = to_target.normalized() if to_target.length_squared() > 0.0001 else player.facing
		player.model.rotation.y = atan2(player.facing.x, player.facing.z)
		ShadowDanceFX.streak(from, player.global_position, execution.fx_color)
		ShadowDanceFX.smoke(player.global_position, execution.fx_color)
		_stab_left = 0.08
		_mark_target(execution)

	## Giros que se prueban alrededor del objetivo, desde su espalda (0) hasta su frente (PI).
	const LANDING_TURNS: Array[float] = [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, PI]

	## Dónde aparece: a la espalda del objetivo. Si ahí hay algo sólido o un muro por medio,
	## lo más atrás que quepa (a un lado y, si no, delante); si no cabe en ningún sitio, no
	## se mueve y apuñala desde donde está. v1.0: aparecía dentro del muro o al otro lado
	## cuando el objetivo estaba de espaldas a una pared, y ya no volvía (AUDIT §50).
	func _landing(execution: ExecutionSkill) -> Vector3:
		var yaw := target.model.rotation.y
		var back := -Vector3(sin(yaw), 0.0, cos(yaw))
		var distance := target.get_radius() + execution.behind_distance * 0.6
		for turn: float in LANDING_TURNS:
			var spot := target.global_position + back.rotated(Vector3.UP, turn) * distance
			if WorldQuery.can_stand(player, target.global_position, spot):
				return spot
		return player.global_position

	## Marca de sombra bajo el objetivo: aparece llena y se cierra hasta el remate.
	func _mark_target(execution: ExecutionSkill) -> void:
		_mark = CombatFX.create_ground_marker(1.0, Color(0.3, 0.12, 0.45, 0.85))
		_mark.top_level = true
		player.add_child(_mark)
		var radius := target.get_radius() + 0.9
		_mark.global_position = target.global_position + Vector3(0, 0.05, 0)
		_mark.scale = Vector3(radius, 1, radius)
		_mark.set_instance_shader_parameter(&"fill", 1.0)
		var total := execution.stabs * execution.stab_interval + 0.08
		var tween := _mark.create_tween()
		tween.tween_property(_mark, "scale", Vector3(radius * 0.35, 1, radius * 0.35), total).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

	func tick(delta: float) -> void:
		elapsed += delta
		var execution := skill as ExecutionSkill
		_stab_left -= delta
		if _stab_left <= 0.0 and _done < execution.stabs:
			_stab_left = execution.stab_interval
			_done += 1
			if is_instance_valid(target) and target.is_alive():
				var multiplier := execution.damage_multiplier
				var low := target.health.get_ratio() <= execution.low_health_threshold
				if low:
					multiplier *= execution.low_health_bonus
				var last := _done == execution.stabs
				var at := target.global_position + Vector3(0, 0.9, 0)
				player.combat.deal_damage(target, multiplier, execution.knockback if last else 0.0, player.global_position, -1, true)
				var color := execution.execute_color if low else execution.fx_color
				if last:
					# Remate: cruz grande con onda; si estaba malherido, roja y con más peso.
					ShadowDanceFX.cut(at, color, 2, PI * 0.25, 3.4 if low else 2.8)
					CombatFX.shockwave(target.global_position, Color(color, 0.85), 2.4 if low else 2.0, 0.3)
					CombatFX.burst(at, Color(0.25, 0.1, 0.35), 16, 5.0, 0.13, 0.45, -4.0, 180.0)
					CombatFX.hitstop(0.08 if low else 0.06)
					CombatFX.shake(0.5 if low else 0.3)
					_clear_mark()
				else:
					ShadowDanceFX.cut(at, color, 1, randf_range(-1.3, 1.3), 2.0)
					CombatFX.burst(at, Color(0.3, 0.12, 0.45), 5, 3.0, 0.1, 0.3, -2.0, 180.0)
		if _done >= execution.stabs and _stab_left <= 0.0:
			_end()

	func cancel() -> void:
		_end()

	func _end() -> void:
		finished = true
		_clear_mark()
		player.set_phasing(&"skill", false)

	func _clear_mark() -> void:
		if _mark and is_instance_valid(_mark):
			_mark.queue_free()
		_mark = null
