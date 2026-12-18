class_name TempleHints
extends RefCounted
## Pista de Lumo cuando llevas un rato atascado en el templo (v0.74.0). Ahora dentro no hay
## flecha (como en una mazmorra de Zelda), así que si pasa un tiempo sin avanzar (sin sala
## nueva, cofre, puerta, enigma u objeto), Lumo te dice lo siguiente que sirve. Sale de lo que
## llevas y de qué puertas siguen cerradas, nunca la solución entera. Sin nodos: se prueba
## con un RegionState.

## Segundos sin avanzar antes de la primera pista y entre una y la siguiente.
const STUCK_TIME := 150.0


## Salas del piso a las que se llega desde la entrada con lo que ya está abierto.
static func reachable(floor_: int, state: RegionState) -> Dictionary:
	var reach := {Vector2i(2, 2): true}
	var changed := true
	while changed:
		changed = false
		for id in TempleLayout.doors_of(floor_):
			var door: Array = TempleLayout.DOORS[id]
			if reach.has(door[1]) == reach.has(door[2]) or not state.is_temple_door_open(id):
				continue
			reach[door[1]] = true
			reach[door[2]] = true
			changed = true
	return reach


## Lo que cuenta como avanzar: si cambia, el reloj de la pista vuelve a cero.
static func progress_mark(floor_: int, state: RegionState) -> String:
	var seen := 0
	for cell: Vector2i in TempleLayout.ROOMS.get(floor_, {}):
		if state.is_room_seen(floor_, cell):
			seen += 1
	var open := 0
	for id in TempleLayout.doors_of(floor_):
		if state.is_temple_door_open(id):
			open += 1
	var chests := 0
	for id: StringName in RegionOne.here(RegionOne.CHESTS, RegionOne.TEMPLE, floor_):
		if state.is_chest_open(id):
			chests += 1
	return "%d|%d|%d|%d|%s|%s|%s|%s|%d" % [seen, open, chests, state.small_keys(), state.has_big_key(), state.has_temple_map(), state.has_compass(), state.has_jug(), state.temple_puzzles_solved()]


## La pista que toca ahora, de la más concreta a la más general.
static func next_hint(floor_: int, state: RegionState) -> String:
	var reach := reachable(floor_, state)
	var name := func(cell: Vector2i) -> String: return "«%s»" % TempleLayout.room_name(floor_, cell)
	# Puertas cerradas en el borde de lo alcanzable: [id, sala de este lado].
	var frontier: Array = []
	for id in TempleLayout.doors_of(floor_):
		var door: Array = TempleLayout.DOORS[id]
		if state.is_temple_door_open(id) or reach.has(door[1]) == reach.has(door[2]):
			continue
		frontier.append([id, door[1] if reach.has(door[1]) else door[2]])
	# 1. Salas a las que ya se llega y en las que no has entrado.
	for cell: Vector2i in reach:
		if state.is_room_seen(floor_, cell):
			continue
		for id in TempleLayout.doors_of_room(floor_, cell):
			var door: Array = TempleLayout.DOORS[id]
			var other: Vector2i = door[2] if door[1] == cell else door[1]
			if state.is_room_seen(floor_, other) and state.is_temple_door_open(id):
				return "Aún no lo has mirado todo: desde %s sale un paso abierto que no has cruzado." % name.call(other)
	# 2. Llave en mano y un candado al alcance.
	for entry: Array in frontier:
		if TempleLayout.DOORS[entry[0]][3] == &"lock" and state.small_keys() > 0:
			return "Llevas %s. Hay un candado en %s." % ["una llave pequeña" if state.small_keys() == 1 else "%d llaves pequeñas" % state.small_keys(), name.call(entry[1])]
	# 3. Un enigma que abre un sello.
	for entry: Array in frontier:
		var door: Array = TempleLayout.DOORS[entry[0]]
		if door[3] == &"seal" and RegionPuzzles.Hints.TEXT.has(door[4]):
			return "El sello de %s se abre con el enigma de la sala. %s" % [name.call(entry[1]), RegionPuzzles.Hints.TEXT[door[4]][0]]
	# 4. Un semillero que se puede regar ya.
	if state.has_jug():
		for entry: Array in frontier:
			var door: Array = TempleLayout.DOORS[entry[0]]
			if not door[3] in TempleLayout.SAP_KINDS:
				continue
			var seed: Array = TempleLayout.SEEDS[door[4]]
			if TempleLayout.cross_floor(door[4], floor_):
				return "El paso de %s se abre desde el piso de arriba: busca allí un semillero justo encima." % name.call(entry[1])
			if reach.has(TempleLayout.cell_at(seed[1])):
				return "Hay un semillero en %s: riégalo con el cántaro y deja que la raíz haga el resto." % name.call(TempleLayout.cell_at(seed[1]))
	# 5. Cofres al alcance sin abrir (llaves, mapa, brújula…).
	for id: StringName in RegionOne.here(RegionOne.CHESTS, RegionOne.TEMPLE, floor_):
		var cell := TempleLayout.cell_at(RegionOne.CHESTS[id][2])
		if state.chest_available(id) and reach.has(cell):
			return "En %s queda un cofre sin abrir." % name.call(cell)
	# 5b. Una sala de reto sin terminar (sus cofres salen al ganarla).
	for id: StringName in TempleLayout.CHALLENGES:
		var data: Array = TempleLayout.CHALLENGES[id]
		if int(data[0]) == floor_ and reach.has(data[1]) and not state.challenge_done(id):
			return "La sala de reto de %s sigue esperando: entra y acaba con todos, que guarda algo." % name.call(data[1])
	# 6. La puerta del jefe.
	for entry: Array in frontier:
		if TempleLayout.DOORS[entry[0]][3] == &"boss":
			if state.has_big_key():
				return "La llave grande abre la puerta roja de %s." % name.call(entry[1])
			return "La puerta roja de %s pide la llave grande. Estará bien guardada en este piso." % name.call(entry[1])
	# 7. Candados sin llave, o pasos de raíz sin el cántaro.
	for entry: Array in frontier:
		if TempleLayout.DOORS[entry[0]][3] == &"lock":
			return "El candado de %s pide una llave. Las llaves salen de cofres y de las salas de reto." % name.call(entry[1])
	for entry: Array in frontier:
		if TempleLayout.DOORS[entry[0]][3] in TempleLayout.SAP_KINDS:
			return "El paso de %s no se abre a golpes. Hace falta algo que haga brotar raíces… quizá lo guarde alguien más arriba." % name.call(entry[1])
	# 8. Todo hecho: a la escalera.
	var stairs := TempleLayout.cell_at(RegionOne.TEMPLE_STAIRS)
	if floor_ < RegionOne.TEMPLE_FLOORS and reach.has(stairs):
		return "La escalera de %s sube al piso siguiente." % name.call(stairs)
	return "Abre el mapa: las puertas de color son las que aún te faltan."
