class_name SlimeAnimator
extends Node
## Animación procedural del slime según el estado de SlimeAI:
## gelatina en reposo, saltitos al perseguir, carga temblorosa en la
## telegrafía, estiramiento en el salto y mareo al recuperarse.

@export var ai_path: NodePath = ^"../AI"
@export var model_path: NodePath = ^"../Model"

var _ai: SlimeAI
var _model: SlimeModel
var _time: float = 0.0
var _windup_overlay: StandardMaterial3D


func _ready() -> void:
	_ai = get_node(ai_path) as SlimeAI
	_model = get_node(model_path) as SlimeModel
	_windup_overlay = ToonMaterials.unshaded(Color(1.0, 0.2, 0.15, 0.35), true)
	_ai.state_changed.connect(_on_state_changed)
	_time = randf() * 10.0


func _process(delta: float) -> void:
	if _model.rig == null:
		return
	_time += delta
	var rig := _model.rig
	var squash := Vector3.ONE
	var height := 0.0
	var tilt := 0.0
	match _ai.state:
		SlimeAI.State.IDLE:
			var wobble := sin(_time * 3.2) * 0.05
			squash = Vector3(1.0 - wobble * 0.6, 1.0 + wobble, 1.0 - wobble * 0.6)
		SlimeAI.State.CHASE:
			var phase := _ai.hop_phase
			var air := clampf(phase / 0.7, 0.0, 1.0)
			if phase < 0.7:
				height = sin(air * PI) * 0.45
				var stretch := 0.12 * cos(air * PI)
				squash = Vector3(1.0 - stretch * 0.5, 1.0 + stretch, 1.0 - stretch * 0.5)
			else:
				var land := (phase - 0.7) / 0.3
				var flatten := sin(land * PI) * 0.2
				squash = Vector3(1.0 + flatten * 0.6, 1.0 - flatten, 1.0 + flatten * 0.6)
			tilt = 0.15 * sin(air * PI)
		SlimeAI.State.WINDUP:
			var charge := clampf(_ai.state_time / _ai.enemy.data.attack_windup, 0.0, 1.0)
			var shake := sin(_time * 60.0) * 0.03 * charge
			squash = Vector3(1.0 + 0.3 * charge + shake, 1.0 - 0.35 * charge, 1.0 + 0.3 * charge - shake)
			tilt = -0.25 * charge
			_model.set_overlay(_windup_overlay if fmod(_time, 0.16) < 0.08 or charge > 0.8 else null)
		SlimeAI.State.LEAP:
			var t := _ai.leap_progress
			height = sin(t * PI) * 1.4
			var stretch := 0.3 * cos(t * PI)
			squash = Vector3(1.0 - stretch * 0.4, 1.0 + stretch, 1.0 - stretch * 0.4)
			tilt = lerpf(0.4, -0.3, t)
		SlimeAI.State.RECOVER:
			var t := clampf(_ai.state_time / _ai.enemy.data.recover_time, 0.0, 1.0)
			var flatten := (1.0 - t) * 0.3
			var wobble := sin(_time * 18.0) * 0.06 * (1.0 - t)
			squash = Vector3(1.0 + flatten + wobble, 1.0 - flatten, 1.0 + flatten - wobble)
			rig.rotation.y = sin(_time * 7.0) * 0.25 * (1.0 - t)
		SlimeAI.State.STAGGER:
			squash = Vector3(1.15, 0.82, 1.15)
		SlimeAI.State.STUNNED:
			# Tambaleo mareado.
			var wobble := sin(_time * 14.0) * 0.08
			squash = Vector3(1.1 + wobble, 0.88, 1.1 - wobble)
			tilt = sin(_time * 7.0) * 0.25
	if _ai.state != SlimeAI.State.RECOVER:
		rig.rotation.y = lerpf(rig.rotation.y, 0.0, 1.0 - exp(-10.0 * delta))
	var blend := 1.0 - exp(-18.0 * delta)
	rig.scale = rig.scale.lerp(squash, blend)
	rig.position.y = lerpf(rig.position.y, height, blend)
	rig.rotation.x = lerpf(rig.rotation.x, tilt, blend)


func _on_state_changed(state: SlimeAI.State) -> void:
	if state != SlimeAI.State.WINDUP:
		_model.set_overlay(null)
	if state == SlimeAI.State.RECOVER:
		# Aplastamiento instantáneo al aterrizar.
		_model.rig.scale = Vector3(1.45, 0.55, 1.45)
		_model.rig.position.y = 0.0
