class_name Footprints
extends MultiMeshInstance3D
## Huellas en la arena (v0.68.0): el héroe deja pisadas alternas (izquierda, derecha) al
## andar, que se borran poco a poco. Un único MultiMesh (una llamada de dibujo) con un
## círculo de huellas reutilizado: la más vieja deja su sitio a la nueva.
## Sólo donde se le pida (las Dunas Doradas); fuera de la arena del camino, también.

const COUNT := 28
const STEP := 0.55
const LIFETIME := 5.0
const SIDE := 0.11
const COLOR := Color(0.42, 0.3, 0.18, 0.55)

var target: Node3D
var _last := Vector3.INF
var _left := false
var _next := 0
## Edad de cada huella (INF = libre).
var _ages := PackedFloat32Array()

static var _mesh: Mesh
static var _material: StandardMaterial3D


static func follow(node: Node3D) -> Footprints:
	var prints := Footprints.new()
	prints.name = "Footprints"
	prints.target = node
	return prints


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _mesh == null:
		# Óvalo plano (más largo que ancho) a ras de suelo.
		var disc := CylinderMesh.new()
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		disc.height = 0.001
		disc.radial_segments = 10
		disc.rings = 1
		_mesh = disc
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.vertex_color_use_as_albedo = true
		_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = _mesh
	multi.instance_count = COUNT
	multimesh = multi
	# Las huellas van por todo el mapa: caja fija grande (si no, se recortaba con la primera).
	custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 40, 400))
	material_override = _material
	_ages.resize(COUNT)
	for i in COUNT:
		_ages[i] = INF
		multi.set_instance_color(i, Color(COLOR, 0.0))
		multi.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


func _process(delta: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	# A la altura de los pies: el suelo de las dunas no está en y = 0.
	var at := target.global_position
	if _last == Vector3.INF:
		_last = at
	elif Vector2(at.x - _last.x, at.z - _last.z).length() >= STEP:
		var heading := Vector3(at.x - _last.x, 0, at.z - _last.z).normalized()
		_stamp(at, heading)
		_last = at
	for i in COUNT:
		if _ages[i] == INF:
			continue
		_ages[i] += delta
		if _ages[i] >= LIFETIME:
			_ages[i] = INF
			multimesh.set_instance_color(i, Color(COLOR, 0.0))
			continue
		var fade := 1.0 - smoothstep(LIFETIME * 0.5, LIFETIME, _ages[i])
		multimesh.set_instance_color(i, Color(COLOR, COLOR.a * fade))


func _stamp(at: Vector3, heading: Vector3) -> void:
	_left = not _left
	var side := heading.cross(Vector3.UP) * (SIDE if _left else -SIDE)
	var yaw := atan2(heading.x, heading.z)
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(0.08, 1.0, 0.13))
	multimesh.set_instance_transform(_next, Transform3D(basis, at + side + Vector3(0, 0.02, 0)))
	multimesh.set_instance_color(_next, COLOR)
	_ages[_next] = 0.0
	_next = (_next + 1) % COUNT
