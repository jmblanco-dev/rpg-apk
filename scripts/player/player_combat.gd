class_name PlayerCombat
extends Node
## Combate híbrido: el jugador posiciona y esquiva; el ataque básico es automático.
##
## - Selecciona el enemigo vivo más cercano dentro de `acquire_range`
##   (con histéresis para no saltar de objetivo constantemente).
## - Si el objetivo está al alcance del arma, ataca al ritmo del arma.
## - El daño se aplica en el instante de impacto, a TODOS los enemigos dentro
##   del arco del arma: rodearse de enemigos o alinearlos importa.
## - Atacar ralentiza el movimiento; esquivar cancela el ataque.

signal attack_started(target: Enemy, duration: float)
signal attack_landed(hit_count: int)
signal target_changed(target: Enemy)

@export var acquire_range: float = 8.0
@export var switch_margin: float = 1.2
## Fracción del ciclo de ataque en la que se produce el impacto.
@export_range(0.05, 0.9) var impact_point: float = 0.32
## Fracción del ciclo durante la que el jugador está "atacando" (más lento).
@export_range(0.1, 1.0) var swing_portion: float = 0.62
@export var attack_move_multiplier: float = 0.5
@export var hitstop_duration: float = 0.045

var target: Enemy = null
var is_attacking: bool = false

var _player: Player
var _cycle: float = 0.6
var _elapsed: float = 0.0
var _impact_done: bool = false
var _cooldown: float = 0.0
var _marker: MeshInstance3D
var _marker_time: float = 0.0


func setup(player: Player) -> void:
	_player = player
	_marker = CombatFX.create_ground_marker(1.0, Color(1.0, 0.85, 0.35, 0.9))
	_marker.name = "TargetMarker"
	_marker.visible = false
	add_child(_marker)


func tick(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_update_target()
	if is_attacking:
		_advance_attack(delta)
	elif _can_start_attack():
		_start_attack()
	_update_marker(delta)


func cancel_attack() -> void:
	is_attacking = false


func get_move_multiplier() -> float:
	return attack_move_multiplier if is_attacking else 1.0


## Dirección hacia el objetivo cuando el personaje debe encararlo
## (atacando, o quieto con un objetivo cerca). Vector3.ZERO si no.
func get_aim_direction() -> Vector3:
	if not _is_valid(target):
		return Vector3.ZERO
	if not is_attacking and _player.move_input.length_squared() > 0.01:
		return Vector3.ZERO
	var to_target := target.global_position - _player.global_position
	to_target.y = 0.0
	return to_target.normalized() if to_target.length_squared() > 0.0001 else Vector3.ZERO


func is_target_in_reach() -> bool:
	return _is_valid(target) and _in_reach(target)


# --- Objetivo ---------------------------------------------------------------------

func _is_valid(enemy: Enemy) -> bool:
	return enemy != null and is_instance_valid(enemy) and enemy.is_alive()


func _distance(enemy: Enemy) -> float:
	return TargetFinder.flat_distance(_player.global_position, enemy.global_position)


func _in_reach(enemy: Enemy) -> bool:
	var data := _player.equipment.get_weapon_data()
	return data != null and _distance(enemy) <= data.attack_range + enemy.get_radius()


func _update_target() -> void:
	var previous := target
	if not _is_valid(target) or _distance(target) > acquire_range * 1.15:
		target = null
	if not is_attacking:
		var nearest := TargetFinder.find_nearest(_player.global_position, get_tree().get_nodes_in_group(&"enemies"), acquire_range)
		if nearest != null and nearest != target:
			if target == null or _distance(nearest) + switch_margin < _distance(target):
				target = nearest
	if target != previous:
		target_changed.emit(target)


# --- Ataque -----------------------------------------------------------------------

func _can_start_attack() -> bool:
	return _cooldown <= 0.0 and not _player.dodge.is_active and _is_valid(target) and _in_reach(target)


func _start_attack() -> void:
	var data := _player.equipment.get_weapon_data()
	_cycle = 1.0 / (data.attacks_per_second * _player.stats.get_value(Stat.ATTACK_SPEED))
	_elapsed = 0.0
	_impact_done = false
	is_attacking = true
	_cooldown = _cycle
	attack_started.emit(target, _cycle * swing_portion)


func _advance_attack(delta: float) -> void:
	_elapsed += delta
	if not _impact_done and _elapsed >= _cycle * impact_point:
		_impact_done = true
		_resolve_impact()
	if _elapsed >= _cycle * swing_portion:
		is_attacking = false


func _resolve_impact() -> void:
	var weapon := _player.equipment.weapon
	var data := weapon.data
	var origin := _player.global_position
	var aim := get_aim_direction()
	if aim == Vector3.ZERO:
		aim = _player.facing
	CombatFX.slash(origin, aim, data.attack_range, data.arc_degrees, data.slash_color)
	var half_arc := deg_to_rad(data.arc_degrees) * 0.5
	var hits := 0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if not _is_valid(enemy):
			continue
		var offset := enemy.global_position - origin
		offset.y = 0.0
		var distance := offset.length()
		if distance > data.attack_range + enemy.get_radius():
			continue
		if distance > 0.3 and aim.angle_to(offset / distance) > half_arc:
			continue
		var critical := _player.stats.roll_critical(randf())
		var damage := _player.stats.outgoing_damage(weapon.get_damage(), critical)
		enemy.take_hit(damage, origin, data.knockback, critical)
		hits += 1
	if hits > 0:
		CombatFX.hitstop(hitstop_duration)
		CombatFX.shake(0.22)
	attack_landed.emit(hits)


# --- Indicador de objetivo ----------------------------------------------------------

func _update_marker(delta: float) -> void:
	var has_target := _is_valid(target) and not _player.health.is_dead
	_marker.visible = has_target
	if not has_target:
		return
	_marker_time += delta
	var radius := target.get_radius() * 1.7 + sin(_marker_time * 6.0) * 0.06
	_marker.global_position = target.global_position + Vector3(0, 0.04, 0)
	_marker.scale = Vector3(radius, 1, radius)
	var color := Color(1.0, 0.85, 0.3, 0.95) if _in_reach(target) else Color(1, 1, 1, 0.55)
	_marker.set_instance_shader_parameter(&"tint", color)
