class_name UiBurst
extends Control
## Estallido de interfaz (v0.72.0): un destello, un aro que se abre, rayos y chispas
## que salen desde un punto, y si se pide un texto que sube y se apaga. Para premiar
## una mejora en la forja o una pieza del cofre. Funciona con el juego en pausa y se
## borra solo al acabar.
##
## Uso: `UiBurst.play(pantalla, centro_global, color, "+1 nivel")`.

const TIME := 0.85
const SPARKS := 18

var color := UiStyle.GOLD
var strength := 1.0
var _t := 0.0
var _sparks: Array = []  # [dirección, velocidad, tamaño]


static func play(parent: Control, global_center: Vector2, tint: Color, text: String = "", power: float = 1.0) -> UiBurst:
	var burst := UiBurst.new()
	burst.color = tint
	burst.strength = power
	parent.add_child(burst)
	burst.global_position = global_center
	if not text.is_empty():
		burst._float_text(text)
	return burst


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	for i in SPARKS:
		var angle := TAU * i / SPARKS + randf_range(-0.15, 0.15)
		_sparks.append([Vector2(cos(angle), sin(angle)), randf_range(110.0, 220.0), randf_range(2.5, 5.0)])


func _process(delta: float) -> void:
	_t += delta
	if _t >= TIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / TIME
	var reach := 40.0 + 120.0 * strength
	# Destello del centro: blanco que se apaga deprisa.
	var flash := clampf(1.0 - k * 3.0, 0.0, 1.0)
	if flash > 0.0:
		draw_circle(Vector2.ZERO, 30.0 + 50.0 * k * strength, Color(1, 1, 1, 0.55 * flash))
	# Rayos.
	var rays := 10
	for i in rays:
		var angle := TAU * i / rays + k * 0.6
		var dir := Vector2(cos(angle), sin(angle))
		var inner := 20.0 + reach * 0.3 * k
		var outer := inner + reach * 0.55 * (1.0 - k)
		draw_line(dir * inner, dir * outer, Color(color.lightened(0.3), 0.6 * (1.0 - k)), 3.0, true)
	# Aro que se abre.
	var ring := 18.0 + reach * ease(k, 0.4)
	draw_arc(Vector2.ZERO, ring, 0.0, TAU, 48, Color(color, 0.9 * (1.0 - k)), 6.0 * (1.0 - k) + 1.0, true)
	draw_arc(Vector2.ZERO, ring * 0.82, 0.0, TAU, 48, Color(1, 1, 1, 0.4 * (1.0 - k)), 2.0, true)
	# Chispas con algo de gravedad.
	for spark: Array in _sparks:
		var at: Vector2 = spark[0] * spark[1] * strength * ease(k, 0.5) + Vector2(0, 90.0 * k * k)
		var size: float = spark[2] * (1.0 - k * 0.7)
		HudArt.diamond(self, at, size, Color(color.lightened(0.35), 1.0 - k))


## Texto que sube desde el centro y se desvanece (en su propio nodo, para el contorno).
func _float_text(text: String) -> void:
	var label := UiStyle.make_label(text, 30, color.lightened(0.45), 9)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(320, 0)
	label.position = Vector2(-160, -40)
	label.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(label)
	label.pivot_offset = Vector2(160, 20)
	label.scale = Vector2(0.6, 0.6)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", -110.0, TIME).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.3).set_delay(TIME - 0.3)
