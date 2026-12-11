class_name DummyModel
extends Node3D
## Muñeco de entrenamiento: poste de madera, cuerpo de paja atado, cabeza de
## saco con cara cosida y una diana en el pecho. `rig` pivota en la base del
## poste (se tambalea al recibir golpes). Mira hacia +Z.

const WOOD := Color(0.6, 0.43, 0.3)
const STRAW := Color(0.93, 0.78, 0.42)
const SACK := Color(0.86, 0.76, 0.6)
const ROPE := Color(0.55, 0.4, 0.28)
const TARGET_RED := Color(0.86, 0.26, 0.24)

var rig: Node3D
var _meshes: Array[MeshInstance3D] = []
var _built := false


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


func _build() -> void:
	_built = true
	add_child(ToonMaterials.make_blob_shadow(0.55))
	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)
	# Base: tocón donde se clava el poste.
	_part(PropFactory.trunk(), Vector3(0, 0.12, 0), Vector3(0.42, 0.24, 0.42), WOOD.darkened(0.15))
	_part(PropFactory.box(), Vector3(0, 0.75, 0), Vector3(0.1, 1.3, 0.1), WOOD)
	# Brazos: travesaño con paja en las puntas.
	_part(PropFactory.box(), Vector3(0, 1.12, 0), Vector3(1.05, 0.08, 0.08), WOOD)
	for side: float in [-1.0, 1.0]:
		_part(PropFactory.blob(1), Vector3(side * 0.55, 1.12, 0), Vector3(0.12, 0.1, 0.1), STRAW)
	# Cuerpo de paja con cuerdas y diana.
	_part(PropFactory.blob(2), Vector3(0, 0.95, 0), Vector3(0.3, 0.38, 0.24), STRAW)
	for y in [0.75, 1.15]:
		_part(PropFactory.trunk(), Vector3(0, y, 0), Vector3(0.29, 0.04, 0.23), ROPE)
	_part(_disc(), Vector3(0, 0.97, 0.22), Vector3(0.17, 1, 0.17), Color(0.96, 0.94, 0.88), Vector3(PI * 0.5, 0, 0))
	_part(_disc(), Vector3(0, 0.97, 0.235), Vector3(0.11, 1, 0.11), TARGET_RED, Vector3(PI * 0.5, 0, 0))
	_part(_disc(), Vector3(0, 0.97, 0.25), Vector3(0.045, 1, 0.045), Color(0.96, 0.94, 0.88), Vector3(PI * 0.5, 0, 0))
	# Cabeza de saco: ojos en cruz y boca cosida.
	_part(PropFactory.blob(0, 0.05), Vector3(0, 1.48, 0), Vector3(0.2, 0.21, 0.19), SACK)
	_part(PropFactory.trunk(), Vector3(0, 1.32, 0), Vector3(0.12, 0.05, 0.12), ROPE)
	for side: float in [-1.0, 1.0]:
		for tilt: float in [-0.7, 0.7]:
			_part(PropFactory.box(), Vector3(0.075 * side, 1.52, 0.18), Vector3(0.07, 0.016, 0.02), ROPE.darkened(0.3), Vector3(0, 0, tilt))
	_part(PropFactory.box(), Vector3(0, 1.41, 0.18), Vector3(0.1, 0.016, 0.02), ROPE.darkened(0.3))


func _part(mesh: Mesh, at: Vector3, scale_: Vector3, color: Color, rotation_: Vector3 = Vector3.ZERO) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = ToonMaterials.toon(color, 0.25, scale_.length() > 0.3)
	instance.position = at
	instance.scale = scale_
	instance.rotation = rotation_
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(instance)
	_meshes.append(instance)


static var _disc_mesh: CylinderMesh


static func _disc() -> Mesh:
	if _disc_mesh == null:
		_disc_mesh = CylinderMesh.new()
		_disc_mesh.top_radius = 1.0
		_disc_mesh.bottom_radius = 1.0
		_disc_mesh.height = 0.02
		_disc_mesh.radial_segments = 18
	return _disc_mesh
