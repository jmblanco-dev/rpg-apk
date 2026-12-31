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
## Medio ancho del paso seco de cada cruce, medido a lo largo del río (v0.61.0: antes era
## un círculo de 4,5 m y se podía andar por el agua junto al puente). Puente: hasta sus
## barandillas; vado: sus cinco filas de piedras (se cruza en diagonal); tronco y puente de raíces: lo que pisan.
const CROSSING_HALF := {&"bridge": 1.2, &"ford": 1.4, &"log": 0.9, &"roots": 0.9}
## Hasta dónde llega el cruce desde el centro del río (la orilla y un poco más).
const CROSSING_REACH := 4.5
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
	# Principal: portal → aldea → orilla este hacia el norte → puente → Bosque marchito.
	# v0.73.0: el puente estaba a 34 m del atajo del tronco y el atajo no ahorraba nada;
	# ahora está río arriba (al norte del recodo) y el tronco sí acorta hacia la Hondonada.
	[Vector2(93, 77), Vector2(85, 74.5), Vector2(80, 60), Vector2(78, 46), Vector2(77.5, 32), Vector2(73, 21.5), Vector2(64, 18.4), Vector2(57.6, 18), Vector2(51.5, 18.6), Vector2(44, 23), Vector2(36, 30), Vector2(28, 37.5)],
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
	[Vector2(34, -10), Vector2(56.5, -9.6), Vector2(61, -10), Vector2(65.5, -10.4), Vector2(67.6, -20.6), Vector2(73.5, -21.2), Vector2(81, -23.5), Vector2(90, -32)],
	# Camino del este: aldea → Cresta (sin cruzar el río).
	[Vector2(85, 74.5), Vector2(98, 48), Vector2(100, 10), Vector2(94, -4), Vector2(84.5, -13), Vector2(83, -19.5), Vector2(81, -23.5)],
	# Cascada → vado del norte → Cresta.
	[Vector2(49.5, -71.5), Vector2(56.5, -59.6), Vector2(61, -60), Vector2(65.5, -60.4), Vector2(70, -54.5), Vector2(76.5, -52.5), Vector2(76.5, -46), Vector2(90, -32)],
	# Ciénaga → Cascada (por el escarpe).
	[Vector2(-28, -14), Vector2(-10, -40), Vector2(10, -60), Vector2(30, -74)],
	# v0.54.0, atajos (cerrados hasta abrirlos desde su lado; ver SHORTCUTS):
	# Hondonada → tronco sobre el río → aldea.
	[Vector2(-6, 62), Vector2(8, 72), Vector2(30, 80), Vector2(50, 84), Vector2(64, 84), Vector2(74, 82), Vector2(85, 74.5)],
	# Camino de la cueva → raíz seca del sur → Ciénaga.
	[Vector2(-80, 20), Vector2(-70, 4), Vector2(-48, -20), Vector2(-40, -28)],
	# Camino del oeste (cueva → templo) → raíz seca del oeste → Ciénaga.
	[Vector2(-96, -40), Vector2(-78, -36), Vector2(-52, -36), Vector2(-40, -28)],
	# v0.60.0: senda del Claro al círculo de la Penumbra.
	[Vector2(-53.5, 46.5), Vector2(-64, 58), Vector2(-74, 68), Vector2(-78.4, 71.2)],
	# v0.82.0: senda del escarpe a la Hondonada del Draco (cruza el canal del molino).
	[Vector2(10, -60), Vector2(4, -72), Vector2(-1, -82), Vector2(-4, -89)],
]

## Jerarquía de caminos (v1.0.1): cuánto mide cada uno de PATHS, en el mismo orden, respecto
## a PATH_INNER / PATH_OUTER. El de la llegada, el más ancho; los que llevan a las higueras,
## la cueva y el templo, enteros; los rodeos, más estrechos; desvíos, atajos y sendas, medio
## borrados por la hierba (de TRAIL_WIDTH para abajo).
const PATH_WIDTHS: Array[float] = [1.2, 1.0, 1.0, 0.75, 1.0, 1.0, 1.0, 0.75, 1.0, 0.6, 0.75, 0.75, 0.75, 0.75, 0.6, 0.6, 0.6, 0.6, 0.6]
const TRAIL_WIDTH := 0.6
## Lo más camino que llega a ser una senda: la tierra asoma entre la hierba.
const TRAIL_WEAR := 0.5

## Río: baja del acantilado del norte y sale por el sur, entre el bosque y la aldea.
## v1.0: los extremos siguen más allá del borde del mapa (z ±100) hasta fuera del suelo
## exterior (±116): antes el agua se cortaba en recto a 4 m del borde, a la vista.
const RIVER: Array = [
	Vector2(66, -126), Vector2(62, -104), Vector2(60, -80), Vector2(61, -60), Vector2(64, -40), Vector2(60, -22),
	Vector2(61, -10), Vector2(58, 10), Vector2(57, 30), Vector2(60, 50), Vector2(63, 72), Vector2(66, 104), Vector2(71, 126),
]
const BRIDGES: Array = [Vector2(57.6, 18)]
const FORDS: Array = [Vector2(61, -10), Vector2(61, -60)]

## Acantilados interiores (los del borde norte y oeste los pone el decorado): la Cresta de
## ceniza, en alto, con tres subidas; el escarpe entre la Ciénaga y la Cascada; y la pared
## de la cascada.
const CLIFFS: Array = [
	[Vector2(68, -76), Vector2(70, -57)],
	[Vector2(71, -49), Vector2(72, -24)],
	[Vector2(72, -14), Vector2(78, -5), Vector2(90, -3)],
	# v0.59.0: la cara sur de la Cresta tiene un hueco con un derrumbe (paso del cántaro
	# sd_crest); su otra mitad y la cornisa cerrada de detrás van al final (el decorado
	# siembra las rocas por el índice del tramo: así no cambian las de los demás).
	[Vector2(99, -4), Vector2(103.32, -5.33)],
	[Vector2(-26, -48), Vector2(-6, -53)],
	# Tras la cascada: la pared de la que cae (el hueco central lo cierran sus rocas).
	# v1.0: lo alto ya no se sube por el derrumbe del cántaro sino por el sendero del
	# molinero, una escalera estrecha detrás del molino (el hueco al este de este tramo).
	[Vector2(16, -90), Vector2(28.2, -89.45)],
	[Vector2(46, -89.2), Vector2(57.5, -90)],
	[Vector2(12, -58), Vector2(26, -52)],
	# v0.59.0: el resto de la cara de la Cresta y su cornisa; el resto de la pared de la
	# cascada y los lados de lo alto.
	[Vector2(108.68, -6.97), Vector2(112, -8)],
	[Vector2(99, -4), Vector2(98.6, -18), Vector2(112.5, -18.5), Vector2(112, -8)],
	# v1.0: el lado este de lo alto tiene un barranco (paso sd_falls: el árbol que cae y hace
	# de puente hasta la Peña del Alba, sobre el nacimiento de la cascada).
	[Vector2(34, -89.2), Vector2(34.1, -91.8)],
	[Vector2(16, -90), Vector2(15.6, -99)],
	[Vector2(34.3, -97.4), Vector2(34.4, -99)],
	# v1.0: el valle escondido del escarpe norte: una hoya cerrada de roca a la que sólo se
	# entra por una grieta estrecha del sur, tapada por un pino.
	[Vector2(-27.0, -84.0), Vector2(-27.4, -99.5)],
	[Vector2(-27.0, -84.0), Vector2(-34.6, -84.4)],
	[Vector2(-40.0, -84.6), Vector2(-46.0, -84.0), Vector2(-46.4, -99.5)],
]

## Raíces gigantes caídas (no se pasan por encima): [inicio, fin]. Las dos que cierran
## atajos están en SHORTCUTS; a cada lado de ellas, una muralla de raíces vivas obliga a
## dar la vuelta mientras siguen cerradas.
const ROOTS: Array = [
	[Vector2(-36, -46), Vector2(-28, -50.5)],
	# Muralla de la raíz seca del sur.
	[Vector2(-63, -15), Vector2(-74, -26)],
	[Vector2(-74, -26), Vector2(-84, -32)],
	[Vector2(-53, -5), Vector2(-44, 4)],
	[Vector2(-44, 4), Vector2(-38, 14)],
	# Muralla de la raíz seca del oeste.
	[Vector2(-60, -27), Vector2(-60, -21)],
	[Vector2(-60, -21), Vector2(-66, -18)],
	[Vector2(-62.2, -41), Vector2(-64, -52)],
	[Vector2(-64, -52), Vector2(-63, -57)],
	[Vector2(-30, -6), Vector2(-20, -2)],
	# v0.59.0, sitios del cántaro (SapSpots): la cámara sellada de la Ciénaga (su roca
	# tapa el hueco del sur) y el recodo del río (se llega por el puente de raíces).
	[Vector2(-33.5, -36.6), Vector2(-33.5, -45.4)],
	[Vector2(-33.5, -45.4), Vector2(-28, -45.8)],
	[Vector2(-28, -45.8), Vector2(-22.5, -45.4)],
	[Vector2(-22.5, -45.4), Vector2(-22.5, -36.6)],
	[Vector2(-33.5, -36.6), Vector2(-30.4, -36.6)],
	[Vector2(-25.6, -36.6), Vector2(-22.5, -36.6)],
	[Vector2(59.4, 24), Vector2(66, 23.4)],
	[Vector2(66, 23.4), Vector2(72, 25.5)],
	[Vector2(72, 25.5), Vector2(73.2, 33.5)],
	[Vector2(73.2, 33.5), Vector2(71.6, 42)],
	[Vector2(71.6, 42), Vector2(65.5, 42.6)],
	[Vector2(65.5, 42.6), Vector2(60.2, 42.6)],
	# v0.60.0 (SideQuests): la alberca vieja del escarpe (la reja de su lado este la levanta
	# el agua del canal del molino) y el círculo de la Penumbra (un anillo de raíces muertas
	# con una sola entrada, al noreste; se cierra con barrotes durante la Prueba).
	[Vector2(-22, -77), Vector2(-22, -72.4)],
	[Vector2(-22, -67.6), Vector2(-22, -63)],
	[Vector2(-22, -77), Vector2(-34, -77)],
	[Vector2(-34, -77), Vector2(-34, -63)],
	[Vector2(-34, -63), Vector2(-22, -63)],
	[Vector2(-79.64, 74.47), Vector2(-79.98, 78.82)],
	[Vector2(-79.98, 78.82), Vector2(-82.44, 82.43)],
	[Vector2(-82.44, 82.43), Vector2(-86.37, 84.34)],
	[Vector2(-86.37, 84.34), Vector2(-90.73, 84.05)],
	[Vector2(-90.73, 84.05), Vector2(-94.37, 81.63)],
	[Vector2(-94.37, 81.63), Vector2(-96.32, 77.72)],
	[Vector2(-96.32, 77.72), Vector2(-96.08, 73.36)],
	[Vector2(-96.08, 73.36), Vector2(-93.7, 69.69)],
	[Vector2(-93.7, 69.69), Vector2(-89.81, 67.7)],
	[Vector2(-89.81, 67.7), Vector2(-85.45, 67.89)],
	[Vector2(-85.45, 67.89), Vector2(-81.76, 70.23)],
]

## Zarzas de Penumbra (como las espinas: hacen daño andando, rodando no): [centro, radio].
## Cierran atajos: la de la Ciénaga deja pasar del escarpe a la raíz.
const BRAMBLES: Array = [
	[Vector2(-27.2, -49.3), 2.0],
]

## Atajos (v0.54.0): un tramo de camino cerrado por una barrera que sólo se abre desde
## un lado («se abren al volver»). id → {
##   "name": nombre, "kind": &"root" (raíz seca: se quema con el farol) o &"log" (un árbol
##   muerto en la orilla que se empuja y cae sobre el río),
##   "barrier": [a, b] lo que corta el paso mientras está cerrado,
##   "lever": dónde se abre (en el lado bueno), "back": un punto del otro lado (para el aviso
##   «se abre desde el otro lado»), "cross": cruce del río (sólo el tronco) }
## Abiertos, se guardan como bandera `r1_sc_<id>` (RegionState).
const SHORTCUTS := {
	&"sc_log": {"name": "Tronco sobre el río", "kind": &"log", "barrier": [Vector2(64, 79.2), Vector2(64, 88.8)],
		"lever": Vector2(59.6, 85.6), "back": Vector2(68.5, 83.0), "cross": Vector2(64, 84)},
	&"sc_root_south": {"name": "Raíz seca del sur", "kind": &"root", "barrier": [Vector2(-62, -14), Vector2(-54, -6)],
		"lever": Vector2(-55.9, -11.4), "back": Vector2(-59.2, -7.9)},
	&"sc_root_west": {"name": "Raíz seca del oeste", "kind": &"root", "barrier": [Vector2(-62, -40), Vector2(-60, -28)],
		"lever": Vector2(-63.6, -36.0), "back": Vector2(-58.8, -36.0)},
}
const SHORTCUT_WIDTH := {&"root": 1.4, &"log": 1.2}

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
		# v0.82.0: el claro ante la Hondonada del Draco.
		list.append(_flat(RegionOne.LAIR_DOOR + Vector3(0, 0, 3.0)))
		for id: StringName in RegionOne.GUARDIAN_FLAMES:
			if RegionOne.GUARDIAN_FLAMES[id][0] == RegionOne.FOREST:
				list.append(_flat(RegionOne.GUARDIAN_FLAMES[id][2]))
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
	for i in PATHS.size():
		amount = maxf(amount, _worn(polyline_distance(point, PATHS[i]), PATH_WIDTHS[i], wobble))
		if amount >= 1.0:
			break
	return amount


## Cuánto camino hay a `d` metros del eje de uno de ancho `width` (PATH_WIDTHS).
static func _worn(d: float, width: float, wobble: float) -> float:
	var amount := 1.0 - smoothstep(PATH_INNER * width, PATH_OUTER * width, d + wobble * minf(width, 1.0))
	return amount if width > TRAIL_WIDTH else amount * TRAIL_WEAR


## Tramos [a, b, ancho] de los caminos que pasan cerca de un rectángulo.
static func path_segments_near(rect: Rect2, margin: float) -> Array:
	var list: Array = []
	for i in PATHS.size():
		for segment: Array in segments_near(rect, [PATHS[i]], margin):
			list.append([segment[0], segment[1], PATH_WIDTHS[i]])
	return list


## Lo mismo, pero sólo con los tramos de `paths` ([a, b, ancho], path_segments_near) y claros de `glade_list`
## que se le pasan: para el generador, que filtra primero los de su trozo.
static func path_amount_in(point: Vector2, paths: Array, glade_list: Array, wobble: float) -> float:
	var amount := 0.0
	for glade: Vector2 in glade_list:
		amount = maxf(amount, 1.0 - smoothstep(GLADE_RADIUS - 0.4, GLADE_RADIUS + 0.6, point.distance_to(glade) + wobble))
	for segment: Array in paths:
		var closest := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
		amount = maxf(amount, _worn(point.distance_to(closest), segment[2], wobble))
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


## Puentes, vados y los cruces del atajo del tronco y del puente de raíces del cántaro:
## donde el agua no tiene colisión propia. Cada uno: [punto, medio ancho a lo largo del río,
## dirección del río].
static var _crossings: Array = []


static func crossings() -> Array:
	if not _crossings.is_empty():
		return _crossings
	var list: Array = []
	for spot: Vector2 in BRIDGES:
		list.append([spot, CROSSING_HALF[&"bridge"]])
	for spot: Vector2 in FORDS:
		list.append([spot, CROSSING_HALF[&"ford"]])
	for id: StringName in SHORTCUTS:
		if SHORTCUTS[id].has("cross"):
			list.append([SHORTCUTS[id]["cross"], CROSSING_HALF[&"log"]])
	for spot: Vector2 in SapSpots.river_crossings():
		list.append([spot, CROSSING_HALF[&"roots"]])
	# Con la dirección del río en cada uno (at_crossing se llama muchísimo).
	for entry: Array in list:
		entry.append(river_direction(entry[0]))
	_crossings = list
	return list


## ¿Está sobre un puente o un vado? (por ahí el río se cruza). Es una franja que atraviesa
## el río: estrecha a lo largo del agua y hasta las orillas de ancho.
static func at_crossing(point: Vector2, extra: float = 0.0) -> bool:
	for entry: Array in crossings():
		var spot: Vector2 = entry[0]
		if point.distance_squared_to(spot) > 49.0 + extra * extra * 4.0 + extra * 28.0:
			continue
		var along: Vector2 = entry[2]
		var offset := point - spot
		if absf(offset.dot(along)) < float(entry[1]) + extra and absf(offset.dot(along.orthogonal())) < CROSSING_REACH + extra:
			return true
	return false


## El cauce dibujado del río (v0.63.1): una curva suave (Catmull-Rom) que pasa por los
## puntos de RIVER, con una muestra cada RIVER_STEP m. Cada muestra: [centro, dirección
## de la corriente, medio ancho, tramo de RIVER al que pertenece, metros desde el
## nacimiento]. El ancho varía un poco (orillas menos de regla), salvo junto a los cruces,
## donde vuelve a RIVER_WIDTH para que casen las piedras, el puente y la colisión.
const RIVER_STEP := 1.0
static var _river_samples: Array = []


static func river_samples() -> Array:
	if not _river_samples.is_empty():
		return _river_samples
	var list: Array = []
	var travelled := 0.0
	var last := Vector2.INF
	for i in RIVER.size() - 1:
		var p0: Vector2 = RIVER[maxi(i - 1, 0)]
		var p1: Vector2 = RIVER[i]
		var p2: Vector2 = RIVER[i + 1]
		var p3: Vector2 = RIVER[mini(i + 2, RIVER.size() - 1)]
		var steps := maxi(2, ceili(p1.distance_to(p2) / RIVER_STEP))
		var first := 0 if i == 0 else 1
		for k in range(first, steps + 1):
			var t := float(k) / steps
			var point := _catmull(p0, p1, p2, p3, t)
			var ahead := _catmull(p0, p1, p2, p3, minf(t + 0.01, 1.0)) - _catmull(p0, p1, p2, p3, maxf(t - 0.01, 0.0))
			if last != Vector2.INF:
				travelled += last.distance_to(point)
			last = point
			var half := RIVER_WIDTH * 0.5 + 0.28 * sin(travelled * 0.19) + 0.16 * sin(travelled * 0.47 + 1.7)
			# Junto a un cruce, el ancho exacto.
			var near := INF
			for entry: Array in crossings():
				near = minf(near, point.distance_to(entry[0]))
			half = lerpf(RIVER_WIDTH * 0.5, half, smoothstep(3.5, 7.0, near))
			list.append([point, ahead.normalized(), half, i, travelled])
	_river_samples = list
	return list


## Los centros de river_samples como polilínea (la arena de las orillas sigue la curva).
static func river_curve() -> Array:
	var points: Array = []
	for sample: Array in river_samples():
		points.append(sample[0])
	return points


static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## ¿Pisa agua del río? (v0.63.0) Sólo pasa en los vados: el puente, el tronco y el
## puente de raíces van por encima, y fuera de los cruces el río tiene colisión.
## v1.0: sobre las piedras del vado se va en seco; sólo fuera de su franja se pisa agua.
static func wading(point: Vector2) -> bool:
	for spot: Vector2 in FORDS:
		if point.distance_to(spot) > RIVER_WIDTH:
			continue
		var along := river_direction(spot)
		if absf((point - spot).dot(along.orthogonal())) < RIVER_WIDTH * 0.5 and absf((point - spot).dot(along)) > FORD_STONES_HALF:
			return true
	return false


## Medio ancho de la franja de piedras de un vado (a lo largo del río).
const FORD_STONES_HALF := 0.9


## ¿Pisa el agua del arroyo de la cascada? (se vadea por cualquier sitio).
static func in_fall_stream(point: Vector2) -> bool:
	return polyline_distance(point, RegionOne.FALL_STREAM) < RegionOne.FALL_STREAM_WIDTH * 0.5


## Tramos de colisión del río (v0.62.1): [desde, hasta] a lo largo del cauce, cortados donde
## hay un cruce. Se alargan RIVER_JOINT m sólo en las juntas entre tramos (para que en las
## curvas no quede un hueco), nunca hacia un cruce. En la v0.61.0 se alargaban también
## hacia los cruces, y eso cerraba el paso del puente y del tronco.
const RIVER_JOINT := 1.2


static func river_collision_runs() -> Array:
	var runs: Array = []
	for i in RIVER.size() - 1:
		var a: Vector2 = RIVER[i]
		var b: Vector2 = RIVER[i + 1]
		var direction := (b - a).normalized()
		var steps := ceili(a.distance_to(b) * 4.0)
		var run_start := -1
		for k in steps + 1:
			var open := at_crossing(a.lerp(b, float(k) / steps))
			var last := k == steps
			if not open and run_start < 0:
				run_start = k
			if run_start >= 0 and (open or last):
				# El borde con un cruce, a medio paso entre la muestra seca y la abierta.
				var from := a.lerp(b, maxf(0.0, run_start - 0.5) / steps)
				var to := a.lerp(b, (k - 0.5 if open else float(k)) / steps)
				# Sólo en las juntas de la línea del río (principio o fin del tramo).
				if run_start == 0 and i > 0:
					from -= direction * RIVER_JOINT
				if last and not open and i < RIVER.size() - 2:
					to += direction * RIVER_JOINT
				if from.distance_to(to) > 0.05:
					runs.append([from, to])
				run_start = -1
	return runs


## Dirección del río (unitaria, aguas abajo) en el tramo más cercano a `at`.
static func river_direction(at: Vector2) -> Vector2:
	var best := INF
	var direction := Vector2.DOWN
	for i in RIVER.size() - 1:
		var closest := Geometry2D.get_closest_point_to_segment(at, RIVER[i], RIVER[i + 1])
		if at.distance_to(closest) < best:
			best = at.distance_to(closest)
			direction = ((RIVER[i + 1] as Vector2) - (RIVER[i] as Vector2)).normalized()
	return direction


## v0.79.0: el borde del bosque ya no es un rectángulo de esquinas vivas: las esquinas
## se redondean con este radio (las peñas, el bosque de fuera, el talud y la colisión
## siguen la curva).
const CORNER_RADIUS := 18.0


## Distancia con signo al borde jugable (negativa dentro). En los lados es la misma que la
## del rectángulo de antes; sólo cambian las esquinas.
static func edge_distance(point: Vector2) -> float:
	var half := RegionOne.HALF_EXTENTS
	var q := Vector2(absf(point.x), absf(point.y)) - (half - Vector2.ONE * CORNER_RADIUS)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - CORNER_RADIUS


static func inside(point: Vector2, margin: float = 0.0) -> bool:
	return edge_distance(point) < -margin


## Centro del arco de la esquina en la que cae un punto (Vector2.INF si no está en una).
static func corner_center(point: Vector2) -> Vector2:
	var inner := RegionOne.HALF_EXTENTS - Vector2.ONE * CORNER_RADIUS
	if absf(point.x) <= inner.x or absf(point.y) <= inner.y:
		return Vector2.INF
	return Vector2(signf(point.x) * inner.x, signf(point.y) * inner.y)


## ¿No se puede estar aquí (con `clearance` de holgura)? Fuera del mapa, en el río (salvo
## en los cruces), en un acantilado o en una raíz. No cuenta árboles ni piezas sueltas.
## v1.0: las peñas de detrás de la cortina (ForestBuilder._build_grotto, su colisión) cierran
## lo de detrás de la cascada: lo alto sólo se alcanza por arriba.
const FALLS_BACK := Rect2(34.8, -89.2, 10.4, 2.4)


static func blocked(point: Vector2, clearance: float = 0.0) -> bool:
	if edge_distance(point) > -clearance:
		return true
	if FALLS_BACK.grow(clearance).has_point(point):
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
	return plateau_wall(point, clearance)


## ¿Lo corta la barrera de un atajo cerrado? `open`: ids de los atajos ya abiertos.
static func gate_blocked(point: Vector2, open: Array = [], clearance: float = 0.0) -> bool:
	for id: StringName in SHORTCUTS:
		if id in open:
			continue
		var gate: Dictionary = SHORTCUTS[id]
		var closest := Geometry2D.get_closest_point_to_segment(point, gate["barrier"][0], gate["barrier"][1])
		if point.distance_to(closest) < float(SHORTCUT_WIDTH[gate["kind"]]) * 0.5 + clearance:
			return true
	return false


## ¿Lo corta un paso del cántaro todavía cerrado? `grown`: semilleros ya regados. Los
## pasos de trepar (&"ledge") se cuentan abiertos al regarlos: la raíz lleva al otro lado.
static func sap_blocked(point: Vector2, grown: Array = [], clearance: float = 0.0) -> bool:
	for id: StringName in SapSpots.here(RegionOne.FOREST, 0):
		if id in grown:
			continue
		var bar := SapSpots.barrier(id)
		var closest := Geometry2D.get_closest_point_to_segment(point, bar[0], bar[1])
		if point.distance_to(closest) < float(bar[2]) * 0.5 + clearance:
			return true
	return false


## Barreras de los atajos y de los pasos del cántaro como pares [a, b] (para que el
## decorado no las tape).
static func gate_pairs() -> Array:
	var list: Array = []
	for id: StringName in SHORTCUTS:
		list.append(SHORTCUTS[id]["barrier"])
	for id: StringName in SapSpots.here(RegionOne.FOREST, 0):
		var bar := SapSpots.barrier(id)
		list.append([bar[0], bar[1]])
	return list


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


## Lomas del bosque (v0.85.0): llanos de tierra más altos con escalera y tobogán. Sin
## árboles encima (ForestDecor). v0.99.0: la del cofre es un rellano de tierra caída al pie
## del escarpe entre la marisma y la cascada: su fondo se apoya en la roca, se sube por la
## escalera de troncos del sur y se baja resbalando por el tobogán del este, más corto.
static func hills() -> Array[Terrace]:
	# v1.0.2: los sitios tranquilos se suben por una escala (Ladder), no andando: así ningún
	# enemigo llega arriba. Antes, escalera de troncos y tobogán.
	var scarp := Terrace.make(Rect2(-19.0, -50.0, 7.0, 5.0), 1.5).add_ladder(Terrace.Side.SOUTH, -1.6)
	var list: Array[Terrace] = [scarp, falls_top(), dawn_rock()]
	for index in PLATEAUS.size():
		list.append(plateau(index))
	# v1.0: cada mirador está en una loma baja con su escalera (se sube a mirar).
	for id: StringName in LOOKOUT_HILLS:
		var at: Vector3 = SideQuests.LOOKOUTS[id][1]
		var plan: Array = LOOKOUT_HILLS[id]
		var area: Rect2 = plan[1]
		area.position += Vector2(at.x, at.z)
		var side: int = plan[0]
		# La escalera, siempre a la altura del poste, aunque el llano no esté centrado en él.
		var offset := at.x - area.get_center().x if side in [Terrace.Side.NORTH, Terrace.Side.SOUTH] else at.z - area.get_center().y
		list.append(Terrace.make(area, LOOKOUT_HEIGHT).add_ladder(side, offset))
	return list


## Estilo de cada loma: las mesetas de lo alto de la cascada, entre peñas, y las lomas de
## los miradores llevan menos adorno (presupuesto de triángulos: docs/AUDIT_V1.md §15).
static func hill_style(hill: Terrace) -> Dictionary:
	if is_plateau(hill.rect):
		return TerraceBuilder.plateau_earth(hill.height, plateau_buried(hill.rect))
	if hill.height >= FALLS_TOP_HEIGHT - 0.01:
		return TerraceBuilder.sparse_earth(1000.0, 0.0)
	if is_equal_approx(hill.height, LOOKOUT_HEIGHT):
		return TerraceBuilder.lookout_earth()
	return TerraceBuilder.EARTH


## v1.0: miradores en loma: lado de su escalera y llano de arriba, medido desde el poste.
## v1.0.1: cada uno con su planta; antes eran cuatro cuadrados iguales (el de la Ciénaga está junto
## al camino y el de la Cresta, en su cornisa).
const LOOKOUT_HILLS := {
	&"withered": [Terrace.Side.SOUTH, Rect2(-3.9, -2.3, 6.4, 4.5)],
	&"waterfall": [Terrace.Side.SOUTH, Rect2(-2.2, -4.2, 4.5, 6.5)],
	&"fig_glade": [Terrace.Side.EAST, Rect2(-3.0, -3.0, 5.3, 5.3)],
	&"hollow": [Terrace.Side.NORTH, Rect2(-3.4, -2.3, 5.8, 4.7)],
}
const LOOKOUT_HEIGHT := 1.3
## Lo alto de la cascada (v1.0): una meseta de verdad, en el hueco entre las peñas de
## detrás de la pared. Se sube por el sendero del molinero (la escalera del sur, junto al
## lado este) y, regando el semillero, el árbol seco cae al este y hace de puente.
const FALLS_TOP := Rect2(17.4, -98.4, 16.0, 7.6)
const FALLS_TOP_HEIGHT := 2.4
## Eje de la escalera del sendero del molinero.
const MILLER_STAIR_X := 30.6
## La Peña del Alba: donde nace la cascada, al otro lado del barranco.
const DAWN_ROCK := Rect2(36.2, -98.2, 9.6, 7.0)
## El puente del árbol caído (fila de z, ancho).
const DAWN_BRIDGE_Z := -94.6
const DAWN_BRIDGE_WIDTH := 1.4


## La meseta de la Cresta (v1.0.2): toda la Cresta de ceniza, 2,4 m por encima del valle. Es
## la primera zona entera en alto: su fogata y sus dos campamentos quedan arriba y se pelea
## allí. Se sube andando por tres escalinatas, una por cada camino que llega (el del vado del
## centro por el oeste, el del este por el sur y el del vado del norte por el norte), y por
## ellas suben y bajan también los enemigos. El suelo de arriba es el del bosque, levantado
## (ForestDecor.ground_height); el talud y las escalinatas, de TerraceBuilder.
## Antes (v1.0.1) aquí sólo había una cornisa de 5 × 14 m pegada a la pared del río: el
## mirador de Sefi y su cofre siguen en ese sitio, ahora el balcón de la meseta.
const CREST := Rect2(73.5, -47.0, 44.5, 27.5)
const CREST_HEIGHT := 2.4
## El tramo de la pared del río donde estaba la cornisa: sus peñas son más bajas (el pretil).
const CREST_BALCONY := Rect2(73.6, -41.0, 5.4, 14.0)
## Mesetas y cornisas (v1.0.2): suelo del bosque levantado. El de los trozos sube en ellas y
## el decorado se coloca arriba (lo leen los hilos que generan los trozos: sólo datos).
##   stairs:   escalinatas [lado, dónde (x o z del mundo), ancho]: se suben andando.
##   ladders:  escalas [lado, dónde, ¿de cuerda?, id]: con el botón de acción.
##   openings: huecos del borde [lado, dónde, ancho] hacia la pieza vecina del mismo alto.
##   buried:   caras pegadas a roca o al borde del mapa (sin talud adornado).
## El valle es un cuenco: sube hacia el norte (Cresta, Cascada) y el oeste (cueva, Templo).
const _N := Terrace.Side.NORTH
const _S := Terrace.Side.SOUTH
const _E := Terrace.Side.EAST
const _W := Terrace.Side.WEST
const LEDGE_HEIGHT := 1.2
const TEMPLE_GRADE := Rect2(-96.0, -97.0, 36.0, 29.0)
const CAVE_SHELF := Rect2(-119.0, -24.0, 12.0, 12.0)
const WEST_LEDGE := Rect2(-119.0, -66.0, 4.5, 42.0)
const WEST_LEDGE_END := Rect2(-114.5, -66.0, 22.5, 4.0)
const MILL_LANDING := Rect2(28.8, -90.4, 5.6, 5.2)
const ARRIVAL := Rect2(89.5, 73.5, 13.0, 11.5)
const HOLLOW_BANKS: Array[Rect2] = [Rect2(-33.0, 51.5, 22.0, 3.5), Rect2(-44.0, 66.0, 3.5, 16.0)]
const PLATEAUS: Array = [
	# N1 · Meseta de la Cresta.
	{"id": &"crest", "rect": CREST, "height": CREST_HEIGHT, "buried": [_W, _E],
		"stairs": [[_W, -21.2, 3.0], [_S, 83.0, 3.2], [_N, 76.5, 3.0]]},
	# N2 · Gradas del Templo: la primera grada, con el campamento de la entrada; el zócalo
	# del templo (ForestBuilder.temple_plinth) es la segunda, encima.
	{"id": &"temple", "rect": TEMPLE_GRADE, "height": LEDGE_HEIGHT, "buried": [_N],
		"stairs": [[_S, -66.4, 3.4], [_S, -84.0, 3.4]]},
	# N3 · Repisa de la cueva: la boca, sobre un escalón. El campamento del camino, abajo.
	{"id": &"cave", "rect": CAVE_SHELF, "height": LEDGE_HEIGHT, "buried": [_W],
		"stairs": [[_E, -15.2, 3.0]], "openings": [[_N, -116.75, 4.5]]},
	# R3 · Cornisa del oeste: de la repisa de la cueva hacia el templo, pegada al borde del
	# mapa; acaba en una escala de cuerda sobre el camino del oeste, ya pasados sus dos
	# campamentos.
	{"id": &"west_ledge", "rect": WEST_LEDGE, "height": LEDGE_HEIGHT, "buried": [_W],
		"openings": [[_S, -116.75, 4.5], [_E, -64.0, 4.0]]},
	{"id": &"west_ledge_end", "rect": WEST_LEDGE_END, "height": LEDGE_HEIGHT,
		"openings": [[_W, -64.0, 4.0]], "ladders": [[_E, -64.0, true, &"west_ledge"]]},
	# N4 · Rellano del molino: el nivel intermedio bajo lo alto de la cascada; de él sale la
	# escala del molinero.
	{"id": &"mill", "rect": MILL_LANDING, "height": LEDGE_HEIGHT, "buried": [_N],
		"stairs": [[_S, 31.6, 2.6]], "openings": [[_N, MILLER_STAIR_X, 3.2]]},
	# N5 · Balcón de llegada: el portal, sobre una terraza baja que mira a la aldea.
	{"id": &"arrival", "rect": ARRIVAL, "height": LEDGE_HEIGHT, "stairs": [[_W, 75.9, 3.2]]},
	# N6 · Ribazos de la Hondonada: dos taludes bajos al norte y al oeste; no se suben.
	{"id": &"bank_north", "rect": HOLLOW_BANKS[0], "height": 0.8},
	{"id": &"bank_west", "rect": HOLLOW_BANKS[1], "height": 0.8},
]
## Lo que el suelo levantado sobresale del llano (queda bajo el borde del talud) y lo que
## va por encima de la tapa del talud, para que no parpadeen.
const PLATEAU_GROW := 0.25
const PLATEAU_SKIN := 0.05
## Lo que avanza una escalinata por cada metro que sube.
const STAIR_SLOPE := 1.92


static func crest() -> Terrace:
	return plateau(0)


static func plateau_named(id: StringName) -> Terrace:
	for index in PLATEAUS.size():
		if PLATEAUS[index]["id"] == id:
			return plateau(index)
	return null


static func is_plateau(area: Rect2) -> bool:
	for entry: Dictionary in PLATEAUS:
		if entry["rect"] == area:
			return true
	return false


static func plateau_buried(area: Rect2) -> Array:
	for entry: Dictionary in PLATEAUS:
		if entry["rect"] == area:
			return entry.get("buried", [])
	return []


static func _along(side: int) -> bool:
	return side == _S or side == _N


static func plateau(index: int) -> Terrace:
	var entry: Dictionary = PLATEAUS[index]
	var area: Rect2 = entry["rect"]
	var terrace := Terrace.make(area, entry["height"])
	var center := area.get_center()
	for stair: Array in entry.get("stairs", []):
		terrace.add_stairs(stair[0], float(stair[1]) - (center.x if _along(stair[0]) else center.y), stair[2], float(entry["height"]) * STAIR_SLOPE)
	for gap: Array in entry.get("openings", []):
		terrace.add_opening(gap[0], float(gap[1]) - (center.x if _along(gap[0]) else center.y), gap[2])
	for ladder: Array in entry.get("ladders", []):
		terrace.add_ladder(ladder[0], float(ladder[1]) - (center.x if _along(ladder[0]) else center.y), ladder[2], ladder[3])
	return terrace


## ¿Corta el paso el borde de una meseta? Sólo se cruza por sus escalinatas, sus huecos y
## sus escalas fijas (las de cuerda cuentan como cerradas: se sueltan desde arriba).
static func plateau_wall(point: Vector2, clearance: float = 0.0) -> bool:
	for entry: Dictionary in PLATEAUS:
		var area: Rect2 = entry["rect"]
		var band := 0.55 + clearance
		if not area.grow(band).has_point(point) or area.grow(-band).has_point(point):
			continue
		var gaps: Array = []
		gaps.append_array(entry.get("stairs", []))
		gaps.append_array(entry.get("openings", []))
		for ladder: Array in entry.get("ladders", []):
			if not ladder[2]:
				gaps.append([ladder[0], ladder[1], 1.6])
		var open := false
		for gap: Array in gaps:
			var half := float(gap[2]) * 0.5 - clearance
			match int(gap[0]):
				_S:
					open = absf(point.x - float(gap[1])) < half and point.y > area.end.y - band
				_N:
					open = absf(point.x - float(gap[1])) < half and point.y < area.position.y + band
				_E:
					open = absf(point.y - float(gap[1])) < half and point.x > area.end.x - band
				_:
					open = absf(point.y - float(gap[1])) < half and point.x < area.position.x + band
			if open:
				break
		if not open:
			return true
	return false


## Alto de la meseta que hay en `point` (0 si ninguna).
static func plateau_at(point: Vector2) -> float:
	var best := 0.0
	for entry: Dictionary in PLATEAUS:
		if (entry["rect"] as Rect2).has_point(point):
			best = maxf(best, entry["height"])
	return best


## Lo que sube el suelo de los trozos en `point`.
static func plateau_lift(point: Vector2) -> float:
	var best := 0.0
	for entry: Dictionary in PLATEAUS:
		if (entry["rect"] as Rect2).grow(PLATEAU_GROW).has_point(point):
			best = maxf(best, float(entry["height"]) + PLATEAU_SKIN)
	return best


## Distancia al borde de la meseta más cercana (por dentro o por fuera); INF si está lejos.
static func plateau_edge_distance(point: Vector2) -> float:
	var best := INF
	for entry: Dictionary in PLATEAUS:
		var area: Rect2 = entry["rect"]
		if not area.grow(6.0).has_point(point):
			continue
		var inside := minf(minf(point.x - area.position.x, area.end.x - point.x), minf(point.y - area.position.y, area.end.y - point.y))
		if inside >= 0.0:
			best = minf(best, inside)
		else:
			var dx := maxf(maxf(area.position.x - point.x, point.x - area.end.x), 0.0)
			var dz := maxf(maxf(area.position.y - point.y, point.y - area.end.y), 0.0)
			best = minf(best, Vector2(dx, dz).length())
	return best


static func falls_top() -> Terrace:
	var center := FALLS_TOP.get_center()
	return Terrace.make(FALLS_TOP, FALLS_TOP_HEIGHT) \
		.add_ladder(Terrace.Side.SOUTH, MILLER_STAIR_X - center.x) \
		.add_opening(Terrace.Side.EAST, DAWN_BRIDGE_Z - center.y, DAWN_BRIDGE_WIDTH)


static func dawn_rock() -> Terrace:
	return Terrace.make(DAWN_ROCK, FALLS_TOP_HEIGHT) \
		.add_opening(Terrace.Side.WEST, DAWN_BRIDGE_Z - DAWN_ROCK.get_center().y, DAWN_BRIDGE_WIDTH)


## El tronco caído entre lo alto y la Peña (sólo existe cuando cae: Ground.add).
static func dawn_bridge() -> Terrace:
	var west := FALLS_TOP.end.x - 0.4
	var east := DAWN_ROCK.position.x + 0.4
	var area := Rect2(west, DAWN_BRIDGE_Z - DAWN_BRIDGE_WIDTH * 0.5, east - west, DAWN_BRIDGE_WIDTH)
	return Terrace.make(area, FALLS_TOP_HEIGHT) \
		.add_opening(Terrace.Side.WEST, 0.0, DAWN_BRIDGE_WIDTH) \
		.add_opening(Terrace.Side.EAST, 0.0, DAWN_BRIDGE_WIDTH)


## Puntos que el decorado no puede tapar (lo que pone RegionDirector y los sitios fijos).


static func reserved_points() -> Array[Vector3]:
	var list: Array[Vector3] = []
	for table: Dictionary in [RegionOne.SHARDS, RegionOne.CHESTS, RegionOne.SEEDS]:
		for id: StringName in RegionOne.here(table, RegionOne.FOREST, 0):
			list.append(table[id][2])
	list.append_array(RegionOne.CORRUPTION)
	list.append(RegionOne.ROOT_LAIR)
	list.append_array(RegionOne.SLUICE_GATES)
	list.append_array([RegionOne.RAMA, RegionOne.SEFI, RegionOne.SET_STONE, RegionOne.MILL_DOOR, RegionOne.BARROW_DOOR, RegionOne.BARROW_DOOR + Vector3(0, 0, 2.6), Shrines.SHRINES[&"time"]["at"], Shrines.SHRINES[&"poise"]["at"], Shrines.SHRINES[&"path"]["at"], RegionOne.MIRROR_FRAME, RegionOne.DAWN_DOOR, RegionOne.VERMIN_NEST, RegionOne.CAVE_DOOR,
		RegionOne.TEMPLE_DOOR, RegionOne.LAIR_DOOR, RegionOne.THORN_POCKET, RegionOne.GREAT_DEADWOOD, RegionOne.ASH_CAIRN, RegionOne.PLAZA_PORTAL, RegionOne.SLUICE_SOURCE, RegionOne.SLUICE_WHEEL])
	list.append_array(RegionOne.VILLAGE_HUTS)
	for camp: Dictionary in RegionOne.camps_for(RegionOne.FOREST, 0):
		list.append(camp["at"])
	list.append_array(RegionOne.FOREST_SECRETS.values())
	list.append_array(RegionOne.GLOWCAPS.values())
	for id: StringName in SHORTCUTS:
		var lever: Vector2 = SHORTCUTS[id]["lever"]
		list.append(Vector3(lever.x, 0, lever.y))
	for id: StringName in SapSpots.here(RegionOne.FOREST, 0):
		list.append(SapSpots.SPOTS[id]["bed"])
		list.append(SapSpots.SPOTS[id]["gate"])
	# v0.60.0 (SideQuests): el canal (cada 3 m), la alberca, los miradores y el círculo de la
	# Penumbra entero (sin árboles dentro: es una arena).
	var course := SideQuests.canal_course()
	for i in course.size() - 1:
		var steps := ceili(course[i].distance_to(course[i + 1]) / 3.0)
		for k in steps:
			list.append(course[i].lerp(course[i + 1], float(k) / steps))
	for i in SideQuests.CANAL_GATES.size():
		list.append(SideQuests.canal_lever(i))
	list.append(SideQuests.POOL_WHEEL)
	list.append(SideQuests.POOL_BASIN)
	list.append(SapSpots.SPOTS[&"sd_canal"]["inside"] + Vector3(-2.0, 0, -3.0))
	for id: StringName in SideQuests.LOOKOUTS:
		list.append(SideQuests.LOOKOUTS[id][1])
	list.append(SideQuests.DUSK_CENTER)
	for k in 7:
		var angle := TAU * k / 7.0
		list.append(SideQuests.DUSK_CENTER + Vector3(cos(angle), 0, sin(angle)) * 4.6)
	list.append(SideQuests.DUSK_GATE)
	list.append_array(ForestDressing.reserved())
	return list


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
