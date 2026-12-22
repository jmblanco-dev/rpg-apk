class_name SylvarynModel
extends Node3D
## Sylvaryn, el Draco de Musgo (v0.82.0): el Draco Guardián del Bosque, jefe semanal
## (WeeklyBoss, docs/STORY.md §9b). Un dragón de cuatro patas cubierto de musgo claro,
## con el vientre de corteza, un cuello largo con crin de hojas, cornamenta de ramas, alas
## de hoja (plegadas en el suelo, abiertas al volar) y una cola larga que acaba en flor.
## La Marea gris lo tiene: placas grises de Penumbra en el lomo y una coraza en el pecho
## que tapa un núcleo violeta (en la tercera fase se puede romper: `break_plate`).
##
## Piezas por código, unidas en una malla por color y por parte que se mueve (como el
## Ciervo): cuerpo, dos tramos de cuello, cabeza y mandíbula, dos alas, tres de cola y
## cuatro patas. Las anima SylvarynAnimator. Mira hacia +Z; mide unos 3,8 m de alto.

const MOSS := Color(0.56, 0.82, 0.44)
const MOSS_DARK := Color(0.38, 0.62, 0.34)
const BELLY := Color(0.84, 0.76, 0.56)
const BARK := Color(0.46, 0.34, 0.26)
const LEAF := Color(0.76, 0.9, 0.42)
const LEAF_VEIN := Color(0.5, 0.7, 0.3)
const PETAL := Color(1.0, 0.7, 0.82)
const PLATE := Color(0.44, 0.42, 0.52)
const CORE := Color(0.72, 0.42, 1.0)
const EYE := Color(1.0, 0.92, 0.45)
const CLAW := Color(0.9, 0.86, 0.74)

## Altura del lomo (efectos) y de la cabeza.
const BACK_HEIGHT := 2.3
const HEAD_HEIGHT := 3.6

var rig: Node3D
var body: Node3D
var neck: Node3D
var neck_upper: Node3D
var head: Node3D
var jaw: Node3D
## Alas: izquierda, derecha (pivote en el hombro; rotation.z abre/pliega).
var wings: Array[Node3D] = []
## Cola: tres tramos encadenados (el último lleva la flor).
var tail: Array[Node3D] = []
## Patas: delantera izq., delantera der., trasera izq., trasera der.
var legs: Array[Node3D] = []
var chest_plate: Node3D
var plate_broken := false

var _meshes: Array[MeshInstance3D] = []
var _core_material: ShaderMaterial
var _plate_material: ShaderMaterial
var _wisps: CPUParticles3D
var _glow := 1.0
var _built := false
var _batches: Dictionary = {}


func _ready() -> void:
	if not _built:
		_build()


func apply_data(_data: EnemyData) -> void:
	if not _built:
		_build()


func get_meshes() -> Array[MeshInstance3D]:
	return _meshes


func flash(color: Color, duration: float) -> void:
	set_overlay(ToonMaterials.flash(color))
	await get_tree().create_timer(duration, false).timeout
	if is_inside_tree():
		set_overlay(null)


func set_overlay(material: Material) -> void:
	for mesh in _meshes:
		mesh.material_overlay = material


## Brillo del núcleo y los ojos (0 = apagado, 1 = normal, >1 = aliento o furia).
func set_glow(amount: float) -> void:
	if is_equal_approx(amount, _glow):
		return
	_glow = amount
	if _core_material:
		_core_material.set_shader_parameter(&"emission_energy", 2.2 * amount)


## Tercera fase: la Penumbra lo cubre (las placas brillan violeta y suelta jirones).
func set_penumbra(on: bool) -> void:
	if _plate_material:
		_plate_material.set_shader_parameter(&"emission_energy", 0.9 if on else 0.0)
	if _wisps:
		_wisps.emitting = on


## La coraza del pecho se rompe: el núcleo queda a la vista.
func break_plate() -> void:
	if plate_broken or chest_plate == null:
		return
	plate_broken = true
	var at := chest_plate.global_position
	CombatFX.burst(at, Color(0.7, 0.66, 0.8), 22, 4.0, 0.16, 0.8, -4.0, 120.0)
	CombatFX.burst(at, Color(1.2, 0.7, 1.8), 16, 3.0, 0.1, 0.7, 1.0, 180.0)
	var tween := create_tween()
	tween.tween_property(chest_plate, "scale", Vector3(1.4, 1.4, 0.1), 0.25)
	tween.tween_callback(func() -> void: chest_plate.visible = false)


## Ala plegada contra el costado (hacia atrás y un poco alzada).
static func fold_rotation(side: float) -> Vector3:
	return Vector3(0, side * 1.15, side * 0.45)


## Punto del núcleo del pecho (para efectos y el aliento).
func mouth_position() -> Vector3:
	return head.global_position + head.global_basis * Vector3(0, -0.1, 0.9)


# --- Construcción -------------------------------------------------------------

func _build() -> void:
	_built = true
	var shadow := ToonMaterials.make_blob_shadow(2.2)
	shadow.scale = Vector3(1.0, 1.0, 1.7)
	add_child(shadow)
	rig = _node(self, "Rig", Vector3.ZERO)
	body = _node(rig, "Body", Vector3.ZERO)
	_build_body()
	neck = _node(body, "Neck", Vector3(0, 2.0, 1.45))
	neck_upper = _node(neck, "NeckUpper", Vector3(0, 0.75, 0.5))
	head = _node(neck_upper, "Head", Vector3(0, 0.7, 0.42))
	jaw = _node(head, "Jaw", Vector3(0, -0.14, 0.22))
	_build_neck()
	_build_head()
	for side: float in [-1.0, 1.0]:
		var wing := _node(body, "Wing%s" % ("L" if side < 0 else "R"), Vector3(side * 0.62, 2.3, 0.75))
		_build_wing(wing, side)
		wings.append(wing)
		wing.rotation = fold_rotation(side)
	var tail_at := [Vector3(0, 1.62, -1.45), Vector3(0, -0.38, -1.2), Vector3(0, -0.26, -1.05)]
	var parent := body
	for i in 3:
		var piece := _node(parent, "Tail%d" % i, tail_at[i])
		tail.append(piece)
		parent = piece
	_build_tail()
	var hips := [Vector3(-0.66, 1.35, 1.05), Vector3(0.66, 1.35, 1.05), Vector3(-0.68, 1.35, -0.95), Vector3(0.68, 1.35, -0.95)]
	for i in hips.size():
		var leg := _node(body, "Leg%d" % i, hips[i])
		_build_leg(leg, i < 2, -1.0 if i % 2 == 0 else 1.0)
		legs.append(leg)
	_build_wisps()
	_meshes = ModelMerger.rig(self, ModelMerger.merge(_meshes, [], true))


func _build_body() -> void:
	_add(PropFactory.blob_lite(0, 0.1), _at(Vector3(0, 1.6, 0.05), Vector3(0.95, 0.82, 1.55)), MOSS)
	_add(PropFactory.blob_lite(1, 0.08), _at(Vector3(0, 1.78, 1.0), Vector3(0.88, 0.78, 0.72)), MOSS)
	_add(PropFactory.blob_lite(2, 0.08), _at(Vector3(0, 1.66, -1.0), Vector3(0.8, 0.7, 0.7)), MOSS)
	_add(PropFactory.blob_lite(3, 0.05), _at(Vector3(0, 1.22, 0.15), Vector3(0.7, 0.45, 1.35)), BELLY)
	# Crin de hojas a lo largo del lomo.
	for i in 5:
		var z := 0.95 - i * 0.5
		_add(_spike(), _at(Vector3(0, 2.38 - absf(z) * 0.12, z), Vector3(0.1, 0.42, 0.26), Vector3(-0.6, 0, 0)), LEAF)
	_flush(body)
	# Placas de Penumbra en el lomo (gris violáceo; brillan en la tercera fase).
	_plate_material = ToonMaterials.toon(PLATE, 0.35, true, CORE, 0.0, 0.4).duplicate() as ShaderMaterial
	for spot: Array in [[Vector3(-0.42, 2.18, 0.55), -0.5], [Vector3(0.45, 2.12, -0.2), 0.55], [Vector3(-0.3, 2.05, -0.85), -0.4]]:
		_part(body, _ball(), _at(spot[0], Vector3(0.42, 0.12, 0.5), Vector3(0, 0, spot[1])), _plate_material)
	# El pecho: el núcleo violeta y la coraza gris que lo tapa.
	_core_material = ToonMaterials.toon(CORE, 0.3, false, CORE, 2.2).duplicate() as ShaderMaterial
	_part(body, _ball(), _at(Vector3(0, 1.62, 1.62), Vector3(0.26, 0.3, 0.2)), _core_material)
	chest_plate = _node(body, "ChestPlate", Vector3(0, 1.6, 1.72))
	_part(chest_plate, _ball(), _at(Vector3.ZERO, Vector3(0.5, 0.48, 0.16)), _plate_material)
	_part(chest_plate, _spike(), _at(Vector3(0, 0.34, 0.04), Vector3(0.16, 0.3, 0.08)), _plate_material)


func _build_neck() -> void:
	_segment(Vector3.ZERO, Vector3(0, 0.75, 0.5), 0.46, 0.36, MOSS)
	for i in 3:
		_add(_spike(), _at(Vector3(0, 0.3 + i * 0.22, 0.05 + i * 0.12), Vector3(0.08, 0.36, 0.22), Vector3(-1.0, 0, 0)), LEAF)
	_add(_ball(), _at(Vector3(0, 0.25, 0.35), Vector3(0.3, 0.42, 0.24), Vector3(0.6, 0, 0)), BELLY)
	_flush(neck)
	_segment(Vector3.ZERO, Vector3(0, 0.7, 0.42), 0.36, 0.3, MOSS)
	for i in 3:
		_add(_spike(), _at(Vector3(0, 0.15 + i * 0.22, -0.12 + i * 0.12), Vector3(0.08, 0.34, 0.2), Vector3(-1.1, 0, 0)), LEAF)
	_flush(neck_upper)


func _build_head() -> void:
	_add(PropFactory.blob_lite(0, 0.06), _at(Vector3(0, 0.02, 0.12), Vector3(0.38, 0.32, 0.5)), MOSS)
	_add(PropFactory.blob_lite(2, 0.05), _at(Vector3(0, -0.04, 0.6), Vector3(0.27, 0.2, 0.4)), MOSS)
	_add(_ball(), _at(Vector3(0, 0.16, 0.38), Vector3(0.22, 0.1, 0.3)), MOSS_DARK)
	# Cornamenta de ramas, hacia atrás, con hojas en las puntas.
	for side: float in [-1.0, 1.0]:
		var points := [Vector3(side * 0.18, 0.22, 0.0), Vector3(side * 0.42, 0.6, -0.3), Vector3(side * 0.5, 0.95, -0.66)]
		_segment(points[0], points[1], 0.08, 0.06, BARK)
		_segment(points[1], points[2], 0.06, 0.035, BARK)
		_segment(points[1], Vector3(side * 0.78, 0.72, -0.2), 0.045, 0.025, BARK)
		for tip: Vector3 in [points[2], Vector3(side * 0.78, 0.72, -0.2)]:
			_add(_spike(), _at(tip + Vector3(0, 0.08, -0.04), Vector3(0.08, 0.24, 0.14), Vector3(-0.4, 0, side * 0.3)), LEAF)
		# Orejas de hoja.
		_add(_spike(), _at(Vector3(side * 0.36, 0.1, -0.12), Vector3(0.06, 0.28, 0.16), Vector3(0, 0, side * -1.2)), LEAF_VEIN)
	_flush(head)
	for side: float in [-1.0, 1.0]:
		_part(head, _ball(), _at(Vector3(side * 0.24, 0.1, 0.42), Vector3(0.08, 0.06, 0.07)), ToonMaterials.toon(EYE, 0.2, false, EYE, 1.6))
	# Mandíbula con colmillos de hueso.
	_add(PropFactory.blob_lite(3, 0.04), _at(Vector3(0, -0.06, 0.32), Vector3(0.24, 0.1, 0.38)), BELLY)
	for side: float in [-1.0, 1.0]:
		_add(_spike(), _at(Vector3(side * 0.14, 0.04, 0.58), Vector3(0.04, 0.12, 0.04)), CLAW)
	_flush(jaw)


## Ala de hoja: un hueso de corteza y tres hojas grandes que salen de él. Abierta, se
## extiende hacia fuera (±X); plegada, la gira el animador contra el costado.
func _build_wing(wing: Node3D, side: float) -> void:
	var elbow := Vector3(side * 1.4, 0.55, -0.35)
	var tip := Vector3(side * 2.7, 0.35, -1.1)
	_segment(Vector3.ZERO, elbow, 0.12, 0.09, BARK)
	_segment(elbow, tip, 0.09, 0.04, BARK)
	for k in 3:
		var root := Vector3.ZERO.lerp(elbow, 0.5) if k == 0 else (elbow if k == 1 else elbow.lerp(tip, 0.6))
		var length := 1.5 + k * 0.25
		var yaw := side * (0.35 + k * 0.4)
		_add(_leaf(), Transform3D(Basis.from_euler(Vector3(0, yaw, 0)) * Basis.from_scale(Vector3(0.55, 0.05, length)), root + Basis.from_euler(Vector3(0, yaw, 0)) * Vector3(0, -0.05, -length * 0.85)), LEAF)
		_add(PropFactory.box(), Transform3D(Basis.from_euler(Vector3(0, yaw, 0)) * Basis.from_scale(Vector3(0.05, 0.06, length * 1.6)), root + Basis.from_euler(Vector3(0, yaw, 0)) * Vector3(0, -0.01, -length * 0.85)), LEAF_VEIN)
	_flush(wing)


func _build_tail() -> void:
	var lengths := [1.2, 1.05, 0.9]
	var radii := [0.42, 0.3, 0.2]
	for i in 3:
		var end := Vector3(0, -0.38 if i == 0 else -0.26, -lengths[i])
		_segment(Vector3.ZERO, end, radii[i], radii[i] * 0.75, MOSS)
		_add(_spike(), _at(Vector3(0, radii[i] * 0.9, -lengths[i] * 0.5), Vector3(0.07, 0.3 - i * 0.05, 0.2), Vector3(-0.9, 0, 0)), LEAF)
		if i == 2:
			# La flor del extremo: cinco pétalos y el centro que brilla.
			for k in 5:
				var angle := TAU * k / 5.0
				var dir := Vector3(cos(angle), sin(angle), 0)
				_add(_leaf(), _at(end + Vector3(0, 0, -0.08) + dir * 0.26, Vector3(0.2, 0.2, 0.06), Vector3(0, 0, angle)), PETAL)
		_flush(tail[i])
	_part(tail[2], _ball(), _at(Vector3(0, -0.1, -lengths[2] - 0.12), Vector3(0.13, 0.13, 0.1)), ToonMaterials.toon(EYE, 0.2, false, EYE, 1.4))


func _build_leg(leg: Node3D, front: bool, side: float) -> void:
	var knee := Vector3(side * 0.12, -0.62, 0.18 if front else -0.18)
	var foot := Vector3(side * 0.08, -1.28, 0.12 if front else 0.02)
	_add(_ball(), _at(Vector3(side * 0.06, -0.2, 0.0), Vector3(0.36, 0.48, 0.42)), MOSS)
	_segment(knee, foot, 0.2, 0.16, MOSS_DARK)
	_add(_ball(), _at(foot + Vector3(0, 0.0, 0.12), Vector3(0.24, 0.12, 0.32)), MOSS_DARK)
	for k in 3:
		_add(_spike(), _at(foot + Vector3((k - 1) * 0.12, 0.0, 0.42), Vector3(0.05, 0.16, 0.05), Vector3(PI * 0.5, 0, 0)), CLAW)
	_flush(leg)


## Jirones de Penumbra (tercera fase).
func _build_wisps() -> void:
	_wisps = CPUParticles3D.new()
	_wisps.name = "Wisps"
	_wisps.mesh = CombatFX.particle_mesh()
	_wisps.material_override = CombatFX.particle_material()
	_wisps.amount = 18
	_wisps.lifetime = 1.4
	_wisps.emitting = false
	_wisps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_wisps.emission_box_extents = Vector3(0.9, 0.4, 1.4)
	_wisps.position = Vector3(0, 2.0, 0)
	_wisps.direction = Vector3.UP
	_wisps.spread = 30.0
	_wisps.gravity = Vector3(0, 0.8, 0)
	_wisps.initial_velocity_min = 0.3
	_wisps.initial_velocity_max = 0.8
	_wisps.scale_amount_min = 0.22
	_wisps.scale_amount_max = 0.4
	_wisps.color = Color(0.6, 0.38, 0.9, 0.7)
	body.add_child(_wisps)


# --- Utilidades ----------------------------------------------------------------

static var _ball_mesh: SphereMesh
static var _leaf_mesh: SphereMesh
static var _spike_mesh: CylinderMesh


## Púa o hoja fina: un cono de cuatro lados sin tapa (8 triángulos).
static func _spike() -> Mesh:
	if _spike_mesh == null:
		_spike_mesh = CylinderMesh.new()
		_spike_mesh.top_radius = 0.0
		_spike_mesh.bottom_radius = 1.0
		_spike_mesh.height = 1.0
		_spike_mesh.radial_segments = 4
		_spike_mesh.rings = 0
		_spike_mesh.cap_top = false
		_spike_mesh.cap_bottom = false
	return _spike_mesh


## Esfera de pocos lados (48 triángulos) para lo pequeño: ojos, núcleo, placas, patas.
static func _ball() -> Mesh:
	if _ball_mesh == null:
		_ball_mesh = SphereMesh.new()
		_ball_mesh.radius = 1.0
		_ball_mesh.height = 2.0
		_ball_mesh.radial_segments = 6
		_ball_mesh.rings = 4
	return _ball_mesh


## Hoja: una esfera de seis lados que se aplasta al escalar (alas y pétalos).
static func _leaf() -> Mesh:
	if _leaf_mesh == null:
		_leaf_mesh = SphereMesh.new()
		_leaf_mesh.radius = 1.0
		_leaf_mesh.height = 2.0
		_leaf_mesh.radial_segments = 6
		_leaf_mesh.rings = 3
	return _leaf_mesh


func _segment(from: Vector3, to: Vector3, bottom: float, top: float, color: Color) -> void:
	var direction := to - from
	var length := direction.length()
	if length < 0.001:
		return
	var up := direction / length
	var basis := Basis.IDENTITY
	if not up.is_equal_approx(Vector3.UP):
		var axis := Vector3.UP.cross(up)
		if axis.length() < 0.0001:
			basis = Basis(Vector3.RIGHT, PI)
		else:
			basis = Basis(axis.normalized(), Vector3.UP.angle_to(up))
	var mesh := CylinderMesh.new()
	mesh.top_radius = top / maxf(bottom, 0.001)
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 7
	mesh.rings = 0
	_add(mesh, Transform3D(basis * Basis.from_scale(Vector3(bottom, length, bottom)), from + direction * 0.5), color)


func _at(position_: Vector3, scale_: Vector3, rotation_: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rotation_) * Basis.from_scale(scale_), position_)


func _node(parent: Node3D, node_name: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	parent.add_child(node)
	return node


func _add(mesh: Mesh, transform_: Transform3D, color: Color) -> void:
	if not _batches.has(color):
		_batches[color] = []
	_batches[color].append([mesh, transform_])


## Une las piezas pendientes en una malla por color bajo `parent`.
func _flush(parent: Node3D) -> void:
	for color: Color in _batches:
		var instance := MeshInstance3D.new()
		instance.mesh = PropFactory.merge(_batches[color])
		var outlined := color != CLAW and color != LEAF_VEIN
		instance.material_override = ToonMaterials.toon(color, 0.3, outlined)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)
		_meshes.append(instance)
	_batches.clear()


func _part(parent: Node3D, mesh: Mesh, transform_: Transform3D, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = transform_
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_meshes.append(instance)
	return instance
