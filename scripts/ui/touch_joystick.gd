class_name TouchJoystick
extends Control
## Joystick táctil flotante: aparece donde el pulgar toca la mitad izquierda
## de la pantalla. Inyecta su vector en las acciones de movimiento con
## Input.action_press(), así el jugador no distingue táctil de teclado.

@export var radius: float = 86.0
@export var knob_radius: float = 38.0
@export_range(0.0, 0.5) var deadzone: float = 0.12
## Fracción del ancho de pantalla (desde la izquierda) que acepta toques.
@export_range(0.2, 0.7) var zone_width: float = 0.48
## Margen superior reservado para el panel de estado.
@export var top_exclusion: float = 122.0

var _touch_index: int = -1
var _base: Vector2
var _knob: Vector2
var _output: Vector2 = Vector2.ZERO


func _ready() -> void:
	InputSetup.ensure_actions()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reset()
	resized.connect(_reset)


func get_output() -> Vector2:
	return _output


func _rest_position() -> Vector2:
	return Vector2(radius + 52.0, size.y - radius - 54.0)


func _reset() -> void:
	_base = _rest_position()
	_knob = _base
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		# Posición del toque en coordenadas del joystick (el marco de zona segura no empieza en 0, 0).
		var touch := make_input_local(event) as InputEventScreenTouch
		if touch.pressed and _touch_index == -1 and _in_zone(touch.position):
			_touch_index = touch.index
			_base = touch.position
			_update(touch.position)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _touch_index:
			_release()
	elif event is InputEventScreenDrag:
		var drag := make_input_local(event) as InputEventScreenDrag
		if drag.index == _touch_index:
			_update(drag.position)
			get_viewport().set_input_as_handled()


func _in_zone(point: Vector2) -> bool:
	return point.x < size.x * zone_width and point.y > top_exclusion


func _update(point: Vector2) -> void:
	var offset := point - _base
	# Si el dedo se aleja mucho, la base le sigue (más cómodo en partidas largas).
	if offset.length() > radius * 1.4:
		_base = point - offset.normalized() * radius * 1.4
		offset = point - _base
	offset = offset.limit_length(radius)
	_knob = _base + offset
	var raw := offset / radius
	var strength := raw.length()
	_output = Vector2.ZERO if strength < deadzone else raw.normalized() * inverse_lerp(deadzone, 1.0, strength)
	_apply_axis(InputSetup.MOVE_LEFT, InputSetup.MOVE_RIGHT, _output.x)
	_apply_axis(InputSetup.MOVE_UP, InputSetup.MOVE_DOWN, _output.y)
	queue_redraw()


func _release() -> void:
	_touch_index = -1
	_output = Vector2.ZERO
	for action in [InputSetup.MOVE_LEFT, InputSetup.MOVE_RIGHT, InputSetup.MOVE_UP, InputSetup.MOVE_DOWN]:
		Input.action_release(action)
	_reset()


func _apply_axis(negative: StringName, positive: StringName, value: float) -> void:
	if value < 0.0:
		Input.action_press(negative, -value)
		Input.action_release(positive)
	elif value > 0.0:
		Input.action_press(positive, value)
		Input.action_release(negative)
	else:
		Input.action_release(negative)
		Input.action_release(positive)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _touch_index != -1:
		_release()


func _draw() -> void:
	var active := _touch_index != -1
	var alpha := 1.0 if active else 0.55
	draw_circle(_base, radius + 4.0, Color(UiStyle.INK, 0.35 * alpha))
	draw_circle(_base, radius, Color(1, 1, 1, 0.14 * alpha))
	draw_arc(_base, radius, 0.0, TAU, 64, Color(1, 1, 1, 0.55 * alpha), 4.0, true)
	if active and _output != Vector2.ZERO:
		var angle := _output.angle()
		draw_arc(_base, radius - 1.0, angle - 0.5, angle + 0.5, 20, Color(UiStyle.ACCENT, 0.95), 8.0, true)
	# Pomo: botón de caramelo pequeño.
	var knob_color := Color(1, 1, 1, 0.92) if active else Color(0.92, 0.94, 1.0, 0.75)
	draw_circle(_knob + Vector2(0, 4), knob_radius + 3.0, Color(UiStyle.INK, 0.35 * alpha))
	draw_circle(_knob, knob_radius + 3.0, Color(UiStyle.INK, 0.85 * alpha))
	draw_circle(_knob, knob_radius, knob_color.darkened(0.18))
	draw_circle(_knob - Vector2(0, knob_radius * 0.1), knob_radius * 0.9, knob_color)
	draw_circle(_knob - Vector2(0, knob_radius * 0.42), knob_radius * 0.32, Color(1, 1, 1, 0.5 * alpha))
