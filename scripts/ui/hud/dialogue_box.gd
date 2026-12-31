class_name DialogueBox
extends Control
## Diálogos con retrato. Dos formas:
## - `play(lines)`: conversación. Pausa el juego, se avanza tocando; abajo, con fondo oscuro.
## - `say(line)`: comentario de Lumo durante el juego. No pausa ni captura toques;
##   arriba, se va solo a los pocos segundos.
## Lo que llega mientras habla alguien se pone en cola; las conversaciones van
## siempre antes que los comentarios (y cortan el que se esté mostrando).
## `hints_pause` (v0.51.0, prólogo): los comentarios también pausan hasta tocarlos,
## para aprender sin recibir golpes mientras se lee.

signal finished
## Alto de los comentarios de Lumo (los que no pausan). Una escena los sube (Cutscene).
var say_top := 236.0
## Empieza o acaba una conversación (v1.0.1): el HUD aparta los controles mientras dura. En
## el prólogo no avisa: ahí se habla justo de esos controles.
signal talk_changed(talking: bool)

const CHARS_PER_SECOND := 48.0
const SAY_SECONDS := 3.8
const TALK_SIZE := Vector2(940, 170)
const SAY_SIZE := Vector2(660, 104)
const PORTRAIT := 54.0

## Cola: [DialogueLine, ¿conversación?]
var _queue: Array = []
var _line: DialogueLine
var _talk: bool = false
var _announced := false
var _shown: float = 0.0
var _timer: float = 0.0
var _paused_by_me: bool = false
## Prólogo: los comentarios de `say` se tratan como conversación (pausan).
var hints_pause: bool = false
var _dim: ColorRect
var _panel: Control
var _name_label: Label
var _text: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.01, 0.06, 0.45)
	_dim.name = "Dim"
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(_on_input)
	add_child(_dim)
	_panel = Control.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_draw_panel)
	add_child(_panel)
	_name_label = UiStyle.make_label("", 20, UiStyle.GOLD, 6)
	_panel.add_child(_name_label)
	_text = UiStyle.make_label("", 20, Color.WHITE, 5)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_text)
	visible = false
	set_process(false)


## Conversación: pausa hasta que se lean todas las frases.
func play(lines: Array[DialogueLine]) -> void:
	if lines.is_empty():
		return
	# Detrás de las conversaciones ya en cola, delante de los comentarios.
	var at := 0
	while at < _queue.size() and _queue[at][1]:
		at += 1
	for line in lines:
		_queue.insert(at, [line, true])
		at += 1
	if _line != null and not _talk:
		# El comentario en pantalla vuelve detrás de la conversación.
		_queue.insert(at, [_line, false])
		_line = null
		_next()
	else:
		_next_if_idle()


## Comentario breve que no detiene el juego (salvo con `hints_pause`: entonces es una
## conversación de una frase).
func say(line: DialogueLine) -> void:
	if hints_pause:
		play([line] as Array[DialogueLine])
		return
	_queue.append([line, false])
	_next_if_idle()


func is_talking() -> bool:
	return _line != null and _talk


func is_busy() -> bool:
	return _line != null


func current_text() -> String:
	return _line.text if _line else ""


## Avanza (como un toque): completa la frase o pasa a la siguiente.
func advance() -> void:
	if _line == null:
		return
	if _shown < _line.text.length():
		_shown = _line.text.length()
		_text.visible_characters = -1
		return
	_next()


func skip_all() -> void:
	_queue.clear()
	_next()


func _next_if_idle() -> void:
	if _line == null:
		_next()


func _announce(talking: bool) -> void:
	if talking != _announced:
		_announced = talking
		talk_changed.emit(talking)


func _next() -> void:
	if _queue.is_empty():
		_line = null
		_announce(false)
		visible = false
		set_process(false)
		if _paused_by_me:
			_paused_by_me = false
			get_tree().paused = false
		finished.emit()
		return
	var entry: Array = _queue.pop_front()
	_line = entry[0]
	_talk = entry[1]
	_announce(_talk and not hints_pause)
	if _talk and not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	elif not _talk and _paused_by_me:
		# Acabó la conversación: los comentarios no detienen el juego.
		_paused_by_me = false
		get_tree().paused = false
	_shown = 0.0
	_timer = 0.0
	_name_label.text = StorySpeakers.display_name(_line.speaker)
	_name_label.add_theme_color_override("font_color", StorySpeakers.color(_line.speaker))
	_text.text = _line.text
	_layout()
	_text.visible_characters = 0
	_dim.visible = _talk
	visible = true
	set_process(true)
	_panel.queue_redraw()


## v1.0.1: el oscurecido cubre la pantalla entera. La caja cuelga de SafeAreaFrame, que deja
## fuera la cámara y un margen; antes se quedaba un marco claro alrededor.
func _cover_screen() -> void:
	var screen := get_global_transform().affine_inverse() * get_viewport_rect()
	_dim.position = screen.position
	_dim.size = screen.size


func _layout() -> void:
	_cover_screen()
	var area := size
	var box := TALK_SIZE if _talk else SAY_SIZE
	box.x = minf(box.x, area.x - 40.0)
	var left := PORTRAIT * 2.0 + 36.0
	var font_size := 21 if _talk else 18
	_text.add_theme_font_size_override("font_size", font_size)
	# El recuadro crece si el texto no cabe (nunca se sale por abajo).
	var width := box.x - left - 24.0
	var font := _text.get_theme_font(&"font")
	var needed := font.get_multiline_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y
	box.y = maxf(box.y, needed + 42.0 + 18.0)
	_panel.size = box
	_panel.position = Vector2((area.x - box.x) * 0.5, area.y - box.y - 24.0 if _talk else say_top)
	_name_label.position = Vector2(left, 12)
	_text.position = Vector2(left, 42)
	_text.size = Vector2(width, box.y - 52.0)


func _process(delta: float) -> void:
	if _line == null:
		return
	if _shown < _line.text.length():
		_shown = minf(_line.text.length(), _shown + delta * CHARS_PER_SECOND)
		_text.visible_characters = int(_shown)
	elif not _talk:
		_timer += delta
		if _timer >= SAY_SECONDS:
			_next()
	_panel.queue_redraw()


func _on_input(event: InputEvent) -> void:
	if _talk and UiStyle.is_press(event):
		accept_event()
		advance()


func _unhandled_input(event: InputEvent) -> void:
	if not is_talking():
		return
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(InputSetup.ATTACK):
		get_viewport().set_input_as_handled()
		advance()


## El panel dibuja en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch: CanvasBatch


func _draw_panel() -> void:
	if _batch == null:
		_batch = CanvasBatch.new(_panel)
	_batch.begin()
	_draw_panel_batched()
	_batch.flush()


func _draw_panel_batched() -> void:
	if _line == null:
		return
	var rect := Rect2(Vector2.ZERO, _panel.size)
	HudArt.plate(_batch, rect, 18, 0.97, _talk)
	var color := StorySpeakers.color(_line.speaker)
	var center := Vector2(PORTRAIT + 16.0, rect.size.y * 0.5)
	var radius := minf(PORTRAIT, rect.size.y * 0.5 - 10.0)
	_batch.draw_circle(center, radius + 4.0, UiStyle.INK)
	if _line.speaker == StorySpeakers.LUMO:
		_draw_lumo(center, radius, color)
	elif _portrait(_line.speaker):
		_batch.draw_texture_rect(_portrait(_line.speaker), Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)
	else:
		_batch.draw_circle(center, radius, color.darkened(0.45))
		_batch.draw_circle(center, radius * 0.8, color.darkened(0.15))
		UiStyle.text(_batch, center + Vector2(-radius, radius * 0.38), StorySpeakers.display_name(_line.speaker).left(1), int(radius * 1.05), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 6)
	# Indicador de «toca para seguir» cuando la frase está completa.
	if _talk and _shown >= _line.text.length():
		var bob := sin(Time.get_ticks_msec() * 0.008) * 3.0
		var tip := Vector2(rect.size.x - 30.0, rect.size.y - 22.0 + bob)
		_batch.draw_colored_polygon(PackedVector2Array([tip + Vector2(-9, -6), tip + Vector2(9, -6), tip + Vector2(0, 5)]), UiStyle.GOLD)


## Cara de quien habla (v1.0.1): sale de su modelo (tools/preview/render_portraits.gd). Sin
## imagen (Noctra, los ecos) sigue la inicial.
static var _portraits: Dictionary = {}


static func _portrait(speaker: StringName) -> Texture2D:
	if not _portraits.has(speaker):
		var path := "res://assets/icons/portraits/%s.png" % speaker
		_portraits[speaker] = load(path) if ResourceLoader.exists(path) else null
	return _portraits[speaker]


## Lumo: una chispa redonda con halo y ojitos.
func _draw_lumo(center: Vector2, radius: float, color: Color) -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	_batch.draw_circle(center, radius, Color(0.12, 0.1, 0.24))
	for i in 4:
		_batch.draw_circle(center, radius * (0.95 - i * 0.14), Color(color, 0.12 + 0.08 * pulse))
	_batch.draw_circle(center, radius * 0.48, color.lightened(0.35))
	_batch.draw_circle(center, radius * 0.36, Color(1.0, 0.98, 0.88))
	for side: float in [-1.0, 1.0]:
		_batch.draw_circle(center + Vector2(side * radius * 0.15, -radius * 0.03), radius * 0.065, UiStyle.INK)
