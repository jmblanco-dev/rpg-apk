class_name SlimeModel
extends Node3D
## Modelo provisional de slime: cuerpo gelatinoso con brillo, ojos con cejas
## enfadadas y un brote de musgo en la cabeza (identidad del bosque de Éter).
## `rig` tiene el pivote en el suelo: escalarlo aplasta/estira sin hundirse.
## Mira hacia +Z.

## Aspecto (v1.2). Los dos jefes dejan de ser un limo agrandado:
##   KING: corona ladeada con gemas, cuello de armiño, colmillos y lo que se tragó (una
##         espada y un hueso) asomando del gel.
##   GUARD: yelmo de hierro con cimera, nasal y hombreras remachadas.
enum Look { COMMON, KING, GUARD }

@export var look: Look = Look.COMMON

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
		if look == Look.COMMON:
			_part(rig, _capsule(0.03, 0.22), dark, Vector3(0.2 * side, 0.8, 0.49), Vector3.ONE, Vector3(0, 0, PI * 0.5 - 0.45 * side))
		else:
			# Ceño de jefe: cejas gruesas caídas hacia el centro.
			_part(rig, _capsule(0.045, 0.28), dark, Vector3(0.2 * side, 0.76, 0.5), Vector3.ONE, Vector3(0, 0, PI * 0.5 + 0.5 * side))
	match look:
		Look.KING:
			_build_king(accent, dark)
			_meshes = ModelMerger.whole(self, _meshes)
			return
		Look.GUARD:
			_build_guard(accent, dark)
			_meshes = ModelMerger.whole(self, _meshes)
			return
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
	# v1.0.1: todas las piezas en una malla, con lo propio de cada una en el vértice.
	_meshes = ModelMerger.whole(self, _meshes)


static func _cone(radius: float, height: float, segments: int = 6) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


static func _tube(top: float, bottom: float, height: float, segments: int = 10) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


## Rey Limo: la corona es lo que ve la cámara alta; el armiño y los colmillos, de frente.
func _build_king(accent: Color, dark: Material) -> void:
	var gold := ToonMaterials.toon(accent, 0.4, true, Color.BLACK, 1.0, 0.55)
	var gem_color := Color(0.95, 0.22, 0.36)
	var gem := ToonMaterials.toon(gem_color, 0.5, true, gem_color, 0.8, 0.7)
	var white := ToonMaterials.toon(Color(0.96, 0.94, 0.9), 0.3, true)
	var steel := ToonMaterials.toon(Color(0.78, 0.82, 0.9), 0.4, true, Color.BLACK, 1.0, 0.5)
	# Boca abierta con dos colmillos.
	_part(rig, _sphere(0.1, 8), dark, Vector3(0, 0.4, 0.56), Vector3(1.9, 0.9, 0.5))
	for side in [-1.0, 1.0]:
		_part(rig, _cone(0.035, 0.11), white, Vector3(0.1 * side, 0.43, 0.6), Vector3.ONE, Vector3(PI, 0, 0))
	# Corona ladeada, medio hundida en el gel, con su forro y cinco puntas.
	var crown := Node3D.new()
	crown.name = "Crown"
	crown.position = Vector3(0.03, 0.96, -0.02)
	crown.rotation = Vector3(0.1, 0, -0.16)
	rig.add_child(crown)
	_part(crown, _tube(0.33, 0.29, 0.14), gold, Vector3.ZERO)
	_part(crown, _sphere(0.27, 8), ToonMaterials.toon(Color(0.62, 0.12, 0.2), 0.3, true), Vector3(0, 0.06, 0), Vector3(1.0, 0.5, 1.0))
	for i in 5:
		var angle := TAU * i / 5.0 + PI * 0.5
		var out := Vector3(cos(angle), 0, sin(angle))
		_part(crown, _cone(0.085, 0.26), gold, out * 0.3 + Vector3(0, 0.19, 0), Vector3.ONE, Vector3(out.z * 0.25, 0, -out.x * 0.25))
		_part(crown, _sphere(0.05, 6), gem, out * 0.31 + Vector3(0, 0.33, 0))
	_part(crown, _sphere(0.07, 8), gem, Vector3(0, 0.0, 0.32), Vector3(1.0, 1.2, 0.6))
	# Cuello de armiño alrededor de la falda.
	for i in 8:
		var angle := TAU * i / 8.0 + 0.39
		var out := Vector3(cos(angle), 0, sin(angle))
		_part(rig, _sphere(0.14, 6), white, out * 0.6 + Vector3(0, 0.2, 0), Vector3(1.1, 0.8, 1.1))
		_part(rig, _box(Vector3(0.05, 0.05, 0.05)), dark, out * 0.72 + Vector3(0, 0.24, 0), Vector3.ONE, Vector3(0, -angle, 0))
	# Lo que se tragó: una espada clavada por detrás y un hueso a un lado.
	var sword := Node3D.new()
	sword.position = Vector3(0.36, 0.86, -0.3)
	sword.rotation = Vector3(-0.5, 0.3, -0.6)
	rig.add_child(sword)
	_part(sword, _box(Vector3(0.07, 0.34, 0.025)), steel, Vector3(0, 0.1, 0))
	_part(sword, _box(Vector3(0.22, 0.045, 0.05)), gold, Vector3(0, 0.29, 0))
	_part(sword, _tube(0.025, 0.025, 0.14, 6), ToonMaterials.toon(Color(0.42, 0.27, 0.18), 0.3, false), Vector3(0, 0.38, 0))
	_part(sword, _sphere(0.04, 6), gold, Vector3(0, 0.46, 0))
	var bone := Node3D.new()
	bone.position = Vector3(-0.5, 0.74, -0.12)
	bone.rotation = Vector3(0.2, 0, 0.9)
	rig.add_child(bone)
	_part(bone, _capsule(0.035, 0.34), white, Vector3(0, 0.1, 0))
	for side in [-1.0, 1.0]:
		_part(bone, _sphere(0.045, 6), white, Vector3(0.035 * side, 0.27, 0))


## Guardián de gel: un limo de la Penumbra con yelmo. El hierro oscuro lo separa del gel gris.
func _build_guard(accent: Color, dark: Material) -> void:
	var iron := ToonMaterials.toon(Color(0.27, 0.28, 0.34), 0.4, true, Color.BLACK, 1.0, 0.5)
	var trim := ToonMaterials.toon(accent, 0.4, true, accent, 0.5, 0.6)
	# Boca recta, apretada.
	_part(rig, _capsule(0.04, 0.26), dark, Vector3(0, 0.4, 0.58), Vector3.ONE, Vector3(0, 0, PI * 0.5))
	# Yelmo: casquete, ala, nasal y remaches.
	_part(rig, _sphere(0.5, 12), iron, Vector3(0, 0.8, 0), Vector3(1.06, 0.66, 1.06))
	_part(rig, _tube(0.55, 0.58, 0.08, 12), iron, Vector3(0, 0.84, 0))
	_part(rig, _box(Vector3(0.09, 0.34, 0.06)), iron, Vector3(0, 0.68, 0.585), Vector3.ONE, Vector3(-0.22, 0, 0))
	for i in 6:
		var angle := TAU * (i + 0.5) / 6.0
		_part(rig, _sphere(0.045, 6), trim, Vector3(cos(angle) * 0.57, 0.85, sin(angle) * 0.57))
	# Cimera: una cresta de púas de delante atrás.
	for i in 4:
		var z := 0.27 - i * 0.18
		_part(rig, _cone(0.075, 0.3 - absf(i - 1.5) * 0.05, 5), trim, Vector3(0, 1.2 - z * z * 0.6, z), Vector3(0.6, 1.0, 1.2), Vector3(-0.25, 0, 0))
	# Hombreras remachadas a los lados.
	for side in [-1.0, 1.0]:
		_part(rig, _sphere(0.3, 8), iron, Vector3(0.6 * side, 0.42, -0.02), Vector3(0.45, 0.85, 0.95))
		_part(rig, _sphere(0.05, 6), trim, Vector3(0.74 * side, 0.46, -0.02))
		_part(rig, _box(Vector3(0.05, 0.1, 0.5)), iron, Vector3(0.7 * side, 0.2, -0.02))
