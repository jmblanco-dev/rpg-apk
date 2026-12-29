class_name SylvarynModel
extends Node3D
## Sylvaryn, el Draco de Musgo (v0.82.0; rediseño v1.0): el Draco Guardián del Bosque,
## jefe semanal (WeeklyBoss, docs/STORY.md §9b). Un dragón robusto de cuatro patas: piel
## verde azulada oscura con un manto de musgo claro en el lomo, vientre y garganta de placas
## de corteza clara, cresta de placas de corteza, cuernos de hueso ramificados con hojas
## otoñales, alas de hoja con tres dedos (plegadas en el suelo, abiertas al volar), flores
## que brillan en el lomo y una cola larga que acaba en una flor.
## La Marea gris lo tiene: placas grises de Penumbra en el lomo y una coraza en el pecho
## que tapa un núcleo violeta (en la tercera fase se puede romper: `break_plate`).
##
## Piezas por código, unidas por parte que se mueve y después en una malla con esqueleto
## (ModelMerger): cuerpo, dos tramos de cuello, cabeza y mandíbula, dos alas, tres de cola y
## cuatro patas. Las anima SylvarynAnimator. Mira hacia +Z; mide unos 4 m de alto.
## Lectura desde la cámara alta: piel oscura contra musgo claro (valores opuestos), cuernos
## y garras claros, puntas de ala cálidas.

const HIDE := Color(0.22, 0.45, 0.4)
const HIDE_DARK := Color(0.16, 0.34, 0.31)
const MOSS := Color(0.62, 0.86, 0.4)
const MOSS_DARK := Color(0.44, 0.7, 0.32)
const BELLY := Color(0.88, 0.8, 0.58)
const BARK := Color(0.44, 0.31, 0.22)
const BONE := Color(0.92, 0.86, 0.7)
const LEAF := Color(0.74, 0.9, 0.4)
const LEAF_VEIN := Color(0.46, 0.66, 0.28)
const AUTUMN := Color(1.0, 0.68, 0.28)
const PETAL := Color(1.0, 0.62, 0.8)
const PLATE := Color(0.44, 0.42, 0.52)
const CORE := Color(0.72, 0.42, 1.0)
const EYE := Color(1.0, 0.86, 0.3)
## Compatibilidad: el color de las garras (antes CLAW).
const CLAW := BONE

## Altura del lomo (efectos) y de la cabeza.
const BACK_HEIGHT := 2.4
const HEAD_HEIGHT := 3.5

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
var _eye_material: ShaderMaterial
var _bloom_material: ShaderMaterial
var _bloom: Array = []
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
	if _eye_material:
		_eye_material.set_shader_parameter(&"emission_energy", 1.6 * amount)
	if _bloom_material:
		_bloom_material.set_shader_parameter(&"emission_energy", 0.7 * amount)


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
	return Vector3(0, side * 1.3, side * 0.12)


## Punto del núcleo del pecho (para efectos y el aliento).
func mouth_position() -> Vector3:
	return head.global_position + head.global_basis * Vector3(0, -0.1, 0.9)


# --- Construcción -------------------------------------------------------------

func _build() -> void:
	_built = true
	var shadow := ToonMaterials.make_blob_shadow(2.4)
	shadow.scale = Vector3(1.0, 1.0, 1.8)
	add_child(shadow)
	_eye_material = ToonMaterials.toon(EYE, 0.2, false, EYE, 1.6).duplicate() as ShaderMaterial
	_bloom_material = ToonMaterials.toon(PETAL, 0.3, true, PETAL, 0.7).duplicate() as ShaderMaterial
	rig = _node(self, "Rig", Vector3.ZERO)
	body = _node(rig, "Body", Vector3.ZERO)
	_build_body()
	neck = _node(body, "Neck", Vector3(0, 2.05, 1.4))
	neck_upper = _node(neck, "NeckUpper", Vector3(0, 0.62, 0.5))
	head = _node(neck_upper, "Head", Vector3(0, 0.5, 0.42))
	jaw = _node(head, "Jaw", Vector3(0, -0.16, 0.2))
	_build_neck()
	_build_head()
	for side: float in [-1.0, 1.0]:
		var wing := _node(body, "Wing%s" % ("L" if side < 0 else "R"), Vector3(side * 0.7, 2.35, 0.6))
		_build_wing(wing, side)
		wings.append(wing)
		wing.rotation = fold_rotation(side)
	var tail_at := [Vector3(0, 1.6, -1.6), Vector3(0, -0.4, -1.25), Vector3(0, -0.28, -1.1)]
	var parent := body
	for i in 3:
		var piece := _node(parent, "Tail%d" % i, tail_at[i])
		tail.append(piece)
		parent = piece
	_build_tail()
	var hips := [Vector3(-0.78, 1.42, 0.95), Vector3(0.78, 1.42, 0.95), Vector3(-0.8, 1.38, -1.1), Vector3(0.8, 1.38, -1.1)]
	for i in hips.size():
		var leg := _node(body, "Leg%d" % i, hips[i])
		_build_leg(leg, i < 2, -1.0 if i % 2 == 0 else 1.0)
		legs.append(leg)
	_build_wisps()
	# v1.0.1: todo en una malla menos lo que brilla o cambia en la pelea (y la coraza que se rompe).
	_meshes = ModelMerger.whole(self, _meshes, [_core_material, _eye_material, _bloom_material, _plate_material])


func _build_body() -> void:
	# Pecho ancho delante, barriga y cadera: un dragón pesado, no un lagarto.
	_add(PropFactory.blob_lite(0, 0.1), _at(Vector3(0, 1.78, 0.75), Vector3(1.08, 0.98, 1.0)), HIDE)
	_add(PropFactory.blob_lite(1, 0.08), _at(Vector3(0, 1.62, -0.3), Vector3(0.98, 0.84, 1.2)), HIDE)
	_add(PropFactory.blob_lite(2, 0.08), _at(Vector3(0, 1.58, -1.2), Vector3(0.86, 0.76, 0.72)), HIDE)
	# Vientre de placas de corteza clara.
	for i in 3:
		var z := 0.95 - i * 0.8
		_add(_ball(), _at(Vector3(0, 1.0 + absf(z) * 0.06, z), Vector3(0.62 - absf(z) * 0.1, 0.15, 0.48), Vector3(0.12, 0, 0)), BELLY)
	# Manto de musgo en el lomo y los hombros (claro contra la piel oscura).
	_add(PropFactory.blob_lite(3, 0.12), _at(Vector3(0, 2.42, 0.5), Vector3(0.88, 0.3, 0.95)), MOSS)
	_add(PropFactory.blob_lite(0, 0.12), _at(Vector3(0, 2.3, -0.55), Vector3(0.74, 0.26, 0.8)), MOSS)
	for side: float in [-1.0, 1.0]:
		_add(_ball(), _at(Vector3(side * 0.72, 2.02, 0.95), Vector3(0.42, 0.3, 0.48), Vector3(0, 0, side * -0.5)), MOSS_DARK)
		# Mechones de musgo que cuelgan del costado.
		for k in 2:
			_add(_spike(), _at(Vector3(side * 0.95, 1.85, 0.6 - k * 0.7), Vector3(0.1, 0.36, 0.16), Vector3(PI, 0, side * 0.25)), MOSS_DARK)
	# Cresta de placas de corteza del cuello a la cadera.
	for i in 6:
		var z := 1.15 - i * 0.48
		var tall := 0.5 - absf(i - 1.5) * 0.06
		_add(_plate(), _at(Vector3(0, 2.55 - maxf(0.0, -z) * 0.14, z), Vector3(0.09, tall, 0.34), Vector3(-0.35, 0, 0)), BARK)
	_flush(body)
	# Flores del lomo (brillan con el núcleo).
	for spot: Vector3 in [Vector3(-0.42, 2.55, 0.35), Vector3(0.46, 2.5, -0.15), Vector3(-0.3, 2.4, -0.8), Vector3(0.36, 2.48, 0.95)]:
		_flower(spot, 0.18)
	_flush(body)
	# Placas de Penumbra en el lomo (gris violáceo; brillan en la tercera fase).
	_plate_material = ToonMaterials.toon(PLATE, 0.35, true, CORE, 0.0, 0.4).duplicate() as ShaderMaterial
	for spot: Array in [[Vector3(-0.6, 2.22, 0.1), -0.6], [Vector3(0.62, 2.15, -0.7), 0.6], [Vector3(0.0, 2.3, -1.25), 0.0]]:
		_part(body, _ball(), _at(spot[0], Vector3(0.36, 0.11, 0.44), Vector3(0, 0, spot[1])), _plate_material)
	# El pecho: el núcleo violeta y la coraza gris que lo tapa.
	_core_material = ToonMaterials.toon(CORE, 0.3, false, CORE, 2.2).duplicate() as ShaderMaterial
	_part(body, _ball(), _at(Vector3(0, 1.72, 1.7), Vector3(0.28, 0.32, 0.2)), _core_material)
	chest_plate = _node(body, "ChestPlate", Vector3(0, 1.7, 1.8))
	_part(chest_plate, _ball(), _at(Vector3.ZERO, Vector3(0.56, 0.52, 0.16)), _plate_material)
	_part(chest_plate, _spike(), _at(Vector3(0, 0.36, 0.04), Vector3(0.18, 0.32, 0.08)), _plate_material)


func _build_neck() -> void:
	_segment(Vector3.ZERO, Vector3(0, 0.62, 0.5), 0.56, 0.46, HIDE)
	_add(_ball(), _at(Vector3(0, 0.2, 0.42), Vector3(0.34, 0.4, 0.22), Vector3(0.7, 0, 0)), BELLY)
	_add(_ball(), _at(Vector3(0, 0.55, 0.08), Vector3(0.36, 0.2, 0.42), Vector3(-0.6, 0, 0)), MOSS)
	for i in 2:
		_add(_plate(), _at(Vector3(0, 0.5 + i * 0.22, -0.1 + i * 0.2), Vector3(0.08, 0.36, 0.26), Vector3(-0.7, 0, 0)), BARK)
	_flush(neck)
	_segment(Vector3.ZERO, Vector3(0, 0.5, 0.42), 0.46, 0.4, HIDE)
	_add(_ball(), _at(Vector3(0, 0.14, 0.36), Vector3(0.28, 0.34, 0.18), Vector3(0.8, 0, 0)), BELLY)
	for i in 2:
		_add(_plate(), _at(Vector3(0, 0.3 + i * 0.2, -0.16 + i * 0.16), Vector3(0.07, 0.3, 0.22), Vector3(-0.8, 0, 0)), BARK)
	_flush(neck_upper)


func _build_head() -> void:
	# Cráneo ancho y hocico largo: la cabeza grande se lee desde arriba.
	_add(PropFactory.blob_lite(0, 0.06), _at(Vector3(0, 0.06, 0.1), Vector3(0.5, 0.4, 0.56)), HIDE)
	_add(PropFactory.blob_lite(2, 0.05), _at(Vector3(0, -0.02, 0.72), Vector3(0.34, 0.25, 0.46)), HIDE)
	_add(_ball(), _at(Vector3(0, 0.32, -0.02), Vector3(0.36, 0.14, 0.36)), MOSS)
	# Arcos de las cejas y orificios de la nariz.
	for side: float in [-1.0, 1.0]:
		_add(PropFactory.box(), _at(Vector3(side * 0.24, 0.26, 0.42), Vector3(0.24, 0.08, 0.16), Vector3(0, side * 0.3, side * 0.35)), HIDE_DARK)
		# Gorguera de hoja en la mejilla.
		_add(_petal(), _at(Vector3(side * 0.48, -0.02, -0.08), Vector3(0.26, 0.04, 0.4), Vector3(0, side * -0.7, side * -0.5)), LEAF)
	# Cuernos de hueso ramificados, hacia atrás, con hojas otoñales en las puntas.
	for side: float in [-1.0, 1.0]:
		var points := [Vector3(side * 0.22, 0.3, 0.06), Vector3(side * 0.5, 0.72, -0.3), Vector3(side * 0.6, 1.18, -0.74)]
		_segment(points[0], points[1], 0.11, 0.08, BONE)
		_segment(points[1], points[2], 0.08, 0.035, BONE)
		var tine := Vector3(side * 0.88, 0.86, -0.16)
		_segment(points[1], tine, 0.06, 0.03, BONE)
		for tip: Vector3 in [points[2], tine]:
			_add(_petal(), _at(tip + Vector3(0, 0.06, -0.06), Vector3(0.12, 0.04, 0.2), Vector3(-0.5, side * 0.4, side * 0.4)), AUTUMN)
	_flush(head)
	for side: float in [-1.0, 1.0]:
		_part(head, _ball(), _at(Vector3(side * 0.3, 0.14, 0.44), Vector3(0.11, 0.08, 0.1)), _eye_material)
	# Mandíbula con colmillos de hueso.
	_add(_ball(), _at(Vector3(0, -0.06, 0.36), Vector3(0.3, 0.12, 0.46)), BELLY)
	for side: float in [-1.0, 1.0]:
		_add(_spike(), _at(Vector3(side * 0.2, 0.08, 0.7), Vector3(0.05, 0.18, 0.05)), BONE)
		_add(_spike(), _at(Vector3(side * 0.22, 0.06, 0.42), Vector3(0.035, 0.11, 0.035)), BONE)
	_flush(jaw)


## Ala de hoja: brazo y antebrazo de corteza hasta la muñeca; de ella salen tres dedos con
## una hoja grande cada uno (la membrana) y puntas otoñales. Abierta, se extiende hacia
## fuera (±X); plegada, la gira el animador contra el costado.
func _build_wing(wing: Node3D, side: float) -> void:
	var elbow := Vector3(side * 1.25, 0.75, -0.2)
	var wrist := Vector3(side * 2.3, 1.05, -0.55)
	_segment(Vector3.ZERO, elbow, 0.15, 0.11, BARK)
	_segment(elbow, wrist, 0.11, 0.08, BARK)
	_add(_ball(), _at(Vector3.ZERO, Vector3(0.28, 0.24, 0.3)), MOSS_DARK)
	_add(_spike(), _at(wrist + Vector3(side * 0.08, 0.12, 0.06), Vector3(0.06, 0.26, 0.06), Vector3(0, 0, side * -0.6)), BONE)
	var tips := [Vector3(side * 3.7, 0.7, -0.75), Vector3(side * 3.35, 0.35, -1.75), Vector3(side * 2.45, 0.1, -2.3)]
	for k in tips.size():
		var tip: Vector3 = tips[k]
		_segment(wrist, tip, 0.06, 0.025, BARK)
		# La hoja del dedo: del codo (o del hombro) a la punta, ancha en medio.
		var root: Vector3 = elbow.lerp(wrist, 0.3) if k < 2 else Vector3(side * 0.6, 0.2, -0.3)
		var from: Vector3 = wrist if k == 0 else root
		var middle := from.lerp(tip, 0.5) + Vector3(0, -0.06, 0)
		var along := tip - from
		var basis := Basis.looking_at(-along.normalized(), Vector3.UP)
		_add(_leaf(), Transform3D(basis * Basis.from_scale(Vector3(0.5 + k * 0.1, 0.04, along.length() * 0.55)), middle), LEAF)
		_add(PropFactory.box(), Transform3D(basis * Basis.from_scale(Vector3(0.04, 0.05, along.length() * 0.95)), middle + Vector3(0, 0.02, 0)), LEAF_VEIN)
		_add(_petal(), Transform3D(basis * Basis.from_scale(Vector3(0.26, 0.05, 0.36)), tip + Vector3(0, -0.02, 0)), AUTUMN)
	_flush(wing)


func _build_tail() -> void:
	var lengths := [1.35, 1.2, 1.05]
	var radii := [0.52, 0.38, 0.25]
	for i in 3:
		var end := Vector3(0, -0.4 if i == 0 else -0.28, -lengths[i])
		_segment(Vector3.ZERO, end, radii[i], radii[i] * 0.74, HIDE)
		_add(_plate(), _at(Vector3(0, radii[i] * 0.95, -lengths[i] * 0.45), Vector3(0.07, 0.34 - i * 0.07, 0.26), Vector3(-0.5, 0, 0)), BARK)
		_flush(tail[i])
	# La flor del extremo: seis pétalos que brillan y el centro dorado.
	var end2 := Vector3(0, -0.28, -lengths[2])
	for k in 6:
		var angle := TAU * k / 6.0
		var dir := Vector3(cos(angle), sin(angle), 0)
		_add(_petal(), _at(end2 + Vector3(0, 0, -0.1) + dir * 0.3, Vector3(0.24, 0.22, 0.07), Vector3(0, 0, angle)), PETAL)
	_flush(tail[2], _bloom_material)
	_part(tail[2], _ball(), _at(end2 + Vector3(0, 0, -0.18), Vector3(0.15, 0.15, 0.12)), _eye_material)


func _build_leg(leg: Node3D, front: bool, side: float) -> void:
	var knee := Vector3(side * 0.12, -0.66, 0.16 if front else -0.2)
	var foot := Vector3(side * 0.1, -1.34, 0.14 if front else 0.0)
	_add(_ball(), _at(Vector3(side * 0.06, -0.22, 0.0), Vector3(0.46, 0.6, 0.52)), HIDE)
	_segment(knee, foot, 0.27, 0.22, HIDE_DARK)
	_add(_ball(), _at(foot + Vector3(0, 0.02, 0.12), Vector3(0.34, 0.16, 0.44)), HIDE_DARK)
	for k in 3:
		_add(_spike(), _at(foot + Vector3((k - 1) * 0.16, 0.0, 0.54), Vector3(0.07, 0.22, 0.07), Vector3(PI * 0.5, 0, 0)), BONE)
	_flush(leg)


## Flor del lomo: cinco pétalos en corro (malla que brilla, `_bloom_material`).
func _flower(at: Vector3, size: float) -> void:
	for k in 5:
		var angle := TAU * k / 5.0
		_bloom.append([_petal(), _at(at + Vector3(cos(angle), 0.02, sin(angle)) * size * 0.9, Vector3(size, size * 0.3, size * 0.55), Vector3(0, -angle + PI * 0.5, 0.25))])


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
static var _plate_mesh: CylinderMesh
static var _petal_mesh: SphereMesh


## Pétalo u hoja pequeña: esfera de cuatro lados (16 triángulos) que se aplasta al escalar.
static func _petal() -> Mesh:
	if _petal_mesh == null:
		_petal_mesh = SphereMesh.new()
		_petal_mesh.radius = 1.0
		_petal_mesh.height = 2.0
		_petal_mesh.radial_segments = 4
		_petal_mesh.rings = 2
	return _petal_mesh


## Placa de cresta: una púa de tres lados, ancha y plana al escalar.
static func _plate() -> Mesh:
	if _plate_mesh == null:
		_plate_mesh = CylinderMesh.new()
		_plate_mesh.top_radius = 0.0
		_plate_mesh.bottom_radius = 1.0
		_plate_mesh.height = 1.0
		_plate_mesh.radial_segments = 3
		_plate_mesh.rings = 0
		_plate_mesh.cap_top = false
	return _plate_mesh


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


## Esfera de pocos lados (36 triángulos) para lo pequeño: ojos, núcleo, placas, patas.
static func _ball() -> Mesh:
	if _ball_mesh == null:
		_ball_mesh = SphereMesh.new()
		_ball_mesh.radius = 1.0
		_ball_mesh.height = 2.0
		_ball_mesh.radial_segments = 6
		_ball_mesh.rings = 3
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


## Une las piezas pendientes en una malla por color bajo `parent`. Con `material`, todas
## van en una sola malla con ese material (los pétalos que brillan). Las flores del lomo
## (`_bloom`) también salen aquí, con el material que brilla.
func _flush(parent: Node3D, material: Material = null) -> void:
	if material:
		var pieces: Array = []
		for color: Color in _batches:
			pieces.append_array(_batches[color])
		_batches.clear()
		_batches[PETAL] = pieces
	for color: Color in _batches:
		var instance := MeshInstance3D.new()
		instance.mesh = PropFactory.merge(_batches[color])
		var outlined := color != LEAF_VEIN
		instance.material_override = material if material else ToonMaterials.toon(color, 0.3, outlined)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)
		_meshes.append(instance)
	_batches.clear()
	if not _bloom.is_empty():
		var flowers := MeshInstance3D.new()
		flowers.mesh = PropFactory.merge(_bloom)
		flowers.material_override = _bloom_material
		flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(flowers)
		_meshes.append(flowers)
		_bloom.clear()


func _part(parent: Node3D, mesh: Mesh, transform_: Transform3D, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = transform_
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_meshes.append(instance)
	return instance
