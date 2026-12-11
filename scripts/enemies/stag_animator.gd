class_name StagAnimator
extends Node
## Animación procedural del Ciervo de Ceniza según StagAI: se alza sobre las
## patas traseras al despertar, trota, escarba y baja la cornamenta antes de cargar,
## galopa en la carga, barre con la cabeza, se encabrita para pisotear y se tambalea
## aturdido. Las brasas brillan más al cargar y en furia. Al morir se desploma y la
## ceniza se apaga.

@export var ai_path: NodePath = ^"../AI"
@export var model_path: NodePath = ^"../Model"

const SMOOTH := 12.0

var _ai: StagAI
var _model: StagModel
var _time: float = 0.0
var _gait: float = 0.0
var _hit := SquashSpring.new(200.0, 9.0)
var _dead := false
var _pitch := 0.0
var _neck := 0.0
var _neck_yaw := 0.0
var _rise := 0.0
var _glow := 1.0


func _ready() -> void:
	_ai = get_node(ai_path) as StagAI
	_model = get_node(model_path) as StagModel
	(get_parent() as Enemy).hit_reacted.connect(func(_push: Vector3, _critical: bool) -> void: _hit.kick(Vector3(1, 0, 0)))


func _process(delta: float) -> void:
	if _model.rig == null or _dead:
		return
	_time += delta
	var hit := _hit.tick(delta).x
	var t := _ai.state_time
	var data := (get_parent() as Enemy).data
	var speed := StagAI.ENRAGED_SPEED if _ai.is_enraged else 1.0
	var gait_speed := 0.0
	var stride := 0.0
	var pitch := 0.0
	var neck := 0.0
	var neck_yaw := 0.0
	var rise := 0.0
	var glow := 1.4 if _ai.is_enraged else 1.0
	var paw := 0.0
	match _ai.state:
		StagAI.State.AWAKEN:
			# Se encabrita: se alza y vuelve a bajar.
			var k := clampf(t / _ai.awaken_time, 0.0, 1.0)
			pitch = -0.55 * sin(k * PI)
			rise = 0.35 * sin(k * PI)
			glow = k
		StagAI.State.CHASE:
			gait_speed = 9.0
			stride = 0.45
			neck = 0.1
		StagAI.State.CHARGE_WINDUP:
			var k := clampf(t / (_ai.charge_windup * speed), 0.0, 1.0)
			neck = lerpf(0.1, 0.85, minf(1.0, k * 2.0))
			pitch = 0.12 * k
			paw = sin(_time * 14.0) * 0.6 * (1.0 - k * 0.5)
			glow *= 1.0 + k
		StagAI.State.CHARGE:
			gait_speed = 20.0
			stride = 0.75
			neck = 0.85
			pitch = 0.1
			glow *= 2.0
		StagAI.State.SWEEP_WINDUP:
			var k := clampf(t / (data.attack_windup * speed), 0.0, 1.0)
			neck = 0.5 * k
			neck_yaw = 0.7 * k
		StagAI.State.SWEEP:
			var k := clampf(t / maxf(0.05, data.attack_duration), 0.0, 1.0)
			neck = 0.5 * (1.0 - k)
			neck_yaw = lerpf(0.7, -0.9, minf(1.0, k * 3.0)) * (1.0 - k)
		StagAI.State.STOMP_WINDUP:
			var k := clampf(t / (data.attack_windup * 1.1), 0.0, 1.0)
			pitch = -0.6 * k
			rise = 0.4 * k
			glow *= 1.0 + k
		StagAI.State.STOMP:
			var k := clampf(t / 0.2, 0.0, 1.0)
			pitch = lerpf(-0.6, 0.12, k)
			rise = lerpf(0.4, 0.0, k)
		StagAI.State.RECOVER:
			neck = 0.2
		StagAI.State.STUNNED:
			neck = 0.95 + sin(_time * 3.0) * 0.08
			pitch = 0.1
			neck_yaw = sin(_time * 4.0) * 0.25
			glow *= 0.35
	var blend := 1.0 - exp(-SMOOTH * delta)
	_pitch = lerpf(_pitch, pitch, blend)
	_neck = lerpf(_neck, neck, blend)
	_neck_yaw = lerpf(_neck_yaw, neck_yaw, blend)
	_rise = lerpf(_rise, rise, blend)
	_glow = lerpf(_glow, glow, blend)
	_gait += delta * gait_speed
	_model.body.rotation.x = _pitch + hit * 0.08
	_model.body.position.y = _rise + absf(sin(_gait)) * stride * 0.12
	_model.body.position.z = 0.0 if _pitch >= 0.0 else _pitch * 0.4
	_model.neck.rotation.x = _neck
	_model.neck.rotation.y = _neck_yaw
	_model.head.rotation.x = -_neck * 0.4
	# Patas: diagonales a la vez (trote); en el aviso de carga, escarba con una delantera.
	for i in _model.legs.size():
		var phase := 0.0 if i == 0 or i == 3 else PI
		var swing := sin(_gait + phase) * stride
		if i == 0 and paw != 0.0:
			swing = paw
		if _pitch < -0.1 and i < 2:
			swing = -0.7 * (-_pitch / 0.6)
		_model.legs[i].rotation.x = swing
	_model.set_glow(_glow)


func play_death() -> float:
	_dead = true
	_model.set_overlay(null)
	var enemy := get_parent() as Enemy
	CombatFX.burst(enemy.global_position + Vector3(0, 1.6, 0), Color(1.5, 0.7, 0.3), 26, 3.5, 0.16, 1.0, 2.5, 60.0)
	CombatFX.burst(enemy.global_position + Vector3(0, 0.4, 0), Color(0.6, 0.56, 0.54), 20, 3.0, 0.24, 0.9, -5.0, 85.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_method(_model.set_glow, _glow, 0.0, 1.0)
	tween.tween_property(_model.body, "rotation", Vector3(0.1, 0.0, 1.35), 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_model.body, "position", Vector3(0.6, -0.55, 0.0), 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_model.neck, "rotation:x", 0.6, 0.8)
	for leg in _model.legs:
		tween.tween_property(leg, "rotation:x", 0.3, 0.6)
	return 1.6
