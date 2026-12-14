class_name RegionPuzzles
extends RefCounted
## Lógica de los puzzles de la región 1, sin nodos (docs/REGION1.md). Los builders sólo
## los dibujan y main.gd les pasa lo que hace el jugador. Ninguno necesita objetos
## concretos (restricción del prompt): fuego del farol, empujar, rodar y girar.


## Piso 1 del templo: antorchas en orden. La pista es el mural (cuatro símbolos en fila)
## y el símbolo tallado en cada pebetero. Fallar apaga todas y se vuelve a empezar.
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
class BlockPuzzle:
	extends RefCounted
	const SIZE := Vector2i(6, 6)
	## Bloques: posición inicial y si es pesado.
	const START: Array = [[Vector2i(1, 1), false], [Vector2i(4, 1), false], [Vector2i(2, 3), true]]
	## Placas (una por bloque; cualquier bloque vale en cualquier placa).
	const PLATES: Array[Vector2i] = [Vector2i(1, 4), Vector2i(4, 4), Vector2i(4, 2)]
	## Celdas con columna (no se puede empujar a ellas).
	const PILLARS: Array[Vector2i] = [Vector2i(3, 0), Vector2i(0, 3)]

	var blocks: Array[Vector2i] = []
	var heavy: Array[bool] = []

	func _init() -> void:
		reset()

	func reset() -> void:
		blocks.clear()
		heavy.clear()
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
		blocks[index] = target
		return true

	func plates_pressed() -> int:
		var total := 0
		for plate in PLATES:
			if block_at(plate) >= 0:
				total += 1
		return total

	func is_solved() -> bool:
		return plates_pressed() == PLATES.size()

	## ¿Se puede aún resolver? (Ningún bloque atascado en una esquina sin placa.)
	## Si no, la palanca del piso los devuelve a su sitio.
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
## girando discos-espejo (cada toque, un cuarto de vuelta). La pista son surcos de raíz
## en el suelo que marcan por dónde corría la luz antiguamente.
class BeamPuzzle:
	extends RefCounted
	const SIZE := Vector2i(5, 5)
	## El haz entra por aquí, moviéndose en esta dirección.
	const SOURCE := Vector2i(4, 0)
	const SOURCE_DIR := Vector2i(-1, 0)
	const RECEPTOR := Vector2i(0, 4)
	## Discos: celda y orientación inicial (0 = «/», 1 = «\»; girar alterna).
	## (Solución: 0, 1, 1, 0. Empiezan todos al revés.)
	const DISCS: Array = [[Vector2i(1, 0), 1], [Vector2i(1, 2), 0], [Vector2i(3, 2), 0], [Vector2i(3, 4), 1]]
	## Celdas con muro (cortan el haz).
	const WALLS: Array[Vector2i] = [Vector2i(0, 2), Vector2i(2, 1)]

	var turns: Array[int] = []

	func _init() -> void:
		for disc: Array in DISCS:
			turns.append(int(disc[1]))

	func rotate(index: int) -> void:
		if index >= 0 and index < turns.size() and not is_solved():
			turns[index] = (turns[index] + 1) % 2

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
