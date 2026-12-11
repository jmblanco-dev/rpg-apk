class_name RootAnimator
extends Node
## Animación procedural de la Raíz Apagada según RootAI: sale del suelo al
## despertar, se arrastra balanceándose, alza los brazos antes del golpe, los
## hunde para las raíces y se entierra. Tras cada ataque el ojo se apaga un
## momento (está expuesta). Al morir, la Penumbra sale de ella y se hunde.

@export var ai_path: NodePath = ^"../AI"
@export var model_path: NodePath = ^"../Model"

const UNDERGROUND := -2.8
const SMOOTH := 12.0

var _ai: RootAI
var _model: RootModel
var _time: float = 0.0
var _hit := SquashSpring.new(200.0, 9.0)
var _lean := SquashSpring.new(140.0, 10.0)
var _dead := false
var _trail_time := 0.0
var _arm_x := 0.0
var _arm_z := 0.0
var _body_x := 0.0
var _glow := 0.0


func _ready() -> void:
	_ai = get_node(ai_path) as RootAI
	_model = get_node(model_path) as RootModel
	_ai.state_changed.connect(_on_state_changed)
	_ai.enraged.connect(_on_enraged)
	(get_parent() as Enemy).hit_reacted.connect(_on_hit)


func _process(delta: float) -> void:
	if _model.rig == null or _dead:
		return
	_time += delta
	var hit := _hit.tick(delta)
	var lean := _lean.tick(delta)
	var data := (get_parent() as Enemy).data
	var speed := RootAI.ENRAGED_SPEED if _ai.is_enraged else 1.0
	var t := _ai.state_time
	var arm_x := 0.0
	var arm_z := 0.0
	var body_x := 0.0
	var sway := 0.0
	var tremble := 0.0
	var rise := 0.0
	var glow := 1.25 if _ai.is_enraged else 1.0
	match _ai.state:
		RootAI.State.AWAKEN:
			var k := clampf(t / _ai.awaken_time, 0.0, 1.0)
			rise = UNDERGROUND * pow(1.0 - k, 2.0)
			tremble = 0.05 * (1.0 - k)
			glow = k
		RootAI.State.CHASE:
			sway = sin(_time * 3.2) * 0.07
			arm_x = sin(_time * 3.2) * 0.12
			body_x = 0.06
		RootAI.State.SLAM_WINDUP:
			var k := clampf(t / (data.attack_windup * speed), 0.0, 1.0)
			arm_x = -1.5 * _ease_out(k)
			body_x = -0.2 * k
			tremble = 0.025 * k
			glow *= 1.0 + k
		RootAI.State.SLAM:
			arm_x = 0.95
			body_x = 0.22
		RootAI.State.ROOTS_WINDUP:
			var k := clampf(t / (_ai.roots_windup * speed), 0.0, 1.0)
			arm_x = 1.25 * _ease_out(minf(k * 2.5, 1.0))
			arm_z = 0.25
			body_x = 0.18
			tremble = 0.035
			glow *= 1.0 + 0.5 * sin(_time * 18.0) * k
		RootAI.State.ROOTS:
			arm_x = 1.25
			arm_z = 0.25
			body_x = 0.18
		RootAI.State.BURROW:
			var k := clampf(t / _ai.burrow_time, 0.0, 1.0)
			rise = UNDERGROUND * k * k
			arm_x = 0.8
			tremble = 0.04
		RootAI.State.TRAVEL:
			rise = UNDERGROUND
			_trail(delta)
		RootAI.State.EMERGE:
			var k := clampf(t / 0.18, 0.0, 1.0)
			rise = UNDERGROUND * (1.0 - _ease_out(k))
			arm_x = -1.1 * (1.0 - clampf((t - 0.15) / 0.3, 0.0, 1.0))
		RootAI.State.RECOVER:
			# Agotada: se inclina, deja caer los brazos y el ojo se apaga.
			arm_x = 0.55
			body_x = 0.2
			glow = 0.35
		RootAI.State.STUNNED:
			sway = sin(_time * 9.0) * 0.08
			arm_x = 0.7
			body_x = 0.22
			glow = 0.2
	# Los cambios bruscos (golpe, emerger) no se suavizan; el resto sí.
	var k := 1.0 - exp(-SMOOTH * delta)
	var snap := _ai.state == RootAI.State.SLAM or _ai.state == RootAI.State.EMERGE
	_arm_x = arm_x if snap and _ai.state_time < 0.08 else lerpf(_arm_x, arm_x, k * (3.0 if snap else 1.0))
	_arm_z = lerpf(_arm_z, arm_z, k)
	_body_x = lerpf(_body_x, body_x, k * (3.0 if snap else 1.0))
	_glow = lerpf(_glow, glow, 1.0 - exp(-8.0 * delta))
	var shake := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * tremble
	_model.rig.position = Vector3(shake.x, rise, shake.z)
	_model.rig.rotation = Vector3(_body_x + lean.x, 0.0, sway + lean.z)
	var breath := sin(_time * 2.2) * 0.02
	_model.rig.scale = Vector3(1.0 - hit.y * 0.5, 1.0 + breath + hit.y, 1.0 - hit.y * 0.5)
	for i in _model.arms.size():
		var side := -1.0 if i == 0 else 1.0
		var arm := _model.arms[i]
		arm.rotation = Vector3(_arm_x + sin(_time * 2.0 + i) * 0.04, 0.0, -_arm_z * side)
	_model.set_glow(_glow)
	# Las raíces del suelo se recogen al enterrarse.
	var roots_out := rise > UNDERGROUND * 0.6
	_model.ground_roots.scale = _model.ground_roots.scale.lerp(Vector3.ONE if roots_out else Vector3(0.05, 0.05, 0.05), k)
	_model.shadow.visible = rise > UNDERGROUND * 0.8


func _on_state_changed(state: RootAI.State) -> void:
	var enemy := get_parent() as Enemy
	match state:
		RootAI.State.AWAKEN:
			_model.rig.position.y = UNDERGROUND
			CombatFX.burst(enemy.global_position + Vector3(0, 0.3, 0), Color(0.6, 0.52, 0.44), 20, 4.0, 0.22, 0.7, -8.0, 80.0)
			CombatFX.shake(0.3)
		RootAI.State.SLAM:
			_hit.kick(Vector3(0, -0.12, 0))
		RootAI.State.EMERGE:
			_hit.kick(Vector3(0, 0.2, 0))
			_model.ground_roots.scale = Vector3.ONE


func _on_hit(push: Vector3, critical: bool) -> void:
	var k := 1.6 if critical else 1.0
	_hit.kick(Vector3(0, -0.06, 0) * k)
	var local := _model.global_basis.inverse() * push
	_lean.impulse(Vector3(local.z, 0, -local.x) * 1.6 * k)


func _on_enraged() -> void:
	var enemy := get_parent() as Enemy
	var top := enemy.global_position + Vector3(0, enemy.data.bar_height, 0)
	CombatFX.burst(top, Color(1.1, 0.6, 1.6), 22, 4.5, 0.16, 0.7, 2.0, 180.0)
	CombatFX.floating_text(top + Vector3(0, 0.5, 0), "¡Se enfurece!", Color(0.85, 0.55, 1.0), true)
	CombatFX.shake(0.35)
	_hit.kick(Vector3(0, 0.25, 0))


## Polvo y raíces removidas sobre su camino bajo tierra.
func _trail(delta: float) -> void:
	_trail_time -= delta
	if _trail_time > 0.0:
		return
	_trail_time = 0.12
	var at := (get_parent() as Enemy).global_position
	CombatFX.burst(at + Vector3(0, 0.1, 0), Color(0.62, 0.54, 0.45), 5, 2.4, 0.2, 0.45, -8.0, 50.0)


## Muerte: la Penumbra sale del ojo hacia arriba y el tocón se hunde ladeado.
func play_death() -> float:
	_dead = true
	_model.set_overlay(null)
	var enemy := get_parent() as Enemy
	var eye := enemy.global_position + Vector3(0, 1.4, 0)
	CombatFX.burst(eye, Color(0.9, 0.6, 1.5), 26, 3.5, 0.2, 1.1, 3.5, 40.0)
	CombatFX.burst(enemy.global_position + Vector3(0, 0.3, 0), Color(0.6, 0.55, 0.5), 18, 3.0, 0.22, 0.8, -6.0, 85.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_method(_model.set_glow, _glow, 0.0, 0.6)
	tween.tween_property(_model.rig, "rotation", Vector3(0.35, 0.2, -0.3), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_model.rig, "position:y", -1.2, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.3)
	for i in _model.arms.size():
		tween.tween_property(_model.arms[i], "rotation:x", 1.2, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	return 1.4


static func _ease_out(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)
