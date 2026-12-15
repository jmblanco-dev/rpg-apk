extends RefCounted
## Comprobaciones del trazado del exterior (ForestLayout): lo usan tests/test_forest_layout.gd
## y tools/region/layout_map.gd. Recorre el mapa en una rejilla desde la llegada y mira que
## se pueda llegar a todo lo que importa (fogatas, puertas, higueras, cofres, esquirlas,
## campamentos…) sin atravesar el río, acantilados ni raíces.

const STEP := 1.0
const CLEARANCE := 0.5


## Celdas a las que se llega andando desde `start` {Vector2i: true}.
static func flood(start: Vector2, step: float = STEP, clearance: float = CLEARANCE) -> Dictionary:
	var half := RegionOne.HALF_EXTENTS
	var reached := {}
	var first := Vector2i(roundi(start.x / step), roundi(start.y / step))
	var queue: Array[Vector2i] = [first]
	reached[first] = true
	var head := 0
	var limit := Vector2i(int(half.x / step), int(half.y / step))
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := cell + offset
			if reached.has(next) or absi(next.x) > limit.x or absi(next.y) > limit.y:
				continue
			if ForestLayout.blocked(Vector2(next) * step, clearance):
				continue
			reached[next] = true
			queue.append(next)
	return reached


## Sitios que tienen que quedar libres y a mano: [nombre, posición].
static func targets() -> Array:
	var list: Array = []
	for id: StringName in RegionOne.WAYPOINTS:
		if RegionOne.WAYPOINTS[id][0] == RegionOne.FOREST:
			list.append(["fogata %s" % id, RegionOne.WAYPOINTS[id][1]])
	for i in RegionOne.FIGS.size():
		list.append(["higuera %d" % i, RegionOne.FIGS[i]])
	for table: Dictionary in [RegionOne.SHARDS, RegionOne.CHESTS, RegionOne.SEEDS]:
		for id: StringName in RegionOne.here(table, RegionOne.FOREST, 0):
			list.append([String(id), table[id][2]])
	var camps := RegionOne.camps_for(RegionOne.FOREST, 0)
	for i in camps.size():
		list.append(["campamento %d" % i, camps[i]["at"]])
	for i in RegionOne.CORRUPTION.size():
		list.append(["foco %d" % i, RegionOne.CORRUPTION[i]])
	list.append(["guarida", RegionOne.ROOT_LAIR])
	list.append(["nido", RegionOne.VERMIN_NEST])
	list.append(["cueva", RegionOne.CAVE_DOOR + Vector3(2.6, 0, 0.8)])
	list.append(["templo", RegionOne.TEMPLE_DOOR + Vector3(0.8, 0, 3.4)])
	list.append(["portal", RegionOne.ENTRY])
	list.append(["Rama", RegionOne.RAMA + Vector3(0.6, 0, 1.6)])
	list.append(["Sefi", RegionOne.SEFI + Vector3(1.0, 0, 1.0)])
	return list


## Problemas encontrados (vacío = todo bien).
static func problems() -> Array[String]:
	var list: Array[String] = []
	var reached := flood(Vector2(RegionOne.ENTRY.x, RegionOne.ENTRY.z))
	for target: Array in targets():
		var at: Vector3 = target[1]
		var point := Vector2(at.x, at.z)
		if ForestLayout.blocked(point, 0.3):
			list.append("%s está dentro de un obstáculo (%s)" % [target[0], point])
			continue
		var cell := Vector2i(roundi(point.x / STEP), roundi(point.y / STEP))
		var found := false
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				if reached.has(cell + Vector2i(dx, dz)):
					found = true
		if not found:
			list.append("no se llega a %s (%s)" % [target[0], point])
	# Ningún camino cruza un obstáculo (salvo el río en sus cruces).
	for path: Array in ForestLayout.PATHS:
		for i in path.size() - 1:
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			var steps := ceili(a.distance_to(b) / 0.5)
			for k in steps + 1:
				var p := a.lerp(b, float(k) / steps)
				if ForestLayout.blocked(p, 0.2):
					list.append("el camino %s→%s pasa por un obstáculo en %s" % [a, b, p.snappedf(0.1)])
					break
	return list
