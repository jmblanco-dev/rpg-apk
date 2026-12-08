class_name CombatFX
extends RefCounted
## Efectos visuales y de "sensación" del combate. Funciones estáticas que
## crean nodos efímeros en la escena actual y los liberan al terminar.
## Todos los recursos (mallas, materiales, curvas) se crean una sola vez.

const MARKER_SHADER := preload("res://shaders/ground_marker.gdshader")

static var _particle_mesh: Mesh
static var _particle_material: StandardMaterial3D
static var _shrink_curve: Curve
static var _slash_mesh: ArrayMesh
static var _slash_materials: Dictionary = {}
static var _marker_material: ShaderMaterial
static var _marker_mesh: PlaneMesh
static var _ghost_material: StandardMaterial3D
static var _hitstop_active := false


static func _scene() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.current_scene if tree else null


static func _spawn(node: Node3D, at: Vector3) -> bool:
	var scene := _scene()
	if scene == null:
		node.free()
		return false
	scene.add_child(node)
	node.global_position = at
	return true


# --- Sensación ----------------------------------------------------------------

## Congela el juego un instante al impactar: da "peso" a los golpes.
static func hitstop(duration: float, time_scale: float = 0.05) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or _hitstop_active or duration <= 0.0:
		return
	_hitstop_active = true
	Engine.time_scale = time_scale
	await tree.create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_active = false


static func shake(amount: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var camera := tree.get_first_node_in_group(&"game_camera")
	if camera and camera.has_method("add_trauma"):
		camera.add_trauma(amount)


# --- Partículas ----------------------------------------------------------------

static func burst(at: Vector3, color: Color, amount: int = 14, speed: float = 4.0, size: float = 0.12, lifetime: float = 0.45, gravity: float = -10.0, spread: float = 75.0) -> void:
	if _particle_mesh == null:
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		_particle_mesh = box
		_particle_material = StandardMaterial3D.new()
		_particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_particle_material.vertex_color_use_as_albedo = true
		_shrink_curve = Curve.new()
		_shrink_curve.add_point(Vector2(0.0, 1.0))
		_shrink_curve.add_point(Vector2(1.0, 0.0))
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.amount = amount
	particles.lifetime = lifetime
	particles.mesh = _particle_mesh
	particles.material_override = _particle_material
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.direction = Vector3.UP
	particles.spread = spread
	particles.initial_velocity_min = speed * 0.45
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0, gravity, 0)
	particles.angular_velocity_min = -360.0
	particles.angular_velocity_max = 360.0
	particles.scale_amount_min = size * 0.6
	particles.scale_amount_max = size
	particles.scale_amount_curve = _shrink_curve
	particles.color = color
	if _spawn(particles, at):
		particles.emitting = true
		particles.finished.connect(particles.queue_free)


static func hit_sparks(at: Vector3, color: Color, critical: bool) -> void:
	burst(at, color, 18 if critical else 10, 6.0 if critical else 4.5, 0.11, 0.35, -6.0, 90.0)
	burst(at, Color(1.4, 1.3, 1.0), 6, 7.0, 0.07, 0.2, 0.0, 180.0)


# --- Números flotantes ---------------------------------------------------------

static func floating_text(at: Vector3, text: String, color: Color, big: bool = false) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = UiStyle.font()
	label.font_size = 80 if big else 58
	label.outline_size = 22
	label.modulate = color
	label.outline_modulate = UiStyle.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.0065
	label.render_priority = 20
	label.outline_render_priority = 19
	var jitter := Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
	if not _spawn(label, at + jitter):
		return
	label.scale = Vector3.ONE * 0.4
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "scale", Vector3.ONE * (1.25 if big else 1.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", label.position.y + 1.3, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.25).set_delay(0.45)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.25).set_delay(0.45)
	tween.chain().tween_callback(label.queue_free)


static func damage_number(at: Vector3, amount: int, critical: bool, color: Color = Color(1, 1, 1)) -> void:
	if critical:
		floating_text(at, "%d!" % amount, Color(1.0, 0.82, 0.25), true)
	else:
		floating_text(at, str(amount), color)


# --- Tajo del arma ---------------------------------------------------------------

## Media luna que barre el arco del arma.
static func slash(origin: Vector3, direction: Vector3, radius: float, arc_degrees: float, color: Color) -> void:
	if _slash_mesh == null:
		_slash_mesh = _build_slash_mesh(150.0)
	var key := color.to_html()
	if not _slash_materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.vertex_color_use_as_albedo = true
		material.albedo_color = Color(color.r * 1.6, color.g * 1.6, color.b * 1.6)
		_slash_materials[key] = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = _slash_mesh
	mesh.material_override = _slash_materials[key]
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _spawn(mesh, origin + Vector3(0, 0.75, 0)):
		return
	var yaw := atan2(direction.x, direction.z)
	var width := clampf(arc_degrees / 150.0, 0.4, 2.0)
	# Barre de derecha a izquierda del personaje, igual que el brazo.
	mesh.rotation.y = yaw - 0.5
	mesh.scale = Vector3(radius * 0.75 * width, 1.0, radius * 0.75)
	var tween := mesh.create_tween()
	tween.set_parallel(true)
	tween.tween_property(mesh, "rotation:y", yaw + 0.35, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(mesh, "scale", Vector3(radius * width, 1.0, radius), 0.16).set_ease(Tween.EASE_OUT)
	tween.tween_property(mesh, "transparency", 1.0, 0.2).set_delay(0.06)
	tween.chain().tween_callback(mesh.queue_free)


static func _build_slash_mesh(arc_degrees: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 18
	var half := deg_to_rad(arc_degrees) * 0.5
	var previous_inner := Vector3.ZERO
	var previous_outer := Vector3.ZERO
	var previous_alpha := 0.0
	for i in segments + 1:
		var t := float(i) / segments
		var angle := lerpf(-half, half, t)
		var taper := sin(t * PI)
		var inner_radius := 1.0 - 0.42 * taper
		var inner := Vector3(sin(angle) * inner_radius, 0, cos(angle) * inner_radius)
		var outer := Vector3(sin(angle), 0, cos(angle))
		# Más intenso en el borde de ataque (t alto) para dar sensación de barrido.
		var alpha := taper * lerpf(0.35, 1.0, t)
		if i > 0:
			for vertex: Array in [[previous_inner, previous_alpha * 0.2], [previous_outer, previous_alpha], [outer, alpha], [previous_inner, previous_alpha * 0.2], [outer, alpha], [inner, alpha * 0.2]]:
				tool.set_color(Color(1, 1, 1, vertex[1]))
				tool.add_vertex(vertex[0])
		previous_inner = inner
		previous_outer = outer
		previous_alpha = alpha
	return tool.commit()


# --- Marcadores en el suelo ----------------------------------------------------

## Crea (sin añadir a la escena) un marcador de suelo con el shader compartido.
static func create_ground_marker(radius: float, color: Color) -> MeshInstance3D:
	if _marker_material == null:
		_marker_material = ShaderMaterial.new()
		_marker_material.shader = MARKER_SHADER
		_marker_mesh = PlaneMesh.new()
		_marker_mesh.size = Vector2(2, 2)
	var marker := MeshInstance3D.new()
	marker.mesh = _marker_mesh
	marker.material_override = _marker_material
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.scale = Vector3(radius, 1, radius)
	marker.set_instance_shader_parameter(&"tint", color)
	marker.set_instance_shader_parameter(&"fill", 0.0)
	return marker


## Onda expansiva en el suelo.
static func shockwave(at: Vector3, color: Color, radius: float, duration: float = 0.35) -> void:
	var marker := create_ground_marker(0.2, color)
	if not _spawn(marker, at + Vector3(0, 0.05, 0)):
		return
	var tween := marker.create_tween()
	tween.set_parallel(true)
	tween.tween_property(marker, "scale", Vector3(radius, 1, radius), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(func(alpha: float) -> void:
		marker.set_instance_shader_parameter(&"tint", Color(color.r, color.g, color.b, alpha)), color.a, 0.0, duration)
	tween.chain().tween_callback(marker.queue_free)


# --- Imágenes residuales de la esquiva ---------------------------------------

## Copia translúcida y estática del modelo en su pose actual.
static func afterimage(model: Node3D, color: Color = Color(0.45, 0.9, 1.0, 0.55)) -> void:
	var scene := _scene()
	if scene == null:
		return
	if _ghost_material == null:
		_ghost_material = StandardMaterial3D.new()
		_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_ghost_material.albedo_color = color
	var root := Node3D.new()
	scene.add_child(root)
	for part in model.find_children("*", "MeshInstance3D", true, false):
		var source := part as MeshInstance3D
		if not source.visible or source.name == &"BlobShadow":
			continue
		var ghost := MeshInstance3D.new()
		ghost.mesh = source.mesh
		ghost.material_override = _ghost_material
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ghost)
		ghost.global_transform = source.global_transform
	var tween := root.create_tween()
	for child in root.get_children():
		tween.parallel().tween_property(child, "transparency", 1.0, 0.28)
	tween.chain().tween_callback(root.queue_free)


# --- Muertes y apariciones -----------------------------------------------------

static func splat(at: Vector3, color: Color, radius: float) -> void:
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 0.02
	mesh.radial_segments = 10
	disc.mesh = mesh
	disc.material_override = ToonMaterials.toon(color.darkened(0.15), 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _spawn(disc, at + Vector3(0, 0.02, 0)):
		return
	disc.scale = Vector3(0.1, 1, 0.1)
	var tween := disc.create_tween()
	tween.tween_property(disc, "scale", Vector3(radius, 1, radius * 0.85), 0.15).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.2)
	tween.tween_property(disc, "scale", Vector3(0.05, 1, 0.05), 0.6).set_ease(Tween.EASE_IN)
	tween.tween_callback(disc.queue_free)


static func spawn_puff(at: Vector3) -> void:
	burst(at + Vector3(0, 0.2, 0), Color(0.75, 0.6, 1.0), 16, 3.0, 0.18, 0.6, 1.0, 180.0)
	shockwave(at, Color(0.7, 0.5, 1.0, 0.8), 1.6, 0.45)


static func level_up(at: Vector3) -> void:
	shockwave(at, Color(1.0, 0.85, 0.3, 0.95), 4.0, 0.6)
	burst(at + Vector3(0, 0.5, 0), Color(1.5, 1.25, 0.5), 28, 6.0, 0.12, 0.9, 2.0, 35.0)
	shake(0.35)
