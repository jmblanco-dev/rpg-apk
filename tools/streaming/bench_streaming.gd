extends SceneTree
## Banco de pruebas del mapa por trozos (fase 2 del brief de la región 1).
##
## Uso (con ventana: sin --headless no se dibuja y no hay nada que medir):
##   Godot --path . -s res://tools/streaming/bench_streaming.gd [-- --seconds 40 --vsync]
##
## Recorre, a la velocidad del héroe (5,6 m/s), estos casos y mide cada fotograma con los
## mismos umbrales que PlaytestLog y PerfMonitor (tirón: > 40 ms; FPS bajos: < 30):
##   1. bosque de la región 1 (ForestBuilder: 240×200 m por trozos desde la v0.52.0; hasta
##      la v0.51.0 eran 80×80 m construidos al entrar);
##   2. mapa grande (384×384 m) generado de golpe;
##   3. mapa grande por trozos, generando en el hilo principal;
##   4. mapa grande por trozos con WorkerThreadPool (radio 2: 80×80 m cargados);
##   5. igual con radio 1 (48×48 m cargados).
## Al final de cada recorrido hay un viaje (salto de 200 m) y una carrera a ×3 para
## forzar la carga. Escribe .preview/streaming/results.json y una captura por caso.

const OUT := "res://.preview/streaming/"
const SPEED := 5.6
const WORLD_CHUNKS := 12  # de -12 a 11: 24×24 trozos de 16 m = 384 m

var _seconds := 40.0
var _results: Array[Dictionary] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--seconds" and i + 1 < args.size():
			_seconds = float(args[i + 1])
	if not "--vsync" in args:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _case("Bosque de la región 1 (240×200, por trozos)", &"current", {})
	await _case("Mapa 384×384 de golpe", &"eager", {})
	await _case("Trozos, hilo principal (radio 2)", &"stream", {"threaded": false, "load": 2, "keep": 3})
	await _case("Trozos + WorkerThreadPool (radio 2)", &"stream", {"threaded": true, "load": 2, "keep": 3})
	await _case("Trozos + WorkerThreadPool (radio 1)", &"stream", {"threaded": true, "load": 1, "keep": 2})
	await _case("Trozos + WorkerThreadPool (radio 2, doble densidad)", &"stream", {"threaded": true, "load": 2, "keep": 3, "density": 2.0})
	var file := FileAccess.open(OUT + "results.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"device": "%s · %s" % [OS.get_model_name(), OS.get_name()],
		"renderer": RenderingServer.get_current_rendering_method(), "gpu": RenderingServer.get_video_adapter_name(),
		"window": str(root.size), "vsync": DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED,
		"seconds": _seconds, "cases": _results}, "  "))
	_print_table()
	quit()


func _case(title: String, kind: StringName, options: Dictionary) -> void:
	print("\n== ", title)
	var scene := Node3D.new()
	scene.name = "Bench"
	root.add_child(scene)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	scene.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	scene.add_child(sun)
	ZoneAtmosphere.apply(environment.environment, sun, RegionOne.FOREST)
	var walker := Node3D.new()
	walker.name = "Walker"
	scene.add_child(walker)
	var camera := IsoCamera.new()
	camera.target = walker
	scene.add_child(camera)
	camera.make_current()
	var monitor := PerfMonitor.new()
	PerfMonitor.enabled = true
	var overlay := CanvasLayer.new()
	overlay.add_child(monitor)
	scene.add_child(overlay)
	var memory_before := Performance.get_monitor(Performance.MEMORY_STATIC)
	var result := {"title": title, "kind": String(kind)}
	var streamer: ChunkStreamer
	var started := Time.get_ticks_usec()
	var half := 30.0
	match kind:
		&"current":
			var forest := ForestBuilder.new()
			forest.name = "Arena"
			scene.add_child(forest)  # _ready → build()
			forest.stream_around(walker)
			streamer = forest.streamer
			half = 90.0
		&"eager":
			var generator := ForestChunks.new()
			generator.prepare()
			var world := Node3D.new()
			scene.add_child(world)
			for z in range(-WORLD_CHUNKS, WORLD_CHUNKS):
				for x in range(-WORLD_CHUNKS, WORLD_CHUNKS):
					var chunk := generator.build(Vector2i(x, z))
					generator.finish(chunk)
					world.add_child(chunk["node"])
			half = WORLD_CHUNKS * 16.0 - 30.0
		&"stream":
			streamer = ChunkStreamer.new()
			streamer.threaded = options["threaded"]
			streamer.load_radius = options["load"]
			streamer.keep_radius = options["keep"]
			streamer.min_coord = Vector2i(-WORLD_CHUNKS, -WORLD_CHUNKS)
			streamer.max_coord = Vector2i(WORLD_CHUNKS - 1, WORLD_CHUNKS - 1)
			var chunks := ForestChunks.new()
			chunks.density = options.get("density", 1.0)
			streamer.generator = chunks
			streamer.target = walker
			scene.add_child(streamer)
			streamer.load_now()
			half = WORLD_CHUNKS * 16.0 - 30.0
	result["enter_ms"] = (Time.get_ticks_usec() - started) / 1000.0
	camera.snap_to_target()
	for i in 10:
		await process_frame
	if streamer:
		streamer.reset_stats()
	# Recorrido: un circuito por el mapa, luego un viaje lejos y una carrera a ×3.
	var route: Array[Vector3] = [Vector3(-half, 0, -half), Vector3(half, 0, -half * 0.4), Vector3(half * 0.3, 0, half), Vector3(-half, 0, half * 0.6)]
	var frames := PackedFloat32Array()
	var gpu := PackedFloat32Array()
	var render_cpu := PackedFloat32Array()
	var viewport_rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	var draw_calls := PackedInt32Array()
	var primitives := PackedInt32Array()
	var loaded := PackedInt32Array()
	var holes := 0
	var hitch_causes := {}
	var low_seconds := 0
	var second := 0.0
	var second_frames := 0
	var phase_time := 0.0
	var leg := 0
	var shot_taken := false
	var travel_wait_ms := -1.0
	var travel_at := 0
	var total := _seconds + 14.0
	var elapsed := 0.0
	var last := Time.get_ticks_usec()
	while elapsed < total:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		var delta := minf(ms / 1000.0, 0.1)
		elapsed += delta
		# Movimiento.
		var speed := SPEED * (3.0 if elapsed > _seconds + 4.0 else 1.0)
		if elapsed < _seconds or elapsed > _seconds + 4.0:
			var goal := route[leg % route.size()]
			var to := goal - walker.global_position
			to.y = 0.0
			if to.length() < 1.0:
				leg += 1
			else:
				walker.global_position += to.normalized() * minf(speed * delta, to.length())
		elif travel_at == 0:
			# Viaje: aparece a 200 m (como al usar una fogata).
			travel_at = now
			var from := walker.global_position
			walker.global_position = Vector3(-signf(from.x) * half * 0.9, 0, -signf(from.z) * half * 0.9)
			camera.snap_to_target()
		if travel_at != 0 and travel_wait_ms < 0.0:
			if streamer == null or streamer.is_ready_around(1):
				travel_wait_ms = (now - travel_at) / 1000.0
		frames.append(ms)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid))
		render_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid) + RenderingServer.get_frame_setup_time_cpu())
		draw_calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if streamer:
			loaded.append(streamer.loaded_count())
			if not streamer.is_ready_around(1):
				holes += 1
		if ms > PlaytestLog.HITCH_MS and ms < 2000.0:
			var cause := String(PerfMonitor.recent_mark(int(ms)))
			hitch_causes[cause] = int(hitch_causes.get(cause, 0)) + 1
		second += delta
		second_frames += 1
		if second >= 1.0:
			if second_frames < PlaytestLog.LOW_FPS:
				low_seconds += 1
			second = 0.0
			second_frames = 0
		if not shot_taken and elapsed > _seconds * 0.5:
			shot_taken = true
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "%d_%s.png" % [_results.size() + 1, kind]))
			last = Time.get_ticks_usec()
	var sorted := frames.duplicate()
	sorted.sort()
	var sum := 0.0
	for value in frames:
		sum += value
	result["frames"] = frames.size()
	result["frame_ms_avg"] = sum / frames.size()
	result["frame_ms_p95"] = sorted[int(sorted.size() * 0.95)]
	result["frame_ms_p99"] = sorted[int(sorted.size() * 0.99)]
	result["frame_ms_max"] = sorted[sorted.size() - 1]
	result["hitches"] = hitch_causes.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	result["hitch_causes"] = hitch_causes
	result["low_fps_seconds"] = low_seconds
	# Puede ser 0 si el controlador no lo mide (en el Mac con el renderizador móvil, así).
	result["gpu_ms_avg"] = _avgf(gpu)
	result["render_cpu_ms_avg"] = _avgf(render_cpu)
	result["draw_calls_avg"] = _avg(draw_calls)
	result["draw_calls_max"] = _max(draw_calls)
	result["primitives_avg"] = _avg(primitives)
	result["memory_mb"] = (Performance.get_monitor(Performance.MEMORY_STATIC) - memory_before) / 1048576.0
	result["video_mb"] = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	result["nodes"] = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	result["travel_wait_ms"] = travel_wait_ms
	if streamer:
		var stats := streamer.stats
		result["chunks_loaded_avg"] = _avg(loaded)
		result["chunks_built"] = stats["built"]
		result["chunks_freed"] = stats["freed"]
		result["gen_ms_avg"] = float(stats["gen_usec_sum"]) / maxi(1, int(stats["built"])) / 1000.0
		result["gen_ms_max"] = stats["gen_usec_max"] / 1000.0
		result["attach_ms_avg"] = float(stats["attach_usec_sum"]) / maxi(1, int(stats["attached"])) / 1000.0
		result["attach_ms_max"] = stats["attach_usec_max"] / 1000.0
		result["free_ms_max"] = stats["free_usec_max"] / 1000.0
		result["streamer_main_ms_max"] = stats["main_usec_max"] / 1000.0
		result["hole_frames"] = holes
	print(JSON.stringify(result))
	_results.append(result)
	scene.queue_free()
	for i in 20:
		await process_frame


func _print_table() -> void:
	print("\n| Caso | Entrar (ms) | ms/fotograma media · p99 · máx | Tirones >40 ms | Draw calls | Triáng. (miles) | Memoria (MB) | Viaje: listo en (ms) | Generar trozo ms (media · máx) | Enganchar ms máx | Fotogramas con hueco |")
	print("|---|---|---|---|---|---|---|---|---|---|---|")
	for r in _results:
		var streamed: bool = r.has("gen_ms_avg")
		print("| %s | %.0f | %.1f · %.1f · %.0f | %d | %.0f | %.0f | %.1f | %s | %s | %s | %s |" % [r["title"], r["enter_ms"], r["frame_ms_avg"], r["frame_ms_p99"], r["frame_ms_max"],
			r["hitches"], r["draw_calls_avg"], r["primitives_avg"] / 1000.0, r["memory_mb"], ("%.0f" % r["travel_wait_ms"]) if streamed else "—",
			("%.1f · %.1f" % [r["gen_ms_avg"], r["gen_ms_max"]]) if streamed else "—", ("%.1f" % r["attach_ms_max"]) if streamed else "—", str(r["hole_frames"]) if streamed else "—"])


static func _avg(values: PackedInt32Array) -> float:
	if values.is_empty():
		return 0.0
	var sum := 0
	for v in values:
		sum += v
	return float(sum) / values.size()


static func _avgf(values: PackedFloat32Array) -> float:
	if values.is_empty():
		return 0.0
	var sum := 0.0
	for v in values:
		sum += v
	return sum / values.size()


static func _max(values: PackedInt32Array) -> int:
	var best := 0
	for v in values:
		best = maxi(best, v)
	return best
