class_name HudNotice
extends Control
## Aviso lateral (v0.70.0): «Nueva misión», «Fogata descubierta»… Entra deslizándose desde
## el borde derecho bajo el objetivo, se queda un momento y vuelve a salir. Antes estos
## avisos salían centrados arriba, encima del combate.
## Varios seguidos hacen cola: cada uno espera a que salga el anterior.

## v1.0.1: tan ancho como el objetivo, para que formen columna.
const SIZE := Vector2(QuestTracker.WIDTH, 62)
const TEXT_SIZE := 22
const MIN_TEXT_SIZE := 15
const SLIDE := 0.32

var _kicker := ""
var _text := ""
var _color := UiStyle.GOLD
var _age := 0.0
var _duration := 0.0
var _queue: Array[Array] = []
var _batch := CanvasBatch.new(self)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	set_process(false)


## `kicker`: línea pequeña de arriba («NUEVA MISIÓN»); `text`: el nombre.
func show_notice(kicker: String, text: String, color: Color = UiStyle.GOLD, duration: float = 2.6) -> void:
	if is_showing():
		# v0.93.0: varios avisos seguidos del mismo tipo (tres misiones nuevas a la vez) se
		# juntan en uno («Nombre y 2 más») en vez de hacer cola durante medio minuto.
		for queued: Array in _queue:
			if queued[0] == kicker:
				queued[4] = int(queued[4]) + 1
				queued[1] = "%s y %d más" % [queued[5], queued[4]]
				return
		_queue.append([kicker, text, color, duration, 0, text])
		return
	_kicker = kicker
	_text = text
	_color = color
	_duration = duration
	_age = 0.0
	set_process(true)


## v1.2 (Shrines): un aviso que se queda puesto y cambia de texto en su sitio (el reloj de
## un santuario), hasta `release()`. Pasa por delante de la cola.
var _held := false


func hold(kicker: String, text: String, color: Color = UiStyle.GOLD) -> void:
	if not _held:
		_age = 0.0
	_held = true
	_kicker = kicker
	_text = text
	_color = color
	_duration = 1.0e6
	set_process(true)
	queue_redraw()


func release() -> void:
	if not _held:
		return
	_held = false
	_duration = maxf(_age - SLIDE, 0.01)


func is_showing() -> bool:
	return _duration > 0.0 and _age < _duration + SLIDE * 2.0


func get_text() -> String:
	return _text


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if not is_showing():
		_duration = 0.0
		if _queue.is_empty():
			set_process(false)
		else:
			var next: Array = _queue.pop_front()
			show_notice(next[0], next[1], next[2], next[3])


func _draw() -> void:
	_batch.begin()
	if is_showing():
		_draw_notice()
	_batch.flush()


func _draw_notice() -> void:
	# 0 → fuera (a la derecha), 1 → en su sitio.
	var enter := _ease_out(clampf(_age / SLIDE, 0.0, 1.0))
	var leave := _ease_in(clampf((_age - _duration - SLIDE) / SLIDE, 0.0, 1.0))
	var shown := enter * (1.0 - leave)
	var rect := Rect2(Vector2((1.0 - shown) * (SIZE.x + 24.0), 0), SIZE)
	HudArt.plate(_batch, rect, 14, 1.0)
	# Franja del color del aviso en el borde izquierdo y un rombo de remate.
	_batch.draw_rect(Rect2(rect.position + Vector2(8, 10), Vector2(5, SIZE.y - 20)), _color)
	HudArt.diamond(_batch, rect.position + Vector2(10.5, SIZE.y * 0.5), 6.0, _color.lightened(0.3))
	UiStyle.text(_batch, rect.position + Vector2(24, 21), _kicker.to_upper(), 15, _color, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 34, 4)
	UiStyle.text(_batch, rect.position + Vector2(24, 46), _text, _fit(_text), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 34, 6)


## Letra más grande con la que el nombre cabe en una línea.
static func _fit(text: String) -> int:
	var room := SIZE.x - 34.0
	var width := UiStyle.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
	return clampi(int(TEXT_SIZE * room / maxf(width, 1.0)), MIN_TEXT_SIZE, TEXT_SIZE)


static func _ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)


static func _ease_in(t: float) -> float:
	return t * t * t
