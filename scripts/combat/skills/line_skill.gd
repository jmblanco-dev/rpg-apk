class_name LineSkill
extends WeaponSkill
## Habilidad de datos: una franja recta por delante del héroe, con aviso. Con
## `ticks` = 1 es un golpe (hendidura del titán); con más, un rayo que daña a
## intervalos mientras el héroe lo sostiene (rayo arcano).
##
## v0.95.0: el aviso es una franja con bordes marcados (antes, un rectángulo plano), el
## golpe abre el suelo con púas de piedra que brotan una tras otra a lo largo de la línea
## (más grandes y con onda final en la hendidura del titán) y el rayo es un haz con núcleo
## blanco y halo de color que late con cada daño.

@export var windup: float = 0.6
@export var recover: float = 0.25
@export var length: float = 8.0
@export var width: float = 2.0
@export var ticks: int = 1
@export var tick_interval: float = 0.2
@export var elemental: bool = false
@export var stun_time: float = 0.0
@export var fx_color: Color = Color(1.0, 0.6, 0.25)
## v1.0: fracción de la vida máxima que cura por cada enemigo alcanzado (hasta
## HEAL_TARGETS enemigos por golpe).
@export var heal_per_hit: float = 0.0

const HEAL_TARGETS := 3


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
	var _edges: Array[MeshInstance3D] = []
	var _beam: MeshInstance3D
	var _core: MeshInstance3D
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
			var k := elapsed / line.windup
			material.albedo_color.a = lerpf(0.1, 0.32, k)
			for edge in _edges:
				(edge.material_override as StandardMaterial3D).albedo_color.a = lerpf(0.35, 0.95, k)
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
		var landed_count := 0
		for enemy in LineSkill.enemies_in_line(player.combat, origin, direction, line.length, line.width):
			var landed := player.combat.deal_damage(enemy, line.damage_multiplier, line.knockback, origin, kind, true) > 0
			if landed and line.stun_time > 0.0:
				enemy.stun(line.stun_time * player.stats.get_value(Stat.IMPACT))
			if landed:
				landed_count += 1
				player.combat.afflict(enemy, line.status, line.status_stacks, line.freeze_time)
		if line.heal_per_hit > 0.0 and landed_count > 0:
			player.health.heal(roundi(player.health.max_health * line.heal_per_hit * mini(landed_count, HEAL_TARGETS)))
		if line.ticks == 1:
			_clear_lane()
			LineFX.rupture(player, origin, direction, line.length, line.width, line.fx_color)
			CombatFX.hitstop(0.08)
			CombatFX.shake(0.8)
		else:
			if _beam == null:
				_make_beam(line)
				LineFX.scorch_line(origin, direction, line.length, line.fx_color)
			# Cada daño, el haz late: se ensancha y vuelve.
			for node: MeshInstance3D in [_beam, _core]:
				var pulse := node.create_tween()
				pulse.tween_property(node, "scale", Vector3(1.5, 1.0, 1.5), 0.04)
				pulse.tween_property(node, "scale", Vector3.ONE, 0.12)
			var tip := origin + direction * line.length + Vector3(0, 1.0, 0)
			CombatFX.burst(tip, line.fx_color.lightened(0.3), 6, 3.0, 0.12, 0.3, 0.0, 180.0)
			CombatFX.impact_flash(tip, 0.5)

	func cancel() -> void:
		super.cancel()
		_end()

	func _end() -> void:
		_clear_lane()
		for node: Node in [_beam, _core]:
			if node and is_instance_valid(node):
				node.queue_free()
		_beam = null
		_core = null

	func _clear_lane() -> void:
		for node: Node in [_lane] + _edges:
			if node and is_instance_valid(node):
				node.queue_free()
		_edges.clear()

	func _make_lane(line: LineSkill) -> MeshInstance3D:
		var plane := PlaneMesh.new()
		plane.size = Vector2(line.width, line.length)
		var mesh := MeshInstance3D.new()
		mesh.mesh = plane
		mesh.material_override = ToonMaterials.unshaded(Color(line.fx_color, 0.1), true).duplicate()
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.get_tree().current_scene.add_child(mesh)
		mesh.global_position = player.global_position + direction * line.length * 0.5 + Vector3(0, 0.05, 0)
		mesh.rotation.y = atan2(direction.x, direction.z)
		# Bordes: dos líneas finas que se avivan durante el aviso.
		var side := Vector3(-direction.z, 0, direction.x)
		for sign_ in [-1.0, 1.0]:
			var start: Vector3 = player.global_position + side * line.width * 0.5 * sign_ + Vector3(0, 0.06, 0)
			var edge := CombatFX.aim_strip(start, direction, line.length, 0.09, Color(line.fx_color.darkened(0.15), 0.35))
			_edges.append(edge)
		return mesh

	## Haz: halo del color de la habilidad y núcleo casi blanco dentro (mezcla normal: con
	## colores sobrebrillantes se lavaba sobre la hierba).
	func _make_beam(line: LineSkill) -> void:
		var deep := Color(line.fx_color.r * 0.75, line.fx_color.g * 0.55, line.fx_color.b * 0.95)
		_beam = _beam_part(line, 0.4, Color(deep, 0.6))
		_core = _beam_part(line, 0.15, Color(line.fx_color.lerp(Color.WHITE, 0.8), 1.0))

	func _beam_part(line: LineSkill, radius: float, color: Color) -> MeshInstance3D:
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = radius
		cylinder.bottom_radius = radius
		cylinder.height = line.length
		cylinder.radial_segments = 10
		cylinder.rings = 1
		var mesh := MeshInstance3D.new()
		mesh.mesh = cylinder
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = color
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.get_tree().current_scene.add_child(mesh)
		mesh.global_position = player.global_position + direction * line.length * 0.5 + Vector3(0, 1.0, 0)
		mesh.rotation = Vector3(PI * 0.5, atan2(direction.x, direction.z), 0)
		return mesh
