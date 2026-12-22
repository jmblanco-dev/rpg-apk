class_name FigTree
extends Node3D
## Higuera sagrada de la región 1 (historia secundaria, docs/REGION1.md). Tronco
## retorcido de raíces al aire, copa ancha y cintas votivas. Dormida: hojas de ceniza,
## sin higos y un charco de Penumbra. `restore()` la despierta: hojas verdes, higos
## dorados, cintas de color y un estallido de luz. El interactuable lo usa main.gd
## cuando la misión lo pide («Acércate a la higuera», «Devuelve las semillas»…).

const BARK := Color(0.5, 0.42, 0.36)
const BARK_DARK := Color(0.36, 0.29, 0.25)
const LEAF_DIM := Color(0.55, 0.56, 0.54)
const LEAF_LIVE := Color(0.3, 0.66, 0.28)
const FIG := Color(0.62, 0.34, 0.62)
const RIBBONS: Array[Color] = [Color(1.0, 0.4, 0.4), Color(1.0, 0.82, 0.3), Color(0.45, 0.75, 1.0)]

var index := 0
var restored := false
var interactable: Interactable
var _leaves: Array[MeshInstance3D] = []
var _leaf_material: ShaderMaterial
var _figs: Node3D
var _ribbons: Array[MeshInstance3D] = []
var _ribbon_colors: Material
var _pool: MeshInstance3D
var _crown: Node3D
var _time := 0.0


func _ready() -> void:
	_build()
	interactable = Interactable.new()
	interactable.name = "Interact"
	interactable.prompt = "Higuera sagrada"
	interactable.kind = Interactable.Kind.GENERIC
	interactable.radius = 3.4
	interactable.glint = true
	interactable.enabled = false
	interactable.position = Vector3(0.8, 0, 1.6)
	add_child(interactable)


func _process(delta: float) -> void:
	_time += delta
	if _crown:
		_crown.rotation.z = sin(_time * 0.6 + index) * 0.025


func restore(animated: bool = true) -> void:
	if restored:
		return
	restored = true
	_figs.visible = true
	if not animated:
		_leaf_material.set_shader_parameter(&"albedo", LEAF_LIVE)
		_figs.scale = Vector3.ONE
		_pool.visible = false
		for ribbon in _ribbons:
			ribbon.material_override = _ribbon_colors
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_method(func(c: Color) -> void: _leaf_material.set_shader_parameter(&"albedo", c), LEAF_DIM, LEAF_LIVE, 1.6)
	tween.tween_property(_figs, "scale", Vector3.ONE, 1.0).set_delay(0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_pool.material_override, "albedo_color:a", 0.0, 1.2)
	for ribbon in _ribbons:
		ribbon.material_override = _ribbon_colors
	CombatFX.burst(global_position + Vector3(0, 3.0, 0), Color(0.8, 1.6, 0.7), 34, 5.0, 0.14, 1.0, 0.0, 180.0)
	CombatFX.shockwave(global_position, Color(0.6, 1.0, 0.55, 0.9), 6.0, 0.6)


func _build() -> void:
	add_child(ToonMaterials.make_blob_shadow(2.4))
	var bark := ToonMaterials.toon(BARK, 0.25, true)
	var bark_dark := ToonMaterials.toon(BARK_DARK, 0.25, true)
	# Tronco de varios troncos trenzados.
	for i in 3:
		var angle := TAU * i / 3.0
		var trunk := _part(self, PropFactory.trunk(), Vector3(cos(angle) * 0.3, 1.5, sin(angle) * 0.3), Vector3(0.55, 3.0, 0.55), bark)
		trunk.rotation = Vector3(sin(angle) * 0.12, angle, -cos(angle) * 0.12)
	# Raíces aéreas que bajan desde la copa y se abren en el suelo.
	for i in 7:
		var angle := TAU * i / 7.0 + 0.2
		var direction := Vector3(cos(angle), 0, sin(angle))
		# v1.0: blob_lite (112 triángulos en vez de 396): son bultos bajos, con contorno.
		var root := _part(self, PropFactory.blob_lite(i % 4, 0.1), direction * 1.2 + Vector3(0, 0.14, 0), Vector3(0.9, 0.26, 0.34), bark_dark)
		root.rotation.y = -angle
		var hang := _part(self, PropFactory.trunk(), direction * 1.9 + Vector3(0, 1.6, 0), Vector3(0.09, 3.0, 0.09), bark_dark)
		hang.rotation.z = 0.08
	_leaf_material = ToonMaterials.toon(LEAF_DIM, 0.3, true).duplicate() as ShaderMaterial
	_leaf_material.next_pass = ToonMaterials.outline()
	_crown = Node3D.new()
	_crown.position = Vector3(0, 3.6, 0)
	add_child(_crown)
	var clumps := [Vector3(0, 0.6, 0), Vector3(1.5, 0.1, 0.4), Vector3(-1.4, 0.2, 0.6), Vector3(0.4, 0.1, -1.5), Vector3(-0.5, 0.0, 1.5), Vector3(1.1, 0.5, -1.0)]
	for i in clumps.size():
		var clump := _part(_crown, PropFactory.blob(i % 4, 0.14), clumps[i], Vector3(1.6, 1.0, 1.5) * (1.0 - 0.05 * (i % 3)), _leaf_material)
		_leaves.append(clump)
	_figs = Node3D.new()
	_figs.visible = false
	_figs.scale = Vector3.ONE * 0.01
	_crown.add_child(_figs)
	var fig := ToonMaterials.toon(FIG, 0.4, false, FIG, 0.3)
	for i in 12:
		var angle := TAU * i / 12.0
		var at := Vector3(cos(angle) * 1.9, -0.6 + 0.3 * (i % 3), sin(angle) * 1.8)
		# Higos de 16 cm: blob_lite basta (eran 12 × 396 triángulos).
		_part(_figs, PropFactory.blob_lite(i % 4, 0.05), at, Vector3(0.16, 0.2, 0.16), fig)
	# Cintas votivas atadas a las raíces (grises hasta que despierta).
	_merge_parts()
	# v1.0: las tres cintas, una malla con su color en los vértices. Grises (material
	# liso) hasta que despierta; luego, cada una con el suyo (material de vértices).
	var ribbons := MergedParts.new(0.3)
	for i in 3:
		var angle := TAU * i / 3.0 + 0.9
		ribbons.add_part(PropFactory.box(), Vector3(cos(angle) * 1.7, 1.7, sin(angle) * 1.7), Vector3(0.06, 0.6, 0.16), RIBBONS[i % RIBBONS.size()], false, Vector3(0, -angle, 0))
	for ribbon in ribbons.build(self):
		_ribbon_colors = ribbon.material_override
		ribbon.material_override = ToonMaterials.toon(Color(0.62, 0.6, 0.64), 0.3)
		_ribbons.append(ribbon)
	_pool = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 3.0
	disc.bottom_radius = 3.0
	disc.height = 0.01
	disc.radial_segments = 24
	_pool.mesh = disc
	_pool.material_override = ToonMaterials.unshaded(Color(0.22, 0.12, 0.3, 0.4), true).duplicate()
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.position = Vector3(0, 0.03, 0)
	add_child(_pool)


func _part(parent: Node3D, mesh: Mesh, at: Vector3, scale_: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.scale = scale_
	parent.add_child(instance)
	return instance


## Tronco, raíces, copa e higos, una malla por material (v0.98.0): eran 28 piezas y 77
## llamadas de dibujo con contorno y sombra. Las cintas no: cambian de color una a una.
func _merge_parts() -> void:
	var pieces: Array[MeshInstance3D] = []
	for holder: Node in [self, _crown, _figs]:
		for child in holder.get_children():
			if child is MeshInstance3D and not child in _ribbons:
				pieces.append(child as MeshInstance3D)
	_leaves.clear()
	for mesh in ModelMerger.merge(pieces):
		if mesh.material_override == _leaf_material:
			_leaves.append(mesh)
