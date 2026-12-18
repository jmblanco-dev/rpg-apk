class_name RestoreWave
extends RefCounted
## El momento grande de la vuelta del color (v0.70.0), encima de la onda dorada del suelo
## (penumbra.gdshaderinc y el anillo de ForestBuilder._bloom_moment):
## - chispas doradas que suben desde el frente de la onda mientras avanza;
## - un pilar de luz en el centro;
## - un pulso de color en toda la escena (saturación y brillo) y el sol más fuerte un
##   momento, que vuelven despacio a lo de antes;
## - una sacudida suave de la cámara.
## Todo sigue aunque un diálogo pause el juego (como el anillo del suelo).

const GOLD := Color(1.0, 0.84, 0.4)
const SPARK_COLORS: Array[Color] = [Color(1.0, 0.82, 0.35), Color(1.0, 0.92, 0.6), Color(0.7, 1.0, 0.5)]


## `reach`: radio final (m); `time`: lo que tarda en llegar; `strength`: 1 = una higuera,
## más para el final del capítulo.
static func play(center: Vector3, reach: float, time: float, strength: float = 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene := tree.current_scene if tree else null
	if scene == null:
		return
	_pillar(scene, center)
	CombatFX.shake(0.25 + 0.15 * strength)
	_front_sparks(scene, center, reach, time, strength)
	_pulse(scene, time, strength)


## Pilar de luz que sube y se deshace (sigue aunque un diálogo pause el juego).
static func _pillar(scene: Node, center: Vector3) -> void:
	var pillar := MeshInstance3D.new()
	pillar.name = "RestorePillar"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 16
	mesh.cap_top = false
	mesh.cap_bottom = false
	pillar.mesh = mesh
	pillar.material_override = ToonMaterials.unshaded(Color(1.4, 1.2, 0.6, 0.42), true, true)
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(pillar)
	pillar.global_position = center + Vector3(0, 3.0, 0)
	pillar.scale = Vector3(0.3, 6.0, 0.3)
	var tween := pillar.create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(pillar, "scale", Vector3(1.6, 7.0, 1.6), 1.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(pillar, "transparency", 1.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(pillar.queue_free)


static func _front_sparks(scene: Node, center: Vector3, reach: float, time: float, strength: float) -> void:
	var sparks := CPUParticles3D.new()
	sparks.name = "RestoreSparks"
	sparks.mesh = CombatFX.particle_mesh()
	sparks.material_override = CombatFX.particle_material()
	sparks.process_mode = Node.PROCESS_MODE_ALWAYS
	sparks.local_coords = false
	sparks.amount = int(90 * clampf(strength, 0.6, 2.0))
	sparks.lifetime = 1.4
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sparks.emission_ring_axis = Vector3.UP
	sparks.emission_ring_height = 0.1
	sparks.emission_ring_radius = 0.5
	sparks.emission_ring_inner_radius = 0.0
	sparks.direction = Vector3.UP
	sparks.spread = 18.0
	sparks.initial_velocity_min = 1.2
	sparks.initial_velocity_max = 2.6
	sparks.gravity = Vector3(0, 0.4, 0)
	sparks.scale_amount_min = 0.16
	sparks.scale_amount_max = 0.28
	sparks.scale_amount_curve = CombatFX.shrink_curve()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray(SPARK_COLORS)
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	sparks.color_initial_ramp = gradient
	scene.add_child(sparks)
	sparks.global_position = center + Vector3(0, 0.15, 0)
	sparks.emitting = true
	# El anillo de emisión crece con el frente (mismo ritmo que la mancha de color).
	var grow := sparks.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	grow.tween_method(func(radius: float) -> void:
		sparks.emission_ring_radius = radius
		sparks.emission_ring_inner_radius = maxf(radius - 0.8, 0.0), 0.5, reach, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	grow.tween_callback(func() -> void: sparks.emitting = false)
	grow.tween_interval(sparks.lifetime)
	grow.tween_callback(sparks.queue_free)


## Saturación y brillo del Environment, y el sol, suben y vuelven.
static func _pulse(scene: Node, time: float, strength: float) -> void:
	var holder := scene.find_child("WorldEnvironment", false, false) as WorldEnvironment
	var sun := scene.find_child("Sun", false, false) as DirectionalLight3D
	var tween := scene.create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var rise := minf(time * 0.35, 1.2)
	var fall := time * 0.9 + 1.0
	if holder and holder.environment:
		var environment := holder.environment
		# v0.73.0: los valores de reposo se guardan la primera vez. Antes, una segunda onda
		# en mitad de otra leía los ya subidos y la imagen se quedaba más clara y amarilla.
		if not environment.has_meta(&"rest_saturation"):
			environment.set_meta(&"rest_saturation", environment.adjustment_saturation)
			environment.set_meta(&"rest_brightness", environment.adjustment_brightness)
		var saturation: float = environment.get_meta(&"rest_saturation")
		var brightness: float = environment.get_meta(&"rest_brightness")
		tween.tween_property(environment, "adjustment_saturation", saturation + 0.28 * strength, rise).set_trans(Tween.TRANS_SINE)
		tween.tween_property(environment, "adjustment_brightness", brightness + 0.06 * strength, rise).set_trans(Tween.TRANS_SINE)
		tween.tween_property(environment, "adjustment_saturation", saturation, fall).set_delay(rise).set_trans(Tween.TRANS_SINE)
		tween.tween_property(environment, "adjustment_brightness", brightness, fall).set_delay(rise).set_trans(Tween.TRANS_SINE)
	if sun:
		if not sun.has_meta(&"rest_energy"):
			sun.set_meta(&"rest_energy", sun.light_energy)
		var energy: float = sun.get_meta(&"rest_energy")
		tween.tween_property(sun, "light_energy", energy + 0.22 * strength, rise).set_trans(Tween.TRANS_SINE)
		tween.tween_property(sun, "light_energy", energy, fall).set_delay(rise).set_trans(Tween.TRANS_SINE)
