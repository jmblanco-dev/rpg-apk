class_name SapJugButton
extends Control
## Botón táctil del Cántaro de savia (v0.56.0): a la izquierda de la esquiva y, desde la
## v0.62.0, de las pociones. Dibuja el
## cántaro (barro, faja, ventana verde) y el enfriamiento como un sector. Sólo se ve en la
## región 1 cuando ya se tiene el cántaro (RegionDirector). En escritorio, tecla F.

signal pressed

@export var radius: float = 42.0
@export var offset: Vector2 = Vector2(-470.0, -4.0)
@export var touch_scale: float = 1.35

var anchor: AttackButton
var cooldown_ratio: float = 0.0

var _touch_index: int = -1
var _press_anim: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func get_center() -> Vector2:
	if anchor:
		return anchor.get_center() + offset
	return size - Vector2(380.0, 90.0)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F:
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
	queue_redraw()


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	var center := get_center()
	var r := radius * (1.0 - 0.06 * _press_anim)
	var ready_ := cooldown_ratio <= 0.0
	UiStyle.round_button(_batch, center, r, Color(0.42, 0.72, 0.4) if ready_ else Color(0.5, 0.56, 0.5), _press_anim)
	var face := center + Vector2(0, 6.0 * _press_anim)
	var k := r / 62.0
	# Cántaro: cuerpo, cuello con tapón, asa y ventana verde.
	var clay := Color(0.86, 0.52, 0.34)
	_batch.draw_circle(face + Vector2(0, 8) * k, 26.0 * k, UiStyle.INK)
	_batch.draw_circle(face + Vector2(0, 8) * k, 22.0 * k, clay)
	_batch.draw_rect(Rect2(face + Vector2(-10, -26) * k, Vector2(20, 18) * k), UiStyle.INK)
	_batch.draw_rect(Rect2(face + Vector2(-7, -23) * k, Vector2(14, 16) * k), clay)
	_batch.draw_rect(Rect2(face + Vector2(-8, -32) * k, Vector2(16, 8) * k), Color(0.78, 0.64, 0.42))
	_batch.draw_arc(face + Vector2(-22, -2) * k, 10.0 * k, PI * 0.5, PI * 1.5, 12, UiStyle.INK, 8.0 * k, true)
	_batch.draw_arc(face + Vector2(-22, -2) * k, 10.0 * k, PI * 0.5, PI * 1.5, 12, clay, 4.0 * k, true)
	_batch.draw_circle(face + Vector2(2, 10) * k, 10.0 * k, Color(0.4, 0.24, 0.18))
	_batch.draw_circle(face + Vector2(2, 10) * k, 7.0 * k, Color(0.55, 1.0, 0.6))
	if cooldown_ratio > 0.0:
		var points := PackedVector2Array([face])
		for i in 33:
			var angle := -PI * 0.5 + TAU * cooldown_ratio * float(i) / 32.0
			points.append(face + Vector2(cos(angle), sin(angle)) * r)
		_batch.draw_colored_polygon(points, Color(UiStyle.INK, 0.45))
	if _press_anim > 0.0:
		_batch.draw_arc(face, r + 8.0 + 14.0 * (1.0 - _press_anim), 0.0, TAU, 48, Color(0.7, 1, 0.7, _press_anim * 0.8), 5.0, true)
	# v0.62.1: con rótulo, para no confundirlo con las pociones de al lado.
	var label := center + Vector2(-40, r + 22)
	_batch.draw_string_outline(UiStyle.font(), label, "Savia", HORIZONTAL_ALIGNMENT_CENTER, 80, 17, 6, UiStyle.INK)
	_batch.draw_string(UiStyle.font(), label, "Savia", HORIZONTAL_ALIGNMENT_CENTER, 80, 17, Color(0.7, 1.0, 0.7))
