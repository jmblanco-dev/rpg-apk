class_name SlimeAI
extends EnemyBrain
## IA del slime: persigue a saltitos y ataca con un salto en plancha.
##
##   IDLE ──(jugador cerca)──▶ CHASE ──(a distancia de ataque)──▶ WINDUP
##     ▲                         ▲                                   │
##     │                         └── RECOVER ◀── LEAP ◀──────────────┘
##
## En WINDUP marca en el suelo dónde caerá; el círculo se rellena hasta el
## impacto. Esa es la ventana del jugador para esquivar o apartarse.
## Tras el salto queda un momento vulnerable (RECOVER).
## Un aturdimiento (STUNNED) lo detiene en cualquier estado salvo en el aire,
## e interrumpe la preparación del salto.
##
## Prompt de combate (v0.48): dos ataques. Sólo el fuerte avisa.
##   · Topetazo (BUMP): pegado al héroe, se encoge un instante y embiste. Sin marca
##     en el suelo; daño BUMP_DAMAGE del golpe; ventana de castigo corta.
##   · Salto en plancha (WINDUP → LEAP): el fuerte, con marca; ventana larga.

enum State { IDLE, CHASE, WINDUP, LEAP, RECOVER, STAGGER, STUNNED, BUMP }

signal state_changed(state: State)

@export var hop_interval: float = 0.55
@export var stagger_time: float = 0.18
## Máximo alcance del salto respecto a la distancia de ataque.
@export var leap_reach_bonus: float = 1.0

const PLAYER_LAYER := 2
## Topetazo: a qué distancia lo intenta, cuánto tarda en encogerse y en embestir.
# Alcance del empujón medido desde el borde del cuerpo: el Rey Limo, más
# ancho, no llegaba nunca a 1.7 m de centro a centro.
const BUMP_REACH := 1.1
const BUMP_PREP := 0.22
const BUMP_DASH := 0.16
const BUMP_DAMAGE := 0.55
const BUMP_COOLDOWN := 1.4
const BUMP_RECOVER := 0.4

var state: State = State.IDLE
var state_time: float = 0.0
## 0..1 dentro de cada saltito de persecución.
var hop_phase: float = 0.0
## 0..1 durante el salto de ataque.
var leap_progress: float = 0.0

var _cooldown: float = 0.0
var _bump_cooldown: float = 0.0
var _bump_hit := false
var _bump_dir := Vector3.FORWARD
## Duración de la ventana de castigo en curso (salto o topetazo).
var recover_duration: float = 0.5
## Preparación del ataque en curso (v1.0: el Rey Limo la acorta en sus saltos encadenados).
var windup_time: float = 1.0
var _stun_time: float = 0.0
var _leap_from: Vector3
var _leap_to: Vector3
var _telegraph: MeshInstance3D
## Una subclase ha fijado windup_time para el siguiente ataque.
var _custom_windup := false


func setup(owner_enemy: Enemy) -> void:
	super.setup(owner_enemy)
	_telegraph = CombatFX.create_ground_marker(enemy.data.impact_radius, Color(1.0, 0.28, 0.2, 0.9), CombatFX.Marker.DANGER)
	_telegraph.name = "Telegraph"
	_telegraph.visible = false
	add_child(_telegraph)
	_cooldown = randf_range(0.3, 1.0)


func physics_tick(delta: float) -> Vector3:
	state_time += delta
	_cooldown -= delta
	_bump_cooldown -= delta
	var data := enemy.data
	var player := find_player()
	match state:
		State.IDLE:
			if player and _distance_to(player) <= data.aggro_range:
				_set_state(State.CHASE)
			return Vector3.ZERO
		State.CHASE:
			if player == null:
				_set_state(State.IDLE)
				return Vector3.ZERO
			var to_player := _flat(player.global_position - enemy.global_position)
			enemy.face(to_player, delta)
			if to_player.length() <= data.body_radius + BUMP_REACH and _bump_cooldown <= 0.0:
				_bump_dir = to_player.normalized()
				_bump_hit = false
				_set_state(State.BUMP)
				return Vector3.ZERO
			if to_player.length() <= data.attack_trigger_range and _cooldown <= 0.0:
				_begin_windup(player)
				return Vector3.ZERO
			hop_phase = fmod(hop_phase + delta / hop_interval, 1.0)
			# Avanza sólo en el aire durante el saltito.
			var hop_speed := sin(clampf(hop_phase / 0.7, 0.0, 1.0) * PI)
			return steer(to_player.normalized() * data.move_speed * 1.6 * hop_speed, player.global_position, delta)
		State.WINDUP:
			enemy.face(_leap_to - enemy.global_position, delta, 14.0)
			_telegraph.set_instance_shader_parameter(&"fill", clampf(state_time / windup_time, 0.02, 1.0))
			if state_time >= windup_time:
				_windup_done()
			return Vector3.ZERO
		State.LEAP:
			leap_progress = clampf(state_time / data.attack_duration, 0.0, 1.0)
			if leap_progress >= 1.0:
				_impact()
				return Vector3.ZERO
			return (_leap_to - _leap_from) / data.attack_duration
		State.BUMP:
			if state_time < BUMP_PREP:
				enemy.face(_bump_dir, delta, 16.0)
				return Vector3.ZERO
			if not _bump_hit and player and _distance_to(player) <= data.body_radius + 0.75:
				_bump_hit = true
				player.receive_hit(maxi(1, roundi(data.attack_damage * BUMP_DAMAGE)), enemy.global_position, data.attack_knockback * 0.6)
			if state_time >= BUMP_PREP + BUMP_DASH:
				_bump_cooldown = BUMP_COOLDOWN
				recover_duration = BUMP_RECOVER
				_set_state(State.RECOVER)
				return Vector3.ZERO
			return _bump_dir * data.move_speed * 3.4
		State.RECOVER:
			if state_time >= recover_duration:
				_set_state(State.CHASE)
			return Vector3.ZERO
		State.STAGGER:
			if state_time >= stagger_time:
				_set_state(State.CHASE)
			return Vector3.ZERO
		State.STUNNED:
			if state_time >= _stun_time:
				_set_state(State.CHASE)
			return Vector3.ZERO
	return Vector3.ZERO


func stun(duration: float) -> bool:
	if state == State.LEAP:
		return false
	_stun_time = maxf(duration, _stun_time - state_time if state == State.STUNNED else 0.0)
	_set_state(State.STUNNED)
	return true


func on_hit() -> void:
	# Los golpes interrumpen la persecución, pero no un ataque ya iniciado:
	# el jugador no puede anular la amenaza sólo atacando.
	# Un jefe no se tambalea: si no, basta con pegarle para que nunca ataque.
	if enemy.data.rank == EnemyData.Rank.BOSS:
		return
	if state == State.CHASE or state == State.IDLE:
		_set_state(State.STAGGER)


func is_exposed() -> bool:
	return state == State.RECOVER or state == State.STUNNED


func on_death() -> void:
	_telegraph.visible = false
	set_physics_process(false)


func accepts_knockback() -> bool:
	return state != State.LEAP and state != State.WINDUP


## Fin de la preparación: salta (SlimeKingAI la usa también para su ola).
func _windup_done() -> void:
	_begin_leap()


func _begin_windup(player: Player) -> void:
	var data := enemy.data
	if windup_time <= 0.0 or not _custom_windup:
		windup_time = data.attack_windup
	_custom_windup = false
	_leap_from = enemy.global_position
	var offset := _flat(player.global_position - _leap_from)
	_leap_to = _leap_from + offset.limit_length(data.attack_trigger_range + leap_reach_bonus)
	_telegraph.global_position = _leap_to + Vector3(0, 0.05, 0)
	_telegraph.set_instance_shader_parameter(&"fill", 0.02)
	_telegraph.visible = true
	_set_state(State.WINDUP)


func _begin_leap() -> void:
	_leap_from = enemy.global_position
	leap_progress = 0.0
	enemy.set_collision_mask_value(PLAYER_LAYER, false)
	_set_state(State.LEAP)


func _impact() -> void:
	var data := enemy.data
	_telegraph.visible = false
	enemy.set_collision_mask_value(PLAYER_LAYER, true)
	_cooldown = data.attack_cooldown
	CombatFX.shockwave(enemy.global_position, Color(1.0, 0.95, 0.85, 0.9), data.impact_radius * 1.2, 0.3)
	CombatFX.burst(enemy.global_position + Vector3(0, 0.1, 0), data.body_color.lightened(0.2), 12, 4.0, 0.15, 0.4, -12.0, 85.0)
	CombatFX.shake(0.2)
	var player := find_player()
	if player and _distance_to(player) <= data.impact_radius + 0.35:
		player.receive_hit(data.attack_damage, enemy.global_position, data.attack_knockback)
	recover_duration = data.recover_time
	_set_state(State.RECOVER)


func _set_state(new_state: State) -> void:
	if state == State.WINDUP and new_state != State.LEAP:
		_telegraph.visible = false
	state = new_state
	state_time = 0.0
	state_changed.emit(state)


func _distance_to(player: Player) -> float:
	return TargetFinder.flat_distance(enemy.global_position, player.global_position)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
