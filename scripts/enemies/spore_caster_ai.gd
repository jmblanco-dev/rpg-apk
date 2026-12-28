class_name SporeCasterAI
extends EnemyBrain
## IA del hongo lanzaesporas: enemigo a distancia.
##
##   IDLE ─▶ MOVE (se acerca, se aleja o rodea para tener línea de tiro)
##             │ (a distancia de tiro, con línea libre y sin enfriamiento)
##             ▼
##           AIM (marca en el suelo la línea del disparo; la sigue y la fija
##             │  al final: la ventana para rodar o ponerse tras una roca)
##             ▼
##           RECOVER (tras disparar) ─▶ MOVE
##
## Mantiene `preferred_distance`. Sin línea de tiro (roca en medio) rodea.
##
## Prompt de combate (v0.48): dos ataques. Sólo el fuerte avisa.
##   · Escupitajo (SPIT): espora pequeña y rápida, sin línea en el suelo, cada
##     SPIT_COOLDOWN entre disparos fuertes; SPIT_DAMAGE del golpe.
##   · Disparo apuntado (AIM): el fuerte, con su línea; ventana de castigo después.

enum State { IDLE, MOVE, AIM, RECOVER, STAGGER, STUNNED, SPIT }

const SPIT_PREP := 0.28
const SPIT_DAMAGE := 0.5
const SPIT_COOLDOWN := 2.2
const SPIT_RECOVER := 0.25

signal state_changed(state: State)
signal fired

@export var stagger_time: float = 0.2
## Fracción del aviso tras la que la dirección del disparo queda fija.
@export_range(0.0, 1.0) var aim_lock: float = 0.7

var state: State = State.IDLE
var state_time: float = 0.0
## 0..1 durante el aviso (para la animación).
var aim_progress: float = 0.0
## Fase del paso al caminar (para la animación).
var walk_phase: float = 0.0
var moving: bool = false

var _cooldown: float = 0.0
var _spit_cooldown: float = 0.0
var _recover_duration: float = 0.5
var _stun_time: float = 0.0
var _aim: Vector3 = Vector3.FORWARD
var _strafe_sign: float = 1.0
var _strafe_timer: float = 0.0
var _line: MeshInstance3D
var _line_material: StandardMaterial3D


func setup(owner_enemy: Enemy) -> void:
	super.setup(owner_enemy)
	_cooldown = randf_range(0.8, 1.6)
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0
	_build_line()


func physics_tick(delta: float) -> Vector3:
	state_time += delta
	_cooldown -= delta
	_spit_cooldown -= delta
	var data := enemy.data
	var player := find_player()
	moving = false
	match state:
		State.IDLE:
			if player and _distance_to(player) <= data.aggro_range:
				_set_state(State.MOVE)
			return Vector3.ZERO
		State.MOVE:
			if player == null:
				_set_state(State.IDLE)
				return Vector3.ZERO
			return _move(player, delta)
		State.AIM:
			aim_progress = clampf(state_time / data.attack_windup, 0.0, 1.0)
			if player and aim_progress < aim_lock:
				_aim = _flat(player.global_position - enemy.global_position).normalized()
			enemy.face(_aim, delta, 16.0)
			_update_line()
			if aim_progress >= 1.0:
				_shoot()
			return Vector3.ZERO
		State.SPIT:
			if player:
				enemy.face(_flat(player.global_position - enemy.global_position), delta, 16.0)
			if state_time >= SPIT_PREP:
				_spit(player)
			return Vector3.ZERO
		State.RECOVER:
			if state_time >= _recover_duration:
				_set_state(State.MOVE)
			return Vector3.ZERO
		State.STAGGER:
			if state_time >= stagger_time:
				_set_state(State.MOVE)
			return Vector3.ZERO
		State.STUNNED:
			if state_time >= _stun_time:
				_set_state(State.MOVE)
			return Vector3.ZERO
	return Vector3.ZERO


func _move(player: Player, delta: float) -> Vector3:
	var data := enemy.data
	var to_player := _flat(player.global_position - enemy.global_position)
	var distance := to_player.length()
	var toward := to_player / maxf(distance, 0.001)
	var sight := WorldQuery.has_line_of_sight(enemy, enemy.global_position, player.global_position)
	enemy.face(toward, delta)
	if sight and distance <= data.attack_trigger_range and _cooldown <= 0.0:
		_begin_aim(toward)
		return Vector3.ZERO
	if sight and distance <= data.attack_trigger_range and _spit_cooldown <= 0.0 and _cooldown > 0.6:
		_set_state(State.SPIT)
		return Vector3.ZERO
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_timer = randf_range(1.2, 2.4)
		_strafe_sign = -_strafe_sign
	var side := Vector3(toward.z, 0, -toward.x) * _strafe_sign
	var desired := Vector3.ZERO
	if not sight:
		# Roca en medio: rodea acercándose un poco.
		desired = side + toward * 0.5
	elif distance > data.attack_trigger_range:
		desired = toward + side * 0.3
	elif distance < data.preferred_distance:
		desired = -toward + side * 0.4
	else:
		desired = side * 0.6
	if desired.length_squared() < 0.0001:
		return Vector3.ZERO
	moving = true
	walk_phase = fmod(walk_phase + delta * 3.2, 1.0)
	# Ronda y se retira: no va a un punto, así que sólo cuenta el tiempo bordeando.
	return steer(desired.normalized() * data.move_speed, Vector3.INF, delta)


func on_hit() -> void:
	if state == State.MOVE or state == State.IDLE:
		_set_state(State.STAGGER)


func stun(duration: float) -> bool:
	_stun_time = maxf(duration, _stun_time - state_time if state == State.STUNNED else 0.0)
	_set_state(State.STUNNED)
	return true


func is_exposed() -> bool:
	return state == State.RECOVER or state == State.STUNNED


func on_death() -> void:
	_line.visible = false
	set_physics_process(false)


func _begin_aim(direction: Vector3) -> void:
	_aim = direction
	aim_progress = 0.0
	_line.visible = true
	_update_line()
	_set_state(State.AIM)


func _shoot() -> void:
	var data := enemy.data
	_line.visible = false
	_cooldown = data.attack_cooldown
	EnemyProjectile.fire(enemy, enemy.global_position + _aim * (data.body_radius + 0.25), _aim)
	CombatFX.burst(enemy.global_position + Vector3(0, 1.2, 0) + _aim * 0.5, data.body_color.lightened(0.3), 10, 3.0, 0.12, 0.3, 0.0, 60.0)
	fired.emit()
	_recover_duration = data.recover_time
	_spit_cooldown = SPIT_COOLDOWN * 0.5
	_set_state(State.RECOVER)


## Escupitajo rápido: más pequeño, más veloz y más flojo que el disparo apuntado.
func _spit(player: Player) -> void:
	var data := enemy.data
	_spit_cooldown = SPIT_COOLDOWN
	_recover_duration = SPIT_RECOVER
	if player:
		var aim := _flat(player.global_position - enemy.global_position).normalized()
		var shot := EnemyProjectile.fire(enemy, enemy.global_position + aim * (data.body_radius + 0.25), aim)
		if shot:
			shot.damage = maxi(1, roundi(data.attack_damage * SPIT_DAMAGE))
			shot.radius *= 0.65
			shot.speed *= 1.35
			shot.knockback *= 0.5
			shot.scale = Vector3.ONE * 0.65
		fired.emit()
	_set_state(State.RECOVER)


func _set_state(new_state: State) -> void:
	if state == State.AIM and new_state != State.AIM:
		_line.visible = false
	state = new_state
	state_time = 0.0
	state_changed.emit(state)


# --- Aviso: línea en el suelo hasta donde llegará el disparo ---------------------

func _build_line() -> void:
	_line_material = StandardMaterial3D.new()
	_line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line_material.albedo_color = Color(1.0, 0.3, 0.25, 0.4)
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	_line = MeshInstance3D.new()
	_line.mesh = plane
	_line.material_override = _line_material
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.top_level = true
	_line.visible = false
	add_child(_line)


func _update_line() -> void:
	var data := enemy.data
	var start := enemy.global_position + Vector3(0, WorldQuery.SHOT_HEIGHT, 0)
	var length := data.projectile_range
	var hit: Variant = WorldQuery.hit_point(enemy, start, start + _aim * length)
	if hit != null:
		length = _flat((hit as Vector3) - start).length()
	var width := data.projectile_radius * 2.0 * lerpf(1.6, 1.0, aim_progress)
	_line.global_transform = Transform3D(Basis.looking_at(-_aim, Vector3.UP) * Basis.from_scale(Vector3(width, 1.0, length)), enemy.global_position + _aim * length * 0.5 + Vector3(0, 0.04, 0))
	var locked := aim_progress >= aim_lock
	_line_material.albedo_color = Color(1.0, 0.25, 0.2, 0.55 if locked else 0.25 + 0.2 * aim_progress)


func _distance_to(player: Player) -> float:
	return TargetFinder.flat_distance(enemy.global_position, player.global_position)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
