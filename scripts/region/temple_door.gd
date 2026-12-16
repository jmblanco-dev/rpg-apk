class_name TempleDoor
extends Node3D
## Puerta entre dos salas del templo (v0.55.0, TempleLayout.DOORS). Todas tienen dos
## pilares a los lados del hueco; además, según el tipo:
##   &"lock": portón de tablas con bandas de hierro y un candado dorado grande (llave
##            pequeña). Al abrirse salta el candado y el portón se hunde.
##   &"boss": losa oscura con el contorno dorado, astas de brasa y un candado rojo (llave
##            grande).
##   &"seal": raíces cruzadas con una runa verde (las retira el puzzle de su sala).
##   &"open": sólo el hueco.
## Cualquiera puede cerrarse con **barrotes** de piedra que suben del suelo mientras dura
## una sala de reto o la pelea con un jefe (`set_barred`).
## Mira a lo largo de su X local; el TempleBuilder la gira según el muro.

const STONE := Color(0.62, 0.64, 0.6)
const WOOD := Color(0.56, 0.4, 0.27)
const IRON := Color(0.32, 0.32, 0.36)
const GOLD := Color(1.0, 0.78, 0.3)
const BOSS_STONE := Color(0.3, 0.27, 0.3)
const EMBER := Color(1.0, 0.45, 0.2)
const ROOT := Color(0.36, 0.3, 0.26)
const RUNE := Color(0.5, 1.0, 0.65)
const WIDTH := 2.8

var id: StringName
var kind: StringName = &"open"
var is_open := false
var barred := false
var interactable: Interactable

var _gate: Node3D
var _bars: Node3D
var _body: StaticBody3D
var _gate_shape: CollisionShape3D
var _bar_shape: CollisionShape3D


func setup(door_id: StringName, door_kind: StringName) -> void:
	id = door_id
	kind = door_kind
	is_open = kind == &"open"


## Mallas por tipo, compartidas entre todas las puertas (tres por puerta: marco, portón y
## barrotes; un solo material de color por vértice).
static var _meshes: Dictionary = {}
const PILLAR := 0.42


func _ready() -> void:
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_gate_shape = _shape(Vector3(WIDTH, 3.0, 0.8))
	_bar_shape = _shape(Vector3(WIDTH, 3.0, 0.8))
	_bar_shape.disabled = true
	_gate_shape.disabled = is_open
	var material := ToonMaterials.vertex_colored(0.3, true)
	_add_mesh(self, _mesh_for(&"frame"), material)
	_gate = Node3D.new()
	_gate.name = "Gate"
	add_child(_gate)
	if kind != &"open":
		_add_mesh(_gate, _mesh_for(kind), material)
	_bars = Node3D.new()
	_bars.name = "Bars"
	_bars.position = Vector3(0, -2.4, 0)
	_bars.visible = false
	add_child(_bars)
	_add_mesh(_bars, _mesh_for(&"bars"), material)
	if kind == &"lock" or kind == &"boss":
		interactable = Interactable.new()
		interactable.name = "Lock"
		interactable.prompt = "Abrir con una llave pequeña" if kind == &"lock" else "Abrir con la llave grande"
		interactable.radius = 2.4
		interactable.glint = true
		interactable.glint_radius = 0.6
		add_child(interactable)
	if is_open:
		_gate.visible = false


func _shape(size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0, size.y * 0.5, 0)
	_body.add_child(shape)
	return shape


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _mesh_for(part: StringName) -> Mesh:
	if not _meshes.has(part):
		var parts: Array = []
		match part:
			&"frame":
				_frame(parts)
			&"lock":
				_lock(parts)
			&"boss":
				_boss(parts)
			&"seal":
				_seal(parts)
			&"bars":
				_bar_parts(parts)
		_meshes[part] = PropFactory.painted(parts)
	return _meshes[part]


static func _at(mesh: Mesh, at: Vector3, size: Vector3, color: Color, rotation_: Vector3 = Vector3.ZERO) -> Array:
	return [mesh, Transform3D(Basis.from_euler(rotation_) * Basis.from_scale(size), at), color]


## Dos pilares con su capitel a los lados del hueco.
static func _frame(parts: Array) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * (WIDTH * 0.5 + PILLAR * 0.8)
		parts.append(_at(PropFactory.prism_column(1), Vector3(x, 1.15, 0), Vector3(PILLAR, 2.3, PILLAR), STONE))
		parts.append(_at(PropFactory.box(), Vector3(x, 2.38, 0), Vector3(PILLAR * 2.3, 0.2, PILLAR * 2.3), STONE.lightened(0.1)))


## Portón de tres tablas, dos bandas de hierro y un candado a cada lado.
static func _lock(parts: Array) -> void:
	for k in 3:
		parts.append(_at(PropFactory.box(), Vector3(-0.9 + k * 0.9, 1.05, 0), Vector3(0.86, 2.1 - (k % 2) * 0.12, 0.22), WOOD.darkened(0.08 * (k % 2))))
	for y: float in [0.5, 1.6]:
		parts.append(_at(PropFactory.box(), Vector3(0, y, 0), Vector3(WIDTH - 0.1, 0.14, 0.26), IRON))
	for face: float in [-1.0, 1.0]:
		_padlock(parts, Vector3(0, 1.05, face * 0.2), GOLD, 1.0)


## Candado: cuerpo de color, arco de hierro y ojo de cerradura.
static func _padlock(parts: Array, at: Vector3, color: Color, size: float) -> void:
	parts.append(_at(PropFactory.box(), at, Vector3(0.56, 0.48, 0.16) * size, color))
	for side: float in [-1.0, 1.0]:
		parts.append(_at(PropFactory.box(), at + Vector3(side * 0.17, 0.33, 0) * size, Vector3(0.08, 0.28, 0.08) * size, IRON))
	parts.append(_at(PropFactory.box(), at + Vector3(0, 0.47, 0) * size, Vector3(0.42, 0.08, 0.08) * size, IRON))
	parts.append(_at(PropFactory.box(), at + Vector3(0, -0.04, signf(at.z) * 0.09) * size, Vector3(0.09, 0.18, 0.02) * size, Color(0.12, 0.08, 0.06)))


## Puerta del jefe: losa oscura con marco dorado, astas de brasa y un candado rojo.
static func _boss(parts: Array) -> void:
	parts.append(_at(PropFactory.box(), Vector3(0, 1.3, 0), Vector3(WIDTH, 2.6, 0.32), BOSS_STONE))
	for y: float in [0.08, 2.55]:
		parts.append(_at(PropFactory.box(), Vector3(0, y, 0), Vector3(WIDTH + 0.05, 0.12, 0.38), GOLD))
	for side: float in [-1.0, 1.0]:
		parts.append(_at(PropFactory.box(), Vector3(side * (WIDTH * 0.5 - 0.05), 1.3, 0), Vector3(0.12, 2.5, 0.38), GOLD))
		for face: float in [-1.0, 1.0]:
			# Asta: un tallo que sale del candado hacia arriba y afuera, con dos puntas.
			var base := Vector3(side * 0.3, 1.45, face * 0.18)
			parts.append(_at(PropFactory.box(), base + Vector3(side * 0.32, 0.38, 0), Vector3(0.1, 0.9, 0.06), EMBER, Vector3(0, 0, -side * 0.75)))
			parts.append(_at(PropFactory.box(), base + Vector3(side * 0.32, 0.62, 0), Vector3(0.08, 0.42, 0.06), EMBER, Vector3(0, 0, side * 0.2)))
			parts.append(_at(PropFactory.box(), base + Vector3(side * 0.62, 0.86, 0), Vector3(0.08, 0.38, 0.06), EMBER, Vector3(0, 0, -side * 0.15)))
	for face: float in [-1.0, 1.0]:
		_padlock(parts, Vector3(0, 1.0, face * 0.26), Color(0.85, 0.25, 0.2), 1.25)


## Sello del puzzle: raíces cruzadas con una runa verde.
static func _seal(parts: Array) -> void:
	for i in 5:
		parts.append(_at(PropFactory.trunk(), Vector3(-1.1 + i * 0.55, 0.8, 0), Vector3(0.14, 1.6, 0.14), ROOT, Vector3(0, 0, 0.25 if i % 2 == 0 else -0.25)))
	parts.append(_at(PropFactory.crystal(), Vector3(0, 1.7, 0.1), Vector3(0.18, 0.3, 0.18), RUNE))


## Barrotes de piedra (salas de reto y de jefe): escondidos bajo el suelo.
static func _bar_parts(parts: Array) -> void:
	# Una fila a cada lado del hueco: delante del portón o de las raíces, se ven igual.
	for face: float in [-1.0, 1.0]:
		for i in 5:
			parts.append(_at(PropFactory.box(), Vector3(-1.1 + i * 0.55, 1.1, face * 0.42), Vector3(0.2, 2.2, 0.2), STONE.darkened(0.2)))
		parts.append(_at(PropFactory.box(), Vector3(0, 2.15, face * 0.42), Vector3(WIDTH, 0.16, 0.26), STONE.darkened(0.3)))


## Abre la puerta (sin animación al cargar una ya abierta).
func open(animated: bool) -> void:
	if is_open:
		return
	is_open = true
	_gate_shape.set_deferred(&"disabled", true)
	if interactable:
		interactable.enabled = false
		interactable.visible = false
	if not animated:
		_gate.visible = false
		return
	Sfx.play(Sfx.UI_OPEN)
	var color := RUNE if kind == &"seal" else GOLD
	CombatFX.burst(global_position + Vector3(0, 1.2, 0), Color(color.r * 1.5, color.g * 1.5, color.b * 1.5), 22, 4.0, 0.12, 0.8, 0.0, 180.0)
	var tween := create_tween()
	if kind == &"seal":
		tween.tween_property(_gate, ^"scale", Vector3(1, 0.02, 1), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	else:
		tween.tween_property(_gate, ^"position:y", -2.7, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: _gate.visible = false)


## Barrotes arriba (reto o jefe) o abajo.
func set_barred(on: bool, animated: bool = true) -> void:
	if barred == on:
		return
	barred = on
	_bar_shape.set_deferred(&"disabled", not on)
	_bars.visible = true
	var target := 0.0 if on else -2.4
	if not animated:
		_bars.position.y = target
		_bars.visible = on
		return
	if on:
		CombatFX.burst(global_position + Vector3(0, 0.3, 0), Color(0.75, 0.72, 0.68), 12, 2.5, 0.12, 0.5, -3.0, 90.0)
	var tween := create_tween()
	tween.tween_property(_bars, ^"position:y", target, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not on:
		tween.tween_callback(func() -> void: _bars.visible = false)


