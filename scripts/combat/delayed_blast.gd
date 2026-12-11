class_name DelayedBlast
extends Node3D
## Impacto en área con aviso: un círculo en el suelo se rellena y, al
## completarse, cae un meteoro que daña (daño elemental) a quien siga dentro.
## El meteoro es un cometa (cuerpo toon con contorno y cola) que baja en
## diagonal, para que su trayectoria se vea desde la cámara cenital.
## Vive por su cuenta en la escena; el daño lo calcula PlayerCombat.deal_damage.

const FALL_HEIGHT := 9.0
## Desde dónde llega, respecto al punto de impacto (arriba, atrás y a un lado).
const FALL_FROM := Vector3(-2.6, FALL_HEIGHT, -3.6)
## Parte final del aviso en la que cae.
const FALL_PART := 0.5

var radius: float = 1.5
var delay: float = 0.5
var damage_multiplier: float = 2.0
var knockback: float = 6.0
var color: Color = Color(0.7, 0.5, 1.0)

var _combat: PlayerCombat
var _elapsed: float = 0.0
var _marker: MeshInstance3D
var _meteor: Node3D

static var _meteor_mesh: SphereMesh
static var _tail_mesh: CylinderMesh


static func spawn(combat: PlayerCombat, at: Vector3, blast_radius: float, wait: float, multiplier: float, push: float, tint: Color) -> DelayedBlast:
	var scene := combat.get_tree().current_scene
	if scene == null:
		return null
	var blast := DelayedBlast.new()
	blast._combat = combat
	blast.radius = blast_radius
	blast.delay = wait
	blast.damage_multiplier = multiplier
	blast.knockback = push
	blast.color = tint
	scene.add_child(blast)
	blast.global_position = Vector3(at.x, 0.0, at.z)
	return blast


func _ready() -> void:
	_marker = CombatFX.create_ground_marker(radius, Color(color, 0.9))
	_marker.position.y = 0.05
	add_child(_marker)
	_meteor = _build_comet()
	_meteor.position = FALL_FROM
	_meteor.visible = false
	add_child(_meteor)
	# Mira hacia donde cae: la cola queda detrás (+Z local).
	_meteor.look_at_from_position(FALL_FROM, Vector3(0, 0.3, 0), Vector3.UP)


## Cuerpo toon (como el orbe de la Esfera) con contorno y una cola en cono.
func _build_comet() -> Node3D:
	if _meteor_mesh == null:
		_meteor_mesh = SphereMesh.new()
		_meteor_mesh.radius = 1.0
		_meteor_mesh.height = 2.0
		_meteor_mesh.radial_segments = 12
		_meteor_mesh.rings = 6
		_tail_mesh = CylinderMesh.new()
		_tail_mesh.top_radius = 0.02
		_tail_mesh.bottom_radius = 1.0
		_tail_mesh.height = 1.0
		_tail_mesh.radial_segments = 10
		_tail_mesh.rings = 1
		_tail_mesh.cap_top = false
	var comet := Node3D.new()
	comet.name = "Comet"
	var parts := [
		[_meteor_mesh, EtherOrbFX.ink_material(), Vector3.ONE * 0.44, Vector3.ZERO],
		[_meteor_mesh, EtherOrbFX.body_material(color), Vector3.ONE * 0.38, Vector3.ZERO],
		[_tail_mesh, EtherOrbFX.ink_material(), Vector3(0.4, 2.8, 0.4), Vector3(0, 0, 1.35)],
		# ring_material aclara el color: se oscurece antes para que la cola quede violeta.
		[_tail_mesh, EtherOrbFX.ring_material(color.darkened(0.3)), Vector3(0.32, 2.6, 0.32), Vector3(0, 0, 1.3)],
	]
	for part: Array in parts:
		var mesh := MeshInstance3D.new()
		mesh.mesh = part[0]
		mesh.material_override = part[1]
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.scale = part[2]
		mesh.position = part[3]
		# El eje del cono (Y) pasa a +Z: punta fina detrás, base ancha pegada al cuerpo.
		if part[0] == _tail_mesh:
			mesh.rotation.x = PI * 0.5
		comet.add_child(mesh)
	return comet


func _physics_process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / delay, 0.0, 1.0)
	_marker.set_instance_shader_parameter(&"fill", maxf(0.02, t))
	# El meteoro cae (acelerando) en la última parte del aviso.
	var fall := clampf((t - (1.0 - FALL_PART)) / FALL_PART, 0.0, 1.0)
	_meteor.position = FALL_FROM.lerp(Vector3(0, 0.3, 0), fall * fall)
	_meteor.visible = fall > 0.0
	if t >= 1.0:
		_explode()


func _explode() -> void:
	set_physics_process(false)
	if is_instance_valid(_combat):
		for enemy in _combat.enemies_in_radius(global_position, radius):
			_combat.deal_damage(enemy, damage_multiplier, knockback, global_position, CharacterStats.DamageKind.ELEMENTAL, true)
	CombatFX.shockwave(global_position, Color(color, 0.95), radius * 1.15, 0.3)
	CombatFX.burst(global_position + Vector3(0, 0.3, 0), color * 1.6, 16, 6.0, 0.15, 0.45, -8.0, 70.0)
	CombatFX.shake(0.25)
	queue_free()
