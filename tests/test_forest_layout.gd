extends "res://tests/test_case.gd"
## Exterior de la región 1 en grande (v0.52.0): el trazado se puede recorrer entero, todo
## lo de la región cae dentro y libre, y los trozos del decorado respetan caminos, agua y
## sitios reservados.

const Check := preload("res://tools/region/layout_check.gd")


func _decor() -> ForestDecor:
	var decor := ForestDecor.new()
	var ground := ShaderMaterial.new()
	ground.shader = ArenaBuilder.GROUND_SHADER
	decor.materials = {
		&"solid": ToonMaterials.vertex_colored(0.25, true),
		&"foliage": ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.FOLIAGE, 0.25, true),
		&"grass": ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.GRASS),
		&"flat": ToonMaterials.vertex_colored(),
		&"contact": ToonMaterials.contact_shadow(),
		&"puddle": ToonMaterials.ground_patch(true),
		&"ground": ground,
	}
	decor.prepare()
	return decor


func test_everything_is_reachable_from_the_portal() -> void:
	var problems := Check.problems()
	assert_eq(problems.size(), 0, "trazado sin problemas: %s" % "; ".join(problems))


func test_region_fits_the_bigger_map() -> void:
	var half := RegionOne.HALF_EXTENTS
	assert_true(half.x >= 100.0 and half.y >= 80.0, "mapa de unos 240 × 200 m")
	for target: Array in Check.targets():
		var at: Vector3 = target[1]
		assert_true(absf(at.x) < half.x - 2.0 and absf(at.z) < half.y - 2.0, "%s dentro del mapa" % target[0])
	# Cada subzona del exterior tiene su fogata dentro o muy cerca.
	for id: StringName in RegionOne.ZONES:
		if id == &"cave" or id == &"temple":
			continue
		var entry: Array = RegionOne.ZONES[id]
		var fire: Vector3 = RegionOne.waypoint_position(id)
		assert_eq(RegionOne.waypoint_location(id), RegionOne.FOREST, "fogata de %s en el exterior" % id)
		assert_true(fire.distance_to(entry[1]) <= float(entry[2]) + 6.0, "la fogata de %s está en su subzona" % id)
	# Las tres higueras, una en cada claro distinto.
	var zones := {}
	for fig in RegionOne.FIGS:
		zones[RegionOne.zone_at(fig)] = true
	assert_eq(zones.size(), 3, "cada higuera en su subzona")


func test_river_blocks_except_at_crossings() -> void:
	var mid := Vector2(58.5, 0.0)
	assert_true(ForestLayout.blocked(Vector2(ForestLayout.RIVER[6].x, 10.0) + Vector2(0.4, 0), 0.0) or ForestLayout.blocked(mid, 0.0), "el río no se pisa")
	for spot: Vector2 in ForestLayout.BRIDGES + ForestLayout.FORDS:
		assert_false(ForestLayout.blocked(spot, 0.4), "se cruza por %s" % spot)
	assert_true(ForestLayout.blocked(Vector2(RegionOne.HALF_EXTENTS.x + 1.0, 0.0)), "fuera del mapa no")


## v0.61.0: el paso seco es el ancho del puente; a su lado el agua no se pisa.
func test_bridge_crossing_is_only_the_bridge() -> void:
	var bridge: Vector2 = ForestLayout.BRIDGES[0]
	var along := ForestLayout.river_direction(bridge)
	assert_false(ForestLayout.blocked(bridge, 0.0), "por el puente se cruza")
	assert_false(ForestLayout.blocked(bridge + along * 0.8, 0.0), "por todo su ancho")
	for side: float in [-1.0, 1.0]:
		assert_true(ForestLayout.blocked(bridge + along * side * 2.2, 0.0), "junto al puente es agua (%s)" % side)
		assert_true(ForestLayout.blocked(bridge + along * side * 3.5, 0.0), "y más allá también")


## v0.62.1: la colisión del río deja pasar al héroe (radio 0,38 m) por el centro de cada
## cruce. En la v0.61.0 las cajas del río se alargaban hacia el cruce y tapaban el puente.
func test_river_collision_leaves_every_crossing_open() -> void:
	var runs := ForestLayout.river_collision_runs()
	assert_true(runs.size() > 4, "el río tiene colisión (%d tramos)" % runs.size())
	var half_width := (ForestLayout.RIVER_WIDTH - 0.4) * 0.5
	for entry: Array in ForestLayout.crossings():
		var spot: Vector2 = entry[0]
		var across: Vector2 = (entry[2] as Vector2).orthogonal()
		var worst := INF
		for t in range(-30, 31):
			var point := spot + across * t * 0.1
			for run: Array in runs:
				worst = minf(worst, _distance_to_run(point, run[0], run[1], half_width))
		assert_true(worst >= 0.4, "por el centro del cruce en %s cabe el héroe (hueco %.2f m)" % [spot, worst])
	# Y fuera de los cruces el río sigue cerrado.
	var bridge: Vector2 = ForestLayout.BRIDGES[0]
	var along := ForestLayout.river_direction(bridge)
	var side := bridge + along * 3.0
	var blocked := false
	for run: Array in runs:
		blocked = blocked or _distance_to_run(side, run[0], run[1], half_width) <= 0.0
	assert_true(blocked, "a 3 m del puente el agua tiene colisión")


func _distance_to_run(point: Vector2, from: Vector2, to: Vector2, half_width: float) -> float:
	var axis := (to - from).normalized()
	var local := point - (from + to) * 0.5
	var along := absf(local.dot(axis)) - from.distance_to(to) * 0.5
	var across := absf(local.dot(axis.orthogonal())) - half_width
	return Vector2(maxf(along, 0.0), maxf(across, 0.0)).length() if along > 0.0 or across > 0.0 else -1.0


## v0.61.0: las peñas de los acantilados tienen colisión con su forma (antes el héroe se
## metía en la piedra hasta la línea del acantilado).
func test_cliff_crags_have_their_footprint() -> void:
	var decor := _decor()
	var crags := ForestDecor.crags(decor.world_seed)
	assert_true(crags.size() > 100, "hay peñas en los acantilados y los bordes (%d)" % crags.size())
	var crag: Dictionary = crags[0]
	var at: Vector2 = crag["at"]
	var coord := Vector2i(floori(at.x / ForestDecor.CHUNK), floori(at.y / ForestDecor.CHUNK))
	var chunk := decor.build(coord)
	var found := 0
	for circle: Array in ForestDecor.crag_footprint(crag):
		for entry: Array in chunk["obstacles"]:
			var point: Vector3 = entry[0]
			if Vector2(point.x, point.z).distance_to(circle[0]) < 0.01 and absf(float(entry[1]) - float(circle[1])) < 0.01:
				found += 1
				break
	assert_eq(found, 3, "los tres bloques de la peña tienen colisión")
	assert_true(float(ForestDecor.crag_footprint(crag)[0][1]) > 1.0, "y es del tamaño de la piedra")
	(chunk["node"] as Node).free()


func test_chunks_are_deterministic_and_keep_clear() -> void:
	var decor := _decor()
	# Un trozo del Bosque marchito con camino, uno del río (puente) y uno de la Hondonada.
	for coord: Vector2i in [Vector2i(1, 1), Vector2i(3, 3), Vector2i(-2, 4), Vector2i(2, -1)]:
		var first := decor.build(coord)
		var holder := {}
		var task := WorkerThreadPool.add_task(func() -> void: holder["chunk"] = decor.build(coord))
		WorkerThreadPool.wait_for_task_completion(task)
		var second: Dictionary = holder["chunk"]
		assert_eq(second["obstacles"], first["obstacles"], "el trozo %s sale igual en otro hilo" % coord)
		for entry: Array in first["obstacles"]:
			var at: Vector3 = entry[0]
			var point := Vector2(at.x, at.z)
			assert_true(ForestLayout.path_amount(at.x, at.z) <= 0.2, "ningún tronco en un camino (%s)" % point)
			assert_true(ForestLayout.river_distance(point) > ForestLayout.RIVER_WIDTH * 0.5, "ningún tronco en el río (%s)" % point)
			for spot in ForestLayout.reserved_points():
				assert_true(Vector2(spot.x, spot.z).distance_to(point) > 3.0, "ningún tronco encima de lo reservado (%s)" % point)
		decor.finish(first)
		assert_true(decor.obstacles.has(coord), "sus troncos cuentan para is_free")
		decor.forget(coord)
		assert_false(decor.obstacles.has(coord), "y se olvidan al soltarlo")
		for chunk: Dictionary in [first, second]:
			(chunk["node"] as Node).free()


func test_streamer_loads_the_forest_around_the_hero() -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var decor := _decor()
	var streamer := ChunkStreamer.new()
	streamer.chunk_size = ForestDecor.CHUNK
	var coords := decor.coord_range()
	streamer.min_coord = coords.position
	streamer.max_coord = coords.end
	streamer.generator = decor
	streamer.chunk_freed.connect(decor.forget)
	var hero := Node3D.new()
	hero.position = RegionOne.ENTRY
	streamer.target = hero
	root.add_child(streamer)
	streamer.load_now()
	var center := streamer.coord_of(RegionOne.ENTRY)
	assert_eq(streamer.loaded_count(), streamer.wanted(center, streamer.load_radius).size(), "lo de alrededor de la llegada, cargado")
	assert_true(coords.has_point(center), "la llegada cae dentro de los trozos del mapa")
	assert_true(decor.hits_obstacle(Vector3(9999, 0, 9999), 0.5) == false, "lejos no hay troncos")
	streamer.free()
	hero.free()


## v0.91.0: cada paraje del Bosque tiene su luz y entre parajes vuelve la del Bosque.
func test_each_place_has_its_own_light() -> void:
	var base: Dictionary = ZoneAtmosphere.ZONES[StoryProgress.FOREST]
	var light := ZoneLight.create(null, null, null, base)
	for id: StringName in ZoneLight.LOOKS:
		var center: Vector3 = RegionOne.ZONES[id][1]
		var look := light.target_at(center)
		assert_true((look["fog"] as Color).is_equal_approx(ZoneLight.LOOKS[id]["fog"]), "%s: su niebla en el centro" % id)
	var between := light.target_at(Vector3(-130, 0, 110))
	assert_true((between["sun"] as Color).is_equal_approx(base["sun"]), "lejos de los parajes, la luz del Bosque")
	light.free()


## v0.91.0: los lugares de referencia caen dentro de su paraje, fuera del camino y del agua.
func test_landmarks_sit_in_their_place() -> void:
	for pair: Array in [[RegionOne.GREAT_DEADWOOD, &"withered"], [RegionOne.ASH_CAIRN, &"ridge"]]:
		var at: Vector3 = pair[0]
		assert_eq(RegionOne.zone_at(at), pair[1], "%s en su paraje" % pair[1])
		assert_true(ForestLayout.path_amount(at.x, at.z) < 0.1, "%s fuera del camino" % pair[1])
		assert_true(ForestLayout.river_distance(Vector2(at.x, at.z)) > 5.0, "%s lejos del río" % pair[1])


## v0.92.0: la luz del momento se mezcla encima de la del sitio.
func test_boss_and_victory_change_the_light() -> void:
	var base: Dictionary = ZoneAtmosphere.ZONES[StoryProgress.FOREST]
	var light := ZoneLight.create(null, null, null, base, false)
	var calm := light.target_at(Vector3.ZERO)
	light.set("_boss", 1.0)
	var fight := light.target_at(Vector3.ZERO)
	assert_true(float(fight["contrast"]) > float(calm["contrast"]), "en la pelea, más contraste")
	assert_true(float(fight["ambient_energy"]) < float(calm["ambient_energy"]), "en la pelea, menos luz ambiente")
	light.victory()
	var won := light.target_at(Vector3.ZERO)
	assert_true((won["light"] as Vector3).x > (calm["light"] as Vector3).x, "al ganar, luces más cálidas")
	light.set("_victory", 0.0)
	light.set("_gloom", 1.0)
	var gloom := light.target_at(Vector3.ZERO)
	assert_true((gloom["shade"] as Vector3).z > (calm["shade"] as Vector3).z, "en la Penumbra, sombras más frías")
	light.free()


## v1.0.1: nada de hierba dentro de la poza ni del arroyo de la cascada.
func test_grass_stays_out_of_the_fall_water() -> void:
	var decor := ForestDecor.new()
	var ctx := {"stream": ForestLayout.segments_near(Rect2(30, -90, 40, 20), [RegionOne.FALL_STREAM], 3.0)}
	assert_true(decor._in_fall_water(ctx, Vector2(RegionOne.POOL.x, RegionOne.POOL.z)), "la poza")
	assert_true(decor._in_fall_water(ctx, RegionOne.FALL_STREAM[2]), "el arroyo")
	assert_false(decor._in_fall_water(ctx, RegionOne.FALL_STREAM[2] + Vector2(0, 4)), "la orilla, no")


## v1.0.1: el borde de un camino en diagonal se parte por su propia diagonal (antes, sierra).
func test_ground_quads_follow_the_path_edge() -> void:
	# Las esquinas 1 (derecha) y 2 (abajo) son camino a medias; 0 fuera y 3 dentro.
	var falling := PackedColorArray([Color(0, 0, 0), Color(0.5, 0, 0), Color(0.5, 0, 0), Color(1, 0, 0)])
	var rising := PackedColorArray([Color(0.5, 0, 0), Color(0, 0, 0), Color(1, 0, 0), Color(0.5, 0, 0)])
	assert_eq(_shared_diagonal(falling), [1, 2])
	assert_eq(_shared_diagonal(rising), [0, 3])


func _shared_diagonal(colors: PackedColorArray) -> Array:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Vector3(1, 0, 1)]:
		tool.add_vertex(corner)
	ForestDecor._quad(tool, colors, 0, 1, 2)
	var uses := {}
	for index in tool.commit().surface_get_arrays(0)[Mesh.ARRAY_INDEX]:
		uses[index] = int(uses.get(index, 0)) + 1
	var shared := uses.keys().filter(func(index: int) -> bool: return uses[index] == 2)
	shared.sort()
	return shared


## v1.0.1: cada camino tiene su ancho; la llegada es el más ancho y los atajos, sendas.
func test_paths_have_a_hierarchy() -> void:
	assert_eq(ForestLayout.PATH_WIDTHS.size(), ForestLayout.PATHS.size(), "un ancho por camino")
	assert_eq(ForestLayout.PATH_WIDTHS[0], ForestLayout.PATH_WIDTHS.max(), "el de la llegada, el más ancho")
	var arrival: Vector2 = (ForestLayout.PATHS[0][2] + ForestLayout.PATHS[0][3]) * 0.5
	var trail: Vector2 = (ForestLayout.PATHS[14][2] + ForestLayout.PATHS[14][3]) * 0.5
	assert_true(ForestLayout.path_amount(arrival.x, arrival.y) > 0.95)
	assert_true(absf(ForestLayout.path_amount(trail.x, trail.y) - ForestLayout.TRAIL_WEAR) < 0.02, "la senda, a medio borrar")
	# Lo que usa el generador por trozos coincide con la cuenta entera.
	for at: Vector2 in [arrival, trail, trail + Vector2(0.7, 0.4)]:
		var near := ForestLayout.path_segments_near(Rect2(at - Vector2.ONE, Vector2.ONE * 2.0), 3.0)
		assert_true(absf(ForestLayout.path_amount_in(at, near, [], 0.0) - ForestLayout.path_amount(at.x, at.y)) < 0.01)
