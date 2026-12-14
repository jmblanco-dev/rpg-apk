class_name AmbientDrift
extends CPUParticles3D
## Partículas de ambiente que acompañan a la vista: hojas que caen girando, ceniza o
## brasas. En lugar de cubrir todo el mapa (cientos de partículas), un emisor pequeño
## sigue al punto del suelo que mira la cámara; las partículas ya soltadas se quedan
## en el mundo (local_coords = false), así que no "viajan" con la cámara.
##
## Decisión: CPUParticles3D (no GPU) como el resto de efectos del juego: barato y
## predecible en móviles modestos. Un solo material compartido por tipo.

enum Kind { LEAVES, ASH, EMBERS }

## Medio tamaño (x, z) de la zona que se ve con la cámara cenital, en metros.
const VIEW_EXTENTS := Vector2(11.0, 7.5)
const HEIGHT := {Kind.LEAVES: 5.5, Kind.ASH: 5.0, Kind.EMBERS: 0.4}

static var _materials: Dictionary = {}

var kind: Kind = Kind.LEAVES


## `colors`: paleta de la que sale cada partícula (al azar entre ellas).
static func create(kind_: Kind, amount_: int, colors: PackedColorArray) -> AmbientDrift:
	var drift := AmbientDrift.new()
	drift.kind = kind_
	drift.name = "AmbientDrift%d" % kind_
	drift._setup(maxi(amount_, 1), colors)
	return drift


func set_colors(colors: PackedColorArray) -> void:
	# Rampa escalonada: cada partícula toma uno de los colores tal cual.
	var gradient := Gradient.new()
	var offsets := PackedFloat32Array()
	for i in colors.size():
		offsets.append(float(i) / colors.size())
	gradient.colors = colors
	gradient.offsets = offsets
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	color_initial_ramp = gradient


func _setup(amount_: int, colors: PackedColorArray) -> void:
	amount = amount_
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(VIEW_EXTENTS.x + 3.0, 0.6, VIEW_EXTENTS.y + 3.0)
	set_colors(colors)
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.12, 1.0))
	fade.add_point(Vector2(0.9, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	scale_amount_curve = fade
	match kind:
		Kind.LEAVES:
			# Caen despacio, empujadas por el mismo viento que mece la hierba, y giran.
			# La vida acaba más o menos al tocar el suelo (de 5,5 m a ~-0,26 m/s y g 0,25).
			lifetime = 5.6
			mesh = _leaf_mesh()
			direction = Vector3(0.93, -0.4, 0.37)
			spread = 25.0
			initial_velocity_min = 0.5
			initial_velocity_max = 0.8
			gravity = Vector3(0.1, -0.25, 0.04)
			particle_flag_rotate_y = true
			angle_min = 0.0
			angle_max = 360.0
			angular_velocity_min = -140.0
			angular_velocity_max = 140.0
			scale_amount_min = 0.8
			scale_amount_max = 1.3
		Kind.ASH:
			lifetime = 9.0
			mesh = _flake_mesh(0.075)
			direction = Vector3(0.9, -0.3, 0.3)
			spread = 40.0
			initial_velocity_min = 0.15
			initial_velocity_max = 0.3
			gravity = Vector3(0.04, -0.1, 0.02)
			particle_flag_rotate_y = true
			angle_max = 360.0
			angular_velocity_min = -60.0
			angular_velocity_max = 60.0
			scale_amount_min = 0.6
			scale_amount_max = 1.4
		Kind.EMBERS:
			# Brasas: suben del suelo y se apagan (brillan con el resplandor del entorno).
			lifetime = 3.5
			mesh = _flake_mesh(0.05)
			direction = Vector3.UP
			spread = 30.0
			initial_velocity_min = 0.3
			initial_velocity_max = 0.8
			gravity = Vector3(0.08, 0.15, 0.03)
			scale_amount_min = 0.6
			scale_amount_max = 1.2
	preprocess = lifetime
	material_override = _material(kind)


func _ready() -> void:
	_follow()


func _process(_delta: float) -> void:
	_follow()


## Coloca el emisor sobre el punto del suelo (y = 0) al que mira la cámara.
func _follow() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var origin := camera.global_position
	var forward := -camera.global_basis.z
	var focus := origin
	if forward.y < -0.05:
		focus = origin + forward * (-origin.y / forward.y)
	global_position = Vector3(focus.x, HEIGHT[kind], focus.z)


static func _material(kind_: Kind) -> StandardMaterial3D:
	if _materials.has(kind_):
		return _materials[kind_]
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if kind_ == Kind.EMBERS:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	else:
		# Hojas y ceniza: sin luz propia pero algo más oscuras que el color puro, para
		# que no brillen sobre el suelo iluminado.
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(0.92, 0.92, 0.92)
	_materials[kind_] = material
	return material


## Hoja: rombo plano horizontal algo doblado por el nervio (se ve desde arriba).
static func _leaf_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0, 0, -0.18)
	var stem := Vector3(0, 0, 0.14)
	var left := Vector3(-0.1, 0.03, 0.0)
	var right := Vector3(0.1, 0.03, 0.0)
	for v in [tip, left, stem, tip, stem, right]:
		tool.add_vertex(v)
	return tool.commit()


static func _flake_mesh(size: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(0, 0, -size), Vector3(-size, 0, size * 0.6), Vector3(size, 0, size * 0.7)]:
		tool.add_vertex(v)
	return tool.commit()
