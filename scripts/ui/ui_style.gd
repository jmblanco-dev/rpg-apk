class_name UiStyle
extends RefCounted
## Estilo visual común del HUD (aspecto "cartoon" de juego móvil): fuente
## gruesa, texto blanco con contorno oscuro, barras y botones con borde
## oscuro, relleno de dos tonos y reflejo superior. Todo dibujado por código.

const INK := Color(0.11, 0.07, 0.12)
const PANEL := Color(0.1, 0.08, 0.16, 0.62)
const GOLD := Color(1.0, 0.8, 0.28)
const HP := Color(0.36, 0.9, 0.32)
const HP_LOW := Color(0.98, 0.3, 0.3)
const STAMINA := Color(0.32, 0.82, 1.0)
const XP := Color(0.62, 0.5, 1.0)
const ACCENT := Color(0.36, 0.8, 1.0)
const ENERGY := Color(0.72, 0.5, 1.0)

static var _font: Font
static var _boxes: Dictionary = {}


## Fuente redondeada y gruesa del sistema, con la fuente por defecto de
## respaldo y un engrosado extra para que se lea bien sobre el juego.
static func font() -> Font:
	if _font == null:
		var system := SystemFont.new()
		system.font_names = PackedStringArray(["Arial Rounded MT Bold", "Nunito", "Roboto", "sans-serif"])
		system.font_weight = 800
		system.fallbacks = [ThemeDB.fallback_font]
		var variation := FontVariation.new()
		variation.base_font = system
		variation.variation_embolden = 0.35
		_font = variation
	return _font


## ¿Es una pulsación (dedo o botón izquierdo)? Ignora los eventos que Godot
## EMULA (ratón a partir del dedo en Android, dedo a partir del ratón en PC):
## si no, un mismo toque llega dos veces y abre y cierra a la vez un menú.
static func is_press(event: InputEvent) -> bool:
	if is_emulated(event):
		return false
	return (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)


static func is_emulated(event: InputEvent) -> bool:
	return event.device == InputEvent.DEVICE_ID_EMULATION


static func box(color: Color, radius: int, border: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
	var key := "%s|%d|%s|%d" % [color.to_html(), radius, border.to_html(), border_width]
	if not _boxes.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(radius)
		style.anti_aliasing = true
		if border_width > 0:
			style.border_color = border
			style.set_border_width_all(border_width)
		_boxes[key] = style
	return _boxes[key]


## Texto con contorno grueso. `position` es la línea base izquierda del área de `width`.
static func text(canvas: CanvasItem, position: Vector2, value: String, size: int, color: Color = Color.WHITE, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, outline: int = -1) -> void:
	var f := font()
	var thickness := outline if outline >= 0 else maxi(4, int(size * 0.32))
	canvas.draw_string_outline(f, position, value, align, width, size, thickness, Color(INK, color.a))
	canvas.draw_string(f, position, value, align, width, size, color)


## Barra con borde oscuro, fondo, rastro opcional, relleno de dos tonos y reflejo.
static func bar(canvas: CanvasItem, rect: Rect2, fill: Color, ratio: float, trail_ratio: float = -1.0, trail_color: Color = Color.WHITE, border: float = 3.0) -> void:
	var outer := rect.grow(border)
	var radius := int(outer.size.y * 0.5)
	var inner_radius := int(rect.size.y * 0.5)
	canvas.draw_style_box(box(Color(INK, 0.35), radius), Rect2(outer.position + Vector2(0, 3), outer.size))
	canvas.draw_style_box(box(INK, radius), outer)
	canvas.draw_style_box(box(Color(0.24, 0.2, 0.3), inner_radius), rect)
	var min_width := rect.size.y
	if trail_ratio > ratio and trail_ratio * rect.size.x >= min_width:
		canvas.draw_style_box(box(trail_color, inner_radius), Rect2(rect.position, Vector2(rect.size.x * trail_ratio, rect.size.y)))
	if ratio < 0.01:
		return
	var fill_rect := Rect2(rect.position, Vector2(maxf(rect.size.x * ratio, min_width), rect.size.y))
	canvas.draw_style_box(box(fill.darkened(0.18), inner_radius), fill_rect)
	var top := Rect2(fill_rect.position, Vector2(fill_rect.size.x, fill_rect.size.y * 0.62))
	canvas.draw_style_box(box(fill, inner_radius), top)
	var shine := Rect2(fill_rect.position + Vector2(inner_radius * 0.6, fill_rect.size.y * 0.16), Vector2(maxf(0.0, fill_rect.size.x - inner_radius * 1.2), maxf(2.0, fill_rect.size.y * 0.18)))
	if shine.size.x > 2.0:
		canvas.draw_style_box(box(Color(1, 1, 1, 0.45), int(shine.size.y * 0.5)), shine)


## Botón redondo "de caramelo": sombra, borde oscuro, relleno y brillo superior.
static func round_button(canvas: CanvasItem, center: Vector2, radius: float, color: Color, pressed: float = 0.0) -> void:
	var drop := 6.0 * (1.0 - pressed)
	var c := center + Vector2(0, 6.0 - drop)
	canvas.draw_circle(c + Vector2(0, drop), radius + 4.0, Color(INK, 0.4))
	canvas.draw_circle(c, radius + 4.0, INK)
	canvas.draw_circle(c, radius, color.darkened(0.22))
	canvas.draw_circle(c - Vector2(0, radius * 0.1), radius * 0.92, color)
	_ellipse(canvas, c - Vector2(0, radius * 0.5), Vector2(radius * 0.55, radius * 0.22), Color(1, 1, 1, 0.38))


static func _ellipse(canvas: CanvasItem, center: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 24:
		var angle := TAU * i / 24.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	canvas.draw_colored_polygon(points, color)


## Polilínea con contorno oscuro (iconos).
static func icon_line(canvas: CanvasItem, points: PackedVector2Array, color: Color, width: float) -> void:
	canvas.draw_polyline(points, Color(INK, color.a), width + 5.0, true)
	for point in [points[0], points[points.size() - 1]]:
		canvas.draw_circle(point, (width + 5.0) * 0.5, Color(INK, color.a))
	canvas.draw_polyline(points, color, width, true)
	for point in [points[0], points[points.size() - 1]]:
		canvas.draw_circle(point, width * 0.5, color)


## Estilo de botón de texto (Reintentar, diálogos).
static func button_box(color: Color) -> StyleBoxFlat:
	var style := box(color, 22, INK, 4).duplicate() as StyleBoxFlat
	style.shadow_color = Color(INK, 0.45)
	style.shadow_size = 0
	style.shadow_offset = Vector2(0, 6)
	style.border_width_bottom = 9
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 10
	style.content_margin_bottom = 14
	return style


## Etiqueta con la fuente y el contorno del juego.
static func make_label(value: String, size: int, color: Color = Color.WHITE, outline: int = -1) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", outline if outline >= 0 else maxi(4, int(size * 0.3)))
	label.add_theme_color_override("font_outline_color", INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Botón de caramelo con texto. `disabled` se ve apagado.
static func make_button(value: String, color: Color, min_size: Vector2 = Vector2(210, 70), font_size: int = 24) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", font())
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_constant_override("outline_size", maxi(6, int(font_size * 0.33)))
	button.add_theme_color_override("font_outline_color", INK)
	var pressed := button_box(color.darkened(0.08))
	pressed.border_width_bottom = 4
	pressed.content_margin_top = 15
	var disabled := button_box(Color(0.36, 0.34, 0.44))
	button.add_theme_stylebox_override("normal", button_box(color))
	button.add_theme_stylebox_override("hover", button_box(color.lightened(0.12)))
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(0.75, 0.74, 0.82))
	button.pressed.connect(Sfx.play.bind(Sfx.UI_TAP))
	return button


## Panel oscuro redondeado de las pantallas de menú.
static func panel_box(color: Color = Color(0.17, 0.14, 0.28, 0.96), radius: int = 24, margin: int = 22) -> StyleBoxFlat:
	var style := box(color, radius, INK, 4).duplicate() as StyleBoxFlat
	style.border_width_bottom = 8
	style.set_content_margin_all(margin)
	return style


## Tarjeta con relieve: sombra, borde de tinta, cuerpo de dos tonos, brillo
## superior y, si se pide, un borde de color (seleccionada, destacada).
static func card(canvas: CanvasItem, rect: Rect2, color: Color, radius: int = 20, accent: Color = Color.TRANSPARENT, pressed: bool = false) -> void:
	var lift := 0.0 if pressed else 5.0
	var body := Rect2(rect.position + Vector2(0, 5.0 - lift), Vector2(rect.size.x, rect.size.y - 5.0))
	if lift > 0.0:
		canvas.draw_style_box(box(Color(INK, 0.45), radius), Rect2(body.position + Vector2(0, lift), body.size))
	if accent.a > 0.0:
		canvas.draw_style_box(box(Color(accent, 0.22), radius + 5), body.grow(5))
	canvas.draw_style_box(box(accent if accent.a > 0.0 else INK, radius), body)
	var inner := body.grow(-3.0)
	var inner_radius := maxi(4, radius - 3)
	# Degradado vertical suave: capas desde arriba, cada una algo más clara.
	const STEPS := 6
	canvas.draw_style_box(box(color.darkened(0.12), inner_radius), inner)
	for i in STEPS:
		var fraction := 1.0 - float(i + 1) / (STEPS + 1)
		var layer := Rect2(inner.position, Vector2(inner.size.x, maxf(inner_radius * 2.0, inner.size.y * fraction)))
		canvas.draw_style_box(_top_box(color.darkened(0.12 - 0.12 * float(i + 1) / STEPS), inner_radius), layer)
	var shine := Rect2(inner.position + Vector2(inner_radius * 0.8, 3), Vector2(maxf(0.0, inner.size.x - inner_radius * 1.6), 3))
	if shine.size.x > 4.0:
		canvas.draw_style_box(box(Color(1, 1, 1, 0.1), 2), shine)


## Caja con sólo las esquinas superiores redondeadas (capas del degradado).
static func _top_box(color: Color, radius: int) -> StyleBoxFlat:
	var key := "top|%s|%d" % [color.to_html(), radius]
	if not _boxes.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.corner_radius_top_left = radius
		style.corner_radius_top_right = radius
		style.anti_aliasing = true
		_boxes[key] = style
	return _boxes[key]


## Píldora oscura con icono y número (puntos, monedas…).
static func counter_pill(canvas: CanvasItem, rect: Rect2, icon: StringName, label: String, value: int, color: Color) -> void:
	var radius := int(rect.size.y * 0.5)
	canvas.draw_style_box(box(Color(INK, 0.4), radius), Rect2(rect.position + Vector2(0, 3), rect.size))
	canvas.draw_style_box(box(Color(0.07, 0.05, 0.13), radius, INK, 3), rect)
	var lit := value > 0
	UiIcons.medallion(canvas, icon, Vector2(rect.position.x + radius, rect.get_center().y), radius - 6.0, color, lit)
	text(canvas, Vector2(rect.position.x + radius * 2.0 + 4.0, rect.get_center().y + 6), label, 15, Color(0.8, 0.8, 0.92), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	# Alineado a la derecha: caben números largos (oro) sin cortarse.
	var digits := str(value)
	var value_size := 26 if digits.length() <= 3 else (22 if digits.length() <= 5 else 18)
	text(canvas, Vector2(rect.position.x, rect.get_center().y + 4 + value_size * 0.25), digits, value_size, color.lightened(0.3) if lit else Color(0.75, 0.74, 0.84), HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 16.0, 8)


## Título de sección: texto dorado pequeño con una línea que llena el resto.
static func section_title(value: String, color: Color = GOLD) -> Control:
	var title := Control.new()
	title.custom_minimum_size = Vector2(0, 26)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.draw.connect(func() -> void:
		var f := font()
		var width := f.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		text(title, Vector2(2, 19), value, 15, color, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		var y := 13.0
		if title.size.x > width + 20.0:
			title.draw_line(Vector2(width + 14.0, y), Vector2(title.size.x, y), Color(color, 0.25), 2.0))
	return title


## Quita el margen lateral de un botón (botones cuadrados con un símbolo).
static func tighten_button(button: Button, margin: int = 6) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.content_margin_left = margin
		style.content_margin_right = margin
		button.add_theme_stylebox_override(state, style)
