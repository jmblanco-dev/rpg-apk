class_name SylvarynAI
extends EnemyBrain
## IA de Sylvaryn, el Draco de Musgo (v0.82.0; combate ampliado en v1.0), jefe semanal
## del Bosque (WeeklyBoss): el combate que más se repite de la región. Tres fases; todo
## ataque se avisa antes en el suelo, y cada fase añade algo que aprender.
##
##   Fase 1 (tierra):
##     - Mordisco: de cerca, delante (círculo rojo).
##     - Coletazo: si estás a un lado o detrás, gira y barre a su alrededor (anillo).
##     - Aliento de esporas: a media distancia, un cono; deja nubes venenosas.
##     - Raíces que persiguen (v1.0): si te quedas lejos, pisa fuerte y brotan raíces bajo
##       tus pies una tras otra (ROOT_COUNT círculos que se llenan). Mientras tanto no se
##       mueve: acercarse es la respuesta.
##   Fase 2 (60 %): ROAR, despega y planea sobre el claro soltando semillas que estallan
##     (sueltas o en corro a tu alrededor); al final marca una franja y baja en picado por
##     ella (v1.0, antes caía sobre ti) y se queda aturdido LAND_STUN s al tocar tierra:
##     el mejor momento. Vuelve a volar cada FLIGHT_EVERY s. En tierra encadena el
##     mordisco con el coletazo si estás a su lado.
##   Fase 3 (25 %): la Penumbra lo cubre: invoca dos apagados, su aliento barre de lado a
##     lado y una coraza gris en el pecho para parte del daño (Enemy.armor). Rómpela
##     (PLATE_HEALTH del daño) y queda aturdido y sin coraza. Cada PULSE_EVERY s suelta el
##     Pulso de Penumbra (v1.0): dos anillos violetas que crecen desde él; se esquivan
##     rodando a través.
## Mientras vuela es invulnerable y atraviesa al héroe.

enum State { AWAKEN, CHASE, BITE_WINDUP, BITE, TAIL_WINDUP, TAIL, BREATH_WINDUP, BREATH, ROAR, TAKEOFF, GLIDE, LAND_WINDUP, LAND, STUNNED, RECOVER, ROOTS_WINDUP, ROOTS, DIVE, PULSE_WINDUP }

signal state_changed(state: State)
signal phase_changed(phase: int)

const FLY_RATIO := 0.6
## v1.0: cuánto duran sus avisos en cada fase (1, 2 y 3). Un bot que esquivaba cada aviso
## al instante sólo perdía un 4–12 % de la vida: en el vuelo y en la Penumbra los avisos
## se acortan para que esquivar pida estar atento. Ningún aviso baja de medio segundo.
const TEMPO := [1.0, 0.85, 0.72]
## v1.0: y lo que cubre cada golpe (la marca del suelo crece igual: sigue siendo lo que
## golpea). Con la voltereta de 3,6 m ya no basta con un paso hacia fuera.
const REACH := [1.0, 1.12, 1.25]
const PENUMBRA_RATIO := 0.25
const WORLD_MASK := 1

@export var awaken_time := 2.2
@export_group("Mordisco y coletazo")
@export var bite_windup := 0.75
@export var bite_reach := 2.6
@export var bite_radius := 1.9
@export var tail_windup := 1.0
@export var tail_radius := 4.6
const MELEE_RANGE := 4.2
@export_group("Aliento")
@export var breath_windup := 1.1
@export var breath_time := 1.8
@export var breath_length := 8.5
## Medio ángulo del cono (radianes).
@export var breath_half := 0.42
@export var breath_sweep := 1.0
const BREATH_RANGE := 10.0
const BREATH_TICK := 0.25
@export_group("Vuelo")
@export var takeoff_time := 1.4
@export var glide_time := 7.5
@export var glide_speed := 6.5
@export var seed_every := 0.9
@export var seed_fuse := 1.1
@export var seed_radius := 2.2
## Aviso del picado: la franja sigue al héroe y se fija en `dive_lock` del tiempo.
@export var land_windup := 1.4
@export_range(0.0, 1.0) var dive_lock := 0.7
@export var dive_speed := 17.0
@export var dive_width := 3.4
@export var land_radius := 2.8
@export var land_stun := 3.5
const FLIGHT_EVERY := 38.0
const FLY_HEIGHT := 5.5
@export_group("Raíces")
## Más lejos que esto durante ROOTS_PATIENCE s, llama a las raíces.
const ROOTS_RANGE := 7.5
const ROOTS_PATIENCE := 1.6
@export var roots_windup := 0.8
const ROOT_COUNT := 4
## v1.0: en la Penumbra, dos raíces más y más seguidas (con el ritmo de `TEMPO`).
const PENUMBRA_EXTRA_ROOTS := 2
const ROOT_EVERY := 0.6
@export var root_fuse := 0.8
@export var root_radius := 1.7
@export_group("Pulso de Penumbra")
const PULSE_EVERY := 11.0
const PULSE_FIRST := 4.0
@export var pulse_windup := 1.1
## v1.0: tres anillos (antes dos): con dos se esquivaba el pulso con una sola voltereta.
const PULSE_RINGS := 3
const PULSE_GAP := 0.75
const PULSE_TIME := 1.4
const PULSE_RADIUS := 11.0
const PULSE_WIDTH := 0.8
const PULSE_COLOR := Color(0.75, 0.5, 1.0, 0.9)
const BREATH_SHADER := preload("res://shaders/breath_cone.gdshader")
const DIVE_LANE_SHADER := preload("res://shaders/dive_lane.gdshader")
@export_group("Penumbra")
## Daño que aguanta la coraza del pecho (fracción de la vida máxima).
@export var plate_health := 0.08
@export var plate_armor := 0.5
@export var plate_stun := 3.0

var state: State = State.AWAKEN
var state_time := 0.0
## 1: tierra; 2: vuela; 3: Penumbra.
var phase := 1
var aim := Vector3.BACK
## Altura del vuelo (0–1) para el animador.
var flight := 0.0
var plate_left := 0
var summons: Array[Enemy] = []

var _cooldown := 1.2
var _attacks := 0
var _stun_time := 0.0
var _flight_timer := 0.0
var _mask := 0
var _center := Vector3.ZERO
var _land_at := Vector3.ZERO
var _glide_angle := 0.0
var _seed_timer := 0.0
var _root_total := ROOT_COUNT
var _seeds: Array = []
var _seeds_dropped := 0
var _breath_tick := 0.0
var _breath_from := 0.0
var _marker: MeshInstance3D
var _cone: MeshInstance3D
var _cone_material: ShaderMaterial
var _plate_on := false

var _cone_mesh: ArrayMesh
var _lane: MeshInstance3D
var _lane_material: ShaderMaterial
## v1.0: el círculo donde aterriza al final de la franja y el alcance del pulso.
var _land_marker: MeshInstance3D
var _reach_marker: MeshInstance3D
var _dive_from := Vector3.ZERO
var _dive_length := 0.0
var _dive_hit := false
## Raíces que quedan por brotar y su reloj; tiempo que el héroe lleva lejos.
var _roots_left := 0
var _root_timer := 0.0
var _far_time := 0.0
var _pulse_timer := PULSE_FIRST
## Anillos del pulso en marcha: [{"time", "hit", "ring"}] (todos salen del mismo centro;
## "ring" es su marcador en el suelo, que se dibuja con el ancho real con el que golpea).
var _pulses: Array = []
var _pulse_center := Vector3.ZERO


func setup(owner_enemy: Enemy) -> void:
	super.setup(owner_enemy)
	# v1.0: freno más estricto que el de los jefes del templo (es el reto semanal): ~2× el
	# daño normal de un héroe a su nivel, y sin saltarse fases (phase_floor).
	guard = BossGuard.new(0.15)
	# El centro del claro (la Hondonada está en el origen).
	_center = Vector3.ZERO
	_marker = _new_marker()
	_build_cone()
	_build_lane()
	_mask = enemy.collision_mask
	enemy.health.damaged.connect(_on_damaged)
	_set_state(State.AWAKEN)
	Sfx.play(Sfx.DRAGON_ROAR)


# --- Bucle ----------------------------------------------------------------------------------

## Duración de un aviso en la fase actual (también la usa el animador).
func windup(base: float) -> float:
	return base * TEMPO[clampi(phase, 1, TEMPO.size()) - 1]


## Radio o ángulo de un golpe en la fase actual (también la usa el animador).
func area(base: float) -> float:
	return base * REACH[clampi(phase, 1, REACH.size()) - 1]


func physics_tick(delta: float) -> Vector3:
	state_time += delta
	_cooldown -= delta
	_tick_seeds(delta)
	_tick_pulses(delta)
	if phase >= 2 and state == State.CHASE:
		_flight_timer -= delta
	if phase == 3 and state == State.CHASE:
		_pulse_timer -= delta
	var data := enemy.data
	var player := find_player()
	# Cuánto lleva el héroe fuera del alcance de las fauces (cuenta también mientras ataca).
	if player and not is_flying():
		var gap := _flat(player.global_position - enemy.global_position).length()
		_far_time = _far_time + delta if gap > ROOTS_RANGE else 0.0
	match state:
		State.AWAKEN:
			if state_time >= awaken_time:
				_set_state(State.CHASE)
		State.CHASE:
			if player == null:
				return Vector3.ZERO
			var to_player := _flat(player.global_position - enemy.global_position)
			enemy.face(to_player, delta, 4.0)
			if phase >= 2 and _flight_timer <= 0.0:
				_begin_takeoff()
				return Vector3.ZERO
			if phase == 3 and _pulse_timer <= 0.0 and _cooldown <= 0.0:
				_begin_pulse()
				return Vector3.ZERO
			if _cooldown <= 0.0 and _choose_attack(player, to_player):
				return Vector3.ZERO
			if to_player.length() > MELEE_RANGE * 0.7:
				return steer(to_player.normalized() * data.move_speed, player.global_position, delta)
		State.BITE_WINDUP:
			_fill(state_time / windup(bite_windup))
			if state_time >= windup(bite_windup):
				_bite()
		State.BITE:
			if state_time >= 0.35:
				# Desde la fase 2 encadena el coletazo si el héroe se le ha puesto al lado.
				if phase >= 2 and player and _beside(player):
					_begin_tail()
				else:
					_set_state(State.RECOVER)
		State.TAIL_WINDUP:
			_marker.global_position = _flat(enemy.global_position) + Vector3(0, 0.05, 0)
			_fill(state_time / windup(tail_windup))
			if state_time >= windup(tail_windup):
				_tail()
		State.TAIL:
			if state_time >= 0.5:
				_set_state(State.RECOVER)
		State.BREATH_WINDUP:
			if player and state_time < windup(breath_windup) * 0.7:
				var toward := _flat(player.global_position - enemy.global_position)
				if toward.length() > 0.5:
					aim = toward.normalized()
			enemy.face(aim, delta, 8.0)
			_update_cone(state_time / windup(breath_windup))
			if state_time >= windup(breath_windup):
				_begin_breath()
		State.BREATH:
			_breath_tick_fn(delta)
		State.ROAR:
			if state_time >= 1.6:
				if phase == 3:
					_summon()
					_set_state(State.CHASE)
				else:
					_begin_takeoff()
		State.TAKEOFF:
			flight = clampf(state_time / takeoff_time, 0.0, 1.0)
			if state_time >= takeoff_time:
				_glide_angle = atan2(enemy.global_position.z - _center.z, enemy.global_position.x - _center.x)
				_seed_timer = 0.4
				_set_state(State.GLIDE)
		State.GLIDE:
			return _glide(delta, player)
		State.LAND_WINDUP:
			# Apunta el picado: la franja sigue al héroe hasta fijarse.
			var progress := clampf(state_time / windup(land_windup), 0.0, 1.0)
			if player and progress < dive_lock:
				var toward := _flat(player.global_position - enemy.global_position)
				if toward.length() > 0.5:
					aim = toward.normalized()
			enemy.face(aim, delta, 6.0)
			flight = 1.0 - 0.15 * progress
			_update_lane(progress)
			if state_time >= windup(land_windup):
				_begin_dive()
		State.DIVE:
			return _dive_tick(player)
		State.ROOTS_WINDUP:
			if player:
				enemy.face(_flat(player.global_position - enemy.global_position), delta, 6.0)
			if state_time >= windup(roots_windup):
				_stomp_roots()
		State.ROOTS:
			_root_timer -= delta
			if _roots_left > 0 and _root_timer <= 0.0 and player:
				_root_timer = windup(ROOT_EVERY)
				_roots_left -= 1
				_drop_seed(_flat(player.global_position), area(root_radius), windup(root_fuse), true)
			if _roots_left <= 0 and state_time >= _root_total * windup(ROOT_EVERY) + windup(root_fuse) * 0.5:
				_cooldown = enemy.data.attack_cooldown
				_set_state(State.RECOVER)
		State.PULSE_WINDUP:
			_marker.global_position = _flat(enemy.global_position) + Vector3(0, 0.05, 0)
			_fill(state_time / windup(pulse_windup))
			if state_time >= windup(pulse_windup):
				_release_pulse()
		State.LAND:
			flight = maxf(0.0, 0.65 - state_time * 4.0)
			if state_time >= 0.3:
				_stun_time = land_stun
				CombatFX.floating_text(enemy.global_position + Vector3(0, data.bar_height + 0.6, 0), "¡Aturdido!", Color(1.0, 0.9, 0.35))
				_set_state(State.STUNNED)
		State.RECOVER:
			if state_time >= data.recover_time:
				_set_state(State.CHASE)
		State.STUNNED:
			if state_time >= _stun_time:
				_set_state(State.CHASE)
	return Vector3.ZERO


func stun(duration: float) -> bool:
	if state in [State.AWAKEN, State.ROAR, State.TAKEOFF, State.GLIDE, State.LAND_WINDUP, State.DIVE, State.LAND]:
		return false
	_hide_telegraphs()
	_stun_time = maxf(duration * 0.5, _stun_time - state_time if state == State.STUNNED else 0.0)
	_set_state(State.STUNNED)
	return true


func is_exposed() -> bool:
	return state == State.RECOVER or state == State.STUNNED


## v1.0: no se salta el vuelo ni la Penumbra. En tierra no baja del 60 % hasta despegar,
## ni del 25 % hasta que la Penumbra lo cubra.
func phase_floor() -> float:
	if phase == 1:
		return FLY_RATIO
	if phase == 2:
		return PENUMBRA_RATIO
	return -1.0


func accepts_knockback() -> bool:
	return false


func is_flying() -> bool:
	return state in [State.TAKEOFF, State.GLIDE, State.LAND_WINDUP, State.DIVE]


func on_death() -> void:
	_hide_telegraphs()
	for seed: Dictionary in _seeds:
		(seed["marker"] as Node).queue_free()
	_seeds.clear()
	_clear_pulses()
	_roots_left = 0
	enemy.collision_mask = _mask
	enemy.health.invulnerable = false
	for summon in summons:
		if is_instance_valid(summon) and not summon.health.is_dead:
			CombatFX.spawn_puff(summon.global_position)
			summon.queue_free()
	set_physics_process(false)


# --- Elegir ataque --------------------------------------------------------------------------

func _choose_attack(_player: Player, to_player: Vector3) -> bool:
	var distance := to_player.length()
	var forward := enemy.model.global_basis.z
	var in_front := forward.dot(to_player.normalized()) > 0.35
	if distance <= MELEE_RANGE:
		_attacks += 1
		if not in_front or _attacks % 3 == 0:
			_begin_tail()
		else:
			_begin_bite(to_player)
		return true
	# Lejos un rato (o, desde la fase 2, una de cada tres veces fuera del cuerpo a cuerpo):
	# raíces bajo los pies.
	_attacks += 1
	if _far_time >= ROOTS_PATIENCE or (phase >= 2 and distance > ROOTS_RANGE and _attacks % 3 == 0):
		_begin_roots()
		return true
	if distance <= BREATH_RANGE:
		_begin_breath_windup(to_player)
		return true
	return false


## El héroe está a un lado o detrás, a tiro de cola.
func _beside(player: Player) -> bool:
	var to := _flat(player.global_position - enemy.global_position)
	if to.length() > area(tail_radius):
		return false
	return enemy.model.global_basis.z.dot(to.normalized()) <= 0.35


func _begin_bite(to_player: Vector3) -> void:
	aim = to_player.normalized() if to_player.length() > 0.1 else aim
	_show_marker(_flat(enemy.global_position) + aim * bite_reach, area(bite_radius))
	_set_state(State.BITE_WINDUP)


func _bite() -> void:
	var center := _flat(enemy.global_position) + aim * bite_reach
	_marker.visible = false
	_cooldown = enemy.data.attack_cooldown
	CombatFX.slash(enemy.global_position + Vector3(0, 1.6, 0) + aim * 1.4, aim, area(bite_radius) + 0.5, 110.0, Color(0.8, 1.0, 0.6))
	CombatFX.shake(0.25)
	Sfx.play(Sfx.SWING)
	_hit_player(center, area(bite_radius), enemy.data.attack_damage, enemy.data.attack_knockback)
	_set_state(State.BITE)


func _begin_tail() -> void:
	_show_marker(_flat(enemy.global_position), area(tail_radius))
	_set_state(State.TAIL_WINDUP)


func _tail() -> void:
	_marker.visible = false
	_cooldown = enemy.data.attack_cooldown
	var at := _flat(enemy.global_position)
	CombatFX.shockwave(at, Color(0.75, 1.0, 0.55, 0.8), area(tail_radius), 0.3)
	CombatFX.burst(at + Vector3(0, 0.4, 0), Color(0.7, 0.9, 0.45), 18, 5.0, 0.12, 0.5, -6.0, 80.0)
	CombatFX.shake(0.35)
	Sfx.play(Sfx.WING_FLAP)
	_hit_player(at, area(tail_radius), roundi(enemy.data.attack_damage * 0.85), 12.0)
	_set_state(State.TAIL)


# --- Raíces que persiguen -------------------------------------------------------------------

func _begin_roots() -> void:
	_hide_telegraphs()
	_far_time = 0.0
	CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.6, 0), "¡Raíces!", Color(0.85, 1.0, 0.55))
	_set_state(State.ROOTS_WINDUP)


func _stomp_roots() -> void:
	var at := _flat(enemy.global_position)
	CombatFX.boss_impact(at + enemy.model.global_basis.z * 1.4, 2.0, Color(0.6, 0.62, 0.5))
	CombatFX.burst(at + Vector3(0, 0.3, 0), Color(0.55, 0.45, 0.3), 16, 4.0, 0.16, 0.6, -6.0, 80.0)
	CombatFX.shake(0.3)
	Sfx.play(Sfx.BLOCK)
	_roots_left = ROOT_COUNT + (PENUMBRA_EXTRA_ROOTS if phase == 3 else 0)
	_root_total = _roots_left
	_root_timer = 0.0
	_set_state(State.ROOTS)


# --- Aliento --------------------------------------------------------------------------------

func _begin_breath_windup(to_player: Vector3) -> void:
	aim = to_player.normalized()
	_cone.visible = true
	_update_cone(0.0)
	_set_state(State.BREATH_WINDUP)


func _begin_breath() -> void:
	_breath_tick = 0.0
	_breath_from = atan2(aim.x, aim.z)
	Sfx.play(Sfx.DRAGON_BREATH)
	_set_state(State.BREATH)


func _breath_tick_fn(delta: float) -> void:
	var k := clampf(state_time / breath_time, 0.0, 1.0)
	# En la fase 3 barre de un lado a otro.
	if phase == 3:
		var yaw := _breath_from + sin(k * TAU) * breath_sweep
		aim = Vector3(sin(yaw), 0, cos(yaw))
		enemy.face(aim, delta, 20.0)
	_update_cone(1.0)
	var mouth := enemy.global_position + Vector3(0, 2.6, 0) + aim * 2.2
	if int(state_time * 20.0) % 2 == 0:
		var spot := _flat(enemy.global_position) + aim * randf_range(2.0, breath_length) + Vector3(0, 0.6, 0)
		CombatFX.burst(spot, Color(0.75, 1.1, 0.45), 4, 2.0, 0.18, 0.6, 0.5, 60.0)
		CombatFX.burst(mouth, Color(0.85, 1.2, 0.55), 2, 6.0, 0.14, 0.35, 0.0, 15.0)
	_breath_tick -= delta
	if _breath_tick <= 0.0:
		_breath_tick = BREATH_TICK
		var player := find_player()
		if player and _in_cone(player.global_position):
			# Tic (v1.0): antes cada uno daba invulnerabilidad y sólo entraban 3 de los 8.
			# Con los 8, 0,15 por tic (1,2 × ataque si se aguanta entero, antes 0,66).
			player.receive_hit(maxi(1, roundi(enemy.data.attack_damage * 0.15)), enemy.global_position, 2.0, true)
	if state_time >= breath_time:
		_cone.visible = false
		_cooldown = enemy.data.attack_cooldown
		# Nubes de esporas donde dio el aliento.
		for d: float in [breath_length * 0.45, breath_length * 0.85]:
			PoisonCloud.spawn(enemy, _flat(enemy.global_position) + aim * d, 1.8, 5.0, maxi(1, roundi(enemy.data.attack_damage * 0.12)))
		_set_state(State.RECOVER)


func _in_cone(point: Vector3) -> bool:
	var to := _flat(point - enemy.global_position)
	var distance := to.length()
	if distance > breath_length + 0.4 or distance < 0.3:
		return distance < 0.3
	return absf(aim.signed_angle_to(to.normalized(), Vector3.UP)) <= area(breath_half) + 0.08


# --- Vuelo ----------------------------------------------------------------------------------

func _begin_takeoff() -> void:
	_hide_telegraphs()
	enemy.health.invulnerable = true
	enemy.collision_mask = WORLD_MASK
	Sfx.play(Sfx.WING_FLAP)
	CombatFX.burst(_flat(enemy.global_position) + Vector3(0, 0.3, 0), Color(0.7, 0.85, 0.5), 26, 6.0, 0.16, 0.7, -3.0, 85.0)
	CombatFX.shake(0.3)
	_set_state(State.TAKEOFF)


func _glide(delta: float, player: Player) -> Vector3:
	flight = 1.0
	_glide_angle += delta * glide_speed / 8.0
	var goal := _center + Vector3(cos(_glide_angle), 0, sin(_glide_angle)) * 8.0
	var to_goal := _flat(goal - enemy.global_position)
	enemy.face(to_goal, delta, 4.0)
	if int(state_time / 0.55) != int((state_time - delta) / 0.55):
		Sfx.play(Sfx.WING_FLAP)
	_seed_timer -= delta
	if _seed_timer <= 0.0 and player:
		_seeds_dropped += 1
		var at := _flat(player.global_position)
		# Cada cuarta, un corro de tres alrededor del héroe (hay que salir por un hueco).
		if _seeds_dropped % 4 == 0:
			_seed_timer = seed_every * 1.6
			var turn := randf() * TAU
			for k in 3:
				var angle := turn + TAU * k / 3.0
				_drop_seed(at + Vector3(cos(angle), 0, sin(angle)) * area(seed_radius) * 1.15, area(seed_radius), seed_fuse * 1.15)
		else:
			_seed_timer = seed_every * (0.75 if phase == 3 else 1.0)
			var jitter := Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
			_drop_seed(at + jitter, area(seed_radius), seed_fuse)
	if state_time >= glide_time:
		if player:
			var toward := _flat(player.global_position - enemy.global_position)
			aim = toward.normalized() if toward.length() > 0.5 else aim
		_lane.visible = true
		_update_lane(0.0)
		CombatFX.floating_text(enemy.global_position + Vector3(0, FLY_HEIGHT + 1.0, 0), "¡En picado!", Color(1.0, 0.85, 0.4))
		_set_state(State.LAND_WINDUP)
		return Vector3.ZERO
	return to_goal.normalized() * glide_speed if to_goal.length() > 0.5 else Vector3.ZERO


## Un círculo que se llena y estalla: semilla caída del cielo o, con `root`, raíz que
## brota del suelo (pinchos de madera, RootSpikes).
func _drop_seed(at: Vector3, radius: float, fuse: float, root: bool = false) -> void:
	var marker := _new_marker()
	marker.global_position = at + Vector3(0, 0.05, 0)
	marker.scale = Vector3(radius, 1, radius)
	marker.set_instance_shader_parameter(&"tint", Color(0.85, 0.6, 0.3, 0.9) if root else Color(1.0, 0.55, 0.25, 0.9))
	marker.visible = true
	_seeds.append({"marker": marker, "at": at, "time": 0.0, "fuse": fuse, "radius": radius, "root": root})
	if root:
		# v1.0: antes de brotar, las puntas asoman y tiemblan y salta tierra.
		RootSpikes.warn(self, at, radius, SylvarynModel.BARK, fuse)
	else:
		CombatFX.burst(enemy.global_position + Vector3(0, FLY_HEIGHT, 0), Color(0.9, 0.75, 0.4), 4, 2.0, 0.14, 0.5, -8.0, 40.0)


func _tick_seeds(delta: float) -> void:
	for i in range(_seeds.size() - 1, -1, -1):
		var seed: Dictionary = _seeds[i]
		seed["time"] = float(seed["time"]) + delta
		var marker := seed["marker"] as MeshInstance3D
		var fuse: float = seed["fuse"]
		var radius: float = seed["radius"]
		marker.set_instance_shader_parameter(&"fill", clampf(float(seed["time"]) / fuse, 0.02, 1.0))
		if float(seed["time"]) >= fuse:
			var at: Vector3 = seed["at"]
			marker.queue_free()
			_seeds.remove_at(i)
			if seed["root"]:
				RootSpikes.spawn(self, at, radius, SylvarynModel.BARK)
				CombatFX.burst(at + Vector3(0, 0.3, 0), Color(0.6, 0.5, 0.32), 10, 3.5, 0.14, 0.5, -6.0, 70.0)
				_hit_player(at, radius, roundi(enemy.data.attack_damage * 0.75), 6.0)
			else:
				CombatFX.boss_impact(at, radius, Color(0.5, 0.4, 0.3))
				CombatFX.burst(at + Vector3(0, 0.4, 0), Color(1.4, 1.0, 0.45), 14, 4.5, 0.12, 0.5, -6.0, 80.0)
				_hit_player(at, radius, roundi(enemy.data.attack_damage * 0.9), 8.0)


## El picado: baja por la franja; golpea una vez al pasar por encima del héroe.
func _begin_dive() -> void:
	_lane.visible = false
	_dive_from = _flat(enemy.global_position)
	_dive_length = _lane_length()
	_dive_hit = false
	Sfx.play(Sfx.WING_FLAP)
	_set_state(State.DIVE)


func _dive_tick(player: Player) -> Vector3:
	var travelled := _flat(enemy.global_position).distance_to(_dive_from)
	var k := clampf(travelled / maxf(_dive_length, 0.1), 0.0, 1.0)
	flight = 0.85 * (1.0 - k)
	if player and not _dive_hit and k > 0.2 and TargetFinder.flat_distance(enemy.global_position, player.global_position) <= dive_width * 0.5 + 0.3:
		_dive_hit = true
		var side := aim.cross(Vector3.UP)
		var away := _flat(player.global_position - enemy.global_position)
		var push_from := player.global_position - side * (1.0 if side.dot(away) >= 0.0 else -1.0)
		player.receive_hit(roundi(enemy.data.attack_damage * 1.1), push_from, 12.0)
		CombatFX.shake(0.35)
	if int(state_time * 12.0) % 2 == 0:
		CombatFX.burst(enemy.global_position + Vector3(0, 0.4 + flight * FLY_HEIGHT, 0), Color(0.7, 0.9, 0.5), 2, 1.5, 0.16, 0.4, -4.0, 60.0)
	if travelled >= _dive_length or state_time > _dive_length / dive_speed + 0.5:
		_land_at = _flat(enemy.global_position)
		_land()
		return Vector3.ZERO
	return aim * dive_speed


## Largo del picado: hasta el borde del claro (un círculo de LAIR_RADIUS − 3).
func _lane_length() -> float:
	var from := _flat(enemy.global_position) - _center
	var limit := RegionOne.LAIR_RADIUS - 3.0
	var b := from.dot(aim)
	var c := from.length_squared() - limit * limit
	var reach := -b + sqrt(maxf(0.0, b * b - c))
	return clampf(reach, 4.0, 2.0 * limit)


func _land() -> void:
	_marker.visible = false
	_lane.visible = false
	_land_marker.visible = false
	enemy.health.invulnerable = false
	enemy.collision_mask = _mask
	enemy.global_position = Vector3(_land_at.x, enemy.global_position.y, _land_at.z)
	CombatFX.boss_impact(_land_at, area(land_radius), Color(0.6, 0.62, 0.5))
	CombatFX.burst(_land_at + Vector3(0, 0.3, 0), Color(0.7, 0.85, 0.5), 30, 6.0, 0.16, 0.8, -6.0, 85.0)
	CombatFX.shake(0.55)
	Sfx.play(Sfx.BLOCK)
	_hit_player(_land_at, area(land_radius), roundi(enemy.data.attack_damage * 1.1), 13.0)
	_flight_timer = FLIGHT_EVERY
	_cooldown = 0.6
	_set_state(State.LAND)


# --- Penumbra -------------------------------------------------------------------------------

func _summon() -> void:
	var main := get_tree().current_scene
	var spawner: EnemySpawner = main.get("spawner") if main else null
	if spawner == null:
		return
	var scene: PackedScene = spawner.camp_scenes.get(&"wraith")
	if scene == null:
		return
	for k in 2:
		var angle := TAU * k / 2.0 + randf() * 0.6
		var at := _flat(enemy.global_position) + Vector3(cos(angle), 0, sin(angle)) * 3.5
		at = _center + (at - _center).limit_length(RegionOne.LAIR_RADIUS - 2.5)
		var summon := spawner.spawn_special(scene, 0.0, at, false, "", true)
		if summon:
			summons.append(summon)
			CombatFX.penumbra_pool(at, 1.4)


func _on_damaged(amount: int, _from: Vector3) -> void:
	var ratio := enemy.health.get_ratio()
	if _plate_on:
		plate_left -= amount
		if plate_left <= 0:
			_break_plate()
	if enemy.health.is_dead:
		return
	if phase == 1 and ratio <= FLY_RATIO:
		_enter_phase(2)
	elif phase == 2 and ratio <= PENUMBRA_RATIO and not is_flying():
		_enter_phase(3)


func _enter_phase(next: int) -> void:
	phase = next
	_hide_telegraphs()
	if next == 3:
		_plate_on = true
		plate_left = roundi(enemy.data.max_health * plate_health)
		enemy.armor = plate_armor
		_flight_timer = FLIGHT_EVERY * 0.6
		_pulse_timer = PULSE_FIRST
		var model := enemy.model as SylvarynModel
		if model:
			model.set_penumbra(true)
		CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.8, 0), "¡La Marea gris lo cubre!", Color(0.75, 0.55, 1.0))
	else:
		CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.8, 0), "¡Alza el vuelo!", Color(0.8, 1.0, 0.6))
	Sfx.play(Sfx.DRAGON_ROAR)
	CombatFX.shake(0.4)
	phase_changed.emit(phase)
	_set_state(State.ROAR)


func _break_plate() -> void:
	_plate_on = false
	enemy.armor = 0.0
	var model := enemy.model as SylvarynModel
	if model:
		model.break_plate()
	Sfx.play(Sfx.BLOCK)
	CombatFX.shake(0.45)
	CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.6, 0), "¡Coraza rota!", Color(1.0, 0.9, 0.4))
	if not is_flying() and state != State.ROAR:
		_hide_telegraphs()
		_stun_time = plate_stun
		_set_state(State.STUNNED)


# --- Pulso de Penumbra -----------------------------------------------------------------------

func _begin_pulse() -> void:
	_hide_telegraphs()
	_show_marker(_flat(enemy.global_position), 2.6)
	# v1.0: el borde hasta donde llegan los anillos, para que se vea cuánto hay que alejarse.
	_reach_marker.global_position = _flat(enemy.global_position) + Vector3(0, 0.04, 0)
	_reach_marker.scale = Vector3(PULSE_RADIUS, 1, PULSE_RADIUS)
	_reach_marker.set_instance_shader_parameter(&"band", 0.05)
	_reach_marker.visible = true
	_marker.set_instance_shader_parameter(&"tint", PULSE_COLOR)
	CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.6, 0), "¡Pulso de Penumbra!", PULSE_COLOR)
	CombatFX.penumbra_pool(_flat(enemy.global_position), 2.0)
	_set_state(State.PULSE_WINDUP)


func _release_pulse() -> void:
	_marker.visible = false
	_reach_marker.visible = false
	_pulse_timer = PULSE_EVERY
	_pulse_center = _flat(enemy.global_position)
	_clear_pulses()
	for k in PULSE_RINGS:
		_pulses.append({"time": -k * PULSE_GAP, "hit": false, "ring": null})
	Sfx.play(Sfx.DRAGON_ROAR)
	CombatFX.shake(0.3)
	_cooldown = enemy.data.attack_cooldown
	_set_state(State.RECOVER)


## Radio de un anillo del pulso con `time` s de vida (sigue la curva de CombatFX.shockwave).
static func pulse_radius(time: float) -> float:
	if time < 0.0:
		return -1.0
	var t := clampf(time / PULSE_TIME, 0.0, 1.0)
	return PULSE_RADIUS * (1.0 - pow(1.0 - t, 3.0))


func _tick_pulses(delta: float) -> void:
	if _pulses.is_empty():
		return
	var player := find_player()
	for i in range(_pulses.size() - 1, -1, -1):
		var ring: Dictionary = _pulses[i]
		ring["time"] = float(ring["time"]) + delta
		var time: float = ring["time"]
		if time < 0.0:
			continue
		if ring["ring"] == null:
			ring["ring"] = _new_pulse_ring()
			CombatFX.burst(_pulse_center + Vector3(0, 1.0, 0), Color(1.1, 0.7, 1.6), 14, 4.0, 0.14, 0.6, 0.0, 180.0)
		_draw_pulse_ring(ring["ring"] as MeshInstance3D, time)
		if player and not ring["hit"]:
			var distance := TargetFinder.flat_distance(_pulse_center, player.global_position)
			if absf(distance - pulse_radius(time)) <= PULSE_WIDTH:
				ring["hit"] = true
				player.receive_hit(maxi(1, roundi(enemy.data.attack_damage * 0.6)), _pulse_center, 7.0)
		if time >= PULSE_TIME:
			(ring["ring"] as Node).queue_free()
			_pulses.remove_at(i)


## v1.0: el anillo del pulso sigue opaco mientras puede golpear y mide lo mismo que su
## franja de daño (2 × PULSE_WIDTH). Antes era una onda normal que se borraba al crecer:
## lejos del Draco se veía muy poco y aún dolía.
func _new_pulse_ring() -> MeshInstance3D:
	var ring := CombatFX.create_ground_marker(0.2, PULSE_COLOR)
	ring.top_level = true
	add_child(ring)
	ring.global_position = _pulse_center + Vector3(0, 0.06, 0)
	return ring


func _draw_pulse_ring(ring: MeshInstance3D, time: float) -> void:
	var radius := maxf(pulse_radius(time) + PULSE_WIDTH * 0.6, 0.3)
	ring.scale = Vector3(radius, 1, radius)
	ring.set_instance_shader_parameter(&"band", clampf(PULSE_WIDTH * 3.2 / radius, 0.02, 1.0))
	var fade := 1.0 - clampf((time / PULSE_TIME - 0.88) / 0.12, 0.0, 1.0)
	ring.set_instance_shader_parameter(&"tint", Color(PULSE_COLOR.r, PULSE_COLOR.g, PULSE_COLOR.b, PULSE_COLOR.a * fade))


func _clear_pulses() -> void:
	for ring: Dictionary in _pulses:
		if ring["ring"] != null:
			(ring["ring"] as Node).queue_free()
	_pulses.clear()


# --- Avisos ---------------------------------------------------------------------------------

func _new_marker() -> MeshInstance3D:
	var marker := CombatFX.create_ground_marker(1.0, Color(1.0, 0.3, 0.22, 0.9), CombatFX.Marker.DANGER)
	marker.top_level = true
	marker.visible = false
	add_child(marker)
	return marker


func _show_marker(at: Vector3, radius: float) -> void:
	_marker.global_position = at + Vector3(0, 0.05, 0)
	_marker.scale = Vector3(radius, 1, radius)
	_marker.set_instance_shader_parameter(&"tint", Color(1.0, 0.3, 0.22, 0.9))
	_marker.set_instance_shader_parameter(&"fill", 0.02)
	_marker.visible = true


func _fill(amount: float) -> void:
	_marker.set_instance_shader_parameter(&"fill", clampf(amount, 0.02, 1.0))


func _build_cone() -> void:
	if _cone_mesh == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps := 10
		for i in steps:
			var a0 := lerpf(-area(breath_half), area(breath_half), float(i) / steps)
			var a1 := lerpf(-area(breath_half), area(breath_half), float(i + 1) / steps)
			for v: Vector3 in [Vector3.ZERO, Vector3(sin(a1), 0, cos(a1)), Vector3(sin(a0), 0, cos(a0))]:
				tool.set_uv(Vector2(v.x, v.z) * 0.5 + Vector2(0.5, 0.5))
				tool.add_vertex(v)
		_cone_mesh = tool.commit()
	_cone_material = ShaderMaterial.new()
	_cone_material.shader = BREATH_SHADER
	_cone_material.set_shader_parameter(&"half_angle", area(breath_half))
	_cone = MeshInstance3D.new()
	_cone.mesh = _cone_mesh
	_cone.material_override = _cone_material
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone.top_level = true
	_cone.visible = false
	add_child(_cone)


## El cono del aliento (abanico de radio 1 y medio ángulo `breath_half`, escalado al largo).
func _update_cone(progress: float) -> void:
	var yaw := atan2(aim.x, aim.z)
	_cone.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * breath_length), _flat(enemy.global_position) + Vector3(0, 0.06, 0))
	var firing := state == State.BREATH
	_cone_material.set_shader_parameter(&"progress", clampf(progress, 0.0, 1.0))
	_cone_material.set_shader_parameter(&"firing", 1.0 if firing else 0.0)


func _build_lane() -> void:
	_lane_material = ShaderMaterial.new()
	_lane_material.shader = DIVE_LANE_SHADER
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	_lane = MeshInstance3D.new()
	_lane.mesh = plane
	_lane.material_override = _lane_material
	_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane.top_level = true
	_lane.visible = false
	add_child(_lane)
	_land_marker = _new_marker()
	_reach_marker = _new_marker()
	_reach_marker.set_instance_shader_parameter(&"tint", Color(PULSE_COLOR.r, PULSE_COLOR.g, PULSE_COLOR.b, 0.75))


## La franja del picado, desde debajo del Draco hasta el borde del claro.
func _update_lane(progress: float) -> void:
	var length := _lane_length()
	var width := dive_width * lerpf(1.3, 1.0, progress)
	_lane.global_transform = Transform3D(Basis.looking_at(-aim, Vector3.UP) * Basis.from_scale(Vector3(width, 1.0, length)), _flat(enemy.global_position) + aim * length * 0.5 + Vector3(0, 0.05, 0))
	var locked := progress >= dive_lock
	_lane_material.set_shader_parameter(&"lane_length", length)
	_lane_material.set_shader_parameter(&"lane_width", width)
	_lane_material.set_shader_parameter(&"progress", progress)
	_lane_material.set_shader_parameter(&"locked", 1.0 if locked else 0.0)
	_lane.visible = true
	# Donde acaba la franja cae el Draco: su círculo se llena con la carga.
	_land_marker.global_position = _flat(enemy.global_position) + aim * length + Vector3(0, 0.07, 0)
	_land_marker.scale = Vector3(area(land_radius), 1, area(land_radius))
	_land_marker.set_instance_shader_parameter(&"fill", clampf(progress, 0.02, 1.0))
	_land_marker.visible = true


func _hide_telegraphs() -> void:
	_marker.visible = false
	_cone.visible = false
	if _lane:
		_lane.visible = false
		_land_marker.visible = false
		_reach_marker.visible = false


func _hit_player(center: Vector3, radius: float, damage: int, knockback: float) -> void:
	var player := find_player()
	if player and TargetFinder.flat_distance(center, player.global_position) <= radius + 0.3:
		player.receive_hit(damage, center, knockback)


func _set_state(new_state: State) -> void:
	if new_state in [State.CHASE, State.STUNNED, State.RECOVER]:
		_hide_telegraphs()
	state = new_state
	state_time = 0.0
	state_changed.emit(state)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
