class_name StagAI
extends EnemyBrain
## IA del Ciervo de Ceniza, jefe del capítulo 1. Enseña la esquiva lateral: sus
## cargas van en línea recta y se marcan antes en el suelo.
##
##   AWAKEN ─▶ CHASE ─┬─(lejos)──▶ CHARGE_WINDUP ─▶ CHARGE ─┬─(pared)──▶ STUNNED ─┐
##                    │                                     └─(fin)────▶ RECOVER ─┤
##                    ├─(cerca)──▶ SWEEP_WINDUP ─▶ SWEEP ───────────────▶ RECOVER ─┤
##                    └─(furia)──▶ STOMP_WINDUP ─▶ STOMP ───────────────▶ RECOVER ─┴─▶ CHASE
##
## - Carga: escarba, apunta (la franja roja sigue al jugador y se fija al final) y
##   embiste en línea recta. Si choca contra una pared se queda aturdido: es el
##   mejor momento para golpearle. Atraviesa al jugador (le golpea una vez).
## - Barrido: de cerca, baja la cornamenta y barre delante (círculo rojo).
## - Furia (media vida): carga dos veces seguidas, avisa antes y pisotea a su
##   alrededor (anillo de ceniza).
## - Coraza de brasas (v0.57.0, el Cántaro de savia): cada GUARD_EVERY s se cubre de brasas
##   que paran casi todo el daño (`Enemy.armor`). Sólo la savia las apaga (SapJug.bind →
##   Enemy.break_armor): entonces se queda aturdido GUARD_STUN s, el mejor momento.
##   En furia la coraza vuelve antes.

enum State { AWAKEN, CHASE, CHARGE_WINDUP, CHARGE, SWEEP_WINDUP, SWEEP, STOMP_WINDUP, STOMP, RECOVER, STUNNED }

signal state_changed(state: State)
signal enraged
## Se cubre de brasas (para que Lumo avise la primera vez).
signal guard_raised

const GUARD_ARMOR := 0.85
const GUARD_EVERY := 15.0
const GUARD_EVERY_ENRAGED := 10.0
const GUARD_FIRST := 7.0
const GUARD_STUN := 3.0

@export var awaken_time: float = 1.8
@export_group("Carga")
@export var charge_windup: float = 1.15
## Fracción del aviso en la que la franja deja de seguir al jugador.
@export_range(0.0, 1.0) var charge_lock: float = 0.72
@export var charge_speed: float = 15.0
@export var charge_length: float = 17.0
@export var charge_width: float = 2.4
@export var charge_damage: int = 63
@export var crash_stun: float = 2.2
@export_group("Barrido y pisotón")
@export var sweep_reach: float = 1.9
@export var sweep_radius: float = 2.3
@export var stomp_radius: float = 3.6
@export var stomp_damage: int = 45

const SWEEP_RANGE := 4.2
const ENRAGE_RATIO := 0.5
const ENRAGED_SPEED := 0.8
## Capa del mundo (choca con paredes y rocas, no con el jugador ni con enemigos).
const WORLD_MASK := 1

var state: State = State.AWAKEN
var state_time: float = 0.0
var is_enraged := false
## Cargas que quedan seguidas (en furia, dos).
var charges_left := 0
var aim: Vector3 = Vector3.BACK
var aim_progress: float = 0.0

var _cooldown: float = 0.8
var _attacks := 0
var _stun_time: float = 0.0
var _charge_from: Vector3
var _charge_length: float = 0.0
var _hit_this_charge := false
var _sweep_center: Vector3
var _mask: int = 0
var _lane: MeshInstance3D
var _lane_material: StandardMaterial3D
var _marker: MeshInstance3D
var ember_guard := false
var _guard_timer := GUARD_FIRST
var _guard_fx := 0.0


func setup(owner_enemy: Enemy) -> void:
	super.setup(owner_enemy)
	_build_lane()
	_marker = CombatFX.create_ground_marker(1.0, Color(1.0, 0.3, 0.22, 0.9), CombatFX.Marker.DANGER)
	_marker.top_level = true
	_marker.visible = false
	add_child(_marker)
	_mask = enemy.collision_mask
	enemy.health.damaged.connect(_on_damaged)
	_set_state(State.AWAKEN)


func physics_tick(delta: float) -> Vector3:
	state_time += delta
	_cooldown -= delta
	_guard_tick(delta)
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
			enemy.face(to_player, delta, 5.0)
			if _cooldown <= 0.0:
				_choose_attack(to_player.length())
				return Vector3.ZERO
			if to_player.length() > SWEEP_RANGE * 0.6:
				return steer(to_player.normalized() * data.move_speed, player.global_position, delta)
		State.CHARGE_WINDUP:
			var total := charge_windup * speed
			aim_progress = clampf(state_time / total, 0.0, 1.0)
			if player and aim_progress < charge_lock:
				var toward := _flat(player.global_position - enemy.global_position)
				if toward.length() > 0.5:
					aim = toward.normalized()
			enemy.face(aim, delta, 14.0)
			_update_lane()
			if aim_progress >= 1.0:
				_begin_charge()
		State.CHARGE:
			return _charge_tick(player)
		State.SWEEP_WINDUP:
			_fill(state_time / (data.attack_windup * speed))
			if state_time >= data.attack_windup * speed:
				_sweep()
		State.SWEEP:
			if state_time >= data.attack_duration:
				_set_state(State.RECOVER)
		State.STOMP_WINDUP:
			_marker.global_position = _flat(enemy.global_position) + Vector3(0, 0.05, 0)
			_fill(state_time / (data.attack_windup * 1.1))
			if state_time >= data.attack_windup * 1.1:
				_stomp()
		State.STOMP:
			if state_time >= 0.5:
				_set_state(State.RECOVER)
		State.RECOVER:
			if state_time >= data.recover_time * (0.6 if charges_left > 0 else 1.0):
				if charges_left > 0:
					_begin_charge_windup()
				else:
					_set_state(State.CHASE)
		State.STUNNED:
			if state_time >= _stun_time:
				_set_state(State.CHASE)
	return Vector3.ZERO


func stun(duration: float) -> bool:
	if state == State.CHARGE or state == State.AWAKEN:
		return false
	_hide_telegraphs()
	charges_left = 0
	_stun_time = maxf(duration * 0.6, _stun_time - state_time if state == State.STUNNED else 0.0)
	_set_state(State.STUNNED)
	return true


func is_exposed() -> bool:
	return state == State.RECOVER or state == State.STUNNED


func on_death() -> void:
	_hide_telegraphs()
	enemy.collision_mask = _mask
	set_physics_process(false)


## Durante la carga no le empujan los golpes.
func accepts_knockback() -> bool:
	return state != State.CHARGE and state != State.CHARGE_WINDUP


func _choose_attack(distance: float) -> void:
	_attacks += 1
	if is_enraged and _attacks % 3 == 0:
		_begin_stomp()
	elif distance <= SWEEP_RANGE:
		_begin_sweep()
	else:
		charges_left = 2 if is_enraged else 1
		_begin_charge_windup()


# --- Carga -----------------------------------------------------------------------

func _begin_charge_windup() -> void:
	charges_left -= 1
	var player := find_player()
	if player:
		var toward := _flat(player.global_position - enemy.global_position)
		if toward.length() > 0.1:
			aim = toward.normalized()
	aim_progress = 0.0
	_lane.visible = true
	_update_lane()
	_set_state(State.CHARGE_WINDUP)


func _begin_charge() -> void:
	_lane.visible = false
	_charge_from = _flat(enemy.global_position)
	_charge_length = _lane_length()
	_hit_this_charge = false
	# Atraviesa al jugador y a los demás enemigos; sólo choca con el mundo.
	enemy.collision_mask = WORLD_MASK
	Sfx.play(Sfx.DODGE)
	CombatFX.burst(enemy.global_position + Vector3(0, 0.3, 0), Color(0.55, 0.5, 0.48), 12, 3.0, 0.18, 0.5, -6.0, 70.0)
	_set_state(State.CHARGE)


func _charge_tick(player: Player) -> Vector3:
	var travelled := _flat(enemy.global_position).distance_to(_charge_from)
	if player and not _hit_this_charge and TargetFinder.flat_distance(enemy.global_position, player.global_position) <= enemy.data.body_radius + 0.6:
		_hit_this_charge = true
		# Le aparta hacia un lado de la carga, no hacia delante.
		var side := aim.cross(Vector3.UP)
		var away := _flat(player.global_position - enemy.global_position)
		var sign_ := 1.0 if side.dot(away) >= 0.0 else -1.0
		var push_from := player.global_position - side * sign_
		player.receive_hit(charge_damage, push_from, 13.0)
		CombatFX.shake(0.35)
	# Choca contra algo del mundo (o no avanza): aturdido.
	if state_time > 0.15 and _hit_wall():
		_crash()
		return Vector3.ZERO
	if travelled >= _charge_length or state_time > _charge_length / charge_speed + 0.6:
		enemy.collision_mask = _mask
		_cooldown = enemy.data.attack_cooldown
		_set_state(State.RECOVER)
		return Vector3.ZERO
	if int(state_time * 12.0) % 2 == 0:
		CombatFX.burst(enemy.global_position + Vector3(0, 0.15, 0), Color(0.6, 0.55, 0.52), 2, 1.5, 0.16, 0.4, -4.0, 60.0)
	return aim * charge_speed


## En el último movimiento chocó con algo de lado (una pared, no el suelo).
func _hit_wall() -> bool:
	for i in enemy.get_slide_collision_count():
		if absf(enemy.get_slide_collision(i).get_normal().y) < 0.5:
			return true
	return false


func _crash() -> void:
	enemy.collision_mask = _mask
	charges_left = 0
	_cooldown = enemy.data.attack_cooldown
	CombatFX.shake(0.5)
	CombatFX.boss_impact(_flat(enemy.global_position) + aim * enemy.data.body_radius, 2.0, Color(0.6, 0.58, 0.56))
	Sfx.play(Sfx.BLOCK)
	CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.6, 0), "¡Aturdido!", Color(1.0, 0.9, 0.35))
	_stun_time = crash_stun
	_set_state(State.STUNNED)


## Largo de la carga: hasta la primera pared o el máximo.
func _lane_length() -> float:
	var start := enemy.global_position + Vector3(0, 0.6, 0)
	var hit: Variant = WorldQuery.hit_point(enemy, start, start + aim * charge_length)
	if hit != null:
		return maxf(1.0, _flat((hit as Vector3) - start).length())
	return charge_length


func _build_lane() -> void:
	_lane_material = StandardMaterial3D.new()
	_lane_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lane_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lane_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lane_material.albedo_color = Color(1.0, 0.3, 0.25, 0.4)
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	_lane = MeshInstance3D.new()
	_lane.mesh = plane
	_lane.material_override = _lane_material
	_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane.top_level = true
	_lane.visible = false
	add_child(_lane)


func _update_lane() -> void:
	var length := _lane_length()
	# v1.0: la franja mide lo que golpea (a body_radius + 0.6 del centro del ciervo, menos
	# el cuerpo del héroe): antes se dibujaba de 2,4 m y golpeaba a 4 m de ancho.
	var width := maxf(charge_width, 2.0 * (enemy.data.body_radius + 0.6) - 0.6) * lerpf(1.35, 1.0, aim_progress)
	_lane.global_transform = Transform3D(Basis.looking_at(-aim, Vector3.UP) * Basis.from_scale(Vector3(width, 1.0, length)), _flat(enemy.global_position) + aim * length * 0.5 + Vector3(0, 0.05, 0))
	var locked := aim_progress >= charge_lock
	_lane_material.albedo_color = Color(1.0, 0.25, 0.2, 0.6 if locked else 0.22 + 0.25 * aim_progress)


# --- Barrido y pisotón --------------------------------------------------------------

func _begin_sweep() -> void:
	var player := find_player()
	var forward := aim
	if player:
		var toward := _flat(player.global_position - enemy.global_position)
		if toward.length() > 0.1:
			forward = toward.normalized()
	aim = forward
	_sweep_center = _flat(enemy.global_position) + forward * sweep_reach
	_show_marker(_sweep_center, sweep_radius)
	_set_state(State.SWEEP_WINDUP)


func _sweep() -> void:
	var data := enemy.data
	_marker.visible = false
	_cooldown = data.attack_cooldown
	CombatFX.slash(enemy.global_position + Vector3(0, 1.4, 0), aim, sweep_radius + 0.6, 150.0, Color(1.0, 0.7, 0.45))
	CombatFX.shake(0.25)
	Sfx.play(Sfx.SWING)
	_hit_player(_sweep_center, sweep_radius, data.attack_damage, data.attack_knockback)
	_set_state(State.SWEEP)


func _begin_stomp() -> void:
	_show_marker(_flat(enemy.global_position), stomp_radius)
	_set_state(State.STOMP_WINDUP)


func _stomp() -> void:
	_marker.visible = false
	_cooldown = enemy.data.attack_cooldown
	var at := _flat(enemy.global_position)
	CombatFX.boss_impact(at, stomp_radius, Color(0.6, 0.58, 0.56))
	CombatFX.burst(at + Vector3(0, 0.3, 0), Color(1.4, 0.7, 0.3), 20, 5.0, 0.12, 0.6, -6.0, 80.0)
	CombatFX.shake(0.45)
	_hit_player(at, stomp_radius, stomp_damage, 11.0)
	_set_state(State.STOMP)


func _show_marker(at: Vector3, radius: float) -> void:
	_marker.global_position = at + Vector3(0, 0.05, 0)
	_marker.scale = Vector3(radius, 1, radius)
	_marker.set_instance_shader_parameter(&"tint", Color(1.0, 0.3, 0.22, 0.9))
	_marker.set_instance_shader_parameter(&"fill", 0.02)
	_marker.visible = true


func _fill(amount: float) -> void:
	_marker.set_instance_shader_parameter(&"fill", clampf(amount, 0.02, 1.0))


func _hide_telegraphs() -> void:
	_marker.visible = false
	_lane.visible = false


func _hit_player(center: Vector3, radius: float, damage: int, knockback: float) -> void:
	var player := find_player()
	if player and TargetFinder.flat_distance(center, player.global_position) <= radius + 0.3:
		player.receive_hit(damage, center, knockback)


func _on_damaged(_amount: int, _from: Vector3) -> void:
	if not is_enraged and enemy.health.get_ratio() <= ENRAGE_RATIO:
		is_enraged = true
		enraged.emit()


# --- Coraza de brasas -------------------------------------------------------------------

func _guard_tick(delta: float) -> void:
	if state == State.AWAKEN:
		return
	if ember_guard:
		if not enemy.armor_active():
			_douse()
			return
		_guard_fx -= delta
		if _guard_fx <= 0.0:
			_guard_fx = 0.5
			CombatFX.burst(enemy.global_position + Vector3(0, enemy.data.bar_height * 0.6, 0), Color(1.6, 0.7, 0.25), 6, 2.0, 0.09, 0.5, 2.0, 180.0)
		return
	_guard_timer -= delta
	if _guard_timer <= 0.0 and state == State.CHASE:
		_raise_guard()


func _raise_guard() -> void:
	ember_guard = true
	enemy.armor = GUARD_ARMOR
	CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.8, 0), "¡Coraza de brasas!", Color(1.0, 0.6, 0.3))
	CombatFX.burst(enemy.global_position + Vector3(0, 1.0, 0), Color(1.8, 0.8, 0.3), 24, 5.0, 0.12, 0.7, 2.0, 180.0)
	if enemy.model.has_method("flash"):
		enemy.model.call("flash", Color(1.0, 0.55, 0.25, 1.0), 0.4)
	guard_raised.emit()


## La savia apaga las brasas: sin coraza y aturdido un momento.
func _douse() -> void:
	ember_guard = false
	enemy.armor = 0.0
	_guard_timer = GUARD_EVERY_ENRAGED if is_enraged else GUARD_EVERY
	CombatFX.burst(enemy.global_position + Vector3(0, 1.0, 0), Color(0.7, 0.75, 0.8), 20, 3.0, 0.14, 0.9, 1.5, 180.0)
	if state != State.CHARGE:
		_hide_telegraphs()
		charges_left = 0
		_stun_time = GUARD_STUN
		_set_state(State.STUNNED)


func _set_state(new_state: State) -> void:
	if new_state == State.CHASE or new_state == State.STUNNED or new_state == State.RECOVER:
		_hide_telegraphs()
	state = new_state
	state_time = 0.0
	state_changed.emit(state)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
