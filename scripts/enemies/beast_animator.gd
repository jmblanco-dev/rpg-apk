class_name BeastAnimator
extends Node
## Animación procedural de los enemigos de BeastAI según su estado: respiración en
## reposo, paso al moverse, encogerse antes de atacar y estirarse al golpear, mareo en
## la ventana de castigo. Los ataques con aviso además destellan en rojo; los rápidos
## no (así se distinguen a simple vista). Muelle de gelatina al recibir golpes.
## Cada forma muere a su manera (v0.70.0, `play_death`): el lobo cae de lado, el
## escarabajo se da la vuelta y patalea, la seta se desinfla soltando esporas y el
## espectro sube y se deshace en jirones.
## Bajo tierra (v0.87.0): se hunde temblando antes de desaparecer y, al salir, brota
## del suelo con un rebote en vez de aparecer de golpe.

## Segundos que tarda en brotar al salir.
const RISE_TIME := 0.38

@export var ai_path: NodePath = ^"../AI"
@export var model_path: NodePath = ^"../Model"

var _ai: BeastAI
var _model: BeastModel
var _time: float = 0.0
var _windup_overlay: StandardMaterial3D
var _jelly := SquashSpring.new(220.0, 10.0)
var _lean := SquashSpring.new(160.0, 10.0)
var _overlay_on := false
## Segundos desde que volvió a la superficie (>= RISE_TIME: ya está fuera).
var _rise := RISE_TIME
var _was_hidden := false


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
	if not _model.visible:
		_was_hidden = true
		return
	if _was_hidden:
		_was_hidden = false
		_rise = 0.0
		rig.position.y = -burrow_depth()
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
		BeastAI.State.SINKING:
			var k := clampf(_ai.state_time / BeastAI.SINK_TIME, 0.0, 1.0)
			height = -burrow_depth() * k * k
			squash = Vector3(1.15, 0.9, 1.15)
			rig.rotation.y = sin(_time * 40.0) * 0.12 * k
			whip = -0.8
		BeastAI.State.WINDUP when _ai.attack.get("kind", -1) == BeastAI.Kind.BURROW:
			var k := clampf(_ai.state_time / float(_ai.attack["windup"]), 0.0, 1.0)
			height = -burrow_depth() * k * k
			squash = Vector3(1.15, 0.9, 1.15)
			rig.rotation.y = sin(_time * 40.0) * 0.12 * k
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
	var sinking: bool = _ai.state == BeastAI.State.SINKING or (_ai.state == BeastAI.State.WINDUP and _ai.attack.get("kind", -1) == BeastAI.Kind.BURROW)
	if _ai.state != BeastAI.State.STUNNED and not sinking:
		rig.rotation.y = lerpf(rig.rotation.y, 0.0, 1.0 - exp(-10.0 * delta))
	var blend := 1.0 - exp(-18.0 * delta)
	rig.scale = rig.scale.lerp(squash, blend) + jelly * blend
	if _rise < RISE_TIME:
		# Brota: sube con un rebote y se estira un poco al asomar.
		_rise += delta
		var k := clampf(_rise / RISE_TIME, 0.0, 1.0)
		rig.position.y = -burrow_depth() * (1.0 - _ease_out_back(k))
		rig.scale = Vector3(0.85, 1.0 + 0.25 * sin(k * PI), 0.85)
	elif sinking:
		rig.position.y = height
	else:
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


## Profundidad a la que se hunde: lo bastante para que no asome nada.
func burrow_depth() -> float:
	match _model.shape:
		BeastModel.Shape.WRAITH:
			return 1.7
		BeastModel.Shape.SENTINEL:
			return 2.4
	return 1.1


func is_rising() -> bool:
	return _rise < RISE_TIME


static func _ease_out_back(t: float) -> float:
	var c := 1.6
	return 1.0 + (c + 1.0) * pow(t - 1.0, 3.0) + c * pow(t - 1.0, 2.0)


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


## Altura del escarabajo panza arriba: gira sobre los pies, así que hay que subirlo lo que
## mide para que el caparazón apoye en el suelo y no quede enterrado (v1.0.1).
const FLIPPED_HEIGHT := 1.0


## Muerte propia de cada forma; devuelve cuánto dura (luego Enemy encoge el modelo).
func play_death() -> float:
	_set_overlay(false)
	var enemy := get_parent() as Enemy
	var rig := _model.rig
	var at := enemy.global_position
	var color := enemy.data.body_color
	var tween := create_tween().set_parallel(true)
	match _model.shape:
		BeastModel.Shape.BEETLE:
			# Se da la vuelta, patalea panza arriba y se queda quieto.
			tween.tween_property(rig, "position:y", FLIPPED_HEIGHT + 0.45, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tween.tween_property(rig, "position:y", FLIPPED_HEIGHT, 0.16).set_delay(0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_property(rig, "rotation:z", PI, 0.3).set_trans(Tween.TRANS_QUAD)
			tween.tween_method(_kick_legs, 0.0, 1.0, 0.6).set_delay(0.3)
			CombatFX.burst(at + Vector3(0, 0.4, 0), color.lightened(0.2), 12, 4.0, 0.14, 0.5, -12.0, 60.0)
			_delayed(0.3, func() -> void: CombatFX.shockwave(at, Color(color, 0.6), 1.2, 0.3))
			return 0.95
		BeastModel.Shape.SHROOM:
			# Se aplasta, suelta una nube de esporas y se desinfla.
			tween.tween_property(rig, "scale", Vector3(1.35, 0.6, 1.35), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tween.tween_property(rig, "scale", Vector3(0.8, 0.35, 0.8), 0.4).set_delay(0.12).set_trans(Tween.TRANS_SINE)
			CombatFX.burst(at + Vector3(0, 0.6, 0), enemy.data.accent_color.lightened(0.3), 22, 2.2, 0.2, 1.1, 1.5, 80.0)
			CombatFX.burst(at + Vector3(0, 0.3, 0), color, 10, 3.5, 0.12, 0.5, -10.0, 70.0)
			return 0.55
		BeastModel.Shape.WRAITH, BeastModel.Shape.SENTINEL:
			# v1.0.1: se marchita. Se yergue un instante, se retuerce, se encoge y vuelve a la
			# tierra de la que salió (antes subía estirado y parecía un poste clavado).
			tween.tween_property(rig, "scale", Vector3(0.9, 1.15, 0.9), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tween.tween_property(rig, "scale", Vector3(1.05, 0.45, 1.05), 0.55).set_delay(0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_property(rig, "rotation:y", rig.rotation.y + 1.6, 0.69).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_property(rig, "rotation:z", 0.35, 0.55).set_delay(0.14).set_trans(Tween.TRANS_SINE)
			for arm in _model.arms:
				tween.tween_property(arm, "rotation:x", 1.2, 0.5)
			CombatFX.burst(at + Vector3(0, 0.8, 0), Color(0.3, 0.2, 0.42), 18, 1.6, 0.22, 1.0, 2.5, 50.0)
			_delayed(0.45, func() -> void: CombatFX.burst(at + Vector3(0, 0.9, 0), color.lightened(0.3), 14, 3.0, 0.14, 0.7, 1.0, 180.0))
			return 0.75
		_:
			# Lobo: cae de lado con las patas tiesas y levanta ceniza.
			tween.tween_property(rig, "rotation:z", 1.45, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_property(rig, "position:y", -0.1, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			for leg in _model.legs:
				tween.tween_property(leg, "rotation:x", 0.0, 0.2)
			_delayed(0.32, func() -> void:
				CombatFX.burst(at + Vector3(0, 0.2, 0), Color(0.62, 0.58, 0.56), 14, 2.5, 0.2, 0.8, -3.0, 85.0)
				CombatFX.shockwave(at, Color(0.7, 0.66, 0.62, 0.5), 1.4, 0.3))
			return 0.85


## Patas al aire: pataleo que se va apagando.
func _kick_legs(k: float) -> void:
	for i in _model.legs.size():
		_model.legs[i].rotation.x = sin(k * 30.0 + i * 1.7) * 0.7 * (1.0 - k)


func _delayed(seconds: float, action: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(action)
