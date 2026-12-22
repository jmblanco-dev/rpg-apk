class_name RootModel
extends Node3D
## La Raíz Apagada: un tocón gris con un solo ojo de Penumbra, brazos-raíz
## con garras y raíces que se hunden en el suelo. Todo hecho con primitivas.
## v0.51.0 (subjefe del bosque): un núcleo de Penumbra brilla en el corte de arriba,
## lo que más ve la cámara alta, y grietas violetas recorren la corteza. Coste rebajado
## de ~19 000 a menos de 1 500 triángulos (juntas bajas, tramos sin tapas).
## Las piezas fijas se agrupan por color en pocas mallas (pocas llamadas de
## dibujo en el móvil); sólo se mueven el cuerpo, los brazos y el ojo.
##
##   rig ─ body (tronco, corte, ramas, cara) ─ eye
##       └ arms[0], arms[1]  (pivote en el hombro)
##   ground_roots (fuera de rig: no se hunden con el cuerpo)
##
## `rig` tiene el pivote en el suelo. Mira hacia +Z.

const BARK := Color(0.47, 0.42, 0.39)
const BARK_DARK := Color(0.32, 0.28, 0.27)
const HEARTWOOD := Color(0.66, 0.59, 0.5)
const ASH_MOSS := Color(0.56, 0.58, 0.53)
const VOID := Color(0.09, 0.06, 0.11)
## Luz de la Penumbra (violeta). El ojo y los brotes.
const GLOW := Color(0.68, 0.42, 1.0)
const TRUNK_HEIGHT := 1.9

var rig: Node3D
var body: Node3D
var eye: MeshInstance3D
var arms: Array[Node3D] = []
var ground_roots: Node3D
var shadow: MeshInstance3D

var _meshes: Array[MeshInstance3D] = []
var _glow_materials: Array[ShaderMaterial] = []
var _glow := 1.0
var _built := false
## Piezas pendientes de unir, por color: {Color: [[Mesh, Transform3D], …]}.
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


## Brillo del ojo y los brotes (0 = apagado, 1 = normal, >1 = furioso).
func set_glow(amount: float) -> void:
	if is_equal_approx(amount, _glow):
		return
	_glow = amount
	for material in _glow_materials:
		material.set_shader_parameter(&"emission_energy", 2.4 * amount)


# --- Construcción -------------------------------------------------------------

func _build() -> void:
	_built = true
	shadow = ToonMaterials.make_blob_shadow(2.1)
	add_child(shadow)
	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)
	body = Node3D.new()
	body.name = "Body"
	body.rotation = Vector3(0.04, 0.0, -0.05)
	rig.add_child(body)
	ground_roots = Node3D.new()
	ground_roots.name = "GroundRoots"
	add_child(ground_roots)

	_build_trunk()
	_build_face()
	_flush(body)
	# Seis raíces con un hueco delante, para que no tapen la cara.
	for i in 6:
		var angle := PI * 0.5 + deg_to_rad(40.0) + deg_to_rad(280.0) * i / 5.0
		_root(angle, 1.5 + 0.35 * (i % 2), 0.3)
	_flush(ground_roots)
	for side: float in [-1.0, 1.0]:
		arms.append(_build_arm(side))
	# Piezas de varios pivotes en una malla con esqueleto (v0.99.1).
	_meshes = ModelMerger.rig(self, ModelMerger.merge(_meshes, [], true))


func _build_trunk() -> void:
	_add(_cylinder(0.8, 1.0, TRUNK_HEIGHT, 11, 0.05, 3), Transform3D(Basis(), Vector3(0, TRUNK_HEIGHT * 0.5, 0)), BARK)
	# Vetas de corteza: costillas verticales algo más oscuras.
	for i in 9:
		var angle := TAU * i / 9.0 + 0.2
		var radius := 0.9
		var rib := Transform3D(Basis(Vector3.UP, -angle) * Basis.from_scale(Vector3(0.12, 0.85 + 0.15 * (i % 3), 0.1)), Vector3(cos(angle) * radius, 0.85, sin(angle) * radius))
		if sin(angle) > 0.55:
			continue  # Deja libre la cara.
		_add(PropFactory.box(), rib.scaled_local(Vector3(1.6, 1.0, 1.6)), BARK_DARK)
	# Corte de arriba: anillo claro y astillas rotas.
	_add(_cylinder(0.72, 0.76, 0.1, 11), Transform3D(Basis(), Vector3(0, TRUNK_HEIGHT - 0.02, 0)), HEARTWOOD)
	for i in 8:
		var angle := TAU * i / 8.0 + 0.4
		var height := 0.32 + 0.38 * absf(sin(i * 2.3))
		var outward := Vector3(cos(angle), 0, sin(angle))
		var basis := Basis(outward.cross(Vector3.UP).normalized(), -0.22) * Basis.from_scale(Vector3(0.2, height, 0.16))
		_add(_spike(5), Transform3D(basis, outward * 0.6 + Vector3(0, TRUNK_HEIGHT + height * 0.45, 0)), BARK_DARK if i % 3 else HEARTWOOD)
	# Núcleo de Penumbra en el corte: un pozo oscuro y un cristal que late. Desde la
	# cámara alta es lo primero que se ve: dice «esto es la fuente de la Penumbra».
	_add(_cylinder(0.46, 0.5, 0.06, 8, 0.0, 1), Transform3D(Basis(), Vector3(0, TRUNK_HEIGHT + 0.02, 0)), VOID)
	_add(_spike(5), Transform3D(Basis.from_scale(Vector3(0.26, 0.8, 0.26)), Vector3(0, TRUNK_HEIGHT + 0.38, 0)), GLOW)
	for i in 3:
		var angle := TAU * i / 3.0 + 0.5
		var tilt := Basis(Vector3(cos(angle), 0, sin(angle)).cross(Vector3.UP).normalized(), 0.45)
		_add(_spike(4), Transform3D(tilt * Basis.from_scale(Vector3(0.12, 0.42, 0.12)), Vector3(cos(angle) * 0.22, TRUNK_HEIGHT + 0.2, sin(angle) * 0.22)), GLOW)
	# Grietas violetas en la corteza (a los lados y detrás: la cara queda limpia).
	for i in 4:
		var angle := TAU * (i + 0.5) / 4.0 + 0.9
		if sin(angle) > 0.4:
			continue
		var crack := Basis(Vector3.UP, -angle + PI * 0.5) * Basis(Vector3.BACK, 0.12 * (1 - 2 * (i % 2)))
		_add(PropFactory.box(), Transform3D(crack * Basis.from_scale(Vector3(0.05, 0.9, 0.07)), Vector3(cos(angle) * 0.93, 0.95, sin(angle) * 0.93)), GLOW)
	# Ramas secas con un brote de Penumbra en la punta.
	for spec: Array in [[Vector3(0.42, TRUNK_HEIGHT + 0.2, -0.25), Vector3(0.35, 1.0, -0.25), 0.8], [Vector3(-0.38, TRUNK_HEIGHT + 0.15, 0.05), Vector3(-0.5, 1.0, 0.2), 0.62]]:
		var from: Vector3 = spec[0]
		var to: Vector3 = from + (spec[1] as Vector3).normalized() * float(spec[2])
		_segment(from, to, 0.09, 0.045, BARK_DARK)
		_add(_low_sphere(), Transform3D(Basis.from_scale(Vector3.ONE * 0.15), to), GLOW)
	# (v0.51.0: sin el musgo de detrás; casi no se veía y costaba 130 triángulos.)


func _build_face() -> void:
	var face := Vector3(0, 1.2, 0.86)
	# Cuenca hundida, el ojo y la pupila rasgada.
	_add(_mid_sphere(), Transform3D(Basis() * Basis.from_scale(Vector3(0.42, 0.36, 0.2)), face + Vector3(0, 0.1, 0.0)), VOID)
	eye = _glow_part(body, _mid_sphere(), face + Vector3(0, 0.1, 0.1), Vector3(0.28, 0.25, 0.12))
	_add(_low_sphere(), Transform3D(Basis() * Basis.from_scale(Vector3(0.07, 0.17, 0.05)), face + Vector3(0, 0.1, 0.2)), VOID)
	# Cejas de corteza, ceño fruncido.
	for side: float in [-1.0, 1.0]:
		var brow := Basis(Vector3.BACK, -0.38 * side) * Basis.from_scale(Vector3(0.48, 0.13, 0.2))
		_add(PropFactory.box(), Transform3D(brow, face + Vector3(0.27 * side, 0.5, 0.06)), BARK_DARK)
	# Boca: grieta oscura con astillas arriba y abajo.
	_add(_low_sphere(), Transform3D(Basis() * Basis.from_scale(Vector3(0.36, 0.13, 0.12)), face + Vector3(0, -0.42, 0.02)), VOID)
	for i in 6:
		var x := -0.25 + i * 0.1
		var upper := i % 2 == 0
		var tooth := Basis(Vector3.BACK, PI if upper else 0.0) * Basis.from_scale(Vector3(0.06, 0.13, 0.06))
		_add(_spike(4), Transform3D(tooth, face + Vector3(x, -0.34 if upper else -0.5, 0.1)), HEARTWOOD)


## Raíz que sale del tronco, se arquea sobre el suelo y se hunde en él.
func _root(angle: float, length: float, thickness: float) -> void:
	var segments := 5
	var previous := Vector3(cos(angle) * 0.75, 0.45, sin(angle) * 0.75)
	for i in segments:
		var k := float(i + 1) / segments
		var wobble := sin(angle * 3.0 + k * 5.0) * 0.18 * k
		var reach := 0.75 + length * k
		var height := 0.45 * (1.0 - k) + 0.22 * sin(PI * k) - 0.08 * k
		var point := Vector3(cos(angle + wobble) * reach, height, sin(angle + wobble) * reach)
		var radius := thickness * (1.0 - k * 0.7)
		_segment(previous, point, radius * 1.05, radius, BARK)
		# (Sin nudos: los tramos se solapan; a ras de suelo no se ve la junta.)
		previous = point


## Brazo-raíz con tres garras. Devuelve el pivote del hombro.
func _build_arm(side: float) -> Node3D:
	var arm := Node3D.new()
	arm.name = "Arm%s" % ("R" if side > 0 else "L")
	arm.position = Vector3(side * 0.82, 1.35, 0.05)
	body.add_child(arm)
	var previous := Vector3.ZERO
	var segments := 4
	for i in segments:
		var t := float(i + 1) / segments
		var point := Vector3(side * (0.45 * t + 0.35 * t * t), 0.45 * sin(PI * t * 0.85) - 0.35 * t * t, 0.55 * t)
		var radius := 0.22 * (1.0 - t * 0.55)
		_segment(previous, point, radius * 1.1, radius, BARK)
		# Nudo sólo en el codo: es la junta que más se dobla.
		if i == 1:
			_add(_low_sphere(), Transform3D(Basis().scaled(Vector3.ONE * radius * 0.98), point), BARK)
		previous = point
	for f in 3:
		var direction := Vector3(side * 0.55, -0.55 + f * 0.3, 0.65).normalized()
		_segment(previous, previous + direction * 0.42, 0.09, 0.0, BARK_DARK, _spike(5))
	_flush(arm)
	return arm


# --- Utilidades ---------------------------------------------------------------

## Tramo entre dos puntos (cilindro estrechado; o `mesh` alineada con Y).
func _segment(from: Vector3, to: Vector3, bottom: float, top: float, color: Color, mesh: Mesh = null) -> void:
	var axis := to - from
	var length := axis.length()
	if length < 0.001:
		return
	var y := axis / length
	var helper := Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT
	var x := helper.cross(y).normalized()
	var z := x.cross(y)
	var basis := Basis(x, y, z)
	if mesh == null:
		var ratio := clampf(top / maxf(bottom, 0.001), 0.0, 1.0)
		mesh = _unit_cylinder(ratio, false)
		basis = basis * Basis.from_scale(Vector3(bottom, length * 1.12, bottom))
	else:
		basis = basis * Basis.from_scale(Vector3(bottom, length, bottom))
	_add(mesh, Transform3D(basis, (from + to) * 0.5), color)


func _add(mesh: Mesh, transform_: Transform3D, color: Color) -> void:
	if not _batches.has(color):
		_batches[color] = []
	_batches[color].append([mesh, transform_])


## Une las piezas pendientes en una malla por color bajo `parent`.
func _flush(parent: Node3D) -> void:
	for color: Color in _batches:
		var instance := MeshInstance3D.new()
		instance.mesh = PropFactory.merge(_batches[color])
		# Lo que brilla (núcleo, grietas, brotes) comparte el material del ojo.
		instance.material_override = _glow_material() if color == GLOW else ToonMaterials.toon(color, 0.3, color != VOID)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)
		_meshes.append(instance)
	_batches.clear()


## Material de lo que brilla: uno por Raíz (set_glow lo cambia sin tocar las demás).
func _glow_material() -> ShaderMaterial:
	if _glow_materials.is_empty():
		_glow_materials.append(ToonMaterials.toon(GLOW, 0.2, false, GLOW, 2.4).duplicate() as ShaderMaterial)
	return _glow_materials[0]


func _glow_part(parent: Node3D, mesh: Mesh, at: Vector3, scale_: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _glow_material()
	instance.position = at
	instance.scale = scale_
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_meshes.append(instance)
	return instance


static func _cylinder(top: float, bottom: float, height: float, segments: int, jitter: float = 0.03, rings: int = 2) -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = rings
	return PropFactory.smooth(mesh, jitter, segments)


static var _unit_cylinders: Dictionary = {}


## Cilindro de altura 1 y radio de base 1 (se escala por tramo); cacheado por
## estrechamiento. Los tramos de raíz van sin tapas: se solapan y nunca se ven sus bocas.
static func _unit_cylinder(top_ratio: float, capped: bool) -> Mesh:
	var key := "%.1f_%s" % [snappedf(top_ratio, 0.1), capped]
	if not _unit_cylinders.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = snappedf(top_ratio, 0.1)
		mesh.bottom_radius = 1.0
		mesh.height = 1.0
		mesh.radial_segments = 6
		mesh.rings = 0
		mesh.cap_top = capped
		mesh.cap_bottom = capped
		_unit_cylinders[key] = mesh
	return _unit_cylinders[key]


static var _sphere_mesh: SphereMesh
static var _spikes: Dictionary = {}


## Cono de una sola banda y sin base (astillas, dientes, garras, cristales): la mitad
## de triángulos que PropFactory.cone, que lleva anillos para deformarse.
static func _spike(segments: int) -> Mesh:
	if not _spikes.has(segments):
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = 1.0
		mesh.height = 1.0
		mesh.radial_segments = segments
		mesh.rings = 0
		mesh.cap_top = false
		mesh.cap_bottom = false
		_spikes[segments] = mesh
	return _spikes[segments]
static var _low: SphereMesh
static var _mid: SphereMesh


## Esfera de radio 1 muy baja (nudos, musgo, pupila): ~48 triángulos.
static func _low_sphere() -> Mesh:
	if _low == null:
		_low = SphereMesh.new()
		_low.radius = 1.0
		_low.height = 2.0
		_low.radial_segments = 8
		_low.rings = 3
	return _low


## Esfera de radio 1 media (cuenca, ojo, boca): ~120 triángulos.
static func _mid_sphere() -> Mesh:
	if _mid == null:
		_mid = SphereMesh.new()
		_mid.radius = 1.0
		_mid.height = 2.0
		_mid.radial_segments = 12
		_mid.rings = 5
	return _mid


static func _sphere(radius: float) -> Mesh:
	if _sphere_mesh == null:
		_sphere_mesh = SphereMesh.new()
		_sphere_mesh.radius = 1.0
		_sphere_mesh.height = 2.0
		_sphere_mesh.radial_segments = 14
		_sphere_mesh.rings = 7
	if is_equal_approx(radius, 1.0):
		return _sphere_mesh
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	return mesh
