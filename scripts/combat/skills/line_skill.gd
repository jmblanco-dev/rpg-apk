class_name LineSkill
extends WeaponSkill
## Habilidad de datos: una franja recta por delante del héroe, con aviso. Con
## `ticks` = 1 es un golpe (hendidura del titán); con más, un rayo que daña a
## intervalos mientras el héroe lo sostiene (rayo arcano).

@export var windup: float = 0.6
@export var recover: float = 0.25
@export var length: float = 8.0
@export var width: float = 2.0
@export var ticks: int = 1
@export var tick_interval: float = 0.2
@export var elemental: bool = false
@export var stun_time: float = 0.0
@export var fx_color: Color = Color(1.0, 0.6, 0.25)


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.direction = action.aim_direction()
	player.face_now(action.direction)
	return action


## Enemigos dentro de la franja (más su radio).
static func enemies_in_line(combat: PlayerCombat, origin: Vector3, direction: Vector3, length: float, width: float) -> Array[Enemy]:
	var result: Array[Enemy] = []
	for enemy in combat.enemies_in_radius(origin + direction * length * 0.5, length * 0.5 + width):
		var offset := enemy.global_position - origin
		offset.y = 0.0
		var along := offset.dot(direction)
		var across := absf(offset.dot(Vector3(-direction.z, 0, direction.x)))
		if along >= -0.5 and along <= length + enemy.get_radius() and across <= width * 0.5 + enemy.get_radius():
			result.append(enemy)
	return result


class Action extends SkillAction:
	var direction: Vector3
	var _lane: MeshInstance3D
	var _beam: MeshInstance3D
	var _fired := 0
	var _tick_left := 0.0

	func tick(delta: float) -> void:
		var line := skill as LineSkill
		if _lane == null:
			_lane = _make_lane(line)
		elapsed += delta
		player.facing = direction
		var material := _lane.material_override as StandardMaterial3D
		if elapsed < line.windup:
			material.albedo_color.a = lerpf(0.15, 0.5, elapsed / line.windup)
			return
		_tick_left -= delta
		if _fired < line.ticks and _tick_left <= 0.0:
			_tick_left = line.tick_interval
			_fired += 1
			_strike(line)
		var active := line.windup + line.tick_interval * maxi(0, line.ticks - 1)
		if elapsed >= active + line.recover:
			finished = true
			_end()

	func _strike(line: LineSkill) -> void:
		var origin := player.global_position
		var kind := CharacterStats.DamageKind.ELEMENTAL if line.elemental else -1
		for enemy in LineSkill.enemies_in_line(player.combat, origin, direction, line.length, line.width):
			player.combat.deal_damage(enemy, line.damage_multiplier, line.knockback, origin, kind, true)
			if line.stun_time > 0.0:
				enemy.stun(line.stun_time * player.stats.get_value(Stat.IMPACT))
		if line.ticks == 1:
			(_lane.material_override as StandardMaterial3D).albedo_color = Color(line.fx_color * 1.6, 0.85)
			for i in 5:
				CombatFX.burst(origin + direction * (line.length * (i + 0.5) / 5.0) + Vector3(0, 0.4, 0), line.fx_color * 1.5, 8, 4.0, 0.15, 0.45, -8.0, 80.0)
			CombatFX.hitstop(0.08)
			CombatFX.shake(0.8)
		else:
			if _beam == null:
				_beam = _make_beam(line)
			CombatFX.burst(origin + direction * line.length + Vector3(0, 1.0, 0), line.fx_color * 1.5, 4, 3.0, 0.12, 0.3, 0.0, 180.0)

	func cancel() -> void:
		super.cancel()
		_end()

	func _end() -> void:
		for node: Node in [_lane, _beam]:
			if node and is_instance_valid(node):
				node.queue_free()
		_lane = null
		_beam = null

	func _make_lane(line: LineSkill) -> MeshInstance3D:
		var plane := PlaneMesh.new()
		plane.size = Vector2(line.width, line.length)
		var mesh := MeshInstance3D.new()
		mesh.mesh = plane
		mesh.material_override = ToonMaterials.unshaded(Color(line.fx_color, 0.15), true).duplicate()
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.get_tree().current_scene.add_child(mesh)
		mesh.global_position = player.global_position + direction * line.length * 0.5 + Vector3(0, 0.05, 0)
		mesh.rotation.y = atan2(direction.x, direction.z)
		return mesh

	func _make_beam(line: LineSkill) -> MeshInstance3D:
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.22
		cylinder.bottom_radius = 0.22
		cylinder.height = line.length
		cylinder.radial_segments = 8
		var mesh := MeshInstance3D.new()
		mesh.mesh = cylinder
		mesh.material_override = ToonMaterials.unshaded(Color(line.fx_color * 1.8, 0.85), true)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.get_tree().current_scene.add_child(mesh)
		mesh.global_position = player.global_position + direction * line.length * 0.5 + Vector3(0, 1.0, 0)
		mesh.rotation = Vector3(PI * 0.5, atan2(direction.x, direction.z), 0)
		return mesh
