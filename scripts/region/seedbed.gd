class_name Seedbed
extends Node3D
## Semillero del templo (v0.56.0, TempleLayout.SEEDS): un montón de tierra en un corro de
## piedras con un brote seco. Regado con el Cántaro de savia, el brote reverdece y su
## yema brilla; la raíz que crece la dibuja la puerta (TempleDoor.grow).
## Se riega con el botón del cántaro o tocándolo (Interactable).

signal watered(bed: Seedbed)

const STONE := Color(0.6, 0.6, 0.56)
const SOIL := Color(0.32, 0.22, 0.16)
const DRY := Color(0.55, 0.45, 0.32)
const GREEN := Color(0.45, 0.8, 0.38)

static var _base_mesh: Mesh
static var _sprout_meshes: Dictionary = {}

var id: StringName
var grown := false
var interactable: Interactable

var _sprout: MeshInstance3D
var _bud: MeshInstance3D


func setup(bed_id: StringName, is_grown: bool) -> void:
	id = bed_id
	grown = is_grown


func _ready() -> void:
	var material := ToonMaterials.vertex_colored(0.3, true)
	var base := MeshInstance3D.new()
	base.mesh = base_mesh()
	base.material_override = material
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(base)
	_sprout = MeshInstance3D.new()
	_sprout.mesh = sprout_mesh(grown)
	_sprout.material_override = material
	_sprout.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sprout)
	_bud = MeshInstance3D.new()
	_bud.mesh = SapRoots.leaf()
	_bud.material_override = ToonMaterials.toon(SapJugModel.SAP, 0.6, true, SapJugModel.SAP, 1.8, 0.7)
	_bud.position = Vector3(0, 0.36, -0.2)
	_bud.scale = Vector3.ONE * 0.075
	_bud.visible = grown
	add_child(_bud)
	interactable = Interactable.new()
	interactable.name = "Water"
	interactable.prompt = "Regar el semillero"
	interactable.radius = 2.2
	interactable.glint = not grown
	interactable.glint_radius = 0.7
	interactable.enabled = not grown
	interactable.interacted.connect(func(_who: Player) -> void: watered.emit(self))
	add_child(interactable)


## El riego prende: el brote reverdece y brilla.
func grow(animated: bool) -> void:
	if grown:
		return
	grown = true
	_sprout.mesh = sprout_mesh(true)
	_bud.visible = true
	interactable.enabled = false
	interactable.glint = false
	if animated:
		_sprout.scale = Vector3(0.4, 0.2, 0.4)
		create_tween().tween_property(_sprout, ^"scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		CombatFX.burst(global_position + Vector3(0, 0.4, 0), Color(0.7, 1.5, 0.75), 16, 3.0, 0.1, 0.7, -3.0, 160.0)


## v1.1, raíz viva (TempleSap): el brote se seca al regar otro y se puede volver a regar.
func wither() -> void:
	if not grown:
		return
	grown = false
	_sprout.mesh = sprout_mesh(false)
	_bud.visible = false
	interactable.enabled = true


static func _at(mesh: Mesh, at: Vector3, size: Vector3, color: Color, rotation_: Vector3 = Vector3.ZERO) -> Array:
	return [mesh, Transform3D(Basis.from_euler(rotation_) * Basis.from_scale(size), at), color]


## Tierra y corro de siete piedras (1 m de ancho).
static func base_mesh() -> Mesh:
	if _base_mesh == null:
		var parts: Array = []
		var ball := SapRoots.leaf()
		parts.append(_at(ball, Vector3(0, 0.02, 0), Vector3(0.55, 0.16, 0.55), SOIL))
		for k in 7:
			var angle := TAU * k / 7.0
			parts.append(_at(ball, Vector3(cos(angle), 0.06, sin(angle)) * 0.62 + Vector3(0, 0.06, 0), Vector3(0.17, 0.13, 0.15) * (1.0 + 0.2 * (k % 2)), STONE.darkened(0.08 * (k % 3)), Vector3(0, angle, 0)))
		_base_mesh = PropFactory.painted(parts)
	return _base_mesh


## Brote: tallo curvo con dos hojas; seco (pardo, caído) o vivo (verde, erguido).
static func sprout_mesh(alive: bool) -> Mesh:
	if not _sprout_meshes.has(alive):
		var color := GREEN if alive else DRY
		var droop := 0.0 if alive else 0.55
		var points := [Vector3(0, 0.08, 0), Vector3(0.03, 0.2, -0.04), Vector3(0, 0.3, -0.12 - droop * 0.2), Vector3(0, 0.34 - droop * 0.2, -0.2 - droop * 0.1)]
		var parts := SapRoots.vine(points, 0.04, 0.03, color, 0)
		for side: float in [-1.0, 1.0]:
			parts.append(_at(SapRoots.leaf(), Vector3(side * 0.1, 0.2 - droop * 0.08, -0.03), Vector3(0.12, 0.025, 0.06), color.lightened(0.08), Vector3(0, 0, side * (0.4 + droop))))
		_sprout_meshes[alive] = PropFactory.painted(parts)
	return _sprout_meshes[alive]
