class_name ForestDecor
extends RefCounted
## Generador de los trozos del exterior de la región 1 para ChunkStreamer (v0.52.0).
##
## Cada trozo de 16 × 16 m lleva su suelo (rejilla con los canales de la máscara de
## ground.gdshader en el color de los vértices), los árboles, matas, hierba, piedras y
## flores de su subzona, las rocas de los acantilados y los bordes del mapa que caen en él,
## y la lista de troncos con colisión. Sale sólo de su coordenada y de `world_seed`: es
## siempre igual, se genere cuando se genere.
##
## `build` corre en un hilo: usa sólo ForestLayout (datos puros), lo que `prepare` dejó
## hecho en el hilo principal (mallas y los materiales apagables del ForestBuilder) y sus
## propias variables locales. Las colisiones se ponen en `finish`, ya en el hilo principal.
##
## Estilo de cada subzona (las piezas propias llegan en la v0.53.0):
##   bosque y Bosque marchito: pinos (media parte secos), árboles redondos y tocones.
##   Hondonada húmeda: setas grandes azul-violeta y matas frías. Cresta de ceniza: pinos
##   secos, rocas grandes y poca hierba. Ciénaga de raíces: árboles muertos, charcos y
##   juncos. Claro de la higuera: más árboles redondos. Aldea: sin árboles.

## Trozos de 16 m con radio 2 (5 × 5 cargados). Con 32 m y radio 1 se dibujaba el doble
## de triángulos y casi las mismas llamadas (medido en la v0.52.0, docs/STREAMING.md).
const CHUNK := 16.0
## Variantes de cada forma (menos variantes, menos lotes por trozo).
const BLOB_VARIANTS := 2
const ROCK_VARIANTS := 2
const GROUND_STEP := 0.5
const TREES_PER_M2 := 0.05
const TUFTS_PER_M2 := 0.17
const STONES_PER_M2 := 0.0125
## Metros de bosque que se dibujan más allá del borde jugable.
const OUTER := 16.0
## Distancia mínima de un árbol al centro de un camino (lado de la cámara / lado lejano).
const PATH_ROOM_NEAR := 3.6
const PATH_ROOM_FAR := 2.5
## Paso de las rocas de los acantilados y de la hilera del borde.
const CLIFF_STEP := 1.8
const EDGE_STEP := 1.3

const DEAD_WOOD := Color(0.6, 0.45, 0.33)
const DEAD_WOOD_DARK := Color(0.44, 0.33, 0.26)
const ASH_PINE := Color(0.24, 0.56, 0.36)
const ASH_LEAF := Color(0.44, 0.72, 0.32)
const ASH_GRASS := Color(0.42, 0.66, 0.27)
const STONE := Color(0.76, 0.75, 0.76)
const STONE_DARK := Color(0.6, 0.6, 0.66)
const CLIFF := Color(0.55, 0.54, 0.58)
const CAPS: Array[Color] = [Color(0.46, 0.52, 0.96), Color(0.64, 0.46, 0.92), Color(0.42, 0.72, 0.96)]
const STALK := Color(0.88, 0.85, 0.78)
const COLD_LEAF := Color(0.36, 0.62, 0.62)
const COLD_GRASS := Color(0.36, 0.6, 0.5)
const DRY_PINE := Color(0.46, 0.5, 0.3)
const RIDGE_ROCK := Color(0.66, 0.58, 0.52)
const DRY_GRASS := Color(0.62, 0.6, 0.34)
const MARSH_LEAF := Color(0.3, 0.48, 0.32)
const REED := Color(0.52, 0.58, 0.3)
const PUDDLE := Color(0.26, 0.36, 0.42)
const FLOWERS: Array[Color] = [Color(1, 0.95, 0.9), Color(1, 0.85, 0.3), Color(1, 0.5, 0.65), Color(0.6, 0.7, 1.0)]
## Árboles por subzona (multiplica a TREES_PER_M2) y hierba.
const TREE_DENSITY := {&"": 1.0, &"village": 0.0, &"withered": 1.0, &"waterfall": 0.8, &"fig_glade": 0.7,
	&"hollow": 0.85, &"ridge": 0.6, &"marsh": 0.75, &"cave": 0.9, &"temple": 0.9}
const GRASS_DENSITY := {&"ridge": 0.5, &"marsh": 0.8, &"village": 1.2}

var world_seed := 31
var density := 1.0
## Materiales del ForestBuilder (los apaga la Penumbra): "solid", "foliage", "grass",
## "flat", "contact" y "ground". Se ponen antes de que empiece a cargar.
var materials: Dictionary = {}
## Si las flores de los trozos se ven (el color ha vuelto a la región).
var blooms_visible := false
## Troncos con colisión de cada trozo enganchado {Vector2i: [[Vector3, radio]…]} (sólo
## en el hilo principal: lo rellena `finish` y lo vacía `forget`).
var obstacles: Dictionary = {}

var _meshes: Dictionary = {}
var _shapes: Dictionary = {}
var _reserved: Array[Vector2] = []
var _avoid: Array = []  # [centro Vector2, radio]: nada de árboles (aldea, estanque, puertas…)
var _channel: Array = []  # tramos [a, b] del canal de la cascada
var _bloom_centers: Array = []  # [centro Vector2, radio menor, radio mayor]


## En el hilo principal, una vez (ChunkStreamer la llama antes del primer trozo).
func prepare() -> void:
	for i in BLOB_VARIANTS:
		_meshes[StringName("blob%d" % i)] = PropFactory.blob(i)
	for i in ROCK_VARIANTS:
		_meshes[StringName("rock%d" % i)] = PropFactory.blob(i, 0.24)
	_meshes[&"stone"] = PropFactory.blob(1, 0.22)
	_meshes[&"trunk"] = PropFactory.trunk()
	_meshes[&"cone"] = PropFactory.cone()
	_meshes[&"grass"] = PropFactory.grass_tuft()
	_meshes[&"flower"] = PropFactory.flower()
	_meshes[&"flagstone"] = PropFactory.flagstone()
	var contact := PlaneMesh.new()
	contact.size = Vector2.ONE * 2.0
	_meshes[&"contact"] = contact
	ForestLayout.glades()
	_reserved.clear()
	for point in ForestLayout.reserved_points():
		_reserved.append(Vector2(point.x, point.z))
	var village: Array = RegionOne.ZONES[&"village"]
	_avoid = [
		[_flat(village[1]), float(village[2]) + 1.0],
		[_flat(RegionOne.POOL), 7.0],
		[_flat(RegionOne.WATERFALL), 6.0],
		[_flat(RegionOne.TEMPLE_DOOR), 9.0],
		[_flat(RegionOne.CAVE_DOOR), 5.0],
		[_flat(RegionOne.THORN_POCKET), 5.0],
		[_flat(RegionOne.PLAZA_PORTAL), 5.0],
	]
	for fig in RegionOne.FIGS:
		_avoid.append([_flat(fig), 4.5])
	var order: Array[Vector3] = [RegionOne.SLUICE_SOURCE]
	order.append_array(RegionOne.SLUICE_GATES)
	order.append(RegionOne.SLUICE_WHEEL)
	_channel.clear()
	for i in order.size() - 1:
		_channel.append([_flat(order[i]), _flat(order[i + 1])])
	_bloom_centers = [[_flat(village[1]), 2.0, 13.0]]
	for fig in RegionOne.FIGS:
		_bloom_centers.append([_flat(fig), 2.5, 9.0])


## Trozos que hay que generar (todo el mapa más el bosque de fuera).
func coord_range() -> Rect2i:
	var half := RegionOne.HALF_EXTENTS + Vector2(OUTER, OUTER)
	var low := Vector2i(floori(-half.x / CHUNK), floori(-half.y / CHUNK))
	var high := Vector2i(floori(half.x / CHUNK), floori(half.y / CHUNK))
	return Rect2i(low, high - low)


# --- Hilo -----------------------------------------------------------------------------

## En un hilo. Devuelve {"node", "coord", "obstacles": [[Vector3, radio]…]}.
func build(coord: Vector2i) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, coord.x, coord.y])
	var noise := _new_noise()
	var origin := Vector2(coord.x * CHUNK, coord.y * CHUNK)
	var rect := Rect2(origin, Vector2(CHUNK, CHUNK))
	var ctx := {
		"rect": rect,
		"noise": noise,
		"paths": ForestLayout.segments_near(rect, ForestLayout.PATHS, 2.5),
		"river": ForestLayout.segments_near(rect, [ForestLayout.RIVER], ForestLayout.RIVER_WIDTH + 3.0),
		"cliffs": ForestLayout.segments_near(rect, ForestLayout.CLIFFS, 4.0),
		"roots": _near_pairs(rect, ForestLayout.ROOTS, 3.0),
		"channel": _near_pairs(rect, _channel, 3.0),
		"glades": _near_points(rect, ForestLayout.glades(), ForestLayout.GLADE_RADIUS + 2.0),
		"reserved": _near_points(rect, _reserved, 4.0),
		"batches": {},
		"blooms": {},
		"obstacles": [],
		"placed": [],
	}
	_cliff_rocks(ctx)
	_border(ctx)
	_trees(ctx, rng)
	_ground_cover(ctx, rng)
	_flowers(ctx, rng)
	var root := Node3D.new()
	_pack(ctx["batches"], root)
	if not (ctx["blooms"] as Dictionary).is_empty():
		var blooms := Node3D.new()
		blooms.name = "Blooms"
		blooms.visible = false
		_pack(ctx["blooms"], blooms)
		root.add_child(blooms)
	root.add_child(_ground(origin, ctx))
	return {"node": root, "coord": coord, "obstacles": ctx["obstacles"]}


## Acantilados del interior (rocas en fila a lo largo de cada tramo). Cada roca es del
## trozo donde cae su centro, y su forma sale de su sitio en el tramo, no del trozo: así
## los trozos vecinos no las repiten ni las cambian.
func _cliff_rocks(ctx: Dictionary) -> void:
	var rect: Rect2 = ctx["rect"]
	for line_index in ForestLayout.CLIFFS.size():
		var line: Array = ForestLayout.CLIFFS[line_index]
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			if not Rect2(a, Vector2.ZERO).expand(b).grow(3.0).intersects(rect, true):
				continue
			var count := maxi(1, ceili(a.distance_to(b) / CLIFF_STEP))
			var side := (b - a).normalized().orthogonal()
			for k in count + 1:
				var rock := RandomNumberGenerator.new()
				rock.seed = hash([world_seed, 7, line_index, i, k])
				var point := a.lerp(b, float(k) / count) + side * rock.randf_range(-0.6, 0.6)
				if rect.has_point(point):
					_cliff_rock(ctx, point, rock.randf_range(2.0, 3.0), rock)


## Bordes del mapa: al norte y al oeste (lados lejanos) acantilado; al sur y al este (lados
## de la cámara) una hilera baja de rocas y matas. Fuera, bosque: alto sólo en los lados
## lejanos, para no tapar al héroe.
func _border(ctx: Dictionary) -> void:
	var rect: Rect2 = ctx["rect"]
	var half := RegionOne.HALF_EXTENTS
	var inner := Rect2(-half, half * 2.0)
	if inner.grow(-3.0).encloses(rect):
		return
	# Hileras a lo largo de cada lado: [normal hacia fuera, distancia del borde].
	for side in 4:
		var normal: Vector2 = [Vector2(0, -1), Vector2(-1, 0), Vector2(0, 1), Vector2(1, 0)][side]
		var tangent := Vector2(absf(normal.y), absf(normal.x))
		var edge := half.y if side % 2 == 0 else half.x
		var length := (half.x if side % 2 == 0 else half.y) + OUTER
		var far := side < 2
		var step := CLIFF_STEP if far else EDGE_STEP
		var count := ceili(length * 2.0 / step)
		for k in count + 1:
			var piece := RandomNumberGenerator.new()
			piece.seed = hash([world_seed, 11, side, k])
			var along := -length + k * step
			var point := tangent * along + normal * (edge + piece.randf_range(0.5, 1.6))
			if not rect.has_point(point) or ForestLayout.river_distance(point) < ForestLayout.RIVER_WIDTH * 0.5 + 1.5:
				continue
			if far and side == 1 and absf(point.y - RegionOne.CAVE_DOOR.z) < 3.0:
				continue
			if far:
				_cliff_rock(ctx, point, piece.randf_range(2.2, 3.4), piece, false)
			else:
				_rock(ctx, point, piece.randf_range(0.75, 1.1), piece)
				var back := point + normal * 1.4 + tangent * step * 0.5
				if rect.has_point(back):
					_bush(ctx, back, piece.randf_range(1.0, 1.4), ASH_LEAF.darkened(0.12), piece)


func _trees(ctx: Dictionary, rng: RandomNumberGenerator) -> void:
	var rect: Rect2 = ctx["rect"]
	var noise: FastNoiseLite = ctx["noise"]
	var half := RegionOne.HALF_EXTENTS
	var style: Array = ForestLayout.style_at(rect.get_center())
	var multiplier: float = TREE_DENSITY.get(style[0], 1.0) if float(style[1]) > 0.3 else 1.0
	var target := roundi(CHUNK * CHUNK * TREES_PER_M2 * density * maxf(multiplier, 0.5))
	var placed: Array = ctx["placed"]
	var grown := 0
	for attempt in target * 3:
		if grown >= target:
			break
		var point := rect.position + Vector2(rng.randf_range(0.4, CHUNK - 0.4), rng.randf_range(0.4, CHUNK - 0.4))
		var outside := maxf(absf(point.x) - half.x, absf(point.y) - half.y)
		if outside > OUTER:
			continue
		var kind: Array = ForestLayout.style_at(point)
		var zone: StringName = kind[0] if float(kind[1]) > 0.35 else &""
		if outside < 0.0 and rng.randf() > float(TREE_DENSITY.get(zone, 1.0)):
			continue
		if noise.get_noise_2d(point.x, point.y) < -0.2:
			continue
		if outside < 0.9 and not _free_for_tree(ctx, point):
			continue
		var crowded := false
		for other: Vector2 in placed:
			if other.distance_squared_to(point) < 2.6:
				crowded = true
				break
		if crowded:
			continue
		placed.append(point)
		grown += 1
		var size := rng.randf_range(0.85, 1.25)
		if outside > 0.0:
			# Fuera del mapa: alto en los lados lejanos (o muy lejos), bajo en los de la cámara.
			var tall := (point.x < half.x and point.y < half.y) or outside > 8.0
			if tall and rng.randf() < 0.72:
				if rng.randf() < 0.55:
					_pine(ctx, point, rng.randf_range(0.9, 1.5), rng, zone, false)
				else:
					_round_tree(ctx, point, rng.randf_range(0.9, 1.35), ASH_LEAF, rng, false)
			elif rng.randf() < 0.85:
				_bush(ctx, point, rng.randf_range(0.8, 1.4), ASH_LEAF.darkened(0.12), rng)
			else:
				_rock(ctx, point, rng.randf_range(0.5, 1.2), rng)
			continue
		var roll := rng.randf()
		match zone:
			&"hollow":
				if roll < 0.5:
					_mushroom(ctx, point, rng.randf_range(0.9, 1.5), rng)
				elif roll < 0.8:
					_round_tree(ctx, point, size, COLD_LEAF, rng)
				else:
					_bush(ctx, point, rng.randf_range(0.9, 1.4), COLD_LEAF.darkened(0.1), rng, true)
			&"ridge":
				if roll < 0.55:
					_pine(ctx, point, size, rng, zone)
				elif roll < 0.85:
					_boulder(ctx, point, rng.randf_range(0.9, 1.6), rng)
				else:
					_dead_tree(ctx, point, size, rng)
			&"marsh":
				if roll < 0.45:
					_dead_tree(ctx, point, size, rng, true)
				elif roll < 0.65:
					_round_tree(ctx, point, size, MARSH_LEAF, rng)
				elif roll < 0.85:
					_puddle(ctx, point, rng.randf_range(0.9, 1.6), rng)
				else:
					_bush(ctx, point, rng.randf_range(0.9, 1.3), MARSH_LEAF.darkened(0.1), rng, true)
			&"fig_glade":
				if roll < 0.6:
					_round_tree(ctx, point, size, ASH_LEAF, rng)
				elif roll < 0.9:
					_pine(ctx, point, size, rng, zone)
				else:
					_bush(ctx, point, rng.randf_range(0.9, 1.4), ASH_LEAF.darkened(0.12), rng, true)
			_:
				if roll < 0.5:
					_pine(ctx, point, size, rng, zone)
				elif roll < 0.62:
					_stump(ctx, point, rng.randf_range(0.8, 1.2), rng)
				else:
					_round_tree(ctx, point, size, ASH_LEAF, rng)


## ¿Cabe un árbol aquí? Lejos de caminos, claros, agua, acantilados, raíces, zarzas, lo
## reservado y los sitios que deben verse (aldea, estanque, puertas…).
func _free_for_tree(ctx: Dictionary, point: Vector2) -> bool:
	var noise: FastNoiseLite = ctx["noise"]
	var wobble := noise.get_noise_2d(point.x * 4.0, point.y * 4.0) * 0.35
	if ForestLayout.path_amount_in(point, ctx["paths"], ctx["glades"], wobble) > 0.05:
		return false
	# Las copas no tapan el camino: más sitio en el lado de la cámara (+X+Z), que es el que
	# queda delante del héroe.
	for segment: Array in ctx["paths"]:
		var closest := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
		var offset := point - closest
		var room := PATH_ROOM_NEAR if offset.x + offset.y > 0.0 else PATH_ROOM_FAR
		if offset.length_squared() < room * room:
			return false
	if _pairs_distance(point, ctx["river"]) < ForestLayout.RIVER_WIDTH * 0.5 + 1.6:
		return false
	if _pairs_distance(point, ctx["cliffs"]) < ForestLayout.CLIFF_THICKNESS * 0.5 + 1.0:
		return false
	if _pairs_distance(point, ctx["roots"]) < 1.8 or _pairs_distance(point, ctx["channel"]) < 1.8:
		return false
	for bramble: Array in ForestLayout.BRAMBLES:
		if point.distance_to(bramble[0]) < float(bramble[1]) + 1.5:
			return false
	for spot: Vector2 in ctx["reserved"]:
		if point.distance_squared_to(spot) < 10.24:
			return false
	for area: Array in _avoid:
		if point.distance_to(area[0]) < float(area[1]):
			return false
	return true


## Hierba, juncos y piedras sueltas.
func _ground_cover(ctx: Dictionary, rng: RandomNumberGenerator) -> void:
	var rect: Rect2 = ctx["rect"]
	var noise: FastNoiseLite = ctx["noise"]
	var half := RegionOne.HALF_EXTENTS
	var style: Array = ForestLayout.style_at(rect.get_center())
	var zone: StringName = style[0] if float(style[1]) > 0.3 else &""
	var tufts := roundi(CHUNK * CHUNK * TUFTS_PER_M2 * density * float(GRASS_DENSITY.get(zone, 1.0)))
	var grass_color := ASH_GRASS
	match zone:
		&"hollow":
			grass_color = COLD_GRASS
		&"ridge":
			grass_color = DRY_GRASS
	for i in tufts:
		var point := rect.position + Vector2(rng.randf(), rng.randf()) * CHUNK
		if maxf(absf(point.x) - half.x, absf(point.y) - half.y) > 1.0:
			continue
		var wobble := noise.get_noise_2d(point.x * 4.0, point.y * 4.0) * 0.35
		if ForestLayout.path_amount_in(point, ctx["paths"], ctx["glades"], wobble) > 0.4:
			continue
		var river := _pairs_distance(point, ctx["river"])
		if river < ForestLayout.RIVER_WIDTH * 0.5 + 0.2 or _pairs_distance(point, ctx["cliffs"]) < 1.3 or _pairs_distance(point, ctx["channel"]) < 0.8:
			continue
		var yaw := rng.randf() * TAU
		if zone == &"marsh" or river < ForestLayout.RIVER_WIDTH * 0.5 + 1.4:
			# Juncos: matas altas y estrechas.
			_add(ctx["batches"], &"grass", &"grass", point, 0.0, Vector3(0.7, 1.9, 0.7) * rng.randf_range(0.8, 1.2), _vary(rng, REED, 0.04), yaw)
		else:
			_add(ctx["batches"], &"grass", &"grass", point, 0.0, Vector3.ONE * rng.randf_range(0.8, 1.4), _vary(rng, grass_color, 0.04), yaw)
	var stones := roundi(CHUNK * CHUNK * STONES_PER_M2 * density * (4.0 if zone == &"ridge" else 1.0))
	for i in stones:
		var point := rect.position + Vector2(rng.randf(), rng.randf()) * CHUNK
		if _pairs_distance(point, ctx["river"]) < ForestLayout.RIVER_WIDTH * 0.5:
			continue
		var reserved := false
		for spot: Vector2 in ctx["reserved"]:
			if point.distance_squared_to(spot) < 2.25:
				reserved = true
		if reserved:
			continue
		_add(ctx["batches"], &"stone", &"flat", point, 0.05, Vector3(0.22, 0.14, 0.2) * rng.randf_range(0.8, 1.6), _vary(rng, STONE, 0.05), rng.randf() * TAU)


## Flores que salen con el color: alrededor de las higueras y en la aldea.
func _flowers(ctx: Dictionary, rng: RandomNumberGenerator) -> void:
	var rect: Rect2 = ctx["rect"]
	var noise: FastNoiseLite = ctx["noise"]
	for entry: Array in _bloom_centers:
		var center: Vector2 = entry[0]
		if not rect.grow(float(entry[2])).has_point(center):
			continue
		for cluster in roundi(10 * density):
			var at := rect.position + Vector2(rng.randf(), rng.randf()) * CHUNK
			var d := at.distance_to(center)
			if d < float(entry[1]) or d > float(entry[2]):
				continue
			var color: Color = FLOWERS[rng.randi() % FLOWERS.size()]
			for k in rng.randi_range(3, 6):
				var point := at + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))
				var wobble := noise.get_noise_2d(point.x * 4.0, point.y * 4.0) * 0.35
				if ForestLayout.path_amount_in(point, ctx["paths"], ctx["glades"], wobble) > 0.3:
					continue
				_add(ctx["blooms"], &"flower", &"grass", point, 0.0, Vector3.ONE * rng.randf_range(0.8, 1.25), color, rng.randf() * TAU)


# --- Piezas ------------------------------------------------------------------------------

func _pine(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator, zone: StringName, solid: bool = true) -> void:
	var dry := zone == &"ridge"
	# Casi la mitad del bosque está seco (en la Cresta, todo).
	if not dry and rng.randf() < 0.45:
		_dead_tree(ctx, at, size, rng, solid)
		return
	var batches: Dictionary = ctx["batches"]
	_contact(ctx, at, 1.1 * size)
	_add(batches, &"trunk", &"solid", at, 0.45 * size, Vector3(0.22, 0.9, 0.22) * size, _vary(rng, DEAD_WOOD_DARK if dry else DEAD_WOOD))
	var color := _vary(rng, DRY_PINE if dry else ASH_PINE, 0.04)
	for tier: Array in [[1.25, 1.3, 1.25], [0.98, 1.1, 2.0], [0.68, 0.95, 2.7]]:
		_add(batches, &"cone", &"foliage", at, float(tier[2]) * size, Vector3(tier[0], tier[1], tier[0]) * size, color, rng.randf() * TAU)
		color = color.lightened(0.05)
	if solid:
		_obstacle(ctx, at, 0.45 * size)


func _dead_tree(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator, solid: bool = true) -> void:
	var batches: Dictionary = ctx["batches"]
	_contact(ctx, at, 0.8 * size)
	var height := 2.6 * size
	_add(batches, &"trunk", &"solid", at, height * 0.5, Vector3(0.24 * size, height, 0.24 * size), _vary(rng, DEAD_WOOD))
	for i in 4:
		var angle := TAU * i / 4.0 + rng.randf_range(-0.4, 0.4)
		var up := height * rng.randf_range(0.55, 0.9)
		var length := rng.randf_range(0.8, 1.3) * size
		var direction := Vector2(cos(angle), sin(angle))
		var tilt := Vector3(sin(angle), 0, -cos(angle)) * -0.9
		_add(batches, &"trunk", &"solid", at + direction * length * 0.4, up + length * 0.3, Vector3(0.07 * size, length, 0.07 * size), _vary(rng, DEAD_WOOD_DARK), 0.0, tilt)
	if solid:
		_obstacle(ctx, at, 0.4 * size)


func _round_tree(ctx: Dictionary, at: Vector2, size: float, leaf: Color, rng: RandomNumberGenerator, solid: bool = true) -> void:
	var batches: Dictionary = ctx["batches"]
	_contact(ctx, at, 0.95 * size)
	_add(batches, &"trunk", &"solid", at, 0.6 * size, Vector3(0.2, 1.2, 0.2) * size, _vary(rng, DEAD_WOOD))
	_add(batches, StringName("blob%d" % (rng.randi() % BLOB_VARIANTS)), &"foliage", at, 1.75 * size, Vector3(1.0, 0.82, 1.0) * size, _vary(rng, leaf, 0.04), rng.randf() * TAU)
	if solid:
		_obstacle(ctx, at, 0.4 * size)


func _bush(ctx: Dictionary, at: Vector2, size: float, leaf: Color, rng: RandomNumberGenerator, solid: bool = false) -> void:
	_contact(ctx, at, 0.85 * size)
	_add(ctx["batches"], StringName("blob%d" % (rng.randi() % BLOB_VARIANTS)), &"foliage", at, 0.3 * size, Vector3(0.7, 0.45, 0.65) * size, _vary(rng, leaf, 0.04), rng.randf() * TAU)
	if solid:
		_obstacle(ctx, at, 0.45 * size)


func _stump(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	_contact(ctx, at, 0.9 * size)
	_add(ctx["batches"], &"trunk", &"solid", at, 0.3 * size, Vector3(0.55, 0.6, 0.55) * size, _vary(rng, DEAD_WOOD))
	_add(ctx["batches"], &"flagstone", &"flat", at, 0.61 * size, Vector3(0.48, 0.05, 0.48) * size, Color(0.66, 0.6, 0.52))
	_obstacle(ctx, at, 0.6 * size)


## Seta grande de la Hondonada: pie claro y sombrero frío; a veces con dos pequeñas al lado.
func _mushroom(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	var batches: Dictionary = ctx["batches"]
	var cap: Color = CAPS[rng.randi() % CAPS.size()]
	_contact(ctx, at, 0.9 * size)
	_add(batches, &"trunk", &"solid", at, 0.55 * size, Vector3(0.2, 1.1, 0.2) * size, _vary(rng, STALK, 0.03))
	_add(batches, StringName("blob%d" % (rng.randi() % BLOB_VARIANTS)), &"solid", at, 1.2 * size, Vector3(1.1, 0.42, 1.1) * size, _vary(rng, cap, 0.04), rng.randf() * TAU)
	_obstacle(ctx, at, 0.35 * size)
	if rng.randf() < 0.5:
		for k in 2:
			var angle := rng.randf() * TAU
			var small := size * rng.randf_range(0.3, 0.45)
			var spot := at + Vector2(cos(angle), sin(angle)) * size * 0.9
			_add(batches, &"trunk", &"flat", spot, 0.5 * small, Vector3(0.22, 1.0, 0.22) * small, _vary(rng, STALK, 0.03))
			_add(batches, StringName("blob%d" % (rng.randi() % BLOB_VARIANTS)), &"flat", spot, 1.05 * small, Vector3(1.0, 0.45, 1.0) * small, _vary(rng, cap, 0.05), rng.randf() * TAU)


## Roca grande de la Cresta (con colisión).
func _boulder(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	_contact(ctx, at, 1.4 * size)
	_add(ctx["batches"], StringName("rock%d" % (rng.randi() % ROCK_VARIANTS)), &"solid", at, size * 0.4, Vector3(size, size * 0.9, size * 0.85), _vary(rng, RIDGE_ROCK, 0.05), rng.randf() * TAU)
	_obstacle(ctx, at, 0.85 * size)


func _rock(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	_contact(ctx, at, 1.6 * size)
	_add(ctx["batches"], &"stone", &"solid", at, size * 0.25, Vector3(size, size * 0.7, size * 0.85), _vary(rng, STONE_DARK, 0.06), rng.randf() * TAU)


func _cliff_rock(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator, shadow_disc: bool = true) -> void:
	if shadow_disc:
		_contact(ctx, at, 1.2 * size)
	_add(ctx["batches"], StringName("rock%d" % (rng.randi() % ROCK_VARIANTS)), &"solid", at, size * 0.9, Vector3(size, size * 2.0, size * 0.9), _vary(rng, CLIFF, 0.05), rng.randf() * TAU)


## Charco de la Ciénaga (sin colisión: se pisa).
func _puddle(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	_add(ctx["batches"], &"flagstone", &"flat", at, 0.03, Vector3(1.4, 0.02, 1.1) * size, _vary(rng, PUDDLE, 0.03), rng.randf() * TAU)
	for k in 3:
		var angle := rng.randf() * TAU
		var spot := at + Vector2(cos(angle), sin(angle)) * size * rng.randf_range(1.0, 1.4)
		_add(ctx["batches"], &"grass", &"grass", spot, 0.0, Vector3(0.7, 1.9, 0.7) * rng.randf_range(0.8, 1.1), _vary(rng, REED, 0.04), rng.randf() * TAU)


# --- Suelo y lotes -----------------------------------------------------------------------

func _ground(origin: Vector2, ctx: Dictionary) -> MeshInstance3D:
	var noise: FastNoiseLite = ctx["noise"]
	var river: Array = ctx["river"]
	var half := RegionOne.HALF_EXTENTS
	var cells := int(CHUNK / GROUND_STEP)
	var row := cells + 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in row:
		for ix in row:
			var x := origin.x + ix * GROUND_STEP
			var z := origin.y + iz * GROUND_STEP
			var point := Vector2(x, z)
			var wobble := noise.get_noise_2d(x * 4.0, z * 4.0) * 0.35
			var path := ForestLayout.path_amount_in(point, ctx["paths"], ctx["glades"], wobble)
			if not river.is_empty():
				# Orillas y lecho de arena.
				var d := _pairs_distance(point, river)
				path = maxf(path, (1.0 - smoothstep(ForestLayout.RIVER_WIDTH * 0.5 - 0.2, ForestLayout.RIVER_WIDTH * 0.5 + 1.0, d + wobble)) * 0.72)
			var variation := noise.get_noise_2d(x, z) * 0.5 + 0.5
			var patches := noise.get_noise_2d(x * 2.2 + 100.0, z * 2.2) * 0.5 + 0.5
			var outside := clampf(maxf(absf(x) - half.x, absf(z) - half.y) / 3.5, 0.0, 0.85)
			tool.set_color(Color(path, variation, patches, outside))
			tool.add_vertex(Vector3(x, ground_height(x, z, noise), z))
	for iz in cells:
		for ix in cells:
			var i := iz * row + ix
			tool.add_index(i)
			tool.add_index(i + 1)
			tool.add_index(i + row)
			tool.add_index(i + 1)
			tool.add_index(i + row + 1)
			tool.add_index(i + row)
	tool.generate_normals()
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = tool.commit()
	ground.material_override = materials[&"ground"]
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ground


## Altura del suelo: llano dentro del mapa; fuera, un talud y lomas (como ArenaBuilder).
static func ground_height(x: float, z: float, noise: FastNoiseLite) -> float:
	var half := RegionOne.HALF_EXTENTS
	var outside := maxf(absf(x) - half.x, absf(z) - half.y) - ArenaBuilder.EDGE_RISE_START
	if outside <= 0.0:
		return 0.0
	var bank := smoothstep(0.0, ArenaBuilder.EDGE_RISE_WIDTH, outside) * ArenaBuilder.EDGE_RISE
	return bank + clampf((outside - ArenaBuilder.EDGE_RISE_WIDTH) / 10.0, 0.0, 1.0) * (0.6 + noise.get_noise_2d(x * 1.5, z * 1.5) * 0.8)


func _new_noise() -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = world_seed
	noise.frequency = 0.05
	return noise


func _contact(ctx: Dictionary, at: Vector2, radius: float) -> void:
	_add(ctx["batches"], &"contact", &"contact", at, 0.035, Vector3(radius, 1.0, radius), Color.WHITE, fposmod(at.x * 12.9898 + at.y * 78.233, TAU))


func _obstacle(ctx: Dictionary, at: Vector2, radius: float) -> void:
	(ctx["obstacles"] as Array).append([Vector3(at.x, 0.0, at.y), radius])


## Una instancia en su lote (malla + material). Todo va en coordenadas del mundo (el nodo del
## trozo está en el origen): cada MultiMesh tiene la caja de su trozo y se recorta igual.
func _add(batches: Dictionary, mesh_key: StringName, material_key: StringName, at: Vector2, height: float, scale_: Vector3, color: Color, yaw: float = 0.0, tilt: Vector3 = Vector3.ZERO) -> void:
	var key := "%s|%s" % [mesh_key, material_key]
	if not batches.has(key):
		batches[key] = {"mesh": _meshes[mesh_key], "material": materials[material_key], "key": material_key, "buffer": PackedFloat32Array(), "count": 0}
	var batch: Dictionary = batches[key]
	var basis := Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)) * Basis.from_scale(scale_)
	var local := Vector3(at.x, height, at.y)
	var buffer: PackedFloat32Array = batch["buffer"]
	buffer.append_array([basis.x.x, basis.y.x, basis.z.x, local.x, basis.x.y, basis.y.y, basis.z.y, local.y,
		basis.x.z, basis.y.z, basis.z.z, local.z, color.r, color.g, color.b, color.a])
	batch["buffer"] = buffer
	batch["count"] = int(batch["count"]) + 1


func _pack(batches: Dictionary, parent: Node3D) -> void:
	for key: String in batches:
		var batch: Dictionary = batches[key]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = batch["mesh"]
		multimesh.instance_count = int(batch["count"])
		multimesh.buffer = batch["buffer"]
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = batch["material"]
		var shadow: bool = batch["key"] == &"solid" or batch["key"] == &"foliage"
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)


static func _vary(rng: RandomNumberGenerator, color: Color, amount: float = 0.06) -> Color:
	var shift := rng.randf_range(-amount, amount)
	return Color(color.r + shift, color.g + shift * 0.8, color.b + shift * 0.6)


static func _pairs_distance(point: Vector2, pairs: Array) -> float:
	var best := INF
	for pair: Array in pairs:
		var closest := Geometry2D.get_closest_point_to_segment(point, pair[0], pair[1])
		best = minf(best, point.distance_to(closest))
	return best


static func _near_pairs(rect: Rect2, pairs: Array, margin: float) -> Array:
	var grown := rect.grow(margin)
	var list: Array = []
	for pair: Array in pairs:
		if Rect2(pair[0], Vector2.ZERO).expand(pair[1]).intersects(grown, true):
			list.append(pair)
	return list


static func _near_points(rect: Rect2, points: Array, margin: float) -> Array:
	var grown := rect.grow(margin)
	var list: Array = []
	for point: Vector2 in points:
		if grown.has_point(point):
			list.append(point)
	return list


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


# --- Hilo principal ------------------------------------------------------------------------

## Antes de engancharlo: colisiones de los troncos y flores según el estado del color.
func finish(chunk: Dictionary) -> void:
	var root := chunk["node"] as Node3D
	var coord: Vector2i = chunk["coord"]
	var list: Array = chunk["obstacles"]
	obstacles[coord] = list
	var blooms := root.get_node_or_null(^"Blooms") as Node3D
	if blooms:
		blooms.visible = blooms_visible
	if list.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	for entry: Array in list:
		var shape := CollisionShape3D.new()
		var radius := snappedf(entry[1], 0.05)
		if not _shapes.has(radius):
			var cylinder := CylinderShape3D.new()
			cylinder.radius = radius
			cylinder.height = 3.0
			_shapes[radius] = cylinder
		shape.shape = _shapes[radius]
		shape.position = (entry[0] as Vector3) + Vector3(0, 1.5, 0)
		body.add_child(shape)
	root.add_child(body)


## Una pieza de cada malla con cada material (para precalentar sombreadores al entrar).
func warm_up_node() -> Node3D:
	var root := Node3D.new()
	root.name = "WarmUp"
	for mesh_key: StringName in _meshes:
		for material_key: StringName in materials:
			if material_key == &"ground":
				continue
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.use_colors = true
			multimesh.mesh = _meshes[mesh_key]
			multimesh.instance_count = 1
			var instance := MultiMeshInstance3D.new()
			instance.multimesh = multimesh
			instance.material_override = materials[material_key]
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if material_key == &"solid" or material_key == &"foliage" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.extra_cull_margin = 16384.0
			root.add_child(instance)
	return root


func forget(coord: Vector2i) -> void:
	obstacles.erase(coord)


## ¿Choca un círculo con algún tronco de los trozos enganchados?
func hits_obstacle(point: Vector3, clearance: float) -> bool:
	var coord := Vector2i(floori(point.x / CHUNK), floori(point.z / CHUNK))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for entry: Array in obstacles.get(coord + Vector2i(dx, dz), []):
				var center: Vector3 = entry[0]
				if Vector2(point.x - center.x, point.z - center.z).length() < float(entry[1]) + clearance:
					return true
	return false
