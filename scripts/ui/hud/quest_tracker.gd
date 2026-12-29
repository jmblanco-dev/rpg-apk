class_name QuestTracker
extends Control
## Objetivo activo (debajo del minimapa). Tocarlo lo contrae para despejar la
## pantalla. No sabe nada de misiones: quien tenga el objetivo llama a
## `set_objective()` y `set_progress()`; sin objetivo, no se ve.
##
## v0.93.0: en combate se compacta solo (una línea: «OBJETIVO» y el progreso) y vuelve a
## abrirse al calmarse. Un objetivo nuevo se ve entero FRESH_TIME segundos aunque haya
## pelea. Quien sabe si hay combate (el HUD) llama a `update_quiet()`.

signal toggled(collapsed: bool)

const WIDTH := 280.0
const HEADER_HEIGHT := 30.0
const BODY_HEIGHT := 46.0
const COLLAPSED_WIDTH := 150.0
## Objetivos largos: pasan a dos líneas (y encogen hasta MIN_TEXT_SIZE si ni así caben),
## y la placa crece LINE_HEIGHT. Antes se cortaban («Enciende las antorchas en or…»).
const TEXT_SIZE := 17
const MIN_TEXT_SIZE := 14
const LINE_HEIGHT := 21.0

var objective: String = ""
var progress: String = ""
var collapsed: bool = false
## En combate (v0.93.0): se ve compacto salvo un rato tras cambiar de objetivo.
var quiet: bool = false

## Segundos que un objetivo nuevo se ve entero aunque haya combate.
const FRESH_TIME := 4.0
## Tras el combate, lo que tarda en volver a abrirse (s): así no parpadea entre golpes.
const CALM_DELAY := 1.5

var _fresh := 0.0
var _calm := 0.0
var _compact := false

var _pop: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)
	_resize()


func set_objective(text: String, progress_text: String = "") -> void:
	if text != objective:
		_fresh = FRESH_TIME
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
	_resize()
	_pop = 1.0
	set_process(true)


func clear() -> void:
	set_objective("")


## Combate o calma (lo llama el HUD unas veces por segundo con el tiempo pasado).
func update_quiet(in_combat: bool, delta: float) -> void:
	_fresh = maxf(_fresh - delta, 0.0)
	_calm = 0.0 if in_combat else _calm + delta
	quiet = in_combat or (quiet and _calm < CALM_DELAY)
	var compact := quiet and _fresh <= 0.0
	if compact != _compact:
		_compact = compact
		_resize()
		queue_redraw()


## Se ve en una línea: plegado a mano o compacto por el combate.
func is_compact() -> bool:
	return collapsed or _compact


func set_collapsed(value: bool) -> void:
	if value == collapsed:
		return
	collapsed = value
	_resize()
	queue_redraw()
	toggled.emit(collapsed)


## [líneas, tamaño de letra] del objetivo en el ancho que deja el progreso.
func layout_lines() -> Array:
	var font := UiStyle.font()
	var room := _text_room()
	for text_size in range(TEXT_SIZE, MIN_TEXT_SIZE - 1, -1):
		var lines := _wrap(objective, room, text_size, font)
		if lines.size() <= 2:
			return [lines, text_size]
	var last := _wrap(objective, room, MIN_TEXT_SIZE, font)
	return [[last[0], " ".join(last.slice(1))], MIN_TEXT_SIZE]


func _text_room() -> float:
	var progress_width := 0.0
	if progress != "":
		progress_width = UiStyle.font().get_string_size(progress, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 12.0
	return WIDTH - 28.0 - progress_width


static func _wrap(text: String, room: float, text_size: int, font: Font) -> PackedStringArray:
	var lines := PackedStringArray()
	# Un salto de línea en el texto parte ahí (v1.0: el Diario, la cifra arriba y el premio
	# debajo, sin un «·» colgando al final de la primera línea).
	for paragraph in text.split("\n", false):
		var line := ""
		for word in paragraph.split(" ", false):
			var candidate := word if line == "" else line + " " + word
			if line != "" and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x > room:
				lines.append(line)
				line = word
			else:
				line = candidate
		if line != "":
			lines.append(line)
	return lines


func _resize() -> void:
	var extra := 0.0
	var compact := is_compact()
	if not compact and objective != "" and (layout_lines()[0] as Array).size() > 1:
		extra = LINE_HEIGHT
	var compact_width := COLLAPSED_WIDTH
	if compact and progress != "":
		compact_width += UiStyle.font().get_string_size(progress, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 10.0
	var target := Vector2(compact_width if compact else WIDTH, HEADER_HEIGHT + (0.0 if compact else BODY_HEIGHT + extra))
	custom_minimum_size = target
	size = target
	# Alineado a la derecha: crece hacia la izquierda.
	if anchor_left == 1.0:
		offset_left = offset_right - target.x


func _gui_input(event: InputEvent) -> void:
	var tap: bool = UiStyle.is_press(event)
	if tap:
		accept_event()
		set_collapsed(not collapsed)


func _process(delta: float) -> void:
	_pop = maxf(0.0, _pop - delta * 3.0)
	queue_redraw()
	if _pop <= 0.0:
		set_process(false)


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	if objective == "":
		return
	var rect := Rect2(Vector2.ZERO, size)
	HudArt.plate(_batch, rect, 14, 0.95)
	# Cabecera: rombo, «OBJETIVO» y flecha de plegado.
	HudArt.diamond(_batch, Vector2(18, HEADER_HEIGHT * 0.5 + 2), 6.0)
	UiStyle.text(_batch, Vector2(32, 22), "OBJETIVO", 14, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	var arrow_center := Vector2(size.x - 18, HEADER_HEIGHT * 0.5 + 2)
	var compact := is_compact()
	var arrow := PackedVector2Array([arrow_center + Vector2(-6, -3), arrow_center + Vector2(6, -3), arrow_center + Vector2(0, 4)]) if not compact \
		else PackedVector2Array([arrow_center + Vector2(-3, -6), arrow_center + Vector2(4, 0), arrow_center + Vector2(-3, 6)])
	_batch.draw_colored_polygon(arrow, UiStyle.GOLD)
	if compact:
		# Compacto: el progreso sigue a la vista junto a «OBJETIVO».
		if progress != "":
			UiStyle.text(_batch, Vector2(COLLAPSED_WIDTH - 22, 23), progress, int(18 * (1.0 + 0.3 * _pop)), UiStyle.GOLD.lerp(Color.WHITE, _pop), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
		return
	var room := _text_room()
	var progress_width := WIDTH - 28.0 - room
	var layout := layout_lines()
	var lines: Array = layout[0]
	var text_size: int = layout[1]
	var two := lines.size() > 1
	var top := HEADER_HEIGHT + (22.0 if two else 24.0)
	for i in lines.size():
		UiStyle.text(_batch, Vector2(14, top + i * LINE_HEIGHT), lines[i], text_size, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, room, 6)
	if progress != "":
		var scale := 1.0 + 0.35 * _pop
		var size_px := int(22 * scale)
		UiStyle.text(_batch, Vector2(size.x - 14 - progress_width, HEADER_HEIGHT + 26 + (LINE_HEIGHT * 0.5 if two else 0.0)), progress, size_px, UiStyle.GOLD.lerp(Color.WHITE, _pop), HORIZONTAL_ALIGNMENT_RIGHT, progress_width, 7)
