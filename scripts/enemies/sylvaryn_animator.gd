class_name SylvarynAnimator
extends Node
## Animación procedural de Sylvaryn según SylvarynAI (v0.82.0): respira con el lomo y las
## alas plegadas, camina, echa la cabeza atrás y muerde, gira el cuerpo para el coletazo,
## alza el cuello y abre la boca para el aliento, despliega las alas y sube al despegar,
## planea con aleteos lentos, cae al aterrizar y se queda con la cabeza gacha aturdido.
## v1.0: se alza y pisa para las raíces, baja en picado con las alas recogidas y se
## agazapa con el núcleo encendido antes del Pulso de Penumbra.
## Al morir (calmarse) se enrosca y se tumba, con el núcleo apagado.

@export var ai_path: NodePath = ^"../AI"
@export var model_path: NodePath = ^"../Model"

const SMOOTH := 9.0
const S := SylvarynAI.State

var _ai: SylvarynAI
var _model: SylvarynModel
var _time := 0.0
var _gait := 0.0
var _hit := SquashSpring.new(160.0, 9.0)
var _dead := false
## Valores suavizados.
var _v := {"neck": 0.0, "neck_up": 0.0, "head": 0.0, "jaw": 0.0, "wing": 0.0, "flap": 0.0, "lift": 0.0, "turn": 0.0, "tail": 0.0, "pitch": 0.0, "glow": 1.0}


func _ready() -> void:
	_ai = get_node(ai_path) as SylvarynAI
	_model = get_node(model_path) as SylvarynModel
	(get_parent() as Enemy).hit_reacted.connect(func(_push: Vector3, _critical: bool) -> void: _hit.kick(Vector3(1, 0, 0)))


func _process(delta: float) -> void:
	if _model.rig == null or _dead:
		return
	_time += delta
	var hit := _hit.tick(delta).x
	var t := _ai.state_time
	# Objetivos de esta pose.
	var goal := {"neck": 0.0, "neck_up": 0.0, "head": 0.0, "jaw": 0.0, "wing": 0.0, "flap": 0.0, "lift": 0.0, "turn": 0.0, "tail": 0.0, "pitch": 0.0, "glow": 1.0}
	var stride := 0.0
	var gait_speed := 0.0
	var breathe := sin(_time * 1.6)
	goal["tail"] = sin(_time * 1.1) * 0.25
	match _ai.state:
		S.AWAKEN:
			var k := clampf(t / _ai.awaken_time, 0.0, 1.0)
			goal["neck"] = -0.5 * sin(k * PI)
			goal["neck_up"] = -0.3 * sin(k * PI)
			goal["jaw"] = 0.6 * sin(k * PI)
			goal["wing"] = 0.6 * sin(k * PI)
			goal["glow"] = k
		S.CHASE:
			gait_speed = 5.0
			stride = 0.35
		S.BITE_WINDUP:
			var k := clampf(t / _ai.windup(_ai.bite_windup), 0.0, 1.0)
			goal["neck"] = -0.35 * k
			goal["neck_up"] = -0.3 * k
			goal["jaw"] = 0.55 * k
		S.BITE:
			goal["neck"] = 0.55
			goal["neck_up"] = 0.35
			goal["jaw"] = 0.0 if t > 0.1 else 0.55
		S.TAIL_WINDUP:
			var k := clampf(t / _ai.windup(_ai.tail_windup), 0.0, 1.0)
			goal["turn"] = -0.5 * k
			goal["tail"] = 0.9 * k
		S.TAIL:
			var k := clampf(t / 0.35, 0.0, 1.0)
			goal["turn"] = lerpf(-0.5, TAU - 0.5, k) if k < 1.0 else 0.0
			goal["tail"] = -0.9 * (1.0 - k)
		S.BREATH_WINDUP:
			var k := clampf(t / _ai.windup(_ai.breath_windup), 0.0, 1.0)
			goal["neck"] = -0.45 * k
			goal["neck_up"] = -0.4 * k
			goal["head"] = -0.3 * k
			goal["glow"] = 1.0 + k * 1.5
		S.BREATH:
			goal["neck"] = 0.35
			goal["neck_up"] = 0.25
			goal["head"] = 0.25
			goal["jaw"] = 0.6
			goal["glow"] = 2.5
		S.ROAR:
			goal["neck"] = -0.6
			goal["neck_up"] = -0.4
			goal["head"] = -0.4
			goal["jaw"] = 0.7
			goal["wing"] = 0.9
			goal["glow"] = 2.0
		S.TAKEOFF, S.GLIDE, S.LAND_WINDUP:
			goal["wing"] = 1.0
			goal["flap"] = sin(_time * (9.0 if _ai.state == S.TAKEOFF else 4.5))
			goal["pitch"] = -0.15 if _ai.state == S.TAKEOFF else 0.05
			goal["neck"] = 0.15
			goal["tail"] = sin(_time * 2.0) * 0.4
		S.DIVE:
			# Alas recogidas hacia atrás y morro abajo.
			goal["wing"] = 0.55
			goal["flap"] = -0.4
			goal["pitch"] = 0.35
			goal["neck"] = 0.3
			goal["jaw"] = 0.4
		S.ROOTS_WINDUP:
			# Se alza sobre las patas traseras para pisar.
			var k := clampf(t / _ai.windup(_ai.roots_windup), 0.0, 1.0)
			goal["pitch"] = -0.32 * k
			goal["neck"] = -0.35 * k
			goal["jaw"] = 0.4 * k
			goal["wing"] = 0.35 * k
			goal["glow"] = 1.0 + k
		S.ROOTS:
			# Pisotón y luego quieto, con la boca abierta (el momento de acercarse).
			goal["pitch"] = 0.12 if t < 0.25 else 0.0
			goal["neck"] = 0.3
			goal["neck_up"] = 0.15
			goal["jaw"] = 0.35
			goal["glow"] = 1.6
		S.PULSE_WINDUP:
			# Se agazapa con las alas a medio abrir y el núcleo encendido.
			var k := clampf(t / _ai.windup(_ai.pulse_windup), 0.0, 1.0)
			goal["pitch"] = 0.12 * k
			goal["neck"] = 0.45 * k
			goal["wing"] = 0.6 * k
			goal["flap"] = -0.3 * k
			goal["glow"] = 1.0 + 2.0 * k
		S.LAND:
			goal["wing"] = 0.7
			goal["pitch"] = 0.15
			goal["neck"] = 0.4
		S.RECOVER:
			goal["neck"] = 0.15
		S.STUNNED:
			goal["neck"] = 0.7 + sin(_time * 2.5) * 0.06
			goal["neck_up"] = 0.5
			goal["head"] = 0.3
			goal["jaw"] = 0.2
			goal["glow"] = 0.4
			goal["turn"] = sin(_time * 3.0) * 0.08
	goal["lift"] = _ai.flight
	var blend := 1.0 - exp(-SMOOTH * delta)
	for key: String in _v:
		# El giro del coletazo es rápido; lo demás, suave.
		var rate := 1.0 if key == "turn" and _ai.state == S.TAIL else blend
		_v[key] = lerpf(_v[key], goal[key], rate)
	_gait += delta * gait_speed
	var lift: float = _v["lift"]
	_model.body.position.y = lift * SylvarynAI.FLY_HEIGHT + breathe * 0.03 * (1.0 - lift) + absf(sin(_gait)) * stride * 0.1
	_model.body.rotation = Vector3(_v["pitch"] + hit * 0.05, _v["turn"], 0.0)
	_model.body.scale = Vector3(1.0, 1.0 + breathe * 0.015, 1.0)
	_model.neck.rotation.x = _v["neck"] + breathe * 0.03
	_model.neck_upper.rotation.x = _v["neck_up"]
	_model.head.rotation.x = _v["head"]
	_model.jaw.rotation.x = _v["jaw"]
	var wing: float = _v["wing"]
	for i in _model.wings.size():
		var side := -1.0 if i == 0 else 1.0
		var folded := SylvarynModel.fold_rotation(side)
		var open := Vector3(0, side * 0.15, side * (0.25 + float(_v["flap"]) * 0.55))
		_model.wings[i].rotation = folded.lerp(open, wing)
	for i in _model.tail.size():
		_model.tail[i].rotation.y = float(_v["tail"]) * (0.5 + i * 0.35) + sin(_time * 1.3 + i) * 0.06
		_model.tail[i].rotation.x = -0.12 * lift
	# Patas: diagonales a la vez; en vuelo, recogidas.
	for i in _model.legs.size():
		var phase := 0.0 if i == 0 or i == 3 else PI
		_model.legs[i].rotation.x = sin(_gait + phase) * stride + lift * (0.6 if i < 2 else -0.5)
	_model.set_glow(_v["glow"])


func play_death() -> float:
	_dead = true
	_model.set_overlay(null)
	_model.set_penumbra(false)
	var enemy := get_parent() as Enemy
	CombatFX.burst(enemy.global_position + Vector3(0, 2.0, 0), Color(0.8, 1.6, 0.7), 30, 3.5, 0.16, 1.2, 1.5, 90.0)
	CombatFX.burst(enemy.global_position + Vector3(0, 1.6, 0), Color(1.2, 0.8, 1.8), 18, 2.5, 0.12, 0.9, 2.5, 180.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_method(_model.set_glow, 1.0, 0.0, 1.4)
	tween.tween_property(_model.body, "position", Vector3(0, -0.55, 0), 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_model.body, "rotation", Vector3(0.0, 0.3, 0.1), 1.0)
	tween.tween_property(_model.neck, "rotation:x", 1.0, 1.0)
	tween.tween_property(_model.neck_upper, "rotation:x", 0.6, 1.0)
	tween.tween_property(_model.jaw, "rotation:x", 0.0, 0.4)
	for i in _model.wings.size():
		tween.tween_property(_model.wings[i], "rotation", SylvarynModel.fold_rotation(-1.0 if i == 0 else 1.0), 0.8)
	for i in _model.tail.size():
		tween.tween_property(_model.tail[i], "rotation:y", 0.55, 1.2)
	for leg in _model.legs:
		tween.tween_property(leg, "rotation:x", 0.0, 0.6)
	return 2.0
