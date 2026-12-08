class_name SporeCasterAnimator
extends Node
## Animación procedural del hongo según SporeCasterAI: balanceo al andar,
## sombrero que se hincha y tiembla al apuntar, retroceso al disparar.

@export var ai_path: NodePath = ^"../AI"
@export var model_path: NodePath = ^"../Model"

var _ai: SporeCasterAI
var _model: MushroomModel
var _time: float = 0.0
var _recoil: float = 0.0
var _aim_overlay: StandardMaterial3D


func _ready() -> void:
	_ai = get_node(ai_path) as SporeCasterAI
	_model = get_node(model_path) as MushroomModel
	_aim_overlay = ToonMaterials.unshaded(Color(1.0, 0.2, 0.15, 0.3), true)
	_ai.state_changed.connect(_on_state_changed)
	_ai.fired.connect(func() -> void: _recoil = 1.0)
	_time = randf() * 10.0


func _process(delta: float) -> void:
	if _model.rig == null:
		return
	_time += delta
	_recoil = maxf(0.0, _recoil - delta * 4.0)
	var squash := Vector3.ONE
	var cap_scale := Vector3.ONE
	var sway := 0.0
	var lean := 0.0
	var foot := 0.0
	match _ai.state:
		SporeCasterAI.State.IDLE, SporeCasterAI.State.RECOVER:
			var breath := sin(_time * 2.6) * 0.04
			squash = Vector3(1.0 - breath * 0.5, 1.0 + breath, 1.0 - breath * 0.5)
		SporeCasterAI.State.MOVE:
			var phase := _ai.walk_phase * TAU
			if _ai.moving:
				sway = sin(phase) * 0.18
				foot = sin(phase)
				squash = Vector3(1.0, 1.0 + absf(sin(phase)) * 0.06, 1.0)
		SporeCasterAI.State.AIM:
			var t := _ai.aim_progress
			var shake := sin(_time * 55.0) * 0.04 * t
			cap_scale = Vector3(1.0 + 0.3 * t + shake, 1.0 + 0.25 * t, 1.0 + 0.3 * t - shake)
			squash = Vector3(1.0 + 0.08 * t, 1.0 - 0.12 * t, 1.0 + 0.08 * t)
			lean = -0.25 * t
			_model.set_overlay(_aim_overlay if fmod(_time, 0.16) < 0.08 or t > 0.7 else null)
		SporeCasterAI.State.STAGGER:
			squash = Vector3(1.12, 0.85, 1.12)
		SporeCasterAI.State.STUNNED:
			var wobble := sin(_time * 14.0) * 0.08
			squash = Vector3(1.05 + wobble, 0.92, 1.05 - wobble)
			sway = sin(_time * 7.0) * 0.22
	# Retroceso del disparo: se echa atrás y el sombrero se desinfla de golpe.
	lean += 0.35 * _recoil
	cap_scale *= 1.0 - 0.15 * _recoil
	var blend := 1.0 - exp(-16.0 * delta)
	_model.rig.scale = _model.rig.scale.lerp(squash, blend)
	_model.rig.rotation.z = lerpf(_model.rig.rotation.z, sway, blend)
	_model.rig.rotation.x = lerpf(_model.rig.rotation.x, lean, blend)
	_model.cap.scale = _model.cap.scale.lerp(cap_scale, blend)
	_model.foot_l.position.z = 0.04 + foot * 0.1
	_model.foot_r.position.z = 0.04 - foot * 0.1


func _on_state_changed(state: SporeCasterAI.State) -> void:
	if state != SporeCasterAI.State.AIM:
		_model.set_overlay(null)
