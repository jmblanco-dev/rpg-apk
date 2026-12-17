class_name SceneTransition
extends CanvasLayer
## Cortina de carga entre escenas (v0.64.0): «Entrando en la cueva…», «Entrando al
## mundo…». Antes, al cambiar de lugar, la pantalla fundía a un color liso y se quedaba
## así mientras se construía la escena nueva (2–3 s en el bosque), sin decir nada.
##
## Cuelga de la raíz del árbol (no de la escena), así que sigue ahí cuando la escena se
## recarga o se cambia. Quien cambia de escena llama a `cover` (y espera a que se vea);
## la escena nueva llama a `reveal` cuando ya está montada. Si nadie la quita, se va
## sola a los MAX_TIME segundos: nunca deja la pantalla tapada.
##
## Mientras la escena se construye el juego no dibuja: la cortina se queda quieta en su
## último fotograma (con el texto ya puesto), y vuelve a moverse al acabar.

const INK := Color(0.07, 0.05, 0.12)
const GOLD := Color(1.0, 0.8, 0.32)
const GOLD_LIGHT := Color(1.0, 0.95, 0.78)
const TEXT_SOFT := Color(0.78, 0.74, 0.88)
## Vida, Sol, Hielo, Fuego, Viento y Equilibrio (los de la pantalla de carga).
const GEM_COLORS := [
	Color(0.37, 0.89, 0.54), Color(1.0, 0.82, 0.4), Color(0.61, 0.9, 1.0),
	Color(1.0, 0.48, 0.35), Color(0.88, 0.98, 1.0), Color(0.7, 0.55, 1.0),
]
## Consejos que salen debajo cuando nadie pone otro texto.
const TIPS := [
	"Descansa en las fogatas para recuperar la vida y el maná.",
	"Las pociones se rellenan en la botica de Bram.",
	"Rodar te hace invulnerable un instante.",
	"Cada arma tiene su propia serie de golpes: no dejes de atacar.",
	"Los atajos del bosque se abren desde el otro lado.",
	"El cántaro de savia hace crecer las raíces de los semilleros.",
	"Mejora tus armas en la forja con los materiales del botín.",
]
const FADE_IN := 0.35
const FADE_OUT := 0.45
const MAX_TIME := 15.0
## Lo que se tarda en quitar la cortina tras montarse la escena (que se compilen
## sombreadores y se asiente la cámara bajo la cortina).
const SETTLE_FRAMES := 4

static var _current: SceneTransition

var title := ""
var subtitle := ""
var _alpha := 0.0
var _time := 0.0
var _canvas: Control
var _tween: Tween


## Tapa la pantalla con `title` (y `subtitle` debajo) y vuelve cuando ya se ve del todo.
static func cover(tree: SceneTree, title_: String, subtitle_: String = "") -> void:
	var curtain := _current
	if curtain == null or not is_instance_valid(curtain):
		curtain = SceneTransition.new()
		curtain.name = "SceneTransition"
		tree.root.add_child(curtain)
		_current = curtain
	curtain.title = title_
	curtain.subtitle = subtitle_ if subtitle_ != "" else "Consejo: " + String(TIPS.pick_random())
	curtain._time = 0.0
	await curtain._fade_to(1.0, FADE_IN)
	# Dos fotogramas con la cortina entera, para que se dibuje antes de que la carga
	# bloquee el juego.
	await tree.process_frame
	await tree.process_frame


## ¿Hay una cortina puesta? (para los tests y para no tapar dos veces).
static func is_covering() -> bool:
	return _current != null and is_instance_valid(_current) and _current._alpha > 0.0


## La escena nueva ya está: se quita la cortina (tras asentarse unos fotogramas).
static func reveal(tree: SceneTree) -> void:
	if _current == null or not is_instance_valid(_current):
		return
	var curtain := _current
	for i in SETTLE_FRAMES:
		await tree.process_frame
	if not is_instance_valid(curtain):
		return
	await curtain._fade_to(0.0, FADE_OUT)
	if is_instance_valid(curtain) and curtain._alpha <= 0.0:
		if _current == curtain:
			_current = null
		curtain.queue_free()


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Mientras tapa, se queda con los toques (que no se pulse nada a ciegas).
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_curtain)
	add_child(_canvas)


func _process(delta: float) -> void:
	_time += delta
	if _time > MAX_TIME and _alpha > 0.0 and (_tween == null or not _tween.is_running()):
		_time = 0.0
		_fade_to(0.0, FADE_OUT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP if _alpha > 0.5 else Control.MOUSE_FILTER_IGNORE
	_canvas.queue_redraw()


func _fade_to(target: float, seconds: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(self, "_alpha", target, seconds * absf(target - _alpha))
	await _tween.finished


func _draw_curtain() -> void:
	if _alpha <= 0.0:
		return
	var size := _canvas.size
	var a := _alpha
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(INK, a))
	# Un halo suave detrás del texto.
	var center := size * Vector2(0.5, 0.46)
	for k in 12:
		var radius := size.y * (0.1 + k * 0.04)
		_canvas.draw_circle(center, radius, Color(0.32, 0.22, 0.5, 0.03 * a))
	var font := UiStyle.font()
	var title_size := int(clampf(size.y * 0.06, 26.0, 64.0))
	# Puntos que van y vienen (el ancho se mide sin ellos: el texto no baila).
	var dots := ".".repeat(1 + int(_time * 2.5) % 3)
	var text := title + dots
	var width := font.get_string_size(title + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var at := Vector2(center.x - width * 0.5, center.y)
	_canvas.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, 8, Color(INK, a))
	_canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, Color(GOLD_LIGHT, a))
	if subtitle != "":
		var sub_size := int(title_size * 0.5)
		var sub_width := font.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size).x
		_canvas.draw_string(font, Vector2(center.x - sub_width * 0.5, center.y + title_size * 0.95), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size, Color(TEXT_SOFT, a))
	# Los seis cristales: se encienden uno tras otro, en bucle.
	var row_y := center.y + title_size * (1.9 if subtitle != "" else 1.3)
	var gap := title_size * 0.85
	for i in GEM_COLORS.size():
		var gem_at := Vector2(center.x + (i - 2.5) * gap, row_y)
		var phase := fposmod(_time * 1.6 - i * 0.35, 2.1)
		var glow := clampf(1.0 - absf(phase - 0.5) * 1.6, 0.0, 1.0)
		var r := title_size * (0.17 + 0.07 * glow)
		var color: Color = GEM_COLORS[i]
		_canvas.draw_circle(gem_at, r * 2.2, Color(color, 0.18 * glow * a))
		_draw_gem(gem_at, r, Color(color.lerp(Color.WHITE, 0.25 * glow), (0.45 + 0.55 * glow) * a))


func _draw_gem(at: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array([at + Vector2(0, -r * 1.4), at + Vector2(r, 0), at + Vector2(0, r * 1.4), at + Vector2(-r, 0)])
	_canvas.draw_colored_polygon(points, color)
	_canvas.draw_polyline(points + PackedVector2Array([points[0]]), Color(INK, color.a), 2.0, true)
