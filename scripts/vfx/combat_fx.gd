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
		burst_assets()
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


static func particle_mesh() -> Mesh:
	burst_assets()
	return _particle_mesh


static func particle_material() -> Material:
	burst_assets()
	return _particle_material


## Malla, material y curva compartidos de las partículas.
static func burst_assets() -> void:
	if _particle_mesh != null:
		return
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_particle_mesh = box
	_particle_material = StandardMaterial3D.new()
	_particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_particle_material.vertex_color_use_as_albedo = true
	_shrink_curve = Curve.new()
	_shrink_curve.add_point(Vector2(0.0, 1.0))
	_shrink_curve.add_point(Vector2(1.0, 0.0))


## Emisor continuo de polvo en un anillo de `radius` que gira alrededor de su
## nodo (remolinos). Comparte malla y material con burst(). Lo libera su dueño.
## Curva de tamaño que encoge hasta cero (compartida por las partículas).
static func shrink_curve() -> Curve:
	if _shrink_curve == null:
		burst_assets()
	return _shrink_curve


static func dust_emitter(radius: float, color: Color) -> CPUParticles3D:
	if _particle_mesh == null:
		burst_assets()
	var particles := CPUParticles3D.new()
	particles.name = "Dust"
	particles.amount = 26
	particles.lifetime = 0.6
	particles.mesh = _particle_mesh
	particles.material_override = _particle_material
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.local_coords = false
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	particles.emission_ring_axis = Vector3.UP
	particles.emission_ring_height = 0.05
	particles.emission_ring_radius = radius * 0.9
	particles.emission_ring_inner_radius = radius * 0.55
	particles.direction = Vector3.UP
	particles.spread = 25.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 2.2
	particles.gravity = Vector3(0, -3.5, 0)
	particles.tangential_accel_min = 9.0
	particles.tangential_accel_max = 14.0
	particles.angular_velocity_min = -360.0
	particles.angular_velocity_max = 360.0
	particles.scale_amount_min = 0.08
	particles.scale_amount_max = 0.17
	particles.scale_amount_curve = _shrink_curve
	particles.color = color
	particles.emitting = true
	return particles


## Polvo que salta de los pies al correr o cargar: emisor continuo que se queda
## atrás (coordenadas de mundo). Comparte malla y material con burst().
static func kick_dust(color: Color) -> CPUParticles3D:
	burst_assets()
	var particles := CPUParticles3D.new()
	particles.name = "KickDust"
	particles.amount = 18
	particles.lifetime = 0.45
	particles.mesh = _particle_mesh
	particles.material_override = _particle_material
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.local_coords = false
	particles.position = Vector3(0, 0.1, 0)
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.3
	particles.direction = Vector3.UP
	particles.spread = 45.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 2.4
	particles.gravity = Vector3(0, -5.0, 0)
	particles.angular_velocity_min = -360.0
	particles.angular_velocity_max = 360.0
	particles.scale_amount_min = 0.1
	particles.scale_amount_max = 0.2
	particles.scale_amount_curve = _shrink_curve
	particles.color = color
	particles.emitting = true
	return particles


## Partículas de impacto según la familia del arma (prompt de combate):
## espadas y mandobles, chispas de metal; dagas, chispas finas y rápidas; bastón, motas
## mágicas que flotan; arco, astillas y polvo. El crítico, más y con un destello rojo.
## Mismo emisor compartido que burst() (sin materiales nuevos).
static func weapon_impact(at: Vector3, family: StringName, critical: bool, body_color: Color) -> void:
	var extra := 1.6 if critical else 1.0
	match family:
		&"sword", &"greatsword":
			var heavy := family == &"greatsword"
			burst(at, Color(1.5, 1.25, 0.6), int((14 if heavy else 10) * extra), 7.5 if heavy else 6.5, 0.07, 0.3, -14.0, 80.0)
			burst(at, body_color.lightened(0.3), int(6 * extra), 3.5, 0.1, 0.35, -6.0, 90.0)
		&"dagger":
			burst(at, Color(1.3, 1.4, 1.2), int(9 * extra), 8.5, 0.05, 0.18, -4.0, 60.0)
			burst(at, body_color.lightened(0.3), int(4 * extra), 3.0, 0.08, 0.3, -6.0, 90.0)
		&"staff":
			burst(at, Color(0.8, 0.6, 1.6), int(10 * extra), 2.4, 0.1, 0.55, 2.0, 180.0)
			burst(at, Color(0.5, 0.9, 1.6), int(5 * extra), 3.5, 0.07, 0.35, 0.0, 180.0)
		&"bow":
			burst(at, Color(0.72, 0.55, 0.35), int(7 * extra), 4.0, 0.07, 0.4, -10.0, 70.0)
			burst(at, Color(0.95, 0.88, 0.72), int(6 * extra), 2.0, 0.12, 0.5, -1.5, 110.0)
		_:
			hit_sparks(at, body_color.lightened(0.3), critical)
			return
	if critical:
		burst(at, Color(1.8, 0.45, 0.35), 8, 7.5, 0.08, 0.22, 0.0, 180.0)


static func hit_sparks(at: Vector3, color: Color, critical: bool) -> void:
	burst(at, color, 18 if critical else 10, 6.0 if critical else 4.5, 0.11, 0.35, -6.0, 90.0)
	burst(at, Color(1.4, 1.3, 1.0), 6, 7.0, 0.07, 0.2, 0.0, 180.0)


# --- Números flotantes ---------------------------------------------------------

static func floating_text(at: Vector3, text: String, color: Color, big: bool = false) -> Label3D:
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
		return null
	label.scale = Vector3.ONE * 0.4
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "scale", Vector3.ONE * (1.45 if big else 1.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", label.position.y + 1.3, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.25).set_delay(0.45)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.25).set_delay(0.45)
	tween.chain().tween_callback(label.queue_free)
	return label


## Tipo de golpe para el número flotante (prompt de combate):
## blanco normal, amarillo con ventaja, rojo crítico (más grande y con rayo), azul elemental.
## Si coinciden, manda el crítico; luego elemental; luego ventaja.
enum Hit { NORMAL, ADVANTAGE, CRITICAL, ELEMENTAL }
const HIT_COLORS := {
	Hit.NORMAL: Color(1.0, 1.0, 1.0),
	Hit.ADVANTAGE: Color(1.0, 0.86, 0.22),
	Hit.CRITICAL: Color(1.0, 0.24, 0.2),
	Hit.ELEMENTAL: Color(0.4, 0.72, 1.0),
}

static var _bolt_mesh: ArrayMesh
static var _bolt_material: StandardMaterial3D


static func hit_kind(critical: bool, elemental: bool, advantage: bool) -> Hit:
	if critical:
		return Hit.CRITICAL
	if elemental:
		return Hit.ELEMENTAL
	return Hit.ADVANTAGE if advantage else Hit.NORMAL


## Número de daño. `kind` (Hit) para los golpes del héroe; `color` para el daño que
## recibe el héroe (sin tipo).
static func damage_number(at: Vector3, amount: int, critical: bool, color: Color = Color(1, 1, 1), kind: int = -1) -> void:
	if not GameSettings.damage_numbers:
		return
	if kind < 0:
		kind = Hit.CRITICAL if critical else -1
	if kind == Hit.CRITICAL:
		var label := floating_text(at, "%d!" % amount, HIT_COLORS[Hit.CRITICAL], true)
		if label:
			_add_bolt(label)
	else:
		floating_text(at, str(amount), HIT_COLORS[kind] if kind >= 0 else color)


## Rayo amarillo junto al número crítico: zigzag plano, siempre de cara a la cámara.
static func _add_bolt(label: Label3D) -> void:
	if _bolt_mesh == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var points := [Vector2(0.06, 0.5), Vector2(-0.2, -0.04), Vector2(-0.01, -0.04), Vector2(-0.07, -0.5), Vector2(0.21, 0.07), Vector2(0.02, 0.07)]
		for index in [0, 1, 2, 0, 2, 5, 5, 2, 4, 2, 3, 4]:
			var p: Vector2 = points[index]
			tool.add_vertex(Vector3(p.x, p.y, 0.0))
		_bolt_mesh = tool.commit()
		_bolt_material = StandardMaterial3D.new()
		_bolt_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bolt_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bolt_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_bolt_material.no_depth_test = true
		_bolt_material.render_priority = 21
		_bolt_material.albedo_color = Color(1.6, 1.4, 0.3)
	var bolt := MeshInstance3D.new()
	bolt.mesh = _bolt_mesh
	bolt.material_override = _bolt_material
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A la izquierda del número (el Label3D escala el rayo con él).
	bolt.position = Vector3(-0.62, 0.04, 0)
	bolt.scale = Vector3.ONE * 0.8
	label.add_child(bolt)


# --- Tajo del arma ---------------------------------------------------------------

## Media luna que barre el arco del arma.
## `from_left`: barre al revés (golpes con la mano izquierda, v0.64.0).
static func slash(origin: Vector3, direction: Vector3, radius: float, arc_degrees: float, color: Color, from_left: bool = false) -> void:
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
	var side := -1.0 if from_left else 1.0
	mesh.rotation.y = yaw - 0.5 * side
	mesh.scale = Vector3(radius * 0.75 * width, 1.0, radius * 0.75)
	var tween := mesh.create_tween()
	tween.set_parallel(true)
	tween.tween_property(mesh, "rotation:y", yaw + 0.35 * side, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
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

const GHOST_POOL := 6
const GHOST_FADE := 0.28
static var _ghost_materials: Dictionary = {}


## Copia translúcida y estática del modelo en su pose actual.
## Con esqueleto (HeroModel) se reutilizan unas pocas copias del personaje y sólo
## se les copia la pose de los huesos: la GPU deforma la malla, sin hornearla en
## la CPU ni crear mallas nuevas en cada imagen.
static func afterimage(model: Node3D, color: Color = Color(0.45, 0.9, 1.0, 0.55)) -> void:
	var scene := _scene()
	if scene == null:
		return
	var material := _ghost_material(color)
	if model is HeroModel:
		_hero_ghost(model as HeroModel, material)
		return
	var root := Node3D.new()
	scene.add_child(root)
	for part in model.find_children("*", "MeshInstance3D", true, false):
		var source := part as MeshInstance3D
		if not source.visible or source.name == &"BlobShadow" or source.skin != null:
			continue
		var ghost := MeshInstance3D.new()
		ghost.mesh = source.mesh
		ghost.material_override = material
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ghost)
		ghost.global_transform = source.global_transform
	var tween := root.create_tween()
	for child in root.get_children():
		tween.parallel().tween_property(child, "transparency", 1.0, GHOST_FADE)
	tween.chain().tween_callback(root.queue_free)


static func _ghost_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _ghost_materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		material.albedo_color = color
		_ghost_materials[key] = material
	return _ghost_materials[key]


## Copias del personaje (esqueleto + mallas + armas) para las imágenes residuales.
## Viven en la escena (no siguen al héroe) y se liberan con él.
static func _hero_ghost(model: HeroModel, material: Material) -> void:
	if model.character == null or model.skeleton == null:
		return
	var pool: Array = model.get_meta(&"ghost_pool", [])
	var source_character := model.character
	if pool.is_empty() or not is_instance_valid(pool[0]) or not model.has_meta(&"ghost_source") or model.get_meta(&"ghost_source") != source_character:
		pool = _build_ghost_pool(model)
	var index: int = (int(model.get_meta(&"ghost_next", 0)) + 1) % pool.size()
	model.set_meta(&"ghost_next", index)
	var ghost := pool[index] as Node3D
	var skeleton := ghost.get_node(HeroClips.SKELETON) as Skeleton3D
	for bone in model.skeleton.get_bone_count():
		skeleton.set_bone_pose_position(bone, model.skeleton.get_bone_pose_position(bone))
		skeleton.set_bone_pose_rotation(bone, model.skeleton.get_bone_pose_rotation(bone))
		skeleton.set_bone_pose_scale(bone, model.skeleton.get_bone_pose_scale(bone))
	ghost.global_transform = source_character.global_transform
	ghost.visible = true
	var meshes: Array = ghost.get_meta(&"meshes")
	for mesh: MeshInstance3D in meshes:
		mesh.material_override = material
		mesh.transparency = 0.0
	if ghost.has_meta(&"tween"):
		(ghost.get_meta(&"tween") as Tween).kill()
	var tween := ghost.create_tween()
	tween.tween_method(func(value: float) -> void:
		for mesh: MeshInstance3D in meshes:
			mesh.transparency = value, 0.0, 1.0, GHOST_FADE)
	tween.tween_callback(func() -> void: ghost.visible = false)
	ghost.set_meta(&"tween", tween)


static func _build_ghost_pool(model: HeroModel) -> Array:
	for old: Variant in model.get_meta(&"ghost_pool", []):
		if is_instance_valid(old):
			(old as Node).queue_free()
	var pool: Array = []
	var scene := _scene()
	for i in GHOST_POOL:
		var ghost := model.character.duplicate() as Node3D
		for node in ghost.find_children("*", "", true, false):
			if node is AnimationMixer or node is WeaponTrail:
				node.free()
		var meshes: Array[MeshInstance3D] = []
		for node in ghost.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			mesh.material_overlay = null
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			meshes.append(mesh)
		ghost.set_meta(&"meshes", meshes)
		ghost.visible = false
		scene.add_child(ghost)
		pool.append(ghost)
	model.set_meta(&"ghost_pool", pool)
	model.set_meta(&"ghost_source", model.character)
	if not model.tree_exiting.is_connected(_free_ghosts.bind(model)):
		model.tree_exiting.connect(_free_ghosts.bind(model))
	return pool


static func _free_ghosts(model: HeroModel) -> void:
	for ghost: Variant in model.get_meta(&"ghost_pool", []):
		if is_instance_valid(ghost):
			(ghost as Node).queue_free()
	model.set_meta(&"ghost_pool", [])


# --- Muertes y apariciones -----------------------------------------------------

## Mancha en el suelo: un charco central y salpicaduras alrededor (silueta irregular).
static func splat(at: Vector3, color: Color, radius: float, linger: float = 1.2) -> void:
	var root := Node3D.new()
	if not _spawn(root, Vector3(at.x, 0.02, at.z)):
		return
	var material := ToonMaterials.toon(color.darkened(0.15), 0.25, false, Color.BLACK, 1.0, 0.6)
	var blobs := [[Vector2.ZERO, 1.0]]
	for i in 5:
		var angle := randf() * TAU
		blobs.append([Vector2.from_angle(angle) * radius * randf_range(0.7, 1.15), randf_range(0.2, 0.42)])
	for blob: Array in blobs:
		var disc := MeshInstance3D.new()
		disc.mesh = _disc_mesh()
		disc.material_override = material
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var offset: Vector2 = blob[0]
		disc.position = Vector3(offset.x, 0.0, offset.y)
		disc.rotation.y = randf() * TAU
		root.add_child(disc)
		var size: float = radius * float(blob[1])
		disc.scale = Vector3(0.05, 1, 0.05)
		var grow := disc.create_tween()
		grow.tween_property(disc, "scale", Vector3(size, 1, size * randf_range(0.75, 0.95)), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tween := root.create_tween()
	tween.tween_interval(0.15 + linger)
	tween.tween_property(root, "scale", Vector3(0.05, 1, 0.05), 0.6).set_ease(Tween.EASE_IN)
	tween.tween_callback(root.queue_free)


static var _disc: CylinderMesh


static func _disc_mesh() -> CylinderMesh:
	if _disc == null:
		_disc = CylinderMesh.new()
		_disc.top_radius = 1.0
		_disc.bottom_radius = 1.0
		_disc.height = 0.02
		_disc.radial_segments = 16
		_disc.rings = 1
	return _disc


static var _drop: SphereMesh


## Gotas de gelatina que salen despedidas, caen en parábola y dejan una
## salpicadura donde aterrizan (muerte del slime).
static func droplets(at: Vector3, color: Color, amount: int = 9, speed: float = 3.2) -> void:
	if _drop == null:
		_drop = SphereMesh.new()
		_drop.radius = 1.0
		_drop.height = 2.0
		_drop.radial_segments = 12
		_drop.rings = 6
	var material := ToonMaterials.toon(color, 0.5, true, Color.BLACK, 1.0, 0.8)
	const GRAVITY := 16.0
	for i in amount:
		var drop := MeshInstance3D.new()
		drop.mesh = _drop
		drop.material_override = material
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var start := at + Vector3(randf_range(-0.15, 0.15), randf_range(-0.05, 0.15), randf_range(-0.15, 0.15))
		if not _spawn(drop, start):
			return
		var size := randf_range(0.07, 0.15)
		drop.scale = Vector3.ONE * size
		var angle := (TAU * i) / amount + randf_range(-0.3, 0.3)
		var horizontal := Vector3(cos(angle), 0, sin(angle)) * speed * randf_range(0.45, 1.0)
		var up := randf_range(3.0, 5.2)
		# Tiempo hasta tocar el suelo (y = 0) desde la altura inicial.
		var land := (up + sqrt(up * up + 2.0 * GRAVITY * start.y)) / GRAVITY
		var tween := drop.create_tween()
		tween.tween_method(func(t: float) -> void:
			var velocity_y := up - GRAVITY * t
			drop.global_position = start + horizontal * t + Vector3(0, up * t - 0.5 * GRAVITY * t * t, 0)
			# Se estira en la dirección del movimiento.
			var stretch := clampf(absf(velocity_y) * 0.06, 0.0, 0.45)
			drop.scale = Vector3(size * (1.0 - stretch * 0.4), size * (1.0 + stretch), size * (1.0 - stretch * 0.4)), 0.0, land, land)
		tween.tween_callback(func() -> void:
			splat(drop.global_position, color, size * 2.4, 0.8)
			drop.queue_free())


## Golpe contra el suelo (Salto del Juicio): destello, columna de luz, dos ondas,
## anillo de polvo, cascotes que saltan y un cráter que tarda en desaparecer.
static func ground_slam(at: Vector3, radius: float) -> void:
	var ground := Vector3(at.x, 0.0, at.z)
	shockwave(ground, Color(1.0, 0.85, 0.35, 1.0), radius, 0.45)
	shockwave(ground, Color(1.0, 1.0, 1.0, 0.9), radius * 0.55, 0.22)
	burst(ground + Vector3(0, 0.4, 0), Color(1.6, 1.4, 0.7), 30, 8.0, 0.14, 0.55, -12.0, 60.0)
	# Polvo casi horizontal que se abre en anillo.
	burst(ground + Vector3(0, 0.15, 0), Color(0.92, 0.84, 0.68), 26, 6.5, 0.24, 0.7, -2.0, 88.0)
	droplets(ground + Vector3(0, 0.3, 0), Color(0.55, 0.5, 0.48), 8, 5.0)
	splat(ground, Color(0.36, 0.3, 0.26), radius * 0.45, 1.6)
	_light_pillar(ground, Color(1.0, 0.85, 0.4))


## Columna de luz aditiva que se ensancha y se desvanece.
## Columna de luz que sube y se abre (subir de nivel, cofres raros).
static func light_pillar(at: Vector3, color: Color) -> void:
	_light_pillar(at, color)


static func _light_pillar(at: Vector3, color: Color) -> void:
	var pillar := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.6
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 16
	mesh.cap_top = false
	mesh.cap_bottom = false
	pillar.mesh = mesh
	pillar.material_override = _ghost_material(Color(color.r * 1.4, color.g * 1.4, color.b * 1.4, 0.7))
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _spawn(pillar, at + Vector3(0, 2.0, 0)):
		return
	pillar.scale = Vector3(0.35, 4.0, 0.35)
	var tween := pillar.create_tween().set_parallel(true)
	tween.tween_property(pillar, "scale", Vector3(1.3, 4.6, 1.3), 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(pillar, "transparency", 1.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(pillar.queue_free)


static func spawn_puff(at: Vector3) -> void:
	burst(at + Vector3(0, 0.2, 0), Color(0.75, 0.6, 1.0), 16, 3.0, 0.18, 0.6, 1.0, 180.0)
	shockwave(at, Color(0.7, 0.5, 1.0, 0.8), 1.6, 0.45)


static func level_up(at: Vector3) -> void:
	shockwave(at, Color(1.0, 0.85, 0.3, 0.95), 4.0, 0.6)
	burst(at + Vector3(0, 0.5, 0), Color(1.5, 1.25, 0.5), 28, 6.0, 0.12, 0.9, 2.0, 35.0)
	shake(0.35)
