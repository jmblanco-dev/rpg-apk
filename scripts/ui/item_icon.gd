class_name ItemIcon
extends RefCounted
## Icono propio de cada pieza: una forma (según la pieza: yelmo, capucha, coraza,
## túnica…) pintada con los colores de su material (cuero, hierro, piedra, seda…).
## La calidad no tiñe el dibujo: va en el marco, el fondo y los puntos de la casilla.
## Las piezas de conjunto llevan además el emblema de su conjunto en una esquina.
## Si la pieza trae su imagen (`icon` en ArmorData/WeaponData), se usa esa.

## Los nuevos van al final: `icon_material` se guarda como número.
enum Fabric { LEATHER, IRON, CLOTH, STONE, SILK, ETHER, COPPER, EMBER, CRYSTAL, GOLD, FUR, AUTUMN, ANTLER, CINDER, BARK, SAP, MOSS }

## [cuerpo, remate]
const PALETTE := {
	Fabric.LEATHER: [Color(0.66, 0.44, 0.27), Color(0.42, 0.27, 0.16)],
	Fabric.IRON: [Color(0.72, 0.76, 0.83), Color(0.46, 0.5, 0.58)],
	Fabric.CLOTH: [Color(0.42, 0.66, 0.52), Color(0.9, 0.82, 0.62)],
	Fabric.STONE: [Color(0.6, 0.63, 0.67), Color(0.42, 0.66, 0.95)],
	Fabric.SILK: [Color(0.8, 0.24, 0.3), Color(1.0, 0.8, 0.32)],
	Fabric.ETHER: [Color(0.58, 0.42, 0.9), Color(0.55, 0.96, 1.0)],
	Fabric.COPPER: [Color(0.88, 0.52, 0.3), Color(1.0, 0.74, 0.5)],
	Fabric.EMBER: [Color(0.95, 0.38, 0.16), Color(1.0, 0.8, 0.32)],
	Fabric.CRYSTAL: [Color(0.52, 0.92, 1.0), Color(0.9, 0.98, 1.0)],
	Fabric.GOLD: [Color(1.0, 0.8, 0.3), Color(1.0, 0.55, 0.2)],
	# Conjuntos estándar de Bárbaro y Explorador.
	Fabric.FUR: [Color(0.9, 0.88, 0.84), Color(0.72, 0.2, 0.2)],
	Fabric.AUTUMN: [Color(0.84, 0.6, 0.24), Color(0.3, 0.46, 0.3)],
	# Conjuntos avanzados del Bosque (docs/EQUIPMENT.md §7c).
	Fabric.ANTLER: [Color(0.93, 0.87, 0.73), Color(1.0, 0.55, 0.25)],
	Fabric.CINDER: [Color(0.36, 0.33, 0.36), Color(1.0, 0.48, 0.18)],
	Fabric.BARK: [Color(0.42, 0.28, 0.2), Color(0.62, 1.0, 0.5)],
	Fabric.SAP: [Color(0.14, 0.36, 0.33), Color(1.0, 0.76, 0.3)],
	Fabric.MOSS: [Color(0.86, 0.83, 0.68), Color(0.48, 0.82, 0.26)],
}


## Dibuja el icono de `item` centrado en `c`. `k` = escala (1 ≈ casilla de 84 px).
static func draw(canvas, item: GearItem, c: Vector2, k: float) -> void:
	var texture := _texture(item)
	if texture:
		# Los iconos sacados del modelo traen margen transparente: algo más grandes.
		var side := (66.0 if item.weapon and item.weapon.icon == null else 58.0) * k
		canvas.draw_texture_rect(texture, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)), false)
		if item.weapon:
			_crown(canvas, item.weapon, c, k)
		_set_emblem(canvas, item, c, k)
		return
	if item.weapon:
		_weapon(canvas, item.weapon, c, k)
		return
	var armor := item.armor
	if armor == null:
		return
	var colors: Array = PALETTE.get(armor.icon_material, PALETTE[Fabric.IRON])
	_armor(canvas, armor.icon_shape, item.slot(), c, k, colors[0], colors[1])
	_set_emblem(canvas, item, c, k)


static func _texture(item: GearItem) -> Texture2D:
	if item.weapon:
		return item.weapon.icon if item.weapon.icon else rendered_weapon_icon(item.weapon.variant_id)
	if item.armor:
		return item.armor.icon
	return null


## Iconos sacados del modelo 3D de cada arma (v0.70.0, tools/preview/render_weapon_icons.gd).
const RENDERED_WEAPONS := "res://assets/icons/weapons/%s.png"
static var _rendered: Dictionary = {}


static func rendered_weapon_icon(variant_id: StringName) -> Texture2D:
	if not _rendered.has(variant_id):
		var path := RENDERED_WEAPONS % variant_id
		_rendered[variant_id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _rendered[variant_id]


static func _weapon(canvas, weapon: WeaponData, c: Vector2, k: float) -> void:
	UiIcons.weapon_glyph(canvas, weapon.style, c, 0.95 * k, weapon.blade_color)
	_crown(canvas, weapon, c, k)


static func _crown(canvas, weapon: WeaponData, c: Vector2, k: float) -> void:
	if weapon.advanced:
		# Corona del jefe: arma avanzada.
		var at := c + Vector2(15, -17) * k
		_poly(canvas, [Vector2(-9, 4), Vector2(-9, -4), Vector2(-4, 0), Vector2(0, -7), Vector2(4, 0), Vector2(9, -4), Vector2(9, 4)], at, k, weapon.accent_color)


static func _set_emblem(canvas, item: GearItem, c: Vector2, k: float) -> void:
	var gear_set := GearSetCatalog.get_default().for_item(item.id)
	if gear_set == null:
		return
	var at := c + Vector2(-21, 19) * k
	canvas.draw_circle(at, 8.5 * k, UiStyle.INK)
	canvas.draw_circle(at, 6.5 * k, gear_set.color)
	_poly(canvas, [Vector2(0, -4), Vector2(4, 0), Vector2(0, 4), Vector2(-4, 0)], at, k, Color.WHITE, false)


# --- Formas de armadura ------------------------------------------------------------
# Coordenadas en «unidades de casilla» (±24 ≈ el dibujo entero), escaladas por k.

static func _armor(canvas, shape: StringName, slot: int, c: Vector2, k: float, body: Color, trim: Color) -> void:
	match shape:
		# Cabeza
		&"helm":
			_poly(canvas, _arc_points(Vector2(0, 2), 20, 20, PI, TAU, 12) + [Vector2(21, 14), Vector2(-21, 14)], c, k, body)
			_poly(canvas, [Vector2(-14, 2), Vector2(14, 2), Vector2(14, 7), Vector2(-14, 7)], c, k, UiStyle.INK, false)
			_poly(canvas, [Vector2(-3, -26), Vector2(3, -26), Vector2(3, -14), Vector2(-3, -14)], c, k, trim)
		&"hood":
			_poly(canvas, [Vector2(0, -24), Vector2(16, -6), Vector2(19, 20), Vector2(-19, 20), Vector2(-16, -6)], c, k, body)
			_poly(canvas, _arc_points(Vector2(0, 6), 10, 11, PI, TAU, 10) + [Vector2(10, 18), Vector2(-10, 18)], c, k, UiStyle.INK.lightened(0.08), false)
			_poly(canvas, [Vector2(-19, 16), Vector2(19, 16), Vector2(19, 20), Vector2(-19, 20)], c, k, trim, false)
		&"circlet":
			canvas.draw_arc(c + Vector2(0, 4) * k, 18 * k, PI * 0.95, PI * 2.05, 24, UiStyle.INK, 10 * k)
			canvas.draw_arc(c + Vector2(0, 4) * k, 18 * k, PI * 0.95, PI * 2.05, 24, body, 5 * k)
			_poly(canvas, [Vector2(0, -24), Vector2(7, -15), Vector2(0, -7), Vector2(-7, -15)], c, k, trim)
		&"hat":
			# Sombrero de ala ancha con la punta caída y una hebilla.
			_poly(canvas, [Vector2(-25, 12), Vector2(25, 12), Vector2(18, 5), Vector2(-18, 5)], c, k, body)
			_poly(canvas, [Vector2(-12, 6), Vector2(12, 6), Vector2(6, -14), Vector2(10, -24), Vector2(-2, -16)], c, k, body)
			_poly(canvas, [Vector2(-12, 2), Vector2(12, 2), Vector2(12, 7), Vector2(-12, 7)], c, k, trim, false)
		&"cap":
			_poly(canvas, _arc_points(Vector2(0, 4), 20, 19, PI, TAU, 12) + [Vector2(24, 8), Vector2(-24, 8)], c, k, body)
			_poly(canvas, [Vector2(-24, 6), Vector2(24, 6), Vector2(24, 11), Vector2(-24, 11)], c, k, trim, false)
		# Pecho
		&"plate":
			_poly(canvas, [Vector2(-10, -20), Vector2(10, -20), Vector2(22, -12), Vector2(17, 2), Vector2(14, 20), Vector2(-14, 20), Vector2(-17, 2), Vector2(-22, -12)], c, k, body)
			for y in [-4.0, 6.0]:
				canvas.draw_line(c + Vector2(-14, y) * k, c + Vector2(14, y) * k, UiStyle.INK, 2.5 * k)
			_poly(canvas, [Vector2(-5, -20), Vector2(5, -20), Vector2(0, -12)], c, k, trim, false)
			canvas.draw_circle(c + Vector2(0, 13) * k, 3.5 * k, trim)
		&"mail":
			_poly(canvas, [Vector2(-8, -18), Vector2(8, -18), Vector2(22, -10), Vector2(18, 0), Vector2(13, -3), Vector2(13, 20), Vector2(-13, 20), Vector2(-13, -3), Vector2(-18, 0), Vector2(-22, -10)], c, k, body)
			for row in 4:
				for col in 4:
					canvas.draw_arc(c + Vector2(-8.5 + col * 5.7, -6 + row * 6) * k, 2.4 * k, 0, TAU, 8, trim.darkened(0.25), 1.6 * k)
		&"robe":
			_poly(canvas, [Vector2(-8, -20), Vector2(8, -20), Vector2(20, -10), Vector2(15, -2), Vector2(12, -5), Vector2(19, 22), Vector2(-19, 22), Vector2(-12, -5), Vector2(-15, -2), Vector2(-20, -10)], c, k, body)
			canvas.draw_line(c + Vector2(0, -12) * k, c + Vector2(0, 21) * k, trim, 3 * k)
			canvas.draw_line(c + Vector2(-14, 4) * k, c + Vector2(14, 4) * k, trim, 3 * k)
		&"vest":
			_poly(canvas, [Vector2(-7, -20), Vector2(7, -20), Vector2(15, -14), Vector2(15, 20), Vector2(-15, 20), Vector2(-15, -14)], c, k, body)
			_poly(canvas, [Vector2(-7, -20), Vector2(0, -4), Vector2(7, -20)], c, k, UiStyle.INK.lightened(0.1), false)
			for y in [2.0, 9.0, 16.0]:
				canvas.draw_circle(c + Vector2(4, y) * k, 1.9 * k, trim)
		&"tunic":
			_poly(canvas, [Vector2(-8, -18), Vector2(8, -18), Vector2(22, -10), Vector2(18, 0), Vector2(12, -3), Vector2(13, 20), Vector2(-13, 20), Vector2(-12, -3), Vector2(-18, 0), Vector2(-22, -10)], c, k, body)
			canvas.draw_line(c + Vector2(-13, 8) * k, c + Vector2(13, 8) * k, trim, 3.5 * k)
			canvas.draw_line(c + Vector2(-6, -18) * k, c + Vector2(0, -10) * k, UiStyle.INK, 2.5 * k)
			canvas.draw_line(c + Vector2(6, -18) * k, c + Vector2(0, -10) * k, UiStyle.INK, 2.5 * k)
		# Manos
		&"gauntlet":
			_poly(canvas, [Vector2(-14, 20), Vector2(-14, -6), Vector2(-21, -12), Vector2(-15, -18), Vector2(-7, -10), Vector2(-7, -21), Vector2(15, -21), Vector2(16, 20)], c, k, body)
			for x in [-2.0, 4.0, 10.0]:
				canvas.draw_line(c + Vector2(x, -21) * k, c + Vector2(x, -10) * k, UiStyle.INK, 2 * k)
			_poly(canvas, [Vector2(-16, 8), Vector2(18, 8), Vector2(18, 20), Vector2(-16, 20)], c, k, trim, false)
		&"wraps":
			_poly(canvas, [Vector2(-12, 20), Vector2(-12, -4), Vector2(-20, -10), Vector2(-15, -16), Vector2(-6, -8), Vector2(-6, -20), Vector2(14, -20), Vector2(14, 20)], c, k, body)
			for y in [-12.0, -2.0, 8.0, 16.0]:
				canvas.draw_line(c + Vector2(-12, y + 3) * k, c + Vector2(14, y) * k, trim, 2.2 * k)
		&"glove":
			_poly(canvas, [Vector2(-12, 20), Vector2(-12, -4), Vector2(-20, -10), Vector2(-15, -16), Vector2(-6, -8), Vector2(-6, -20), Vector2(0, -22), Vector2(4, -20), Vector2(8, -21), Vector2(12, -18), Vector2(14, -14), Vector2(14, 20)], c, k, body)
			_poly(canvas, [Vector2(-13, 11), Vector2(15, 11), Vector2(15, 20), Vector2(-13, 20)], c, k, trim, false)
		# Piernas
		&"greaves":
			for side in [-1.0, 1.0]:
				var o := Vector2(side * 9, 0)
				_poly(canvas, [o + Vector2(-7, -21), o + Vector2(7, -21), o + Vector2(8, 21), o + Vector2(-8, 21)], c, k, body)
				_poly(canvas, [o + Vector2(-6, -4), o + Vector2(6, -4), o + Vector2(0, 5)], c, k, trim, false)
		&"leggings":
			_poly(canvas, [Vector2(-14, -20), Vector2(14, -20), Vector2(14, 21), Vector2(3, 21), Vector2(0, -2), Vector2(-3, 21), Vector2(-14, 21)], c, k, body)
			for x in [-8.0, 8.0]:
				canvas.draw_line(c + Vector2(x, -12) * k, c + Vector2(x, 18) * k, trim, 2 * k)
			canvas.draw_line(c + Vector2(-14, -14) * k, c + Vector2(14, -14) * k, trim, 3 * k)
		&"pants":
			_poly(canvas, [Vector2(-15, -20), Vector2(15, -20), Vector2(17, 21), Vector2(4, 21), Vector2(0, -4), Vector2(-4, 21), Vector2(-17, 21)], c, k, body)
			_poly(canvas, [Vector2(-15, -20), Vector2(15, -20), Vector2(15, -13), Vector2(-15, -13)], c, k, trim, false)
			for x in [-10.0, 10.0]:
				canvas.draw_circle(c + Vector2(x, 8) * k, 3 * k, trim.darkened(0.1))
		# Pies
		&"heavy_boots":
			for side in [-1.0, 1.0]:
				var o := Vector2(side * 11 - 2, 0)
				_poly(canvas, [o + Vector2(-8, -18), o + Vector2(8, -18), o + Vector2(8, 6), o + Vector2(17, 10), o + Vector2(17, 20), o + Vector2(-8, 20)], c, k, body)
				_poly(canvas, [o + Vector2(-8, -18), o + Vector2(8, -18), o + Vector2(8, -12), o + Vector2(-8, -12)], c, k, trim, false)
		&"slippers":
			for side in [-1.0, 1.0]:
				var o := Vector2(side * 11 - 2, 6)
				_poly(canvas, [o + Vector2(-8, -6), o + Vector2(6, -6), o + Vector2(12, 2), o + Vector2(19, -2), o + Vector2(15, 10), o + Vector2(-8, 10)], c, k, body)
				canvas.draw_circle(c + (o + Vector2(18, -2)) * k, 2.6 * k, trim)
		&"boots":
			for side in [-1.0, 1.0]:
				var o := Vector2(side * 10 - 2, 0)
				_poly(canvas, [o + Vector2(-6, -18), o + Vector2(6, -18), o + Vector2(6, 8), o + Vector2(16, 12), o + Vector2(16, 19), o + Vector2(-6, 19)], c, k, body)
				canvas.draw_line(c + (o + Vector2(-6, 14)) * k, c + (o + Vector2(16, 14)) * k, trim, 2.4 * k)
		# Anillos
		&"signet":
			_ring_band(canvas, c, k, body)
			_poly(canvas, [Vector2(-10, -21), Vector2(10, -21), Vector2(10, -8), Vector2(-10, -8)], c, k, trim)
			canvas.draw_circle(c + Vector2(0, -14.5) * k, 3 * k, body.darkened(0.25))
		&"gem_ring":
			_ring_band(canvas, c, k, body)
			canvas.draw_circle(c + Vector2(0, -13) * k, 9.5 * k, UiStyle.INK)
			canvas.draw_circle(c + Vector2(0, -13) * k, 7 * k, trim)
			canvas.draw_circle(c + Vector2(-2.5, -15.5) * k, 2.2 * k, Color(1, 1, 1, 0.8))
		&"band":
			_ring_band(canvas, c, k, body)
			_poly(canvas, [Vector2(0, -21), Vector2(9, -12), Vector2(0, -4), Vector2(-9, -12)], c, k, trim)
		# Cuello
		&"medallion":
			_chain(canvas, c, k, body.darkened(0.2))
			canvas.draw_circle(c + Vector2(0, 9) * k, 13 * k, UiStyle.INK)
			canvas.draw_circle(c + Vector2(0, 9) * k, 10 * k, body)
			canvas.draw_circle(c + Vector2(0, 9) * k, 5 * k, trim)
		&"sun":
			_chain(canvas, c, k, trim.darkened(0.1))
			var rays: Array = []
			for i in 16:
				var r := 13.0 if i % 2 == 0 else 8.0
				var a := TAU * i / 16.0
				rays.append(Vector2(0, 9) + Vector2(cos(a), sin(a)) * r)
			_poly(canvas, rays, c, k, body)
			canvas.draw_circle(c + Vector2(0, 9) * k, 4.5 * k, trim)
		&"pendant":
			_chain(canvas, c, k, body.darkened(0.25))
			_poly(canvas, [Vector2(0, 0), Vector2(10, 10), Vector2(0, 23), Vector2(-10, 10)], c, k, body)
			_poly(canvas, [Vector2(0, 4), Vector2(5, 10), Vector2(0, 16), Vector2(-5, 10)], c, k, trim, false)
		_:
			ItemTile.draw_glyph(canvas, slot, -1, c, k, body)


static func _ring_band(canvas, c: Vector2, k: float, color: Color) -> void:
	canvas.draw_arc(c + Vector2(0, 7) * k, 14 * k, 0, TAU, 28, UiStyle.INK, 10 * k)
	canvas.draw_arc(c + Vector2(0, 7) * k, 14 * k, 0, TAU, 28, color, 5.5 * k)


static func _chain(canvas, c: Vector2, k: float, color: Color) -> void:
	var points := PackedVector2Array([c + Vector2(-16, -21) * k, c + Vector2(0, 0) * k, c + Vector2(16, -21) * k])
	canvas.draw_polyline(points, UiStyle.INK, 5 * k)
	canvas.draw_polyline(points, color, 2.5 * k)


static func _arc_points(center: Vector2, rx: float, ry: float, from: float, to: float, steps: int) -> Array:
	var points: Array = []
	for i in steps + 1:
		var a := lerpf(from, to, float(i) / steps)
		points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return points


## Polígono en unidades de casilla, relleno y (si `outline`) con borde de tinta.
static func _poly(canvas, unit_points: Array, c: Vector2, k: float, color: Color, outline: bool = true) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in unit_points:
		points.append(c + p * k)
	canvas.draw_colored_polygon(points, color)
	if outline:
		var closed := points.duplicate()
		closed.append(points[0])
		canvas.draw_polyline(closed, UiStyle.INK, 3.0 * k, true)
