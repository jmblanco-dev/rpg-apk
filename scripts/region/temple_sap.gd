class_name TempleSap
extends RefCounted
## La savia del templo (v1.1): el mecanismo que une los tres pisos. Datos y reglas puras;
## TempleWorks lo dibuja y TempleSapPlay lo juega.
##
## **Nivel.** La savia llena el templo desde abajo hasta un piso: `level` 0 (seco) a 3
## (lleno; así empieza). El piso `f` está anegado si `level >= f`. En cada piso hay una
## compuerta que decide si la savia llega o no a ese piso: si llega, la baja al de debajo
## (`f - 1`); si no llega, la sube hasta él (`f`). Secar un piso seca los de encima; anegarlo
## anega los de debajo. Desde la compuerta 1 se consigue 0 o 1; desde la 2, 1 o 2; desde la
## 3, 2 o 3.
##
## **Estanques.** Una sala con estanque (TANKS) tiene dos galerías a 1,2 m y una balsa entre
## ellas. Con savia, la balsa flota a la altura de las galerías y se cruza por arriba; las
## trampillas del estanque están cerradas. Sin savia, la balsa descansa en el fondo, las
## trampillas se abren y se camina por el lecho. Nunca queda una sala partida: el nivel
## cambia por dónde se pasa y qué se alcanza, no si se pasa.
##
## **Raíz viva.** El cántaro sostiene una sola raíz viva a la vez (SPROUTS): regar un brote
## seca el anterior. `bridge` tiende un puente sobre una sima; `moor` amarra una balsa, que
## se queda arriba aunque la savia baje.

const FULL := 3
## Alto de las galerías y de la balsa a flote.
const DECK := 1.2
## Alto de la savia en un estanque lleno (un poco por debajo del borde).
const SURFACE := 1.02
const OPENING := 2.6

## Compuertas: piso → dónde está la rueda (y = alto del suelo que pisa quien la gira).
const GATES := {
	1: Vector3(-24.6, 0.0, 17.5),
	2: Vector3(-8.1, DECK, -7.0),
	3: Vector3(-24.5, 0.0, 10.9),
}

## Estanques: id → piso, rectángulo del vaso, las dos galerías (`a` es la de la escala por la
## que se llega; `b`, la del otro lado), la balsa y las trampillas del lecho ([lado, centro a
## lo largo del muro, ancho]). `ladders`: escalas de cada galería [lado, desplazamiento].
## `dam`: muro que acaba de partir la sala donde el vaso no llega.
const TANKS := {
	&"gallery": {
		"floor": 1, "rect": Rect2(13.0, -5.0, 14.0, 4.0),
		"a": Rect2(21.0, -1.0, 5.0, 3.0), "a_open": Terrace.Side.NORTH, "a_ladder": [Terrace.Side.SOUTH, 0.0],
		"b": Rect2(21.0, -8.0, 5.0, 3.0), "b_open": Terrace.Side.SOUTH, "b_ladder": [Terrace.Side.WEST, 0.0],
		"raft": Rect2(22.0, -5.0, 3.0, 4.0), "raft_axis_x": false,
		"hatches": [[Terrace.Side.SOUTH, 16.5, 2.0], [Terrace.Side.NORTH, 16.5, 2.0]],
		"dam": [Vector3(9.0, 0.0, -3.0), Vector3(13.0, 0.0, -3.0)],
	},
	&"antechamber": {
		"floor": 2, "rect": Rect2(-6.4, -9.0, 3.5, 18.0),
		"a": Rect2(-2.9, -8.0, 4.4, 4.0), "a_open": Terrace.Side.WEST, "a_ladder": [Terrace.Side.EAST, 0.0],
		"b": Rect2(-8.8, -8.0, 2.4, 4.0), "b_open": Terrace.Side.EAST, "b_ladder": [Terrace.Side.SOUTH, 0.0],
		"raft": Rect2(-6.4, -7.5, 3.5, 3.0), "raft_axis_x": true,
		"hatches": [[Terrace.Side.EAST, 4.0, 2.0], [Terrace.Side.WEST, 4.0, 2.0]],
	},
	&"exam": {
		"floor": 3, "rect": Rect2(-23.5, 1.0, 4.0, 8.0),
		"a": Rect2(-19.5, 3.0, 4.0, 5.0), "a_open": Terrace.Side.WEST, "a_ladder": [Terrace.Side.EAST, 0.0],
		"b": Rect2(-26.6, 3.0, 3.1, 5.0), "b_open": Terrace.Side.EAST,
		"raft": Rect2(-23.5, 4.0, 4.0, 3.0), "raft_axis_x": true,
		"hatches": [[Terrace.Side.NORTH, -21.5, 2.0]],
		"moor": &"sp_moor",
	},
}

## Simas (siempre abiertas; no dependen de la savia): id → piso y rectángulo.
const CHASMS := {
	&"columns": {"floor": 1, "rect": Rect2(-18.0, 13.0, 2.0, 14.0)},
	&"store": {"floor": 3, "rect": Rect2(-27.0, 13.4, 5.0, 2.2)},
}

## Brotes de raíz viva: id → piso, dónde está, qué hace y sobre qué.
##   `bridge`: puente sobre la sima `over`, en el rectángulo `span`.
##   `moor`: amarra la balsa del estanque `tank`.
const SPROUTS := {
	&"sp_columns": {"floor": 1, "at": Vector3(-14.7, 0.0, 23.5), "kind": &"bridge", "over": &"columns", "span": Rect2(-18.0, 22.4, 2.0, 2.2)},
	&"sp_store": {"floor": 3, "at": Vector3(-24.5, 0.0, 16.9), "kind": &"bridge", "over": &"store", "span": Rect2(-25.6, 13.4, 2.2, 2.2)},
	&"sp_moor": {"floor": 3, "at": Vector3(-18.7, DECK, 7.3), "kind": &"moor", "tank": &"exam"},
}

## Piso 1, Columnas caídas: la llama del pebetero encendido se lleva al apagado antes de que
## se consuma. Rodar la apaga. Por el puente de raíz se llega; rodeando la sima, no.
const FLAME_SOURCE := Vector3(-12.4, 0.0, 23.5)
const FLAME_TARGET := Vector3(-22.6, 0.0, 23.5)
const FLAME_TIME := 5.0

## Piso 3, examen: el cajón de corteza espera en la galería; empujado, cae al lecho; sobre
## la placa abre la reja de la llave grande, pero sólo en seco: con savia, flota.
const CRATE_START := Vector3(-18.9, DECK, 3.6)
const CRATE_BED := Vector3(-20.4, 0.0, 3.0)
const CRATE_PLATE := Vector3(-22.6, 0.0, 3.0)

## Almacén del piso 3: muro de la alcoba de la compuerta y su reja (la abren los espejos).
const STORE_WALL_X := -22.0
const STORE_GRATE_Z := 20.5
## Rejilla de los bloques con espejo: centro de la celda (0, 0) y lado de celda.
const MIRROR_ORIGIN := Vector3(-19.0, 0.0, 12.0)
const MIRROR_CELL := 2.0


static func flooded(level: int, floor_: int) -> bool:
	return level >= floor_


## Nivel que deja la compuerta del piso `floor_` al girarla.
static func toggled(level: int, floor_: int) -> int:
	return floor_ - 1 if level >= floor_ else floor_


static func tanks_of(floor_: int) -> Array[StringName]:
	var list: Array[StringName] = []
	for id: StringName in TANKS:
		if int(TANKS[id]["floor"]) == floor_:
			list.append(id)
	return list


static func sprouts_of(floor_: int) -> Array[StringName]:
	var list: Array[StringName] = []
	for id: StringName in SPROUTS:
		if int(SPROUTS[id]["floor"]) == floor_:
			list.append(id)
	return list


static func chasms_of(floor_: int) -> Array[StringName]:
	var list: Array[StringName] = []
	for id: StringName in CHASMS:
		if int(CHASMS[id]["floor"]) == floor_:
			list.append(id)
	return list


## ¿Está arriba la balsa de ese estanque? Con savia, siempre; sin ella, si la amarra la raíz
## viva y la raíz la cogió arriba (`held`: se regó, o seguía viva, con el piso anegado).
static func raft_up(tank: StringName, level: int, held: StringName) -> bool:
	var data: Dictionary = TANKS[tank]
	if flooded(level, int(data["floor"])):
		return true
	return data.has("moor") and held == data["moor"]


## Lo que queda de la raíz que amarra al cambiar el nivel o la raíz viva: `held` sólo si la
## raíz viva sigue siendo la de amarre y, o ya sujetaba la balsa, o el piso está anegado
## (la balsa sube hasta ella y la coge).
static func held_after(live: StringName, held: StringName, level: int) -> StringName:
	if live == &"" or not SPROUTS.has(live) or SPROUTS[live]["kind"] != &"moor":
		return &""
	if held == live:
		return held
	var tank: Dictionary = TANKS[SPROUTS[live]["tank"]]
	return live if flooded(level, int(tank["floor"])) else &""


## ¿Pisa el cajón la placa? Sólo en el lecho, sobre ella y con el piso seco.
static func plate_pressed(crate: int, level: int) -> bool:
	return crate == Crate.ON_PLATE and not flooded(level, 3)


enum Crate { ON_GALLERY, IN_BED, ON_PLATE }


# --- El examen como máquina de estados (para las pruebas y las pistas) -------------------

## Estado del examen del piso 3: nivel, raíz viva, raíz que sujeta la balsa y cajón.
## Acciones (las que tiene el jugador una vez abierta la alcoba de la compuerta 3):
##   &"gate2" / &"gate3": girar esa compuerta (la 3 pide el puente `sp_store` vivo).
##   &"water_store" / &"water_moor": regar ese brote.
##   &"crate": empujar el cajón (de la galería al lecho; en el lecho, a la placa; el lecho
##     sólo se pisa en seco).
##   &"key": coger la llave grande (balsa arriba y reja abierta).
const EXAM_ACTIONS: Array[StringName] = [&"gate2", &"gate3", &"water_store", &"water_moor", &"crate", &"key"]


static func exam_start(level: int = 1) -> Dictionary:
	return {"level": level, "live": &"", "held": &"", "crate": Crate.ON_GALLERY, "key": false}


## Aplica una acción. Devuelve el estado nuevo, o el mismo si no se puede.
static func exam_step(state: Dictionary, action: StringName) -> Dictionary:
	var next := state.duplicate()
	match action:
		&"gate2":
			next["level"] = toggled(int(state["level"]), 2)
		&"gate3":
			if state["live"] != &"sp_store":
				return state
			next["level"] = toggled(int(state["level"]), 3)
		&"water_store":
			next["live"] = &"sp_store"
		&"water_moor":
			next["live"] = &"sp_moor"
		&"crate":
			match int(state["crate"]):
				Crate.ON_GALLERY:
					next["crate"] = Crate.IN_BED
				Crate.IN_BED:
					if flooded(int(state["level"]), 3):
						return state
					next["crate"] = Crate.ON_PLATE
				_:
					return state
		&"key":
			if not raft_up(&"exam", int(state["level"]), state["held"]) or not plate_pressed(int(state["crate"]), int(state["level"])):
				return state
			next["key"] = true
	next["held"] = held_after(next["live"], state["held"], int(next["level"]))
	return next


## El camino más corto hasta la llave grande desde `state` (vacío si ya la tiene o no hay).
static func exam_solution(state: Dictionary) -> Array[StringName]:
	var start := state.duplicate()
	var seen := {_exam_key(start): true}
	var queue: Array = [[start, []]]
	while not queue.is_empty():
		var entry: Array = queue.pop_front()
		var here: Dictionary = entry[0]
		if here["key"]:
			var path: Array[StringName] = []
			path.assign(entry[1])
			return path
		for action in EXAM_ACTIONS:
			var next := exam_step(here, action)
			var key := _exam_key(next)
			if seen.has(key):
				continue
			seen[key] = true
			var steps: Array = (entry[1] as Array).duplicate()
			steps.append(action)
			queue.append([next, steps])
	return []


static func _exam_key(state: Dictionary) -> String:
	return "%d|%s|%s|%d|%s" % [state["level"], state["live"], state["held"], state["crate"], state["key"]]
