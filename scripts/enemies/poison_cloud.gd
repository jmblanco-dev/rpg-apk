class_name PoisonCloud
extends Node3D
## Nube de esporas venenosas del Champiñón saltarín (prompt de combate, v0.48).
## Se queda `linger` segundos en el sitio; cada TICK daña al héroe si está dentro
## (rodar lo libra, como cualquier golpe). Disco translúcido y motas compartidas.

const TICK := 0.5
const COLOR := Color(0.55, 0.9, 0.35, 0.32)

var radius: float = 2.0
var damage: int = 4
var linger: float = 3.5
var _time: float = 0.0
var _next_tick: float = 0.2
var _disc: MeshInstance3D
var _motes: CPUParticles3D

static var _disc_mesh: CylinderMesh
static var _disc_material: StandardMaterial3D


static func spawn(from: Node, at: Vector3, radius_: float, linger_: float, damage_: int) -> PoisonCloud:
	var scene := from.get_tree().current_scene
	if scene == null:
		return null
	var cloud := PoisonCloud.new()
	cloud.radius = radius_
	cloud.linger = linger_
	cloud.damage = damage_
	scene.add_child(cloud)
	cloud.global_position = Vector3(at.x, 0.0, at.z)
	return cloud


func _ready() -> void:
	if _disc_mesh == null:
		_disc_mesh = CylinderMesh.new()
		_disc_mesh.top_radius = 1.0
		_disc_mesh.bottom_radius = 1.0
		_disc_mesh.height = 0.5
		_disc_mesh.radial_segments = 20
		_disc_mesh.rings = 1
		_disc_material = ToonMaterials.unshaded(COLOR, true)
	_disc = MeshInstance3D.new()
	_disc.mesh = _disc_mesh
	_disc.material_override = _disc_material
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.position.y = 0.25
	_disc.scale = Vector3(0.2, 1, 0.2) * radius
	add_child(_disc)
	_motes = CPUParticles3D.new()
	_motes.mesh = CombatFX.particle_mesh()
	_motes.material_override = CombatFX.particle_material()
	_motes.amount = 14
	_motes.lifetime = 1.2
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = radius * 0.8
	_motes.direction = Vector3.UP
	_motes.spread = 40.0
	_motes.gravity = Vector3(0, 0.4, 0)
	_motes.initial_velocity_min = 0.2
	_motes.initial_velocity_max = 0.6
	_motes.scale_amount_min = 0.12
	_motes.scale_amount_max = 0.22
	_motes.color = Color(0.7, 1.1, 0.45)
	_motes.position.y = 0.4
	add_child(_motes)
	var tween := create_tween()
	tween.tween_property(_disc, "scale", Vector3(radius, 1, radius), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	_time += delta
	if _time >= linger:
		set_physics_process(false)
		_motes.emitting = false
		var tween := create_tween()
		tween.tween_property(_disc, "scale", Vector3(0.05, 1, 0.05), 0.4)
		tween.tween_interval(0.8)
		tween.tween_callback(queue_free)
		return
	_next_tick -= delta
	if _next_tick > 0.0:
		return
	_next_tick = TICK
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player and not player.health.is_dead and TargetFinder.flat_distance(global_position, player.global_position) <= radius:
		player.receive_hit(damage, global_position, 0.0, true)
