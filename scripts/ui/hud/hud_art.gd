class_name HudArt
extends RefCounted
## Toques medievales del HUD sobre el estilo cartoon de UiStyle: aros dorados,
## placas oscuras con ribete de oro y remaches en forma de rombo. Todo por código.

const GOLD_DARK := Color(0.62, 0.42, 0.14)
const STONE := Color(0.34, 0.31, 0.4)
const PLATE := Color(0.08, 0.06, 0.13, 0.7)


## Rombo con contorno (remache, punta de cinta, marca de fase).
static func diamond(canvas: CanvasItem, center: Vector2, half: float, color: Color = UiStyle.GOLD) -> void:
	var outline := half + 3.0
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -outline), center + Vector2(outline, 0), center + Vector2(0, outline), center + Vector2(-outline, 0)]), UiStyle.INK)
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -half), center + Vector2(half, 0), center + Vector2(0, half), center + Vector2(-half, 0)]), color)
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -half), center + Vector2(half * 0.5, -half * 0.5), center, center + Vector2(-half * 0.5, -half * 0.5)]), Color(1, 1, 1, 0.35))


## Estrella de cinco puntas con borde de tinta y brillo arriba (objetivo de misión principal).
static func star(canvas: CanvasItem, center: Vector2, radius: float, color: Color = UiStyle.GOLD) -> void:
	canvas.draw_colored_polygon(_star_points(center, radius + 3.2, 0.5), UiStyle.INK)
	canvas.draw_colored_polygon(_star_points(center, radius, 0.46), color)
	canvas.draw_colored_polygon(_star_points(center + Vector2(0, -radius * 0.18), radius * 0.42, 0.46), Color(1, 1, 1, 0.35))


static func _star_points(center: Vector2, radius: float, inner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var angle := -PI * 0.5 + i * PI / 5.0
		points.append(center + Vector2(cos(angle), sin(angle)) * (radius if i % 2 == 0 else radius * inner))
	return points


## Aro de oro con base de piedra y cuatro remaches (retrato, minimapa).
static func gold_ring(canvas: CanvasItem, center: Vector2, radius: float, width: float = 7.0, studs: bool = true) -> void:
	canvas.draw_arc(center + Vector2(0, 4), radius + width * 0.5 + 3.0, 0.0, TAU, 64, Color(UiStyle.INK, 0.4), width + 6.0, true)
	canvas.draw_arc(center, radius, 0.0, TAU, 64, UiStyle.INK, width + 6.0, true)
	canvas.draw_arc(center, radius, 0.0, TAU, 64, GOLD_DARK, width, true)
	canvas.draw_arc(center, radius - width * 0.15, PI * 1.05, PI * 1.95, 32, UiStyle.GOLD, width * 0.55, true)
	canvas.draw_arc(center, radius + width * 0.1, PI * 0.1, PI * 0.9, 32, GOLD_DARK.darkened(0.25), width * 0.4, true)
	if studs:
		for i in 4:
			var angle := PI * 0.25 + PI * 0.5 * i
			diamond(canvas, center + Vector2(cos(angle), sin(angle)) * radius, width * 0.55)


## Placa oscura semitransparente con ribete dorado fino.
static func plate(canvas: CanvasItem, rect: Rect2, radius: int = 14, alpha: float = 1.0, studs: bool = false) -> void:
	canvas.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.3 * alpha), radius), Rect2(rect.position + Vector2(0, 3), rect.size))
	canvas.draw_style_box(UiStyle.box(Color(PLATE, PLATE.a * alpha), radius, Color(UiStyle.INK, alpha), 3), rect)
	var trim := rect.grow(-5.0)
	if trim.size.x > 10.0 and trim.size.y > 10.0:
		canvas.draw_style_box(_trim_box(maxi(2, radius - 5), alpha), trim)
	if studs:
		diamond(canvas, Vector2(rect.position.x, rect.get_center().y), 5.0, Color(UiStyle.GOLD, alpha))
		diamond(canvas, Vector2(rect.end.x, rect.get_center().y), 5.0, Color(UiStyle.GOLD, alpha))


static var _trims: Dictionary = {}


static func _trim_box(radius: int, alpha: float) -> StyleBoxFlat:
	var key := "%d|%.2f" % [radius, alpha]
	if not _trims.has(key):
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.set_corner_radius_all(radius)
		style.border_color = Color(UiStyle.GOLD, 0.35 * alpha)
		style.set_border_width_all(2)
		style.anti_aliasing = true
		_trims[key] = style
	return _trims[key]


## Polígono circular con UV: recorta una textura en círculo (retrato).
static func circle_texture(canvas: CanvasItem, texture: Texture2D, center: Vector2, radius: float, uv_rect: Rect2 = Rect2(0, 0, 1, 1)) -> void:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 40:
		var direction := Vector2.from_angle(TAU * i / 40.0)
		points.append(center + direction * radius)
		uvs.append(uv_rect.position + (direction * 0.5 + Vector2(0.5, 0.5)) * uv_rect.size)
	canvas.draw_colored_polygon(points, Color.WHITE, uvs, texture)
