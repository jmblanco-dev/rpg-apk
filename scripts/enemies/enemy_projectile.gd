class_name EnemyProjectile
extends Node3D
## Proyectil enemigo sin física (como MagicProjectile): avanza en línea recta,
## se detiene contra el decorado sólido y daña al jugador al tocarlo.
## Rodar (invulnerable) lo deja pasar de largo.

var direction: Vector3 = Vector3.FORWARD
var speed: float = 9.0
var radius: float = 0.35
var max_distance: float = 13.0
var damage: int = 10
var knockback: float = 5.0
var color: Color = Color(0.7, 0.4, 0.95)

var _traveled: float = 0.0
var _trail: float = 0.0
var _passed_player: bool = false
var _shell: MeshInstance3D

static var _mesh: SphereMesh


## Desde dónde se disparó (en el suelo): el proyectil no sale de ese nivel.
var _origin := Vector3.ZERO


static func fire(from: Enemy, origin: Vector3, aim: Vector3) -> EnemyProjectile:
	var scene := from.get_tree().current_scene
	if scene == null:
		return null
	var data := from.data
	var shot := EnemyProjectile.new()
	shot.direction = Vector3(aim.x, 0, aim.z).normalized()
	shot.speed = data.projectile_speed
	shot.radius = data.projectile_radius
	shot.max_distance = data.projectile_range
	shot.damage = data.attack_damage
	shot.knockback = data.attack_knockback
	shot.color = data.body_color
	scene.add_child(shot)
	# v1.0.2: vuela a la altura del suelo de quien dispara y no cambia de nivel.
	shot._origin = Vector3(origin.x, 0, origin.z)
	shot.global_position = Vector3(origin.x, Ground.height_at(origin) + WorldQuery.SHOT_HEIGHT, origin.z)
	return shot


func _ready() -> void:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = 1.0
		_mesh.height = 2.0
		_mesh.radial_segments = 14
		_mesh.rings = 7
	_shell = MeshInstance3D.new()
	_shell.mesh = _mesh
	_shell.material_override = ToonMaterials.toon(color, 0.6, true, color.lightened(0.3), 0.8)
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shell.scale = Vector3.ONE * radius
	add_child(_shell)
	var core := MeshInstance3D.new()
	core.mesh = _mesh
	core.material_override = ToonMaterials.unshaded(Color(1.0, 0.95, 0.7))
	core.scale = Vector3.ONE * radius * 0.45
	core.position = Vector3(0, radius * 0.25, radius * 0.4)
	add_child(core)


func _physics_process(delta: float) -> void:
	var step := speed * delta
	var blocked: Variant = WorldQuery.hit_point(self, global_position, global_position + direction * (step + radius))
	if blocked != null:
		global_position = (blocked as Vector3) - direction * radius
		_pop()
		return
	global_position += direction * step
	_traveled += step
	if not Ground.same_level(_origin, global_position):
		_pop()
		return
	_shell.rotation.y += delta * 8.0
	_shell.scale = Vector3.ONE * radius * (1.0 + 0.1 * sin(_traveled * 5.0))
	_trail -= delta
	if _trail <= 0.0:
		_trail = 0.05
		CombatFX.burst(global_position, color.lightened(0.2), 2, 0.5, radius * 0.4, 0.35, 0.0, 180.0)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player and not player.health.is_dead and not _passed_player:
		var flat := Vector3(global_position.x, 0, global_position.z)
		if TargetFinder.flat_distance(flat, player.global_position) <= radius + 0.4:
			if player.receive_hit(damage, global_position - direction, knockback):
				_pop()
				return
			# Esquivado (invulnerable): sigue de largo sin volver a intentarlo.
			_passed_player = true
	if _traveled >= max_distance:
		_pop()


func _pop() -> void:
	set_physics_process(false)
	CombatFX.burst(global_position, color.lightened(0.25), 12, 3.5, 0.13, 0.35, -6.0, 120.0)
	CombatFX.splat(Vector3(global_position.x, Ground.height_at(global_position), global_position.z), color.darkened(0.2), 0.45)
	queue_free()
