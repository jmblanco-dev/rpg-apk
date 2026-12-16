class_name TouchJoystick
extends Control
## Joystick táctil flotante: aparece donde el pulgar toca la mitad izquierda
## de la pantalla. Inyecta su vector en las acciones de movimiento con
## Input.action_press(), así el jugador no distingue táctil de teclado.
##
## BUG «joystick pegado» (v0.48.1). Causa: Input.action_press() deja la acción
## pulsada en el singleton Input hasta que alguien la suelte, y sólo la soltábamos
## al recibir el «levantar dedo» de ese toque. Ese evento se perdía si llegaba
## mientras el árbol estaba en pausa (diálogos, cofres, menús: este nodo no procesa
## entrada en pausa), si el nodo salía del árbol (cambio de escena) o se ocultaba.
## El héroe seguía andando hacia donde apuntaba el pulgar (casi siempre «abajo»,
## al caminar hacia un PNJ o un cofre que abre una pantalla).
## Solución: soltar al pausarse, ocultarse, salir del árbol o perder el foco; y si
## llega un toque nuevo con el índice que creíamos pulsado, su «levantar» se perdió:
## se empieza de cero.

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
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			release())


func _exit_tree() -> void:
	release()


func get_output() -> Vector2:
	return _output


func is_active() -> bool:
	return _touch_index != -1


## Vuelve a reposo y suelta las cuatro acciones de movimiento (aunque no esté activo:
## no cuesta nada y garantiza que no quede ninguna pulsada).
func release() -> void:
	_touch_index = -1
	_output = Vector2.ZERO
	for action in [InputSetup.MOVE_LEFT, InputSetup.MOVE_RIGHT, InputSetup.MOVE_UP, InputSetup.MOVE_DOWN]:
		if InputMap.has_action(action):
			Input.action_release(action)
	if is_inside_tree():
		_reset()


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
		# Un toque nuevo con el índice que creíamos pulsado: su «levantar» se perdió.
		if touch.pressed and touch.index == _touch_index:
			release()
		if touch.pressed and _touch_index == -1 and _in_zone(touch.position):
			_touch_index = touch.index
			_base = touch.position
			_update(touch.position)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _touch_index:
			release()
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
	# En pausa este nodo no recibe el «levantar dedo»: se suelta ya. Al reanudar,
	# otra vez por si algo pulsó las acciones mientras tanto.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED]:
		release()


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	var active := _touch_index != -1
	var alpha := 1.0 if active else 0.55
	_batch.draw_circle(_base, radius + 4.0, Color(UiStyle.INK, 0.35 * alpha))
	_batch.draw_circle(_base, radius, Color(1, 1, 1, 0.14 * alpha))
	_batch.draw_arc(_base, radius, 0.0, TAU, 64, Color(1, 1, 1, 0.55 * alpha), 4.0, true)
	if active and _output != Vector2.ZERO:
		var angle := _output.angle()
		_batch.draw_arc(_base, radius - 1.0, angle - 0.5, angle + 0.5, 20, Color(UiStyle.ACCENT, 0.95), 8.0, true)
	# Pomo: botón de caramelo pequeño.
	var knob_color := Color(1, 1, 1, 0.92) if active else Color(0.92, 0.94, 1.0, 0.75)
	_batch.draw_circle(_knob + Vector2(0, 4), knob_radius + 3.0, Color(UiStyle.INK, 0.35 * alpha))
	_batch.draw_circle(_knob, knob_radius + 3.0, Color(UiStyle.INK, 0.85 * alpha))
	_batch.draw_circle(_knob, knob_radius, knob_color.darkened(0.18))
	_batch.draw_circle(_knob - Vector2(0, knob_radius * 0.1), knob_radius * 0.9, knob_color)
	_batch.draw_circle(_knob - Vector2(0, knob_radius * 0.42), knob_radius * 0.32, Color(1, 1, 1, 0.5 * alpha))
