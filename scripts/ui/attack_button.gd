class_name AttackButton
extends Control
## Botón táctil principal de ataque (abajo a la derecha). Mantener pulsado
## sigue atacando. Rodar y las habilidades se colocan a su alrededor
## (ActionButton.anchor). Muestra el arma equipada.

signal pressed
signal released

@export var radius: float = 74.0
## Distancia al borde del marco de zona segura (que ya aporta su propio margen).
@export var margin: Vector2 = Vector2(26.0, 34.0)
@export var touch_scale: float = 1.25

var style: WeaponData.Style = WeaponData.Style.SWORD_SHIELD
var color: Color = Color(1.0, 0.62, 0.3)

var _touch_index: int = -1
var _held: bool = false
var _press_anim: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func get_center() -> Vector2:
	return size - margin - Vector2(radius, radius)


func is_held() -> bool:
	return _held


## Mismo fallo que el joystick (ver TouchJoystick): si el «levantar dedo» llega en
## pausa, oculto o tras salir del árbol, el botón seguía «mantenido» y el héroe
## atacaba solo. Se suelta en esos casos.
func release() -> void:
	_touch_index = -1
	if _held:
		_held = false
		released.emit()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		release()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventScreenTouch:
		return
	# Posición del toque en coordenadas del botón (el marco de zona segura no empieza en 0, 0).
	var touch := make_input_local(event) as InputEventScreenTouch
	if touch.pressed and touch.index == _touch_index:
		release()
	if touch.pressed and _touch_index == -1 and touch.position.distance_to(get_center()) <= radius * touch_scale:
		_touch_index = touch.index
		_held = true
		_press_anim = 1.0
		pressed.emit()
		get_viewport().set_input_as_handled()
	elif not touch.pressed and touch.index == _touch_index:
		_touch_index = -1
		_held = false
		released.emit()


func _process(delta: float) -> void:
	if _held:
		_press_anim = maxf(_press_anim, 0.6)
	_press_anim = maxf(0.0, _press_anim - delta * 5.0)
	_redraw_if_changed([snappedf(_press_anim, 0.002), style, color, size, position])


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	var center := get_center()
	var r := radius * (1.0 - 0.05 * _press_anim)
	var face := center + Vector2(0, 6.0 * _press_anim)
	# Doble aro: el botón principal del HUD (v1.0.1).
	_batch.draw_arc(face, r + 7.0, 0.0, TAU, 64, UiStyle.INK, 10.0, true)
	_batch.draw_arc(face, r + 7.0, 0.0, TAU, 64, color.darkened(0.35), 6.0, true)
	_batch.draw_arc(face, r + 8.0, PI * 1.05, PI * 1.95, 32, color.lightened(0.35), 2.5, true)
	UiStyle.round_button(_batch, center, r, color, _press_anim)
	SkillIcons.weapon(_batch, style, face - Vector2(0, r * 0.07), r * 1.02, color)
	if _press_anim > 0.0:
		_batch.draw_arc(face, r + 8.0 + 12.0 * (1.0 - _press_anim), 0.0, TAU, 48, Color(1, 1, 1, _press_anim * 0.7), 5.0, true)


## Sólo se redibuja si cambió algo de lo que se pinta (cada redibujado vuelve a
## generar todos los círculos y arcos del botón en la CPU).
var _drawn_state: Array = []


func _redraw_if_changed(state: Array) -> void:
	if state != _drawn_state:
		_drawn_state = state
		queue_redraw()
