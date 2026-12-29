class_name FigTree
extends Node3D
## Higuera sagrada de la región 1 (historia secundaria, docs/REGION1.md). Tronco
## retorcido de raíces al aire, copa ancha y cintas votivas. Dormida: hojas de ceniza,
## sin higos y un charco de Penumbra. `restore()` la despierta: hojas verdes, higos
## dorados, cintas de color y un estallido de luz. El interactuable lo usa main.gd
## cuando la misión lo pide («Acércate a la higuera», «Devuelve las semillas»…).

const BARK := Color(0.56, 0.45, 0.36)
const BARK_DARK := Color(0.45, 0.35, 0.29)
const LEAF_DIM := Color(0.68, 0.66, 0.53)
const LEAF_LIVE := Color(0.36, 0.76, 0.33)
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
	# v1.0.1: un tronco de cordones trenzados que se abre en raíces abajo y en ramas arriba.
	# Antes, tres troncos y siete postes rectos: parecía una mesa de patas negras.
	var wood := MergedParts.new(0.25)
	wood.piece_outline = true
	for i in 4:
		var turn := TAU * i / 4.0
		var low := _ring(turn, 0.62, 0.0)
		var waist := _ring(turn + 0.9, 0.3, 1.5)
		var high := _ring(turn + 1.7, 0.62, 2.9)
		var tone := BARK.lightened(0.08 * (i % 2))
		_bough(wood, low, waist, 0.46, 0.34, tone)
		_bough(wood, waist, high, 0.36, 0.24, tone.lightened(0.04))
		_bough(wood, high, _ring(turn + 1.9, 1.5, 3.6), 0.22, 0.1, tone)
	for i in 7:
		var turn := TAU * i / 7.0 + 0.2
		var reach := 1.75 + 0.35 * (i % 3)
		var knee := _ring(turn, 0.95, 0.34)
		_bough(wood, _ring(turn - 0.15, 0.42, 0.85), knee, 0.28, 0.2, BARK_DARK)
		_bough(wood, knee, _ring(turn + 0.12, reach, -0.04), 0.2, 0.05, BARK_DARK)
	# Raíces aéreas: pocas, finas y curvadas, colgando del borde de la copa.
	for i in 4:
		var turn := TAU * i / 4.0 + 0.55
		var elbow := _ring(turn + 0.12, 1.42, 1.5)
		_bough(wood, _ring(turn, 1.6, 3.4), elbow, 0.06, 0.07, BARK)
		_bough(wood, elbow, _ring(turn + 0.3, 1.2, 0.0), 0.07, 0.11, BARK)
	wood.build(self)
	_leaf_material = ToonMaterials.toon_vertex(0.3, true).duplicate() as ShaderMaterial
	_leaf_material.set_shader_parameter(&"albedo", LEAF_DIM)
	_crown = Node3D.new()
	_crown.position = Vector3(0, 3.6, 0)
	add_child(_crown)
	# Copa de matas de tres tonos (claras arriba, oscuras en el borde): el tono va en los
	# vértices y el color lo pone el material, que se anima al despertar.
	var clumps := [[PropFactory.blob_lite(0, 0.3), Transform3D(Basis.from_scale(Vector3(1.4, 0.95, 1.4)), Vector3(0, 0.75, 0)), Color.WHITE]]
	for i in 5:
		var size := 1.08 - 0.08 * (i % 3)
		clumps.append([PropFactory.blob_lite(i % 4, 0.3), Transform3D(Basis(Vector3.UP, i * 1.3) * Basis.from_scale(Vector3(size, size * 0.72, size)), _ring(TAU * i / 5.0 + 0.3, 1.25, 0.3 + 0.12 * (i % 2))), Color(0.9, 0.9, 0.9)])
	for i in 8:
		var size := 0.74 + 0.12 * (i % 3)
		clumps.append([PropFactory.blob_lite(i % 4, 0.3), Transform3D(Basis(Vector3.UP, i * 0.9) * Basis.from_scale(Vector3(size, size * 0.66, size)), _ring(TAU * i / 8.0, 1.95 + 0.14 * (i % 2), -0.12 - 0.1 * (i % 3))), Color(0.76, 0.77, 0.78)])
	_leaves.append(_part(_crown, PropFactory.painted(clumps, true), Vector3.ZERO, Vector3.ONE, _leaf_material))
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
	# v1.0.1: mancha de borde suave (dos triángulos); era un disco de borde duro.
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 7.4
	_pool.mesh = plane
	var stain := ToonMaterials.soft_particle(false).duplicate() as StandardMaterial3D
	stain.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	stain.albedo_color = Color(0.22, 0.12, 0.3, 0.55)
	_pool.material_override = stain
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.position = Vector3(0, 0.03, 0)
	add_child(_pool)


## Punto a `radius` del eje y a `height` del suelo.
static func _ring(turn: float, radius: float, height: float) -> Vector3:
	return Vector3(cos(turn) * radius, height, sin(turn) * radius)


static func _bough(wood: MergedParts, from: Vector3, to: Vector3, bottom: float, top: float, color: Color) -> void:
	var limb := PropFactory._limb(from, to, bottom, top)
	wood.add(limb[0], limb[1], color, true)


func _part(parent: Node3D, mesh: Mesh, at: Vector3, scale_: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.scale = scale_
	parent.add_child(instance)
	return instance


## Los higos, en una sola malla (v0.98.0). El tronco y la copa ya nacen fundidos.
func _merge_parts() -> void:
	var pieces: Array[MeshInstance3D] = []
	for child in _figs.get_children():
		if child is MeshInstance3D:
			pieces.append(child as MeshInstance3D)
	ModelMerger.merge(pieces)
