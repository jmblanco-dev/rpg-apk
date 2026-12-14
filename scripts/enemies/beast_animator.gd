class_name BeastAnimator
extends Node
## Animación procedural de los enemigos de BeastAI según su estado: respiración en
## reposo, paso al moverse, encogerse antes de atacar y estirarse al golpear, mareo en
## la ventana de castigo. Los ataques con aviso además destellan en rojo; los rápidos
## no (así se distinguen a simple vista). Muelle de gelatina al recibir golpes.

@export var ai_path: NodePath = ^"../AI"
@export var model_path: NodePath = ^"../Model"

var _ai: BeastAI
var _model: BeastModel
var _time: float = 0.0
var _windup_overlay: StandardMaterial3D
var _jelly := SquashSpring.new(220.0, 10.0)
var _lean := SquashSpring.new(160.0, 10.0)
var _overlay_on := false


func _ready() -> void:
	_ai = get_node(ai_path) as BeastAI
	_model = get_node(model_path) as BeastModel
	_windup_overlay = ToonMaterials.unshaded(Color(1.0, 0.2, 0.15, 0.35), true)
	(get_parent() as Enemy).hit_reacted.connect(_on_hit)
	_ai.state_changed.connect(func(_s: BeastAI.State) -> void: _set_overlay(false))
	_time = randf() * 10.0


func _process(delta: float) -> void:
	if _model.rig == null or _ai.enemy == null or not _ai.enemy.is_alive():
		return
	_time += delta
	var rig := _model.rig
	var jelly := _jelly.tick(delta)
	var lean := _lean.tick(delta)
	var squash := Vector3.ONE
	var height := 0.0
	var pitch := 0.0
	var stride := 0.0
	var whip := 0.0
	var shroom := _model.shape == BeastModel.Shape.SHROOM
	match _ai.state:
		BeastAI.State.IDLE, BeastAI.State.BURROWED:
			var breath := sin(_time * 2.6) * 0.03
			squash = Vector3(1.0 - breath * 0.5, 1.0 + breath, 1.0 - breath * 0.5)
			whip = sin(_time * 1.8) * 0.25
		BeastAI.State.CHASE:
			if _ai.moving:
				var phase := _ai.walk_phase * TAU
				stride = sin(phase)
				if shroom:
					height = absf(sin(phase)) * 0.3
				else:
					height = absf(sin(phase * 2.0)) * 0.05
			whip = sin(_time * 4.0) * 0.4
		BeastAI.State.WINDUP:
			var windup := float(_ai.attack.get("windup", 0.5))
			var charge := clampf(_ai.state_time / windup, 0.0, 1.0)
			var shake := sin(_time * 55.0) * 0.025 * charge
			squash = Vector3(1.0 + 0.18 * charge + shake, 1.0 - 0.2 * charge, 1.0 + 0.12 * charge)
			pitch = -0.22 * charge
			whip = -1.2 * charge
			if _ai.attack.get("telegraph", false):
				_set_overlay(fmod(_time, 0.16) < 0.08 or charge > 0.8)
		BeastAI.State.ACTIVE:
			var t := _ai.active_progress
			match _ai.attack.get("kind", BeastAI.Kind.STRIKE):
				BeastAI.Kind.LEAP:
					height = sin(t * PI) * 1.2
					pitch = lerpf(-0.3, 0.4, t)
					squash = Vector3(0.9, 1.1, 1.15)
				BeastAI.Kind.CHARGE:
					pitch = 0.3
					stride = sin(_time * 22.0)
					squash = Vector3(0.95, 0.95, 1.12)
				BeastAI.Kind.SLAM:
					var drop := 1.0 - t
					squash = Vector3(1.0 + 0.3 * drop, 1.0 - 0.3 * drop, 1.0 + 0.3 * drop)
				BeastAI.Kind.CLOUD, BeastAI.Kind.ERUPT:
					squash = Vector3(0.9, 1.18, 0.9)
					pitch = -0.15
					whip = 1.4
				_:
					pitch = 0.35 * sin(t * PI)
					squash = Vector3(0.92, 1.0, 1.2)
					whip = 1.6 * sin(t * PI)
		BeastAI.State.RECOVER:
			var t := clampf(_ai.state_time / maxf(0.05, _ai.recover_duration), 0.0, 1.0)
			var wobble := sin(_time * 16.0) * 0.06 * (1.0 - t)
			squash = Vector3(1.0 + wobble, 1.0 - 0.08 * (1.0 - t), 1.0 - wobble)
			pitch = 0.12 * (1.0 - t)
		BeastAI.State.STAGGER:
			squash = Vector3(1.12, 0.86, 1.12)
			pitch = -0.2
		BeastAI.State.STUNNED:
			var wobble := sin(_time * 12.0) * 0.08
			squash = Vector3(1.08 + wobble, 0.9, 1.08 - wobble)
			rig.rotation.y = sin(_time * 6.0) * 0.3
	if _ai.state != BeastAI.State.STUNNED:
		rig.rotation.y = lerpf(rig.rotation.y, 0.0, 1.0 - exp(-10.0 * delta))
	var blend := 1.0 - exp(-18.0 * delta)
	rig.scale = rig.scale.lerp(squash, blend) + jelly * blend
	rig.position.y = lerpf(rig.position.y, height, blend)
	rig.rotation.x = lerpf(rig.rotation.x, pitch + lean.x, blend)
	rig.rotation.z = lerpf(rig.rotation.z, lean.z, blend)
	# Patas en pares alternos.
	for i in _model.legs.size():
		var leg := _model.legs[i]
		var side := 1.0 if i % 2 == 0 else -1.0
		leg.rotation.x = lerpf(leg.rotation.x, stride * 0.6 * side, blend)
	if _model.tail:
		_model.tail.rotation.y = sin(_time * 5.0) * 0.35
	# Látigos del espectro: ondulan y restallan al atacar.
	for i in _model.arms.size():
		var arm := _model.arms[i]
		arm.rotation.x = lerpf(arm.rotation.x, -whip, blend)
		for child in arm.get_children():
			_wave(child, sin(_time * 3.0 + i) * 0.25 + whip * 0.3, blend)


func _wave(node: Node, angle: float, blend: float) -> void:
	if node is Node3D and node.name.begins_with("Whip"):
		(node as Node3D).rotation.x = lerpf((node as Node3D).rotation.x, angle, blend)
		for child in node.get_children():
			_wave(child, angle, blend)


func _set_overlay(on: bool) -> void:
	if on == _overlay_on:
		return
	_overlay_on = on
	_model.set_overlay(_windup_overlay if on else null)


func _on_hit(push: Vector3, critical: bool) -> void:
	var k := 1.4 if critical else 1.0
	_jelly.kick(Vector3(0.18, -0.22, 0.18) * k)
	var local := _model.global_basis.inverse() * push
	_lean.impulse(Vector3(local.z, 0, -local.x) * 6.0 * k)
