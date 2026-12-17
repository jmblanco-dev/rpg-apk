class_name DodgeButton
extends Control
## Botón táctil de esquiva (abajo a la derecha). Muestra el enfriamiento
## como un sector circular y se apaga si no hay resistencia suficiente.
## Gestiona su propio índice de toque para funcionar a la vez que el joystick.

signal pressed

@export var radius: float = 50.0
@export var margin: Vector2 = Vector2(70.0, 72.0)
## Si hay botón de ataque, se coloca a `offset` de su centro.
@export var offset: Vector2 = Vector2(-182.0, -32.0)

var anchor: AttackButton
## Zona de toque más generosa que el dibujo (dedos imprecisos).
@export var touch_scale: float = 1.35

var cooldown_ratio: float = 0.0
var has_stamina: bool = true
## Con el bastón la esquiva es el parpadeo del mago: botón violeta y otro icono.
var blink: bool = false

var _touch_index: int = -1
var _press_anim: float = 0.0
var _deny_anim: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func get_center() -> Vector2:
	if anchor:
		return anchor.get_center() + offset
	return size - margin - Vector2(radius, radius)


func flash_denied() -> void:
	_deny_anim = 1.0


func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch:
		return
	# Posición del toque en coordenadas del botón (el marco de zona segura no empieza en 0, 0).
	var touch := make_input_local(event) as InputEventScreenTouch
	# Su «levantar dedo» se perdió (llegó en pausa): un toque nuevo con ese índice vale.
	if touch.pressed and touch.index == _touch_index:
		_touch_index = -1
	if touch.pressed and _touch_index == -1 and touch.position.distance_to(get_center()) <= radius * touch_scale:
		_touch_index = touch.index
		_press_anim = 1.0
		pressed.emit()
		get_viewport().set_input_as_handled()
	elif not touch.pressed and touch.index == _touch_index:
		_touch_index = -1


func _process(delta: float) -> void:
	_press_anim = maxf(0.0, _press_anim - delta * 5.0)
	_deny_anim = maxf(0.0, _deny_anim - delta * 3.0)
	_redraw_if_changed([snappedf(_press_anim, 0.002), snappedf(_deny_anim, 0.002), snappedf(cooldown_ratio, 0.002), has_stamina, blink, size, position])


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	var center := get_center()
	var r := radius * (1.0 - 0.06 * _press_anim)
	var ready_ := cooldown_ratio <= 0.0 and has_stamina
	var color := (BLINK_COLOR if blink else UiStyle.ACCENT) if ready_ else Color(0.55, 0.58, 0.68)
	if _deny_anim > 0.0:
		color = color.lerp(UiStyle.HP_LOW, _deny_anim)
	UiStyle.round_button(_batch, center, r, color, _press_anim)
	var face := center + Vector2(0, 6.0 * _press_anim)
	if cooldown_ratio > 0.0:
		var points := PackedVector2Array([face])
		var steps := 32
		for i in steps + 1:
			var angle := -PI * 0.5 + TAU * cooldown_ratio * float(i) / steps
			points.append(face + Vector2(cos(angle), sin(angle)) * r)
		_batch.draw_colored_polygon(points, Color(UiStyle.INK, 0.45))
	if _press_anim > 0.0:
		_batch.draw_arc(face, r + 8.0 + 14.0 * (1.0 - _press_anim), 0.0, TAU, 48, Color(1, 1, 1, _press_anim * 0.8), 5.0, true)
	var icon := Color(1, 1, 1, 1.0 if ready_ else 0.7)
	var k := r / 62.0
	if blink:
		_draw_blink_icon(face, k, icon)
		return
	# Icono: doble chevrón con estela, blanco con contorno.
	for i in 2:
		var x := face.x + (-8.0 + i * 20.0) * k
		UiStyle.icon_line(_batch, PackedVector2Array([Vector2(x - 9 * k, face.y - 17 * k), Vector2(x + 8 * k, face.y), Vector2(x - 9 * k, face.y + 17 * k)]), icon, 8.0 * k)
	for i in 3:
		var y := face.y + (-11.0 + i * 11.0) * k
		var length := (10.0 - (i % 2) * 4.0) * k
		UiStyle.icon_line(_batch, PackedVector2Array([Vector2(face.x - 38 * k, y), Vector2(face.x - 38 * k + length, y)]), Color(icon, icon.a * 0.85), 4.0 * k)


const BLINK_COLOR := Color(0.62, 0.45, 1.0)


## Parpadeo: un rombo hueco que se queda atrás, una estela de puntos y el rombo lleno
## donde reaparece.
func _draw_blink_icon(face: Vector2, k: float, icon: Color) -> void:
	var from := face + Vector2(-22, 10) * k
	var to := face + Vector2(20, -10) * k
	var ghost := PackedVector2Array([from + Vector2(0, -13) * k, from + Vector2(9, 0) * k, from + Vector2(0, 13) * k, from + Vector2(-9, 0) * k, from + Vector2(0, -13) * k])
	UiStyle.icon_line(_batch, ghost, Color(icon, icon.a * 0.6), 4.0 * k)
	for i in 3:
		var at := from.lerp(to, 0.32 + i * 0.16)
		_batch.draw_circle(at, (2.2 + i) * k, Color(icon, icon.a * (0.5 + 0.2 * i)))
	var gem := PackedVector2Array([to + Vector2(0, -20) * k, to + Vector2(13, 0) * k, to + Vector2(0, 20) * k, to + Vector2(-13, 0) * k])
	_batch.draw_colored_polygon(gem, Color(UiStyle.INK, icon.a))
	var inner := PackedVector2Array()
	for p in gem:
		inner.append(to + (p - to) * 0.72)
	_batch.draw_colored_polygon(inner, icon)


## Sólo se redibuja si cambió algo de lo que se pinta (cada redibujado vuelve a
## generar todos los círculos y arcos del botón en la CPU).
var _drawn_state: Array = []


func _redraw_if_changed(state: Array) -> void:
	if state != _drawn_state:
		_drawn_state = state
		queue_redraw()
