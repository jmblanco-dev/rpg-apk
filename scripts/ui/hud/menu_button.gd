class_name HudMenuButton
extends Control
## Botón redondo del menú del juego (arriba a la derecha, junto al minimapa).

signal pressed

const RADIUS := 27.0

var _press_anim: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2.ONE * (RADIUS * 2.0 + 14.0)
	size = custom_minimum_size
	set_process(false)


func _gui_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if tap:
		accept_event()
		_press_anim = 1.0
		set_process(true)
		pressed.emit()


func _process(delta: float) -> void:
	_press_anim = maxf(0.0, _press_anim - delta * 5.0)
	queue_redraw()
	if _press_anim <= 0.0:
		set_process(false)


func _draw() -> void:
	var center := size * 0.5
	UiStyle.round_button(self, center, RADIUS, Color(0.36, 0.3, 0.52), _press_anim)
	var face := center + Vector2(0, 6.0 * _press_anim)
	draw_arc(face, RADIUS + 2.0, 0.0, TAU, 40, HudArt.GOLD_DARK, 3.0, true)
	for i in 3:
		var y := face.y + (i - 1) * 9.0
		UiStyle.icon_line(self, PackedVector2Array([Vector2(face.x - 11, y), Vector2(face.x + 11, y)]), Color.WHITE, 4.0)
