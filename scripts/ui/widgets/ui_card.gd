class_name UiCard
extends MarginContainer
## Contenedor con aspecto de tarjeta (UiStyle.card). Sus hijos se colocan
## dentro con un margen. Si `pressable`, se comporta como un botón grande.

signal pressed

const ORNATE_SIDE := 12

@export var color := Color(0.19, 0.16, 0.32):
	set(value):
		color = value
		queue_redraw()
@export var accent := Color.TRANSPARENT:
	set(value):
		accent = value
		queue_redraw()
@export var radius: int = 20
@export var padding: int = 16:
	set(value):
		padding = value
		_apply_padding()
## Marco de grimorio (UiStyle.ornate_frame) en vez de tarjeta: para ventanas enteras.
@export var ornate: bool = false:
	set(value):
		ornate = value
		_apply_padding()
		queue_redraw()
@export var pressable: bool = false:
	set(value):
		pressable = value
		mouse_filter = Control.MOUSE_FILTER_STOP if value else Control.MOUSE_FILTER_PASS
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if value else Control.CURSOR_ARROW

var _down: bool = false
var _hover: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_apply_padding()
	mouse_entered.connect(func() -> void:
		_hover = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_hover = false
		_down = false
		queue_redraw())


func _apply_padding() -> void:
	# v1.0.1: el marco dorado y sus esquinas se meten hacia dentro; sin este margen, el
	# título y los paneles los pisaban.
	var side := padding + (ORNATE_SIDE if ornate else 0)
	add_theme_constant_override("margin_left", side)
	add_theme_constant_override("margin_right", side)
	add_theme_constant_override("margin_top", padding + 2)
	add_theme_constant_override("margin_bottom", padding + 3)


func _draw() -> void:
	if ornate:
		UiStyle.ornate_frame(self, Rect2(Vector2.ZERO, size), color, radius)
		return
	var fill := color.lightened(0.06) if pressable and _hover and not _down else color
	UiStyle.card(self, Rect2(Vector2.ZERO, size), fill, radius, accent, pressable and _down)


func _gui_input(event: InputEvent) -> void:
	if UiStyle.is_emulated(event):
		return
	if not pressable:
		return
	var is_press: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch
	if not is_press:
		return
	if event.pressed:
		_down = true
	elif _down:
		_down = false
		pressed.emit()
	queue_redraw()
	accept_event()
