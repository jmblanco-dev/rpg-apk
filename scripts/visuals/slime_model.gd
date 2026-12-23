class_name SlimeModel
extends Node3D
## Modelo provisional de slime: cuerpo gelatinoso con brillo, ojos con cejas
## enfadadas y un brote de musgo en la cabeza (identidad del bosque de Éter).
## `rig` tiene el pivote en el suelo: escalarlo aplasta/estira sin hundirse.
## Mira hacia +Z.

var rig: Node3D
var body: MeshInstance3D
var shadow: MeshInstance3D

var _meshes: Array[MeshInstance3D] = []
var _body_color := Color(0.4, 0.85, 0.4)
var _built := false


func _ready() -> void:
	# v1.0: dentro de un enemigo no se monta aquí: Enemy._ready llama a apply_data justo
	# después con sus colores, y se montaba dos veces (la mitad del coste de cada enemigo).
	if not _built and not get_parent() is Enemy:
		_build()


func apply_data(data: EnemyData) -> void:
	_body_color = data.body_color
	if _built:
		for child in get_children():
			child.free()
		_meshes.clear()
	_build(data.accent_color)


func _process(_delta: float) -> void:
	# La sombra se encoge y aclara cuando el slime salta.
	if rig and shadow:
		var air := clampf(rig.position.y / 1.4, 0.0, 1.0)
		shadow.scale = Vector3.ONE * 0.72 * lerpf(1.0, 0.55, air) * Vector3(rig.scale.x, 1.0, rig.scale.z)
		shadow.transparency = air * 0.5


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


func _part(parent: Node3D, mesh: Mesh, material: Material, at: Vector3, scale_: Vector3 = Vector3.ONE, rotation_: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.scale = scale_
	instance.rotation = rotation_
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_meshes.append(instance)
	return instance


## Cápsula fina (cejas y boca): la de Godot trae 64 lados y miles de triángulos.
static func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1
	return mesh


static func _sphere(radius: float, segments: int = 22) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = maxi(4, int(segments / 2.0))
	return mesh


func _build(accent: Color = Color(0.3, 0.65, 0.25)) -> void:
	_built = true
	shadow = ToonMaterials.make_blob_shadow(0.72)
	add_child(shadow)
	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)
	var gel := ToonMaterials.toon(_body_color, 0.8, true, Color.BLACK, 1.0, 1.0)
	body = _part(rig, _sphere(0.62, 18), gel, Vector3(0, 0.5, 0), Vector3(1.0, 0.82, 1.0))
	_part(rig, _sphere(0.68, 16), ToonMaterials.toon(_body_color.darkened(0.12), 0.4, true), Vector3(0, 0.1, 0), Vector3(1.0, 0.2, 1.0))
	# Brillos falsos (reflejo de ventana) para la sensación de gelatina.
	var shine := ToonMaterials.unshaded(Color(1, 1, 1))
	_part(rig, _sphere(0.11, 10), shine, Vector3(-0.26, 0.84, 0.3), Vector3(1.1, 0.6, 0.5), Vector3(0, 0, 0.55))
	_part(rig, _sphere(0.05, 8), shine, Vector3(-0.4, 0.7, 0.38))
	# Cara: ojos grandes con pupila y brillo, cejas enfadadas, boca.
	var white := ToonMaterials.unshaded(Color(1, 1, 1))
	var dark := ToonMaterials.unshaded(Color(0.1, 0.06, 0.12))
	for side in [-1.0, 1.0]:
		_part(rig, _sphere(0.15, 10), ToonMaterials.toon(Color(1, 1, 1), 0.0, true), Vector3(0.2 * side, 0.6, 0.47), Vector3(1, 1.12, 0.55))
		_part(rig, _sphere(0.085, 8), dark, Vector3(0.19 * side, 0.58, 0.55), Vector3(1, 1.2, 0.55))
		_part(rig, _sphere(0.03, 6), white, Vector3(0.19 * side - 0.03, 0.63, 0.6))
		var brow := _capsule(0.03, 0.22)
		_part(rig, brow, dark, Vector3(0.2 * side, 0.8, 0.49), Vector3.ONE, Vector3(0, 0, PI * 0.5 - 0.45 * side))
	var mouth := _capsule(0.035, 0.18)
	_part(rig, mouth, dark, Vector3(0, 0.41, 0.58), Vector3.ONE, Vector3(0, 0, PI * 0.5))
	# Brote de musgo.
	var stem := CylinderMesh.new()
	stem.top_radius = 0.025
	stem.bottom_radius = 0.04
	stem.height = 0.22
	stem.radial_segments = 8
	_part(rig, stem, ToonMaterials.toon(accent.darkened(0.25), 0.2, true), Vector3(0.05, 1.04, -0.02), Vector3.ONE, Vector3(0, 0, -0.2))
	var leaf := ToonMaterials.toon(accent, 0.3, true)
	_part(rig, _sphere(0.1, 12), leaf, Vector3(0.16, 1.15, -0.02), Vector3(1.5, 0.38, 0.85), Vector3(0, 0, 0.5))
	_part(rig, _sphere(0.09, 12), leaf, Vector3(-0.04, 1.17, 0.0), Vector3(1.4, 0.38, 0.85), Vector3(0, 0.4, -0.6))
	# Piezas del mismo material, en una malla (v0.99.1). El cuerpo va aparte: tiene brillo.
	_meshes = ModelMerger.rig(self, ModelMerger.merge(_meshes, [body], true), [body])
