class_name PlayerAnimator
extends Node
## Animación procedural del caballero a partir del estado del jugador.
## Sólo LEE estado y mueve pivotes del modelo; no toma decisiones de juego.
## Cuando haya modelo con esqueleto, se sustituye este script por uno que
## alimente un AnimationTree con las mismas señales.

## Pose de reposo de los brazos según el estilo del arma: [derecho, izquierdo].
const REST_POSES := {
	WeaponData.Style.SWORD_SHIELD: [Vector3(-0.5, 0.0, 0.12), Vector3(-0.25, 0.0, -0.12)],
	WeaponData.Style.GREATSWORD: [Vector3(-0.75, 0.1, 0.12), Vector3(-0.85, -0.35, -0.3)],
	WeaponData.Style.DAGGERS: [Vector3(-0.75, 0.0, 0.18), Vector3(-0.75, 0.0, -0.18)],
	WeaponData.Style.STAFF: [Vector3(-0.3, 0.0, 0.12), Vector3(-0.25, 0.0, -0.12)],
}
const GHOST_INTERVAL := 0.09

var _player: Player
var _model: KnightModel
var _time: float = 0.0
var _move_blend: float = 0.0
## Brazos ocupados por un ataque o habilidad (la carrera no los mueve).
var _swinging: bool = false
var _offhand_busy: bool = false
var _dead: bool = false
var _ghost_timer: float = 0.0
var _left_next: bool = false
var _rest_r := Vector3(-0.5, 0.0, 0.12)
var _rest_l := Vector3(-0.25, 0.0, -0.12)
var _attack_tween: Tween
var _dodge_tween: Tween
var _squash_tween: Tween
var _trails: Array[WeaponTrail] = []


func setup(player: Player) -> void:
	_player = player
	_model = player.model
	player.combat.attack_started.connect(_on_attack_started)
	player.dodge.dodge_started.connect(_on_dodge_started)
	player.skills.skill_started.connect(_on_skill_started)
	on_weapon_changed()


## Nueva arma: pose de reposo de su estilo y sin animaciones a medias.
func on_weapon_changed() -> void:
	_stop_action()
	var pose := rest_pose(_style())
	_rest_r = pose[0]
	_rest_l = pose[1]
	_model.arm_r.rotation = _rest_r
	_model.arm_l.rotation = _rest_l
	_rebuild_trails()


## Una estela por hoja del arma, del color de sus tajos.
func _rebuild_trails() -> void:
	for trail in _trails:
		trail.queue_free()
	_trails.clear()
	var data := _player.equipment.get_weapon_data()
	for segment: Array in _model.get_trail_segments():
		var trail := WeaponTrail.new()
		trail.name = "WeaponTrail"
		trail.color = data.slash_color if data else Color(0.75, 0.92, 1.0)
		if data and data.style == WeaponData.Style.STAFF:
			trail.lifetime = 0.22
		add_child(trail)
		trail.setup(segment[0], segment[1], segment[2])
		_trails.append(trail)


## [brazo derecho, brazo izquierdo] en reposo para un estilo de arma.
static func rest_pose(style: WeaponData.Style) -> Array:
	return REST_POSES.get(style, REST_POSES[WeaponData.Style.SWORD_SHIELD])


func _style() -> WeaponData.Style:
	var data := _player.equipment.get_weapon_data()
	return data.style if data else WeaponData.Style.SWORD_SHIELD


func _process(delta: float) -> void:
	if _player == null or _dead:
		return
	_time += delta
	var planar := Vector2(_player.velocity.x, _player.velocity.z).length()
	var moving := not _player.dodge.is_active and not _player.skills.is_active()
	var target_blend := clampf(planar / _player.get_move_speed(), 0.0, 1.0) if moving else 0.0
	_move_blend = lerpf(_move_blend, target_blend, 1.0 - exp(-12.0 * delta))

	var phase := _time * 10.5
	var stride := sin(phase) * _move_blend
	_model.leg_l.rotation.x = stride * 0.85
	_model.leg_r.rotation.x = -stride * 0.85
	if not _offhand_busy:
		_model.arm_l.rotation = _rest_l + Vector3(-stride * 0.45, 0, 0)
	if not _swinging:
		_model.arm_r.rotation = _rest_r + Vector3(stride * 0.4, 0, 0)

	var breathing := sin(_time * 2.4)
	_model.rig.position.y = absf(sin(phase)) * 0.085 * _move_blend + breathing * 0.012 * (1.0 - _move_blend)
	_model.rig.rotation.x = lerpf(_model.rig.rotation.x, 0.16 * _move_blend, 1.0 - exp(-10.0 * delta))
	_model.cape.rotation.x = 0.1 + _move_blend * 0.55 + sin(phase * 0.5) * 0.07 * _move_blend + breathing * 0.03
	_model.head.rotation.x = -0.06 * _move_blend + breathing * 0.02

	var trail_on := (_swinging or _player.skills.is_active()) and not _player.dodge.is_active
	for trail in _trails:
		trail.emitting = trail_on

	if _player.dodge.is_active:
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghost_timer = GHOST_INTERVAL
			CombatFX.afterimage(_model)
	else:
		_ghost_timer = 0.0


# --- Ataques ------------------------------------------------------------------------

func _on_attack_started(_target: Enemy, duration: float, finisher: bool, _combo_index: int) -> void:
	var data := _player.equipment.get_weapon_data()
	var motion := data.finisher.motion if finisher and data.finisher else AttackPattern.Motion.SWING
	var tween := _begin_action(true, false)
	match data.style:
		WeaponData.Style.GREATSWORD:
			_greatsword_attack(tween, duration, motion)
		WeaponData.Style.DAGGERS:
			_dagger_attack(tween, duration, motion)
		WeaponData.Style.STAFF:
			_staff_attack(tween, duration)
		_:
			_sword_attack(tween, duration, motion)
	_end_action(tween, duration * 0.36)
	_squash_strike(duration, finisher)


## Squash al cargar y stretch al soltar el golpe (más marcado en el remate).
func _squash_strike(duration: float, finisher: bool) -> void:
	if _squash_tween:
		_squash_tween.kill()
	var k := 1.6 if finisher else 1.0
	var windup := duration * 0.45
	_squash_tween = create_tween()
	_squash_tween.tween_property(_model.rig, "scale", Vector3(1.0 + 0.05 * k, 1.0 - 0.07 * k, 1.0 + 0.05 * k), windup).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(_model.rig, "scale", Vector3(1.0 - 0.05 * k, 1.0 + 0.09 * k, 1.0 - 0.05 * k), duration * 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(_model.rig, "scale", Vector3.ONE, duration * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Prepara un tween de acción. `right`/`left`: brazos que deja de mover la carrera.
func _begin_action(right: bool, left: bool) -> Tween:
	_stop_action()
	_swinging = right
	_offhand_busy = left
	_attack_tween = create_tween()
	return _attack_tween


## Vuelta al reposo y libera los brazos.
func _end_action(tween: Tween, recover: float) -> void:
	tween.tween_property(_model.arm_r, "rotation", _rest_r, recover).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(_model.arm_l, "rotation", _rest_l, recover).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(_model.rig, "rotation:y", 0.0, recover)
	tween.parallel().tween_property(_model.body, "rotation:x", 0.0, recover)
	tween.tween_callback(_release_arms)


func _release_arms() -> void:
	_swinging = false
	_offhand_busy = false


func _stop_action() -> void:
	if _attack_tween:
		_attack_tween.kill()
		_attack_tween = null
	_release_arms()
	if _model:
		_model.rig.rotation.y = 0.0
		_model.body.rotation.x = 0.0
		_model.body.position.y = KnightModel.CENTER_Y


func _sword_attack(tween: Tween, duration: float, motion: AttackPattern.Motion) -> void:
	if motion == AttackPattern.Motion.THRUST:
		# Estocada: brazo atrás y escudo delante; golpe recto con el cuerpo volcado.
		tween.tween_property(_model.arm_r, "rotation", Vector3(-0.4, -0.2, 0.5), duration * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.rig, "rotation:y", -0.3, duration * 0.45)
		tween.parallel().tween_property(_model.body, "rotation:x", -0.12, duration * 0.45)
		tween.tween_property(_model.arm_r, "rotation", Vector3(-1.6, 0.15, 0.0), duration * 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.rig, "rotation:y", 0.2, duration * 0.14)
		tween.parallel().tween_property(_model.body, "rotation:x", 0.3, duration * 0.14)
		return
	# Tajo: brazo atrás a la derecha; golpe rápido hacia la izquierda.
	tween.tween_property(_model.arm_r, "rotation", Vector3(-1.45, -1.35, 0.0), duration * 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_model.rig, "rotation:y", -0.35, duration * 0.48)
	tween.tween_property(_model.arm_r, "rotation", Vector3(-1.4, 1.15, 0.0), duration * 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_model.rig, "rotation:y", 0.45, duration * 0.14)


func _greatsword_attack(tween: Tween, duration: float, motion: AttackPattern.Motion) -> void:
	_offhand_busy = true
	if motion == AttackPattern.Motion.SPIN:
		# Torbellino: se carga agachado y gira una vuelta completa con el arma extendida.
		tween.tween_property(_model.arm_r, "rotation", Vector3(-1.5, -1.2, 0.0), duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-1.3, -0.9, -0.3), duration * 0.4)
		tween.parallel().tween_property(_model.rig, "rotation:y", -0.6, duration * 0.4)
		tween.tween_property(_model.arm_r, "rotation", Vector3(-1.55, 0.6, 0.0), duration * 0.08)
		tween.parallel().tween_property(_model.rig, "rotation:y", TAU, duration * 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void: _model.rig.rotation.y = 0.0)
		return
	# Tajo pesado: arma por encima del hombro y barrido amplio.
	tween.tween_property(_model.arm_r, "rotation", Vector3(-2.5, -0.9, 0.0), duration * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-2.3, -0.4, -0.2), duration * 0.55)
	tween.parallel().tween_property(_model.rig, "rotation:y", -0.5, duration * 0.55)
	tween.parallel().tween_property(_model.body, "rotation:x", -0.1, duration * 0.55)
	tween.tween_property(_model.arm_r, "rotation", Vector3(-0.9, 1.3, 0.0), duration * 0.13).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-1.1, 0.6, 0.0), duration * 0.13)
	tween.parallel().tween_property(_model.rig, "rotation:y", 0.6, duration * 0.13)
	tween.parallel().tween_property(_model.body, "rotation:x", 0.22, duration * 0.13)


func _dagger_attack(tween: Tween, duration: float, motion: AttackPattern.Motion) -> void:
	_offhand_busy = true
	if motion == AttackPattern.Motion.CROSS:
		# Tajo cruzado: ambas dagas abiertas y se cruzan delante.
		tween.tween_property(_model.arm_r, "rotation", Vector3(-1.3, -1.0, 0.0), duration * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-1.3, 1.0, 0.0), duration * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(_model.arm_r, "rotation", Vector3(-1.4, 0.9, 0.0), duration * 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-1.4, -0.9, 0.0), duration * 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.body, "rotation:x", 0.2, duration * 0.14)
		return
	# Puñaladas rápidas alternando la mano.
	var arm := _model.arm_l if _left_next else _model.arm_r
	var side := 1.0 if _left_next else -1.0
	_left_next = not _left_next
	tween.tween_property(arm, "rotation", Vector3(-0.6, 0.5 * side, 0.0), duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_model.rig, "rotation:y", 0.25 * side, duration * 0.4)
	tween.tween_property(arm, "rotation", Vector3(-1.6, -0.25 * side, 0.0), duration * 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_model.rig, "rotation:y", -0.2 * side, duration * 0.18)


func _staff_attack(tween: Tween, duration: float) -> void:
	# Conjuro: alza el bastón y lo apunta al frente con un pequeño retroceso.
	tween.tween_property(_model.arm_r, "rotation", Vector3(-0.2, 0.0, 0.35), duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_model.body, "rotation:x", -0.1, duration * 0.4)
	tween.tween_property(_model.arm_r, "rotation", Vector3(-1.35, 0.0, 0.1), duration * 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_model.body, "rotation:x", 0.12, duration * 0.16)


# --- Habilidades ---------------------------------------------------------------------

func _on_skill_started(skill: WeaponSkill, _slot: PlayerSkill.Slot) -> void:
	var tween := _begin_action(true, true)
	if skill is JudgmentLeapSkill:
		var leap := skill as JudgmentLeapSkill
		var base_y := KnightModel.CENTER_Y
		# Salto en arco con la espada en alto y caída con el golpe.
		tween.tween_property(_model.arm_r, "rotation", Vector3(-2.9, 0.0, 0.2), leap.jump_time * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-1.2, 0.4, -0.4), leap.jump_time * 0.4)
		tween.parallel().tween_property(_model.body, "position:y", base_y + 1.6, leap.jump_time * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.body, "rotation:x", -0.25, leap.jump_time * 0.5)
		tween.tween_property(_model.body, "position:y", base_y, leap.jump_time * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(_model.arm_r, "rotation", Vector3(-0.9, 0.0, 0.0), leap.jump_time * 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(_model.body, "rotation:x", 0.45, leap.jump_time * 0.5)
		tween.tween_interval(leap.recover * 0.5)
		_end_action(tween, leap.recover * 0.5)
	elif skill is SteelStormSkill:
		var storm := skill as SteelStormSkill
		var turns := roundf(storm.duration * 2.6)
		tween.tween_property(_model.arm_r, "rotation", Vector3(-1.55, 1.2, 0.0), 0.1)
		tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-1.3, 0.8, -0.2), 0.1)
		tween.parallel().tween_property(_model.rig, "rotation:y", TAU * turns, storm.duration)
		tween.tween_callback(func() -> void: _model.rig.rotation.y = 0.0)
		_end_action(tween, 0.2)
	elif skill is ExecutionSkill:
		var execution := skill as ExecutionSkill
		for i in execution.stabs:
			var arm := _model.arm_r if i % 2 == 0 else _model.arm_l
			var side := -1.0 if i % 2 == 0 else 1.0
			tween.tween_property(arm, "rotation", Vector3(-0.7, 0.4 * side, 0.0), execution.stab_interval * 0.4)
			tween.parallel().tween_property(_model.body, "rotation:x", 0.1, execution.stab_interval * 0.4)
			tween.tween_property(arm, "rotation", Vector3(-1.65, -0.2 * side, 0.0), execution.stab_interval * 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tween.parallel().tween_property(_model.body, "rotation:x", 0.3, execution.stab_interval * 0.6)
		_end_action(tween, 0.18)
	elif skill is ShieldBashSkill:
		var bash := skill as ShieldBashSkill
		tween.tween_property(_model.arm_l, "rotation", Vector3(-1.45, 0.5, 0.0), 0.06)
		tween.parallel().tween_property(_model.arm_r, "rotation", Vector3(-0.3, 0.0, 0.5), 0.06)
		tween.parallel().tween_property(_model.body, "rotation:x", 0.4, 0.06)
		tween.tween_interval(bash.duration)
		_end_action(tween, 0.18)
	elif skill is SeismicSlamSkill:
		var slam := skill as SeismicSlamSkill
		tween.tween_property(_model.arm_r, "rotation", Vector3(-2.9, 0.0, 0.0), slam.windup * 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-2.9, 0.0, 0.0), slam.windup * 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.body, "rotation:x", -0.25, slam.windup * 0.9)
		tween.tween_property(_model.arm_r, "rotation", Vector3(-0.8, 0.0, 0.0), slam.windup * 0.1 + 0.04).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-0.8, 0.0, 0.0), slam.windup * 0.1 + 0.04).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(_model.body, "rotation:x", 0.45, slam.windup * 0.1 + 0.04)
		tween.tween_interval(slam.recover * 0.6)
		_end_action(tween, slam.recover * 0.6)
	elif skill is ShadowDanceSkill:
		var dance := skill as ShadowDanceSkill
		var total := dance.dashes * (dance.dash_time + dance.pause_time)
		tween.tween_property(_model.arm_r, "rotation", Vector3(-1.5, -0.6, 0.6), 0.05)
		tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-1.5, 0.6, -0.6), 0.05)
		tween.parallel().tween_property(_model.body, "rotation:x", 0.35, 0.05)
		tween.parallel().tween_property(_model.rig, "rotation:y", TAU * dance.dashes, total).set_trans(Tween.TRANS_SINE)
		tween.tween_callback(func() -> void: _model.rig.rotation.y = 0.0)
		_end_action(tween, 0.15)
	else:
		# Conjuro con las dos manos (Esfera de Éter y habilidades futuras).
		tween.tween_property(_model.arm_r, "rotation", Vector3(-2.6, 0.0, 0.3), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-2.6, 0.0, -0.3), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(_model.arm_r, "rotation", Vector3(-1.5, 0.0, 0.1), 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.arm_l, "rotation", Vector3(-1.5, 0.0, -0.1), 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(_model.body, "rotation:x", 0.2, 0.08)
		_end_action(tween, 0.2)


func _on_dodge_started(_direction: Vector3) -> void:
	_stop_action()
	if _squash_tween:
		_squash_tween.kill()
	for trail in _trails:
		trail.clear()
	if _dodge_tween:
		_dodge_tween.kill()
	var duration := _player.dodge.duration
	_model.body.rotation.x = 0.0
	_model.rig.scale = Vector3(1.2, 0.75, 1.2)
	_dodge_tween = create_tween()
	_dodge_tween.tween_property(_model.body, "rotation:x", TAU, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_dodge_tween.parallel().tween_property(_model.rig, "scale", Vector3.ONE, duration * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dodge_tween.tween_callback(_land_roll)
	CombatFX.burst(_player.global_position + Vector3(0, 0.15, 0), Color(0.85, 0.75, 0.6), 10, 2.5, 0.16, 0.4, -4.0, 80.0)


## Fin de la voltereta: aterriza con un pequeño aplastamiento y polvo.
func _land_roll() -> void:
	_model.body.rotation.x = 0.0
	if _dead:
		return
	CombatFX.burst(_player.global_position + Vector3(0, 0.1, 0), Color(0.85, 0.75, 0.6), 7, 1.8, 0.13, 0.35, -3.0, 70.0)
	_dodge_tween = create_tween()
	_dodge_tween.tween_property(_model.rig, "scale", Vector3(1.12, 0.86, 1.12), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_dodge_tween.tween_property(_model.rig, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_hurt() -> void:
	_model.flash(Color(1.0, 0.25, 0.25, 0.75), 0.12)
	var tween := create_tween()
	tween.tween_property(_model.rig, "scale", Vector3(1.15, 0.85, 1.15), 0.05)
	tween.tween_property(_model.rig, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_death() -> void:
	_dead = true
	for trail in _trails:
		trail.emitting = false
	_stop_action()
	if _dodge_tween:
		_dodge_tween.kill()
	_model.body.rotation.x = 0.0
	var tween := create_tween()
	tween.tween_property(_model.rig, "rotation:x", -PI * 0.5, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_model.rig, "position:y", 0.25, 0.45)
	tween.parallel().tween_property(_model.arm_r, "rotation", Vector3(-2.6, 0.4, 0.6), 0.4)
