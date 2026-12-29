class_name BurstFX
extends RefCounted
## Efectos propios de los estallidos de BurstSkill (v0.95.0). Todo con mezcla normal y
## colores que contrastan con la hierba clara (con aditivo y colores pálidos se lavaban,
## como los tajos antes de la v0.88.0).

static var _dome_mesh: SphereMesh
static var _dome_material: ShaderMaterial


static func dome_material() -> ShaderMaterial:
	if _dome_material == null:
		_dome_material = ShaderMaterial.new()
		_dome_material.shader = preload("res://shaders/guard_dome.gdshader")
	return _dome_material


## Grito de guerra: tres ondas seguidas que empujan, polvo levantado y un golpe de cámara.
static func roar(player: Node3D, center: Vector3, radius: float, color: Color) -> void:
	var deep := Color(color.r * 0.85, color.g * 0.6, color.b * 0.5)
	CombatFX.camera_punch(0.05, 0.14)
	CombatFX.shake(0.4)
	for i in 3:
		var delay := i * 0.09
		var size := radius * (0.55 + 0.25 * i)
		player.get_tree().create_timer(delay).timeout.connect(func() -> void:
			CombatFX.shockwave(center, Color(deep, 1.0 - i * 0.15), size, 0.48))
	CombatFX.burst(center + Vector3(0, 0.2, 0), Color(0.6, 0.52, 0.42), 22, radius * 1.4, 0.2, 0.6, -3.0, 85.0)
	CombatFX.burst(center + Vector3(0, 1.4, 0), deep, 12, 3.0, 0.12, 0.35, 0.0, 60.0)


## Nova de escarcha: el suelo se cubre de escarcha y brotan cristales de hielo en corona.
static func frost(center: Vector3, radius: float, color: Color) -> void:
	var frost_disc := CombatFX.create_ground_marker(radius, Color(0.78, 0.92, 1.0, 0.7))
	if not _spawn(frost_disc, center + Vector3(0, 0.04, 0)):
		return
	frost_disc.set_instance_shader_parameter(&"fill", 0.0)
	var disc_tween := frost_disc.create_tween()
	disc_tween.tween_method(func(fill: float) -> void: frost_disc.set_instance_shader_parameter(&"fill", fill), 0.05, 1.0, 0.18)
	disc_tween.tween_interval(0.6)
	disc_tween.tween_method(func(alpha: float) -> void:
		frost_disc.set_instance_shader_parameter(&"tint", Color(0.78, 0.92, 1.0, alpha)), 0.7, 0.0, 0.6)
	disc_tween.tween_callback(frost_disc.queue_free)
	CombatFX.shockwave(center, Color(0.35, 0.6, 0.9, 0.95), radius, 0.3)
	var ice := ToonMaterials.toon(Color(0.72, 0.9, 1.0), 0.5, true, Color(0.5, 0.8, 1.0), 0.5, 0.7)
	var count := 11
	for i in count:
		var angle := TAU * i / count + randf_range(-0.15, 0.15)
		var at := center + Vector3(cos(angle), 0, sin(angle)) * radius * randf_range(0.55, 0.95)
		var shard := MeshInstance3D.new()
		shard.mesh = PropFactory.crystal()
		shard.material_override = ice
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not _spawn(shard, at):
			return
		var height := randf_range(0.5, 0.9)
		var full := Vector3(0.18, height, 0.18)
		shard.rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35))
		shard.scale = Vector3(0.02, 0.02, 0.02)
		var tween := shard.create_tween()
		tween.tween_interval(randf_range(0.0, 0.08))
		tween.tween_property(shard, "scale", full, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.55)
		tween.tween_property(shard, "scale", Vector3(0.02, 0.02, 0.02), 0.25).set_ease(Tween.EASE_IN)
		tween.tween_callback(shard.queue_free)
	CombatFX.burst(center + Vector3(0, 0.6, 0), Color(0.85, 0.95, 1.0), 16, radius, 0.1, 0.7, -1.5, 180.0)


## Nova ígnea (v1.0, senda del Ascua): un disco de brasa que se llena, una onda naranja y
## lenguas de fuego que suben en corro. Sin mallas nuevas: marcador de suelo y partículas.
static func fire(center: Vector3, radius: float, color: Color) -> void:
	var ember := Color(1.0, 0.45, 0.12)
	var disc := CombatFX.create_ground_marker(radius, Color(ember, 0.75))
	if not _spawn(disc, center + Vector3(0, 0.04, 0)):
		return
	disc.set_instance_shader_parameter(&"fill", 0.0)
	var tween := disc.create_tween()
	tween.tween_method(func(fill: float) -> void: disc.set_instance_shader_parameter(&"fill", fill), 0.05, 1.0, 0.16)
	tween.tween_method(func(alpha: float) -> void:
		disc.set_instance_shader_parameter(&"tint", Color(ember, alpha)), 0.75, 0.0, 0.45)
	tween.tween_callback(disc.queue_free)
	CombatFX.shockwave(center, Color(1.0, 0.6, 0.2, 0.95), radius, 0.28)
	var tongues := 9
	for i in tongues:
		var angle := TAU * i / tongues
		var at := center + Vector3(cos(angle), 0, sin(angle)) * radius * 0.7
		CombatFX.burst(at + Vector3(0, 0.2, 0), color * 1.3, 5, 3.2, 0.16, 0.5, 4.0, 22.0)
	CombatFX.burst(center + Vector3(0, 0.5, 0), Color(1.0, 0.85, 0.4) * 1.4, 14, radius * 1.2, 0.12, 0.45, 2.0, 180.0)
	CombatFX.scorch(center, radius * 0.8, 3.0)


## Muro de escudo: el borde de una cúpula delante del héroe que se planta y se apaga.
static func shield(center: Vector3, direction: Vector3, radius: float, color: Color) -> void:
	if _dome_mesh == null:
		_dome_mesh = SphereMesh.new()
		_dome_mesh.radius = 1.0
		_dome_mesh.height = 2.0
		_dome_mesh.radial_segments = 32
		_dome_mesh.rings = 8
		_dome_mesh.is_hemisphere = true
	var dome := MeshInstance3D.new()
	dome.mesh = _dome_mesh
	dome.material_override = dome_material()
	dome.set_instance_shader_parameter(&"tint", Color(color.r * 0.8, color.g * 0.9, 1.0))
	dome.set_instance_shader_parameter(&"strength", 1.0)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _spawn(dome, center):
		return
	var size := Vector3(radius, radius * 0.75, radius)
	dome.scale = size * 0.3
	var tween := dome.create_tween()
	tween.tween_property(dome, "scale", size, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.35)
	tween.tween_method(func(value: float) -> void:
		dome.set_instance_shader_parameter(&"strength", value), 1.0, 0.0, 0.35)
	tween.tween_callback(dome.queue_free)
	CombatFX.shockwave(center, Color(0.3, 0.5, 0.9, 0.95), radius, 0.3)
	CombatFX.camera_punch(0.03, 0.1)
	CombatFX.burst(center + direction * radius * 0.6 + Vector3(0, 0.8, 0), Color(0.75, 0.88, 1.0), 10, 3.0, 0.1, 0.35, 0.0, 70.0)


static func _spawn(node: Node3D, at: Vector3) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		node.free()
		return false
	tree.current_scene.add_child(node)
	node.global_position = at
	return true
