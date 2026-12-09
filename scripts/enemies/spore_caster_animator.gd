class_name SporeCasterAnimator
extends Node
## Animación procedural del hongo según SporeCasterAI: balanceo al andar,
## sombrero que se hincha y tiembla al apuntar, retroceso al disparar.
## Muelles (SquashSpring) para el rebote al recibir golpes; al morir pierde el
## sombrero, que sale volando, y el pie se desinfla.

@export var ai_path: NodePath = ^"../AI"
@export var model_path: NodePath = ^"../Model"

var _ai: SporeCasterAI
var _model: MushroomModel
var _time: float = 0.0
var _recoil: float = 0.0
var _aim_overlay: StandardMaterial3D
var _jelly := SquashSpring.new(220.0, 10.0)
var _cap_jelly := SquashSpring.new(180.0, 7.0)
var _lean := SquashSpring.new(150.0, 10.0)
var _dead := false


func _ready() -> void:
	_ai = get_node(ai_path) as SporeCasterAI
	_model = get_node(model_path) as MushroomModel
	_aim_overlay = ToonMaterials.unshaded(Color(1.0, 0.2, 0.15, 0.3), true)
	_ai.state_changed.connect(_on_state_changed)
	_ai.fired.connect(_on_fired)
	# El cerebro aún no conoce a su Enemy (se configura en Enemy._ready, después).
	(get_parent() as Enemy).hit_reacted.connect(_on_hit)
	_time = randf() * 10.0


func _process(delta: float) -> void:
	if _model.rig == null or _dead:
		return
	_time += delta
	var jelly := _jelly.tick(delta)
	var cap_jelly := _cap_jelly.tick(delta)
	var hit_lean := _lean.tick(delta)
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
	_model.rig.scale = _model.rig.scale.lerp(squash, blend) + jelly * blend
	_model.rig.rotation.z = lerpf(_model.rig.rotation.z, sway + hit_lean.z, blend)
	_model.rig.rotation.x = lerpf(_model.rig.rotation.x, lean + hit_lean.x, blend)
	_model.cap.scale = _model.cap.scale.lerp(cap_scale, blend) + cap_jelly * blend
	_model.foot_l.position.z = 0.04 + foot * 0.1
	_model.foot_r.position.z = 0.04 - foot * 0.1


func _on_fired() -> void:
	_recoil = 1.0
	# El sombrero se desinfla de golpe y rebota.
	_cap_jelly.kick(Vector3(-0.25, 0.15, -0.25))


func _on_hit(push: Vector3, critical: bool) -> void:
	var k := 1.5 if critical else 1.0
	_jelly.kick(Vector3(0.18, -0.22, 0.18) * k)
	_cap_jelly.impulse(Vector3(3.0, -2.0, 3.0) * k)
	var local := _model.global_basis.inverse() * push
	_lean.impulse(Vector3(local.z, 0, -local.x) * 6.0 * k)


## Muerte: el sombrero sale despedido girando y el pie se desinfla hasta el suelo.
func play_death() -> float:
	_dead = true
	_model.set_overlay(null)
	# Nube de esporas al reventar.
	var enemy := get_parent() as Enemy
	CombatFX.burst(enemy.global_position + Vector3(0, 0.6, 0), enemy.data.accent_color, 12, 3.0, 0.12, 0.55, -3.0, 160.0)
	var cap := _model.cap
	var tween := create_tween().set_parallel(true)
	tween.tween_property(cap, "position:y", cap.position.y + 1.1, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(cap, "rotation", Vector3(0.6, TAU, 1.4), 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(cap, "position:y", 0.25, 0.26).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).set_delay(0.22)
	tween.tween_property(cap, "position:x", 0.45, 0.48)
	tween.tween_property(_model.stem, "scale", Vector3(1.35, 0.12, 1.35), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN).set_delay(0.08)
	for foot in [_model.foot_l, _model.foot_r]:
		tween.tween_property(foot, "scale", Vector3(1.2, 0.4, 1.2), 0.3).set_delay(0.08)
	return 0.55


func _on_state_changed(state: SporeCasterAI.State) -> void:
	if state != SporeCasterAI.State.AIM:
		_model.set_overlay(null)
