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
## Un fundido pide una caja por cada tono que pasa: al llegar aquí se empieza de nuevo (v1.0.1).
const MAX_BOXES := 512


## Fuente propia del juego (v1.0.3): Nunito, variable de peso, licencia OFL
## (assets/fonts/nunito/OFL.txt). Antes era una fuente del sistema y cada aparato enseñaba
## una distinta (Arial Rounded en el Mac, Roboto en Android): ahora todos ven la misma.
const FONT_FILE := "res://assets/fonts/nunito/Nunito-wght.ttf"
## Peso (eje «wght» de Nunito, 200–1000) y engrosado extra para leerse sobre el juego.
const FONT_WEIGHT := 800
const FONT_EMBOLDEN := 0.2


static func font() -> Font:
	if _font == null:
		var variation := FontVariation.new()
		var own := load(FONT_FILE) as Font if ResourceLoader.exists(FONT_FILE) else null
		if own:
			variation.base_font = own
			variation.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): FONT_WEIGHT}
			variation.variation_embolden = FONT_EMBOLDEN
		else:
			# Respaldo: sin el archivo (no debería pasar), la redondeada del sistema.
			var system := SystemFont.new()
			system.font_names = PackedStringArray(["Arial Rounded MT Bold", "Nunito", "Roboto", "sans-serif"])
			system.font_weight = 800
			variation.base_font = system
			variation.variation_embolden = 0.35
		variation.fallbacks = [ThemeDB.fallback_font]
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


static func _keep_box(key: String, style: StyleBoxFlat) -> void:
	if _boxes.size() >= MAX_BOXES:
		_boxes.clear()
	_boxes[key] = style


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
		_keep_box(key, style)
	return _boxes[key]


## Texto con contorno grueso. `position` es la línea base izquierda del área de `width`.
static func text(canvas, position: Vector2, value: String, size: int, color: Color = Color.WHITE, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, outline: int = -1) -> void:
	var f := font()
	var thickness := outline if outline >= 0 else maxi(4, int(size * 0.32))
	canvas.draw_string_outline(f, position, value, align, width, size, thickness, Color(INK, color.a))
	canvas.draw_string(f, position, value, align, width, size, color)


static func text_width(value: String, size: int) -> float:
	return font().get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Letra más grande, entre `least` y `size`, con la que `value` cabe en una línea de `room`.
static func fit_size(value: String, size: int, least: int, room: float) -> int:
	for candidate in range(size, least, -1):
		if text_width(value, candidate) <= room:
			return candidate
	return least


## Una línea que cabe siempre: encoge la letra hasta `least` y, si ni así, acaba en «…».
static func text_fit(canvas, position: Vector2, value: String, size: int, least: int, room: float, color: Color = Color.WHITE, outline: int = -1) -> void:
	var fitted := fit_size(value, size, least, room)
	var shown := value
	while shown.length() > 1 and text_width(shown, fitted) > room:
		shown = shown.trim_suffix("…").left(-1).strip_edges(false, true) + "…"
		if shown == "…":
			break
	text(canvas, position, shown, fitted, color, HORIZONTAL_ALIGNMENT_LEFT, -1, outline)


## Parte un texto en las líneas que caben en `room`.
static func wrap(value: String, room: float, text_size: int) -> PackedStringArray:
	var lines := PackedStringArray()
	# Un salto de línea en el texto parte ahí (v1.0: el Diario, la cifra arriba y el premio
	# debajo, sin un «·» colgando al final de la primera línea).
	for paragraph in value.split("\n", false):
		var line := ""
		for word in paragraph.split(" ", false):
			var candidate := word if line == "" else line + " " + word
			if line != "" and text_width(candidate, text_size) > room:
				lines.append(line)
				line = word
			else:
				line = candidate
		if line != "":
			lines.append(line)
	return lines


## Barra con borde oscuro, fondo, rastro opcional, relleno de dos tonos y reflejo.
static func bar(canvas, rect: Rect2, fill: Color, ratio: float, trail_ratio: float = -1.0, trail_color: Color = Color.WHITE, border: float = 3.0) -> void:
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
static func round_button(canvas, center: Vector2, radius: float, color: Color, pressed: float = 0.0) -> void:
	var drop := 6.0 * (1.0 - pressed)
	var c := center + Vector2(0, 6.0 - drop)
	# Sombra en dos capas, tinta y el canto oscuro que da el grosor.
	canvas.draw_circle(c + Vector2(0, drop + 4.0), radius + 6.0, Color(INK, 0.16))
	canvas.draw_circle(c + Vector2(0, drop), radius + 4.0, Color(INK, 0.42))
	canvas.draw_circle(c, radius + 4.0, INK)
	canvas.draw_circle(c, radius, color.darkened(0.4))
	# Cara abombada (v1.0.1): tres tonos de abajo arriba en vez de un color plano.
	var face := c - Vector2(0, radius * 0.1)
	canvas.draw_circle(face, radius * 0.93, color.darkened(0.14))
	canvas.draw_circle(face - Vector2(0, radius * 0.05), radius * 0.86, color)
	canvas.draw_circle(face - Vector2(0, radius * 0.16), radius * 0.68, color.lightened(0.1))
	# Bisel: un filo claro arriba y un aro fino que recorta la cara.
	canvas.draw_arc(face, radius * 0.93, 0.0, TAU, 48, Color(INK, 0.22), maxf(1.5, radius * 0.035), true)
	canvas.draw_arc(face, radius * 0.84, PI * 1.14, PI * 1.86, 24, Color(1, 1, 1, 0.5), maxf(2.0, radius * 0.06), true)
	_ellipse(canvas, face + Vector2(-radius * 0.36, -radius * 0.5), Vector2(radius * 0.15, radius * 0.085), Color(1, 1, 1, 0.55))


static func _ellipse(canvas, center: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 24:
		var angle := TAU * i / 24.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	canvas.draw_colored_polygon(points, color)


## Polilínea con contorno oscuro (iconos).
static func icon_line(canvas, points: PackedVector2Array, color: Color, width: float) -> void:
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
static func card(canvas, rect: Rect2, color: Color, radius: int = 20, accent: Color = Color.TRANSPARENT, pressed: bool = false) -> void:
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
		_keep_box(key, style)
	return _boxes[key]


## Control segmentado (v1.0.1): pista hundida y un pulgar de color que se desliza hasta el
## segmento elegido. `at` es la posición del pulgar en segmentos (2.0 = el tercero; con
## decimales mientras se desliza). Devuelve el rectángulo del pulgar. Los rótulos los pone
## quien llama, con `segment_rect`.
static func segmented(canvas, rect: Rect2, count: int, at: float, color: Color) -> Rect2:
	var radius := int(rect.size.y * 0.5)
	# Pista: hueco oscuro con sombra dentro arriba y un filo de luz abajo.
	canvas.draw_style_box(box(Color(1, 1, 1, 0.1), radius), Rect2(rect.position + Vector2(0, 2), rect.size))
	canvas.draw_style_box(box(INK, radius), rect)
	canvas.draw_style_box(box(Color(0.075, 0.06, 0.15), radius - 2), rect.grow(-2.0))
	canvas.draw_style_box(_top_box(Color(0.045, 0.035, 0.1), radius - 2), Rect2(rect.position + Vector2(2, 2), Vector2(rect.size.x - 4.0, rect.size.y * 0.5)))
	# Pulgar: halo, canto oscuro, cara con degradado y un filo claro arriba.
	var width := rect.size.x / count
	var thumb := Rect2(rect.position + Vector2(width * at, 0), Vector2(width, rect.size.y)).grow(-5.0)
	var thumb_radius := int(thumb.size.y * 0.5)
	canvas.draw_style_box(box(Color(color, 0.2), thumb_radius + 5), thumb.grow(5.0))
	canvas.draw_style_box(box(color.darkened(0.45), thumb_radius), Rect2(thumb.position + Vector2(0, 3), thumb.size))
	canvas.draw_style_box(box(color.darkened(0.08), thumb_radius), thumb)
	canvas.draw_style_box(_top_box(color.lightened(0.22), thumb_radius), Rect2(thumb.position, Vector2(thumb.size.x, thumb.size.y * 0.55)))
	canvas.draw_style_box(box(color.lightened(0.12), thumb_radius - 3), Rect2(thumb.position + Vector2(3, thumb.size.y * 0.3), Vector2(thumb.size.x - 6.0, thumb.size.y * 0.5)))
	canvas.draw_style_box(box(Color(1, 1, 1, 0.55), 2), Rect2(thumb.position + Vector2(thumb_radius * 0.7, 3), Vector2(thumb.size.x - thumb_radius * 1.4, 2.5)))
	return thumb


static func segment_rect(rect: Rect2, count: int, index: int) -> Rect2:
	var width := rect.size.x / count
	return Rect2(rect.position + Vector2(width * index, 0), Vector2(width, rect.size.y))


## Texto oscuro sobre una cara clara (el pulgar de un control segmentado): sin contorno,
## con un filo de luz debajo que lo graba.
const ON_LIGHT := Color(0.24, 0.13, 0.06)


static func text_on_light(canvas, position: Vector2, value: String, size: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, color: Color = ON_LIGHT) -> void:
	var f := font()
	canvas.draw_string(f, position + Vector2(0, 1.5), value, align, width, size, Color(1, 1, 1, 0.4))
	canvas.draw_string(f, position, value, align, width, size, color)


## Píldora oscura con icono y número (puntos, monedas…).
static func counter_pill(canvas, rect: Rect2, icon: StringName, label: String, value: int, color: Color) -> void:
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
		HudArt.diamond(title, Vector2(7, 13), 4.0, color)
		text(title, Vector2(20, 19), value, 15, color, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		var y := 13.0
		if title.size.x > width + 40.0:
			# Línea que se desvanece hacia la derecha (v0.71.0).
			var start := width + 32.0
			var span := title.size.x - start
			for k in 4:
				var a := start + span * k / 4.0
				title.draw_line(Vector2(a, y), Vector2(a + span / 4.0, y), Color(color, 0.32 - k * 0.07), 2.0))
	return title


## Quita el margen lateral de un botón (botones cuadrados con un símbolo).
static func tighten_button(button: Button, margin: int = 6) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.content_margin_left = margin
		style.content_margin_right = margin
		button.add_theme_stylebox_override(state, style)


# --- Marco de grimorio (v0.71.0) ----------------------------------------------------------
# Las ventanas de menú (ficha, menú, ajustes, misiones, forja…) comparten un marco: sombra,
# borde de tinta, cuerpo con degradado, doble filete dorado por dentro, remates en las
# esquinas y un blasón arriba en el centro. Fondo: velo oscuro con viñeta.

const FRAME_COLOR := Color(0.13, 0.11, 0.22)


static func ornate_frame(canvas, rect: Rect2, color: Color = FRAME_COLOR, radius: int = 26) -> void:
	canvas.draw_style_box(box(Color(INK, 0.55), radius + 2), Rect2(rect.position + Vector2(0, 7), rect.size).grow(2))
	canvas.draw_style_box(box(INK, radius), rect)
	var body := rect.grow(-4.0)
	var inner_radius := maxi(6, radius - 4)
	canvas.draw_style_box(box(color.darkened(0.25), inner_radius), body)
	# Degradado: más claro arriba, en capas.
	const STEPS := 8
	for i in STEPS:
		var fraction := 1.0 - float(i + 1) / (STEPS + 1)
		var layer := Rect2(body.position, Vector2(body.size.x, maxf(inner_radius * 2.0, body.size.y * fraction)))
		canvas.draw_style_box(_top_box(color.darkened(0.25 - 0.28 * float(i + 1) / STEPS), inner_radius), layer)
	# Doble filete dorado.
	var trim := body.grow(-6.0)
	canvas.draw_style_box(_outline_box(Color(GOLD, 0.5), maxi(4, inner_radius - 6), 2), trim)
	canvas.draw_style_box(_outline_box(Color(GOLD, 0.16), maxi(4, inner_radius - 10), 1), trim.grow(-5.0))
	# Remates de las esquinas: rombo y dos trazos a lo largo de los bordes.
	var inset := 14.0
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at := rect.position + Vector2(inset + corner.x * (rect.size.x - inset * 2.0), inset + corner.y * (rect.size.y - inset * 2.0))
		var along_x := Vector2(1.0 - corner.x * 2.0, 0)
		var along_y := Vector2(0, 1.0 - corner.y * 2.0)
		canvas.draw_line(at + along_x * 10.0, at + along_x * 34.0, Color(GOLD, 0.75), 2.0, true)
		canvas.draw_line(at + along_y * 10.0, at + along_y * 34.0, Color(GOLD, 0.75), 2.0, true)
		canvas.draw_circle(at + along_x * 38.0, 2.2, Color(GOLD, 0.75))
		canvas.draw_circle(at + along_y * 38.0, 2.2, Color(GOLD, 0.75))
		HudArt.diamond(canvas, at, 5.0)
	# Blasón arriba y abajo en el centro.
	var top := Vector2(rect.get_center().x, rect.position.y + 2.0)
	HudArt.diamond(canvas, top, 8.0)
	HudArt.diamond(canvas, top + Vector2(-20, 0), 4.0, HudArt.GOLD_DARK.lightened(0.3))
	HudArt.diamond(canvas, top + Vector2(20, 0), 4.0, HudArt.GOLD_DARK.lightened(0.3))
	HudArt.diamond(canvas, Vector2(rect.get_center().x, rect.end.y - 2.0), 5.0)


static func _outline_box(color: Color, radius: int, width: int) -> StyleBoxFlat:
	var key := "line|%s|%d|%d" % [color.to_html(), radius, width]
	if not _boxes.has(key):
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.set_corner_radius_all(radius)
		style.border_color = color
		style.set_border_width_all(width)
		style.anti_aliasing = true
		_keep_box(key, style)
	return _boxes[key]


## Panel (PanelContainer) con el marco de grimorio en vez de una caja: `margin` de dentro.
static func ornate_panel(panel: PanelContainer, margin: int = 26, color: Color = FRAME_COLOR) -> void:
	var empty := StyleBoxEmpty.new()
	empty.set_content_margin_all(margin)
	empty.content_margin_top = margin + 6
	panel.add_theme_stylebox_override("panel", empty)
	panel.draw.connect(func() -> void: ornate_frame(panel, Rect2(Vector2.ZERO, panel.size), color))


static var _vignette: GradientTexture2D


## Velo de las pantallas de menú: viñeta (más oscuro en los bordes). Se pone encima del velo
## plano que ya tenga la pantalla; no recibe toques.
static func vignette() -> TextureRect:
	if _vignette == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gradient.colors = PackedColorArray([Color(0.03, 0.02, 0.08, 0.0), Color(0.03, 0.02, 0.08, 0.25), Color(0.02, 0.01, 0.05, 0.75)])
		_vignette = GradientTexture2D.new()
		_vignette.gradient = gradient
		_vignette.fill = GradientTexture2D.FILL_RADIAL
		_vignette.fill_from = Vector2(0.5, 0.5)
		_vignette.fill_to = Vector2(1.05, 1.05)
		_vignette.width = 256
		_vignette.height = 256
	var rect := TextureRect.new()
	rect.texture = _vignette
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Título de ventana sobre una cinta: rombos a los lados y texto dorado.
static func window_title(value: String, size: int = 30, color: Color = GOLD) -> Control:
	var title := Control.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var width := font().get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	title.custom_minimum_size = Vector2(width + 64, size + 18)
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title.draw.connect(func() -> void:
		var mid := title.size.y * 0.5
		HudArt.diamond(title, Vector2(10, mid), 5.0)
		HudArt.diamond(title, Vector2(title.size.x - 10, mid), 5.0)
		text(title, Vector2(0, mid + size * 0.36), value, size, color, HORIZONTAL_ALIGNMENT_CENTER, title.size.x, maxi(6, int(size * 0.3))))
	return title
