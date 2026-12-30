class_name RegionPuzzles
extends RefCounted
## Lógica de los puzzles de la región 1, sin nodos (docs/REGION1.md). Los builders sólo
## los dibujan y main.gd les pasa lo que hace el jugador. Ninguno necesita objetos
## concretos (restricción del prompt): fuego del farol, empujar, rodar y girar.


## Piso 1 del templo: antorchas en orden. La pista es el mural (cuatro símbolos en fila)
## y el símbolo tallado en cada pebetero. v0.86.0: el mural es un friso de otra sala (la de
## los guardianes), entre otras tallas: hay que fijarse al pasar y recordarlo. Fallar apaga todas y se vuelve a empezar.
class TorchPuzzle:
	extends RefCounted
	## Símbolo tallado en cada antorcha (por índice de RegionOne.TORCHES).
	const SYMBOLS: Array[StringName] = [&"sun", &"leaf", &"stone", &"drop"]
	const SYMBOL_NAMES := {&"leaf": "hoja", &"drop": "gota", &"sun": "sol", &"stone": "piedra"}
	## Lo que cuenta el mural, de izquierda a derecha: brota la hoja, la riega la gota,
	## la calienta el sol y con los años se hace piedra. No se escribe la solución: hay
	## que leer el mural y buscar cada símbolo en los pebeteros.
	const MURAL: Array[StringName] = [&"leaf", &"drop", &"sun", &"stone"]

	var ORDER: Array[int] = []

	var lit: Array[int] = []
	var solved := false

	func _init() -> void:
		for symbol in MURAL:
			ORDER.append(SYMBOLS.find(symbol))

	## Enciende una antorcha. Devuelve &"lit", &"reset" (fallo: se apagan todas),
	## &"solved" o &"none" (ya encendida o resuelto).
	func light(index: int) -> StringName:
		if solved or index in lit or index < 0 or index >= SYMBOLS.size():
			return &"none"
		if ORDER[lit.size()] != index:
			lit.clear()
			return &"reset"
		lit.append(index)
		if lit.size() == ORDER.size():
			solved = true
			return &"solved"
		return &"lit"

	func is_lit(index: int) -> bool:
		return solved or index in lit


## Piso 2 del templo: bloques que hay que llevar a las placas. Rejilla de celdas; un
## empujón mueve el bloque una celda si la siguiente está libre. Los pesados sólo se
## mueven rodando contra ellos (o con una habilidad de desplazamiento), con cualquier arma.
## v0.86.0, más difícil: cuatro bloques (dos pesados), cinco columnas y dos placas con
## bandas de hierro que sólo se hunden con un bloque pesado. Se resuelve en 13 empujones
## como poco (antes, 7), y el orden importa: los ligeros cierran el paso a los pesados.
class BlockPuzzle:
	extends RefCounted
	const SIZE := Vector2i(6, 6)
	## Bloques: posición inicial y si es pesado.
	const START: Array = [[Vector2i(1, 3), false], [Vector2i(2, 1), false], [Vector2i(3, 1), true], [Vector2i(3, 4), true]]
	## Placas (una por bloque). La placa i acaba con el bloque i en la solución.
	const PLATES: Array[Vector2i] = [Vector2i(3, 2), Vector2i(2, 4), Vector2i(1, 1), Vector2i(3, 3)]
	## Placas de hierro: sólo cuentan con un bloque pesado encima.
	const PLATE_HEAVY: Array[bool] = [false, false, true, true]
	## Celdas con columna (no se puede empujar a ellas).
	const PILLARS: Array[Vector2i] = [Vector2i(4, 3), Vector2i(4, 2), Vector2i(0, 4), Vector2i(2, 3), Vector2i(0, 5)]
	## Una solución más corta: [bloque, dirección] (para las pruebas).
	const SOLUTION: Array = [
		[1, Vector2i.DOWN], [2, Vector2i.LEFT], [2, Vector2i.LEFT], [3, Vector2i.DOWN],
		[1, Vector2i.RIGHT], [0, Vector2i.UP], [0, Vector2i.RIGHT], [1, Vector2i.DOWN],
		[1, Vector2i.DOWN], [0, Vector2i.RIGHT], [1, Vector2i.LEFT], [3, Vector2i.UP], [3, Vector2i.UP],
	]

	var blocks: Array[Vector2i] = []
	var heavy: Array[bool] = []
	## v0.76.1: posiciones antes de cada empujón (la palanca deshace el último).
	var history: Array = []

	func _init() -> void:
		reset()

	func reset() -> void:
		blocks.clear()
		heavy.clear()
		history.clear()
		for entry: Array in START:
			blocks.append(entry[0])
			heavy.append(entry[1])

	func block_at(cell: Vector2i) -> int:
		return blocks.find(cell)

	func is_free(cell: Vector2i) -> bool:
		return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE.x and cell.y < SIZE.y and not cell in PILLARS and block_at(cell) < 0

	## Empuja el bloque `index` una celda en `direction` (un eje). `rolling`: el héroe
	## rueda o usa una habilidad de desplazamiento. Devuelve si se movió.
	func push(index: int, direction: Vector2i, rolling: bool) -> bool:
		if index < 0 or index >= blocks.size() or is_solved():
			return false
		if absi(direction.x) + absi(direction.y) != 1:
			return false
		if heavy[index] and not rolling:
			return false
		var target := blocks[index] + direction
		if not is_free(target):
			return false
		history.append(blocks.duplicate())
		blocks[index] = target
		return true

	## Deshace el último empujón. Devuelve false si no había nada que deshacer.
	func undo() -> bool:
		if history.is_empty() or is_solved():
			return false
		blocks.assign(history.pop_back())
		return true

	func plates_pressed() -> int:
		var total := 0
		for i in PLATES.size():
			if plate_pressed(i):
				total += 1
		return total

	## ¿Se hunde la placa `i`? Las de hierro, sólo con un bloque pesado.
	func plate_pressed(i: int) -> bool:
		var block := block_at(PLATES[i])
		return block >= 0 and (heavy[block] or not PLATE_HEAVY[i])

	func is_solved() -> bool:
		return plates_pressed() == PLATES.size()

	## ¿Se puede aún resolver? (Ningún bloque atascado en una esquina sin placa.)
	## Si no, la palanca del piso deshace empujones hasta sacarlo.
	func is_stuck() -> bool:
		for cell in blocks:
			if cell in PLATES:
				continue
			var blocked_x := not _open(cell + Vector2i.LEFT) or not _open(cell + Vector2i.RIGHT)
			var blocked_y := not _open(cell + Vector2i.UP) or not _open(cell + Vector2i.DOWN)
			if blocked_x and blocked_y:
				return true
		return false

	func _open(cell: Vector2i) -> bool:
		return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE.x and cell.y < SIZE.y and not cell in PILLARS


## Piso 3 del templo: un haz de luz entra por un tragaluz y hay que llevarlo al receptor
## girando discos-espejo (cada toque, un cuarto de vuelta).
## v0.86.0, más difícil: siete discos en zigzag (antes cuatro) y dos están unidos por un eje
## a otro: al girarlos, gira también el suyo (se ve la barra de bronce entre ellos). Los
## surcos del suelo ya no dibujan todo el camino: sólo quedan sus dos extremos.
class BeamPuzzle:
	extends RefCounted
	const SIZE := Vector2i(5, 5)
	## El haz entra por aquí, moviéndose en esta dirección.
	const SOURCE := Vector2i(4, 0)
	const SOURCE_DIR := Vector2i(-1, 0)
	const RECEPTOR := Vector2i(0, 4)
	## Discos: celda y orientación inicial (0 = «/», 1 = «\»; girar alterna).
	const DISCS: Array = [
		[Vector2i(3, 0), 1], [Vector2i(1, 4), 0], [Vector2i(2, 1), 1], [Vector2i(1, 3), 1],
		[Vector2i(2, 4), 1], [Vector2i(0, 3), 0], [Vector2i(3, 1), 1],
	]
	## Ejes: girar el disco de la clave gira también el del valor.
	const LINKS := {1: 5, 6: 3}
	## La única orientación que lleva la luz al receptor.
	const SOLUTION: Array[int] = [0, 1, 0, 1, 0, 0, 0]
	## Celdas con muro (cortan el haz).
	const WALLS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(4, 4)]

	var turns: Array[int] = []

	func _init() -> void:
		for disc: Array in DISCS:
			turns.append(int(disc[1]))

	func rotate(index: int) -> void:
		if index >= 0 and index < turns.size() and not is_solved():
			turns[index] = (turns[index] + 1) % 2
			if LINKS.has(index):
				var other: int = LINKS[index]
				turns[other] = (turns[other] + 1) % 2

	## Los discos que hay que girar una vez (desde como están) para resolverlo, contando
	## los ejes. Ninguno si ya está resuelto.
	func discs_to_solve() -> Array[int]:
		var best: Array[int] = []
		var found := false
		for mask in 1 << DISCS.size():
			var trial := turns.duplicate()
			var presses: Array[int] = []
			for i in DISCS.size():
				if mask & (1 << i):
					presses.append(i)
					trial[i] = 1 - trial[i]
					if LINKS.has(i):
						trial[LINKS[i]] = 1 - trial[LINKS[i]]
			if trial == SOLUTION and (not found or presses.size() < best.size()):
				best = presses
				found = true
		return best

	func disc_at(cell: Vector2i) -> int:
		for i in DISCS.size():
			if DISCS[i][0] == cell:
				return i
		return -1

	## Recorrido del haz: celdas por las que pasa, en orden (incluida la del receptor si llega).
	func path() -> Array[Vector2i]:
		var cells: Array[Vector2i] = []
		var cell := SOURCE
		var direction := SOURCE_DIR
		for _step in SIZE.x * SIZE.y * 2:
			if cell.x < 0 or cell.y < 0 or cell.x >= SIZE.x or cell.y >= SIZE.y or cell in WALLS:
				break
			cells.append(cell)
			if cell == RECEPTOR:
				break
			var disc := disc_at(cell)
			if disc >= 0:
				direction = _reflect(direction, turns[disc])
			cell += direction
		return cells

	func is_solved() -> bool:
		var cells := path()
		return not cells.is_empty() and cells[-1] == RECEPTOR

	## «/» (0) cambia derecha↔arriba; «\» (1) cambia derecha↔abajo (y es simétrico).
	static func _reflect(direction: Vector2i, turn: int) -> Vector2i:
		if turn == 0:
			return Vector2i(-direction.y, -direction.x)
		return Vector2i(direction.y, direction.x)


## Piso 3 del templo, Sala de los reflejos (v1.1): bloques con un espejo fijo que se
## empujan por una rejilla hasta que el rayo del cristal sale por donde está el receptor.
## Une los bloques del piso 2 con la luz del 3: empujar es apuntar. Hay un bloque liso (corta
## el rayo) y columnas. La palanca deshace el último empujón.
class MirrorPuzzle:
	extends RefCounted
	const SIZE := Vector2i(4, 4)
	## El rayo entra por esta celda del borde, en esta dirección.
	const SOURCE := Vector2i(3, 0)
	const SOURCE_DIR := Vector2i(0, 1)
	## Y tiene que salir de la rejilla por esta celda, en esta dirección.
	const EXIT := Vector2i(0, 3)
	const EXIT_DIR := Vector2i(-1, 0)
	## Bloques: celda inicial y tipo (0 espejo «/», 1 espejo «\», 2 liso).
	const START: Array = [[Vector2i(1, 3), 1], [Vector2i(0, 1), 0], [Vector2i(3, 3), 2]]
	const PILLARS: Array[Vector2i] = [Vector2i(1, 2)]
	const PLAIN := 2

	var blocks: Array[Vector2i] = []
	var kinds: Array[int] = []
	var history: Array = []

	func _init() -> void:
		reset()

	func reset() -> void:
		blocks.clear()
		kinds.clear()
		history.clear()
		for entry: Array in START:
			blocks.append(entry[0])
			kinds.append(int(entry[1]))

	func block_at(cell: Vector2i) -> int:
		return blocks.find(cell)

	func in_grid(cell: Vector2i) -> bool:
		return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE.x and cell.y < SIZE.y

	func is_free(cell: Vector2i) -> bool:
		return in_grid(cell) and not cell in PILLARS and block_at(cell) < 0

	func push(index: int, direction: Vector2i) -> bool:
		if index < 0 or index >= blocks.size() or is_solved():
			return false
		if absi(direction.x) + absi(direction.y) != 1 or not is_free(blocks[index] + direction):
			return false
		history.append(blocks.duplicate())
		blocks[index] += direction
		return true

	func undo() -> bool:
		if history.is_empty() or is_solved():
			return false
		blocks.assign(history.pop_back())
		return true

	## Celdas que recorre el rayo, en orden. `out` (si se pasa) recibe en [0] la celda y en
	## [1] la dirección con la que sale de la rejilla, si sale.
	func path(out: Array = []) -> Array[Vector2i]:
		var cells: Array[Vector2i] = []
		var cell := SOURCE
		var direction := SOURCE_DIR
		for _step in SIZE.x * SIZE.y * 2:
			if not in_grid(cell):
				out.append(cell - direction)
				out.append(direction)
				break
			if cell in PILLARS:
				break
			cells.append(cell)
			var block := block_at(cell)
			if block >= 0:
				if kinds[block] == PLAIN:
					break
				direction = BeamPuzzle._reflect(direction, kinds[block])
			cell += direction
		return cells

	func is_solved() -> bool:
		var out: Array = []
		path(out)
		return out.size() == 2 and out[0] == EXIT and out[1] == EXIT_DIR

	## Los empujones [bloque, dirección] más cortos que lo resuelven desde como está.
	func solution() -> Array:
		var start := blocks.duplicate()
		var seen := {str(start): true}
		var queue: Array = [[start, []]]
		var found: Array = []
		var solved := false
		while not queue.is_empty() and not solved:
			var entry: Array = queue.pop_front()
			blocks.assign(entry[0])
			if is_solved():
				found = entry[1]
				solved = true
				break
			for i in blocks.size():
				for direction: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
					if not is_free(blocks[i] + direction):
						continue
					var next: Array = (entry[0] as Array).duplicate()
					next[i] = next[i] + direction
					if seen.has(str(next)):
						continue
					seen[str(next)] = true
					var steps: Array = (entry[1] as Array).duplicate()
					steps.append([i, direction])
					queue.append([next, steps])
		blocks.assign(start)
		return found


## Cascada gris: el agua baja por un canal que pasa por tres compuertas antes de llegar a
## la rueda del molino viejo; al girar, abre el hueco tras la cascada. Cada palanca mueve
## su compuerta y la siguiente (van unidas por la misma viga), así que no basta con abrir
## una a una. El agua corre en vivo: se ve hasta qué compuerta llega y por dónde se
## derrama. Pista: los peces tallados en la piedra del canal, nadando hacia la rueda.
class SluicePuzzle:
	extends RefCounted
	## Compuertas abiertas (el agua pasa). Empiezan así: la del medio abierta.
	const START: Array[bool] = [false, true, false]
	## Qué compuertas mueve cada palanca.
	const LEVERS: Array = [[0, 1], [1, 2], [2]]

	var open: Array[bool] = []

	func _init() -> void:
		open = START.duplicate()

	func pull(lever: int) -> void:
		if lever < 0 or lever >= LEVERS.size() or is_solved():
			return
		for gate: int in LEVERS[lever]:
			open[gate] = not open[gate]

	## Hasta dónde llega el agua: número de compuertas que cruza seguidas (3 = la rueda).
	func reach() -> int:
		var count := 0
		for gate in open:
			if not gate:
				break
			count += 1
		return count

	func is_solved() -> bool:
		return reach() == open.size()

	## Qué palancas faltan (cada una una vez, en cualquier orden) desde como está ahora.
	## La compuerta g la mueven las palancas g-1 y g: se resuelve de la primera a la última.
	func levers_to_solve() -> Array[int]:
		var pulls: Array[int] = []
		var previous := false
		for gate in open.size():
			var pull := (not open[gate]) != previous
			if pull:
				pulls.append(gate)
			previous = pull
		return pulls


## Pistas de Lumo (v0.50.6): nadie debería quedarse atascado en un puzzle. Cuenta los
## intentos fallidos de cada uno (antorchas en mal orden, bloques atascados o reiniciados,
## giros de disco o tirones de palanca sin resolver) y, al llegar a cada umbral, da la
## siguiente pista, cada vez más clara; la última casi dice la solución. Los intentos se
## guardan en la partida (`r1_hint_<puzzle>`): salir y volver no las reinicia.
class Hints:
	extends RefCounted
	## Intentos fallidos por pista: la 1.ª llega a STEP, la 2.ª a 2·STEP y la 3.ª a 3·STEP.
	const STEP := {&"torches": 2, &"blocks": 2, &"beam": 8, &"sluice": 4, &"mirrors": 8}
	const TEXT := {
		&"torches": [
			"Los pebeteros tienen símbolos… ¿No había unos iguales en el friso de la sala de los guardianes? Contaba algo, como un cuento.",
			"El friso de la sala de los guardianes es la vida de una planta: brota, la riegan, le da el sol… y al final, piedra.",
			"Hoja, gota, sol y piedra. Busca cada símbolo en los pebeteros, en ese orden.",
		],
		&"blocks": [
			"Las placas con bandas de hierro sólo se hunden con un bloque pesado; las lisas, con cualquiera. Los pesados sólo se mueven rodando contra ellos.",
			"Si un bloque se queda pegado a la pared sin placa, ya no sale: la palanca deshace tus empujones, uno a uno.",
			"Mueve primero los pesados a sus placas de hierro: luego los ligeros te estorbarían el paso.",
		],
		&"beam": [
			"Sigue la luz desde el tragaluz: cada disco la desvía. Y fíjate en las barras de bronce: unen dos discos.",
			"Los surcos del suelo marcan dónde empezaba y dónde acababa la luz. La luz baja en zigzag por el medio de la sala.",
			"",  # La última se calcula (RegionDirector): qué discos girar, y brillan.
		],
		&"mirrors": [
			"El rayo del cristal rebota en los bloques con espejo. El bloque liso lo corta: apártalo o úsalo de tope.",
			"El rayo tiene que salir por la boca de bronce del muro. Mira hacia dónde lo manda cada espejo: uno gira a un lado y el otro al contrario.",
			"",  # La última se calcula (TempleSapPlay): el siguiente empujón.
		],
		&"sluice": [
			"Mira bien: cada palanca mueve su compuerta… y la siguiente.",
			"Los peces tallados nadan hacia la rueda. Piensa compuerta a compuerta, desde la primera.",
			"",  # La última se calcula (RegionDirector): qué palancas faltan.
		],
	}

	var story: StoryProgress

	func _init(progress: StoryProgress = null) -> void:
		story = progress

	func tries(puzzle: StringName) -> int:
		return int(story.flag("r1_hint_%s" % puzzle, 0)) if story else int(_local.get(puzzle, 0))

	var _local := {}

	## Cuenta un intento fallido. Devuelve el nivel de pista que toca ahora (0, 1, 2) o -1.
	func fail(puzzle: StringName) -> int:
		if not STEP.has(puzzle):
			return -1
		var count := tries(puzzle) + 1
		if story:
			story.set_flag("r1_hint_%s" % puzzle, count)
		else:
			_local[puzzle] = count
		var step: int = STEP[puzzle]
		if count % step != 0 or count / step > 3:
			return -1
		return count / step - 1
