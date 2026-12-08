class_name PlayerCombat
extends Node
## Combate híbrido: el jugador posiciona y esquiva; el ataque básico es automático.
##
## - Selecciona el enemigo vivo más cercano dentro de `acquire_range`
##   (con histéresis para no saltar de objetivo constantemente).
## - Si el objetivo está al alcance del arma, ataca al ritmo del arma.
## - El daño se aplica en el instante de impacto, a TODOS los enemigos dentro
##   del arco del arma: rodearse de enemigos o alinearlos importa.
## - Atacar ralentiza el movimiento (según el arma); esquivar cancela el ataque.
## - Combo: cada `combo_length` golpes el arma da un remate (AttackPattern).
## - Las armas a distancia disparan un MagicProjectile en vez del tajo.
## - Todo el daño del héroe pasa por deal_damage(): pasiva del arma +
##   CharacterStats.outgoing_damage (la única fórmula).

## `finisher`: es el remate del combo. `combo_index`: golpe dentro del combo.
signal attack_started(target: Enemy, duration: float, finisher: bool, combo_index: int)
signal attack_landed(hit_count: int)
signal target_changed(target: Enemy)

@export var acquire_range: float = 8.0
@export var switch_margin: float = 1.2
## Fracción del ciclo de ataque en la que se produce el impacto.
@export_range(0.05, 0.9) var impact_point: float = 0.32
## Fracción del ciclo durante la que el jugador está "atacando" (más lento).
@export_range(0.1, 1.0) var swing_portion: float = 0.62
@export var hitstop_duration: float = 0.045
## Segundos sin atacar tras los que el combo vuelve a empezar.
@export var combo_reset_time: float = 1.3

var target: Enemy = null
var is_attacking: bool = false
## Golpes del combo dados (el siguiente golpe es el número combo_index).
var combo_index: int = 0
## Ataques básicos totales con el arma actual (para pasivas como Sobrecarga).
var attack_count: int = 0
## Estado de la pasiva del arma (cargas y su temporizador).
var passive_stacks: int = 0
var passive_timer: float = 0.0

var _player: Player
var _cycle: float = 0.6
var _elapsed: float = 0.0
var _impact_done: bool = false
var _finisher: bool = false
var _combo_idle: float = 0.0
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
	var passive := _passive()
	if passive:
		passive.tick(self, delta)
	if not is_attacking:
		_combo_idle += delta
		if _combo_idle >= combo_reset_time:
			combo_index = 0
	_update_target()
	if is_attacking:
		_advance_attack(delta)
	elif _can_start_attack():
		_start_attack()
	_update_marker(delta)


func get_player() -> Player:
	return _player


func cancel_attack() -> void:
	is_attacking = false


## Esquivar: corta el ataque y el combo, y avisa a la pasiva.
func on_dodge() -> void:
	cancel_attack()
	combo_index = 0
	var passive := _passive()
	if passive:
		passive.on_dodge(self)


## Nueva arma: combo, contadores y pasiva desde cero.
func reset_weapon_state() -> void:
	cancel_attack()
	combo_index = 0
	attack_count = 0
	passive_stacks = 0
	passive_timer = 0.0
	_cooldown = 0.0


func get_move_multiplier() -> float:
	if not is_attacking:
		return 1.0
	var data := _player.equipment.get_weapon_data()
	return data.attack_move_multiplier if data else 0.5


func has_valid_target() -> bool:
	return _is_valid(target)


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
	return _cooldown <= 0.0 and not _player.dodge.is_active and not _player.skills.is_active() and _is_valid(target) and _in_reach(target)


func _start_attack() -> void:
	var data := _player.equipment.get_weapon_data()
	_finisher = data.is_finisher_step(combo_index)
	_cycle = 1.0 / (data.attacks_per_second * _player.stats.get_value(Stat.ATTACK_SPEED))
	if _finisher:
		_cycle *= data.finisher.duration_multiplier
	_elapsed = 0.0
	_impact_done = false
	is_attacking = true
	_combo_idle = 0.0
	_cooldown = _cycle
	attack_started.emit(target, _cycle * swing_portion, _finisher, combo_index)


func _advance_attack(delta: float) -> void:
	_elapsed += delta
	if not _impact_done and _elapsed >= _cycle * impact_point:
		_impact_done = true
		_resolve_impact()
	if _elapsed >= _cycle * swing_portion:
		is_attacking = false


func _resolve_impact() -> void:
	var data := _player.equipment.get_weapon_data()
	var aim := get_aim_direction()
	if aim == Vector3.ZERO:
		aim = _player.facing
	var hits := 0
	if data.is_ranged():
		var origin := _player.global_position + aim * 0.5
		MagicProjectile.launch(self, data.projectile, origin, aim, 1.0, data.knockback, _kind(data))
		CombatFX.burst(origin + Vector3(0, 1.0, 0), data.projectile.color * 1.4, 6, 2.5, 0.1, 0.25, 0.0, 180.0)
	else:
		hits = _melee_strike(data, aim)
	combo_index += 1
	attack_count += 1
	var passive := _passive()
	if passive:
		passive.on_attack_resolved(self, hits)
	attack_landed.emit(hits)


func _melee_strike(data: WeaponData, aim: Vector3) -> int:
	var origin := _player.global_position
	var reach := data.attack_range
	var arc := data.arc_degrees
	var multiplier := 1.0
	var knockback := data.knockback
	if _finisher:
		var pattern := data.finisher
		reach += pattern.range_bonus
		arc = pattern.arc_degrees
		multiplier = pattern.damage_multiplier
		knockback *= pattern.knockback_multiplier
		if pattern.lunge > 0.0:
			_player.push(aim * pattern.lunge * 6.0)
	CombatFX.slash(origin, aim, reach, arc, data.slash_color.lightened(0.25) if _finisher else data.slash_color)
	if _finisher and arc >= 300.0:
		CombatFX.shockwave(origin, Color(data.slash_color, 0.8), reach, 0.3)
	var hits := 0
	for enemy in enemies_in_cone(origin, aim, reach, arc):
		deal_damage(enemy, multiplier, knockback, origin, _kind(data))
		hits += 1
	if hits > 0:
		CombatFX.hitstop(hitstop_duration * (1.6 if _finisher else 1.0))
		CombatFX.shake(0.35 if _finisher else 0.22)
	return hits


# --- Daño (único punto de entrada) --------------------------------------------------

## Aplica un golpe del héroe a `enemy`. `multiplier` escala el daño del arma
## (remates, habilidades); la pasiva y CharacterStats hacen el resto.
## Devuelve el daño infligido.
func deal_damage(enemy: Enemy, multiplier: float, knockback: float, source_position: Vector3, kind: int = -1) -> int:
	if not _is_valid(enemy):
		return 0
	var weapon := _player.equipment.weapon
	if weapon == null:
		return 0
	if kind < 0:
		kind = _kind(weapon.data)
	var passive := _passive()
	var bonus_crit := passive.crit_bonus(self, enemy, _player.global_position) if passive else 0.0
	var critical := _player.stats.roll_critical(randf(), bonus_crit)
	var scale := multiplier * (passive.damage_multiplier(self) if passive else 1.0)
	var damage := _player.stats.outgoing_damage(weapon.get_damage() * scale, critical, kind as CharacterStats.DamageKind)
	enemy.take_hit(damage, source_position, knockback, critical)
	return damage


func enemies_in_radius(center: Vector3, radius: float) -> Array[Enemy]:
	var result: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if _is_valid(enemy) and TargetFinder.flat_distance(center, enemy.global_position) <= radius + enemy.get_radius():
			result.append(enemy)
	return result


## Enemigos dentro de un sector circular (alcance + radio de cada enemigo).
func enemies_in_cone(origin: Vector3, direction: Vector3, reach: float, arc_degrees: float) -> Array[Enemy]:
	var result: Array[Enemy] = []
	var half_arc := deg_to_rad(arc_degrees) * 0.5
	for enemy in enemies_in_radius(origin, reach):
		var offset := enemy.global_position - origin
		offset.y = 0.0
		var distance := offset.length()
		if distance > 0.3 and arc_degrees < 359.0 and direction.angle_to(offset / distance) > half_arc:
			continue
		result.append(enemy)
	return result


func _passive() -> WeaponPassive:
	var data := _player.equipment.get_weapon_data() if _player else null
	return data.passive if data else null


static func _kind(data: WeaponData) -> CharacterStats.DamageKind:
	return CharacterStats.DamageKind.MAGIC if data.is_magic() else CharacterStats.DamageKind.PHYSICAL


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
