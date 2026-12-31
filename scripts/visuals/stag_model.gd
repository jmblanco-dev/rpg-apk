class_name StagModel
extends Node3D
## El Ciervo de Ceniza, jefe del capítulo 1 (docs/STORY.md §9): un ciervo grande de
## ceniza gris con grietas de brasa, ojos encendidos y una cornamenta enorme con las
## puntas al rojo. Piezas por código, unidas en una malla por color y por parte que
## se mueve: cuerpo, cuello y cabeza, y las cuatro patas (las anima StagAnimator).
## Mira hacia +Z.

const ASH := Color(0.5, 0.46, 0.44)
const ASH_DARK := Color(0.34, 0.31, 0.31)
const ASH_LIGHT := Color(0.66, 0.62, 0.58)
const BONE := Color(0.78, 0.74, 0.68)
const HOOF := Color(0.2, 0.18, 0.19)
const EMBER := Color(1.0, 0.48, 0.16)

## Altura de la cruz (para efectos y la barra).
const WITHERS := 1.75

var rig: Node3D
var body: Node3D
var neck: Node3D
var head: Node3D
## Patas: delantera izq., delantera der., trasera izq., trasera der. (pivote en la cadera).
var legs: Array[Node3D] = []

var _meshes: Array[MeshInstance3D] = []
var _glow_material: ShaderMaterial
var _glow := 1.0
var _built := false
var _batches: Dictionary = {}
var _ember_tips: Array[Vector3] = []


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


## Brillo de las brasas (0 = apagado, 1 = normal, >1 = furioso o cargando).
func set_glow(amount: float) -> void:
	if is_equal_approx(amount, _glow):
		return
	_glow = amount
	if _glow_material:
		_glow_material.set_shader_parameter(&"emission_energy", 2.6 * amount)


# --- Construcción -------------------------------------------------------------

func _build() -> void:
	_build_parts()
	# v1.0.1: todo en una malla menos las brasas, que set_glow enciende y apaga.
	_meshes = ModelMerger.whole(self, _meshes, [_glow_material])


func _build_parts() -> void:
	_built = true
	var shadow := ToonMaterials.make_blob_shadow(1.5)
	shadow.scale = Vector3(1.0, 1.0, 1.5)
	add_child(shadow)
	rig = _node(self, "Rig", Vector3.ZERO)
	body = _node(rig, "Body", Vector3.ZERO)
	_build_body()
	neck = _node(body, "Neck", Vector3(0, 1.72, 0.78))
	head = _node(neck, "Head", Vector3(0, 0.78, 0.36))
	_build_neck_and_head()
	var hips := [Vector3(-0.3, 1.25, 0.72), Vector3(0.3, 1.25, 0.72), Vector3(-0.3, 1.25, -0.72), Vector3(0.3, 1.25, -0.72)]
	for i in hips.size():
		var leg := _node(body, "Leg%d" % i, hips[i])
		_build_leg(leg, i < 2)
		legs.append(leg)
	for tip in _ember_tips:
		_glow_part(head, PropFactory.pebble(0), tip, Vector3(0.095, 0.095, 0.095))


func _build_body() -> void:
	_add(PropFactory.blob_mid(0, 0.08), _at(Vector3(0, 1.45, 0), Vector3(0.58, 0.55, 1.05)), ASH)
	_add(PropFactory.blob_mid(1, 0.08), _at(Vector3(0, 1.55, 0.62), Vector3(0.52, 0.6, 0.5)), ASH)
	_add(PropFactory.blob_mid(2, 0.08), _at(Vector3(0, 1.5, -0.72), Vector3(0.5, 0.52, 0.48)), ASH)
	_add(PropFactory.blob_mid(3, 0.05), _at(Vector3(0, 1.25, 0.2), Vector3(0.42, 0.28, 0.8)), ASH_LIGHT)
	# Cola corta y crin de ceniza a lo largo del lomo.
	_add(PropFactory.cone(6), _at(Vector3(0, 1.7, -1.18), Vector3(0.14, 0.34, 0.12), Vector3(-2.2, 0, 0)), ASH_LIGHT)
	# v1.2: crin alta y oscura (la cámara mira desde arriba: el lomo es lo que más se ve).
	for i in 7:
		var z := 0.95 - i * 0.3
		var tall := 0.56 - absf(i - 2.0) * 0.06
		_add(PropFactory.cone(5), _at(Vector3(0, 2.02 - absf(z) * 0.1 + tall * 0.3, z), Vector3(0.13, tall, 0.2), Vector3(-0.55, 0, 0)), ASH_DARK)
	# Melena de ceniza clara colgando del pecho.
	for i in 5:
		var x := (i - 2) * 0.17
		_add(PropFactory.cone(5), _at(Vector3(x, 1.28 - absf(x) * 0.3, 1.02 - absf(x) * 0.25), Vector3(0.16, 0.6 - absf(x) * 0.4, 0.14), Vector3(PI - 0.35, 0, x * 0.6)), ASH_LIGHT)
	# Lomo más oscuro, como una manta de ceniza: el cuerpo deja de ser de un solo gris.
	_add(PropFactory.blob_mid(1, 0.05), _at(Vector3(0, 1.72, -0.05), Vector3(0.5, 0.34, 1.12)), ASH_DARK)
	_flush(body)
	# El corazón de brasa asoma por el pecho, y la cola humea.
	_glow_part(body, PropFactory.pebble(0), Vector3(0, 1.62, 1.1), Vector3(0.16, 0.2, 0.08))
	_glow_part(body, PropFactory.pebble(1), Vector3(0, 1.86, -1.36), Vector3(0.08, 0.08, 0.08))
	# Grietas de brasa en los costados.
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var crack := _glow_part(body, PropFactory.box(), Vector3(side * 0.57, 1.5 + (i - 1) * 0.14, 0.35 - i * 0.42), Vector3(0.04, 0.08, 0.42))
			crack.rotation = Vector3(0.45 * (i - 1) + 0.2, 0, 0)
		# Una grieta sube por el lomo: se ve desde la cámara alta.
		var top := _glow_part(body, PropFactory.box(), Vector3(side * 0.34, 2.0, -0.1), Vector3(0.07, 0.06, 0.75))
		top.rotation = Vector3(0, side * 0.25, 0)


func _build_neck_and_head() -> void:
	# Cuello inclinado hacia delante y crin.
	_add(PropFactory.trunk(), _at(Vector3(0, 0.38, 0.14), Vector3(0.24, 0.85, 0.27), Vector3(0.42, 0, 0)), ASH)
	_add(PropFactory.blob_mid(1, 0.06), _at(Vector3(0, 0.1, 0.06), Vector3(0.34, 0.36, 0.34)), ASH_LIGHT)
	_flush(neck)
	# Cabeza alargada con hocico, orejas y ojos de brasa.
	_add(PropFactory.blob_mid(0, 0.04), _at(Vector3(0, 0.0, 0.05), Vector3(0.24, 0.24, 0.36)), ASH)
	_add(PropFactory.blob_mid(2, 0.04), _at(Vector3(0, -0.08, 0.36), Vector3(0.15, 0.14, 0.22)), ASH_LIGHT)
	_add(PropFactory.pebble(2), _at(Vector3(0, -0.04, 0.56), Vector3(0.07, 0.05, 0.04)), HOOF)
	# v1.2: testuz de hueso entre las cuernas, como una calavera a medio asomar.
	_add(PropFactory.blob_mid(1, 0.03), _at(Vector3(0, 0.15, 0.1), Vector3(0.2, 0.12, 0.3), Vector3(-0.2, 0, 0)), BONE)
	for side: float in [-1.0, 1.0]:
		_add(PropFactory.cone(6), _at(Vector3(side * 0.24, 0.16, -0.06), Vector3(0.08, 0.26, 0.05), Vector3(0, 0, side * -1.1)), ASH_DARK)
		_build_antler(side)
	_flush(head)
	for side: float in [-1.0, 1.0]:
		_glow_part(head, PropFactory.pebble(1), Vector3(side * 0.18, 0.05, 0.24), Vector3(0.08, 0.05, 0.06))


## Cornamenta: un tronco que sube hacia fuera y atrás, con cuatro puntas.
func _build_antler(side: float) -> void:
	# v1.2: más abierta y más gruesa, con seis puntas por lado en vez de cuatro.
	var points := [Vector3(side * 0.12, 0.2, -0.04), Vector3(side * 0.52, 0.66, -0.16), Vector3(side * 0.86, 1.12, -0.34), Vector3(side * 1.02, 1.6, -0.58)]
	for i in points.size() - 1:
		_segment(points[i], points[i + 1], 0.13 - i * 0.025, 0.105 - i * 0.025, BONE)
	var ends := [Vector3(side * 0.5, 1.06, 0.26), Vector3(side * 1.3, 1.34, -0.08), Vector3(side * 0.62, 1.52, 0.0), Vector3(side * 0.84, 1.98, -0.76), Vector3(side * 1.34, 1.78, -0.42), Vector3(side * 0.24, 0.6, 0.3)]
	var roots := [points[1], points[2], points[2], points[3], points[3], points[0]]
	for i in ends.size():
		_segment(roots[i], ends[i], 0.08, 0.035, BONE)
	_ember_tips.append_array(ends)
	_ember_tips.append(points[3])


func _build_leg(leg: Node3D, front: bool) -> void:
	var knee := Vector3(0, -0.62, 0.08 if front else -0.12)
	var ankle := Vector3(0, -1.08, 0.0 if front else 0.08)
	var foot := Vector3(0, -1.25, 0.04)
	_segment(Vector3.ZERO, knee, 0.16, 0.1, ASH)
	_segment(knee, ankle, 0.09, 0.07, ASH)
	_segment(ankle, foot, 0.07, 0.06, ASH_DARK)
	_add(PropFactory.pebble(3), _at(foot + Vector3(0, 0.0, 0.03), Vector3(0.12, 0.08, 0.15)), HOOF)
	# v1.2: mechón de ceniza en el menudillo.
	_add(PropFactory.cone(5), _at(ankle + Vector3(0, -0.02, -0.07), Vector3(0.09, 0.26, 0.09), Vector3(PI - 0.5, 0, 0)), ASH_LIGHT)
	_flush(leg)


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
	mesh.rings = 1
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
		instance.material_override = ToonMaterials.toon(color, 0.3, color != HOOF)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)
		_meshes.append(instance)
	_batches.clear()


func _glow_part(parent: Node3D, mesh: Mesh, at: Vector3, scale_: Vector3) -> MeshInstance3D:
	if _glow_material == null:
		_glow_material = ToonMaterials.toon(EMBER, 0.2, false, EMBER, 2.6).duplicate() as ShaderMaterial
	var material := _glow_material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.scale = scale_
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_meshes.append(instance)
	return instance
