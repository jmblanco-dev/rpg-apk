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
	if is_main:
		_batch.draw_arc(center + Vector2(0, 6.0 * _press_anim), r + 5.0, 0.0, TAU, 56, UiStyle.INK, 9.0, true)
		_batch.draw_arc(center + Vector2(0, 6.0 * _press_anim), r + 5.0, 0.0, TAU, 56, UiStyle.GOLD if ready_ else Color(0.6, 0.55, 0.45), 5.0, true)
	UiStyle.round_button(_batch, center, r, color, _press_anim)
	var face := center + Vector2(0, 6.0 * _press_anim)
	var icon_color := Color(1, 1, 1, 1.0 if ready_ else 0.65)
	_draw_icon(face, r, icon_color)
	if cooldown_ratio > 0.0:
		var points := PackedVector2Array([face])
		var steps := 32
		for i in steps + 1:
			var angle := -PI * 0.5 + TAU * cooldown_ratio * float(i) / steps
			points.append(face + Vector2(cos(angle), sin(angle)) * r)
		_batch.draw_colored_polygon(points, Color(UiStyle.INK, 0.5))
		UiStyle.text(_batch, face + Vector2(-40, 11), str(ceili(cooldown_left)), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 80, 9)
	if _ready_flash > 0.0:
		_batch.draw_arc(face, r + 6.0 + 16.0 * (1.0 - _ready_flash), 0.0, TAU, 48, Color(skill.color.lightened(0.4), _ready_flash), 5.0, true)
	if _press_anim > 0.0:
		_batch.draw_arc(face, r + 8.0 + 14.0 * (1.0 - _press_anim), 0.0, TAU, 48, Color(1, 1, 1, _press_anim * 0.8), 5.0, true)
	# Variante (la abre su talento): rombo dorado abajo a la izquierda.
	if skill.is_variant():
		var at := face + Vector2(-r * 0.72, r * 0.72)
		HudArt.diamond(_batch, at, maxf(9.0, r * 0.22))
	# Coste de energía: píldora morada arriba a la derecha.
	if energy_cost > 0.0:
		var pill := Rect2(center + Vector2(-r * 0.45 - 50, -r - 6), Vector2(50, 26))
		_batch.draw_style_box(UiStyle.box(UiStyle.ENERGY if can_afford else Color(0.45, 0.42, 0.55), 13, UiStyle.INK, 3), pill)
		UiStyle.text(_batch, pill.position + Vector2(0, 20), str(roundi(energy_cost)), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, 5)


## Icono de cada habilidad, dibujado con trazos blancos con contorno.
func _draw_icon(c: Vector2, r: float, color: Color) -> void:
	var k := r / 50.0
	match skill.icon:
		WeaponSkill.Icon.SHIELD:
			# Escudo con flecha de carga.
			var shield := PackedVector2Array([c + Vector2(-14, -18) * k, c + Vector2(14, -18) * k, c + Vector2(14, 2) * k, c + Vector2(0, 20) * k, c + Vector2(-14, 2) * k, c + Vector2(-14, -18) * k])
			UiStyle.icon_line(_batch, shield, color, 7.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-30, -6) * k, c + Vector2(-22, -6) * k]), color, 5.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-32, 6) * k, c + Vector2(-22, 6) * k]), color, 5.0 * k)
		WeaponSkill.Icon.QUAKE:
			# Espada clavada hacia abajo y grietas.
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(0, -24) * k, c + Vector2(0, 8) * k]), color, 7.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-10, -14) * k, c + Vector2(10, -14) * k]), color, 6.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-26, 20) * k, c + Vector2(-14, 12) * k, c + Vector2(-6, 18) * k]), color, 5.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(26, 20) * k, c + Vector2(14, 12) * k, c + Vector2(6, 18) * k]), color, 5.0 * k)
		WeaponSkill.Icon.DAGGERS:
			# Dos dagas cruzadas con estela.
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-18, 18) * k, c + Vector2(16, -16) * k]), color, 7.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(18, 18) * k, c + Vector2(-16, -16) * k]), color, 7.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-22, 8) * k, c + Vector2(-10, 20) * k]), color, 5.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(22, 8) * k, c + Vector2(10, 20) * k]), color, 5.0 * k)
		WeaponSkill.Icon.LEAP:
			# Arco de salto y espada que cae.
			_batch.draw_arc(c + Vector2(0, 8) * k, 22.0 * k, PI * 1.05, PI * 1.95, 20, UiStyle.INK, 9.0 * k, true)
			_batch.draw_arc(c + Vector2(0, 8) * k, 22.0 * k, PI * 1.05, PI * 1.95, 20, color, 5.0 * k, true)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(0, -6) * k, c + Vector2(0, 24) * k]), color, 7.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-9, 0) * k, c + Vector2(9, 0) * k]), color, 6.0 * k)
		WeaponSkill.Icon.STORM:
			# Remolino de tres arcos.
			for i in 3:
				var start := TAU * i / 3.0
				_batch.draw_arc(c, (10.0 + i * 7.0) * k, start, start + PI * 1.1, 16, UiStyle.INK, 9.0 * k, true)
				_batch.draw_arc(c, (10.0 + i * 7.0) * k, start, start + PI * 1.1, 16, color, 5.0 * k, true)
		WeaponSkill.Icon.EXECUTE:
			# Daga hacia abajo con tres marcas de corte.
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-4, -24) * k, c + Vector2(-4, 14) * k]), color, 7.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-13, -12) * k, c + Vector2(5, -12) * k]), color, 6.0 * k)
			for i in 3:
				var y := -8.0 + i * 11.0
				UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(8, y) * k, c + Vector2(22, y - 7) * k]), color, 5.0 * k)
		WeaponSkill.Icon.METEOR:
			# Meteoro con estela.
			_batch.draw_circle(c + Vector2(6, 8) * k, 13.0 * k, UiStyle.INK)
			_batch.draw_circle(c + Vector2(6, 8) * k, 9.5 * k, color)
			for i in 3:
				var off := Vector2(-6 + i * 8, -6 - i * 2) * k
				UiStyle.icon_line(_batch, PackedVector2Array([c + off + Vector2(-8, -14) * k, c + off]), color, 5.0 * k)
		WeaponSkill.Icon.NOVA:
			# Copo de escarcha: tres trazos cruzados con puntas.
			for i in 3:
				var dir := Vector2.RIGHT.rotated(PI * i / 3.0)
				UiStyle.icon_line(_batch, PackedVector2Array([c - dir * 22.0 * k, c + dir * 22.0 * k]), color, 6.0 * k)
				for end in [-1.0, 1.0]:
					var tip: Vector2 = c + dir * 14.0 * k * end
					UiStyle.icon_line(_batch, PackedVector2Array([tip + dir.rotated(PI * 0.75 * end) * 7.0 * k, tip, tip + dir.rotated(-PI * 0.75 * end) * 7.0 * k]), color, 4.0 * k)
		WeaponSkill.Icon.DASH:
			# Flecha rápida con líneas de velocidad.
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(4, -14) * k, c + Vector2(20, 0) * k, c + Vector2(4, 14) * k]), color, 7.0 * k)
			for i in 3:
				var y := -10.0 + i * 10.0
				UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-24 + i * 4, y) * k, c + Vector2(8, y) * k]), color, 5.0 * k)
		WeaponSkill.Icon.ARROW:
			# Flecha en diagonal.
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-20, 20) * k, c + Vector2(18, -18) * k]), color, 6.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(4, -18) * k, c + Vector2(18, -18) * k, c + Vector2(18, -4) * k]), color, 6.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-20, 8) * k, c + Vector2(-14, 14) * k, c + Vector2(-8, 20) * k]), color, 5.0 * k)
		WeaponSkill.Icon.BEAM:
			# Orbe pequeño que dispara un rayo.
			_batch.draw_circle(c + Vector2(-16, 0) * k, 11.0 * k, UiStyle.INK)
			_batch.draw_circle(c + Vector2(-16, 0) * k, 7.5 * k, color)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(-4, 0) * k, c + Vector2(26, 0) * k]), color, 8.0 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(2, -10) * k, c + Vector2(24, -10) * k]), color, 3.5 * k)
			UiStyle.icon_line(_batch, PackedVector2Array([c + Vector2(2, 10) * k, c + Vector2(24, 10) * k]), color, 3.5 * k)
		WeaponSkill.Icon.ROAR:
			# Ondas de grito.
			for i in 3:
				var radius := (10.0 + i * 8.0) * k
				_batch.draw_arc(c + Vector2(-14, 0) * k, radius, -0.8, 0.8, 12, UiStyle.INK, 9.0 * k, true)
				_batch.draw_arc(c + Vector2(-14, 0) * k, radius, -0.8, 0.8, 12, color, 5.0 * k, true)
		WeaponSkill.Icon.AURA:
			# Escudo dentro de un anillo.
			_batch.draw_arc(c, 24.0 * k, 0.0, TAU, 32, UiStyle.INK, 9.0 * k, true)
			_batch.draw_arc(c, 24.0 * k, 0.0, TAU, 32, color, 5.0 * k, true)
			var crest := PackedVector2Array([c + Vector2(-10, -12) * k, c + Vector2(10, -12) * k, c + Vector2(10, 2) * k, c + Vector2(0, 13) * k, c + Vector2(-10, 2) * k, c + Vector2(-10, -12) * k])
			UiStyle.icon_line(_batch, crest, color, 6.0 * k)
		_:
			# Orbe con anillo.
			_batch.draw_circle(c, 16.0 * k, UiStyle.INK)
			_batch.draw_circle(c, 12.0 * k, color)
			_batch.draw_arc(c, 24.0 * k, -0.4, PI * 0.9, 24, UiStyle.INK, 9.0 * k, true)
			_batch.draw_arc(c, 24.0 * k, -0.4, PI * 0.9, 24, color, 5.0 * k, true)
			_batch.draw_arc(c, 24.0 * k, PI * 1.1, PI * 1.7, 16, UiStyle.INK, 9.0 * k, true)
			_batch.draw_arc(c, 24.0 * k, PI * 1.1, PI * 1.7, 16, color, 5.0 * k, true)


## Sólo se redibuja si cambió algo de lo que se pinta (cada redibujado vuelve a
## generar todos los círculos y arcos del botón en la CPU).
var _drawn_state: Array = []


func _redraw_if_changed(state: Array) -> void:
	if state != _drawn_state:
		_drawn_state = state
		queue_redraw()
