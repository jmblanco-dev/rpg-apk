class_name VillageProps
extends RefCounted
## Cabañas y adornos de la Aldea de Rama (v1.0.1). Las tres cabañas eran la misma caja con
## el mismo tejado; ahora cada una dice de quién es: la cocina de Brezo (chimenea, toldo y
## huerto), la del aprendiz de guardián (escudo y leñera) y el taller de telas.
##
## Todo son piezas quietas que pasan por `ForestBuilder._put`: `MeshBatcher` las funde por
## celda, así que añadir detalle cuesta triángulos y no llamadas de dibujo. Los sitios y las
## colisiones son los de `RegionOne.VILLAGE_HUTS`.

enum Trade { KITCHEN, GUARD, WEAVER }

const ROOF: Array[Color] = [Color(0.8, 0.44, 0.33), Color(0.5, 0.6, 0.33), Color(0.42, 0.52, 0.72)]
const WALL := Color(0.86, 0.74, 0.56)
const BEAM := Color(0.42, 0.29, 0.21)
const BASE := Color(0.6, 0.59, 0.62)
const DOOR := Color(0.52, 0.34, 0.22)
const GLOW := Color(1.0, 0.86, 0.45)
const CLOTH: Array[Color] = [Color(0.95, 0.42, 0.38), Color(1.0, 0.82, 0.34), Color(0.4, 0.72, 0.95), Color(0.98, 0.95, 0.88)]
## Giro de cada cabaña: la puerta y la ventana quedan del lado de la cámara (+X+Z).
const YAW: Array[float] = [0.45, 1.1, 0.35]
const MAST := Vector3(90.0, 0.0, 78.9)
const GARDEN := Vector3(98.6, 0.0, 71.6)


static func hut(forest: ForestBuilder, at: Vector3, trade: Trade, tint: Color) -> void:
	var yaw := YAW[trade]
	var turn := Basis(Vector3.UP, yaw)
	var put := func(mesh: Mesh, offset: Vector3, size: Vector3, color: Color, shadow: bool = false, tilt: Vector3 = Vector3.ZERO, spin: float = 0.0) -> void:
		forest._put(mesh, at + turn * offset, size, color, yaw + spin, shadow, tilt)
	var box := PropFactory.box()
	var roof := ROOF[trade] * tint
	# Zócalo de piedra, paredes encaladas y entramado de madera.
	put.call(box, Vector3(0, 0.14, 0), Vector3(2.5, 0.3, 2.1), BASE)
	put.call(box, Vector3(0, 0.8, 0), Vector3(2.3, 1.4, 1.9), WALL * tint, true)
	for x: float in [-1.0, 1.0]:
		put.call(box, Vector3(x * 1.13, 0.8, 0.94), Vector3(0.15, 1.4, 0.12), BEAM)
		put.call(box, Vector3(1.14, 0.8, x * 0.92), Vector3(0.12, 1.4, 0.15), BEAM)
	put.call(box, Vector3(1.15, 0.72, 0), Vector3(0.08, 0.1, 1.8), BEAM)
	# Tejado a dos aguas con el alero oscuro asomando y la cumbrera de madera.
	put.call(PropFactory.gable(), Vector3(0, 1.36, 0), Vector3(3.3, 1.22, 2.5), roof.darkened(0.3), true)
	put.call(PropFactory.gable(), Vector3(0, 1.46, 0), Vector3(3.0, 1.24, 2.74), roof)
	for side: float in [-1.0, 1.0]:
		# Hilada clara a media agua: rompe el plano que se ve desde arriba.
		put.call(box, Vector3(side * 0.78, 2.07, 0), Vector3(0.24, 0.05, 2.78), roof.lightened(0.16), false, Vector3(0, 0, -side * 0.69))
	put.call(box, Vector3(0, 2.7, 0), Vector3(0.18, 0.14, 2.9), BEAM)
	# Puerta delante y ventana encendida al costado.
	put.call(box, Vector3(-0.35, 0.72, 0.97), Vector3(0.78, 1.18, 0.07), BEAM)
	put.call(box, Vector3(-0.35, 0.7, 1.01), Vector3(0.6, 1.04, 0.06), DOOR)
	put.call(box, Vector3(-0.35, 0.06, 1.25), Vector3(0.9, 0.12, 0.45), BASE.lightened(0.1))
	put.call(box, Vector3(1.19, 1.02, 0.1), Vector3(0.06, 0.56, 0.62), BEAM)
	put.call(box, Vector3(1.22, 1.02, 0.1), Vector3(0.05, 0.42, 0.48), GLOW)
	match trade:
		Trade.KITCHEN:
			put.call(box, Vector3(-0.75, 2.3, -0.5), Vector3(0.52, 1.5, 0.52), BASE.darkened(0.08), true)
			put.call(box, Vector3(-0.75, 3.08, -0.5), Vector3(0.66, 0.14, 0.66), BASE.lightened(0.12))
			for i in 5:
				put.call(box, Vector3(-0.98 + i * 0.32, 1.3, 1.38), Vector3(0.32, 0.05, 0.95), CLOTH[0] if i % 2 == 0 else CLOTH[3], i == 2, Vector3(0.42, 0, 0))
			put.call(PropFactory.trunk(), Vector3(0.78, 0.36, 1.25), Vector3(0.3, 0.7, 0.3), Color(0.6, 0.42, 0.28), true)
			put.call(PropFactory.blob_lite(1, 0.2), Vector3(0.78, 0.74, 1.25), Vector3(0.27, 0.16, 0.27), Color(0.45, 0.72, 0.32))
		Trade.GUARD:
			# Escudo sobre la puerta y leñera pegada a la pared.
			put.call(PropFactory.trunk(), Vector3(0.55, 1.06, 1.02), Vector3(0.36, 0.1, 0.36), CLOTH[2], false, Vector3(PI * 0.5, 0, 0))
			put.call(PropFactory.trunk(), Vector3(0.55, 1.06, 1.06), Vector3(0.14, 0.12, 0.14), GLOW, false, Vector3(PI * 0.5, 0, 0))
			for i in 6:
				var row := i / 3
				put.call(PropFactory.trunk(), Vector3(1.42, 0.16 + row * 0.25, -0.5 + (i % 3) * 0.28 + row * 0.14), Vector3(0.14, 0.62, 0.14), Color(0.66, 0.48, 0.32).darkened(0.08 * (i % 2)), i == 4, Vector3(0, 0, PI * 0.5))
		Trade.WEAVER:
			# Telas teñidas puestas a secar delante de la pared.
			for x: float in [0.12, 1.12]:
				put.call(box, Vector3(x, 0.66, 1.5), Vector3(0.09, 1.32, 0.09), BEAM)
			put.call(box, Vector3(0.62, 1.3, 1.5), Vector3(1.2, 0.07, 0.07), BEAM)
			for i in 3:
				put.call(box, Vector3(0.32 + i * 0.3, 0.92, 1.53), Vector3(0.26, 0.7 - 0.1 * (i % 2), 0.05), CLOTH[i], i == 1, Vector3(-0.12, 0, 0))
			put.call(PropFactory.trunk(), Vector3(1.5, 0.22, 0.75), Vector3(0.34, 0.42, 0.34), CLOTH[2].darkened(0.2), true)


## Huerto de Brezo junto a la cocina: bancales, coles y flores tras una valla baja.
static func garden(forest: ForestBuilder) -> void:
	var box := PropFactory.box()
	for row in 3:
		forest._put(box, GARDEN + Vector3(0, 0.06, -0.72 + row * 0.72), Vector3(2.5, 0.14, 0.46), Color(0.46, 0.33, 0.24), 0.0, false)
		for k in 4:
			var at := GARDEN + Vector3(-0.95 + k * 0.63, 0.2, -0.72 + row * 0.72)
			if row == 1:
				forest._put(PropFactory.flower(), at - Vector3(0, 0.08, 0), Vector3.ONE * 1.1, CLOTH[k % 3], k, false)
			else:
				forest._put(PropFactory.pebble(k), at, Vector3(0.21, 0.17, 0.21), Color(0.48, 0.76, 0.36) if row == 0 else Color(0.95, 0.55, 0.25), k, false)
	fence(forest, GARDEN + Vector3(-1.6, 0, 1.3), GARDEN + Vector3(1.6, 0, 1.3), 3)
	fence(forest, GARDEN + Vector3(1.6, 0, 1.3), GARDEN + Vector3(1.6, 0, -1.3), 2)
	fence(forest, GARDEN + Vector3(1.6, 0, -1.3), GARDEN + Vector3(-1.6, 0, -1.3), 3)
	forest._add_obstacle(GARDEN + Vector3(-0.6, 0, 0), 1.2, 1.0)
	forest._add_obstacle(GARDEN + Vector3(0.6, 0, 0), 1.2, 1.0)


## Valla de `spans` tramos con sus postes y dos largueros, de un punto a otro.
static func fence(forest: ForestBuilder, from: Vector3, to: Vector3, spans: int) -> void:
	var step := (to - from) / spans
	var yaw := atan2(step.x, step.z)
	for i in spans + 1:
		forest._put(PropFactory.box(), from + step * i + Vector3(0, 0.36, 0), Vector3(0.13, 0.76, 0.13), BEAM.lightened(0.14), yaw, true)
	for i in spans:
		for height: float in [0.3, 0.56]:
			forest._put(PropFactory.box(), from + step * (i + 0.5) + Vector3(0, height, 0), Vector3(0.06, 0.09, step.length()), BEAM.lightened(0.24), yaw, false)


## Mástil con banderines tendidos hasta dos cabañas: el hito de la aldea desde los caminos.
static func bunting(forest: ForestBuilder) -> void:
	forest._put(PropFactory.trunk(), MAST + Vector3(0, 1.75, 0), Vector3(0.12, 3.5, 0.12), BEAM.lightened(0.1), 0.0, true)
	forest._put(PropFactory.pebble(0), MAST + Vector3(0, 3.6, 0), Vector3.ONE * 0.2, GLOW, 0.0, false)
	forest._add_obstacle(MAST, 0.3)
	var top := MAST + Vector3(0, 3.4, 0)
	for index: int in [1, 2]:
		var end := RegionOne.VILLAGE_HUTS[index] + Vector3(0, 2.78, 0)
		var flat := Vector3(end.x - top.x, 0, end.z - top.z)
		var yaw := atan2(-flat.z, flat.x)
		var flags := 8
		var last := top
		for i in flags + 1:
			var t := float(i) / flags
			var point := top.lerp(end, t) - Vector3(0, sin(t * PI) * 0.55, 0)
			if i > 0:
				var span := point - last
				forest._put(PropFactory.box(), (point + last) * 0.5, Vector3(span.length(), 0.035, 0.035), BEAM, yaw, false, Vector3(0, 0, asin(span.y / span.length())))
				# Banderín: el triángulo del hastial boca abajo, algo tumbado hacia la cámara.
				forest._put(PropFactory.gable(), (point + last) * 0.5, Vector3(0.42, 0.46, 0.04), CLOTH[(i + index) % 4], yaw, false, Vector3(PI - 0.35, 0, 0))
			last = point
