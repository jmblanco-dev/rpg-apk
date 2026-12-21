class_name ShotSkill
extends WeaponSkill
## Habilidad de datos: dispara uno o varios proyectiles en abanico (cuchillos,
## flechas perforantes, flecha helada, flecha estelar). El daño es el del arma
## (físico) salvo `elemental`.

@export var cast_time: float = 0.3
@export var recover: float = 0.15
@export var projectile: ProjectileData
@export var count: int = 1
@export var spread_degrees: float = 0.0
@export var elemental: bool = false


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.direction = action.aim_direction()
	player.face_now(action.direction)
	return action


class Action extends SkillAction:
	var direction: Vector3
	var _fired := false
	var _aim_line: MeshInstance3D
	var _gather := 0.0

	func tick(delta: float) -> void:
		elapsed += delta
		var shot := skill as ShotSkill
		player.facing = direction
		if not _fired:
			_charge(shot, delta)
		if not _fired and elapsed >= shot.cast_time:
			_fired = true
			_release(shot)
			var kind := CharacterStats.DamageKind.ELEMENTAL if shot.elemental else CharacterStats.DamageKind.PHYSICAL
			var origin := player.global_position + direction * 0.6
			for i in shot.count:
				var t := 0.5 if shot.count == 1 else float(i) / float(shot.count - 1)
				var aim := direction.rotated(Vector3.UP, deg_to_rad(lerpf(-shot.spread_degrees * 0.5, shot.spread_degrees * 0.5, t)))
				var fired := MagicProjectile.launch(player.combat, shot.projectile, origin, aim, shot.damage_multiplier, shot.knockback, kind)
				if fired:
					fired.from_skill = true
			CombatFX.burst(origin + Vector3(0, 1.0, 0), shot.color * 1.4, 10, 3.5, 0.12, 0.35, 0.0, 180.0)
			# v0.89.0: estela a lo largo del disparo (una por proyectil del abanico) y anillo.
			for i in shot.count:
				var t := 0.5 if shot.count == 1 else float(i) / float(shot.count - 1)
				var aim := direction.rotated(Vector3.UP, deg_to_rad(lerpf(-shot.spread_degrees * 0.5, shot.spread_degrees * 0.5, t)))
				CombatFX.tracer(origin, aim, shot.projectile.max_distance if shot.projectile else 8.0, shot.color, 0.55 if shot.count == 1 else 0.3)
			CombatFX.shockwave(origin, Color(shot.color, 0.8), 1.3, 0.25)
			CombatFX.camera_punch(0.03, 0.1)
		if elapsed >= shot.cast_time + shot.recover:
			finished = true

	func cancel() -> void:
		_release(skill as ShotSkill)
		finished = true

	## Carga (v0.89.0): la trayectoria se marca en el suelo y se llena, y la energía se
	## junta en la mano. Sin daño: sólo dice por dónde saldrá el disparo.
	func _charge(shot: ShotSkill, delta: float) -> void:
		var k := clampf(elapsed / maxf(0.05, shot.cast_time), 0.0, 1.0)
		if _aim_line == null:
			var length := shot.projectile.max_distance if shot.projectile else 8.0
			_aim_line = CombatFX.aim_strip(player.global_position + direction * 0.6, direction, length, 0.12, Color(shot.color, 0.0))
		if _aim_line:
			# Se ensancha y se aviva mientras carga.
			(_aim_line.material_override as StandardMaterial3D).albedo_color = Color(shot.color, 0.2 + 0.45 * k)
			var basis := _aim_line.global_basis
			_aim_line.global_basis = basis.orthonormalized() * Basis.from_scale(Vector3(0.12 + 0.2 * k, 1, basis.z.length()))
		_gather -= delta
		if _gather <= 0.0:
			_gather = 0.06
			var hand := player.global_position + direction * 0.5 + Vector3(0, 1.0, 0)
			# Chispas en la mano, más vivas cuanto más cargado.
			CombatFX.burst(hand, shot.color * 1.3, 3, 1.2 + 2.0 * k, 0.08, 0.2, 0.0, 180.0)

	func _release(_shot: ShotSkill) -> void:
		if _aim_line and is_instance_valid(_aim_line):
			_aim_line.queue_free()
		_aim_line = null
