class_name JudgmentLeapSkill
extends WeaponSkill
## Salto del Juicio (espada y escudo, principal): salta hacia el objetivo y cae
## golpeando el suelo con la espada. Daña y aturde a todos alrededor.
## Invulnerable durante el salto. Una marca dorada en el suelo dice dónde caerá y
## se rellena mientras salta; la hoja deja una estela larga en arco y al caer se
## estampa un sello que dura lo que el aturdimiento (JudgmentSealFX).

@export var max_distance: float = 6.0
@export var jump_time: float = 0.45
@export var recover: float = 0.25
@export var impact_radius: float = 3.2
@export var stun_time: float = 1.5
## Altura máxima del salto (sólo visual: el cuerpo físico no se eleva).
@export var height: float = 2.2
## Color de la marca, el sello y la luz.
@export var fx_color: Color = Color(1.0, 0.8, 0.28)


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
	player.face_now(direction)
	action.show_landing(player.global_position + direction * distance)
	player.health.grant_iframes(jump_time + 0.1)
	player.set_collision_mask_value(ShadowDanceSkill.ENEMY_LAYER, false)
	CombatFX.burst(player.global_position + Vector3(0, 0.15, 0), Color(0.9, 0.8, 0.6), 12, 3.5, 0.16, 0.4, -4.0, 70.0)
	return action


class Action extends SkillAction:
	var direction: Vector3
	var _landed := false
	var _ghost := 0.0
	var _marker: MeshInstance3D

	func _init() -> void:
		trail_boost = 2.2

	## Marca en el suelo donde caerá; se rellena durante el salto.
	func show_landing(at: Vector3) -> void:
		var leap := skill as JudgmentLeapSkill
		var scene := player.get_tree().current_scene if player.is_inside_tree() else null
		if scene == null:
			return
		_marker = CombatFX.create_ground_marker(leap.impact_radius, Color(leap.fx_color, 0.85))
		_marker.name = "LeapMarker"
		scene.add_child(_marker)
		_marker.global_position = Vector3(at.x, 0.04, at.z)
		var marker := _marker
		marker.create_tween().tween_method(func(fill: float) -> void:
			if is_instance_valid(marker):
				marker.set_instance_shader_parameter(&"fill", fill), 0.05, 1.0, leap.jump_time)

	func _clear_marker() -> void:
		if _marker and is_instance_valid(_marker):
			_marker.queue_free()
		_marker = null

	func tick(delta: float) -> void:
		elapsed += delta
		var leap := skill as JudgmentLeapSkill
		player.facing = direction
		if not _landed:
			_ghost -= delta
			if _ghost <= 0.0 and elapsed > leap.jump_time * 0.15:
				_ghost = 0.07
				CombatFX.afterimage(player.model, Color(1.0, 0.85, 0.4, 0.5))
		if not _landed and elapsed >= leap.jump_time:
			_landed = true
			velocity = Vector3.ZERO
			player.set_collision_mask_value(ShadowDanceSkill.ENEMY_LAYER, true)
			_impact(leap)
		if elapsed >= leap.jump_time + leap.recover:
			finished = true

	func cancel() -> void:
		finished = true
		_clear_marker()
		player.set_collision_mask_value(ShadowDanceSkill.ENEMY_LAYER, true)

	func _impact(leap: JudgmentLeapSkill) -> void:
		var origin := player.global_position
		for enemy in player.combat.enemies_in_radius(origin, leap.impact_radius):
			player.combat.deal_damage(enemy, leap.damage_multiplier, leap.knockback, origin, -1, true)
			enemy.stun(leap.stun_time * player.stats.get_value(Stat.IMPACT))
		_clear_marker()
		CombatFX.ground_slam(origin, leap.impact_radius)
		JudgmentSealFX.spawn(origin, leap.impact_radius, leap.stun_time, leap.fx_color)
		CombatFX.hitstop(0.1)
		CombatFX.shake(1.0)
