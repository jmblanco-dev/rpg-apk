class_name MirrorFrame
extends Node3D
## El marco del Espejo del Alba (v1.2, DawnMirror): un óvalo de piedra en la aldea donde se
## encajan las esquirlas. Enseña cuántas hay puestas (`show_count`): cada una enciende un
## trozo del espejo; con las doce, el espejo entero brilla. Lo coloca el RegionDirector.
## También construye la bajada a la Cámara del Alba (`make_hatch`).

const STONE := Color(0.66, 0.64, 0.6)
const STONE_DARK := Color(0.44, 0.43, 0.42)
const GOLD := Color(1.0, 0.78, 0.3)
const EMPTY := Color(0.16, 0.15, 0.2)
const SHARD := Color(1.0, 0.6, 0.85)
const DAWN := Color(1.0, 0.84, 0.6)
## Inclinación hacia la cámara alta: de pie y plano se vería de canto.
const LEAN := 0.5
const PIECES := 12

var interactable: Interactable
var _face: Node3D
var _lit: MeshInstance3D
var _whole: MeshInstance3D
var _count := -1


func _ready() -> void:
	var parts: Array = [
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(2.6, 0.24, 1.5)), Vector3(0, 0.12, 0)), STONE_DARK],
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(2.0, 0.2, 1.1)), Vector3(0, 0.34, 0)), STONE],
	]
	var body := MeshInstance3D.new()
	body.mesh = PropFactory.painted(parts)
	body.material_override = ToonMaterials.vertex_colored(0.3, true)
	add_child(body)
	_face = Node3D.new()
	_face.position = Vector3(0, 0.44, -0.1)
	_face.rotation.x = -LEAN
	add_child(_face)
	# Aro de doce dovelas y el fondo oscuro del espejo vacío.
	var ring: Array = []
	for k in PIECES:
		var angle := TAU * k / PIECES
		var at := Vector3(cos(angle) * 0.98, 1.3 + sin(angle) * 1.2, 0)
		ring.append([PropFactory.box(), Transform3D(Basis(Vector3.BACK, angle + PI * 0.5) * Basis.from_scale(Vector3(0.62, 0.3, 0.34)), at), STONE if k % 2 == 0 else STONE_DARK])
	ring.append([PropFactory.box(), Transform3D(Basis(Vector3.BACK, PI * 0.25) * Basis.from_scale(Vector3(0.3, 0.3, 0.4)), Vector3(0, 2.62, 0)), GOLD])
	var back := CylinderMesh.new()
	back.top_radius = 0.9
	back.bottom_radius = 0.9
	back.height = 0.08
	back.radial_segments = 16
	ring.append([back, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.0, 1.0, 1.22)), Vector3(0, 1.3, -0.06)), EMPTY])
	var rim := MeshInstance3D.new()
	rim.mesh = PropFactory.painted(ring)
	rim.material_override = ToonMaterials.vertex_colored(0.3, true)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_face.add_child(rim)
	_lit = MeshInstance3D.new()
	_lit.material_override = ToonMaterials.toon(SHARD, 0.5, false, SHARD, 0.9, 0.7)
	_lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_face.add_child(_lit)
	_whole = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.86
	disc.bottom_radius = 0.86
	disc.height = 0.04
	disc.radial_segments = 16
	_whole.mesh = disc
	_whole.material_override = ToonMaterials.unshaded(DAWN)
	_whole.rotation.x = PI * 0.5
	_whole.scale = Vector3(1.0, 1.0, 1.22)
	_whole.position = Vector3(0, 1.3, 0.06)
	_whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_whole.visible = false
	_face.add_child(_whole)
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	solid.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 2.4, 1.2)
	shape.shape = box
	shape.position.y = 1.2
	solid.add_child(shape)
	add_child(solid)
	interactable = Interactable.new()
	interactable.name = "MirrorFrame"
	interactable.prompt = "Espejo del Alba"
	interactable.radius = 2.6
	interactable.glint = true
	interactable.position = Vector3(0, 0, 1.2)
	add_child(interactable)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
	marker.pin_to_edge = false
	interactable.add_child(marker)
	if _count < 0:
		show_count(0)


## Enciende `count` trozos; con los doce, el espejo entero.
func show_count(count: int, animated: bool = false) -> void:
	count = clampi(count, 0, PIECES)
	if count == _count:
		return
	_count = count
	if _lit == null:
		return
	var pieces: Array = []
	for k in count:
		var angle := TAU * (k + 0.5) / PIECES
		var at := Vector3(cos(angle) * 0.5, 1.3 + sin(angle) * 0.62, 0.02)
		pieces.append([PropFactory.crystal(), Transform3D(Basis(Vector3.BACK, angle - PI * 0.5) * Basis.from_scale(Vector3(0.3, 0.62, 0.06)), at)])
	_lit.mesh = PropFactory.merge(pieces) if not pieces.is_empty() else null
	_lit.visible = count < PIECES and count > 0
	_whole.visible = count >= PIECES
	if animated and is_inside_tree():
		Sfx.play(Sfx.LEVEL_UP)
		CombatFX.burst(global_position + Vector3(0, 1.8, 0.3), SHARD, 22, 3.6, 0.1, 0.7, -1.5, 180.0)


## La bajada a la Cámara del Alba: un brocal de piedra con peldaños que se pierden abajo.
static func make_hatch() -> Node3D:
	var node := Node3D.new()
	node.name = "DawnHatch"
	var parts: Array = []
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		parts.append([PropFactory.box(), Transform3D(turn * Basis.from_scale(Vector3(2.6, 0.36, 0.4)), turn * Vector3(0, 0.18, 1.1)), STONE if side % 2 == 0 else STONE_DARK])
	parts.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.8, 0.04, 1.8)), Vector3(0, 0.03, 0)), Color(0.05, 0.04, 0.08)])
	for k in 3:
		parts.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.4, 0.1, 0.36)), Vector3(0, 0.3 - k * 0.1, 0.6 - k * 0.4)), STONE_DARK.darkened(0.15 * k)])
	for corner: Vector2 in [Vector2(-1.2, -1.2), Vector2(1.2, -1.2)]:
		parts.append([PropFactory.prism_column(0), Transform3D(Basis.from_scale(Vector3(0.3, 1.5, 0.3)), Vector3(corner.x, 0.75, corner.y)), STONE])
		parts.append([PropFactory.crystal(), Transform3D(Basis.from_scale(Vector3(0.16, 0.3, 0.16)), Vector3(corner.x, 1.72, corner.y)), GOLD])
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted(parts)
	mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	node.add_child(mesh)
	var glow := MeshInstance3D.new()
	glow.mesh = PropFactory.box()
	glow.material_override = ToonMaterials.unshaded(Color(DAWN.r, DAWN.g, DAWN.b, 0.35), true, true)
	glow.scale = Vector3(1.6, 0.02, 1.6)
	glow.position = Vector3(0, 0.07, 0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(glow)
	var spot := Interactable.new()
	spot.name = "Enter"
	spot.prompt = "Bajar a la Cámara del Alba"
	spot.radius = 2.4
	spot.glint = true
	node.add_child(spot)
	return node
