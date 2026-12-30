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
## Flechas que caen del cielo sobre la zona durante el lanzamiento (lluvia de flechas),
## con un aviso en el suelo. 0: ninguna.
@export var falling_arrows: int = 0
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
## Efecto propio (v0.95.0): &"roar" (grito: ondas seguidas y polvo), &"frost" (nova:
## escarcha y cristales de hielo), &"shield" (muro: cúpula delante). Vacío: la onda común.
## Antes todas eran una onda fina y chispas sobrebrillantes que se perdían en la hierba.
@export var fx_style: StringName = &""
## v1.0: deja una zona en el suelo que daña a intervalos (LingeringField), del tamaño del
## estallido. 0: no deja nada.
@export var field_duration: float = 0.0
@export var field_interval: float = 0.5
@export var field_multiplier: float = 0.3


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.direction = action.aim_direction()
	player.face_now(action.direction)
	action.center = action.pick_center()
	if falling_arrows > 0:
		action.rain(action.center)
	return action


class Action extends SkillAction:
	var direction: Vector3
	var center: Vector3
	var _done := false
	var _marker: MeshInstance3D

	## Centro fijado al empezar: el objetivo (si `at_target` y está a tiro) o delante.
	func pick_center() -> Vector3:
		var burst := skill as BurstSkill
		var at := player.global_position + direction * burst.forward_offset
		var target := player.combat.target
		if burst.at_target and player.combat.has_valid_target() and TargetFinder.flat_distance(player.global_position, target.global_position) <= burst.target_range:
			at = target.global_position
		at.y = Ground.height_at(at)
		return at

	## Aviso en el suelo y flechas que caen escalonadas para llegar justo al impacto.
	func rain(at: Vector3) -> void:
		var burst := skill as BurstSkill
		var scene := player.get_tree().current_scene
		_marker = CombatFX.create_ground_marker(burst.radius, Color(burst.fx_color, 0.8))
		scene.add_child(_marker)
		_marker.global_position = at + Vector3(0, 0.05, 0)
		for i in burst.falling_arrows:
			var arrow := Node3D.new()
			scene.add_child(arrow)
			var spot := at + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * sqrt(randf()) * burst.radius * 0.9
			var drop := Vector3(0.6, 7.0, 0.4)
			arrow.global_position = spot + drop
			arrow.look_at(spot, Vector3.FORWARD)
			MagicProjectile.add_arrow(arrow, 1.5)
			arrow.visible = false
			var land := burst.cast_time - 0.04 + randf_range(-0.12, 0.08)
			var fall := 0.22
			var tween := arrow.create_tween()
			tween.tween_interval(maxf(0.0, land - fall))
			var streak := burst.fx_color.lerp(Color(1, 1, 1), 0.35)
			tween.tween_callback(func() -> void:
				arrow.visible = true
				# v0.67.0: cada flecha deja un trazo de luz al caer.
				var trail := RibbonTrail.follow(arrow, streak, 0.22, 0.12, 0.5)
				arrow.tree_exiting.connect(func() -> void:
					if is_instance_valid(trail):
						trail.release()))
			tween.tween_property(arrow, "global_position", spot + Vector3(0, 0.25, 0), fall).set_ease(Tween.EASE_IN)
			# Al clavarse: destello, polvo y la flecha vibra un instante.
			tween.tween_callback(func() -> void:
				CombatFX.impact_flash(spot + Vector3(0, 0.3, 0), 0.45)
				CombatFX.burst(spot + Vector3(0, 0.1, 0), Color(0.9, 0.8, 0.6), 4, 1.6, 0.07, 0.3, -4.0, 60.0))
			tween.tween_property(arrow, "rotation:z", arrow.rotation.z + 0.18, 0.04)
			tween.tween_property(arrow, "rotation:z", arrow.rotation.z - 0.1, 0.05)
			tween.tween_property(arrow, "rotation:z", arrow.rotation.z, 0.06)
			tween.tween_interval(0.35)
			tween.tween_property(arrow, "scale", Vector3.ONE * 0.01, 0.2)
			tween.tween_callback(arrow.queue_free)

	func cancel() -> void:
		super.cancel()
		_clear_marker()

	func _clear_marker() -> void:
		if _marker and is_instance_valid(_marker):
			_marker.queue_free()
		_marker = null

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
		_clear_marker()
		var combat := player.combat
		var kind := CharacterStats.DamageKind.ELEMENTAL if burst.elemental else -1
		var hits := 0
		if burst.damage_multiplier > 0.0:
			for enemy in combat.enemies_in_radius(center, burst.radius):
				var landed := combat.deal_damage(enemy, burst.damage_multiplier, burst.knockback, center, kind, true) > 0
				if landed and burst.stun_time > 0.0:
					enemy.stun(burst.stun_time * player.stats.get_value(Stat.IMPACT))
				if landed:
					combat.afflict(enemy, burst.status, burst.status_stacks, burst.freeze_time)
				hits += 1
		if burst.field_duration > 0.0:
			LingeringField.spawn(combat, center, burst.radius * 0.8, burst.field_duration, burst.field_interval, burst.field_multiplier, burst.fx_color)
		if burst.heal_fraction > 0.0:
			player.health.heal(roundi(player.health.max_health * burst.heal_fraction))
		if burst.buff_duration > 0.0:
			player.add_buff(burst.id if burst.id != &"" else &"burst", burst.buff_modifiers, burst.buff_duration)
		match burst.fx_style:
			&"roar":
				BurstFX.roar(player, center, burst.radius, burst.fx_color)
			&"frost":
				BurstFX.frost(center, burst.radius, burst.fx_color)
			&"fire":
				BurstFX.fire(center, burst.radius, burst.fx_color)
			&"shield":
				BurstFX.shield(center, direction, burst.radius, burst.fx_color)
			_:
				CombatFX.shockwave(center, Color(burst.fx_color, 0.9), burst.radius, 0.35)
				CombatFX.burst(center + Vector3(0, 0.8, 0), burst.fx_color * 1.4, 18, 4.5, 0.14, 0.45, 0.0, 180.0)
		if burst.slash_ring:
			CombatFX.slash(player.global_position, direction, burst.radius, 359.0, burst.fx_color)
		if hits > 0:
			CombatFX.hitstop(0.05)
			CombatFX.shake(0.35)
