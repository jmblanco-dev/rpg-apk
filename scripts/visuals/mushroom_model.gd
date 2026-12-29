class_name MushroomModel
extends Node3D
## Modelo provisional del hongo lanzaesporas: pie rechoncho con cara, gran
## sombrero con motas y dos patitas. Misma interfaz que SlimeModel
## (rig, flash, set_overlay, apply_data). `cap` es el pivote del sombrero
## (se hincha al cargar el disparo). Mira hacia +Z.

var rig: Node3D
var cap: Node3D
var stem: Node3D
var foot_l: Node3D
var foot_r: Node3D

var _meshes: Array[MeshInstance3D] = []
var _cap_color := Color(0.62, 0.35, 0.85)
var _stem_color := Color(0.98, 0.9, 0.76)
var _built := false


func _ready() -> void:
	# v1.0: dentro de un enemigo no se monta aquí: Enemy._ready llama a apply_data justo
	# después con sus colores, y se montaba dos veces (la mitad del coste de cada enemigo).
	if not _built and not get_parent() is Enemy:
		_build()


func apply_data(data: EnemyData) -> void:
	_cap_color = data.body_color
	_stem_color = data.accent_color
	if _built:
		for child in get_children():
			child.free()
		_meshes.clear()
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


func _pivot(parent: Node3D, node_name: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	parent.add_child(node)
	return node


func _build() -> void:
	_build_parts()
	# Piezas del mismo pivote y material, en una malla: menos llamadas de dibujo.
	_meshes = ModelMerger.rig(self, ModelMerger.merge(_meshes, [], true))


func _build_parts() -> void:
	_built = true
	add_child(ToonMaterials.make_blob_shadow(0.6))
	rig = _pivot(self, "Rig", Vector3.ZERO)
	var stem_material := ToonMaterials.toon(_stem_color, 0.35, true)
	var dark := ToonMaterials.unshaded(Color(0.1, 0.06, 0.12))
	var white := ToonMaterials.unshaded(Color(1, 1, 1))
	# Patitas.
	foot_l = _pivot(rig, "FootL", Vector3(0.17, 0.1, 0.04))
	foot_r = _pivot(rig, "FootR", Vector3(-0.17, 0.1, 0.04))
	for foot in [foot_l, foot_r]:
		_part(foot, SlimeModel._sphere(0.13, 12), ToonMaterials.toon(_stem_color.darkened(0.2), 0.3, true), Vector3.ZERO, Vector3(1.0, 0.7, 1.3))
	# Pie con cara.
	stem = _pivot(rig, "Stem", Vector3(0, 0.12, 0))
	var body := CapsuleMesh.new()
	body.radius = 0.34
	body.height = 0.86
	body.radial_segments = 18
	body.rings = 8
	_part(stem, body, stem_material, Vector3(0, 0.4, 0), Vector3(1.0, 1.0, 0.92))
	for side in [-1.0, 1.0]:
		_part(stem, SlimeModel._sphere(0.11, 12), ToonMaterials.toon(Color(1, 1, 1), 0.0, true), Vector3(0.13 * side, 0.5, 0.27), Vector3(1, 1.15, 0.55))
		_part(stem, SlimeModel._sphere(0.065, 10), dark, Vector3(0.12 * side, 0.48, 0.33), Vector3(1, 1.2, 0.55))
		_part(stem, SlimeModel._sphere(0.022, 6), white, Vector3(0.12 * side - 0.025, 0.52, 0.37))
		_part(stem, SlimeModel._sphere(0.05, 8), ToonMaterials.unshaded(Color(1.0, 0.6, 0.6)), Vector3(0.22 * side, 0.36, 0.25), Vector3(1.0, 0.55, 0.4))
	# Boca en "o": de ahí sale la espora.
	_part(stem, SlimeModel._sphere(0.06, 10), dark, Vector3(0, 0.32, 0.31), Vector3(1.0, 1.0, 0.5))
	# Sombrero (pivote en su base para hincharlo sin que flote).
	cap = _pivot(rig, "Cap", Vector3(0, 0.95, 0))
	var cap_material := ToonMaterials.toon(_cap_color, 0.5, true, Color.BLACK, 1.0, 0.4)
	_part(cap, SlimeModel._sphere(0.66, 24), cap_material, Vector3(0, 0.12, 0), Vector3(1.0, 0.6, 1.0))
	var under := CylinderMesh.new()
	under.top_radius = 0.6
	under.bottom_radius = 0.5
	under.height = 0.08
	under.radial_segments = 20
	_part(cap, under, ToonMaterials.toon(_stem_color.darkened(0.15), 0.2, false), Vector3(0, -0.02, 0))
	# Motas claras.
	var spot := ToonMaterials.toon(Color(1.0, 0.97, 0.92), 0.2, false)
	var spots := [Vector3(0, 0.5, 0.05), Vector3(0.36, 0.34, 0.22), Vector3(-0.38, 0.32, 0.18), Vector3(0.18, 0.3, -0.42), Vector3(-0.22, 0.36, -0.36), Vector3(0.05, 0.22, 0.55)]
	for at: Vector3 in spots:
		_part(cap, SlimeModel._sphere(0.1, 10), spot, Vector3.ZERO).transform = spot_on(at, Vector3(0, 0.12, 0), Vector3(0.66, 0.396, 0.66))


## Dónde va una mota del sombrero: sobre la superficie del elipsoide (`center`, `radii`), en la
## dirección de `toward`, plana y mirando hacia fuera. v1.0.1: antes se ponían a ojo y casi
## todas quedaban dentro del sombrero. Cuelga del sombrero, sin pivote propio: así se deforma
## con él.
static func spot_on(toward: Vector3, center: Vector3, radii: Vector3) -> Transform3D:
	var ray := (toward - center) / radii
	var on_unit := ray.normalized()
	var normal := (on_unit / radii).normalized()
	var facing := Basis.looking_at(normal, Vector3.UP if absf(normal.y) < 0.95 else Vector3.FORWARD)
	return Transform3D(facing * Basis.from_scale(Vector3(1.0, 1.0, 0.3)), center + on_unit * radii)
