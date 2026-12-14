class_name PerfMonitor
extends Control
## Panel de rendimiento para probar en el móvil. Se abre/cierra con una pulsación
## larga en el contador de bajas.
##
## Mide el tiempo real entre fotogramas (no el delta del juego, que el hitstop
## ralentiza) y apunta cada tirón (> HITCH_MS) junto con el último evento del
## juego registrado con PerfMonitor.mark() (golpe, muerte, esquiva…): así se ve
## qué lo provoca.

const HITCH_MS := 40.0
const HISTORY := 120
const LOG_SIZE := 5
## Un evento "explica" un tirón si ocurrió como mucho este tiempo antes.
const MARK_WINDOW_MS := 250

static var enabled := false
static var _last_mark := &""
static var _last_mark_at := 0

var _frames: PackedFloat32Array = []
var _last_tick := 0
var _hitches := 0
var _log: Array[String] = []
var _label: Label
var _elapsed := 0.0


## Anota un evento del juego (barato: sólo guarda nombre e instante).
static func mark(tag: StringName) -> void:
	_last_mark = tag
	_last_mark_at = Time.get_ticks_msec()


## El último evento si fue hace poco (dentro de un fotograma de `frame_ms`), o «?».
static func recent_mark(frame_ms: int) -> StringName:
	if _last_mark != &"" and Time.get_ticks_msec() - _last_mark_at <= MARK_WINDOW_MS + frame_ms:
		return _last_mark
	return &"?"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(24, 150)
	size = Vector2(300, 250)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_constant_override("outline_size", 5)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.position = Vector2(8, 66)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_frames.resize(HISTORY)
	_frames.fill(16.7)
	visible = enabled
	_last_tick = Time.get_ticks_usec()


func toggle() -> void:
	enabled = not enabled
	visible = enabled
	_hitches = 0
	_log.clear()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last_tick) / 1000.0
	_last_tick = now
	if not visible:
		return
	_frames.remove_at(0)
	_frames.append(ms)
	_elapsed += ms / 1000.0
	if ms > HITCH_MS:
		_hitches += 1
		var cause := "?"
		if Time.get_ticks_msec() - _last_mark_at <= MARK_WINDOW_MS + int(ms):
			cause = String(_last_mark)
		_log.push_front("%4.0f ms  %s  (%.0f s)" % [ms, cause, _elapsed])
		if _log.size() > LOG_SIZE:
			_log.pop_back()
	var worst := 0.0
	for value in _frames:
		worst = maxf(worst, value)
	_label.text = "%d FPS   peor %.0f ms\ntirones: %d   draw calls: %d\nobjetos: %d\n%s" % [
		Engine.get_frames_per_second(), worst, _hitches,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"\n".join(_log)]
	queue_redraw()


func _draw() -> void:
	var graph := Rect2(0, 0, size.x, 60)
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0, 0, 0, 0.45))
	var step := graph.size.x / HISTORY
	var scale := graph.size.y / 50.0
	# Línea de 16,7 ms (60 FPS) y de 33 ms (30 FPS).
	for target: float in [16.7, 33.3]:
		var y := graph.end.y - target * scale
		draw_line(Vector2(0, y), Vector2(graph.size.x, y), Color(1, 1, 1, 0.25))
	for i in HISTORY:
		var ms: float = _frames[i]
		var color := Color(0.4, 0.95, 0.4) if ms < 20.0 else (Color(1, 0.85, 0.3) if ms < HITCH_MS else Color(1, 0.3, 0.3))
		var h := minf(ms * scale, graph.size.y)
		draw_rect(Rect2(i * step, graph.end.y - h, maxf(step - 0.5, 1.0), h), color)
