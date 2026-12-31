extends RefCounted
## Comprobaciones del trazado del exterior (ForestLayout): lo usan tests/test_forest_layout.gd
## y tools/region/layout_map.gd. Recorre el mapa en una rejilla desde la llegada y mira que
## se pueda llegar a todo lo que importa (fogatas, puertas, higueras, cofres, esquirlas,
## campamentos…) sin atravesar el río, acantilados ni raíces. Los atajos (v0.54.0) cuentan
## como cerrados: todo se alcanza sin ellos, y cada uno tiene su lado bueno (donde se abre)
## y su otro lado al alcance. Los pasos del cántaro (v0.59.0, SapSpots) también: su
## semillero se alcanza sin él y lo que guardan sólo con su raíz.

const STEP := 1.0
const CLEARANCE := 0.5
## Semilla del decorado del bosque (ForestBuilder.layout_seed): sus peñas tienen colisión
## desde la v0.61.0 y no pueden tapar los pasos.
const FOREST_SEED := 31

static var _rock_cells: Dictionary = {}


## Celdas de la rejilla que tapan las peñas de los acantilados (con la holgura del héroe).
static func rock_cells(step: float = STEP, clearance: float = CLEARANCE) -> Dictionary:
	var key := "%s|%s" % [step, clearance]
	if _rock_cells.has(key):
		return _rock_cells[key]
	var cells := {}
	for crag: Dictionary in ForestDecor.crags(FOREST_SEED):
		for circle: Array in ForestDecor.crag_footprint(crag):
			var center: Vector2 = circle[0]
			var reach: float = float(circle[1]) + clearance
			var low := Vector2i(floori((center.x - reach) / step), floori((center.y - reach) / step))
			var high := Vector2i(ceili((center.x + reach) / step), ceili((center.y + reach) / step))
			for x in range(low.x, high.x + 1):
				for y in range(low.y, high.y + 1):
					if Vector2(x, y) * step - center == Vector2.ZERO or (Vector2(x, y) * step).distance_to(center) < reach:
						cells[Vector2i(x, y)] = true
	_rock_cells[key] = cells
	return cells


## Celdas a las que se llega andando desde `start` {Vector2i: true}.
static func flood(start: Vector2, step: float = STEP, clearance: float = CLEARANCE, open: Array = [], grown: Array = []) -> Dictionary:
	var half := RegionOne.HALF_EXTENTS
	var reached := {}
	var first := Vector2i(roundi(start.x / step), roundi(start.y / step))
	var queue: Array[Vector2i] = [first]
	reached[first] = true
	var head := 0
	var limit := Vector2i(int(half.x / step), int(half.y / step))
	var rocks := rock_cells(step, clearance)
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := cell + offset
			if reached.has(next) or absi(next.x) > limit.x or absi(next.y) > limit.y:
				continue
			if ForestLayout.blocked(Vector2(next) * step, clearance) or rocks.has(next):
				continue
			if ForestLayout.gate_blocked(Vector2(next) * step, open, clearance):
				continue
			if ForestLayout.sap_blocked(Vector2(next) * step, grown, clearance):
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
	var behind_sap := sap_chests()
	for table: Dictionary in [RegionOne.SHARDS, RegionOne.CHESTS, RegionOne.SEEDS]:
		for id: StringName in RegionOne.here(table, RegionOne.FOREST, 0):
			if not id in behind_sap:
				list.append([String(id), table[id][2]])
	var camps := RegionOne.camps_for(RegionOne.FOREST, 0)
	for i in camps.size():
		list.append(["campamento %d" % i, camps[i]["at"]])
	for i in RegionOne.CORRUPTION.size():
		list.append(["foco %d" % i, RegionOne.CORRUPTION[i]])
	list.append(["guarida", RegionOne.ROOT_LAIR])
	list.append(["nido", RegionOne.VERMIN_NEST])
	list.append(["cueva", RegionOne.CAVE_DOOR + Vector3(2.6, 0, 0.8)])
	list.append(["templo", RegionOne.TEMPLE_DOOR + Vector3(0.8, 0, 1.6)])
	list.append(["portal", RegionOne.ENTRY])
	list.append(["Rama", RegionOne.RAMA + Vector3(0.6, 0, 1.6)])
	list.append(["Sefi", RegionOne.SEFI + Vector3(1.0, 0, 1.0)])
	for id: StringName in ForestLayout.SHORTCUTS:
		for side: String in ["lever", "back"]:
			var at: Vector2 = ForestLayout.SHORTCUTS[id][side]
			list.append(["%s (%s)" % [id, side], Vector3(at.x, 0, at.y)])
	for id: StringName in RegionOne.FOREST_SECRETS:
		list.append([String(id), RegionOne.FOREST_SECRETS[id]])
	for id: StringName in RegionOne.GLOWCAPS:
		list.append([String(id), RegionOne.GLOWCAPS[id]])
	for id: StringName in SapSpots.here(RegionOne.FOREST, 0):
		list.append(["semillero %s" % id, SapSpots.SPOTS[id]["bed"]])
	# v0.60.0 (SideQuests): palancas del canal, miradores y el círculo de la Penumbra.
	for i in SideQuests.CANAL_GATES.size():
		list.append(["compuerta %d" % i, SideQuests.canal_lever(i) + Vector3(0.8, 0, 0.8)])
	for id: StringName in SideQuests.LOOKOUTS:
		list.append(["mirador %s" % id, SideQuests.LOOKOUTS[id][1]])
	list.append(["puerta del Molino hundido", RegionOne.MILL_DOOR])
	list.append(["dolmen del Túmulo de ceniza", RegionOne.BARROW_DOOR + Vector3(0, 0, 2.0)])
	# v1.2: santuarios de reto y las luces de la senda.
	for id: StringName in Shrines.SHRINES:
		list.append(["santuario %s" % id, Shrines.SHRINES[id]["at"]])
	for mark: Vector3 in Shrines.SHRINES[&"path"]["marks"]:
		list.append(["luz de la senda", mark])
	list.append(["círculo de la Penumbra", SideQuests.DUSK_CENTER + Vector3(2.0, 0, 2.0)])
	return list


## Cofres que guardan los pasos del cántaro del bosque (sólo se alcanzan con su raíz).
static func sap_chests() -> Array[StringName]:
	var list: Array[StringName] = []
	for id: StringName in SapSpots.here(RegionOne.FOREST, 0):
		if SapSpots.SPOTS[id]["chest"] != &"":
			list.append(SapSpots.SPOTS[id]["chest"])
	# v1.2: y las esquirlas que esconden (DawnMirror.SAP_GUARDED).
	for id: StringName in DawnMirror.SAP_GUARDED:
		list.append(id)
	return list


## Celdas a menos de 2 pasos de `point` alcanzadas en `reached`.
static func _near(reached: Dictionary, point: Vector2) -> bool:
	var cell := Vector2i(roundi(point.x / STEP), roundi(point.y / STEP))
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			if reached.has(cell + Vector2i(dx, dz)):
				return true
	return false


## Metros andando de `a` a `b` (rejilla de STEP, INF si no se llega).
static func walk_distance(a: Vector2, b: Vector2, open: Array) -> float:
	var half := RegionOne.HALF_EXTENTS
	var limit := Vector2i(int(half.x / STEP), int(half.y / STEP))
	var first := Vector2i(roundi(a.x / STEP), roundi(a.y / STEP))
	var goal := Vector2i(roundi(b.x / STEP), roundi(b.y / STEP))
	var dist := {first: 0}
	var queue: Array[Vector2i] = [first]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		if (cell - goal).length_squared() <= 4:
			return float(dist[cell]) * STEP
		for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := cell + offset
			if dist.has(next) or absi(next.x) > limit.x or absi(next.y) > limit.y:
				continue
			var point := Vector2(next) * STEP
			if ForestLayout.blocked(point, CLEARANCE) or ForestLayout.gate_blocked(point, open, CLEARANCE) or ForestLayout.sap_blocked(point, [], CLEARANCE):
				continue
			dist[next] = int(dist[cell]) + 1
			queue.append(next)
	return INF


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
		if not _near(reached, point):
			list.append("no se llega a %s (%s)" % [target[0], point])
	# Cada atajo cerrado corta de verdad: entre su palanca y su otro lado, sin él, hay que
	# dar un rodeo largo (o no se llega); abierto, están a un paso.
	for id: StringName in ForestLayout.SHORTCUTS:
		var gate: Dictionary = ForestLayout.SHORTCUTS[id]
		var lever: Vector2 = gate["lever"]
		var back: Vector2 = gate["back"]
		if ForestLayout.gate_blocked(lever, [], 0.3) or ForestLayout.gate_blocked(back, [], 0.3):
			list.append("la palanca o el otro lado de %s caen en la barrera" % id)
		var closed := walk_distance(lever, back, [])
		var opened := walk_distance(lever, back, [id])
		if opened > 20.0:
			list.append("abierto, %s no une sus dos lados (%.0f m)" % [id, opened])
		if closed < opened + 40.0:
			list.append("cerrado, %s no ahorra camino (%.0f m frente a %.0f m)" % [id, closed, opened])
	# Pasos del cántaro: lo de dentro no se alcanza sin la raíz y sí con ella (y el
	# cofre que guarda, también).
	var grown: Array = SapSpots.here(RegionOne.FOREST, 0)
	var opened := flood(Vector2(RegionOne.ENTRY.x, RegionOne.ENTRY.z), STEP, CLEARANCE, [], grown)
	for id: StringName in grown:
		var spot: Dictionary = SapSpots.SPOTS[id]
		var points: Array[Vector3] = [spot["inside"]]
		if spot["chest"] != &"":
			points.append(RegionOne.CHESTS[spot["chest"]][2])
		for shard: StringName in DawnMirror.SAP_GUARDED:
			if DawnMirror.SAP_GUARDED[shard] == id:
				points.append(RegionOne.SHARDS[shard][2])
		for at: Vector3 in points:
			var point := Vector2(at.x, at.z)
			if ForestLayout.blocked(point, 0.3):
				list.append("lo que abre %s está dentro de un obstáculo (%s)" % [id, point])
			elif _near(reached, point):
				list.append("se llega a %s sin regar su semillero (%s)" % [id, point])
			elif not _near(opened, point):
				list.append("ni con la raíz se llega a %s (%s)" % [id, point])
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
