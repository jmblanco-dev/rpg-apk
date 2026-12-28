class_name ItemTile
extends Control
## Casilla de objeto: marco del color de su calidad y su dibujo. Sirve para la
## mochila y para las ranuras del héroe (vacía, muestra la silueta de la ranura).

signal pressed

var item: GearItem:
	set(value):
		item = value
		queue_redraw()
## Ranura que representa si es una casilla de equipo (-1 en la mochila).
var slot: int = -1
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()
## Texto pequeño bajo el dibujo (nombre de la ranura).
var caption: String = ""
## Etiqueta en la esquina superior («PUESTO», «USAR»…) y su color.
var badge: String = "":
	set(value):
		badge = value
		queue_redraw()
var badge_color: Color = UiStyle.GOLD
## Opacidad de la silueta de la ranura cuando la casilla está vacía.
var silhouette_alpha: float = 0.18
## Contorno extra (p. ej. las piezas que sirven para fusionar). Transparente = ninguno.
var highlight: Color = Color.TRANSPARENT:
	set(value):
		highlight = value
		queue_redraw()
var _down: bool = false
var _press_at := Vector2.ZERO

## v0.83.0: un toque sólo cuenta si el dedo apenas se movió. Si se arrastra más de esto, es
## para desplazar la lista: la pieza no se selecciona.
const TAP_SLOP := 14.0


func _init() -> void:
	# PASS: el arrastre también llega al ScrollContainer de la bolsa y la desplaza.
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = true
			_press_at = event.global_position
		elif _down:
			_down = false
			if event.global_position.distance_to(_press_at) <= TAP_SLOP:
				Sfx.play(Sfx.UI_TAP)
				pressed.emit()
		queue_redraw()
	elif event is InputEventMouseMotion and _down:
		if event.global_position.distance_to(_press_at) > TAP_SLOP:
			_down = false
			queue_redraw()
	elif event is InputEventScreenTouch and not event.pressed and _down:
		_down = false
		queue_redraw()


func _notification(what: int) -> void:
	# Si la lista se desplaza bajo el dedo, el ratón sale de la pieza: ya no es un toque.
	if what == NOTIFICATION_MOUSE_EXIT and _down:
		_down = false
		queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if highlight.a > 0.0:
		draw_style_box(UiStyle.box(Color.TRANSPARENT, 19, highlight, 4), rect.grow(3))
	var grade_color := item.color() if item else Color(0.42, 0.4, 0.55)
	var fill := Color(0.1, 0.08, 0.17) if item == null else grade_color.darkened(0.72).lerp(Color(0.14, 0.11, 0.24), 0.4)
	UiStyle.card(self, rect, fill, 16, UiStyle.GOLD if selected else (grade_color if item else Color.TRANSPARENT), _down)
	var center := Vector2(rect.size.x * 0.5, rect.size.y * (0.44 if caption != "" else 0.5))
	var k := minf(rect.size.x, rect.size.y) / 84.0
	if item:
		_draw_grade_frame(rect, center, k, grade_color)
		ItemIcon.draw(self, item, center, k)
		if item.quality > WeaponQuality.Grade.COMMON:
			for i in item.quality:
				draw_circle(Vector2(12 + i * 9, 14), 3.2, grade_color.lightened(0.2))
	elif slot >= 0:
		draw_glyph(self, slot, -1, center, k, Color(1, 1, 1, silhouette_alpha))
	if item and item.locked:
		# Candado: el jugador la guarda (no se vende ni se gasta en la forja).
		var lock_at := Vector2(14.0, 33.0) * k
		draw_circle(lock_at, 10.5 * k, UiStyle.INK)
		draw_circle(lock_at, 8.5 * k, Color(0.24, 0.19, 0.12))
		UiIcons.padlock(self, lock_at + Vector2(0, 1.0) * k, 4.6 * k, UiStyle.GOLD)
	if caption != "":
		UiStyle.text(self, Vector2(0, rect.size.y - 10), caption, 13, Color(0.82, 0.8, 0.94) if item else Color(0.6, 0.58, 0.72), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 4)
	if badge != "":
		var font := UiStyle.font()
		var text_width := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var pill := Rect2(Vector2(rect.size.x - text_width - 14, -6), Vector2(text_width + 12, 18))
		draw_style_box(UiStyle.box(badge_color, 9, UiStyle.INK, 2), pill)
		draw_string(font, pill.position + Vector2(6, 13.5), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiStyle.INK)


## Marco según la calidad (v0.70.0): halo del color de la calidad detrás del dibujo desde
## rara, rombos en las esquinas desde épica y un filete interior desde legendaria.
func _draw_grade_frame(rect: Rect2, center: Vector2, k: float, grade_color: Color) -> void:
	if item.quality >= WeaponQuality.Grade.RARE:
		for i in 4:
			draw_circle(center, (34.0 - i * 7.0) * k, Color(grade_color, 0.08))
	if item.quality >= WeaponQuality.Grade.EPIC:
		var inset := 10.0 * k
		var tip := grade_color.lightened(0.35)
		for corner: Vector2 in [Vector2(rect.size.x - inset, inset + 5.0), Vector2(inset, rect.size.y - inset), Vector2(rect.size.x - inset, rect.size.y - inset)]:
			HudArt.diamond(self, corner, 4.5 * k, tip)
	if item.quality >= WeaponQuality.Grade.LEGENDARY:
		draw_style_box(UiStyle.box(Color.TRANSPARENT, 11, Color(grade_color.lightened(0.3), 0.7), 2), Rect2(rect.position + Vector2(7, 12), rect.size - Vector2(14, 19)))


## Dibujo de un objeto por ranura (las armas, por estilo). `k` = escala (1 ≈ 84 px de casilla).
static func draw_glyph(canvas, gear_slot: int, weapon_style: int, c: Vector2, k: float, color: Color) -> void:
	var ink := Color(UiStyle.INK, color.a)
	match gear_slot:
		GearSlot.Slot.WEAPON:
			UiIcons.weapon_glyph(canvas, (weapon_style if weapon_style >= 0 else WeaponData.Style.SWORD_SHIELD) as WeaponData.Style, c, 0.95 * k, color)
		GearSlot.Slot.HEAD:
			var dome := PackedVector2Array()
			for i in 13:
				var angle := PI + PI * i / 12.0
				dome.append(c + Vector2(cos(angle) * 20, sin(angle) * 19 + 4) * k)
			dome.append(c + Vector2(24, 8) * k)
			dome.append(c + Vector2(-24, 8) * k)
			canvas.draw_colored_polygon(dome, color)
			canvas.draw_polyline(dome + PackedVector2Array([dome[0]]), ink, 3.0 * k)
			canvas.draw_line(c + Vector2(0, -15) * k, c + Vector2(0, 4) * k, ink, 3.0 * k)
		GearSlot.Slot.CHEST:
			var shirt := PackedVector2Array([
				c + Vector2(-8, -18) * k, c + Vector2(8, -18) * k, c + Vector2(22, -10) * k, c + Vector2(18, 0) * k,
				c + Vector2(12, -3) * k, c + Vector2(13, 20) * k, c + Vector2(-13, 20) * k, c + Vector2(-12, -3) * k,
				c + Vector2(-18, 0) * k, c + Vector2(-22, -10) * k])
			canvas.draw_colored_polygon(shirt, color)
			canvas.draw_polyline(shirt + PackedVector2Array([shirt[0]]), ink, 3.0 * k)
			canvas.draw_line(c + Vector2(-6, -18) * k, c + Vector2(0, -10) * k, ink, 2.5 * k)
			canvas.draw_line(c + Vector2(6, -18) * k, c + Vector2(0, -10) * k, ink, 2.5 * k)
		GearSlot.Slot.FEET:
			for side in [-1.0, 1.0]:
				var o := c + Vector2(side * 10 - 2, 0) * k
				var boot := PackedVector2Array([
					o + Vector2(-6, -18) * k, o + Vector2(6, -18) * k, o + Vector2(6, 8) * k,
					o + Vector2(16, 12) * k, o + Vector2(16, 19) * k, o + Vector2(-6, 19) * k])
				canvas.draw_colored_polygon(boot, color)
				canvas.draw_polyline(boot + PackedVector2Array([boot[0]]), ink, 3.0 * k)
		GearSlot.Slot.RING:
			canvas.draw_arc(c + Vector2(0, 6) * k, 15 * k, 0, TAU, 28, ink, 10 * k)
			canvas.draw_arc(c + Vector2(0, 6) * k, 15 * k, 0, TAU, 28, color, 5.5 * k)
			var gem := PackedVector2Array([c + Vector2(0, -20) * k, c + Vector2(9, -11) * k, c + Vector2(0, -3) * k, c + Vector2(-9, -11) * k])
			canvas.draw_colored_polygon(gem, color.lightened(0.3))
			canvas.draw_polyline(gem + PackedVector2Array([gem[0]]), ink, 2.5 * k)
		GearSlot.Slot.HANDS:
			var glove := PackedVector2Array([
				c + Vector2(-12, 20) * k, c + Vector2(-12, -4) * k, c + Vector2(-20, -10) * k, c + Vector2(-15, -16) * k,
				c + Vector2(-6, -8) * k, c + Vector2(-6, -20) * k, c + Vector2(0, -22) * k, c + Vector2(4, -20) * k,
				c + Vector2(8, -21) * k, c + Vector2(12, -18) * k, c + Vector2(14, -14) * k, c + Vector2(14, 20) * k])
			canvas.draw_colored_polygon(glove, color)
			canvas.draw_polyline(glove + PackedVector2Array([glove[0]]), ink, 3.0 * k)
			canvas.draw_line(c + Vector2(-12, 12) * k, c + Vector2(14, 12) * k, ink, 2.5 * k)
		GearSlot.Slot.LEGS:
			var pants := PackedVector2Array([
				c + Vector2(-15, -20) * k, c + Vector2(15, -20) * k, c + Vector2(17, 21) * k, c + Vector2(4, 21) * k,
				c + Vector2(0, -4) * k, c + Vector2(-4, 21) * k, c + Vector2(-17, 21) * k])
			canvas.draw_colored_polygon(pants, color)
			canvas.draw_polyline(pants + PackedVector2Array([pants[0]]), ink, 3.0 * k)
			canvas.draw_line(c + Vector2(-15, -13) * k, c + Vector2(15, -13) * k, ink, 2.5 * k)
		GearSlot.Slot.NECK:
			canvas.draw_polyline(PackedVector2Array([c + Vector2(-16, -20) * k, c + Vector2(0, 2) * k, c + Vector2(16, -20) * k]), ink, 5 * k)
			canvas.draw_polyline(PackedVector2Array([c + Vector2(-16, -20) * k, c + Vector2(0, 2) * k, c + Vector2(16, -20) * k]), color.darkened(0.2), 2.5 * k)
			var gem := PackedVector2Array([c + Vector2(0, 0) * k, c + Vector2(11, 10) * k, c + Vector2(0, 22) * k, c + Vector2(-11, 10) * k])
			canvas.draw_colored_polygon(gem, color)
			canvas.draw_polyline(gem + PackedVector2Array([gem[0]]), ink, 3 * k)
