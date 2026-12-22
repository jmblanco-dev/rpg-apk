class_name SylvarynAI
extends EnemyBrain
## IA de Sylvaryn, el Draco de Musgo (v0.82.0), jefe semanal del Bosque (WeeklyBoss).
## Tres fases; todo ataque se avisa antes en el suelo.
##
##   Fase 1 (tierra):
##     - Mordisco: de cerca, delante (círculo rojo).
##     - Coletazo: si estás a un lado o detrás, gira y barre a su alrededor (anillo).
##     - Aliento de esporas: a media distancia, un cono; deja nubes venenosas.
##   Fase 2 (60 %): ROAR, despega y planea sobre el claro soltando semillas que estallan
##     (círculos que se llenan); al final marca dónde aterriza, cae y se queda aturdido
##     LAND_STUN s: el mejor momento. Vuelve a volar cada FLIGHT_EVERY s.
##   Fase 3 (25 %): la Penumbra lo cubre: invoca dos apagados, su aliento barre de lado a
##     lado y una coraza gris en el pecho para parte del daño (Enemy.armor). Rómpela
##     (PLATE_HEALTH del daño) y queda aturdido y sin coraza.
## Mientras vuela es invulnerable y atraviesa al héroe.

enum State { AWAKEN, CHASE, BITE_WINDUP, BITE, TAIL_WINDUP, TAIL, BREATH_WINDUP, BREATH, ROAR, TAKEOFF, GLIDE, LAND_WINDUP, LAND, STUNNED, RECOVER }

signal state_changed(state: State)
signal phase_changed(phase: int)

const FLY_RATIO := 0.6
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
@export var glide_time := 9.0
@export var glide_speed := 6.5
@export var seed_every := 0.9
@export var seed_fuse := 1.1
@export var seed_radius := 2.2
@export var land_windup := 1.3
@export var land_radius := 3.6
@export var land_stun := 3.5
const FLIGHT_EVERY := 38.0
const FLY_HEIGHT := 5.5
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
var _seeds: Array = []
var _breath_tick := 0.0
var _breath_from := 0.0
var _marker: MeshInstance3D
var _cone: MeshInstance3D
var _cone_material: StandardMaterial3D
var _plate_on := false

var _cone_mesh: ArrayMesh


func setup(owner_enemy: Enemy) -> void:
	super.setup(owner_enemy)
	# v1.0: freno más estricto que el de los jefes del templo (es el reto semanal): ~2× el
	# daño normal de un héroe a su nivel, y sin saltarse fases (phase_floor).
	guard = BossGuard.new(0.15)
	# El centro del claro (la Hondonada está en el origen).
	_center = Vector3.ZERO
	_marker = _new_marker()
	_build_cone()
	_mask = enemy.collision_mask
	enemy.health.damaged.connect(_on_damaged)
	_set_state(State.AWAKEN)
	Sfx.play(Sfx.DRAGON_ROAR)


# --- Bucle ----------------------------------------------------------------------------------

func physics_tick(delta: float) -> Vector3:
	state_time += delta
	_cooldown -= delta
	_tick_seeds(delta)
	if phase >= 2 and state == State.CHASE:
		_flight_timer -= delta
	var data := enemy.data
	var player := find_player()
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
			if _cooldown <= 0.0 and _choose_attack(player, to_player):
				return Vector3.ZERO
			if to_player.length() > MELEE_RANGE * 0.7:
				return to_player.normalized() * data.move_speed
		State.BITE_WINDUP:
			_fill(state_time / bite_windup)
			if state_time >= bite_windup:
				_bite()
		State.BITE:
			if state_time >= 0.35:
				_set_state(State.RECOVER)
		State.TAIL_WINDUP:
			_marker.global_position = _flat(enemy.global_position) + Vector3(0, 0.05, 0)
			_fill(state_time / tail_windup)
			if state_time >= tail_windup:
				_tail()
		State.TAIL:
			if state_time >= 0.5:
				_set_state(State.RECOVER)
		State.BREATH_WINDUP:
			if player and state_time < breath_windup * 0.7:
				var toward := _flat(player.global_position - enemy.global_position)
				if toward.length() > 0.5:
					aim = toward.normalized()
			enemy.face(aim, delta, 8.0)
			_update_cone(state_time / breath_windup)
			if state_time >= breath_windup:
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
			_marker.global_position = _land_at + Vector3(0, 0.05, 0)
			_fill(state_time / land_windup)
			var to_land := _flat(_land_at - enemy.global_position)
			enemy.face(to_land, delta, 6.0)
			flight = 1.0 - 0.35 * clampf(state_time / land_windup, 0.0, 1.0)
			if state_time >= land_windup:
				_land()
				return Vector3.ZERO
			return to_land / maxf(0.2, land_windup - state_time) if to_land.length() > 0.2 else Vector3.ZERO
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
	if state in [State.AWAKEN, State.ROAR, State.TAKEOFF, State.GLIDE, State.LAND_WINDUP, State.LAND]:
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
	return state in [State.TAKEOFF, State.GLIDE, State.LAND_WINDUP]


func on_death() -> void:
	_hide_telegraphs()
	for seed: Dictionary in _seeds:
		(seed["marker"] as Node).queue_free()
	_seeds.clear()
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
	if distance <= BREATH_RANGE:
		_begin_breath_windup(to_player)
		return true
	return false


func _begin_bite(to_player: Vector3) -> void:
	aim = to_player.normalized() if to_player.length() > 0.1 else aim
	_show_marker(_flat(enemy.global_position) + aim * bite_reach, bite_radius)
	_set_state(State.BITE_WINDUP)


func _bite() -> void:
	var center := _flat(enemy.global_position) + aim * bite_reach
	_marker.visible = false
	_cooldown = enemy.data.attack_cooldown
	CombatFX.slash(enemy.global_position + Vector3(0, 1.6, 0) + aim * 1.4, aim, bite_radius + 0.5, 110.0, Color(0.8, 1.0, 0.6))
	CombatFX.shake(0.25)
	Sfx.play(Sfx.SWING)
	_hit_player(center, bite_radius, enemy.data.attack_damage, enemy.data.attack_knockback)
	_set_state(State.BITE)


func _begin_tail() -> void:
	_show_marker(_flat(enemy.global_position), tail_radius)
	_set_state(State.TAIL_WINDUP)


func _tail() -> void:
	_marker.visible = false
	_cooldown = enemy.data.attack_cooldown
	var at := _flat(enemy.global_position)
	CombatFX.shockwave(at, Color(0.75, 1.0, 0.55, 0.8), tail_radius, 0.3)
	CombatFX.burst(at + Vector3(0, 0.4, 0), Color(0.7, 0.9, 0.45), 18, 5.0, 0.12, 0.5, -6.0, 80.0)
	CombatFX.shake(0.35)
	Sfx.play(Sfx.WING_FLAP)
	_hit_player(at, tail_radius, roundi(enemy.data.attack_damage * 0.85), 12.0)
	_set_state(State.TAIL)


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
	return absf(aim.signed_angle_to(to.normalized(), Vector3.UP)) <= breath_half + 0.08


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
		_seed_timer = seed_every * (0.75 if phase == 3 else 1.0)
		var jitter := Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
		_drop_seed(_flat(player.global_position) + jitter)
	if state_time >= glide_time:
		_land_at = _flat(player.global_position) if player else _center
		_land_at = _center + (_land_at - _center).limit_length(RegionOne.LAIR_RADIUS - 4.0)
		_show_marker(_land_at, land_radius)
		_set_state(State.LAND_WINDUP)
		return Vector3.ZERO
	return to_goal.normalized() * glide_speed if to_goal.length() > 0.5 else Vector3.ZERO


func _drop_seed(at: Vector3) -> void:
	var marker := _new_marker()
	marker.global_position = at + Vector3(0, 0.05, 0)
	marker.scale = Vector3(seed_radius, 1, seed_radius)
	marker.set_instance_shader_parameter(&"tint", Color(1.0, 0.55, 0.25, 0.9))
	marker.visible = true
	_seeds.append({"marker": marker, "at": at, "time": 0.0})
	CombatFX.burst(enemy.global_position + Vector3(0, FLY_HEIGHT, 0), Color(0.9, 0.75, 0.4), 4, 2.0, 0.14, 0.5, -8.0, 40.0)


func _tick_seeds(delta: float) -> void:
	for i in range(_seeds.size() - 1, -1, -1):
		var seed: Dictionary = _seeds[i]
		seed["time"] = float(seed["time"]) + delta
		var marker := seed["marker"] as MeshInstance3D
		marker.set_instance_shader_parameter(&"fill", clampf(float(seed["time"]) / seed_fuse, 0.02, 1.0))
		if float(seed["time"]) >= seed_fuse:
			var at: Vector3 = seed["at"]
			marker.queue_free()
			_seeds.remove_at(i)
			CombatFX.ground_slam(at, seed_radius)
			CombatFX.burst(at + Vector3(0, 0.4, 0), Color(1.4, 1.0, 0.45), 14, 4.5, 0.12, 0.5, -6.0, 80.0)
			_hit_player(at, seed_radius, roundi(enemy.data.attack_damage * 0.9), 8.0)


func _land() -> void:
	_marker.visible = false
	enemy.health.invulnerable = false
	enemy.collision_mask = _mask
	enemy.global_position = Vector3(_land_at.x, enemy.global_position.y, _land_at.z)
	CombatFX.ground_slam(_land_at, land_radius)
	CombatFX.burst(_land_at + Vector3(0, 0.3, 0), Color(0.7, 0.85, 0.5), 30, 6.0, 0.16, 0.8, -6.0, 85.0)
	CombatFX.shake(0.55)
	Sfx.play(Sfx.BLOCK)
	_hit_player(_land_at, land_radius, roundi(enemy.data.attack_damage * 1.1), 13.0)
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
		var summon := spawner.spawn_special(scene, 0.0, at, false)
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


# --- Avisos ---------------------------------------------------------------------------------

func _new_marker() -> MeshInstance3D:
	var marker := CombatFX.create_ground_marker(1.0, Color(1.0, 0.3, 0.22, 0.9))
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
			var a0 := lerpf(-breath_half, breath_half, float(i) / steps)
			var a1 := lerpf(-breath_half, breath_half, float(i + 1) / steps)
			tool.add_vertex(Vector3.ZERO)
			tool.add_vertex(Vector3(sin(a1), 0, cos(a1)))
			tool.add_vertex(Vector3(sin(a0), 0, cos(a0)))
		_cone_mesh = tool.commit()
	_cone_material = StandardMaterial3D.new()
	_cone_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cone_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone_material.albedo_color = Color(0.7, 1.0, 0.3, 0.3)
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
	_cone_material.albedo_color = Color(0.75, 1.0, 0.3, 0.55) if firing else Color(1.0, 0.35, 0.25, 0.15 + 0.4 * clampf(progress, 0.0, 1.0))


func _hide_telegraphs() -> void:
	_marker.visible = false
	_cone.visible = false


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
