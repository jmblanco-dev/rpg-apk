class_name UiIcons
extends RefCounted
## Iconos vectoriales dibujados por código, con el contorno grueso del HUD.
## Se usan en atributos, estadísticas y talentos. Sin texturas.

const STRENGTH_COLOR := Color(1.0, 0.45, 0.32)
const AGILITY_COLOR := Color(0.4, 0.9, 0.5)
const SPIRIT_COLOR := Color(0.7, 0.5, 1.0)
const INTELLECT_COLOR := SPIRIT_COLOR
const VITALITY_COLOR := Color(1.0, 0.5, 0.62)

const PATH_COLORS := {
	TalentData.Path.SWORD_SHIELD: Color(0.38, 0.72, 1.0),
	TalentData.Path.GREATSWORD: Color(1.0, 0.42, 0.32),
	TalentData.Path.DAGGERS: Color(0.45, 0.9, 0.5),
	TalentData.Path.STAFF: Color(0.74, 0.5, 1.0),
	TalentData.Path.BOW: Color(1.0, 0.78, 0.3),
}


static func path_color(path: int) -> Color:
	return PATH_COLORS.get(path, Color.WHITE)


## Medallón circular (fondo del icono) + icono.
static func medallion(canvas, icon: StringName, center: Vector2, radius: float, color: Color, lit: bool = true) -> void:
	var fill := color if lit else Color(0.3, 0.28, 0.38)
	canvas.draw_circle(center + Vector2(0, 3), radius + 3.0, Color(UiStyle.INK, 0.4))
	canvas.draw_circle(center, radius + 3.0, UiStyle.INK)
	canvas.draw_circle(center, radius, fill.darkened(0.35))
	canvas.draw_circle(center - Vector2(0, radius * 0.08), radius * 0.86, fill.darkened(0.15))
	draw(canvas, icon, center, radius * 0.62, Color.WHITE if lit else Color(0.62, 0.6, 0.7))


static func draw(canvas, icon: StringName, c: Vector2, s: float, color: Color) -> void:
	var w := maxf(2.5, s * 0.2)
	match icon:
		&"strength", &"sword":
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.7, 0.7) * s, c + Vector2(0.75, -0.75) * s]), color, w)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.75, 0.15) * s, c + Vector2(-0.15, 0.75) * s]), color, w)
		&"agility":
			_poly(canvas, [Vector2(0.15, -1.0), Vector2(-0.55, 0.12), Vector2(-0.02, 0.12), Vector2(-0.2, 1.0), Vector2(0.6, -0.2), Vector2(0.05, -0.2)], c, s, color)
		&"vitality":
			draw(canvas, &"heart", c, s, color)
		&"spirit", &"intellect", &"orb":
			canvas.draw_circle(c, s * 0.78, UiStyle.INK)
			canvas.draw_circle(c, s * 0.6, color)
			canvas.draw_circle(c + Vector2(-0.22, -0.22) * s, s * 0.18, Color(1, 1, 1, 0.9))
		&"crosshair":
			canvas.draw_arc(c, s * 0.62, 0.0, TAU, 32, UiStyle.INK, w + 5.0, true)
			canvas.draw_arc(c, s * 0.62, 0.0, TAU, 32, color, w, true)
			for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				UiStyle.icon_line(canvas, PackedVector2Array([c + dir * s * 0.45, c + dir * s * 1.0]), color, w * 0.8)
		&"burst":
			var points: Array[Vector2] = []
			for i in 16:
				var r := 1.0 if i % 2 == 0 else 0.45
				var a := TAU * i / 16.0 - PI * 0.5
				points.append(Vector2(cos(a), sin(a)) * r)
			_poly(canvas, points, c, s, color)
		&"heart", &"health":
			var heart: Array[Vector2] = []
			for i in 28:
				var t := TAU * i / 28.0
				heart.append(Vector2(16.0 * pow(sin(t), 3), -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))) / 17.0)
			_poly(canvas, heart, c + Vector2(0, s * 0.05), s, color)
		&"trash":
			_poly(canvas, [Vector2(-0.6, -0.45), Vector2(0.6, -0.45), Vector2(0.48, 0.95), Vector2(-0.48, 0.95)], c, s, color)
			_poly(canvas, [Vector2(-0.85, -0.78), Vector2(0.85, -0.78), Vector2(0.85, -0.55), Vector2(-0.85, -0.55)], c, s, color)
			_poly(canvas, [Vector2(-0.25, -1.0), Vector2(0.25, -1.0), Vector2(0.25, -0.78), Vector2(-0.25, -0.78)], c, s, color)
		&"shield", &"defense":
			_poly(canvas, [Vector2(0, -0.95), Vector2(0.8, -0.6), Vector2(0.7, 0.2), Vector2(0, 0.95), Vector2(-0.7, 0.2), Vector2(-0.8, -0.6)], c, s, color)
		&"wind", &"stamina":
			for i in 3:
				var y := (-0.5 + i * 0.5) * s
				var x0 := -0.8 * s + i * 0.15 * s
				UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(x0, y), c + Vector2(0.45 * s, y), c + Vector2(0.75 * s, y - 0.25 * s)]), color, w * 0.8)
		&"drop", &"energy":
			var drop: Array[Vector2] = []
			for i in 20:
				var t := TAU * i / 20.0
				drop.append(Vector2(sin(t) * 0.62 * (1.0 - cos(t)) * 0.75, -cos(t) * 0.95))
			_poly(canvas, drop, c + Vector2(0, s * 0.1), s, color)
		&"rune":
			_poly(canvas, [Vector2(0, -1.0), Vector2(0.75, 0), Vector2(0, 1.0), Vector2(-0.75, 0)], c, s, color)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(0, -0.45) * s, c + Vector2(0, 0.45) * s]), UiStyle.INK, w * 0.4)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.3, -0.05) * s, c + Vector2(0.3, 0.2) * s]), UiStyle.INK, w * 0.4)
		&"coin":
			canvas.draw_circle(c, s * 0.95, UiStyle.INK)
			canvas.draw_circle(c, s * 0.72, color)
			canvas.draw_arc(c, s * 0.45, 0.0, TAU, 24, color.darkened(0.3), maxf(2.0, s * 0.14), true)
			canvas.draw_circle(c + Vector2(-0.25, -0.28) * s, s * 0.14, Color(1, 1, 1, 0.8))
		&"ore":
			_poly(canvas, [Vector2(-0.2, -0.95), Vector2(0.45, -0.55), Vector2(0.85, 0.35), Vector2(0.2, 0.9), Vector2(-0.7, 0.6), Vector2(-0.85, -0.25)], c, s, color)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.2, -0.95) * s, c + Vector2(0.0, 0.1) * s, c + Vector2(0.85, 0.35) * s]), color.darkened(0.35), w * 0.45)
		&"gem":
			_poly(canvas, [Vector2(-0.8, -0.35), Vector2(-0.4, -0.85), Vector2(0.4, -0.85), Vector2(0.8, -0.35), Vector2(0, 0.95)], c, s, color)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.8, -0.35) * s, c + Vector2(0.8, -0.35) * s]), color.darkened(0.35), w * 0.45)
		&"crit":
			draw(canvas, &"burst", c, s, color)
		&"potion", &"flask":
			# Frasco redondo con cuello y tapón; el color es el del líquido.
			canvas.draw_circle(c + Vector2(0, 0.28) * s, s * 0.74, UiStyle.INK)
			_poly(canvas, [Vector2(-0.24, -0.95), Vector2(0.24, -0.95), Vector2(0.24, -0.25), Vector2(-0.24, -0.25)], c, s, Color(0.85, 0.9, 1.0))
			canvas.draw_circle(c + Vector2(0, 0.28) * s, s * 0.56, Color(0.85, 0.9, 1.0))
			canvas.draw_circle(c + Vector2(0, 0.36) * s, s * 0.46, color)
			canvas.draw_circle(c + Vector2(-0.2, 0.12) * s, s * 0.12, Color(1, 1, 1, 0.85))
			_poly(canvas, [Vector2(-0.3, -1.12), Vector2(0.3, -1.12), Vector2(0.3, -0.88), Vector2(-0.3, -0.88)], c, s, Color(0.62, 0.42, 0.28))
		&"clock":
			canvas.draw_circle(c, s * 0.95, UiStyle.INK)
			canvas.draw_circle(c, s * 0.75, color)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(0, -0.5) * s, c, c + Vector2(0.38, 0.2) * s]), UiStyle.INK, w * 0.6)
		&"speed":
			draw(canvas, &"agility", c, s, color)
		# --- Menús (v0.71.0) ---
		&"helm", &"hero":
			_poly(canvas, [Vector2(-0.78, 0.55), Vector2(-0.82, -0.15), Vector2(-0.5, -0.72), Vector2(0, -0.92), Vector2(0.5, -0.72), Vector2(0.82, -0.15), Vector2(0.78, 0.55), Vector2(0.3, 0.55), Vector2(0.3, 0.05), Vector2(-0.3, 0.05), Vector2(-0.3, 0.55)], c, s, color)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(0, -0.9) * s, c + Vector2(0, -0.1) * s]), color.darkened(0.35), w * 0.45)
		&"scroll", &"quests":
			_poly(canvas, [Vector2(-0.6, -0.8), Vector2(0.7, -0.8), Vector2(0.6, 0.8), Vector2(-0.7, 0.8)], c, s, color)
			for k in 3:
				var y := -0.35 + k * 0.32
				UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.32, y) * s, c + Vector2(0.32, y) * s]), color.darkened(0.45), w * 0.35)
			_poly(canvas, [Vector2(-0.85, -0.95), Vector2(0.85, -0.95), Vector2(0.85, -0.68), Vector2(-0.85, -0.68)], c, s, color.darkened(0.2))
			_poly(canvas, [Vector2(-0.85, 0.68), Vector2(0.85, 0.68), Vector2(0.85, 0.95), Vector2(-0.85, 0.95)], c, s, color.darkened(0.2))
		&"bag", &"inventory":
			_poly(canvas, [Vector2(-0.8, -0.2), Vector2(0.8, -0.2), Vector2(0.72, 0.9), Vector2(-0.72, 0.9)], c, s, color)
			_poly(canvas, [Vector2(-0.8, -0.45), Vector2(0.8, -0.45), Vector2(0.65, 0.12), Vector2(-0.65, 0.12)], c, s, color.darkened(0.18))
			canvas.draw_arc(c + Vector2(0, -0.45) * s, s * 0.38, PI, TAU, 14, UiStyle.INK, w + 4.0, true)
			canvas.draw_arc(c + Vector2(0, -0.45) * s, s * 0.38, PI, TAU, 14, color, w * 0.7, true)
			_poly(canvas, [Vector2(-0.14, 0.02), Vector2(0.14, 0.02), Vector2(0.14, 0.3), Vector2(-0.14, 0.3)], c, s, UiStyle.GOLD)
		&"book", &"codex":
			_poly(canvas, [Vector2(-0.85, -0.75), Vector2(-0.05, -0.6), Vector2(-0.05, 0.9), Vector2(-0.85, 0.75)], c, s, color)
			_poly(canvas, [Vector2(0.05, -0.6), Vector2(0.85, -0.75), Vector2(0.85, 0.75), Vector2(0.05, 0.9)], c, s, color.darkened(0.15))
			for k in 2:
				var y := -0.25 + k * 0.35
				UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.65, y) * s, c + Vector2(-0.25, y + 0.07) * s]), color.darkened(0.45), w * 0.3)
		&"map":
			_poly(canvas, [Vector2(-0.9, -0.7), Vector2(-0.3, -0.9), Vector2(0.3, -0.7), Vector2(0.9, -0.9), Vector2(0.9, 0.7), Vector2(0.3, 0.9), Vector2(-0.3, 0.7), Vector2(-0.9, 0.9)], c, s, color)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.3, -0.9) * s, c + Vector2(-0.3, 0.7) * s]), color.darkened(0.3), w * 0.35)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(0.3, -0.7) * s, c + Vector2(0.3, 0.9) * s]), color.darkened(0.3), w * 0.35)
			draw(canvas, &"cross_mark", c + Vector2(0.55, -0.15) * s, s * 0.28, Color(0.95, 0.3, 0.3))
		&"key", &"big_key":
			# Llave (v0.74.0, templo): anilla a la izquierda, caña y dos dientes hacia abajo.
			var ring := c + Vector2(-0.5, 0) * s
			var stroke := maxf(3.0, s * 0.26)
			_poly(canvas, [Vector2(-0.12, -0.15), Vector2(0.98, -0.15), Vector2(0.98, 0.15), Vector2(-0.12, 0.15)], c, s, color)
			_poly(canvas, [Vector2(0.52, 0.0), Vector2(0.7, 0.0), Vector2(0.7, 0.5), Vector2(0.52, 0.5)], c, s, color)
			_poly(canvas, [Vector2(0.8, 0.0), Vector2(0.98, 0.0), Vector2(0.98, 0.4), Vector2(0.8, 0.4)], c, s, color)
			canvas.draw_circle(ring, s * 0.5, UiStyle.INK)
			canvas.draw_circle(ring, s * 0.5 - stroke * 0.35, color)
			canvas.draw_circle(ring, s * 0.2, UiStyle.INK)
			if icon == &"big_key":
				canvas.draw_circle(ring, s * 0.14, Color(0.95, 0.3, 0.25))
		&"compass":
			canvas.draw_circle(c, s * 0.98, UiStyle.INK)
			canvas.draw_circle(c, s * 0.82, color)
			canvas.draw_circle(c, s * 0.62, color.lightened(0.45))
			_poly(canvas, [Vector2(0, -0.62), Vector2(0.17, 0), Vector2(-0.17, 0)], c, s, Color(0.95, 0.3, 0.25))
			_poly(canvas, [Vector2(0, 0.62), Vector2(0.17, 0), Vector2(-0.17, 0)], c, s, Color(0.35, 0.38, 0.45))
		&"cross_mark":
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.8, -0.8) * s, c + Vector2(0.8, 0.8) * s]), color, maxf(2.0, s * 0.35))
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(0.8, -0.8) * s, c + Vector2(-0.8, 0.8) * s]), color, maxf(2.0, s * 0.35))
		&"shop":
			_poly(canvas, [Vector2(-0.85, -0.2), Vector2(0.85, -0.2), Vector2(0.72, 0.9), Vector2(-0.72, 0.9)], c, s, color)
			_poly(canvas, [Vector2(-0.95, -0.75), Vector2(0.95, -0.75), Vector2(0.85, -0.2), Vector2(-0.85, -0.2)], c, s, Color(0.95, 0.4, 0.45))
			draw(canvas, &"coin", c + Vector2(0, 0.35) * s, s * 0.34, UiStyle.GOLD)
		&"gear", &"settings":
			var teeth: Array[Vector2] = []
			for i in 16:
				var a := TAU * i / 16.0
				var r := 0.95 if (i / 2) % 2 == 0 else 0.7
				teeth.append(Vector2(cos(a), sin(a)) * r)
			_poly(canvas, teeth, c, s, color)
			canvas.draw_circle(c, s * 0.32, UiStyle.INK)
			canvas.draw_circle(c, s * 0.2, color.darkened(0.4))
		&"bookmark", &"sets":
			_poly(canvas, [Vector2(-0.6, -0.95), Vector2(0.6, -0.95), Vector2(0.6, 0.95), Vector2(0, 0.45), Vector2(-0.6, 0.95)], c, s, color)
			HudArt.star(canvas, c + Vector2(0, -0.25) * s, s * 0.32, UiStyle.GOLD)
		&"star", &"talents":
			HudArt.star(canvas, c, s * 0.95, color)
		&"music", &"sound":
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.2, 0.55) * s, c + Vector2(-0.2, -0.8) * s, c + Vector2(0.7, -0.95) * s, c + Vector2(0.7, 0.3) * s]), color, maxf(3.0, w * 0.7))
			for head: Vector2 in [Vector2(-0.5, 0.6), Vector2(0.4, 0.35)]:
				canvas.draw_circle(c + head * s, s * 0.4, UiStyle.INK)
				canvas.draw_circle(c + head * s, s * 0.3, color)
		&"screen", &"display":
			_poly(canvas, [Vector2(-0.9, -0.7), Vector2(0.9, -0.7), Vector2(0.9, 0.45), Vector2(-0.9, 0.45)], c, s, color)
			_poly(canvas, [Vector2(-0.7, -0.5), Vector2(0.7, -0.5), Vector2(0.7, 0.25), Vector2(-0.7, 0.25)], c, s, color.darkened(0.55))
			_poly(canvas, [Vector2(-0.35, 0.75), Vector2(0.35, 0.75), Vector2(0.2, 0.45), Vector2(-0.2, 0.45)], c, s, color.darkened(0.2))
		&"save", &"slot":
			_poly(canvas, [Vector2(-0.8, -0.85), Vector2(0.55, -0.85), Vector2(0.85, -0.55), Vector2(0.85, 0.85), Vector2(-0.8, 0.85)], c, s, color)
			_poly(canvas, [Vector2(-0.45, -0.85), Vector2(0.35, -0.85), Vector2(0.35, -0.35), Vector2(-0.45, -0.35)], c, s, color.darkened(0.45))
			_poly(canvas, [Vector2(-0.5, 0.15), Vector2(0.5, 0.15), Vector2(0.5, 0.85), Vector2(-0.5, 0.85)], c, s, color.lightened(0.4))
		&"play", &"resume":
			_poly(canvas, [Vector2(-0.55, -0.8), Vector2(0.85, 0), Vector2(-0.55, 0.8)], c, s, color)
		# v0.76.0, para el Diario del bosque.
		&"leaf", &"fig":
			_poly(canvas, [Vector2(0, -1.0), Vector2(0.62, -0.45), Vector2(0.7, 0.2), Vector2(0.2, 0.75), Vector2(-0.2, 0.75), Vector2(-0.7, 0.2), Vector2(-0.62, -0.45)], c, s, color)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(0, -0.6) * s, c + Vector2(0, 1.0) * s]), color.darkened(0.5), maxf(2.0, w * 0.55))
		&"flame", &"campfire":
			_poly(canvas, [Vector2(0, -1.0), Vector2(0.45, -0.35), Vector2(0.65, 0.25), Vector2(0.4, 0.8), Vector2(-0.4, 0.8), Vector2(-0.65, 0.25), Vector2(-0.3, -0.2), Vector2(-0.15, 0.1)], c, s, color)
			_poly(canvas, [Vector2(0, -0.2), Vector2(0.3, 0.3), Vector2(0.2, 0.7), Vector2(-0.2, 0.7), Vector2(-0.3, 0.3)], c, s, color.lightened(0.5))
		# v1.0, sendas de talentos: copo (Escarcha), calavera de gota (Veneno), mazo (Coloso)
		# y balanza (Juicio).
		&"frost":
			# Un copo: tres trazos gruesos en estrella y un rombo en el centro (con barbas
			# finas, a 26 px, el contorno de tinta se comía el dibujo).
			for i in 3:
				var arm := Vector2.UP.rotated(PI * i / 3.0)
				UiStyle.icon_line(canvas, PackedVector2Array([c - arm * s * 0.95, c + arm * s * 0.95]), color, w)
			_poly(canvas, [Vector2(0, -0.34), Vector2(0.34, 0), Vector2(0, 0.34), Vector2(-0.34, 0)], c, s, color.lightened(0.4))
		&"venom":
			_poly(canvas, [Vector2(0, -1.0), Vector2(0.62, 0.1), Vector2(0.5, 0.62), Vector2(0, 0.9), Vector2(-0.5, 0.62), Vector2(-0.62, 0.1)], c, s, color)
			canvas.draw_circle(c + Vector2(-0.22, 0.18) * s, s * 0.15, UiStyle.INK)
			canvas.draw_circle(c + Vector2(0.22, 0.18) * s, s * 0.15, UiStyle.INK)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.16, 0.55) * s, c + Vector2(0.16, 0.55) * s]), UiStyle.INK, maxf(2.0, w * 0.5))
		&"breach":
			_poly(canvas, [Vector2(-0.85, -0.75), Vector2(-0.1, -0.85), Vector2(0.15, -0.2), Vector2(-0.25, 0.1), Vector2(0.1, 0.85), Vector2(-0.8, 0.75)], c, s, color)
			_poly(canvas, [Vector2(0.3, -0.85), Vector2(0.85, -0.7), Vector2(0.85, 0.8), Vector2(0.45, 0.85), Vector2(0.1, 0.15), Vector2(0.5, -0.2)], c, s, color.darkened(0.2))
		&"judgment":
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(0, -0.9) * s, c + Vector2(0, 0.85) * s]), color, w)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.85, -0.55) * s, c + Vector2(0.85, -0.55) * s]), color, w)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-0.45, 0.85) * s, c + Vector2(0.45, 0.85) * s]), color, w)
			for side: float in [-1.0, 1.0]:
				_poly(canvas, [Vector2(side * 0.85 - 0.36, -0.1), Vector2(side * 0.85 + 0.36, -0.1), Vector2(side * 0.85, 0.3)], c, s, color)
		&"chest":
			_poly(canvas, [Vector2(-0.9, -0.2), Vector2(0.9, -0.2), Vector2(0.9, 0.8), Vector2(-0.9, 0.8)], c, s, color)
			_poly(canvas, [Vector2(-0.9, -0.25), Vector2(-0.6, -0.8), Vector2(0.6, -0.8), Vector2(0.9, -0.25)], c, s, color.lightened(0.25))
			_poly(canvas, [Vector2(-0.15, -0.35), Vector2(0.15, -0.35), Vector2(0.15, 0.2), Vector2(-0.15, 0.2)], c, s, UiStyle.INK)
		_:
			canvas.draw_circle(c, s * 0.5, color)


static func _poly(canvas, unit_points: Array, c: Vector2, s: float, color: Color) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in unit_points:
		points.append(c + p * s)
	var outline := points.duplicate()
	outline.append(points[0])
	canvas.draw_polyline(outline, UiStyle.INK, maxf(4.0, s * 0.28), true)
	canvas.draw_colored_polygon(points, color)


## Dibujo del arma por estilo (pestaña Armas, botón de ataque). `k` = escala (1 ≈ 40 px).
static func weapon_glyph(canvas, style: WeaponData.Style, c: Vector2, k: float, color: Color = Color.WHITE) -> void:
	match style:
		WeaponData.Style.GREATSWORD:
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-16, 18) * k, c + Vector2(16, -18) * k]), color, 9.0 * k)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-17, 5) * k, c + Vector2(-5, 17) * k]), color, 6.0 * k)
		WeaponData.Style.DAGGERS:
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-14, 14) * k, c + Vector2(10, -12) * k]), color, 6.0 * k)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(14, 14) * k, c + Vector2(-10, -12) * k]), color, 6.0 * k)
		WeaponData.Style.BOW:
			# Arco de lado, con cuerda y flecha.
			canvas.draw_arc(c + Vector2(-8, 0) * k, 20.0 * k, -PI * 0.45, PI * 0.45, 16, UiStyle.INK, 10.0 * k, true)
			canvas.draw_arc(c + Vector2(-8, 0) * k, 20.0 * k, -PI * 0.45, PI * 0.45, 16, color, 6.0 * k, true)
			var top := c + Vector2(-8, 0) * k + Vector2.from_angle(-PI * 0.45) * 20.0 * k
			var bottom := c + Vector2(-8, 0) * k + Vector2.from_angle(PI * 0.45) * 20.0 * k
			canvas.draw_line(top, bottom, color, 2.5 * k, true)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-12, 0) * k, c + Vector2(20, 0) * k]), color, 4.5 * k)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(13, -6) * k, c + Vector2(20, 0) * k, c + Vector2(13, 6) * k]), color, 4.5 * k)
		WeaponData.Style.STAFF:
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-10, 20) * k, c + Vector2(6, -8) * k]), color, 6.0 * k)
			canvas.draw_circle(c + Vector2(9, -13) * k, 9.0 * k, UiStyle.INK)
			canvas.draw_circle(c + Vector2(9, -13) * k, 6.0 * k, color)
		_:
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-4, 18) * k, c + Vector2(16, -16) * k]), color, 6.0 * k)
			UiStyle.icon_line(canvas, PackedVector2Array([c + Vector2(-6, 4) * k, c + Vector2(6, 14) * k]), color, 5.0 * k)
			canvas.draw_circle(c + Vector2(-10, 0) * k, 12.0 * k, UiStyle.INK)
			canvas.draw_circle(c + Vector2(-10, 0) * k, 8.5 * k, color)


## Candado pequeño (función que la historia aún no ha abierto).
static func padlock(canvas, center: Vector2, s: float, color: Color) -> void:
	canvas.draw_arc(center + Vector2(0, -s * 0.35), s * 0.55, PI, TAU, 12, color, maxf(2.0, s * 0.25))
	var body := Rect2(center + Vector2(-s * 0.85, -s * 0.3), Vector2(s * 1.7, s * 1.3))
	canvas.draw_rect(body, color)
	canvas.draw_circle(center + Vector2(0, s * 0.3), s * 0.2, UiStyle.INK)
