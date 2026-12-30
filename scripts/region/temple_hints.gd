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
	return "%d|%d|%d|%d|%s|%s|%s|%s|%d" % [seen, open, chests, state.small_keys(), state.has_big_key(), state.has_temple_map(), state.has_compass(), state.has_jug(), state.temple_puzzles_solved()] + "|%d|%s|%d|%s" % [state.sap_level(), state.live_root(), state.crate(), state.is_gate_free(1)]


## v1.1, la savia: el cerrojo del Rey (piso 2) y el camino a la llave grande (piso 3). El
## del piso 3 sale de TempleSap.exam_solution: siempre el paso siguiente que sirve.
static func sap_hint(floor_: int, state: RegionState, reach: Dictionary) -> String:
	var name := func(cell: Vector2i) -> String: return "«%s»" % TempleLayout.room_name(floor_, cell)
	if floor_ == 2 and state.sap_floods(2) and not state.is_temple_door_open(TempleLayout.FLOAT_LOCK) and reach.has(Vector2i(1, 1)):
		return "La savia anega este piso y un flotador traba el cerrojo del Rey. En %s hay una compuerta sobre la galería del fondo: sube por la escala y cruza en la balsa." % name.call(Vector2i(1, 1))
	if floor_ != 3 or state.has_big_key() or not state.has_jug():
		return ""
	var store := Vector2i(0, 2)
	var exam := Vector2i(0, 1)
	if not reach.has(exam) or not reach.has(store):
		return ""
	if not state.is_solved(&"mirrors"):
		return "En %s, el rayo del cristal tiene que entrar por la boca de bronce del muro: empuja los bloques con espejo, que lo doblan." % name.call(store)
	var steps := TempleSap.exam_solution({"level": state.sap_level(), "live": state.live_root(), "held": state.root_held(), "crate": state.crate(), "key": false})
	if steps.is_empty():
		return ""
	match steps[0]:
		&"water_store":
			return "En la alcoba de %s hay un brote junto a la sima: riégalo, y su raíz hará de puente hasta la compuerta." % name.call(store)
		&"gate3":
			return "Cruza el puente de raíz de %s y gira la compuerta: la balsa de %s tiene que subir." % [name.call(store), name.call(exam)]
		&"water_moor":
			return "Ahora que la balsa flota en %s, riega el brote de la galería: la raíz la amarrará ahí arriba. El cántaro sólo sostiene una raíz viva." % name.call(exam)
		&"gate2":
			return "La balsa ya no se cae, pero con savia el cajón flota. La compuerta de este piso quedó tras la sima… la del piso de abajo también seca éste."
		&"crate":
			if state.crate() == TempleSap.Crate.ON_GALLERY:
				return "En la galería de %s hay un cajón: empújalo al estanque." % name.call(exam)
			return "En seco, el cajón de %s se puede empujar hasta la placa del lecho: entra por la trampilla." % name.call(exam)
		&"key":
			return "La reja está abierta y la balsa, amarrada: sube a la galería de %s y cruza hasta el cofre." % name.call(exam)
	return ""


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
	# 1b. La savia (v1.1): lo que cambia por dónde se pasa va antes que las llaves.
	var sap := sap_hint(floor_, state, reach)
	if sap != "":
		return sap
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
		if id == &"t_bigkey" or (id in [&"r_tank1", &"r_tank2"] and state.sap_floods(floor_)):
			continue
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
