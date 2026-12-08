class_name DelayedBlast
extends Node3D
## Impacto en área con aviso: un círculo en el suelo se rellena y, al
## completarse, cae un meteoro que daña (daño elemental) a quien siga dentro.
## Vive por su cuenta en la escena; el daño lo calcula PlayerCombat.deal_damage.

const FALL_HEIGHT := 9.0

var radius: float = 1.5
var delay: float = 0.5
var damage_multiplier: float = 2.0
var knockback: float = 6.0
var color: Color = Color(0.7, 0.5, 1.0)

var _combat: PlayerCombat
var _elapsed: float = 0.0
var _marker: MeshInstance3D
var _meteor: MeshInstance3D

static var _meteor_mesh: SphereMesh
static var _meteor_material: StandardMaterial3D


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
	if _meteor_mesh == null:
		_meteor_mesh = SphereMesh.new()
		_meteor_mesh.radius = 0.35
		_meteor_mesh.height = 0.7
		_meteor_mesh.radial_segments = 12
		_meteor_mesh.rings = 6
		_meteor_material = StandardMaterial3D.new()
		_meteor_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_meteor_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_meteor_material.albedo_color = Color(1.4, 1.1, 1.8)
	_meteor = MeshInstance3D.new()
	_meteor.mesh = _meteor_mesh
	_meteor.material_override = _meteor_material
	_meteor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_meteor.position.y = FALL_HEIGHT
	add_child(_meteor)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / delay, 0.0, 1.0)
	_marker.set_instance_shader_parameter(&"fill", maxf(0.02, t))
	# El meteoro cae en el último 40 % del aviso.
	var fall := clampf((t - 0.6) / 0.4, 0.0, 1.0)
	_meteor.position.y = lerpf(FALL_HEIGHT, 0.3, fall * fall)
	_meteor.visible = fall > 0.0
	if t >= 1.0:
		_explode()


func _explode() -> void:
	set_physics_process(false)
	if is_instance_valid(_combat):
		for enemy in _combat.enemies_in_radius(global_position, radius):
			_combat.deal_damage(enemy, damage_multiplier, knockback, global_position, CharacterStats.DamageKind.ELEMENTAL)
	CombatFX.shockwave(global_position, Color(color, 0.95), radius * 1.15, 0.3)
	CombatFX.burst(global_position + Vector3(0, 0.3, 0), color * 1.6, 16, 6.0, 0.15, 0.45, -8.0, 70.0)
	CombatFX.shake(0.25)
	queue_free()
