class_name RootAI
extends EnemyBrain
## IA de la Raíz Apagada, el jefe del prólogo. Enseña a esquivar: cada ataque
## se marca antes en el suelo y deja un momento para castigarla.
##
##   AWAKEN ─▶ CHASE ─┬─(cerca)──▶ SLAM_WINDUP ─▶ SLAM ─────────┐
##                    ├─(lejos)──▶ ROOTS_WINDUP ─▶ ROOTS ───────┤
##                    └─(cada 3)─▶ BURROW ─▶ TRAVEL ─▶ EMERGE ──┴─▶ RECOVER ─▶ CHASE
##
## - Golpe: alza los brazos y los estampa delante (círculo frente a ella).
## - Raíces: hunde los brazos y brotan púas bajo el jugador y a su alrededor.
## - Enterrarse: se hunde, avanza bajo tierra hacia el jugador y sale de golpe.
## Con media vida entra en furia: avisa un poco menos y brotan más raíces.

enum State { AWAKEN, CHASE, SLAM_WINDUP, SLAM, ROOTS_WINDUP, ROOTS, BURROW, TRAVEL, EMERGE, RECOVER, STUNNED }

signal state_changed(state: State)
## Ha entrado en furia (media vida).
signal enraged

@export var awaken_time: float = 1.6
@export_group("Raíces")
@export var roots_windup: float = 1.15
@export var roots_radius: float = 1.15
@export var roots_damage: int = 38
## Brotes alrededor del jugador (más uno justo debajo); en furia, más.
@export var roots_ring: int = 2
@export var roots_ring_enraged: int = 4
@export_group("Bajo tierra")
@export var burrow_time: float = 0.55
@export var travel_time: float = 1.3
## La marca deja de seguir al jugador este tiempo antes de salir.
@export var emerge_lock: float = 0.55
@export var emerge_radius: float = 2.3
@export var emerge_damage: int = 45
## Cada cuántos ataques se entierra.
@export var burrow_every: int = 3

const SLAM_REACH := 1.7
const ENRAGE_RATIO := 0.5
const ENRAGED_SPEED := 0.8
const POOL := 6
const SPIKE_COLOR := Color(0.32, 0.28, 0.27)

var state: State = State.AWAKEN
var state_time: float = 0.0
var is_enraged := false
## Ataques hechos (decide cuándo enterrarse).
var attacks := 0

var _cooldown: float = 0.6
var _stun_time: float = 0.0
var _slam_center: Vector3
var _travel_from: Vector3
var _travel_to: Vector3
var _markers: Array[MeshInstance3D] = []
var _spikes: Array[Node3D] = []
var _root_points: Array[Vector3] = []
## Capas de colisión guardadas mientras va bajo tierra.
var _collision: Array = []


func setup(owner_enemy: Enemy) -> void:
	super.setup(owner_enemy)
	for i in POOL:
		var marker := CombatFX.create_ground_marker(roots_radius, Color(0.75, 0.35, 1.0, 0.9), CombatFX.Marker.DANGER)
		marker.name = "Marker%d" % i
		marker.visible = false
		add_child(marker)
		_markers.append(marker)
		var spikes := _make_spikes()
		spikes.name = "Spikes%d" % i
		spikes.visible = false
		add_child(spikes)
		_spikes.append(spikes)
	enemy.health.damaged.connect(_on_damaged)
	_set_state(State.AWAKEN)


func physics_tick(delta: float) -> Vector3:
	state_time += delta
	_cooldown -= delta
	var data := enemy.data
	var player := find_player()
	var speed := ENRAGED_SPEED if is_enraged else 1.0
	match state:
		State.AWAKEN:
			if state_time >= awaken_time:
				_set_state(State.CHASE)
		State.CHASE:
			if player == null:
				return Vector3.ZERO
			var to_player := _flat(player.global_position - enemy.global_position)
			enemy.face(to_player, delta, 4.0)
			if _cooldown <= 0.0:
				_choose_attack(player, to_player.length())
				return Vector3.ZERO
			if to_player.length() > SLAM_REACH + 0.6:
				return steer(to_player.normalized() * data.move_speed, player.global_position, delta)
		State.SLAM_WINDUP:
			_fill(0, state_time / (data.attack_windup * speed))
			if state_time >= data.attack_windup * speed:
				_slam()
		State.SLAM:
			if state_time >= data.attack_duration:
				_set_state(State.RECOVER)
		State.ROOTS_WINDUP:
			for i in _root_points.size():
				_fill(i, state_time / (roots_windup * speed))
			if state_time >= roots_windup * speed:
				_erupt()
		State.ROOTS:
			if state_time >= 0.7:
				_set_state(State.RECOVER)
		State.BURROW:
			if state_time >= burrow_time:
				_begin_travel(player)
		State.TRAVEL:
			var total := travel_time * speed
			# La marca persigue al jugador y se queda quieta al final: ahí saldrá.
			if player and state_time < total - emerge_lock:
				_travel_to = _flat(player.global_position)
				_markers[0].global_position = _travel_to + Vector3(0, 0.05, 0)
			_fill(0, state_time / total)
			# Bajo tierra atraviesa todo: se coloca a mano, sin chocar.
			var t := clampf(state_time / total, 0.0, 1.0)
			enemy.global_position = _travel_from.lerp(_travel_to, t * t * (3.0 - 2.0 * t))
			if state_time >= total:
				enemy.global_position = _travel_to
				_emerge()
		State.EMERGE:
			if state_time >= 0.45:
				_set_state(State.RECOVER)
		State.RECOVER:
			if state_time >= data.recover_time:
				_set_state(State.CHASE)
		State.STUNNED:
			if state_time >= _stun_time:
				_set_state(State.CHASE)
	return Vector3.ZERO


func stun(duration: float) -> bool:
	# Sólo se le puede aturdir cuando está expuesta.
	if state != State.CHASE and state != State.RECOVER and state != State.STUNNED:
		return false
	_stun_time = maxf(duration * 0.6, _stun_time - state_time if state == State.STUNNED else 0.0)
	_set_state(State.STUNNED)
	return true


func is_exposed() -> bool:
	return state == State.RECOVER or state == State.STUNNED


func on_death() -> void:
	_hide_markers()
	for spikes in _spikes:
		spikes.visible = false
	set_physics_process(false)


func accepts_knockback() -> bool:
	return false


## Bajo tierra no se la puede golpear (HealthComponent.invulnerable).
func is_underground() -> bool:
	return state == State.BURROW or state == State.TRAVEL


func _choose_attack(player: Player, distance: float) -> void:
	attacks += 1
	if attacks % burrow_every == 0 and distance > 2.5:
		_begin_burrow()
	elif distance <= SLAM_REACH + 1.6:
		_begin_slam(player)
	else:
		_begin_roots(player)


func _begin_slam(player: Player) -> void:
	var forward := _flat(player.global_position - enemy.global_position).normalized()
	if forward == Vector3.ZERO:
		forward = Vector3.BACK
	_slam_center = _flat(enemy.global_position) + forward * SLAM_REACH
	_show_marker(0, _slam_center, enemy.data.impact_radius, Color(1.0, 0.3, 0.22, 0.9))
	_set_state(State.SLAM_WINDUP)


func _slam() -> void:
	var data := enemy.data
	_hide_markers()
	_cooldown = data.attack_cooldown
	CombatFX.shockwave(_slam_center, Color(1.0, 0.92, 0.8, 0.9), data.impact_radius * 1.15, 0.3)
	CombatFX.burst(_slam_center + Vector3(0, 0.15, 0), Color(0.6, 0.55, 0.5), 14, 4.5, 0.18, 0.5, -10.0, 80.0)
	CombatFX.shake(0.32)
	Sfx.play(Sfx.BLOCK)
	_hit_player(_slam_center, data.impact_radius, data.attack_damage, data.attack_knockback)
	_set_state(State.SLAM)


func _begin_roots(player: Player) -> void:
	_root_points.clear()
	var center := _flat(player.global_position)
	_root_points.append(center)
	var ring := roots_ring_enraged if is_enraged else roots_ring
	var start := randf() * TAU
	for i in ring:
		var angle := start + TAU * i / ring
		_root_points.append(center + Vector3(cos(angle), 0, sin(angle)) * roots_radius * 2.1)
	for i in _root_points.size():
		_show_marker(i, _root_points[i], roots_radius, Color(0.75, 0.35, 1.0, 0.9))
	_set_state(State.ROOTS_WINDUP)


func _erupt() -> void:
	_hide_markers()
	_cooldown = enemy.data.attack_cooldown
	CombatFX.shake(0.22)
	for i in _root_points.size():
		var point := _root_points[i]
		_raise_spikes(_spikes[i], point)
		CombatFX.burst(point + Vector3(0, 0.2, 0), Color(0.55, 0.5, 0.46), 8, 3.5, 0.14, 0.4, -10.0, 60.0)
		_hit_player(point, roots_radius, roots_damage, 6.0)
	_set_state(State.ROOTS)


func _begin_burrow() -> void:
	enemy.health.invulnerable = true
	_set_state(State.BURROW)
	CombatFX.burst(enemy.global_position + Vector3(0, 0.2, 0), Color(0.6, 0.52, 0.44), 16, 3.0, 0.2, 0.6, -6.0, 85.0)


func _begin_travel(player: Player) -> void:
	_travel_from = _flat(enemy.global_position)
	_travel_to = _flat(player.global_position) if player else _travel_from
	# Bajo tierra no se apunta a ella ni se ve su barra.
	enemy.remove_from_group(&"enemies")
	_collision = [enemy.collision_layer, enemy.collision_mask]
	enemy.collision_layer = 0
	enemy.collision_mask = 0
	_show_marker(0, _travel_to, emerge_radius, Color(1.0, 0.3, 0.22, 0.9))
	_set_state(State.TRAVEL)


func _emerge() -> void:
	_hide_markers()
	if not _collision.is_empty():
		enemy.collision_layer = _collision[0]
		enemy.collision_mask = _collision[1]
	enemy.health.invulnerable = false
	enemy.add_to_group(&"enemies")
	_cooldown = enemy.data.attack_cooldown
	var at := _flat(enemy.global_position)
	CombatFX.boss_impact(at, emerge_radius, Color(0.5, 0.42, 0.34))
	CombatFX.shake(0.4)
	_hit_player(at, emerge_radius, emerge_damage, 10.0)
	_set_state(State.EMERGE)


func _hit_player(center: Vector3, radius: float, damage: int, knockback: float) -> void:
	var player := find_player()
	if player and TargetFinder.flat_distance(center, player.global_position) <= radius + 0.3:
		player.receive_hit(damage, center, knockback)


func _on_damaged(_amount: int, _from: Vector3) -> void:
	if not is_enraged and enemy.health.get_ratio() <= ENRAGE_RATIO:
		is_enraged = true
		enraged.emit()


func _set_state(new_state: State) -> void:
	if new_state == State.CHASE or new_state == State.STUNNED or new_state == State.RECOVER:
		_hide_markers()
	state = new_state
	state_time = 0.0
	state_changed.emit(state)


# --- Marcas y púas ------------------------------------------------------------

func _show_marker(index: int, at: Vector3, radius: float, color: Color) -> void:
	var marker := _markers[index]
	marker.global_position = at + Vector3(0, 0.05, 0)
	marker.scale = Vector3(radius, 1, radius)
	marker.set_instance_shader_parameter(&"tint", color)
	marker.set_instance_shader_parameter(&"fill", 0.02)
	marker.visible = true


func _fill(index: int, amount: float) -> void:
	_markers[index].set_instance_shader_parameter(&"fill", clampf(amount, 0.02, 1.0))


func _hide_markers() -> void:
	for marker in _markers:
		marker.visible = false


## Grupo de púas de raíz (una malla con varias puntas).
func _make_spikes() -> Node3D:
	var root := Node3D.new()
	var parts: Array = []
	for i in 5:
		var angle := TAU * i / 5.0 + 0.4
		var offset := Vector3(cos(angle), 0, sin(angle)) * (0.0 if i == 0 else roots_radius * 0.55)
		var height := 1.5 if i == 0 else 0.9 + 0.2 * (i % 2)
		var tilt := Basis(Vector3(sin(angle), 0, -cos(angle)), 0.0 if i == 0 else 0.3)
		parts.append([PropFactory.cone(6), Transform3D(tilt * Basis.from_scale(Vector3(0.24, height, 0.24)), offset + tilt * Vector3(0, height * 0.5, 0))])
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.merge(parts)
	mesh.material_override = ToonMaterials.toon(SPIKE_COLOR, 0.3, true)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	return root


func _raise_spikes(spikes: Node3D, at: Vector3) -> void:
	spikes.global_position = at
	spikes.rotation.y = randf() * TAU
	spikes.scale = Vector3(1, 0.05, 1)
	spikes.visible = true
	var tween := spikes.create_tween()
	tween.tween_property(spikes, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.5)
	tween.tween_property(spikes, "scale", Vector3(1, 0.05, 1), 0.25).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: spikes.visible = false)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
