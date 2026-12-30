class_name CombatFX
extends RefCounted
## Efectos visuales y de "sensación" del combate. Funciones estáticas que
## crean nodos efímeros en la escena actual y los liberan al terminar.
## Todos los recursos (mallas, materiales, curvas) se crean una sola vez.

const MARKER_SHADER := preload("res://shaders/ground_marker.gdshader")

static var _particle_mesh: Mesh
static var _particle_material: StandardMaterial3D
static var _shrink_curve: Curve
static var _slash_meshes: Dictionary = {}
static var _slash_material: ShaderMaterial
static var _flash_mesh: ArrayMesh
static var _flash_material: StandardMaterial3D
static var _marker_materials: Dictionary = {}
static var _marker_mesh: PlaneMesh
static var _hitstop_active := false
static var _slowmo_tween: Tween


static func _scene() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.current_scene if tree else null


static func _spawn(node: Node3D, at: Vector3) -> bool:
	var scene := _scene()
	if scene == null:
		node.free()
		return false
	scene.add_child(node)
	# v1.0.2: lo que se pide por debajo del suelo de un llano elevado (quien lo lanza pensaba
	# en y = 0) sube con él.
	var ground := Ground.height_at(at)
	if at.y < ground - 0.05:
		at.y += ground
	node.global_position = at
	return true


# --- Sensación ----------------------------------------------------------------

## Congela el juego un instante al impactar: da "peso" a los golpes.
static func hitstop(duration: float, time_scale: float = 0.05) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or _hitstop_active or duration <= 0.0 or slow_motion_active():
		return
	_hitstop_active = true
	Engine.time_scale = time_scale
	await tree.create_timer(duration, true, false, true).timeout
	# Si entretanto empezó una cámara lenta, ella devuelve el tiempo a su ritmo.
	if not slow_motion_active():
		Engine.time_scale = 1.0
	_hitstop_active = false


## Cámara lenta (v0.70.0): el tiempo baja a `time_scale` y vuelve poco a poco a 1 en
## `duration` segundos reales. Para el último enemigo de una pelea y los jefes.
static func slow_motion(duration: float, time_scale: float = 0.3) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or duration <= 0.0:
		return
	if _slowmo_tween and _slowmo_tween.is_valid():
		_slowmo_tween.kill()
	Engine.time_scale = time_scale
	_slowmo_tween = tree.create_tween().set_ignore_time_scale(true)
	_slowmo_tween.tween_interval(duration * 0.45)
	_slowmo_tween.tween_property(Engine, "time_scale", 1.0, duration * 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


static func slow_motion_active() -> bool:
	return _slowmo_tween != null and _slowmo_tween.is_valid() and _slowmo_tween.is_running()


## Acerca la cámara del juego un momento (IsoCamera.punch).
static func camera_punch(amount: float, hold: float = 0.35) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var camera := tree.get_first_node_in_group(&"game_camera")
	if camera and camera.has_method("punch"):
		camera.punch(amount, hold)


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
	amount = maxi(2, roundi(amount * GraphicsSettings.particle_scale()))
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
## `away`: hacia dónde sale despedido el enemigo (la flecha y su marca van en esa dirección).
static func weapon_impact(at: Vector3, family: StringName, critical: bool, body_color: Color, away: Vector3 = Vector3.ZERO) -> void:
	var extra := 1.6 if critical else 1.0
	# v1.0.1: cada familia deja su marca (antes, el mismo aro para todas). La estrella queda
	# para el crítico y para los golpes sin arma.
	if WEAPON_MARKS.has(family):
		var mark: Array = WEAPON_MARKS[family]
		impact_mark(at, mark[0], CRITICAL_MARK if critical else mark[1], float(mark[2]) * (1.25 if critical else 1.0), away)
		if critical:
			impact_flash(at, 0.9, true)
	else:
		impact_flash(at, 0.9, critical)
		impact_ring(at, Color(1.0, 0.6, 0.4, 0.9) if critical else Color(1.0, 0.98, 0.92, 0.75), 1.0 if critical else 0.65)
	match family:
		&"sword", &"greatsword":
			var heavy := family == &"greatsword"
			streaks(at, Color(1.6, 1.3, 0.6), int((7 if heavy else 5) * extra), 10.0 if heavy else 8.5, 0.7 if heavy else 0.55)
			burst(at, Color(1.5, 1.25, 0.6), int((14 if heavy else 10) * extra), 7.5 if heavy else 6.5, 0.07, 0.3, -14.0, 80.0)
			burst(at, body_color.lightened(0.3), int(6 * extra), 3.5, 0.1, 0.35, -6.0, 90.0)
			if heavy:
				# El mandoble pesa: levanta polvo a los pies del enemigo.
				poof(Ground.on(at, 0.1), Color(0.74, 0.66, 0.52), 0.42, 5, 0.38, 0.55, 0.35)
		&"dagger":
			streaks(at, Color(1.4, 1.5, 1.3), int(5 * extra), 9.5, 0.45, 0.16)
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
		streaks(at, Color(1.8, 0.6, 0.35), 6, 11.0, 0.75, 0.22, 180.0)


static func hit_sparks(at: Vector3, color: Color, critical: bool) -> void:
	burst(at, color, 18 if critical else 10, 6.0 if critical else 4.5, 0.11, 0.35, -6.0, 90.0)
	burst(at, Color(1.4, 1.3, 1.0), 6, 7.0, 0.07, 0.2, 0.0, 180.0)


# --- Números flotantes ---------------------------------------------------------

## Rectángulos (en el plano de la pantalla, en metros) donde descansan los textos vivos:
## etiqueta, centro final, medio tamaño, dueño, nacido (ms), total, color, crítico y estado.
static var _texts: Array[Dictionary] = []
## Golpes seguidos al mismo enemigo se suman en un número si caen en este tiempo (ms).
const TEXT_MERGE_MS := 220
## Media barra de vida (EnemyBarsOverlay, 66 px) más un respiro, en metros.
const TEXT_BAR_CLEAR := 0.66
const TEXT_PIXEL := 0.0065


## Texto de estado o aviso («¡Aturdido!»). Va centrado sobre `at` y, si su sitio está
## ocupado por otro texto vivo, sube hasta el primer hueco (v1.0.1).
static func floating_text(at: Vector3, text: String, color: Color, big: bool = false) -> Label3D:
	return _spawn_text(at, text, color, 80 if big else 46, 1.3 if big else 1.0, null)


## Ejes de la pantalla en el mundo: [derecha, arriba].
static func _screen_axes() -> Array[Vector3]:
	var tree := Engine.get_main_loop() as SceneTree
	var camera := tree.root.get_camera_3d() if tree and tree.root else null
	if camera == null:
		return [Vector3.RIGHT, Vector3.UP]
	return [camera.global_basis.x, camera.global_basis.y]


## ¿Hay sitio para un texto de medio tamaño `half` con centro en `center`?
static func _text_fits(center: Vector2, half: Vector2) -> bool:
	for other in _texts:
		var gap := (center - (other["at"] as Vector2)).abs()
		var room: Vector2 = half + (other["half"] as Vector2)
		if gap.x < room.x and gap.y < room.y:
			return false
	return true


static func _forget_old_texts() -> void:
	var alive: Array[Dictionary] = []
	for entry in _texts:
		if is_instance_valid(entry["label"]):
			alive.append(entry)
	_texts = alive


## Con `owner` (un enemigo) el número sale a los lados de su barra, alternando carriles;
## sin él, centrado. Los sitios se reparten por dónde acaba cada texto, no por dónde nace.
static func _spawn_text(at: Vector3, text: String, color: Color, font_size: int, peak: float, owner: Object) -> Label3D:
	_forget_old_texts()
	var axes := _screen_axes()
	var em := font_size * TEXT_PIXEL * peak
	var half := Vector2(maxf(text.length() * 0.29, 0.4) * em, em * 0.42)
	var rise := 0.75 if owner else 1.0
	var base := Vector2(at.dot(axes[0]), at.dot(axes[1]) + rise * axes[1].y)
	var offset := Vector2.ZERO
	for step in 10:
		if owner:
			var side := 1.0 if step % 2 == 0 else -1.0
			offset = Vector2(side * (TEXT_BAR_CLEAR + half.x), (step / 2) * half.y * 2.0)
		else:
			offset = Vector2(0.0, step * half.y)
		if _text_fits(base + offset, half):
			break
	var label := _make_text(text, color, font_size)
	var from := at + axes[0] * offset.x + axes[1] * offset.y
	if not _spawn(label, from):
		return null
	_texts.append({"label": label, "at": base + offset, "half": half, "owner": owner.get_instance_id() if owner else 0,
		"born": Time.get_ticks_msec(), "total": 0, "color": color, "critical": false, "status": false})
	_animate_text(label, peak, from.y + rise)
	return label


static func _make_text(text: String, color: Color, font_size: int) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = UiStyle.font()
	label.font_size = font_size
	label.outline_size = 22
	label.modulate = color
	label.outline_modulate = UiStyle.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = TEXT_PIXEL
	label.render_priority = 20
	label.outline_render_priority = 19
	return label


static func _animate_text(label: Label3D, peak: float, top: float) -> void:
	label.scale = Vector3.ONE * 0.4
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "scale", Vector3.ONE * peak, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", top, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.25).set_delay(0.45)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.25).set_delay(0.45)
	tween.chain().tween_callback(label.queue_free)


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
static func damage_number(at: Vector3, amount: int, critical: bool, color: Color = Color(1, 1, 1), kind: int = -1, owner: Object = null) -> void:
	if not GameSettings.damage_numbers:
		return
	if kind < 0:
		kind = Hit.CRITICAL if critical else -1
	var is_critical := kind == Hit.CRITICAL
	if kind >= 0:
		color = HIT_COLORS[kind]
	# Una ráfaga (dagas, remolino) se lee como un número que crece, no como un montón.
	if owner:
		_forget_old_texts()
		for i in range(_texts.size() - 1, -1, -1):
			var entry := _texts[i]
			if entry["owner"] != owner.get_instance_id() or Time.get_ticks_msec() - int(entry["born"]) > TEXT_MERGE_MS:
				continue
			# Los estados (veneno, quemadura) llevan su color y suman aparte.
			if entry["color"] != color and not (is_critical or entry["critical"]):
				continue
			if (kind < 0 and color != Color.WHITE) != bool(entry["status"]):
				continue
			amount += int(entry["total"])
			is_critical = is_critical or bool(entry["critical"])
			(entry["label"] as Label3D).queue_free()
			_texts.remove_at(i)
			break
	if is_critical:
		color = HIT_COLORS[Hit.CRITICAL]
	var label := _spawn_text(at, ("%d!" if is_critical else "%d") % amount, color, 76 if is_critical else 58, 1.25 if is_critical else 1.0, owner)
	if label == null:
		return
	var mine := _texts[-1]
	mine["total"] = amount
	mine["critical"] = is_critical
	mine["status"] = kind < 0 and color != Color.WHITE and not is_critical
	if is_critical:
		_add_bolt(label, (mine["half"] as Vector2).x / 1.25)


## Rayo amarillo junto al número crítico: zigzag plano, siempre de cara a la cámara.
static func _add_bolt(label: Label3D, half_width: float) -> void:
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
	bolt.position = Vector3(-half_width - 0.14, 0.04, 0)
	bolt.scale = Vector3.ONE * 0.6
	label.add_child(bolt)


# --- Tajo del arma ---------------------------------------------------------------

const SLASH_SHADER := preload("res://shaders/slash.gdshader")
## Duración del tajo (s): la cabeza recorre el arco y la cola la sigue hasta borrarlo.
const SLASH_TIME := 0.32
## Inclinación del plano del tajo (rad): de lado se veía plano desde la cámara alta.
const SLASH_TILT := 0.3

## Media luna que se dibuja al paso de la hoja (v0.66.0, shaders/slash.gdshader): filo
## blanco en la cabeza, cuerpo del color del arma y una cola que se apaga. Antes era una
## media luna lisa que giraba un poco y se quedaba quieta desvaneciéndose.
## `from_left`: barre al revés (golpes con la mano izquierda). `tilt`: inclinación del
## plano (-1…1, en SLASH_TILT): cada golpe de la serie cae con otro ángulo.
static func slash(origin: Vector3, direction: Vector3, radius: float, arc_degrees: float, color: Color, from_left: bool = false, tilt: float = 0.0, heavy: bool = false) -> void:
	var arc := snappedf(clampf(arc_degrees, 40.0, 360.0), 10.0)
	if not _slash_meshes.has(arc):
		_slash_meshes[arc] = _build_slash_mesh(arc)
	if _slash_material == null:
		_slash_material = ShaderMaterial.new()
		_slash_material.shader = SLASH_SHADER
	var pivot := Node3D.new()
	pivot.name = "Slash"
	if not _spawn(pivot, origin + Vector3(0, 0.8, 0)):
		return
	pivot.rotation.y = atan2(direction.x, direction.z)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _slash_meshes[arc]
	mesh.material_override = _slash_material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.rotation.z = SLASH_TILT * tilt
	var size := radius * (1.0 if heavy else 0.92)
	mesh.scale = Vector3(-size if from_left else size, 1.0, size)
	mesh.set_instance_shader_parameter(&"tint", color)
	mesh.set_instance_shader_parameter(&"tail", 0.85 if heavy else 0.7)
	mesh.set_instance_shader_parameter(&"progress", 0.15)
	pivot.add_child(mesh)
	var time := SLASH_TIME * (1.25 if heavy else 1.0)
	var tween := pivot.create_tween()
	tween.tween_method(func(value: float) -> void: mesh.set_instance_shader_parameter(&"progress", value), 0.15, 1.8, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(pivot.queue_free)


## Arco plano en XZ centrado en +Z, de radio 1: UV.x a lo largo (0 a la derecha del
## héroe, 1 a la izquierda), UV.y de dentro (0) a fuera (1).
static func _build_slash_mesh(arc_degrees: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := clampi(int(arc_degrees / 8.0), 10, 40)
	var half := deg_to_rad(arc_degrees) * 0.5
	for i in segments:
		var corners: Array = []
		for k in 2:
			var t := float(i + k) / segments
			var angle := lerpf(-half, half, t)
			# Más ancho en el centro del arco, fino en las puntas.
			var inner := 1.0 - 0.5 * sin(t * PI) - 0.08
			corners.append([Vector3(sin(angle) * inner, 0, cos(angle) * inner), Vector2(t, 0.0)])
			corners.append([Vector3(sin(angle), 0, cos(angle)), Vector2(t, 1.0)])
		for index in [0, 1, 3, 0, 3, 2]:
			tool.set_uv(corners[index][1])
			tool.add_vertex(corners[index][0])
	return tool.commit()


## Destello del impacto (v0.66.0): una estrella plana que salta y se encoge en el punto
## del golpe, mirando a la cámara. Más grande y caliente en los críticos.
static func impact_flash(at: Vector3, size: float = 0.9, critical: bool = false) -> void:
	if _flash_mesh == null:
		_flash_mesh = _build_star_mesh()
		_flash_material = StandardMaterial3D.new()
		_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_flash_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_flash_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_flash_material.vertex_color_use_as_albedo = true
		_flash_material.no_depth_test = true
		_flash_material.albedo_color = Color(1.6, 1.6, 1.6)
	var flash := MeshInstance3D.new()
	flash.name = "ImpactFlash"
	flash.mesh = _flash_mesh
	flash.material_override = _flash_material
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _spawn(flash, at):
		return
	var big := size * (1.5 if critical else 1.0)
	flash.scale = Vector3.ONE * big * 0.35
	var turn := randf() * TAU
	flash.rotation.z = turn
	var tween := flash.create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "scale", Vector3.ONE * big, 0.05).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(flash, "transparency", 1.0, 0.13).set_delay(0.04)
	tween.tween_property(flash, "rotation:z", turn + 0.4, 0.17)
	tween.chain().tween_callback(flash.queue_free)


## Estrella de cuatro puntas largas y cuatro cortas, blanca en el centro.
static func _build_star_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := 8
	for i in points:
		var a0 := TAU * i / points
		var a1 := TAU * (i + 0.5) / points
		var a2 := TAU * (i + 1) / points
		var long_ray := 0.5 if i % 2 == 0 else 0.26
		var next_ray := 0.5 if (i + 1) % 2 == 0 else 0.26
		var tip := Vector3(cos(a0), sin(a0), 0) * long_ray
		var valley := Vector3(cos(a1), sin(a1), 0) * 0.08
		var tip2 := Vector3(cos(a2), sin(a2), 0) * next_ray
		for vertex: Array in [[Vector3.ZERO, 1.0], [tip, 0.0], [valley, 0.35], [Vector3.ZERO, 1.0], [valley, 0.35], [tip2, 0.0]]:
			tool.set_color(Color(1.0, 0.95, 0.8, vertex[1]))
			tool.add_vertex(vertex[0])
	return tool.commit()


# --- Marcadores en el suelo ----------------------------------------------------

## Crea (sin añadir a la escena) un marcador de suelo con el shader compartido.
## `style` (v1.0.1): qué dice la marca. Cada una tiene su forma, no sólo su color, para que
## «sal de aquí» no se confunda con un aura ni con el enemigo elegido.
enum Marker {
	AREA,  ## Ondas y zonas del héroe: aro liso.
	DANGER,  ## Va a caer un golpe: aro grueso con filo de tinta, muescas y relleno que crece.
	TARGET,  ## Enemigo elegido: cuatro arcos.
	AURA,  ## Élite: aro fino de trazos que gira.
}


## Un material por estilo (no un parámetro por instancia: son marcas que están mucho rato
## en pantalla y en algunas GPU de Android llegaban mal, v0.83.0).
static func marker_material(style: Marker) -> ShaderMaterial:
	if not _marker_materials.has(style):
		var material := ShaderMaterial.new()
		material.shader = MARKER_SHADER
		material.set_shader_parameter(&"style", int(style))
		_marker_materials[style] = material
	return _marker_materials[style]


static func create_ground_marker(radius: float, color: Color, style: Marker = Marker.AREA) -> MeshInstance3D:
	if _marker_mesh == null:
		_marker_mesh = PlaneMesh.new()
		_marker_mesh.size = Vector2(2, 2)
	var marker := MeshInstance3D.new()
	marker.mesh = _marker_mesh
	marker.material_override = marker_material(style)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.scale = Vector3(radius, 1, radius)
	marker.set_instance_shader_parameter(&"tint", color)
	marker.set_instance_shader_parameter(&"fill", 0.0)
	return marker


## Disparo cargado (v0.89.0): franja luminosa a lo largo de la trayectoria, en el suelo,
## que nace ancha y se estrecha y apaga; se lee aunque el proyectil vaya muy deprisa.
static var _tracer_mesh: PlaneMesh
static var _tracer_material: StandardMaterial3D


static func _tracer_assets() -> void:
	if _tracer_mesh == null:
		_tracer_mesh = PlaneMesh.new()
		_tracer_mesh.size = Vector2(1, 1)
		_tracer_material = StandardMaterial3D.new()
		_tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_tracer_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_tracer_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED


## Franja recta en el suelo de `origin` hacia `direction` (aviso de disparo cargado). Se
## devuelve para que quien la crea la ajuste (`albedo_color`) y la quite.
static func aim_strip(origin: Vector3, direction: Vector3, length: float, width: float, color: Color) -> MeshInstance3D:
	_tracer_assets()
	var flat := Vector3(direction.x, 0, direction.z).normalized()
	var strip := MeshInstance3D.new()
	strip.name = "AimStrip"
	strip.mesh = _tracer_mesh
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := _tracer_material.duplicate() as StandardMaterial3D
	material.albedo_color = color
	strip.material_override = material
	strip.top_level = true
	if not _spawn(strip, origin):
		return null
	strip.global_transform = Transform3D(Basis.looking_at(-flat, Vector3.UP) * Basis.from_scale(Vector3(width, 1, length)), Vector3(origin.x, origin.y + 0.05, origin.z) + flat * length * 0.5)
	return strip


static func tracer(origin: Vector3, direction: Vector3, length: float, color: Color, width: float = 0.5, duration: float = 0.5) -> void:
	_tracer_assets()
	var flat := Vector3(direction.x, 0, direction.z).normalized()
	if flat == Vector3.ZERO:
		return
	var pivot := Node3D.new()
	pivot.name = "Tracer"
	if not _spawn(pivot, Vector3(origin.x, origin.y + 0.06, origin.z)):
		return
	pivot.basis = Basis.looking_at(-flat, Vector3.UP)
	# Núcleo claro y halo del color, dos franjas.
	for layer in 2:
		var strip := MeshInstance3D.new()
		strip.mesh = _tracer_mesh
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tint := color if layer == 0 else color.lerp(Color.WHITE, 0.7)
		var w := width if layer == 0 else width * 0.35
		strip.position = Vector3(0, 0.01 * layer, length * 0.5)
		strip.scale = Vector3(w, 1, length)
		# Material propio: cada franja se apaga por su cuenta (habilidad, pocas a la vez).
		var material := _tracer_material.duplicate() as StandardMaterial3D
		material.albedo_color = Color(tint, 0.75 if layer == 0 else 0.95)
		strip.material_override = material
		pivot.add_child(strip)
		var tween := strip.create_tween()
		tween.set_parallel(true)
		tween.tween_property(strip, "scale:x", w * 0.15, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(strip.material_override, "albedo_color:a", 0.0, duration).set_ease(Tween.EASE_IN)
	var done := pivot.create_tween()
	done.tween_interval(duration + 0.02)
	done.tween_callback(pivot.queue_free)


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
	if not _spawn(root, Ground.on(at, 0.02)):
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


## Marca de una baja (v0.95.0): una mancha oscura y suave en el suelo que se borra
## despacio. Sustituye al charco del color del cuerpo en todo lo que no es líquido.
static func scorch(at: Vector3, radius: float, linger: float = 1.4) -> void:
	var mark := ToonMaterials.make_blob_shadow(radius * 0.4)
	var material := (mark.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	material.albedo_color = Color(0.75, 0.6, 0.45, 1.0)
	mark.material_override = material
	if not _spawn(mark, Ground.on(at, 0.03)):
		return
	var tween := mark.create_tween()
	tween.tween_property(mark, "scale", Vector3(radius, 1, radius), 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_interval(linger)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.8)
	tween.tween_callback(mark.queue_free)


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
	var ground := Ground.on(at, 0.0)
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


static var _pillar_mesh: CylinderMesh
static var _pillar_material: ShaderMaterial


static func pillar_material() -> ShaderMaterial:
	if _pillar_material == null:
		_pillar_material = ShaderMaterial.new()
		_pillar_material.shader = preload("res://shaders/light_pillar.gdshader")
	return _pillar_material


## v1.0.1: se deshace hacia arriba y tiene núcleo claro y borde de color. Antes era un
## cilindro aditivo liso: salía quemado y con el canto de arriba cortado, como un vaso.
static func _light_pillar(at: Vector3, color: Color) -> void:
	if _pillar_mesh == null:
		_pillar_mesh = CylinderMesh.new()
		_pillar_mesh.top_radius = 0.75
		_pillar_mesh.bottom_radius = 1.0
		_pillar_mesh.height = 1.0
		_pillar_mesh.radial_segments = 20
		_pillar_mesh.rings = 1
		_pillar_mesh.cap_top = false
		_pillar_mesh.cap_bottom = false
	var pillar := MeshInstance3D.new()
	pillar.name = "LightPillar"
	pillar.mesh = _pillar_mesh
	pillar.material_override = pillar_material()
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pillar.set_instance_shader_parameter(&"tint", color)
	pillar.set_instance_shader_parameter(&"strength", 1.0)
	if not _spawn(pillar, at + Vector3(0, 2.3, 0)):
		return
	pillar.scale = Vector3(0.3, 4.6, 0.3)
	var tween := pillar.create_tween().set_parallel(true)
	tween.tween_property(pillar, "scale", Vector3(1.05, 4.6, 1.05), 0.36).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(value: float) -> void:
		pillar.set_instance_shader_parameter(&"strength", value), 1.0, 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(pillar.queue_free)


## Charco de Penumbra del que sale un enemigo (v0.70.0): se abre, suelta jirones
## violeta oscuro hacia arriba y se cierra.
static func penumbra_pool(at: Vector3, radius: float) -> void:
	var marker := create_ground_marker(0.2, Color(0.16, 0.08, 0.26, 0.85))
	if not _spawn(marker, at + Vector3(0, 0.04, 0)):
		return
	var tween := marker.create_tween()
	marker.set_instance_shader_parameter(&"fill", 1.0)
	tween.tween_property(marker, "scale", Vector3(radius, 1.0, radius), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.45)
	tween.tween_property(marker, "scale", Vector3(0.01, 1.0, 0.01), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(marker.queue_free)
	burst(at + Vector3(0, 0.1, 0), Color(0.34, 0.2, 0.5), 14, 2.6, 0.18, 0.7, 2.0, 25.0)


static func spawn_puff(at: Vector3) -> void:
	burst(at + Vector3(0, 0.2, 0), Color(0.75, 0.6, 1.0), 16, 3.0, 0.18, 0.6, 1.0, 180.0)
	shockwave(at, Color(0.7, 0.5, 1.0, 0.8), 1.6, 0.45)


static func level_up(at: Vector3) -> void:
	# v1.0.1: junto al héroe (4 m tapaban a los enemigos en plena pelea).
	shockwave(at, Color(1.0, 0.85, 0.3, 0.95), 2.3, 0.5)
	light_pillar(at, Color(1.0, 0.82, 0.35))
	burst(at + Vector3(0, 0.5, 0), Color(1.5, 1.25, 0.5), 28, 6.0, 0.12, 0.9, 2.0, 35.0)
	shake(0.35)


# --- Muerte y botín (v0.67.0) ----------------------------------------------------

static var _orb_mesh: SphereMesh
static var _coin_mesh: CylinderMesh

## La chispa que vuelve: al caer un apagado, una motita de luz sube girando, deja motas
## y se deshace arriba con un destello (los apagados recuperan su luz, docs/STORY.md).
static func spirit_release(at: Vector3, color: Color = Color(1.0, 0.92, 0.6)) -> void:
	if _orb_mesh == null:
		_orb_mesh = SphereMesh.new()
		_orb_mesh.radius = 1.0
		_orb_mesh.height = 2.0
		_orb_mesh.radial_segments = 10
		_orb_mesh.rings = 5
	var orb := MeshInstance3D.new()
	orb.name = "Spirit"
	orb.mesh = _orb_mesh
	orb.material_override = ToonMaterials.unshaded(Color(color.r * 1.6, color.g * 1.6, color.b * 1.6), true, true)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _spawn(orb, at):
		return
	orb.scale = Vector3.ONE * 0.05
	var start := at
	var turn := randf() * TAU
	var tween := orb.create_tween()
	tween.tween_property(orb, "scale", Vector3.ONE * 0.2, 0.12).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(func(t: float) -> void:
		var swirl := Vector3(cos(turn + t * 9.0), 0, sin(turn + t * 9.0)) * 0.28 * (1.0 - t)
		orb.global_position = start + swirl + Vector3(0, t * 1.7, 0), 0.0, 1.0, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		burst(orb.global_position, Color(color.r * 1.5, color.g * 1.5, color.b * 1.5), 8, 1.6, 0.07, 0.45, -1.0, 180.0)
		impact_flash(orb.global_position, 0.6)
		orb.queue_free())
	# Motas que deja al subir.
	var tree := Engine.get_main_loop() as SceneTree
	for i in 3:
		var delay := 0.12 + i * 0.16
		var orb_ref: WeakRef = weakref(orb)
		tree.create_timer(delay).timeout.connect(func() -> void:
			var alive := orb_ref.get_ref() as Node3D
			if alive and alive.is_inside_tree():
				burst(alive.global_position, Color(color.r * 1.3, color.g * 1.3, color.b * 1.3), 2, 0.5, 0.06, 0.4, 0.5, 180.0))


## Monedas que saltan del enemigo y vuelan al héroe (oro del botín). Sólo es efecto:
## el oro ya se ha sumado.
static func coin_burst(at: Vector3, target: Node3D, count: int) -> void:
	if target == null:
		return
	if _coin_mesh == null:
		_coin_mesh = CylinderMesh.new()
		_coin_mesh.top_radius = 1.0
		_coin_mesh.bottom_radius = 1.0
		_coin_mesh.height = 0.25
		_coin_mesh.radial_segments = 10
		_coin_mesh.rings = 1
	var target_ref: WeakRef = weakref(target)
	var gold := ToonMaterials.toon(Color(1.0, 0.8, 0.28), 0.4, true, Color(1.0, 0.7, 0.2), 0.35, 0.6)
	for i in count:
		var coin := MeshInstance3D.new()
		coin.name = "Coin"
		coin.mesh = _coin_mesh
		coin.material_override = gold
		coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var start := at + Vector3(0, 0.6, 0)
		if not _spawn(coin, start):
			return
		coin.scale = Vector3.ONE * 0.16
		coin.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		var angle := TAU * i / count + randf_range(-0.4, 0.4)
		var pop := start + Vector3(cos(angle), 0, sin(angle)) * randf_range(0.5, 1.0) + Vector3(0, randf_range(0.6, 1.1), 0)
		var wait := randf_range(0.0, 0.12)
		var tween := coin.create_tween()
		tween.tween_interval(wait)
		tween.tween_property(coin, "global_position", pop, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(coin, "rotation:y", coin.rotation.y + TAU, 0.6)
		tween.tween_interval(0.1)
		# Vuela al héroe (se recalcula cada fotograma: el héroe se mueve).
		tween.tween_method(func(t: float) -> void:
			var hero := target_ref.get_ref() as Node3D
			if hero == null or not hero.is_inside_tree():
				return
			var goal := hero.global_position + Vector3(0, 1.0, 0)
			coin.global_position = pop.lerp(goal, t * t) + Vector3(0, sin(t * PI) * 0.5, 0)
			coin.scale = Vector3.ONE * lerpf(0.16, 0.07, t), 0.0, 1.0, 0.32)
		tween.tween_callback(func() -> void:
			var hero := target_ref.get_ref() as Node3D
			if i == 0 and hero and hero.is_inside_tree():
				burst(hero.global_position + Vector3(0, 1.0, 0), Color(1.6, 1.3, 0.5), 5, 1.4, 0.07, 0.3, 0.0, 180.0)
			coin.queue_free())


# --- Ronda de efectos v1.0: chispas con estela, aro de impacto, nubes y golpes de jefe ---

static var _streak_mesh: BoxMesh
static var _ring_mesh: ArrayMesh
static var _ring_materials: Dictionary = {}
static var _puff_mesh: ArrayMesh


## Chispas alargadas que siguen su trayectoria (v1.0): cada una es una astilla fina
## alineada con su velocidad, así que se leen como trazos de luz y no como motas. Mismo
## material sin luz que burst().
static func streaks(at: Vector3, color: Color, amount: int = 8, speed: float = 9.0, length: float = 0.55, lifetime: float = 0.22, spread: float = 80.0) -> void:
	if _particle_mesh == null:
		burst_assets()
	if _streak_mesh == null:
		_streak_mesh = BoxMesh.new()
		_streak_mesh.size = Vector3(0.07, 1.0, 0.07)
	amount = maxi(2, roundi(amount * GraphicsSettings.particle_scale()))
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = amount
	particles.lifetime = lifetime
	particles.mesh = _streak_mesh
	particles.material_override = _particle_material
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.particle_flag_align_y = true
	particles.direction = Vector3.UP
	particles.spread = spread
	particles.initial_velocity_min = speed * 0.55
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0, -9.0, 0)
	particles.damping_min = speed * 0.8
	particles.damping_max = speed * 1.4
	particles.scale_amount_min = length * 0.6
	particles.scale_amount_max = length
	particles.scale_amount_curve = _shrink_curve
	particles.color = color
	if _spawn(particles, at):
		particles.emitting = true
		particles.finished.connect(particles.queue_free)


## Aro que se abre en el punto del golpe, de cara a la cámara (v1.0). Marca el instante
## del impacto con un borde limpio; la estrella del destello va dentro.
static func impact_ring(at: Vector3, color: Color, size: float = 0.6, duration: float = 0.12) -> void:
	if _ring_mesh == null:
		_ring_mesh = _build_ring_mesh(0.88)
	var key := color.to_html()
	if not _ring_materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.no_depth_test = true
		material.albedo_color = color
		material.render_priority = 2
		_ring_materials[key] = material
	var ring := MeshInstance3D.new()
	ring.name = "ImpactRing"
	ring.mesh = _ring_mesh
	ring.material_override = _ring_materials[key]
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _spawn(ring, at):
		return
	ring.scale = Vector3.ONE * size * 0.35
	var tween := ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3.ONE * size, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(ring, "transparency", 1.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(ring.queue_free)


## Marca del golpe según el arma (v1.0.1, shaders/impact_mark.gdshader).
enum Mark { CUT, CLEAVE, STABS, PIERCE, RUNE }
## Familia → [marca, color, medio tamaño en metros].
const WEAPON_MARKS := {
	&"sword": [Mark.CUT, Color(0.42, 0.78, 1.0), 0.85],
	&"greatsword": [Mark.CLEAVE, Color(1.0, 0.56, 0.16), 1.15],
	&"dagger": [Mark.STABS, Color(0.72, 0.42, 1.0), 0.8],
	&"bow": [Mark.PIERCE, Color(1.0, 0.76, 0.25), 0.85],
	&"staff": [Mark.RUNE, Color(0.45, 0.45, 1.0), 0.75],
}
const CRITICAL_MARK := Color(1.0, 0.26, 0.16)
const MARK_TIME := 0.24
static var _mark_materials: Dictionary = {}
static var _mark_mesh: QuadMesh
static var _mark_side := 1.0


static func mark_material(mark: Mark) -> ShaderMaterial:
	if not _mark_materials.has(mark):
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/impact_mark.gdshader")
		material.set_shader_parameter(&"style", int(mark))
		material.render_priority = 2
		_mark_materials[mark] = material
	return _mark_materials[mark]


static func impact_mark(at: Vector3, mark: Mark, color: Color, size: float, away: Vector3 = Vector3.ZERO) -> void:
	if _mark_mesh == null:
		_mark_mesh = QuadMesh.new()
		_mark_mesh.size = Vector2(2, 2)
	var quad := MeshInstance3D.new()
	quad.name = "ImpactMark"
	quad.mesh = _mark_mesh
	quad.material_override = mark_material(mark)
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _spawn(quad, at):
		return
	quad.scale = Vector3.ONE * size
	# Los filos alternan el lado de la diagonal; la flecha apunta hacia donde va.
	var turn := 0.0
	if mark == Mark.PIERCE:
		var axes := _screen_axes()
		turn = atan2(away.dot(axes[1]), away.dot(axes[0]))
	elif mark != Mark.RUNE:
		_mark_side = -_mark_side
		turn = _mark_side * randf_range(0.45, 0.75)
	quad.set_instance_shader_parameter(&"tint", color)
	quad.set_instance_shader_parameter(&"turn", turn)
	quad.set_instance_shader_parameter(&"progress", 0.0)
	var tween := quad.create_tween()
	tween.tween_method(func(value: float) -> void:
		quad.set_instance_shader_parameter(&"progress", value), 0.12, 1.0, MARK_TIME)
	tween.tween_callback(quad.queue_free)


## Corona plana de radio 1 (por dentro, `inner`), 20 segmentos.
static func _build_ring_mesh(inner: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS := 20
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		var b := TAU * (i + 1) / SEGMENTS
		var outer_a := Vector3(cos(a), sin(a), 0)
		var outer_b := Vector3(cos(b), sin(b), 0)
		for v: Vector3 in [outer_a * inner, outer_a, outer_b, outer_a * inner, outer_b, outer_b * inner]:
			tool.add_vertex(v)
	return tool.commit()


## Nube de tres lóbulos (v1.0.1): una bola sola se leía como una piedra lisa.
static func _build_puff_mesh() -> ArrayMesh:
	var lobe := SphereMesh.new()
	lobe.radius = 1.0
	lobe.height = 2.0
	lobe.radial_segments = 8
	lobe.rings = 4
	var tool := SurfaceTool.new()
	for part: Array in [[Vector3(0, 0.12, 0), 0.74], [Vector3(0.62, -0.1, 0.2), 0.5], [Vector3(-0.5, -0.12, 0.36), 0.56]]:
		tool.append_from(lobe, 0, Transform3D(Basis.from_scale(Vector3.ONE * float(part[1])), part[0]))
	return tool.commit()


## Nubecillas de dibujo animado (v1.0): bolas que se hinchan deprisa, se abren y suben un
## poco y se encogen hasta desaparecer (sin transparencia: se leen igual sobre cualquier
## suelo). Todas en una sola MultiMesh: una llamada de dibujo para todas.
## `outward`: cuánto se abren desde el centro; `ring`: radio del anillo donde nacen (las
## de un golpe contra el suelo, en corona).
static var _puff_materials: Dictionary = {}


## Material de las nubecillas: el toon de Godot (el de ToonMaterials no se dibuja bien
## instanciado), en dos tonos y sin brillo, para que casen con el resto.
static func _puff_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _puff_materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		# Dos tonos (v1.0.1): el de cada bola va en su instancia.
		material.vertex_color_use_as_albedo = true
		material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		material.rim_enabled = true
		material.rim = 0.25
		material.rim_tint = 0.3
		_puff_materials[key] = material
	return _puff_materials[key]


static func poof(at: Vector3, color: Color, radius: float = 0.6, count: int = 6, life: float = 0.5, outward: float = 0.6, ring: float = 0.0) -> void:
	if _puff_mesh == null:
		_puff_mesh = _build_puff_mesh()
	count = maxi(2, roundi(count * GraphicsSettings.particle_scale()))
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _puff_mesh
	multimesh.instance_count = count
	var cloud := MultiMeshInstance3D.new()
	cloud.name = "Poof"
	cloud.multimesh = multimesh
	cloud.material_override = _puff_material(color)
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _spawn(cloud, at):
		return
	# Cada nube: [inicio, final, tamaño, duración] en coordenadas del nodo.
	var puffs: Array = []
	var longest := 0.0
	for i in count:
		var angle := TAU * (float(i) + randf_range(-0.3, 0.3)) / count
		var dir := Vector3(cos(angle), 0, sin(angle))
		var start := dir * ring * randf_range(0.85, 1.1)
		var end := start + dir * outward * randf_range(0.7, 1.2) + Vector3(0, radius * randf_range(0.3, 0.7), 0)
		var stay := life * randf_range(0.8, 1.15)
		longest = maxf(longest, stay)
		# Unas grandes y claras y otras pequeñas y en sombra: una nube, no una fila de bolas.
		var small := i % 2 == 1
		puffs.append([start, end, radius * (randf_range(0.26, 0.38) if small else randf_range(0.48, 0.66)), stay, randf() * TAU])
		multimesh.set_instance_color(i, Color(0.78, 0.76, 0.8) if small else Color.WHITE)
	# Extiende la caja de visibilidad a todo el recorrido (si no, se recorta al moverse).
	multimesh.custom_aabb = AABB(Vector3(-1, -0.5, -1) * (ring + outward * 1.3 + radius), Vector3(2, 1, 2) * (ring + outward * 1.3 + radius) + Vector3(0, radius * 2.0, 0))
	var place := func(time: float) -> void:
		for i in puffs.size():
			var puff: Array = puffs[i]
			var t := clampf(time / float(puff[3]), 0.0, 1.0)
			var travel := 1.0 - pow(1.0 - t, 3.0)
			var size: float
			if t < 0.25:
				# Se hincha con un poco de rebote.
				var g := t / 0.25
				size = lerpf(0.2, 1.0, 1.0 + 2.7 * pow(g - 1.0, 3.0) + 1.7 * pow(g - 1.0, 2.0))
			else:
				var k := (t - 0.25) / 0.75
				size = 1.0 - k * k
			var scale := maxf(size, 0.001) * float(puff[2])
			multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(puff[4])).scaled(Vector3(scale, scale * 0.8, scale)), (puff[0] as Vector3).lerp(puff[1], travel)))
	place.call(0.0)
	var tween := cloud.create_tween()
	tween.tween_method(place, 0.0, longest, longest)
	tween.tween_callback(cloud.queue_free)


## Golpe de un jefe contra el suelo (v1.0): caída del Draco, pisotón del Ciervo, la Raíz
## al brotar. Antes usaban ground_slam, el del Salto del Juicio del héroe, con su columna
## de luz dorada: en un jefe se leía como magia del héroe y tapaba el aviso siguiente.
## Ahora: onda clara, corona de polvo, piedras que saltan y la tierra marcada.
static func boss_impact(at: Vector3, radius: float, dust: Color = Color(0.6, 0.54, 0.46)) -> void:
	var ground := Ground.on(at, 0.0)
	shockwave(ground, Color(1.0, 0.96, 0.88, 0.95), radius * 1.05, 0.3)
	shockwave(ground, Color(dust.r, dust.g, dust.b, 0.8), radius * 0.8, 0.5)
	# Corona de polvo en el borde que se abre hacia fuera, y un poco en el centro.
	var puff := clampf(radius * 0.28, 0.45, 0.85)
	poof(ground + Vector3(0, 0.15, 0), dust, puff * 1.15, 8, 0.5, radius * 0.4, radius * 0.7)
	poof(ground + Vector3(0, 0.15, 0), dust.lightened(0.1), puff * 0.8, 3, 0.4, radius * 0.2, radius * 0.25)
	droplets(ground + Vector3(0, 0.3, 0), Color(0.5, 0.45, 0.4), 7, 5.5)
	streaks(ground + Vector3(0, 0.2, 0), dust.lightened(0.2), 12, 8.0, 0.45, 0.25, 70.0)
	splat(ground, Color(0.3, 0.26, 0.22), radius * 0.4, 1.4)
