extends SceneTree
## Iconos de las armas sacados de sus modelos 3D (v0.70.0): cada variante del catálogo se
## monta como en el héroe, se separa de la mano y se fotografía sola, con fondo
## transparente, en `assets/icons/weapons/<variant_id>.png` (128 px). ItemIcon los usa si
## el arma no trae su propio `icon`.
##
##   Godot --path . -s res://tools/preview/render_weapon_icons.gd [-- <variant_id>]
##
## Sin --headless (no dibujaría). Después, `Godot --headless --path . --import` para que
## el juego los vea. Hay que repetirlo al añadir o cambiar un arma.
##
## Pose: el eje más largo de cada pieza va en diagonal (empuñadura abajo a la izquierda,
## punta arriba a la derecha) y su cara más ancha mira a la cámara. Una segunda pieza
## (escudo, la otra daga) va detrás: cruzada si es alargada, abajo a la izquierda si es
## redonda.

const OUT := "res://assets/icons/weapons"
const RENDER := 256
const SIZE := 128
## Giro sobre el propio eje largo, para que se vea algo de volumen.
const TWIST := 0.35

var _viewport: SubViewport
var _camera: Camera3D
var _stage: Node3D


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _run() -> void:
	_build_studio()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var only := OS.get_cmdline_user_args()
	for weapon in WeaponCatalog.get_default().weapons:
		if weapon == null or (not only.is_empty() and not only.has(String(weapon.variant_id))):
			continue
		await _shoot(weapon)
	quit()


func _shoot(weapon: WeaponData) -> void:
	var model := HeroModel.new()
	_stage.add_child(model)
	model.set_weapon_visual(WeaponInstance.create(weapon, 0))
	for _i in 3:
		await _frame()
	var pieces: Array[Node3D] = []
	for pivot: Node3D in [model.sword, model.offhand]:
		if not pivot.find_children("*", "MeshInstance3D", true, false).is_empty():
			pieces.append(pivot)
	# Fuera del héroe: cada pieza a la escena, con su pose de icono.
	var holder := Node3D.new()
	_stage.add_child(holder)
	for i in pieces.size():
		var pivot := pieces[i]
		var shape := _shape(pivot)
		pivot.get_parent().remove_child(pivot)
		holder.add_child(pivot)
		pivot.transform = _pose(shape, i)
	model.queue_free()
	for _i in 2:
		await _frame()
	var box := _world_bounds(holder)
	var center := box.get_center()
	_camera.size = maxf(box.size.x, box.size.y) * 1.12
	_camera.position = Vector3(center.x, center.y, center.z + 20.0)
	_camera.look_at(center, Vector3.UP)
	for _i in 6:
		await _frame()
	var image := _viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	var path := "%s/%s.png" % [OUT, weapon.variant_id]
	image.save_png(ProjectSettings.globalize_path(path))
	print("OK  %s (%d piezas)" % [path, pieces.size()])
	holder.queue_free()
	await _frame()


## Pose de icono de la pieza `index` (0 = la principal) según su forma: ejes principales
## de sus vértices (no de la caja: algunas piezas van giradas dentro de su pivote).
func _pose(shape: Dictionary, index: int) -> Transform3D:
	var long_axis: Vector3 = shape.axes[0]
	var thin_axis: Vector3 = shape.axes[2]
	var spans: Vector3 = shape.spans
	# La punta: hacia donde queda el grueso de la pieza desde la empuñadura (el origen).
	if (shape.center as Vector3).dot(long_axis) < 0.0:
		long_axis = -long_axis
	# La cara (lo contrario del agarre, que está en el origen) hacia la cámara: el escudo
	# enseña su emblema y no las correas.
	if (shape.center as Vector3).dot(thin_axis) < 0.0:
		thin_axis = -thin_axis
	var round_piece := spans.x < spans.y * 1.6
	var diagonal := Vector3(1, 1, 0).normalized()
	if index > 0 and not round_piece:
		diagonal = Vector3(-1, 1, 0).normalized()
	var from := Basis(long_axis, thin_axis, long_axis.cross(thin_axis))
	var to := Basis(diagonal, Vector3.BACK, diagonal.cross(Vector3.BACK))
	var rotation := (to * from.inverse()).orthonormalized()
	rotation = Basis(diagonal, TWIST) * rotation
	var transform := Transform3D(rotation, -(rotation * (shape.center as Vector3)))
	if index > 0:
		if round_piece:
			transform.origin += Vector3(-0.32, -0.3, -0.6) * maxf(spans.x, 0.4)
		else:
			transform.origin += Vector3(0, 0, -0.3)
	return transform


## Forma de una pieza en el espacio de su pivote: centro, ejes principales (de más largo a
## más fino) y lo que mide a lo largo de cada uno.
func _shape(pivot: Node3D) -> Dictionary:
	var inverse := pivot.global_transform.affine_inverse()
	var points := PackedVector3Array()
	for node in pivot.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		var to_pivot := inverse * mesh.global_transform
		for surface in mesh.mesh.get_surface_count():
			var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for v in vertices:
				points.append(to_pivot * v)
	var mean := Vector3.ZERO
	for p in points:
		mean += p
	mean /= maxf(points.size(), 1)
	var cov := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
	for p in points:
		var d := p - mean
		for i in 3:
			for j in 3:
				cov[i][j] += d[i] * d[j]
	var first := _dominant(cov)
	var lambda := _apply(cov, first).dot(first)
	for i in 3:
		for j in 3:
			cov[i][j] -= lambda * first[i] * first[j]
	var second := _dominant(cov)
	second = (second - first * second.dot(first)).normalized()
	var third := first.cross(second).normalized()
	var axes := [first, second, third]
	var spans := Vector3.ZERO
	for k in 3:
		var low := INF
		var high := -INF
		for p in points:
			var t := (p as Vector3).dot(axes[k])
			low = minf(low, t)
			high = maxf(high, t)
		spans[k] = high - low
	return {"center": mean, "axes": axes, "spans": spans}


static func _apply(m: Array, v: Vector3) -> Vector3:
	return Vector3(m[0][0] * v.x + m[0][1] * v.y + m[0][2] * v.z, m[1][0] * v.x + m[1][1] * v.y + m[1][2] * v.z, m[2][0] * v.x + m[2][1] * v.y + m[2][2] * v.z)


static func _dominant(m: Array) -> Vector3:
	var v := Vector3(0.57, 0.62, 0.53)
	for _i in 60:
		var next := _apply(m, v)
		if next.length() < 1e-9:
			return v.normalized()
		v = next.normalized()
	return v


func _world_bounds(root_node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for node in root_node.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var world := mesh.global_transform * mesh.mesh.get_aabb()
		box = world if first else box.merge(world)
		first = false
	return box


func _build_studio() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(RENDER, RENDER)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.75, 0.88)
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world_env := WorldEnvironment.new()
	world_env.environment = environment
	_viewport.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, -0.5, 0.0)
	sun.light_color = Color(1, 0.96, 0.88)
	sun.light_energy = 0.85
	_viewport.add_child(sun)
	_stage = Node3D.new()
	_viewport.add_child(_stage)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.1
	_camera.far = 60.0
	_viewport.add_child(_camera)
	_camera.current = true


func _frame() -> void:
	await process_frame
	RenderingServer.force_draw(false, 0.0)
