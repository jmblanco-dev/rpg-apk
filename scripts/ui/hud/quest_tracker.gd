class_name QuestTracker
extends Control
## Objetivo activo (debajo del minimapa). Tocarlo lo contrae para despejar la
## pantalla. No sabe nada de misiones: quien tenga el objetivo llama a
## `set_objective()` y `set_progress()`; sin objetivo, no se ve.

signal toggled(collapsed: bool)

const WIDTH := 280.0
const HEADER_HEIGHT := 30.0
const BODY_HEIGHT := 46.0
const COLLAPSED_WIDTH := 150.0

var objective: String = ""
var progress: String = ""
var collapsed: bool = false

var _pop: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)
	_resize()


func set_objective(text: String, progress_text: String = "") -> void:
	objective = text
	progress = progress_text
	visible = text != ""
	_resize()
	queue_redraw()


## Cambia sólo el progreso («3 / 10», «12»…) con un pequeño salto.
func set_progress(progress_text: String) -> void:
	if progress_text == progress:
		return
	progress = progress_text
	_pop = 1.0
	set_process(true)


func clear() -> void:
	set_objective("")


func set_collapsed(value: bool) -> void:
	if value == collapsed:
		return
	collapsed = value
	_resize()
	queue_redraw()
	toggled.emit(collapsed)


func _resize() -> void:
	var target := Vector2(COLLAPSED_WIDTH if collapsed else WIDTH, HEADER_HEIGHT + (0.0 if collapsed else BODY_HEIGHT))
	custom_minimum_size = target
	size = target
	# Alineado a la derecha: crece hacia la izquierda.
	if anchor_left == 1.0:
		offset_left = offset_right - target.x


func _gui_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if tap:
		accept_event()
		set_collapsed(not collapsed)


func _process(delta: float) -> void:
	_pop = maxf(0.0, _pop - delta * 3.0)
	queue_redraw()
	if _pop <= 0.0:
		set_process(false)


func _draw() -> void:
	if objective == "":
		return
	var rect := Rect2(Vector2.ZERO, size)
	HudArt.plate(self, rect, 14, 0.95)
	# Cabecera: rombo, «OBJETIVO» y flecha de plegado.
	HudArt.diamond(self, Vector2(18, HEADER_HEIGHT * 0.5 + 2), 6.0)
	UiStyle.text(self, Vector2(32, 22), "OBJETIVO", 14, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	var arrow_center := Vector2(size.x - 18, HEADER_HEIGHT * 0.5 + 2)
	var arrow := PackedVector2Array([arrow_center + Vector2(-6, -3), arrow_center + Vector2(6, -3), arrow_center + Vector2(0, 4)]) if not collapsed \
		else PackedVector2Array([arrow_center + Vector2(-3, -6), arrow_center + Vector2(4, 0), arrow_center + Vector2(-3, 6)])
	draw_colored_polygon(arrow, UiStyle.GOLD)
	if collapsed:
		return
	var font := UiStyle.font()
	var body_width := size.x - 28.0
	var progress_width := 0.0
	if progress != "":
		progress_width = font.get_string_size(progress, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 12.0
	UiStyle.text(self, Vector2(14, HEADER_HEIGHT + 24), objective, 17, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, body_width - progress_width, 6)
	if progress != "":
		var scale := 1.0 + 0.35 * _pop
		var size_px := int(22 * scale)
		UiStyle.text(self, Vector2(size.x - 14 - progress_width, HEADER_HEIGHT + 26), progress, size_px, UiStyle.GOLD.lerp(Color.WHITE, _pop), HORIZONTAL_ALIGNMENT_RIGHT, progress_width, 7)
