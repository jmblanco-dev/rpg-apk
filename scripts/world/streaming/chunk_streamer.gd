class_name ChunkStreamer
extends Node3D
## Mundo por trozos (prototipo de la fase 2 del brief de la región 1).
##
## Divide el suelo en cuadrados de `chunk_size` metros. Alrededor del objetivo (el
## héroe) mantiene cargados los trozos a menos de `load_radius` (distancia de
## Chebyshev, en trozos) y libera los que pasan de `keep_radius` (el margen evita que un
## trozo entre y salga al ir y venir por el borde).
##
## Generar un trozo (suelo, decorado agrupado, lista de obstáculos) no toca el árbol de
## escena, así que va en un hilo del WorkerThreadPool. En el hilo principal sólo se
## engancha el trozo ya hecho y se le ponen las colisiones, como mucho
## `attach_per_frame` por fotograma y empezando por el más cercano. Sin hilos
## (`threaded = false`) se genera también en el hilo principal: sirve para comparar.
##
## El generador es cualquier objeto con:
##   build(coord: Vector2i) -> Dictionary   (en el hilo; devuelve al menos "node": Node3D)
##   finish(chunk: Dictionary) -> void      (en el hilo principal, antes de engancharlo)
## y, si tiene, prepare() (en el hilo principal, una vez: calentar cachés).

signal chunk_attached(coord: Vector2i)
signal chunk_freed(coord: Vector2i)

@export var chunk_size := 16.0
@export var load_radius := 2
@export var keep_radius := 3
@export var attach_per_frame := 1
## Trozos generándose a la vez como mucho.
@export var max_tasks := 4
@export var threaded := true
## Límites del mundo en trozos (incluidos). Fuera no se genera nada.
@export var min_coord := Vector2i(-12, -12)
@export var max_coord := Vector2i(11, 11)

var target: Node3D
var generator: Object
## Medidas: generar (en el hilo), enganchar y liberar (en el principal), en µs.
var stats := {}

var _loaded: Dictionary = {}  # Vector2i -> Node3D
var _tasks: Dictionary = {}  # Vector2i -> id de WorkerThreadPool
var _done: Dictionary = {}  # Vector2i -> resultado de build (protegido por _mutex)
var _mutex := Mutex.new()
var _prepared := false


func _init() -> void:
	reset_stats()


func reset_stats() -> void:
	stats = {"built": 0, "attached": 0, "freed": 0, "discarded": 0,
		"gen_usec_sum": 0, "gen_usec_max": 0, "attach_usec_sum": 0, "attach_usec_max": 0,
		"free_usec_max": 0, "main_usec_max": 0}


func coord_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / chunk_size), floori(point.z / chunk_size))


func is_loaded(coord: Vector2i) -> bool:
	return _loaded.has(coord)


func loaded_count() -> int:
	return _loaded.size()


func pending_count() -> int:
	return _tasks.size() + _done.size()


## Trozos que deberían estar (dentro del mundo y de `radius` alrededor de `center`),
## del más cercano al más lejano.
func wanted(center: Vector2i, radius: int) -> Array[Vector2i]:
	var list: Array[Vector2i] = []
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var coord := center + Vector2i(dx, dz)
			if coord.x < min_coord.x or coord.y < min_coord.y or coord.x > max_coord.x or coord.y > max_coord.y:
				continue
			list.append(coord)
	list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - center).length_squared() < (b - center).length_squared())
	return list


## ¿Están ya todos los trozos de `radius` alrededor del objetivo? (sin huecos a la vista)
func is_ready_around(radius: int) -> bool:
	if target == null:
		return false
	for coord in wanted(coord_of(_target_point()), radius):
		if not _loaded.has(coord):
			return false
	return true


## Carga ya, en el hilo principal, todo lo de alrededor (al entrar en la zona, tras la
## pantalla de carga).
func load_now() -> void:
	_prepare()
	for coord in wanted(coord_of(_target_point()), load_radius):
		if not _loaded.has(coord):
			_attach(coord, _build(coord))


func _process(_delta: float) -> void:
	if target == null or generator == null:
		return
	_prepare()
	var started := Time.get_ticks_usec()
	var center := coord_of(_target_point())
	_collect_finished()
	_unload_far(center)
	_attach_ready(center)
	_request(center)
	stats["main_usec_max"] = maxi(int(stats["main_usec_max"]), Time.get_ticks_usec() - started)


func _exit_tree() -> void:
	# No dejar tareas sueltas: esperan a acabar antes de soltar el generador.
	for coord: Vector2i in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[coord])
	_tasks.clear()
	_mutex.lock()
	for coord: Vector2i in _done:
		var node: Node = _done[coord].get("node")
		if node and not node.is_inside_tree():
			node.free()
	_done.clear()
	_mutex.unlock()


func _prepare() -> void:
	if _prepared:
		return
	_prepared = true
	if generator.has_method("prepare"):
		generator.call("prepare")


## ¿Sin pantalla (`--headless`)? Su renderizador vacío no es seguro entre hilos: generar
## trozos en paralelo corrompía sus RID de mallas (v0.99.1).
static func dummy_renderer() -> bool:
	return DisplayServer.get_name() == "headless"


func _request(center: Vector2i) -> void:
	for coord in wanted(center, load_radius):
		if _tasks.size() >= max_tasks and threaded:
			return
		if _loaded.has(coord) or _tasks.has(coord) or _done.has(coord):
			continue
		if threaded:
			_tasks[coord] = WorkerThreadPool.add_task(_build_in_thread.bind(coord), false, "chunk %s" % coord)
		else:
			# Sin hilos: generar cuesta un fotograma del hilo principal. Uno por fotograma.
			_done[coord] = _build(coord)
			return


func _build_in_thread(coord: Vector2i) -> void:
	var chunk := _build(coord)
	_mutex.lock()
	_done[coord] = chunk
	_mutex.unlock()


func _build(coord: Vector2i) -> Dictionary:
	var started := Time.get_ticks_usec()
	var chunk: Dictionary = generator.call("build", coord)
	chunk["gen_usec"] = Time.get_ticks_usec() - started
	return chunk


func _collect_finished() -> void:
	for coord: Vector2i in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[coord]):
			WorkerThreadPool.wait_for_task_completion(_tasks[coord])
			_tasks.erase(coord)


func _attach_ready(center: Vector2i) -> void:
	_mutex.lock()
	var ready: Array = _done.keys()
	_mutex.unlock()
	ready.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - center).length_squared() < (b - center).length_squared())
	var attached := 0
	for coord: Vector2i in ready:
		_mutex.lock()
		var chunk: Dictionary = _done[coord]
		_done.erase(coord)
		_mutex.unlock()
		if _chebyshev(coord - center) > keep_radius:
			# Ya no hace falta (se ha ido lejos mientras se generaba).
			(chunk["node"] as Node).free()
			stats["discarded"] = int(stats["discarded"]) + 1
			continue
		if attached >= attach_per_frame:
			# Vuelve a la cola para el siguiente fotograma.
			_mutex.lock()
			_done[coord] = chunk
			_mutex.unlock()
			continue
		_attach(coord, chunk)
		attached += 1


func _attach(coord: Vector2i, chunk: Dictionary) -> void:
	var gen := int(chunk.get("gen_usec", 0))
	stats["built"] = int(stats["built"]) + 1
	stats["gen_usec_sum"] = int(stats["gen_usec_sum"]) + gen
	stats["gen_usec_max"] = maxi(int(stats["gen_usec_max"]), gen)
	var started := Time.get_ticks_usec()
	if generator.has_method("finish"):
		generator.call("finish", chunk)
	var node := chunk["node"] as Node3D
	node.name = "Chunk_%d_%d" % [coord.x, coord.y]
	add_child(node)
	_loaded[coord] = node
	var spent := Time.get_ticks_usec() - started
	stats["attached"] = int(stats["attached"]) + 1
	stats["attach_usec_sum"] = int(stats["attach_usec_sum"]) + spent
	stats["attach_usec_max"] = maxi(int(stats["attach_usec_max"]), spent)
	PerfMonitor.mark(&"chunk")
	chunk_attached.emit(coord)


func _unload_far(center: Vector2i) -> void:
	for coord: Vector2i in _loaded.keys():
		if _chebyshev(coord - center) <= keep_radius:
			continue
		var started := Time.get_ticks_usec()
		var node: Node3D = _loaded[coord]
		_loaded.erase(coord)
		remove_child(node)
		node.queue_free()
		stats["freed"] = int(stats["freed"]) + 1
		stats["free_usec_max"] = maxi(int(stats["free_usec_max"]), Time.get_ticks_usec() - started)
		chunk_freed.emit(coord)


func _target_point() -> Vector3:
	return target.global_position if target.is_inside_tree() else target.position


static func _chebyshev(offset: Vector2i) -> int:
	return maxi(absi(offset.x), absi(offset.y))
