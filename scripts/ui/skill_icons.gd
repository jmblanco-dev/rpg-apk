class_name SkillIcons
extends RefCounted
## Iconos de las acciones del HUD (v1.0.1): uno propio por habilidad, que cuenta lo que
## hace (hasta la v1.0 veinticinco habilidades compartían catorce dibujos de trazo blanco).
## Son formas rellenas a dos tonos con contorno de tinta: la forma principal en blanco, su
## sombra teñida del color de la habilidad y un acento dorado para el impacto o el brillo.
##
## Todo se dibuja en un espacio de diseño de ±34 alrededor del centro (`r` = 50) sobre un
## CanvasBatch o un CanvasItem. `SkillIcons.draw(lienzo, habilidad, centro, radio)`.
## La hoja con todos: tools/preview/skill_icons_sheet.gd.

const GOLD := Color(1.0, 0.86, 0.42)
## Grosor del contorno de tinta, en unidades de diseño.
const OUTLINE := 4.6

## Habilidades iniciales de cada arma (sin id): por su script. El arco usa dos scripts
## genéricos.
const BY_SCRIPT := {
	"shield_bash_skill": &"shield_bash", "judgment_leap_skill": &"judgment_leap",
	"ether_orb_skill": &"ether_orb", "arcane_storm_skill": &"arcane_storm",
	"shadow_dance_skill": &"shadow_dance", "execution_skill": &"execution",
	"seismic_slam_skill": &"seismic_slam", "steel_storm_skill": &"steel_storm",
	"shot_skill": &"pierce_shot", "burst_skill": &"arrow_rain",
}
## Una habilidad que no se conoce (una futura): por su icono antiguo.
const BY_ICON := {
	WeaponSkill.Icon.SHIELD: &"shield_bash", WeaponSkill.Icon.QUAKE: &"seismic_slam", WeaponSkill.Icon.DAGGERS: &"shadow_dance",
	WeaponSkill.Icon.ORB: &"ether_orb", WeaponSkill.Icon.LEAP: &"judgment_leap", WeaponSkill.Icon.STORM: &"steel_storm",
	WeaponSkill.Icon.EXECUTE: &"execution", WeaponSkill.Icon.METEOR: &"arcane_storm", WeaponSkill.Icon.NOVA: &"st_frost_nova",
	WeaponSkill.Icon.DASH: &"dg_shadow_step", WeaponSkill.Icon.ARROW: &"pierce_shot", WeaponSkill.Icon.BEAM: &"st_arcane_beam",
	WeaponSkill.Icon.ROAR: &"gs_war_cry", WeaponSkill.Icon.AURA: &"sw_bastion",
}
const GLYPHS: Array[StringName] = [
	&"shield_bash", &"judgment_leap", &"sw_shield_wall", &"sw_spinning_slash", &"sw_bastion",
	&"seismic_slam", &"steel_storm", &"gs_rising_cleave", &"gs_war_cry", &"gs_titan_cleave",
	&"shadow_dance", &"execution", &"dg_blade_fan", &"dg_shadow_step", &"dg_blade_storm",
	&"ether_orb", &"arcane_storm", &"st_frost_nova", &"st_blink", &"st_arcane_beam",
	&"pierce_shot", &"arrow_rain", &"bw_frost_arrow", &"bw_retreat", &"bw_star_arrow",
]

static var _cv: Variant
static var _c := Vector2.ZERO
static var _k := 1.0
static var _a := 1.0
static var _w := Color.WHITE
static var _s := Color.WHITE
static var _g := GOLD
static var _ink := UiStyle.INK


## Dibujo que le toca a una habilidad.
static func key(skill: WeaponSkill) -> StringName:
	if skill == null:
		return &""
	if skill.id != &"" and skill.id in GLYPHS:
		return skill.id
	var script := skill.get_script() as Script
	var file := script.resource_path.get_file().get_basename() if script else ""
	if skill.id == &"" and BY_SCRIPT.has(file):
		return BY_SCRIPT[file]
	return BY_ICON.get(skill.icon, &"ether_orb")


static func draw(canvas: Variant, skill: WeaponSkill, center: Vector2, radius: float, alpha: float = 1.0) -> void:
	if skill:
		glyph(canvas, key(skill), center, radius, skill.color, alpha)


## Icono del botón de ataque: el arma que se lleva.
static func weapon(canvas: Variant, style: WeaponData.Style, center: Vector2, radius: float, tint: Color, alpha: float = 1.0) -> void:
	glyph(canvas, StringName("weapon_%d" % style), center, radius, tint, alpha)


static func glyph(canvas: Variant, id: StringName, center: Vector2, radius: float, tint: Color, alpha: float = 1.0) -> void:
	_cv = canvas
	_c = center
	_k = radius / 50.0
	_a = alpha
	_w = Color(1, 1, 1, alpha)
	_s = Color(Color.WHITE.lerp(tint.darkened(0.25), 0.5), alpha)
	_g = Color(GOLD, alpha)
	_ink = Color(UiStyle.INK, alpha)
	match id:
		&"shield_bash":
			_streaks(Vector2(-33, -9), 3, 9.0, 12.0)
			_shield(Vector2(2, 1), 21.0, 0.12)
			_spark(Vector2(27, -16), 8.0)
		&"judgment_leap":
			_crescent(Vector2(-2, 8), 27.0, PI * 1.08, PI * 1.92, 7.0, _s)
			_sword(Vector2(0, -22), PI * 0.5, 38.0, 10.0)
			_ground_burst(Vector2(0, 24), 22.0)
		&"sw_shield_wall":
			_poly([Vector2(-31, 25), Vector2(31, 25), Vector2(31, 30), Vector2(-31, 30)], _s)
			_shield(Vector2(0, -2), 23.0, 0.0)
			_chevron(Vector2(-27, -14), 6.0)
			_chevron(Vector2(27, -14), 6.0)
		&"sw_spinning_slash":
			_crescent(Vector2.ZERO, 32.0, -PI * 0.3, PI * 1.3, 12.0, _w)
			_sword(Vector2(-9, 11), -PI * 0.25, 33.0, 9.0)
			_spark(Vector2(25, -24), 7.0)
		&"sw_bastion":
			_ring(Vector2.ZERO, 30.0, 4.5, _g)
			_tower(Vector2(0, 2), 15.0)
		&"seismic_slam":
			_sword(Vector2(0, -28), PI * 0.5, 40.0, 13.0)
			for side: float in [-1.0, 1.0]:
				_poly([Vector2(side * 7, 28), Vector2(side * 17, 6), Vector2(side * 20, 28)], _g)
				_poly([Vector2(side * 21, 28), Vector2(side * 30, 15), Vector2(side * 33, 28)], _s)
		&"steel_storm":
			_crescent(Vector2.ZERO, 33.0, -PI * 0.95, -PI * 0.1, 12.0, _w)
			_crescent(Vector2.ZERO, 33.0, PI * 0.05, PI * 0.9, 12.0, _w)
			_sword(Vector2(-11, 11), -PI * 0.25, 31.0, 10.0)
			_spark(Vector2(27, -25), 6.0)
			_spark(Vector2(-27, 25), 6.0)
		&"gs_rising_cleave":
			_crescent(Vector2(20, 20), 46.0, PI * 0.95, PI * 1.55, 15.0, _w)
			_shade_crescent(Vector2(20, 20), 39.0, PI * 1.02, PI * 1.45, 5.0)
			_poly([Vector2(10, -33), Vector2(31, -27), Vector2(16, -11)], _g)
			_poly([Vector2(-8, 30), Vector2(-2, 14), Vector2(6, 30)], _s)
			_poly([Vector2(10, 30), Vector2(17, 19), Vector2(24, 30)], _s)
		&"gs_war_cry":
			_horn(Vector2(-8, 2))
			for i in 3:
				_arc(Vector2(-2, 2), 15.0 + i * 9.0, -0.72, 0.72, _g if i == 1 else _w, 4.6)
		&"gs_titan_cleave":
			_sword(Vector2(-22, -24), PI * 0.27, 34.0, 13.0)
			_stroke([Vector2(-2, 6), Vector2(8, 14), Vector2(4, 20), Vector2(18, 24), Vector2(15, 30), Vector2(31, 31)], _g, 6.0)
			_poly([Vector2(-14, 30), Vector2(-9, 16), Vector2(-2, 30)], _s)
		&"shadow_dance":
			_crescent(Vector2(0, 2), 30.0, PI * 1.15, PI * 1.85, 8.0, _s)
			_dagger(Vector2(-19, 19), -PI * 0.25, 44.0, 9.0)
			_dagger(Vector2(19, 19), -PI * 0.75, 44.0, 9.0)
		&"execution":
			_dagger(Vector2(0, -31), PI * 0.5, 44.0, 11.0)
			_target(Vector2(0, 21), 13.0)
			_spark(Vector2(20, -6), 6.0)
		&"dg_blade_fan":
			for i in 5:
				var angle := -PI * 0.5 + (i - 2) * 0.44
				_blade(Vector2(0, 26) + Vector2.from_angle(angle) * 16.0, angle, 34.0, 8.0, _w if i % 2 == 0 else _s)
			_disc(Vector2(0, 26), 6.5, _g)
		&"dg_shadow_step":
			_ghost(Vector2(15, 2), 0.45)
			_ghost(Vector2(3, 2), 0.7)
			_poly([Vector2(-30, 2), Vector2(-12, -15), Vector2(-12, -6), Vector2(-3, -6), Vector2(-3, 10), Vector2(-12, 10), Vector2(-12, 19)], _w)
			_puff(Vector2(24, 20))
		&"dg_blade_storm":
			_ring(Vector2.ZERO, 9.0, 3.5, _g)
			for i in 3:
				var angle := TAU * i / 3.0 - PI * 0.5
				_dagger(Vector2.from_angle(angle + 0.9) * 14.0, angle + 2.2, 30.0, 8.0)
		&"ether_orb":
			_trail_dots(Vector2(-31, 12), Vector2(-14, 5))
			_disc(Vector2(5, -1), 19.0, _w)
			_shade_arc(Vector2(5, -1), 13.0, 0.2, PI * 0.95, 5.0)
			_arc(Vector2(5, -1), 26.0, -PI * 0.25, PI * 0.5, _g, 4.0)
			_arc(Vector2(5, -1), 26.0, PI * 0.8, PI * 1.45, _g, 4.0)
		&"arcane_storm":
			_meteor(Vector2(-14, 4), 9.0)
			_meteor(Vector2(13, -2), 11.0)
			_meteor(Vector2(4, 22), 7.0)
		&"st_frost_nova":
			_ring(Vector2.ZERO, 31.0, 3.5, _s)
			_snowflake(Vector2.ZERO, 24.0)
		&"st_blink":
			_hollow_diamond(Vector2(-22, 13), 10.0)
			_trail_dots(Vector2(-12, 8), Vector2(4, -1))
			_star(Vector2(15, -8), 20.0, _w)
			_dot(Vector2(15, -8), 5.0, _g)
		&"st_arcane_beam":
			_poly([Vector2(-10, -12), Vector2(33, -17), Vector2(33, 17), Vector2(-10, 12)], _w)
			_fill([Vector2(-6, -4), Vector2(33, -7), Vector2(33, 7), Vector2(-6, 4)], _g)
			_disc(Vector2(-18, 0), 14.0, _w)
			_shade_arc(Vector2(-18, 0), 8.5, PI * 0.2, PI * 1.0, 4.0)
		&"pierce_shot":
			_ellipse(Vector2(-9, 0), Vector2(6, 22), _s)
			_ellipse(Vector2(11, 0), Vector2(5, 16), _s)
			_arrow(Vector2(-33, 0), Vector2(34, 0), 13.0)
			_streaks(Vector2(-33, -14), 1, 0.0, 12.0)
			_streaks(Vector2(-33, 14), 1, 0.0, 12.0)
		&"arrow_rain":
			_ellipse(Vector2(0, 26), Vector2(26, 6), _s)
			for i in 3:
				var x := -18.0 + i * 18.0
				_arrow(Vector2(x + 7, -31 + (i % 2) * 7.0), Vector2(x, 15 + (i % 2) * 7.0), 9.0)
		&"bw_frost_arrow":
			_arrow(Vector2(-30, 24), Vector2(6, -6), 10.0)
			_snowflake(Vector2(14, -14), 17.0)
		&"bw_retreat":
			_poly([Vector2(-31, -6), Vector2(-14, -22), Vector2(-14, -13), Vector2(8, -13), Vector2(8, 1), Vector2(-14, 1), Vector2(-14, 10)], _w)
			for i in 4:
				var x := 0.0 + i * 9.0
				_poly([Vector2(x, 29), Vector2(x + 4.5, 10 - (i % 2) * 5.0), Vector2(x + 9, 29)], _g if i % 2 == 0 else _s)
		&"bw_star_arrow":
			_streaks(Vector2(-33, 21), 2, 12.0, 9.0, -PI * 0.25)
			_stroke([Vector2(-22, 22), Vector2(6, -6)], _w, 6.0)
			_star(Vector2(13, -13), 21.0, _g)
		# --- Arma del botón de ataque -------------------------------------------------
		&"weapon_0":  # espada y escudo
			_shield(Vector2(-11, 9), 17.0, -0.2)
			_sword(Vector2(-13, 23), -PI * 0.25, 54.0, 10.0)
		&"weapon_1":  # mandoble
			_sword(Vector2(-22, 22), -PI * 0.25, 62.0, 15.0)
			_streaks(Vector2(6, 14), 2, 9.0, 16.0, -PI * 0.25)
		&"weapon_2":  # dagas
			_dagger(Vector2(-19, 19), -PI * 0.25, 46.0, 9.0)
			_dagger(Vector2(19, 19), -PI * 0.75, 46.0, 9.0)
		&"weapon_3":  # bastón
			_stroke([Vector2(-19, 27), Vector2(6, -6)], _w, 7.0)
			_disc(Vector2(11, -13), 12.0, _w)
			_shade_arc(Vector2(11, -13), 7.0, PI * 0.2, PI * 1.0, 3.5)
			_spark(Vector2(-12, -16), 7.0)
			_spark(Vector2(26, 8), 5.0)
		&"weapon_4":  # arco
			_arc(Vector2(-10, 0), 28.0, -PI * 0.42, PI * 0.42, _w, 7.5)
			_line(Vector2(-10, 0) + Vector2.from_angle(-PI * 0.42) * 28.0, Vector2(-16, 0), _s, 2.5)
			_line(Vector2(-10, 0) + Vector2.from_angle(PI * 0.42) * 28.0, Vector2(-16, 0), _s, 2.5)
			_arrow(Vector2(-18, 0), Vector2(31, 0), 11.0)
		# --- Rodar y parpadear ---------------------------------------------------------
		&"dodge":
			_streaks(Vector2(-34, 8), 3, 9.0, 11.0)
			_crescent(Vector2(4, 0), 24.0, PI * 0.75, PI * 2.15, 9.0, _w)
			_poly([Vector2(31, -3), Vector2(31, 19), Vector2(11, 12)], _w)
			_dot(Vector2(4, 0), 6.0, _s)
		&"blink":
			_hollow_diamond(Vector2(-22, 12), 11.0)
			_trail_dots(Vector2(-11, 7), Vector2(5, -1))
			_poly([Vector2(17, -29), Vector2(31, -8), Vector2(17, 13), Vector2(3, -8)], _w)
			_fill([Vector2(17, -29), Vector2(31, -8), Vector2(17, -8)], _s)
		_:
			_disc(Vector2.ZERO, 18.0, _w)


# --- Trazos básicos ------------------------------------------------------------------

static func _p(v: Vector2) -> Vector2:
	return _c + v * _k


static func _pts(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v: Vector2 in list:
		out.append(_p(v))
	return out


## Forma rellena con contorno de tinta.
static func _poly(list: Array, fill: Color) -> void:
	var points := _pts(list)
	var loop := points.duplicate()
	loop.append(points[0])
	_cv.draw_polyline(loop, _ink, OUTLINE * _k, true)
	_cv.draw_colored_polygon(points, fill)


## Relleno sin contorno (sombra o brillo dentro de una forma).
static func _fill(list: Array, color: Color) -> void:
	_cv.draw_colored_polygon(_pts(list), color)


static func _disc(center: Vector2, radius: float, fill: Color) -> void:
	_cv.draw_circle(_p(center), (radius + OUTLINE * 0.5) * _k, _ink)
	_cv.draw_circle(_p(center), radius * _k, fill)


static func _dot(center: Vector2, radius: float, color: Color) -> void:
	_cv.draw_circle(_p(center), radius * _k, color)


static func _stroke(list: Array, color: Color, width: float) -> void:
	UiStyle.icon_line(_cv, _pts(list), color, width * _k)


static func _line(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	_cv.draw_line(_p(from), _p(to), color, width * _k, true)


static func _arc(center: Vector2, radius: float, from: float, to: float, color: Color, width: float) -> void:
	var steps := maxi(8, int(absf(to - from) * 8.0))
	_cv.draw_arc(_p(center), radius * _k, from, to, steps, _ink, (width + OUTLINE) * _k, true)
	_cv.draw_arc(_p(center), radius * _k, from, to, steps, color, width * _k, true)


static func _shade_arc(center: Vector2, radius: float, from: float, to: float, width: float) -> void:
	_cv.draw_arc(_p(center), radius * _k, from, to, 14, _s, width * _k, true)


static func _ring(center: Vector2, radius: float, width: float, color: Color) -> void:
	_arc(center, radius, 0.0, TAU, color, width)


static func _ellipse(center: Vector2, radii: Vector2, fill: Color) -> void:
	var list: Array = []
	for i in 20:
		var angle := TAU * i / 20.0
		list.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	_poly(list, fill)


## Media luna de un tajo: gruesa en el centro y afilada en las puntas.
static func _crescent(center: Vector2, radius: float, from: float, to: float, thick: float, fill: Color) -> void:
	_poly(_crescent_points(center, radius, from, to, thick), fill)


static func _shade_crescent(center: Vector2, radius: float, from: float, to: float, thick: float) -> void:
	_fill(_crescent_points(center, radius, from, to, thick), _s)


static func _crescent_points(center: Vector2, radius: float, from: float, to: float, thick: float) -> Array:
	var list: Array = []
	var steps := 14
	for i in steps + 1:
		list.append(center + Vector2.from_angle(lerpf(from, to, float(i) / steps)) * radius)
	for i in range(steps - 1, 0, -1):
		var t := float(i) / steps
		list.append(center + Vector2.from_angle(lerpf(from, to, t)) * (radius - thick * sin(PI * t)))
	return list


# --- Piezas --------------------------------------------------------------------------

## Hoja: desde `base` hacia `angle`, con punta.
static func _blade(base: Vector2, angle: float, length: float, width: float, fill: Color) -> void:
	var dir := Vector2.from_angle(angle)
	var side := dir.orthogonal() * width * 0.5
	var neck := base + dir * (length - width * 1.1)
	_poly([base + side, neck + side, base + dir * length, neck - side, base - side], fill)


## Espada: empuñadura en `hilt`, hoja hacia `angle`.
static func _sword(hilt: Vector2, angle: float, length: float, width: float) -> void:
	var dir := Vector2.from_angle(angle)
	var side := dir.orthogonal()
	var grip := length * 0.2
	var start := hilt + dir * grip
	_stroke([hilt, start], _s, width * 0.5)
	_blade(start, angle, length - grip, width, _w)
	var neck := start + dir * (length - grip - width * 1.1)
	_fill([start, neck, start + dir * (length - grip), neck - side * width * 0.5, start - side * width * 0.5], _s)
	_stroke([start + side * width * 1.05, start - side * width * 1.05], _g, width * 0.42)
	_disc(hilt, width * 0.3, _g)


## Daga: hoja corta y ancha, guarda pequeña.
static func _dagger(hilt: Vector2, angle: float, length: float, width: float) -> void:
	var dir := Vector2.from_angle(angle)
	var side := dir.orthogonal()
	var grip := length * 0.26
	var start := hilt + dir * grip
	_stroke([hilt, start], _s, width * 0.55)
	_blade(start, angle, length - grip, width, _w)
	var neck := start + dir * (length - grip - width * 1.1)
	_fill([start, neck, start + dir * (length - grip), neck - side * width * 0.5, start - side * width * 0.5], _s)
	_stroke([start + side * width * 0.8, start - side * width * 0.8], _g, width * 0.42)


## Escudo de lágrima, inclinado `lean` radianes.
static func _shield(center: Vector2, size: float, lean: float) -> void:
	var shape := [Vector2(-0.86, -0.9), Vector2(0, -1.08), Vector2(0.86, -0.9), Vector2(0.86, 0.1), Vector2(0.5, 0.72), Vector2(0, 1.12), Vector2(-0.5, 0.72), Vector2(-0.86, 0.1)]
	var list: Array = []
	for v: Vector2 in shape:
		list.append(center + (v * size).rotated(lean))
	_poly(list, _w)
	var half: Array = []
	for v: Vector2 in [Vector2(0, -1.08), Vector2(0.86, -0.9), Vector2(0.86, 0.1), Vector2(0.5, 0.72), Vector2(0, 1.12)]:
		half.append(center + (v * size).rotated(lean))
	_fill(half, _s)
	var boss: Array = []
	for v: Vector2 in [Vector2(0, -0.42), Vector2(0.3, 0), Vector2(0, 0.42), Vector2(-0.3, 0)]:
		boss.append(center + (v * size).rotated(lean))
	_fill(boss, _g)


## Torre almenada (Bastión).
static func _tower(center: Vector2, half: float) -> void:
	var h := half
	_poly([
		Vector2(-h, -h * 1.25), Vector2(-h * 0.5, -h * 1.25), Vector2(-h * 0.5, -h * 0.8), Vector2(-h * 0.2, -h * 0.8), Vector2(-h * 0.2, -h * 1.25),
		Vector2(h * 0.2, -h * 1.25), Vector2(h * 0.2, -h * 0.8), Vector2(h * 0.5, -h * 0.8), Vector2(h * 0.5, -h * 1.25), Vector2(h, -h * 1.25),
		Vector2(h, -h * 0.35), Vector2(h * 0.78, -h * 0.1), Vector2(h * 0.78, h * 1.2), Vector2(-h * 0.78, h * 1.2), Vector2(-h * 0.78, -h * 0.1), Vector2(-h, -h * 0.35),
	].map(func(v: Vector2) -> Vector2: return center + v), _w)
	_fill([Vector2(0, -h * 0.1), Vector2(h * 0.78, -h * 0.1), Vector2(h * 0.78, h * 1.2), Vector2(0, h * 1.2)].map(func(v: Vector2) -> Vector2: return center + v), _s)
	_fill([Vector2(-h * 0.25, h * 1.2), Vector2(-h * 0.25, h * 0.55), Vector2(0, h * 0.3), Vector2(h * 0.25, h * 0.55), Vector2(h * 0.25, h * 1.2)].map(func(v: Vector2) -> Vector2: return center + v), _ink)


## Cuerno de guerra, con la boca hacia la derecha.
static func _horn(at: Vector2) -> void:
	_poly([Vector2(-25, -3), Vector2(2, -15), Vector2(7, 15), Vector2(-25, 4)].map(func(v: Vector2) -> Vector2: return at + v), _w)
	_fill([Vector2(-25, 1), Vector2(4, 1), Vector2(7, 15), Vector2(-25, 4)].map(func(v: Vector2) -> Vector2: return at + v), _s)
	_stroke([at + Vector2(2, -17), at + Vector2(8, 17)], _g, 5.0)
	_stroke([at + Vector2(-13, -10), at + Vector2(-11, 10)], _g, 3.2)


## Flecha de `tail` a `tip`, con plumas.
static func _arrow(tail: Vector2, tip: Vector2, head: float) -> void:
	var dir := (tip - tail).normalized()
	var side := dir.orthogonal()
	_stroke([tail, tip - dir * head * 0.7], _w, head * 0.36)
	for i in 2:
		var at := tail + dir * (2.0 + i * head * 0.42)
		_stroke([at + side * head * 0.5 - dir * head * 0.3, at, at - side * head * 0.5 - dir * head * 0.3], _s, head * 0.26)
	_poly([tip, tip - dir * head + side * head * 0.62, tip - dir * head * 0.72, tip - dir * head - side * head * 0.62], _g)


## Meteoro que cae en diagonal: cabeza redonda y cola afilada.
static func _meteor(at: Vector2, size: float) -> void:
	var tail := Vector2(-1.0, -1.25).normalized()
	var side := tail.orthogonal()
	_poly([at + side * size * 0.92, at + tail * size * 3.0, at - side * size * 0.92], _s)
	_disc(at, size, _w)
	_dot(at + Vector2(size * 0.25, size * 0.25), size * 0.5, _g)


static func _snowflake(center: Vector2, size: float) -> void:
	for i in 3:
		var dir := Vector2.from_angle(PI * i / 3.0 + PI * 0.5)
		_stroke([center - dir * size, center + dir * size], _w, size * 0.2)
	for i in 6:
		var dir := Vector2.from_angle(PI * i / 3.0 + PI * 0.5)
		var at := center + dir * size * 0.62
		_stroke([at + dir.rotated(PI * 0.75) * -size * 0.3, at, at + dir.rotated(-PI * 0.75) * -size * 0.3], _w, size * 0.15)
	_disc(center, size * 0.18, _g)


## Estrella de cuatro puntas.
static func _star(center: Vector2, size: float, fill: Color) -> void:
	var list: Array = []
	for i in 8:
		var radius := size if i % 2 == 0 else size * 0.32
		list.append(center + Vector2.from_angle(TAU * i / 8.0 - PI * 0.5) * radius)
	_poly(list, fill)


static func _spark(center: Vector2, size: float) -> void:
	_star(center, size, _g)


## Líneas de velocidad hacia la derecha (o hacia `angle`).
static func _streaks(from: Vector2, count: int, gap: float, length: float, angle: float = 0.0) -> void:
	var dir := Vector2.from_angle(angle)
	var down := dir.orthogonal()
	for i in count:
		var start := from + down * gap * i + dir * (4.0 if i % 2 == 1 else 0.0)
		_stroke([start, start + dir * (length - (5.0 if i % 2 == 1 else 0.0))], _s, 4.0)


static func _chevron(at: Vector2, size: float) -> void:
	_stroke([at + Vector2(-size, size * 0.7), at + Vector2(0, -size * 0.5), at + Vector2(size, size * 0.7)], _g, 4.5)


## Golpe contra el suelo: cuñas que saltan a los lados.
static func _ground_burst(at: Vector2, half: float) -> void:
	for side: float in [-1.0, 1.0]:
		_poly([at + Vector2(side * 7, 5), at + Vector2(side * half * 0.7, -9), at + Vector2(side * half, 5)], _g)
		_stroke([at + Vector2(side * (half + 5), 5), at + Vector2(side * (half + 12), 5)], _s, 4.0)


## Diana: rombo con cruz (el punto débil).
static func _target(center: Vector2, size: float) -> void:
	_poly([center + Vector2(0, -size), center + Vector2(size * 1.25, 0), center + Vector2(0, size * 0.8), center + Vector2(-size * 1.25, 0)], _g)
	_dot(center + Vector2(0, -size * 0.1), size * 0.3, _ink)


## Silueta que se queda atrás (el paso sombrío).
static func _ghost(at: Vector2, strength: float) -> void:
	var color := Color(_s, _a * strength)
	_cv.draw_colored_polygon(_pts([at + Vector2(-9, 0), at + Vector2(4, -13), at + Vector2(4, 13)]), color)


static func _puff(at: Vector2) -> void:
	_disc(at, 6.0, _s)
	_disc(at + Vector2(-8, 3), 4.5, _s)
	_dot(at, 6.0, _s)


static func _trail_dots(from: Vector2, to: Vector2) -> void:
	for i in 3:
		_disc(from.lerp(to, i / 2.0), 2.4 + i * 1.3, _s if i < 2 else _g)


static func _hollow_diamond(center: Vector2, size: float) -> void:
	var loop := [center + Vector2(0, -size * 1.3), center + Vector2(size * 0.9, 0), center + Vector2(0, size * 1.3), center + Vector2(-size * 0.9, 0), center + Vector2(0, -size * 1.3)]
	_stroke(loop, Color(_s, _a * 0.85), 3.5)
