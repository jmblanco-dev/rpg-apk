class_name TempleLayout
extends RefCounted
## Planta del Templo del Bosque como mazmorra (v0.55.0, fase 4 del brief): cada piso es una
## rejilla de 3 × 3 salas de 18 m (54 × 54 m) unidas por puertas. Datos puros: el
## TempleBuilder los dibuja, RegionDirector los juega y `solve()` comprueba que ningún
## orden de gastar llaves deje al jugador atascado.
##
## Celdas Vector2i(columna, fila): x = −27 + 18·(c + ½), z = −27 + 18·(f + ½). La cámara mira
## desde +X+Z: la llegada está en la sala (2, 2), la más cercana, y la escalera en la (0, 0),
## la del fondo. Entre dos salas vecinas sin puerta hay muro.

const HALF := 27.0
const ROOM := 18.0
const GRID := 3
const DOOR_WIDTH := 2.8

## Puertas: id → [piso, sala a, sala b, tipo, abierta si (condición de RegionState)].
##   &"open": hueco libre.  &"lock": llave pequeña.  &"seal": la abre el puzzle de la
##   condición.  &"boss": llave grande.  La condición de &"lock" y &"boss" es para las
##   partidas que ya habían pasado por ahí antes de la v0.55.0 (vencido el jefe).
##   v0.56.0, pasos del Cántaro de savia (la condición es su semillero, SEEDS):
##   &"pit": sima ante el hueco (crece un puente de raíz).  &"ledge": muro derrumbado
##   (crece una raíz para trepar).  &"stone": roca en el hueco (la raíz la empuja).
##   &"grate": reja (la raíz la levanta).
##   v0.73.0: cada candado abre una parte que no se alcanza por otro lado (antes la sala
##   de la brújula y el paso de raíces daban a la sala de al lado y su candado sólo
##   acortaba camino): la brújula y el tesoro son ramas propias tras su candado.
const DOORS := {
	# Piso 1 · antorchas.
	&"t1_v_g": [1, Vector2i(2, 2), Vector2i(1, 2), &"open", &""],
	&"t1_v_w": [1, Vector2i(2, 2), Vector2i(2, 1), &"open", &""],
	&"t1_g_t": [1, Vector2i(1, 2), Vector2i(1, 1), &"lock", &""],
	&"t1_g_c": [1, Vector2i(1, 2), Vector2i(0, 2), &"pit", &"sd_columns"],
	&"t1_w_t": [1, Vector2i(2, 1), Vector2i(1, 1), &"grate", &"sd_gallery"],
	&"t1_w_m": [1, Vector2i(2, 1), Vector2i(2, 0), &"open", &""],
	&"t1_m_b": [1, Vector2i(2, 0), Vector2i(1, 0), &"lock", &""],
	&"t1_t_s": [1, Vector2i(1, 1), Vector2i(0, 1), &"seal", &"torches"],
	&"t1_s_u": [1, Vector2i(0, 1), Vector2i(0, 0), &"open", &""],
	# Piso 2 · bloques y Rey Limo.
	&"t2_v_b": [2, Vector2i(2, 2), Vector2i(1, 2), &"open", &""],
	&"t2_v_p": [2, Vector2i(2, 2), Vector2i(2, 1), &"open", &""],
	&"t2_p_t": [2, Vector2i(2, 1), Vector2i(2, 0), &"lock", &""],
	&"t2_t_r": [2, Vector2i(2, 0), Vector2i(1, 0), &"open", &""],
	&"t2_b_a": [2, Vector2i(1, 2), Vector2i(1, 1), &"seal", &"blocks"],
	&"t2_b_e": [2, Vector2i(1, 2), Vector2i(0, 2), &"ledge", &"sd_echoes"],
	&"t2_a_k": [2, Vector2i(1, 1), Vector2i(0, 1), &"lock", &"king"],
	&"t2_k_u": [2, Vector2i(0, 1), Vector2i(0, 0), &"open", &""],
	# Piso 3 · luz y Ciervo de Ceniza.
	&"t3_v_c": [3, Vector2i(2, 2), Vector2i(1, 2), &"open", &""],
	&"t3_v_g": [3, Vector2i(2, 2), Vector2i(2, 1), &"open", &""],
	&"t3_c_l": [3, Vector2i(1, 2), Vector2i(1, 1), &"stone", &"sd_boulder"],
	&"t3_c_a": [3, Vector2i(1, 2), Vector2i(0, 2), &"open", &""],
	&"t3_g_x": [3, Vector2i(2, 1), Vector2i(2, 0), &"lock", &""],
	&"t3_x_y": [3, Vector2i(2, 0), Vector2i(1, 0), &"pit", &"sd_nest"],
	&"t3_l_k": [3, Vector2i(1, 1), Vector2i(0, 1), &"seal", &"beam"],
	&"t3_k_h": [3, Vector2i(0, 1), Vector2i(0, 0), &"boss", &"stag"],
}

## Candado que sólo se abre con su piso seco (v1.1, TempleSap): el de la Sala del Rey.
const FLOAT_LOCK := &"t2_a_k"

## Nombres de las salas (mapa del templo): piso → {celda: nombre}.
const ROOMS := {
	1: {Vector2i(2, 2): "Vestíbulo", Vector2i(1, 2): "Sala de los guardianes", Vector2i(0, 2): "Columnas caídas",
		Vector2i(2, 1): "Galería", Vector2i(1, 1): "Sala de las antorchas", Vector2i(0, 1): "Sala sellada",
		Vector2i(2, 0): "Sala del mapa", Vector2i(1, 0): "Sala de la brújula", Vector2i(0, 0): "Escalera"},
	2: {Vector2i(2, 2): "Rellano", Vector2i(1, 2): "Sala de los bloques", Vector2i(0, 2): "Sala de los ecos",
		Vector2i(2, 1): "Sala de las vasijas", Vector2i(1, 1): "Antesala", Vector2i(0, 1): "Sala del Rey",
		Vector2i(2, 0): "Tesoro", Vector2i(1, 0): "Paso de raíces", Vector2i(0, 0): "Escalera"},
	3: {Vector2i(2, 2): "Rellano alto", Vector2i(1, 2): "Sala de la prueba", Vector2i(0, 2): "Sala de los reflejos",
		Vector2i(2, 1): "Guardia", Vector2i(1, 1): "Sala de la luz", Vector2i(0, 1): "Cámara de la llave",
		Vector2i(2, 0): "Mirador", Vector2i(1, 0): "Nido de cuervos", Vector2i(0, 0): "Sala del corazón"},
}

## Tipos de paso que abre el Cántaro de savia.
const SAP_KINDS: Array[StringName] = [&"pit", &"ledge", &"stone", &"grate"]
## Pasos del cántaro que sólo hay fuera del templo (v0.59.0, SapSpots).
const OUTDOOR_SAP_KINDS: Array[StringName] = [&"river", &"shaft", &"fell"]

## Semilleros (v0.56.0): id → [piso, posición]. Regado con el cántaro, crece la raíz que abre
## el paso cuya condición es este id. Siempre del lado por el que se llega primero.
const SEEDS := {
	&"sd_columns": [1, Vector3(-4.5, 0.0, 22.5)],
	# v0.57.0: entre pisos. Está en el piso 2, justo encima de la reja del piso 1: su raíz
	# atraviesa el suelo y levanta la reja de abajo (CROSS_SEEDS).
	&"sd_gallery": [2, Vector3(13.5, 0.0, 3.0)],
	&"sd_echoes": [2, Vector3(-7.6, 0.0, 13.0)],
	&"sd_boulder": [3, Vector3(3.0, 0.0, 13.5)],
	&"sd_nest": [3, Vector3(13.5, 0.0, -21.0)],
}

## Semilleros que abren un paso de otro piso (el de debajo): la raíz baja del techo.
static func cross_floor(seed_id: StringName, door_floor: int) -> bool:
	return int(SEEDS[seed_id][0]) != door_floor

## Salas de reto: id → [piso, sala, oleadas, jefes]. Al entrar se cierran con barrotes hasta
## acabar con todas las oleadas (miembros de RegionOne / EnemySpawner.camp_scenes).
## `jefes` (opcional): oleada → título; el primero de esa oleada sale como jefe de grupo.
const CHALLENGES := {
	&"t1_guard": [1, Vector2i(1, 2), [[&"wolf", &"wolf"], [&"shroom", &"shroom", &"wraith"]]],
	&"t2_jars": [2, Vector2i(2, 1), [[&"beetle", &"shroom"], [&"wolf", &"wolf", &"wraith"]]],
	&"t3_trial": [3, Vector2i(1, 2), [[&"wraith", &"wraith"], [&"beetle", &"wolf", &"wolf"], [&"wraith", &"beetle", &"shroom"]]],
	# v0.57.0: uno más por piso; el último trae un jefe de grupo.
	&"t1_map": [1, Vector2i(2, 0), [[&"shroom", &"wolf"], [&"wolf", &"wolf", &"wraith"]]],
	&"t2_roots": [2, Vector2i(1, 0), [[&"wolf", &"beetle"], [&"wraith", &"shroom", &"shroom"], [&"beetle", &"wolf", &"wolf"]], {2: "Escarabajo coloso"}],
	&"t3_guard": [3, Vector2i(2, 1), [[&"beetle", &"beetle"], [&"wraith", &"wraith", &"wolf"], [&"wolf", &"beetle", &"wraith", &"shroom"]], {2: "Lobo alfa"}],
}

## Salas de jefe: también se cierran mientras dura la pelea.
const BOSS_ROOMS := {&"slime_king": [2, Vector2i(0, 1)], &"ash_stag": [3, Vector2i(0, 0)]}

## Radio, desde el centro de una sala de reto o de jefe, que queda libre de estorbos
## sólidos del decorado (v1.0). Las oleadas salen a 4,5 m del centro y enemigos y jefes
## persiguen en línea recta: una columna caída ahí los dejaba parados contra ella.
const FIGHT_CLEAR := 6.5

## Cofres del templo que guardan un objeto en vez de botín (RegionOne.CHESTS los coloca).
const CHEST_ITEMS := {
	&"t_key1a": &"small_key", &"t_key1b": &"small_key", &"t_map": &"map", &"t_compass": &"compass",
	&"t_key2a": &"small_key", &"t_key2b": &"small_key", &"t_key3a": &"small_key", &"t_bigkey": &"big_key",
}
const ITEM_NAMES := {&"small_key": "Llave pequeña", &"big_key": "Llave grande", &"map": "Mapa del templo", &"compass": "Brújula del templo"}


static func center(cell: Vector2i) -> Vector3:
	return Vector3(-HALF + ROOM * (cell.x + 0.5), 0.0, -HALF + ROOM * (cell.y + 0.5))


static func cell_at(point: Vector3) -> Vector2i:
	return Vector2i(clampi(floori((point.x + HALF) / ROOM), 0, GRID - 1), clampi(floori((point.z + HALF) / ROOM), 0, GRID - 1))


## ¿Se pelea en esa sala? (reto por oleadas o jefe)
static func is_fight_room(floor_: int, cell: Vector2i) -> bool:
	if challenge_in(floor_, cell) != &"":
		return true
	for id: StringName in BOSS_ROOMS:
		if int(BOSS_ROOMS[id][0]) == floor_ and BOSS_ROOMS[id][1] == cell:
			return true
	return false


## ¿Cae `point` en la zona de pelea de una sala de reto o de jefe de ese piso?
static func in_fight_zone(floor_: int, point: Vector3) -> bool:
	var cell := cell_at(point)
	if not is_fight_room(floor_, cell):
		return false
	var middle := center(cell)
	return Vector2(point.x - middle.x, point.z - middle.z).length() < FIGHT_CLEAR


## Centro del hueco de una puerta (en el muro entre sus dos salas).
static func door_point(id: StringName) -> Vector3:
	var door: Array = DOORS[id]
	return (center(door[1]) + center(door[2])) * 0.5


## ¿El muro de la puerta es x = constante? (salas vecinas en columna distinta)
static func door_across_x(id: StringName) -> bool:
	var door: Array = DOORS[id]
	return (door[1] as Vector2i).x != (door[2] as Vector2i).x


static func doors_of(floor_: int) -> Array[StringName]:
	var list: Array[StringName] = []
	for id: StringName in DOORS:
		if int(DOORS[id][0]) == floor_:
			list.append(id)
	return list


static func doors_of_room(floor_: int, cell: Vector2i) -> Array[StringName]:
	var list: Array[StringName] = []
	for id in doors_of(floor_):
		if DOORS[id][1] == cell or DOORS[id][2] == cell:
			list.append(id)
	return list


static func door_between(floor_: int, a: Vector2i, b: Vector2i) -> StringName:
	for id in doors_of(floor_):
		var door: Array = DOORS[id]
		if (door[1] == a and door[2] == b) or (door[1] == b and door[2] == a):
			return id
	return &""


static func challenge_in(floor_: int, cell: Vector2i) -> StringName:
	for id: StringName in CHALLENGES:
		if int(CHALLENGES[id][0]) == floor_ and CHALLENGES[id][1] == cell:
			return id
	return &""


static func boss_in(floor_: int, cell: Vector2i) -> StringName:
	for id: StringName in BOSS_ROOMS:
		if int(BOSS_ROOMS[id][0]) == floor_ and BOSS_ROOMS[id][1] == cell:
			return id
	return &""


static func room_name(floor_: int, cell: Vector2i) -> String:
	return String(ROOMS.get(floor_, {}).get(cell, ""))


## ¿Se puede acabar el piso gastando las llaves en cualquier orden? Recorre todos los
## estados (salas alcanzadas, puertas abiertas, llaves en mano) partiendo de la llegada
## con `keys` llaves; los puzzles se dan por resueltos al llegar a su sala y los cofres de
## llave por abiertos al llegar a la suya. Devuelve los problemas (vacío = bien).
##   `chest_cells`: id de cofre → celda (sólo los de este piso).
##   `goal`: celda que hay que alcanzar (escalera o sala del jefe).
##   `puzzle_cells`: condición de sello → celda del puzzle.
static func solve(floor_: int, chest_cells: Dictionary, goal: Vector2i, puzzle_cells: Dictionary, keys: int = 0, big_key := false, jug := true) -> Array[String]:
	var problems: Array[String] = []
	var start := {"open": [], "keys": keys, "taken": [], "big": big_key}
	var stack: Array = [start]
	var seen := {}
	var dead_ends := 0
	while not stack.is_empty():
		var state: Dictionary = stack.pop_back()
		# Cierra: alcanza todo lo que pueda sin gastar llaves y coge lo que haya.
		var changed := true
		var reach: Dictionary = {}
		while changed:
			changed = false
			reach = _reach(floor_, state["open"], puzzle_cells, jug)
			for id: StringName in chest_cells:
				if id in state["taken"] or not reach.has(chest_cells[id]):
					continue
				state["taken"].append(id)
				match CHEST_ITEMS.get(id, &""):
					&"small_key":
						state["keys"] += 1
					&"big_key":
						state["big"] = true
				changed = true
			for id in doors_of(floor_):
				var door: Array = DOORS[id]
				if door[3] == &"boss" and state["big"] and not id in state["open"] and (reach.has(door[1]) or reach.has(door[2])):
					state["open"].append(id)
					changed = true
		if reach.has(goal):
			continue
		var key := "%s|%d|%s" % [str(state["open"].duplicate().map(func(x: StringName) -> String: return String(x))), state["keys"], str(state["taken"].size())]
		if seen.has(key):
			continue
		seen[key] = true
		var moves := 0
		if int(state["keys"]) > 0:
			for id in doors_of(floor_):
				var door: Array = DOORS[id]
				if door[3] != &"lock" or id in state["open"] or not (reach.has(door[1]) or reach.has(door[2])):
					continue
				var next := {"open": (state["open"] as Array).duplicate(), "keys": int(state["keys"]) - 1, "taken": (state["taken"] as Array).duplicate(), "big": state["big"]}
				next["open"].append(id)
				stack.append(next)
				moves += 1
		if moves == 0:
			dead_ends += 1
	if dead_ends > 0:
		problems.append("piso %d: hay %d forma(s) de gastar las llaves que dejan sin llegar a %s" % [floor_, dead_ends, goal])
	return problems


## Salas alcanzables desde la llegada con esas puertas abiertas (y los sellos cuyo puzzle
## está en una sala alcanzada).
static func _reach(floor_: int, opened: Array, puzzle_cells: Dictionary, jug := true) -> Dictionary:
	var reach := {Vector2i(2, 2): true}
	var changed := true
	while changed:
		changed = false
		for id in doors_of(floor_):
			var door: Array = DOORS[id]
			var passable: bool = door[3] == &"open" or id in opened
			if door[3] == &"seal":
				# Un puzzle puede pedir varias salas (v0.57.0: la luz, también la manivela).
				var needs: Variant = puzzle_cells.get(door[4], Vector2i(-1, -1))
				passable = true
				for cell: Vector2i in (needs if needs is Array else [needs]):
					passable = passable and reach.has(cell)
			if door[3] in SAP_KINDS and jug and not cross_floor(door[4], floor_) and reach.has(cell_at(SEEDS[door[4]][1])):
				passable = true
			if not passable:
				continue
			if reach.has(door[1]) != reach.has(door[2]):
				reach[door[1]] = true
				reach[door[2]] = true
				changed = true
	return reach


## Siguiente punto hacia `to` desde `from` en el piso: el destino si están en la misma sala;
## si no, el hueco de la primera puerta del camino más corto (sala a sala, por cualquier
## puerta: la flecha de guía no sabe de llaves).
static func next_step(floor_: int, from: Vector3, to: Vector3) -> Vector3:
	var start := cell_at(from)
	var goal := cell_at(to)
	if start == goal:
		return to
	var came := {start: &""}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == goal:
			break
		for id in doors_of_room(floor_, cell):
			var door: Array = DOORS[id]
			var other: Vector2i = door[2] if door[1] == cell else door[1]
			if not came.has(other):
				came[other] = id
				queue.append(other)
	if not came.has(goal):
		return to
	var cell := goal
	var step: StringName = &""
	while cell != start:
		step = came[cell]
		var door: Array = DOORS[step]
		cell = door[2] if door[1] == cell else door[1]
	return door_point(step)
