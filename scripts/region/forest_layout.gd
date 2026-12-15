class_name ForestLayout
extends RefCounted
## Trazado del exterior de la región 1 (v0.52.0, mapa de 240 × 200 m): caminos, río con
## puente y vados, acantilados, raíces gigantes y zarzas. Son datos y funciones puras
## (sin nodos ni estado que cambie), así que los usan a la vez el ForestBuilder (colisiones
## y piezas fijas), el generador de trozos en sus hilos (ForestDecor), el minimapa, el
## mapa grande, el panel de viaje y los tests.
##
## La cámara mira desde +X+Z: la aldea (llegada desde la Plaza) está en la esquina
## cercana (+X+Z) y el templo en la lejana (-X-Z). Lo alto va en los lados lejanos.
##
## Rutas (ver docs/REGION1.md, «Mapa grande»):
##   aldea → puente → Bosque marchito → (norte) Cascada · (oeste) Claro de la higuera →
##   cueva · (noroeste) Ciénaga → Templo · (sur) Hondonada húmeda; la Cresta de ceniza
##   (al este del río) por el camino del este, el vado del centro o el vado de la cascada.

## Ancho del agua del río y hueco seco en los cruces (puente y vados).
const RIVER_WIDTH := 5.0
const CROSSING_GAP := 4.5
## Grosor de la colisión de acantilados y raíces.
const CLIFF_THICKNESS := 2.6
const ROOT_THICKNESS := 1.4
## Radio de claro (sin árboles, suelo de camino) alrededor de lugares importantes.
const GLADE_RADIUS := 3.4
## Medio ancho de un camino (hasta donde es camino del todo / hasta donde se difumina).
const PATH_INNER := 0.8
const PATH_OUTER := 1.5

## Caminos: polilíneas en XZ.
const PATHS: Array = [
	# Principal: portal → aldea → puente → Bosque marchito.
	[Vector2(93, 77), Vector2(85, 74.5), Vector2(72, 60), Vector2(60, 50), Vector2(44, 44), Vector2(28, 37.5)],
	# Bosque marchito → Hondonada húmeda (segunda higuera).
	[Vector2(28, 37.5), Vector2(12, 48), Vector2(-2, 57), Vector2(-6, 62), Vector2(-20, 70)],
	# Bosque marchito → Claro de la higuera.
	[Vector2(20, 28), Vector2(0, 32), Vector2(-20, 36), Vector2(-40, 44), Vector2(-53.5, 46.5), Vector2(-67, 34.5)],
	# Hondonada → Claro (rodeo por el sur).
	[Vector2(-20, 70), Vector2(-38, 62), Vector2(-53.5, 46.5)],
	# Claro → cueva.
	[Vector2(-67, 34.5), Vector2(-80, 20), Vector2(-92, 0), Vector2(-100, -12), Vector2(-113, -18)],
	# Bosque marchito → Ciénaga (tercera higuera).
	[Vector2(20, 28), Vector2(10, 14), Vector2(-6, 0), Vector2(-20, -10), Vector2(-28, -14), Vector2(-40, -28)],
	# Ciénaga → Templo.
	[Vector2(-40, -28), Vector2(-52, -48), Vector2(-64, -64), Vector2(-70, -74), Vector2(-78, -88)],
	# Cueva → Templo (por el oeste).
	[Vector2(-100, -12), Vector2(-96, -40), Vector2(-88, -60), Vector2(-78, -80)],
	# Bosque marchito → Cascada.
	[Vector2(20, 28), Vector2(28, 10), Vector2(34, -10), Vector2(38, -35), Vector2(44, -55), Vector2(49.5, -71.5)],
	# Desvío al recinto de espinas.
	[Vector2(29, 7), Vector2(44, 11.5)],
	# Vado del centro → Cresta de ceniza.
	[Vector2(34, -10), Vector2(61, -10), Vector2(80, -22), Vector2(90, -32)],
	# Camino del este: aldea → Cresta (sin cruzar el río).
	[Vector2(85, 74.5), Vector2(98, 48), Vector2(100, 10), Vector2(94, -4), Vector2(80, -22)],
	# Cascada → vado del norte → Cresta.
	[Vector2(49.5, -71.5), Vector2(61, -60), Vector2(76, -48), Vector2(90, -32)],
	# Ciénaga → Cascada (por el escarpe).
	[Vector2(-28, -14), Vector2(-10, -40), Vector2(10, -60), Vector2(30, -74)],
]

## Río: baja del acantilado del norte y sale por el sur, entre el bosque y la aldea.
const RIVER: Array = [
	Vector2(62, -104), Vector2(60, -80), Vector2(61, -60), Vector2(64, -40), Vector2(60, -22),
	Vector2(61, -10), Vector2(58, 10), Vector2(57, 30), Vector2(60, 50), Vector2(63, 72), Vector2(66, 104),
]
const BRIDGES: Array = [Vector2(60, 50)]
const FORDS: Array = [Vector2(61, -10), Vector2(61, -60)]

## Acantilados interiores (los del borde norte y oeste los pone el decorado): la Cresta de
## ceniza, en alto, con tres subidas; el escarpe entre la Ciénaga y la Cascada; y la pared
## de la cascada.
const CLIFFS: Array = [
	[Vector2(68, -76), Vector2(70, -57)],
	[Vector2(71, -49), Vector2(72, -24)],
	[Vector2(72, -14), Vector2(78, -5), Vector2(90, -3)],
	[Vector2(99, -4), Vector2(112, -8)],
	[Vector2(-26, -48), Vector2(-6, -53)],
	# Tras la cascada: la pared de la que cae (el hueco central lo cierran sus rocas).
	[Vector2(16, -90), Vector2(34, -89.2)],
	[Vector2(46, -89.2), Vector2(57.5, -90)],
	[Vector2(12, -58), Vector2(26, -52)],
]

## Raíces gigantes caídas (no se pasan por encima): [inicio, fin].
const ROOTS: Array = [
	[Vector2(-62, -14), Vector2(-54, -6)],
	[Vector2(-62, -40), Vector2(-60, -28)],
	[Vector2(-36, -46), Vector2(-28, -50.5)],
	[Vector2(-30, -6), Vector2(-20, -2)],
]

## Zarzas de Penumbra (como las espinas: hacen daño andando, rodando no): [centro, radio].
## Cierran atajos: la de la Ciénaga deja pasar del escarpe a la raíz.
const BRAMBLES: Array = [
	[Vector2(-27.2, -49.3), 2.0],
]

static var _glades: Array[Vector2] = []


## Centros de los claros: subzonas, fogatas del exterior, higueras y la guarida.
static func glades() -> Array[Vector2]:
	if _glades.is_empty():
		var list: Array[Vector2] = []
		for id: StringName in RegionOne.ZONES:
			list.append(_flat(RegionOne.ZONES[id][1]))
		for id: StringName in RegionOne.WAYPOINTS:
			if RegionOne.WAYPOINTS[id][0] == RegionOne.FOREST:
				list.append(_flat(RegionOne.WAYPOINTS[id][1]))
		for fig in RegionOne.FIGS:
			list.append(_flat(fig))
		list.append(_flat(RegionOne.ROOT_LAIR))
		_glades = list
	return _glades


## 0 = hierba, 1 = camino. `wobble` (ruido de ±0,35) deshace los bordes rectos.
static func path_amount(x: float, z: float, wobble: float = 0.0) -> float:
	var point := Vector2(x, z)
	var amount := 0.0
	for glade in glades():
		var d := point.distance_to(glade)
		if d < GLADE_RADIUS + 1.2:
			amount = maxf(amount, 1.0 - smoothstep(GLADE_RADIUS - 0.4, GLADE_RADIUS + 0.6, d + wobble))
	for path: Array in PATHS:
		amount = maxf(amount, 1.0 - smoothstep(PATH_INNER, PATH_OUTER, polyline_distance(point, path) + wobble))
		if amount >= 1.0:
			break
	return amount


## Lo mismo, pero sólo con los tramos de `paths` (pares [a, b]) y claros de `glade_list`
## que se le pasan: para el generador, que filtra primero los de su trozo.
static func path_amount_in(point: Vector2, paths: Array, glade_list: Array, wobble: float) -> float:
	var amount := 0.0
	for glade: Vector2 in glade_list:
		amount = maxf(amount, 1.0 - smoothstep(GLADE_RADIUS - 0.4, GLADE_RADIUS + 0.6, point.distance_to(glade) + wobble))
	for segment: Array in paths:
		var closest := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
		amount = maxf(amount, 1.0 - smoothstep(PATH_INNER, PATH_OUTER, point.distance_to(closest) + wobble))
	return amount


## Tramos [a, b] de unas polilíneas que pasan a menos de `margin` de un rectángulo.
static func segments_near(rect: Rect2, polylines: Array, margin: float) -> Array:
	var grown := rect.grow(margin)
	var list: Array = []
	for line: Array in polylines:
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var box := Rect2(a, Vector2.ZERO).expand(b)
			if box.intersects(grown, true):
				list.append([a, b])
	return list


static func polyline_distance(point: Vector2, line: Array) -> float:
	var best := INF
	for i in line.size() - 1:
		var closest := Geometry2D.get_closest_point_to_segment(point, line[i], line[i + 1])
		best = minf(best, point.distance_to(closest))
	return best


static func river_distance(point: Vector2) -> float:
	return polyline_distance(point, RIVER)


## ¿Está junto a un puente o un vado? (por ahí el río se cruza)
static func at_crossing(point: Vector2, extra: float = 0.0) -> bool:
	for spot: Vector2 in BRIDGES + FORDS:
		if point.distance_to(spot) < CROSSING_GAP + extra:
			return true
	return false


## ¿No se puede estar aquí (con `clearance` de holgura)? Fuera del mapa, en el río (salvo
## en los cruces), en un acantilado o en una raíz. No cuenta árboles ni piezas sueltas.
static func blocked(point: Vector2, clearance: float = 0.0) -> bool:
	var half := RegionOne.HALF_EXTENTS
	if absf(point.x) > half.x - clearance or absf(point.y) > half.y - clearance:
		return true
	if river_distance(point) < RIVER_WIDTH * 0.5 + clearance and not at_crossing(point):
		return true
	for line: Array in CLIFFS:
		if polyline_distance(point, line) < CLIFF_THICKNESS * 0.5 + clearance:
			return true
	for root: Array in ROOTS:
		var closest := Geometry2D.get_closest_point_to_segment(point, root[0], root[1])
		if point.distance_to(closest) < ROOT_THICKNESS * 0.5 + clearance:
			return true
	return false


## Subzona cuyo estilo de decorado manda en un punto (&"" = bosque entre subzonas) y cuánto
## (1 en el centro, 0 en su borde más 6 m).
static func style_at(point: Vector2) -> Array:
	var best: StringName = &""
	var weight := 0.0
	for id: StringName in RegionOne.ZONES:
		var entry: Array = RegionOne.ZONES[id]
		var reach := float(entry[2]) + 6.0
		var d := point.distance_to(_flat(entry[1]))
		if d < reach:
			var w := 1.0 - smoothstep(float(entry[2]) * 0.6, reach, d)
			if w > weight:
				weight = w
				best = id
	return [best, weight]


## Puntos que el decorado no puede tapar (lo que pone RegionDirector y los sitios fijos).
static func reserved_points() -> Array[Vector3]:
	var list: Array[Vector3] = []
	for table: Dictionary in [RegionOne.SHARDS, RegionOne.CHESTS, RegionOne.SEEDS]:
		for id: StringName in RegionOne.here(table, RegionOne.FOREST, 0):
			list.append(table[id][2])
	list.append_array(RegionOne.CORRUPTION)
	list.append(RegionOne.ROOT_LAIR)
	list.append_array(RegionOne.SLUICE_GATES)
	list.append_array([RegionOne.RAMA, RegionOne.SEFI, RegionOne.SET_STONE, RegionOne.VERMIN_NEST, RegionOne.CAVE_DOOR,
		RegionOne.TEMPLE_DOOR, RegionOne.THORN_POCKET, RegionOne.PLAZA_PORTAL, RegionOne.SLUICE_SOURCE, RegionOne.SLUICE_WHEEL])
	list.append_array(RegionOne.VILLAGE_HUTS)
	for camp: Dictionary in RegionOne.camps_for(RegionOne.FOREST, 0):
		list.append(camp["at"])
	return list


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
