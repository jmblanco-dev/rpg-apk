class_name HudBanner
extends Control
## Avisos centrados en la parte alta: textos breves («Sin energía») y la cinta
## de subida de nivel (título grande sobre una cinta oscura con remates dorados).

## Ancho máximo. El HUD lo estrecha para no pisar el botín ni el objetivo (`set_room`).
const WIDTH := 720.0
const HEIGHT := 112.0
const RIBBON_WIDTH := 460.0
const MIN_TITLE_SIZE := 22

var _title: String = ""
var _subtitle: String = ""
var _color: Color = Color.WHITE
var _ribbon: bool = false
var _title_size: int = 34
var _lines := PackedStringArray()
var _line_size: int = 34
var _subtitle_size: int = 18
var _age: float = 0.0
var _duration: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	size = custom_minimum_size
	set_process(false)


## Texto breve, sin cinta.
func show_text(text: String, color: Color = Color.WHITE, duration: float = 1.6, title_size: int = 34) -> void:
	_show(text, "", color, duration, false, title_size)


## Cinta grande (subida de nivel, logros).
func show_ribbon(title: String, subtitle: String = "", color: Color = UiStyle.GOLD, duration: float = 2.2) -> void:
	_show(title, subtitle, color, duration, true, 46)


func set_room(width: float) -> void:
	custom_minimum_size.x = width
	size.x = width
	_fit()


## v1.0.1: ningún aviso se corta. Primero encoge un poco en una línea; si no basta, se parte
## en dos, y sólo entonces encoge más.
func _fit() -> void:
	var room := size.x - (100.0 if _ribbon else 0.0)
	_subtitle_size = UiStyle.fit_size(_subtitle, 18, 13, room)
	var own := maxi(1, _title.split("\n").size())
	for tried: Array in [[int(_title_size * 0.82), own], [MIN_TITLE_SIZE, own if _ribbon else maxi(2, own)]]:
		for candidate in range(_title_size, int(tried[0]) - 1, -1):
			_line_size = candidate
			_lines = UiStyle.wrap(_title, room, candidate)
			if _lines.size() <= int(tried[1]):
				return


func is_showing() -> bool:
	return _age < _duration + 0.4


func get_title() -> String:
	return _title


func _show(title: String, subtitle: String, color: Color, duration: float, ribbon: bool, title_size: int) -> void:
	_title = title
	_subtitle = subtitle
	_color = color
	_ribbon = ribbon
	_title_size = title_size
	_duration = duration
	_age = 0.0
	_fit()
	set_process(true)


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if not is_showing():
		set_process(false)


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	if not is_showing():
		return
	var appear := clampf(_age / 0.25, 0.0, 1.0)
	var alpha := appear * clampf((_duration + 0.4 - _age) / 0.4, 0.0, 1.0)
	var pop := 1.0 + 0.25 * (1.0 - _back_ease(appear))
	var center_x := size.x * 0.5
	if _ribbon:
		var wide := UiStyle.text_width(_subtitle, _subtitle_size)
		for line in _lines:
			wide = maxf(wide, UiStyle.text_width(line, _line_size))
		var ribbon_width := maxf(RIBBON_WIDTH, wide + 40.0) * (0.4 + 0.6 * _back_ease(appear))
		var rect := Rect2(center_x - ribbon_width * 0.5, 4, ribbon_width, 74 if _subtitle != "" else 58)
		HudArt.plate(_batch, rect, 18, alpha, true)
		for side in [-1.0, 1.0]:
			var tip := Vector2(center_x + side * (rect.size.x * 0.5 + 26), rect.get_center().y)
			HudArt.diamond(_batch, tip, 9.0, Color(UiStyle.GOLD, alpha))
	var y := 44.0
	for line in _lines:
		var size_px := int(_line_size * pop)
		UiStyle.text(_batch, Vector2(center_x - UiStyle.text_width(line, size_px) * 0.5, y), line, size_px, Color(_color, alpha), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(6, int(size_px * 0.3)))
		y += _line_size * 1.1
	if _subtitle != "":
		UiStyle.text(_batch, Vector2(0, 70), _subtitle, _subtitle_size, Color(1, 1, 1, alpha), HORIZONTAL_ALIGNMENT_CENTER, size.x, 6)


func _back_ease(t: float) -> float:
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(t - 1.0, 3.0) + c * pow(t - 1.0, 2.0)
