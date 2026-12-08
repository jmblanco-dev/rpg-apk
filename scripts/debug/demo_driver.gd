extends Node
## Piloto automático para capturas y pruebas visuales. Sólo se activa con
## el argumento de usuario `--demo`:
##   godot --path . --write-movie out/frame.png --fixed-fps 30 --quit-after 450 -- --demo
## Se acerca al enemigo más cercano, lo rodea, ataca y esquiva cada pocos segundos.

var player: Player
var _time: float = 0.0
var _next_dodge: float = 2.5


func _physics_process(delta: float) -> void:
	if player == null or player.health.is_dead:
		_set_move(Vector2.ZERO)
		return
	_time += delta
	var target := TargetFinder.find_nearest(player.global_position, get_tree().get_nodes_in_group(&"enemies"), 50.0)
	var desired := Vector3(1, 0, 0.3)
	if target:
		var to_target := target.global_position - player.global_position
		to_target.y = 0.0
		var tangent := to_target.cross(Vector3.UP).normalized()
		desired = to_target.normalized() * clampf(to_target.length() - 1.8, -1.0, 1.0) + tangent * 0.6
	_set_move(_world_to_input(desired))
	# Sin ataque automático: mantiene el botón mientras tenga un enemigo cerca.
	player.set_attack_pressed(target != null and player.global_position.distance_to(target.global_position) < 3.5)
	if _time >= _next_dodge:
		_next_dodge = _time + 2.8
		player.request_dodge()


func _world_to_input(direction: Vector3) -> Vector2:
	var camera := get_viewport().get_camera_3d()
	var right := Vector3(camera.global_basis.x.x, 0, camera.global_basis.x.z).normalized()
	var forward := Vector3(-camera.global_basis.z.x, 0, -camera.global_basis.z.z).normalized()
	return Vector2(direction.dot(right), -direction.dot(forward)).limit_length(1.0)


func _set_move(input: Vector2) -> void:
	for pair in [[InputSetup.MOVE_LEFT, -input.x], [InputSetup.MOVE_RIGHT, input.x], [InputSetup.MOVE_UP, -input.y], [InputSetup.MOVE_DOWN, input.y]]:
		if pair[1] > 0.05:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])
