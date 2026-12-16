class_name CanvasBatch
extends RefCounted
## Junta en un solo lote de triángulos (una llamada de dibujo) las figuras que un control
## del HUD dibuja en `_draw`: círculos, arcos, polilíneas, polígonos, rectángulos y cajas
## `StyleBoxFlat`. Godot dibuja cada una de esas figuras con su propia llamada, y el HUD
## hacía unas 300 por fotograma.
##
## Se usa en lugar del propio control: tiene los mismos métodos `draw_*` que `CanvasItem`
## (los que usa el HUD), así que los ayudantes de `UiStyle`, `HudArt` y `UiIcons` reciben
## uno u otro sin cambios. El texto y las texturas no se pueden juntar: vacían el lote
## y se dibujan con el control, en su orden.
##
##   var _batch := CanvasBatch.new(self)
##   func _draw() -> void:
##       _batch.begin()
##       UiStyle.round_button(_batch, …)
##       _batch.flush()

## Segmentos de `draw_circle` (los mismos que usa Godot).
const CIRCLE_SEGMENTS := 64
## Ancho del borde suavizado (antialiasing), en píxeles.
const FEATHER := 1.0
## Tope del inglete en los codos de las polilíneas.
const MITER_LIMIT := 1.6

static var _unit_circle: PackedVector2Array

var _item: CanvasItem
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func _init(item: CanvasItem) -> void:
	_item = item
	if _unit_circle.is_empty():
		for i in CIRCLE_SEGMENTS:
			var angle := TAU * i / CIRCLE_SEGMENTS
			_unit_circle.append(Vector2(sin(angle), cos(angle)))


func begin() -> void:
	_points.clear()
	_colors.clear()
	_indices.clear()


## Manda lo acumulado como un único lote. Llamar al final de `_draw`.
func flush() -> void:
	if _indices.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(_item.get_canvas_item(), _indices, _points, _colors)
	begin()


## Triángulos dibujados (para pruebas).
func pending_triangles() -> int:
	return _indices.size() / 3


# --- La misma interfaz que CanvasItem ------------------------------------------------

func draw_circle(position: Vector2, radius: float, color: Color, filled: bool = true, width: float = -1.0, antialiased: bool = false) -> void:
	if not filled:
		draw_arc(position, radius, 0.0, TAU, CIRCLE_SEGMENTS + 1, color, width, antialiased)
		return
	var ring := PackedVector2Array()
	ring.resize(CIRCLE_SEGMENTS)
	for i in CIRCLE_SEGMENTS:
		ring[i] = position + _unit_circle[i] * radius
	_fan(ring, color)
	if antialiased:
		var outer := PackedVector2Array()
		outer.resize(CIRCLE_SEGMENTS)
		for i in CIRCLE_SEGMENTS:
			outer[i] = position + _unit_circle[i] * (radius + FEATHER)
		_ring_strip(ring, outer, color, Color(color, 0.0), true)


func draw_arc(center: Vector2, radius: float, start_angle: float, end_angle: float, point_count: int, color: Color, width: float = -1.0, antialiased: bool = false) -> void:
	if point_count < 2:
		return
	var points := PackedVector2Array()
	points.resize(point_count)
	var step := (end_angle - start_angle) / (point_count - 1)
	for i in point_count:
		var angle := start_angle + step * i
		points[i] = center + Vector2(cos(angle), sin(angle)) * radius
	draw_polyline(points, color, width, antialiased)


func draw_polyline(points: PackedVector2Array, color: Color, width: float = -1.0, antialiased: bool = false) -> void:
	var count := points.size()
	if count < 2:
		return
	var half := maxf(width, 1.0) * 0.5
	var closed := points[0].distance_squared_to(points[count - 1]) < 0.0001 and count > 2
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	left.resize(count)
	right.resize(count)
	var normals := PackedVector2Array()
	normals.resize(count)
	for i in count:
		var before := points[i - 1] if i > 0 else (points[count - 2] if closed else points[i])
		var after := points[i + 1] if i < count - 1 else (points[1] if closed else points[i])
		var direction := after - before
		if direction.length_squared() < 0.000001:
			direction = Vector2.RIGHT
		var normal := direction.normalized().orthogonal()
		# Inglete: en los codos la banda no se estrecha (con tope, para no hacer picos largos).
		var miter := 1.0
		if (i > 0 and i < count - 1) or closed:
			var segment := (after - points[i]) if after != points[i] else (points[i] - before)
			if segment.length_squared() > 0.000001:
				miter = clampf(1.0 / maxf(absf(normal.dot(segment.normalized().orthogonal())), 0.01), 1.0, MITER_LIMIT)
		normals[i] = normal
		left[i] = points[i] + normal * half * miter
		right[i] = points[i] - normal * half * miter
	_ring_strip(left, right, color, color, false)
	if antialiased:
		var left_out := PackedVector2Array()
		var right_out := PackedVector2Array()
		left_out.resize(count)
		right_out.resize(count)
		for i in count:
			left_out[i] = left[i] + normals[i] * FEATHER
			right_out[i] = right[i] - normals[i] * FEATHER
		var clear := Color(color, 0.0)
		_ring_strip(left, left_out, color, clear, false)
		_ring_strip(right, right_out, color, clear, false)


func draw_line(from: Vector2, to: Vector2, color: Color, width: float = -1.0, antialiased: bool = false) -> void:
	draw_polyline(PackedVector2Array([from, to]), color, width, antialiased)


func draw_colored_polygon(points: PackedVector2Array, color: Color, uvs: PackedVector2Array = PackedVector2Array(), texture: Texture2D = null) -> void:
	if texture != null or not uvs.is_empty():
		flush()
		_item.draw_colored_polygon(points, color, uvs, texture)
		return
	if points.size() < 3:
		return
	var triangles := Geometry2D.triangulate_polygon(points)
	if triangles.is_empty():
		return
	var base := _points.size()
	_points.append_array(points)
	for i in points.size():
		_colors.append(color)
	for index in triangles:
		_indices.append(base + index)


func draw_rect(rect: Rect2, color: Color, filled: bool = true, width: float = -1.0, antialiased: bool = false) -> void:
	if filled:
		_quad(rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), color)
		return
	var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position])
	draw_polyline(corners, color, width, antialiased)


func draw_style_box(style: StyleBox, rect: Rect2) -> void:
	var flat := style as StyleBoxFlat
	if flat == null or not _simple(flat):
		flush()
		_item.draw_style_box(style, rect)
		return
	var radii := _radii(flat, rect)
	var detail := maxi(1, flat.corner_detail)
	var feather := flat.anti_aliasing_size if flat.anti_aliasing else 0.0
	var borders := Vector4(flat.border_width_left, flat.border_width_top, flat.border_width_right, flat.border_width_bottom)
	var has_border := borders != Vector4.ZERO and flat.border_color.a > 0.0
	var outer := _rounded(rect, radii, detail)
	var inner_rect := Rect2(rect.position + Vector2(borders.x, borders.y), rect.size - Vector2(borders.x + borders.z, borders.y + borders.w))
	var inner_radii := Vector4(maxf(0.0, radii.x - maxf(borders.x, borders.y)), maxf(0.0, radii.y - maxf(borders.z, borders.y)), maxf(0.0, radii.z - maxf(borders.z, borders.w)), maxf(0.0, radii.w - maxf(borders.x, borders.w)))
	var inner := _rounded(inner_rect, inner_radii, detail) if has_border else outer
	if flat.draw_center and flat.bg_color.a > 0.0:
		_fan(inner, flat.bg_color)
	if has_border:
		_ring_strip(outer, inner, flat.border_color, flat.border_color, true)
	if feather > 0.0:
		var edge_color := flat.border_color if has_border else flat.bg_color
		if has_border or flat.draw_center:
			_ring_strip(outer, _rounded(rect.grow(feather), radii + Vector4.ONE * feather, detail), edge_color, Color(edge_color, 0.0), true)


func draw_string(font: Font, position: Vector2, text: String, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, font_size: int = 16, modulate: Color = Color.WHITE) -> void:
	flush()
	_item.draw_string(font, position, text, alignment, width, font_size, modulate)


func draw_string_outline(font: Font, position: Vector2, text: String, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, font_size: int = 16, size: int = 1, modulate: Color = Color.WHITE) -> void:
	flush()
	_item.draw_string_outline(font, position, text, alignment, width, font_size, size, modulate)


func draw_texture_rect(texture: Texture2D, rect: Rect2, tile: bool, modulate: Color = Color.WHITE, transpose: bool = false) -> void:
	flush()
	_item.draw_texture_rect(texture, rect, tile, modulate, transpose)


# --- Geometría -------------------------------------------------------------------------

## Abanico desde el primer punto (contornos convexos: círculos, cajas redondeadas).
func _fan(ring: PackedVector2Array, color: Color) -> void:
	var count := ring.size()
	if count < 3:
		return
	var base := _points.size()
	_points.append_array(ring)
	for i in count:
		_colors.append(color)
	for i in range(1, count - 1):
		_indices.append(base)
		_indices.append(base + i)
		_indices.append(base + i + 1)


## Banda entre dos líneas con el mismo número de puntos (anillos, trazos, bordes suaves).
func _ring_strip(a: PackedVector2Array, b: PackedVector2Array, color_a: Color, color_b: Color, closed: bool) -> void:
	var count := a.size()
	var base := _points.size()
	_points.append_array(a)
	_points.append_array(b)
	for i in count:
		_colors.append(color_a)
	for i in count:
		_colors.append(color_b)
	var segments := count if closed else count - 1
	for i in segments:
		var j := (i + 1) % count
		_indices.append(base + i)
		_indices.append(base + j)
		_indices.append(base + count + i)
		_indices.append(base + j)
		_indices.append(base + count + j)
		_indices.append(base + count + i)


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
	var base := _points.size()
	_points.append_array(PackedVector2Array([a, b, c, d]))
	for i in 4:
		_colors.append(color)
	_indices.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))


## Sin sombra, inclinación ni márgenes extra: lo que el HUD usa.
static func _simple(flat: StyleBoxFlat) -> bool:
	return flat.shadow_size == 0 and flat.skew == Vector2.ZERO and flat.expand_margin_left == 0.0 and flat.expand_margin_top == 0.0 and flat.expand_margin_right == 0.0 and flat.expand_margin_bottom == 0.0


## Radios (arriba-izq., arriba-der., abajo-der., abajo-izq.) reducidos para que quepan.
static func _radii(flat: StyleBoxFlat, rect: Rect2) -> Vector4:
	var radii := Vector4(flat.corner_radius_top_left, flat.corner_radius_top_right, flat.corner_radius_bottom_right, flat.corner_radius_bottom_left)
	var scale := 1.0
	for pair: Vector2 in [Vector2(radii.x + radii.y, rect.size.x), Vector2(radii.w + radii.z, rect.size.x), Vector2(radii.x + radii.w, rect.size.y), Vector2(radii.y + radii.z, rect.size.y)]:
		if pair.x > pair.y and pair.x > 0.0:
			scale = minf(scale, pair.y / pair.x)
	return radii * scale


## Contorno de una caja redondeada: `detail + 1` puntos por esquina, siempre los mismos
## (así un anillo entre dos contornos casa punto a punto).
static func _rounded(rect: Rect2, radii: Vector4, detail: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var corners := [
		[Vector2(rect.position.x + radii.x, rect.position.y + radii.x), radii.x, PI],
		[Vector2(rect.end.x - radii.y, rect.position.y + radii.y), radii.y, PI * 1.5],
		[Vector2(rect.end.x - radii.z, rect.end.y - radii.z), radii.z, 0.0],
		[Vector2(rect.position.x + radii.w, rect.end.y - radii.w), radii.w, PI * 0.5],
	]
	for corner: Array in corners:
		var center: Vector2 = corner[0]
		var radius: float = corner[1]
		var start: float = corner[2]
		for i in detail + 1:
			var angle := start + PI * 0.5 * i / detail
			points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points
