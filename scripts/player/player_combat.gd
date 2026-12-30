class_name PlayerCombat
extends Node
## Combate del héroe: el jugador decide cuándo atacar (botón de ataque).
##
## - Sigue al enemigo vivo más cercano dentro de `acquire_range` (con histéresis)
##   para el indicador, las habilidades y la ayuda al apuntar.
## - Mientras el botón está pulsado (o tras un toque, con un pequeño búfer)
##   ataca al ritmo del arma. Cada golpe se orienta solo hacia el enemigo más
##   cercano a su alcance (+ `aim_assist`); si no hay, hacia donde te mueves
##   o miras. Acercarse a un enemigo ya no inicia ataques por sí solo.
## - El daño se aplica en el instante de impacto, a TODOS los enemigos dentro
##   del arco del arma: rodearse de enemigos o alinearlos importa.
## - Atacar ralentiza el movimiento (según el arma); esquivar cancela el ataque.
## - Combo: cada `combo_length` golpes el arma da un remate (AttackPattern).
## - Las armas a distancia disparan un MagicProjectile en vez del tajo.
## - Todo el daño del héroe pasa por deal_damage(): pasiva del arma +
##   CharacterStats.outgoing_damage (la única fórmula).

## `finisher`: es el remate del combo. `combo_index`: paso dentro del combo (0… remate).
signal attack_started(target: Enemy, duration: float, finisher: bool, combo_index: int)
signal attack_landed(hit_count: int)
signal target_changed(target: Enemy)
## Un golpe del héroe (ataque, habilidad o efecto) ha dañado a `enemy`. `killed` si lo ha derrotado.
signal enemy_hit(enemy: Enemy, killed: bool)
## Igual que enemy_hit, con el crítico (para las pasivas del equipo).
signal hit_dealt(enemy: Enemy, critical: bool, killed: bool)

@export var acquire_range: float = 8.0
@export var switch_margin: float = 1.2
## Fracción del ciclo de ataque en la que se produce el impacto.
@export_range(0.05, 0.9) var impact_point: float = 0.32
## Fracción del ciclo durante la que el jugador está "atacando" (más lento).
@export_range(0.1, 1.0) var swing_portion: float = 0.62
## Pausa al impactar, multiplicada por el peso del arma y acotada a HITSTOP_RANGE.
@export var hitstop_duration: float = 0.06
## Pausa entre 0,05 y 0,1 s (prompt de combate).
const HITSTOP_RANGE := Vector2(0.05, 0.1)
## Daño extra a un enemigo en su ventana de castigo (EnemyBrain.is_exposed).
const EXPOSED_BONUS := 1.15
## La pasiva cuenta como ventaja cuando su bonificación de daño llega a esto (Lejanía a
## partir de ~6 m, no en cualquier disparo).
const ADVANTAGE_PASSIVE := 1.15
## Segundos sin atacar tras los que el combo vuelve a empezar.
@export var combo_reset_time: float = 1.3
## Metros extra sobre el alcance del arma para orientar el golpe hacia un enemigo.
@export var aim_assist: float = 1.2
## Segundos que se recuerda un toque de ataque pulsado durante otra acción.
@export var attack_buffer_time: float = 0.3

## El jugador mantiene pulsado el ataque (teclado, mando o botón táctil).
var attack_held: bool = false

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
var _attack_buffer: float = 0.0
## Enemigo al que va el golpe en curso (puede ser null: golpe al aire).
var _attack_target: Enemy = null
var _attack_aim: Vector3 = Vector3(0, 0, 1)


func setup(player: Player) -> void:
	_player = player
	_marker = CombatFX.create_ground_marker(1.0, Color(1.0, 0.85, 0.35, 0.9), CombatFX.Marker.TARGET)
	_marker.name = "TargetMarker"
	_marker.visible = false
	add_child(_marker)


## Un toque de ataque: si ahora no se puede, se recuerda un instante.
func request_attack() -> void:
	_attack_buffer = attack_buffer_time


func tick(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_attack_buffer = maxf(0.0, _attack_buffer - delta)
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
	_attack_target = null


## Golpe dentro del combo en curso (0, 1… hasta el remate). v0.88.0: los clips y el lado
## del tajo van por este paso, no por `combo_index` (que sigue contando), así cada combo
## se ve igual: el primer golpe, el segundo y el remate.
func combo_step() -> int:
	var data := _player.equipment.get_weapon_data() if _player else null
	var length := data.combo_length if data and data.combo_length > 0 else 3
	return combo_index % length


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


## Dirección que el personaje debe encarar: la del golpe en curso, o el
## objetivo si está quieto con uno cerca. Vector3.ZERO si no.
func get_aim_direction() -> Vector3:
	if is_attacking:
		if _is_valid(_attack_target):
			var to_enemy := _attack_target.global_position - _player.global_position
			to_enemy.y = 0.0
			if to_enemy.length_squared() > 0.0001:
				_attack_aim = to_enemy.normalized()
		return _attack_aim
	if not _is_valid(target) or _player.move_input.length_squared() > 0.01:
		return Vector3.ZERO
	var to_target := target.global_position - _player.global_position
	to_target.y = 0.0
	return to_target.normalized() if to_target.length_squared() > 0.0001 else Vector3.ZERO


func is_target_in_reach() -> bool:
	return _is_valid(target) and _in_reach(target)


# --- Objetivo ---------------------------------------------------------------------

## Sin tipo en el parámetro: un enemigo ya liberado no pasa la comprobación de tipo.
func _is_valid(enemy: Variant) -> bool:
	# Fuera del grupo (p. ej. un jefe bajo tierra) deja de ser objetivo.
	if enemy == null or not is_instance_valid(enemy) or not (enemy as Enemy).is_alive() or not (enemy as Enemy).is_in_group(&"enemies"):
		return false
	# v1.0.2: sólo se pelea en el mismo nivel (Ground.same_level).
	return Ground.same_level(_player.global_position, (enemy as Enemy).global_position)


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
		var nearest := TargetFinder.find_nearest(_player.global_position, enemies_in_radius(_player.global_position, acquire_range), acquire_range)
		if nearest != null and nearest != target:
			if target == null or _distance(nearest) + switch_margin < _distance(target):
				target = nearest
	if target != previous:
		target_changed.emit(target)


# --- Ataque -----------------------------------------------------------------------

func _can_start_attack() -> bool:
	if not attack_held and _attack_buffer <= 0.0:
		return false
	return _cooldown <= 0.0 and not _player.dodge.is_active and not _player.skills.is_active() and _player.equipment.get_weapon_data() != null


## Enemigo más cercano al alcance del golpe (+ ayuda al apuntar), o null.
func _pick_attack_target(data: WeaponData) -> Enemy:
	var reach := data.attack_range + (0.0 if data.is_ranged() else aim_assist)
	if _is_valid(target) and _distance(target) <= reach + target.get_radius() and can_see(_player.global_position, target):
		return target
	var best: Enemy = null
	var best_distance := INF
	for enemy in enemies_in_radius(_player.global_position, reach):
		var distance := _distance(enemy)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best


func _start_attack() -> void:
	var data := _player.equipment.get_weapon_data()
	_attack_buffer = 0.0
	_attack_target = _pick_attack_target(data)
	if _attack_target:
		var to_enemy := _attack_target.global_position - _player.global_position
		to_enemy.y = 0.0
		_attack_aim = to_enemy.normalized() if to_enemy.length_squared() > 0.0001 else _player.facing
	elif _player.move_input.length_squared() > 0.01:
		_attack_aim = Vector3(_player.move_input.x, 0, _player.move_input.z).normalized()
	else:
		_attack_aim = _player.facing
	_finisher = data.is_finisher_step(combo_index)
	_cycle = 1.0 / (data.attacks_per_second * _player.stats.get_value(Stat.ATTACK_SPEED))
	if _finisher:
		_cycle *= data.finisher.duration_multiplier
	_elapsed = 0.0
	_impact_done = false
	is_attacking = true
	_combo_idle = 0.0
	_cooldown = _cycle
	PerfMonitor.mark(&"ataque")
	attack_started.emit(_attack_target, _cycle * swing_portion, _finisher, combo_step())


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
		aim = _attack_aim
	var hits := 0
	if data.is_ranged():
		_shoot(data, aim)
	else:
		hits = _melee_strike(data, aim)
	combo_index += 1
	attack_count += 1
	var passive := _passive()
	if passive:
		passive.on_attack_resolved(self, hits)
	attack_landed.emit(hits)


## Disparo del arma a distancia. El remate (v0.64.0) puede abrir un abanico de disparos
## (bastón: «Triple descarga») o usar su propio proyectil (arco: «Flecha cargada»).
func _shoot(data: WeaponData, aim: Vector3) -> void:
	var spec := data.projectile
	var count := 1
	var spread := 0.0
	var multiplier := 1.0
	var knockback := data.knockback
	if _finisher:
		var pattern := data.finisher
		if pattern.projectile:
			spec = pattern.projectile
		count = maxi(1, pattern.projectiles)
		spread = deg_to_rad(pattern.spread_degrees)
		multiplier = pattern.damage_multiplier
		knockback *= pattern.knockback_multiplier
	var origin := _player.global_position + aim * 0.5
	for i in count:
		var turn := 0.0 if count == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / (count - 1))
		MagicProjectile.launch(self, spec, origin, aim.rotated(Vector3.UP, turn), multiplier, knockback, _kind(data))
	var flash := spec.color * (1.8 if _finisher else 1.4)
	CombatFX.burst(origin + Vector3(0, 1.0, 0), flash, 14 if _finisher else 6, 3.5 if _finisher else 2.5, 0.12, 0.3, 0.0, 180.0)
	# v0.67.0: destello al disparar, donde nace el proyectil.
	CombatFX.impact_flash(Vector3(origin.x, MagicProjectile.HEIGHT, origin.z) + aim * 0.75, (0.75 if _finisher else 0.5) * (0.65 if spec.arrow_model else 1.0))
	if _finisher:
		CombatFX.shockwave(_player.global_position, Color(spec.color, 0.7), 1.6, 0.25)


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
	var color := data.slash_color.lightened(0.25) if _finisher else data.slash_color
	# Las dagas (v0.64.0): izquierda, derecha y remate con las dos (dos tajos cruzados).
	var daggers := data.style == WeaponData.Style.DAGGERS
	var from_left := daggers and not _finisher and combo_step() % 2 == 0
	# El tajo barre hacia donde va la hoja de verdad (cada clip de la serie va a un lado).
	var sweep := _player.animator.blade_sweep(aim) if _player.animator else 0.0
	if sweep != 0.0:
		from_left = sweep > 0.0
	# Cada golpe de la serie inclina el tajo a un lado; el remate, plano y más largo.
	var tilt := 0.0 if _finisher else (1.0 if combo_step() % 2 == 0 else -1.0)
	var heavy := _finisher or data.hit_weight >= 1.4
	# v0.88.0: el remate barre un poco más lejos que su alcance y golpea el suelo.
	CombatFX.slash(origin, aim, reach * (1.12 if _finisher else 1.0), arc, color, from_left, tilt, heavy)
	if _finisher and arc < 300.0:
		var ground := origin + aim * reach * 0.7
		CombatFX.shockwave(ground, Color(data.slash_color, 0.75), reach * 0.55, 0.28)
		CombatFX.burst(ground + Vector3(0, 0.1, 0), Color(0.8, 0.72, 0.58), 10, 3.2, 0.12, 0.4, -9.0, 75.0)
		CombatFX.camera_punch(0.04, 0.12)
	if daggers and _finisher:
		CombatFX.slash(origin, aim, reach, arc, color, true, 0.6, heavy)
	if _finisher and arc >= 300.0:
		CombatFX.shockwave(origin, Color(data.slash_color, 0.8), reach, 0.3)
	var hits := 0
	for enemy in enemies_in_cone(origin, aim, reach, arc):
		deal_damage(enemy, multiplier, knockback, origin, _kind(data))
		hits += 1
	if hits > 0:
		# El peso del arma decide cuánto "se nota" el golpe: pausa y sacudida.
		var weight := data.hit_weight * (1.6 if _finisher else 1.0)
		CombatFX.hitstop(clampf(hitstop_duration * weight, HITSTOP_RANGE.x, HITSTOP_RANGE.y))
	return hits


# --- Daño (único punto de entrada) --------------------------------------------------

## Aplica un golpe del héroe a `enemy`. `multiplier` escala el daño del arma
## (remates, habilidades); la pasiva y CharacterStats hacen el resto.
## Devuelve el daño infligido.
## `from_skill`: el golpe es de una habilidad (destello más largo y rebote en el enemigo).
func deal_damage(enemy: Enemy, multiplier: float, knockback: float, source_position: Vector3, kind: int = -1, from_skill: bool = false) -> int:
	if not _is_valid(enemy):
		return 0
	var weapon := _player.equipment.weapon
	if weapon == null:
		return 0
	if kind < 0:
		kind = _kind(weapon.data)
	var passive := _passive()
	var bonus_crit := passive.crit_bonus(self, enemy, _player.global_position) if passive else 0.0
	# v1.0: la regla de la senda (SendaRules) puede dar crítico y daño a este golpe.
	var rules := _player.sendas
	bonus_crit += rules.crit_bonus(enemy, from_skill)
	var critical := _player.stats.roll_critical(randf(), bonus_crit)
	var scale := multiplier * (passive.damage_multiplier(self) * passive.damage_against(self, enemy) if passive else 1.0)
	scale *= rules.damage_multiplier(enemy, from_skill)
	# Maestría: cada nivel del arma refuerza todas sus habilidades (CharacterProgression.skill_power).
	if from_skill and _player.progression:
		scale *= _player.progression.skill_power(weapon.data.style)
	# Golpe con ventaja (número amarillo): enemigo en su ventana de castigo (recuperándose
	# o aturdido), que además recibe EXPOSED_BONUS, o la pasiva del arma da ventaja aquí
	# (Lejanía a distancia, Puñalada por la espalda…). Decisión del prompt de combate.
	var exposed := enemy.brain.is_exposed()
	if exposed:
		scale *= EXPOSED_BONUS
	var advantage := exposed or bonus_crit > 0.0 or (passive != null and passive.damage_against(self, enemy) >= ADVANTAGE_PASSIVE)
	var damage := _player.stats.outgoing_damage(weapon.get_damage() * scale, critical, kind as CharacterStats.DamageKind)
	var number := CombatFX.hit_kind(critical, kind == CharacterStats.DamageKind.ELEMENTAL, advantage)
	# Impacto (Fuerza según el arma): más empuje.
	if not enemy.take_hit(damage, source_position, knockback * _player.stats.get_value(Stat.IMPACT), critical, weapon.data.family_id, from_skill, number):
		# v1.0: golpe parado (escudo de élite, invulnerable): ni cargas, ni robo de vida, ni
		# efectos elementales, ni maná por golpe.
		return 0
	if critical:
		# Sacudida leve en los críticos (los básicos normales no sacuden: prompt de combate).
		CombatFX.shake(0.22)
	rules.on_hit(enemy, damage, from_skill)
	enemy_hit.emit(enemy, enemy.health.is_dead)
	hit_dealt.emit(enemy, critical, enemy.health.is_dead)
	return damage


# --- Estados de las sendas (v1.0, docs/TALENTS.md) ---------------------------------

## Quemadura: fracción del daño del arma por segundo. Veneno: lo mismo, por carga.
const BURN_DPS := 0.25
const POISON_DPS := 0.07


## Pone un estado al enemigo con el daño por segundo que le toca al héroe ahora (la
## Quemadura escala como daño elemental; el Veneno, como el del arma).
func apply_status(enemy: Enemy, kind: int, stacks: int = 1) -> bool:
	if kind < 0 or stacks <= 0 or not _is_valid(enemy):
		return false
	var status := EnemyStatus.of(enemy)
	var weapon := _player.equipment.weapon
	if status == null or weapon == null:
		return false
	var dps := 0.0
	match kind:
		EnemyStatus.Kind.BURN:
			dps = _player.stats.outgoing_damage(weapon.get_damage() * BURN_DPS, false, CharacterStats.DamageKind.ELEMENTAL)
		EnemyStatus.Kind.POISON:
			dps = _player.stats.outgoing_damage(weapon.get_damage() * POISON_DPS, false, _kind(weapon.data))
	return status.apply(kind as EnemyStatus.Kind, stacks, dps)


## Lo que una habilidad deja en un enemigo al que acaba de dañar: su estado y, si congela,
## el hielo. Las habilidades lo llaman tras un golpe que entró.
func afflict(enemy: Enemy, kind: int, stacks: int, freeze_time: float = 0.0) -> void:
	if not _is_valid(enemy):
		return
	if kind >= 0:
		apply_status(enemy, kind, stacks)
	if freeze_time > 0.0:
		var status := EnemyStatus.of(enemy)
		if status:
			status.freeze(freeze_time, true)


## v0.83.0: sólo los que se ven desde `center`: ningún golpe ni habilidad atraviesa un muro
## (antes la Danza de sombras alcanzaba enemigos de la sala de al lado en la cueva).
func enemies_in_radius(center: Vector3, radius: float) -> Array[Enemy]:
	var result: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if _is_valid(enemy) and TargetFinder.flat_distance(center, enemy.global_position) <= radius + enemy.get_radius() \
				and can_see(center, enemy):
			result.append(enemy)
	return result


## ¿Hay línea libre (sin decorado sólido) entre `from` y el enemigo? Lo que está pegado
## siempre cuenta: el rayo podría salir de dentro de una roca en la que el héroe se apoya.
func can_see(from: Vector3, enemy: Enemy) -> bool:
	if TargetFinder.flat_distance(from, enemy.global_position) <= enemy.get_radius() + 0.6:
		return true
	return WorldQuery.has_line_of_sight(_player, from, enemy.global_position)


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
