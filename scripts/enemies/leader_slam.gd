class_name LeaderSlam
extends Node
## Ataque propio de los jefes de grupo (v0.76.0; Lobo alfa, Espectro mayor…): cada EVERY
## segundos, si el héroe está cerca, marca un anillo en el suelo a su alrededor que se
## llena (WINDUP) y golpea fuerte. Se esquiva saliendo del anillo o rodando a tiempo.
## Antes un jefe de grupo era sólo un enemigo más grande con más vida.

const EVERY := 7.5
const FIRST := 3.5
const RADIUS := 2.8
const WINDUP := 0.95
const DAMAGE := 1.1
const NEAR := 6.5

var enemy: Enemy
var _timer := FIRST
var _windup := -1.0
var _at := Vector3.ZERO
var _marker: MeshInstance3D


func setup(owner_enemy: Enemy) -> void:
	enemy = owner_enemy
	name = "LeaderSlam"


func _physics_process(delta: float) -> void:
	if enemy == null or not enemy.is_alive() or enemy.dormant:
		_cancel()
		return
	# v1.0: aturdido (escudo, savia, nova…) no golpea: el aviso en curso se corta y el
	# reloj no corre. Antes el anillo salía igual y castigaba al que lo había aturdido.
	if enemy.is_stunned():
		if _windup >= 0.0:
			_cancel()
			_timer = maxf(_timer, 1.5)
		return
	if _windup >= 0.0:
		_windup += delta
		if _marker:
			_marker.set_instance_shader_parameter(&"fill", clampf(_windup / WINDUP, 0.02, 1.0))
		if _windup >= WINDUP:
			_strike()
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.health.is_dead or TargetFinder.flat_distance(player.global_position, enemy.global_position) > NEAR:
		return
	_timer -= delta
	if _timer <= 0.0:
		start()


## Empieza el aviso (público para los tests).
func start() -> void:
	MechanicTips.notify(&"leader")
	_timer = EVERY
	_windup = 0.0
	_at = enemy.global_position
	_at.y = Ground.height_at(_at)
	_marker = CombatFX.create_ground_marker(RADIUS, Color(1.0, 0.36, 0.16, 0.9), CombatFX.Marker.DANGER)
	_marker.name = "LeaderSlamMarker"
	enemy.get_parent().add_child(_marker)
	_marker.global_position = _at + Vector3(0, 0.05, 0)
	_marker.set_instance_shader_parameter(&"fill", 0.02)
	CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.7, 0), "¡!", Color(1.0, 0.6, 0.25), true)
	if enemy.model.has_method("flash"):
		enemy.model.call("flash", Color(1.0, 0.6, 0.25, 1.0), WINDUP)


func is_winding_up() -> bool:
	return _windup >= 0.0


func _strike() -> void:
	_windup = -1.0
	if _marker:
		_marker.queue_free()
		_marker = null
	CombatFX.shockwave(_at, Color(1.0, 0.6, 0.25, 0.9), RADIUS * 1.15, 0.35)
	CombatFX.burst(_at + Vector3(0, 0.3, 0), enemy.data.body_color.lightened(0.3), 16, 5.0, 0.12, 0.45, -8.0, 80.0)
	CombatFX.shake(0.2)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player and not player.health.is_dead and TargetFinder.flat_distance(_at, player.global_position) <= RADIUS + 0.2:
		player.receive_hit(roundi(enemy.data.attack_damage * DAMAGE), _at, 9.0)


func _cancel() -> void:
	_windup = -1.0
	if _marker and is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null


func _exit_tree() -> void:
	_cancel()
