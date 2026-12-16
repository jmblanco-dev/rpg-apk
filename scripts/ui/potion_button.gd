class_name PotionButton
extends Control
## Botón táctil de una poción (v0.62.0): vida (roja) o maná (azul), arriba a la izquierda
## de la esquiva. Dibuja el frasco, cuántas quedan y la espera como un sector. Sin pociones
## se ve apagado. En escritorio, teclas 1 (vida) y 2 (maná).

signal pressed

@export var radius: float = 34.0
@export var offset: Vector2 = Vector2(-288.0, 24.0)
@export var touch_scale: float = 1.3

const HEALTH_COLOR := Color(1.0, 0.3, 0.36)
const MANA_COLOR := Color(0.36, 0.6, 1.0)

var kind: StringName = PotionBelt.HEALTH
var anchor: AttackButton
var count: int = 0
var cooldown_ratio: float = 0.0

var _touch_index: int = -1
var _press_anim: float = 0.0
var _denied: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func get_center() -> Vector2:
	if anchor:
		return anchor.get_center() + offset
	return size - Vector2(330.0, 250.0)


func flash_denied() -> void:
	_denied = 1.0


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if (key == KEY_1 and kind == PotionBelt.HEALTH) or (key == KEY_2 and kind == PotionBelt.MANA):
			_fire()
		return
	if not event is InputEventScreenTouch:
		return
	var touch := make_input_local(event) as InputEventScreenTouch
	if touch.pressed and touch.index == _touch_index:
		_touch_index = -1
	if touch.pressed and _touch_index == -1 and touch.position.distance_to(get_center()) <= radius * touch_scale:
		_touch_index = touch.index
		_fire()
		get_viewport().set_input_as_handled()
	elif not touch.pressed and touch.index == _touch_index:
		_touch_index = -1


func _fire() -> void:
	_press_anim = 1.0
	pressed.emit()


func _process(delta: float) -> void:
	_press_anim = maxf(0.0, _press_anim - delta * 5.0)
	_denied = maxf(0.0, _denied - delta * 3.0)
	queue_redraw()


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	var center := get_center() + Vector2(sin(_denied * 30.0) * 5.0 * _denied, 0)
	var r := radius * (1.0 - 0.06 * _press_anim)
	var liquid := HEALTH_COLOR if kind == PotionBelt.HEALTH else MANA_COLOR
	var usable := count > 0
	var base := Color(0.32, 0.3, 0.4) if not usable else (Color(0.5, 0.26, 0.3) if kind == PotionBelt.HEALTH else Color(0.24, 0.32, 0.55))
	UiStyle.round_button(_batch, center, r, base, _press_anim)
	var face := center + Vector2(0, 5.0 * _press_anim)
	UiIcons.draw(_batch, &"potion", face + Vector2(0, -1), r * 0.5, liquid if usable else Color(0.55, 0.55, 0.6))
	if cooldown_ratio > 0.0:
		var points := PackedVector2Array([face])
		for i in 25:
			var angle := -PI * 0.5 + TAU * cooldown_ratio * float(i) / 24.0
			points.append(face + Vector2(cos(angle), sin(angle)) * r)
		_batch.draw_colored_polygon(points, Color(UiStyle.INK, 0.5))
	# Cuántas quedan: una chapa abajo a la derecha.
	var badge := center + Vector2(r * 0.72, r * 0.62)
	_batch.draw_circle(badge, 13.0, UiStyle.INK)
	_batch.draw_circle(badge, 10.5, liquid.darkened(0.15) if usable else Color(0.4, 0.4, 0.46))
	_batch.draw_string(UiStyle.font(), badge + Vector2(-10, 6), str(count), HORIZONTAL_ALIGNMENT_CENTER, 20, 16, Color.WHITE)
	if _press_anim > 0.0:
		_batch.draw_arc(face, r + 6.0 + 10.0 * (1.0 - _press_anim), 0.0, TAU, 40, Color(liquid, _press_anim * 0.8), 4.0, true)
