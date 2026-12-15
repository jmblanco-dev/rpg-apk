extends "res://tests/test_case.gd"
## Mapa por trozos (prototipo de la fase 2): qué se carga, qué se libera y que un trozo
## sale igual se genere donde se genere.


class FakeChunks:
	extends RefCounted
	var built: Array[Vector2i] = []
	var finished := 0
	var _mutex := Mutex.new()

	func build(coord: Vector2i) -> Dictionary:
		_mutex.lock()
		built.append(coord)
		_mutex.unlock()
		return {"node": Node3D.new()}

	func finish(_chunk: Dictionary) -> void:
		finished += 1


var _root: Window
var _target: Node3D


func before_each() -> void:
	_root = (Engine.get_main_loop() as SceneTree).root


func _streamer(threaded: bool, load_radius: int = 1, keep_radius: int = 2) -> ChunkStreamer:
	_target = Node3D.new()
	_root.add_child(_target)
	var streamer := ChunkStreamer.new()
	streamer.threaded = threaded
	streamer.load_radius = load_radius
	streamer.keep_radius = keep_radius
	streamer.generator = FakeChunks.new()
	streamer.target = _target
	_root.add_child(streamer)
	return streamer


func _done(streamer: ChunkStreamer) -> void:
	streamer.free()
	_target.free()


func test_wanted_is_nearest_first_and_inside_the_world() -> void:
	var streamer := ChunkStreamer.new()
	streamer.min_coord = Vector2i(-2, -2)
	streamer.max_coord = Vector2i(1, 1)
	var around := streamer.wanted(Vector2i.ZERO, 2)
	assert_eq(around[0], Vector2i.ZERO, "primero el trozo donde estás")
	assert_eq(around.size(), 16, "fuera de los límites del mundo no se pide nada (4×4)")
	assert_eq(streamer.wanted(Vector2i(-2, -2), 1).size(), 4, "en la esquina, sólo lo que hay")
	assert_eq(streamer.coord_of(Vector3(-0.1, 0, 15.9)), Vector2i(-1, 0), "las coordenadas redondean hacia abajo")
	streamer.free()


func test_main_thread_attaches_one_per_frame_and_frees_far_chunks() -> void:
	var streamer := _streamer(false)
	streamer._process(0.0)
	assert_eq(streamer.loaded_count(), 0, "el primer fotograma sólo genera")
	for i in 12:
		streamer._process(0.0)
	assert_eq(streamer.loaded_count(), 9, "radio 1: 3×3 trozos")
	assert_true(streamer.is_ready_around(1), "sin huecos alrededor")
	var generator := streamer.generator as FakeChunks
	assert_eq(generator.built.size(), 9, "cada trozo se genera una vez")
	assert_eq(generator.finished, 9, "y se termina (colisiones) al engancharlo")
	# Tres trozos a la derecha: la columna -1 queda a 4 (> keep_radius 2) y la 1, a 2.
	_target.position = Vector3(16.0 * 3 + 1, 0, 1)
	streamer._process(0.0)
	assert_false(streamer.is_loaded(Vector2i(-1, 0)), "lo que queda a más de keep_radius se libera")
	assert_true(streamer.is_loaded(Vector2i(1, 0)), "lo que sigue cerca se queda")
	for i in 12:
		streamer._process(0.0)
	assert_true(streamer.is_ready_around(1), "y alrededor del nuevo sitio se carga")
	var count := generator.built.size()
	streamer._process(0.0)
	assert_eq(generator.built.size(), count, "quieto no se genera nada más")
	_done(streamer)


func test_worker_threads_fill_the_area() -> void:
	var streamer := _streamer(true)
	for i in 400:
		streamer._process(0.0)
		if streamer.is_ready_around(1):
			break
		OS.delay_msec(1)
	assert_true(streamer.is_ready_around(1), "con hilos también se llena (cargados: %d)" % streamer.loaded_count())
	assert_eq(streamer.pending_count(), 0, "sin tareas colgando")
	_done(streamer)


func test_forest_chunk_is_the_same_on_any_thread() -> void:
	var chunks := ForestChunks.new()
	chunks.prepare()
	var first := chunks.build(Vector2i(2, -3))
	var holder := {}
	var task := WorkerThreadPool.add_task(func() -> void: holder["chunk"] = chunks.build(Vector2i(2, -3)))
	WorkerThreadPool.wait_for_task_completion(task)
	var second: Dictionary = holder["chunk"]
	assert_eq(second["instances"], first["instances"], "mismas piezas")
	assert_eq(second["triangles"], first["triangles"], "mismos triángulos")
	assert_eq(second["obstacles"], first["obstacles"], "mismos obstáculos")
	var other := chunks.build(Vector2i(5, 1))
	assert_true(other["obstacles"] != first["obstacles"], "otro trozo, otro reparto")
	assert_true(int(first["triangles"]) < 25000, "un trozo de 16×16 m cabe en el presupuesto (%d triángulos)" % first["triangles"])
	chunks.finish(first)
	assert_true((first["node"] as Node).get_node_or_null(^"Collision") != null or (first["obstacles"] as Array).is_empty(), "los troncos llevan colisión")
	for chunk: Dictionary in [first, second, other]:
		(chunk["node"] as Node).free()


func test_paths_stay_clear_of_trees() -> void:
	var chunks := ForestChunks.new()
	chunks.prepare()
	for coord: Vector2i in [Vector2i(0, 0), Vector2i(0, -1), Vector2i(-1, 2)]:
		var chunk := chunks.build(coord)
		for entry: Array in chunk["obstacles"]:
			var at: Vector3 = entry[0]
			assert_true(ForestChunks.path_amount(at.x, at.z) <= 0.05, "ningún tronco en el camino (%s)" % at)
		(chunk["node"] as Node).free()
