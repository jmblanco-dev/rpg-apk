class_name IsoCamera
extends Camera3D
## Cámara isométrica ortográfica con seguimiento suave, anticipación en la
## dirección de movimiento y sacudida por "trauma".

@export var target: Node3D
@export var pitch_degrees: float = -48.0
@export var yaw_degrees: float = 45.0
@export var distance: float = 30.0
## Altura visible en metros. En pantallas más anchas se ve más mundo en horizontal.
@export var view_height: float = 11.5
@export var follow_sharpness: float = 6.0
@export var look_ahead: float = 1.4
@export var max_shake_offset: float = 0.35

var _focus: Vector3 = Vector3.ZERO
var _look_ahead_offset: Vector3 = Vector3.ZERO
var _trauma: float = 0.0
## Acercamiento breve (v0.70.0, `punch`): fracción de view_height que se quita, a dónde
## va y cuánto se sostiene (en tiempo real: también durante la cámara lenta).
var _zoom := 0.0
var _zoom_target := 0.0
var _zoom_hold := 0.0


func _ready() -> void:
	add_to_group(&"game_camera")
	projection = Camera3D.PROJECTION_ORTHOGONAL
	size = view_height
	near = 0.5
	far = 120.0
	rotation_degrees = Vector3(pitch_degrees, yaw_degrees, 0.0)
	if target:
		snap_to_target()


func snap_to_target() -> void:
	_focus = target.global_position
	_place()


## Añade trauma (0..1). La sacudida es proporcional al cuadrado del trauma.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


## Acerca la cámara un momento: `amount` 0.1 = un 10 % más cerca, `hold` segundos (reales).
func punch(amount: float, hold: float = 0.35) -> void:
	_zoom_target = maxf(_zoom_target, amount)
	_zoom_hold = maxf(_zoom_hold, hold)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	if _zoom_hold > 0.0:
		_zoom_hold -= real
		if _zoom_hold <= 0.0:
			_zoom_target = 0.0
	if _zoom == _zoom_target and _zoom == 0.0:
		return
	# Entra deprisa y sale despacio.
	var sharp := 14.0 if _zoom_target > _zoom else 3.5
	_zoom = lerpf(_zoom, _zoom_target, 1.0 - exp(-sharp * real))
	if absf(_zoom - _zoom_target) < 0.001:
		_zoom = _zoom_target
	size = view_height * (1.0 - _zoom)


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var desired_ahead := Vector3.ZERO
	if target is CharacterBody3D:
		var planar := (target as CharacterBody3D).velocity
		planar.y = 0.0
		desired_ahead = planar.limit_length(1.0) * look_ahead * minf(planar.length() / 5.0, 1.0)
	_look_ahead_offset = _look_ahead_offset.lerp(desired_ahead, 1.0 - exp(-3.0 * delta))
	_focus = _focus.lerp(target.global_position + _look_ahead_offset, 1.0 - exp(-follow_sharpness * delta))
	_place()
	_apply_shake(delta)


func _place() -> void:
	global_position = _focus + global_basis.z * distance


func _apply_shake(delta: float) -> void:
	if _trauma <= 0.0:
		h_offset = 0.0
		v_offset = 0.0
		return
	var strength := _trauma * _trauma * max_shake_offset
	h_offset = randf_range(-1.0, 1.0) * strength
	v_offset = randf_range(-1.0, 1.0) * strength
	_trauma = maxf(0.0, _trauma - delta * 2.2)
