class_name LineFX
extends RefCounted
## Efectos de las habilidades en línea (LineSkill, v0.95.0).

static var _stone: ShaderMaterial


## El suelo se abre: púas de piedra que brotan una tras otra a lo largo de la línea, polvo
## y una grieta oscura que se queda un momento. Las líneas largas (la hendidura del titán)
## tienen púas más grandes y rematan con una onda al final.
static func rupture(owner: Node, origin: Vector3, direction: Vector3, length: float, width: float, color: Color) -> void:
	if _stone == null:
		_stone = ToonMaterials.toon(Color(0.46, 0.4, 0.36), 0.3, true)
	var big := length >= 8.0
	var steps := int(length / 0.75)
	var travel := 0.22 if big else 0.14
	var side := Vector3(-direction.z, 0, direction.x)
	var crack := CombatFX.aim_strip(origin + Vector3(0, 0.04, 0), direction, length, 0.18 if big else 0.12, Color(0.12, 0.08, 0.06, 0.85))
	var crack_tween := crack.create_tween()
	crack_tween.tween_interval(0.9)
	crack_tween.tween_property(crack.material_override, "albedo_color:a", 0.0, 0.5)
	crack_tween.tween_callback(crack.queue_free)
	CombatFX.tracer(origin, direction, length, color, width * 0.55, 0.35)
	for i in steps:
		var along := (i + 0.6) / steps * length
		var delay := travel * float(i) / steps
		var at := origin + direction * along + side * randf_range(-0.25, 0.25) * width
		owner.get_tree().create_timer(delay).timeout.connect(func() -> void: _spike(at, big, color))
	if big:
		owner.get_tree().create_timer(travel).timeout.connect(func() -> void:
			var end := origin + direction * length
			CombatFX.shockwave(end, Color(color.darkened(0.2), 0.9), width * 1.2, 0.35)
			CombatFX.burst(end + Vector3(0, 0.3, 0), Color(0.55, 0.48, 0.4), 18, 4.0, 0.2, 0.6, -6.0, 75.0)
			CombatFX.camera_punch(0.05, 0.15))


static func _spike(at: Vector3, big: bool, color: Color) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var spike := MeshInstance3D.new()
	spike.mesh = PropFactory.crystal()
	spike.material_override = _stone
	spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tree.current_scene.add_child(spike)
	spike.global_position = at
	spike.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
	var height := randf_range(0.7, 1.0) * (1.4 if big else 1.0)
	var girth := 0.3 * (1.2 if big else 1.0)
	spike.scale = Vector3(girth, 0.02, girth)
	var tween := spike.create_tween()
	tween.tween_property(spike, "scale", Vector3(girth, height, girth), 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.55)
	tween.tween_property(spike, "position:y", at.y - height * 1.2, 0.3).set_ease(Tween.EASE_IN)
	tween.tween_callback(spike.queue_free)
	CombatFX.burst(at + Vector3(0, 0.2, 0), Color(0.58, 0.5, 0.42), 4, 2.2, 0.12, 0.4, -6.0, 70.0)
	CombatFX.burst(at + Vector3(0, 0.5, 0), color.lightened(0.2), 2, 2.0, 0.08, 0.25, -4.0, 60.0)


## Marca bajo el rayo: una franja oscura del largo del haz que se queda mientras dura.
static func scorch_line(origin: Vector3, direction: Vector3, length: float, color: Color) -> void:
	var strip := CombatFX.aim_strip(origin + Vector3(0, 0.04, 0), direction, length, 0.5, Color(color.darkened(0.6), 0.4))
	var tween := strip.create_tween()
	tween.tween_interval(2.6)
	tween.tween_property(strip.material_override, "albedo_color:a", 0.0, 0.5)
	tween.tween_callback(strip.queue_free)
