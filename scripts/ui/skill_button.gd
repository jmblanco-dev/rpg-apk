class_name SkillButton
extends Control
## Botón táctil de una habilidad del arma, alrededor del botón de ataque:
## la secundaria y, a su derecha, la principal (con aro dorado).
## Muestra el icono y el color de la habilidad, el enfriamiento (sector y
## segundos) y el coste de energía. Igual que DodgeButton, gestiona su propio
## índice de toque para funcionar a la vez que el joystick.

signal pressed

@export var radius: float = 46.0
## Desplazamiento respecto al centro del botón de ataque.
@export var offset_from_anchor: Vector2 = Vector2(-109.0, -150.0)
@export var touch_scale: float = 1.3

## Habilidad principal: aro dorado y algo más grande.
@export var is_main: bool = false

var anchor: AttackButton
var skill: WeaponSkill
var cooldown_ratio: float = 0.0
var cooldown_left: float = 0.0
var can_afford: bool = true
var energy_cost: float = 0.0

var _touch_index: int = -1
var _press_anim: float = 0.0
var _deny_anim: float = 0.0
var _ready_flash: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func get_center() -> Vector2:
	var base := anchor.get_center() if anchor else size - Vector2(128, 124)
	return base + offset_from_anchor


func flash_denied() -> void:
	_deny_anim = 1.0


## Destello al terminar el enfriamiento.
func flash_ready() -> void:
	_ready_flash = 1.0


func _input(event: InputEvent) -> void:
	if not visible or skill == null or not event is InputEventScreenTouch:
		return
	# Posición del toque en coordenadas del botón (el marco de zona segura no empieza en 0, 0).
	var touch := make_input_local(event) as InputEventScreenTouch
	# Su «levantar dedo» se perdió (llegó en pausa): un toque nuevo con ese índice vale.
	if touch.pressed and touch.index == _touch_index:
		_touch_index = -1
	if touch.pressed and _touch_index == -1 and touch.position.distance_to(get_center()) <= radius * touch_scale:
		_touch_index = touch.index
		_press_anim = 1.0
		pressed.emit()
		get_viewport().set_input_as_handled()
	elif not touch.pressed and touch.index == _touch_index:
		_touch_index = -1


func _process(delta: float) -> void:
	_press_anim = maxf(0.0, _press_anim - delta * 5.0)
	_deny_anim = maxf(0.0, _deny_anim - delta * 3.0)
	_ready_flash = maxf(0.0, _ready_flash - delta * 2.5)
	_redraw_if_changed([skill, snappedf(_press_anim, 0.002), snappedf(_deny_anim, 0.002), snappedf(_ready_flash, 0.002), snappedf(cooldown_ratio, 0.002), ceili(cooldown_left), can_afford, energy_cost, visible, size, position])


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	if skill == null:
		return
	var center := get_center()
	var r := radius * (1.0 - 0.06 * _press_anim)
	var ready_ := cooldown_ratio <= 0.0 and can_afford
	var color := skill.color if ready_ else Color(0.55, 0.58, 0.68)
	if _deny_anim > 0.0:
		color = color.lerp(UiStyle.HP_LOW, _deny_anim)
	var face := center + Vector2(0, 6.0 * _press_anim)
	if is_main:
		# Engaste dorado con cuatro remaches: la habilidad fuerte.
		var bezel := UiStyle.GOLD if ready_ else Color(0.6, 0.55, 0.45)
		_batch.draw_arc(face, r + 6.0, 0.0, TAU, 56, UiStyle.INK, 11.0, true)
		_batch.draw_arc(face, r + 6.0, 0.0, TAU, 56, bezel.darkened(0.25), 7.0, true)
		_batch.draw_arc(face, r + 7.0, PI, TAU, 28, bezel.lightened(0.25), 3.0, true)
		for i in 4:
			var at := face + Vector2.from_angle(PI * 0.25 + PI * 0.5 * i) * (r + 6.0)
			_batch.draw_circle(at, 6.0, UiStyle.INK)
			_batch.draw_circle(at, 3.6, bezel.lightened(0.35))
	UiStyle.round_button(_batch, center, r, color, _press_anim)
	SkillIcons.draw(_batch, skill, face - Vector2(0, r * 0.07), r * 1.12, 1.0 if ready_ else 0.6)
	if cooldown_ratio > 0.0:
		# Enfriamiento: la cara se apaga, un aro claro se va cerrando y los segundos en medio.
		_batch.draw_circle(face - Vector2(0, r * 0.1), r * 0.93, Color(UiStyle.INK, 0.58))
		_batch.draw_arc(face - Vector2(0, r * 0.1), r * 0.84, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - cooldown_ratio), 40, Color(skill.color.lightened(0.45), 0.95), maxf(4.0, r * 0.11), true)
		UiStyle.text(_batch, face + Vector2(-40, 8), str(ceili(cooldown_left)), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 80, 9)
	if _ready_flash > 0.0:
		_batch.draw_arc(face, r + 6.0 + 16.0 * (1.0 - _ready_flash), 0.0, TAU, 48, Color(skill.color.lightened(0.4), _ready_flash), 5.0, true)
	if _press_anim > 0.0:
		_batch.draw_arc(face, r + 8.0 + 14.0 * (1.0 - _press_anim), 0.0, TAU, 48, Color(1, 1, 1, _press_anim * 0.8), 5.0, true)
	# Variante (la abre su talento): rombo dorado abajo a la izquierda.
	if skill.is_variant():
		var at := face + Vector2(-r * 0.72, r * 0.72)
		HudArt.diamond(_batch, at, maxf(9.0, r * 0.22))
	# Coste de energía: chapa oscura con el número en el color de la energía.
	if energy_cost > 0.0:
		var pill := Rect2(center + Vector2(-r * 0.5 - 46, -r - 4), Vector2(46, 24))
		var ink := UiStyle.ENERGY.lightened(0.25) if can_afford else Color(0.6, 0.58, 0.68)
		_batch.draw_style_box(UiStyle.box(Color(0.13, 0.1, 0.22), 12, ink.darkened(0.15), 2), pill)
		UiStyle.text(_batch, pill.position + Vector2(0, 18), str(roundi(energy_cost)), 15, ink, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, 4)


## Sólo se redibuja si cambió algo de lo que se pinta (cada redibujado vuelve a
## generar todos los círculos y arcos del botón en la CPU).
var _drawn_state: Array = []


func _redraw_if_changed(state: Array) -> void:
	if state != _drawn_state:
		_drawn_state = state
		queue_redraw()
