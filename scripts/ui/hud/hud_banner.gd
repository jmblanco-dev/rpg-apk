class_name HudBanner
extends Control
## Avisos centrados en la parte alta: textos breves («Sin energía») y la cinta
## de subida de nivel (título grande sobre una cinta oscura con remates dorados).

const WIDTH := 720.0

var _title: String = ""
var _subtitle: String = ""
var _color: Color = Color.WHITE
var _ribbon: bool = false
var _title_size: int = 34
var _age: float = 0.0
var _duration: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, 130)
	size = custom_minimum_size
	set_process(false)


## Texto breve, sin cinta.
func show_text(text: String, color: Color = Color.WHITE, duration: float = 1.6, title_size: int = 34) -> void:
	_show(text, "", color, duration, false, title_size)


## Cinta grande (subida de nivel, logros).
func show_ribbon(title: String, subtitle: String = "", color: Color = UiStyle.GOLD, duration: float = 2.2) -> void:
	_show(title, subtitle, color, duration, true, 46)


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
	var lines := _title.split("\n")
	if _ribbon:
		var ribbon_width := 460.0 * (0.4 + 0.6 * _back_ease(appear))
		var rect := Rect2(center_x - ribbon_width * 0.5, 22, ribbon_width, 74 if _subtitle != "" else 58)
		HudArt.plate(_batch, rect, 18, alpha, true)
		for side in [-1.0, 1.0]:
			var tip := Vector2(center_x + side * (rect.size.x * 0.5 + 26), rect.get_center().y)
			HudArt.diamond(_batch, tip, 9.0, Color(UiStyle.GOLD, alpha))
	var y := 62.0
	for line in lines:
		var size_px := int(_title_size * pop)
		UiStyle.text(_batch, Vector2(0, y), line, size_px, Color(_color, alpha), HORIZONTAL_ALIGNMENT_CENTER, size.x, maxi(6, int(size_px * 0.3)))
		y += _title_size * 1.1
	if _subtitle != "":
		UiStyle.text(_batch, Vector2(0, 88), _subtitle, 18, Color(1, 1, 1, alpha), HORIZONTAL_ALIGNMENT_CENTER, size.x, 6)


func _back_ease(t: float) -> float:
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(t - 1.0, 3.0) + c * pow(t - 1.0, 2.0)
