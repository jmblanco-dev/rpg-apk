class_name DashSkill
extends WeaponSkill
## Habilidad de datos: desplazamiento rápido (hacia delante o, con `distance`
## negativa, hacia atrás), invulnerable. Puede dañar a lo que cruza, estallar al
## llegar o en el punto de partida, dejar una trampa donde estaba y un efecto
## temporal en el héroe (p. ej. críticos tras el paso sombrío).

@export var distance: float = 4.0
@export var dash_time: float = 0.22
@export var recover: float = 0.15
## Daña una vez a cada enemigo que atraviesa.
@export var hit_along: bool = false
@export var hit_radius: float = 1.1
## Estallido al llegar (0: no).
@export var end_radius: float = 0.0
## Estallido en el punto de partida (0: no).
@export var origin_radius: float = 0.0
@export var elemental: bool = false
@export_group("Trampa")
## Zona que daña en el punto de partida (0: sin trampa).
@export var trap_duration: float = 0.0
@export var trap_radius: float = 2.0
@export var trap_interval: float = 0.5
@export var trap_multiplier: float = 0.4
@export_group("Efecto")
@export var buff_modifiers: Array[StatModifier] = []
@export var buff_duration: float = 0.0
@export var fx_color: Color = Color(0.7, 0.5, 1.0)


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.direction = action.aim_direction()
	action.origin = player.global_position
	var sign := 1.0 if distance >= 0.0 else -1.0
	action.velocity = action.direction * sign * absf(distance) / maxf(0.05, dash_time)
	player.face_now(action.direction)
	player.health.grant_iframes(dash_time + 0.05)
	player.set_collision_mask_value(ShadowDanceSkill.ENEMY_LAYER, false)
	CombatFX.afterimage(player.model, Color(fx_color, 0.55))
	if origin_radius > 0.0:
		action.blast(action.origin, origin_radius)
	if trap_duration > 0.0:
		LingeringField.spawn(player.combat, action.origin, trap_radius, trap_duration, trap_interval, trap_multiplier, fx_color)
	return action


class Action extends SkillAction:
	var direction: Vector3
	var origin: Vector3
	var _hit: Array[Enemy] = []
	var _arrived := false

	func tick(delta: float) -> void:
		elapsed += delta
		var dash := skill as DashSkill
		if elapsed < dash.dash_time:
			if dash.hit_along:
				for enemy in player.combat.enemies_in_radius(player.global_position, dash.hit_radius):
					if enemy in _hit:
						continue
					_hit.append(enemy)
					player.combat.deal_damage(enemy, dash.damage_multiplier, dash.knockback, player.global_position, _kind(dash), true)
			if int(elapsed / 0.06) != int((elapsed - delta) / 0.06):
				CombatFX.afterimage(player.model, Color(dash.fx_color, 0.45))
			return
		if not _arrived:
			_arrived = true
			velocity = Vector3.ZERO
			player.set_collision_mask_value(ShadowDanceSkill.ENEMY_LAYER, true)
			if dash.end_radius > 0.0:
				blast(player.global_position, dash.end_radius)
			if dash.buff_duration > 0.0:
				player.add_buff(dash.id if dash.id != &"" else &"dash", dash.buff_modifiers, dash.buff_duration)
		if elapsed >= dash.dash_time + dash.recover:
			finished = true

	func cancel() -> void:
		super.cancel()
		player.set_collision_mask_value(ShadowDanceSkill.ENEMY_LAYER, true)

	func blast(center: Vector3, radius: float) -> void:
		var dash := skill as DashSkill
		for enemy in player.combat.enemies_in_radius(center, radius):
			player.combat.deal_damage(enemy, dash.damage_multiplier, dash.knockback, center, _kind(dash), true)
		CombatFX.shockwave(center, Color(dash.fx_color, 0.9), radius, 0.3)
		CombatFX.burst(center + Vector3(0, 0.8, 0), dash.fx_color * 1.4, 16, 4.0, 0.13, 0.4, 0.0, 180.0)
		CombatFX.shake(0.3)

	func _kind(dash: DashSkill) -> int:
		return CharacterStats.DamageKind.ELEMENTAL if dash.elemental else -1
