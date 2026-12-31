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
## Estilo de cada subzona (piezas pintadas de PropFactory desde la v0.53.0):
##   bosque y Bosque marchito: pinos (casi la mitad, árboles muertos), árboles redondos y
##   tocones con raíces. Hondonada húmeda: setas gigantes con lunares (sombrero azul,
##   violeta o celeste) y matas frías. Cresta de ceniza: pinos de ceniza (ralos y pajizos),
##   rocas grandes y poca hierba. Ciénaga de raíces: árboles muertos retorcidos, charcos con
##   reflejo y espadañas. Claro de la higuera: más árboles redondos. Aldea: sin árboles.
##   Acantilados y bordes lejanos: peñas de bloques de seis caras.

## Trozos de 16 m con radio 2 (5 × 5 cargados). Con 32 m y radio 1 se dibujaba el doble
## de triángulos y casi las mismas llamadas (medido en la v0.52.0, docs/STREAMING.md).
const CHUNK := 16.0
## Variantes de cada forma (menos variantes, menos lotes por trozo).
const BLOB_VARIANTS := 2
const ROCK_VARIANTS := 2
const DEAD_VARIANTS := 2
const CRAG_VARIANTS := 2
const GROUND_STEP := 0.5
## v1.0: el suelo va por bloques de 4 × 4 celdas (2 m); los que no cambian de verdad dentro
## se dibujan con dos triángulos (`_block_is_smooth`). Tolerancias de cada canal.
const GROUND_BLOCK := 4
const GROUND_PATH_TOLERANCE := 0.02
const GROUND_TINT_TOLERANCE := 0.05
const GROUND_PATCH_TOLERANCE := 0.12
## Hierba clara: grass_base y grass_light sólo se separan ~0,1; 0,2 de esa mezcla son ~5/255.
const GROUND_LIGHT_TOLERANCE := 0.2
const GROUND_HEIGHT_TOLERANCE := 0.01
const TREES_PER_M2 := 0.05
## Cuánto despeja de árboles la pradera (0 = repartidos por igual, 1 = ninguno en lo más verde).
const GROVE_CLEARING := 0.92
## Intentos por m² (v0.68.0): sólo cuajan en proporción a PropFactory.meadow.
const TUFTS_PER_M2 := 0.55
const STONES_PER_M2 := 0.0125
## Metros de bosque que se dibujan más allá del borde jugable.
const OUTER := 16.0
## Distancia mínima de un árbol al centro de un camino (lado de la cámara / lado lejano).
const PATH_ROOM_NEAR := 3.6
const PATH_ROOM_FAR := 2.5
## Lo mismo por delante (hacia la cámara) del centro de un campamento.
const CAMP_ROOM_NEAR := 5.5
## Paso de las rocas de los acantilados y de la hilera del borde.
const CLIFF_STEP := 1.8
const EDGE_STEP := 1.3

const DEAD_WOOD := Color(0.6, 0.45, 0.33)
const DEAD_WOOD_DARK := Color(0.44, 0.33, 0.26)
const ASH_PINE := Color(0.24, 0.56, 0.36)
const ASH_LEAF := Color(0.44, 0.72, 0.32)
## Hojas y pinos dentro de lo quemado de la Cresta (v1.0.1): pajizos. Antes, el borde del
## paraje dejaba árboles verdes y frondosos de pie sobre la ceniza.
const BURNT_LEAF := Color(0.6, 0.54, 0.32)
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
## id de malla → sus triángulos sin índices (MeshBatcher.triangle_soup), para las sombras.
var _soups: Dictionary = {}
var _shapes: Dictionary = {}
var _reserved: Array[Vector2] = []
var _camps: Array = []  # centros de los campamentos (Vector2)
## Escalinatas de las mesetas (Rect2): ni hierba ni piedras encima.
var _stairs: Array[Rect2] = []
var _avoid: Array = []  # [centro Vector2, radio]: nada de árboles (aldea, estanque, puertas…)
var _channel: Array = []  # tramos [a, b] del canal de la cascada
var _bloom_centers: Array = []  # [centro Vector2, radio menor, radio mayor]


## En el hilo principal, una vez (ChunkStreamer la llama antes del primer trozo).
func prepare() -> void:
	MeshBatcher.shadow_material()
	for i in BLOB_VARIANTS:
		_meshes[StringName("blob%d" % i)] = PropFactory.crown(i)
	for i in ROCK_VARIANTS:
		_meshes[StringName("rock%d" % i)] = PropFactory.boulder(i)
	_meshes[&"stone"] = PropFactory.pebble(1)
	_meshes[&"root"] = PropFactory.root_arc()
	_meshes[&"trunk"] = PropFactory.trunk()
	_meshes[&"cone"] = PropFactory.cone()
	_meshes[&"grass"] = PropFactory.grass_tuft()
	_meshes[&"flower"] = PropFactory.flower()
	_meshes[&"flagstone"] = PropFactory.flagstone()
	# Piezas pintadas (v0.53.0): una instancia por pieza, varios colores en los vértices.
	for i in CAPS.size():
		_meshes[StringName("mushroom%d" % i)] = PropFactory.giant_mushroom(CAPS[i])
	_meshes[&"pine"] = PropFactory.pine(false)
	_meshes[&"dry_pine"] = PropFactory.pine(true)
	for i in DEAD_VARIANTS:
		_meshes[StringName("dead%d" % i)] = PropFactory.dead_tree(i)
	for i in CRAG_VARIANTS:
		_meshes[StringName("crag%d" % i)] = PropFactory.crag(i)
	_meshes[&"reeds"] = PropFactory.reeds()
	_meshes[&"puddle"] = PropFactory.ground_patch()
	_meshes[&"stump"] = PropFactory.stump()
	var contact := PlaneMesh.new()
	contact.size = Vector2.ONE * 2.0
	_meshes[&"contact"] = contact
	# v1.0: con niveles de detalle (MeshLod), aquí en el hilo principal: los trozos se
	# generan en hilos y la caché de MeshLod no se debe tocar desde ellos.
	for key: StringName in _meshes:
		_meshes[key] = MeshLod.of(_meshes[key])
	# Triángulos de cada malla para las sombras de los trozos (_shadow_proxy). Aquí, en el
	# hilo principal; los hilos sólo los leen.
	_soups.clear()
	for key: StringName in _meshes:
		_soups[(_meshes[key] as Mesh).get_instance_id()] = MeshBatcher.triangle_soup(_meshes[key])
	ForestLayout.glades()
	crags(world_seed)
	_reserved.clear()
	for point in ForestLayout.reserved_points():
		_reserved.append(Vector2(point.x, point.z))
	var village: Array = RegionOne.ZONES[&"village"]
	_camps = []
	for camp: Dictionary in RegionOne.camps_for(RegionOne.FOREST, 0):
		_camps.append(_flat(camp["at"]))
	_stairs.clear()
	_avoid = [
		[_flat(village[1]), float(village[2]) + 1.0],
		[_flat(RegionOne.POOL), 7.0],
		[_flat(RegionOne.WATERFALL), 6.0],
		[_flat(RegionOne.TEMPLE_DOOR), 9.0],
		[_flat(RegionOne.CAVE_DOOR), 5.0],
		[_flat(RegionOne.THORN_POCKET), 5.0],
		[_flat(RegionOne.PLAZA_PORTAL), 5.0],
	]
	_avoid.append([_flat(RegionOne.BARROW_DOOR), 4.5])
	# v1.2 · Santuarios de reto: el círculo de los de combate y cada luz de la senda, sin árboles.
	for id: StringName in Shrines.SHRINES:
		var shrine: Dictionary = Shrines.SHRINES[id]
		_avoid.append([_flat(shrine["at"]), Shrines.ARENA_RADIUS + 1.5 if shrine.has("waves") else 4.5])
	for mark: Vector3 in Shrines.SHRINES[&"path"]["marks"]:
		_avoid.append([_flat(mark), 3.0])
	for fig in RegionOne.FIGS:
		_avoid.append([_flat(fig), 4.5])
	for hill in ForestLayout.hills():
		if ForestLayout.is_plateau(hill.rect):
			# v1.0.2: la meseta lleva su bosque arriba; sólo se despejan sus escalinatas.
			for ramp in hill.ramps:
				_avoid.append([hill.ramp_rect(ramp).get_center(), 4.6])
				_stairs.append(hill.ramp_rect(ramp).grow(0.9))
			continue
		_avoid.append([hill.rect.get_center(), hill.rect.size.length() * 0.5 + 3.6])
	var order: Array[Vector3] = [RegionOne.SLUICE_SOURCE]
	order.append_array(RegionOne.SLUICE_GATES)
	order.append(RegionOne.SLUICE_WHEEL)
	_channel.clear()
	for i in order.size() - 1:
		_channel.append([_flat(order[i]), _flat(order[i + 1])])
	# v1.0: el arroyo de la poza al río y la casa del molino, sin árboles encima.
	for i in RegionOne.FALL_STREAM.size() - 1:
		_channel.append([RegionOne.FALL_STREAM[i], RegionOne.FALL_STREAM[i + 1]])
	_avoid.append([_flat(RegionOne.MILL_HOUSE), 4.2])
	_avoid.append_array(ForestDressing.avoid())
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
		"paths": ForestLayout.path_segments_near(rect, 3.0),
		# La curva dibujada del cauce (v0.63.1), no la polilínea: así la arena llega al agua.
		"river": ForestLayout.segments_near(rect, [ForestLayout.river_curve()], ForestLayout.RIVER_WIDTH + 3.0),
		"stream": ForestLayout.segments_near(rect, [RegionOne.FALL_STREAM], 3.0),
		"cliffs": ForestLayout.segments_near(rect, ForestLayout.CLIFFS, 4.0),
		"roots": _near_pairs(rect, ForestLayout.ROOTS + ForestLayout.gate_pairs(), 3.0),
		"channel": _near_pairs(rect, _channel, 3.0),
		"glades": _near_points(rect, ForestLayout.glades(), ForestLayout.GLADE_RADIUS + 2.0),
		"camps": _near_points(rect, _camps, CAMP_ROOM_NEAR),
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


## Acantilados del interior y bordes lejanos: las peñas que caen en el trozo (con su
## colisión, v0.61.0). Cada peña sale de su sitio en el tramo o en el borde, no del trozo:
## los trozos vecinos no las repiten ni las cambian.
func _cliff_rocks(ctx: Dictionary) -> void:
	var rect: Rect2 = ctx["rect"]
	for crag: Dictionary in crags(world_seed):
		if rect.has_point(crag["at"]):
			_cliff_rock(ctx, crag)


## Todas las peñas del exterior, una vez por semilla: [{at, size, tall, variant, color,
## yaw, shadow}]. Las usan los trozos y el test del trazado (que no tapen los pasos).
static var _crags: Dictionary = {}


static func crags(seed_: int) -> Array:
	if _crags.has(seed_):
		return _crags[seed_]
	var list: Array = []
	for line_index in ForestLayout.CLIFFS.size():
		var line: Array = ForestLayout.CLIFFS[line_index]
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var count := maxi(1, ceili(a.distance_to(b) / CLIFF_STEP))
			var side := (b - a).normalized().orthogonal()
			for k in count + 1:
				var rock := RandomNumberGenerator.new()
				rock.seed = hash([seed_, 7, line_index, i, k])
				var point := a.lerp(b, float(k) / count) + side * rock.randf_range(-0.6, 0.6)
				list.append(_crag(point, rock.randf_range(2.0, 3.0), rock, true))
	# Bordes lejanos (norte y oeste): acantilado fuera del borde jugable.
	var half := RegionOne.HALF_EXTENTS
	for side in 2:
		var normal: Vector2 = [Vector2(0, -1), Vector2(-1, 0)][side]
		var tangent := Vector2(absf(normal.y), absf(normal.x))
		var edge := half.y if side == 0 else half.x
		var length := (half.x if side == 0 else half.y) + OUTER
		var count := ceili(length * 2.0 / CLIFF_STEP)
		for k in count + 1:
			var piece := RandomNumberGenerator.new()
			piece.seed = hash([seed_, 11, side, k])
			var along := -length + k * CLIFF_STEP
			var point := tangent * along + normal * (edge + piece.randf_range(0.5, 1.6))
			point = _round_corner(point, along, (half.x if side == 0 else half.y))
			if point == Vector2.INF:
				continue
			if ForestLayout.river_distance(point) < ForestLayout.RIVER_WIDTH * 0.5 + 1.5:
				continue
			if side == 1 and absf(point.y - RegionOne.CAVE_DOOR.z) < 3.0:
				continue
			list.append(_crag(point, piece.randf_range(2.2, 3.4), piece, false))
	_crags[seed_] = list
	return list


## Una pieza de una hilera del borde (recta) en la esquina redondeada: se lleva al arco
## (por su ángulo); la que queda más allá del lado se descarta (Vector2.INF).
static func _round_corner(point: Vector2, along: float, side_half: float) -> Vector2:
	if absf(along) > side_half:
		return Vector2.INF
	var center := ForestLayout.corner_center(point)
	if center == Vector2.INF:
		return point
	var offset := ForestLayout.edge_distance(point)
	return center + (point - center).normalized() * (ForestLayout.CORNER_RADIUS + maxf(offset, 0.5))


static func _crag(at: Vector2, size: float, rng: RandomNumberGenerator, shadow_disc: bool) -> Dictionary:
	# El mismo orden de tiradas que antes de la v0.61.0: las peñas no cambian de forma.
	var tall := rng.randf_range(1.0, 1.3)
	var variant := rng.randi() % CRAG_VARIANTS
	var color := _shade(rng)
	var yaw := rng.randf() * TAU
	# v1.0.1: junto a la cornisa de la Cresta, más bajas: son su pretil y dejan ver el río.
	if ForestLayout.CREST_BALCONY.grow(3.0).has_point(at):
		tall *= 0.62
	# Junto a un paso del cántaro en un acantilado (derrumbe), la peña se encoge para no
	# tapar el hueco (su pie llega a unas 1,15 veces su tamaño).
	for id: StringName in SapSpots.here(RegionOne.FOREST, 0):
		var gate: Vector3 = SapSpots.SPOTS[id]["gate"]
		var room := at.distance_to(Vector2(gate.x, gate.z)) - SapSpots.OUTDOOR_GAP * 0.5 - 0.3
		size = minf(size, maxf(0.6, room / 1.15))
	return {"at": at, "size": size, "tall": tall, "variant": variant, "color": color, "yaw": yaw, "shadow": shadow_disc}


## Pie de una peña (los tres bloques de PropFactory.crag): [[centro Vector2, radio]…]. Un
## poco más estrecho que lo que se ve: el héroe se para justo en la piedra, no dentro.
static func crag_footprint(crag: Dictionary) -> Array:
	var size: float = crag["size"]
	var at: Vector2 = crag["at"]
	var result: Array = []
	for block: Array in [[Vector3(0, 0, 0), 0.62], [Vector3(0.62, 0, 0.18), 0.5], [Vector3(-0.36, 0, 0.5), 0.38]]:
		var offset := (block[0] as Vector3).rotated(Vector3.UP, crag["yaw"]) * size
		result.append([at + Vector2(offset.x, offset.z), float(block[1]) * size * 0.9])
	return result


## Bordes del mapa: al sur y al este (lados de la cámara) una hilera baja de rocas y matas
## (las peñas de los lados lejanos las pone `_cliff_rocks`). Fuera, bosque: alto sólo en
## los lados lejanos, para no tapar al héroe.
func _border(ctx: Dictionary) -> void:
	var rect: Rect2 = ctx["rect"]
	var half := RegionOne.HALF_EXTENTS
	var inner := Rect2(-half, half * 2.0)
	if inner.grow(-3.0).encloses(rect):
		return
	for side in [2, 3]:
		var normal: Vector2 = [Vector2(0, -1), Vector2(-1, 0), Vector2(0, 1), Vector2(1, 0)][side]
		var tangent := Vector2(absf(normal.y), absf(normal.x))
		var edge := half.y if side % 2 == 0 else half.x
		var length := (half.x if side % 2 == 0 else half.y) + OUTER
		var count := ceili(length * 2.0 / EDGE_STEP)
		for k in count + 1:
			var piece := RandomNumberGenerator.new()
			piece.seed = hash([world_seed, 11, side, k])
			var along := -length + k * EDGE_STEP
			var point := tangent * along + normal * (edge + piece.randf_range(0.5, 1.6))
			point = _round_corner(point, along, (half.x if side % 2 == 0 else half.y))
			if point == Vector2.INF:
				continue
			if not rect.has_point(point) or ForestLayout.river_distance(point) < ForestLayout.RIVER_WIDTH * 0.5 + 1.5:
				continue
			_rock(ctx, point, piece.randf_range(0.75, 1.1), piece)
			var back := point + normal * 1.4 + tangent * EDGE_STEP * 0.5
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
	for attempt in target * 4:
		if grown >= target:
			break
		var point := rect.position + Vector2(rng.randf_range(0.4, CHUNK - 0.4), rng.randf_range(0.4, CHUNK - 0.4))
		var outside := ForestLayout.edge_distance(point)
		if outside > OUTER:
			continue
		var kind: Array = ForestLayout.style_at(point)
		var zone: StringName = kind[0] if float(kind[1]) > 0.35 else &""
		if outside < 0.0 and rng.randf() > float(TREE_DENSITY.get(zone, 1.0)):
			continue
		if noise.get_noise_2d(point.x, point.y) < -0.2:
			continue
		# v1.0.1: arboledas y praderas. Los árboles se juntan donde la hierba clarea y dejan
		# libre la pradera; el tope por trozo es el mismo, así que no hay más que antes.
		if outside < 0.0 and rng.randf() < PropFactory.meadow(point.x, point.y) * GROVE_CLEARING:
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
	# v1.0.1: tampoco delante de un campamento: la copa taparía al enemigo y su aviso.
	for camp: Vector2 in ctx["camps"]:
		var ahead := point - camp
		if ahead.x + ahead.y > 0.0 and ahead.length_squared() < CAMP_ROOM_NEAR * CAMP_ROOM_NEAR:
			return false
	for area: Array in _avoid:
		if point.distance_to(area[0]) < float(area[1]):
			return false
	# v1.0.2: ni en el talud de una meseta ni asomado a su borde.
	if ForestLayout.plateau_edge_distance(point) < 2.2:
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
		if ForestLayout.edge_distance(point) > 1.0:
			continue
		if rng.randf() > PropFactory.meadow(point.x, point.y):
			continue
		if not _grass_room(ctx, point):
			continue
		var wobble := noise.get_noise_2d(point.x * 4.0, point.y * 4.0) * 0.35
		if ForestLayout.path_amount_in(point, ctx["paths"], ctx["glades"], wobble) > 0.4:
			continue
		var river := _pairs_distance(point, ctx["river"])
		if river < ForestLayout.RIVER_WIDTH * 0.5 + 0.2 or _pairs_distance(point, ctx["cliffs"]) < 1.3 or _pairs_distance(point, ctx["channel"]) < 0.8:
			continue
		var yaw := rng.randf() * TAU
		if zone == &"marsh" or river < ForestLayout.RIVER_WIDTH * 0.5 + 1.4:
			# Juncos (uno de cada tres; los demás, hierba).
			if rng.randf() < 0.33:
				_add(ctx["batches"], &"reeds", &"grass", point, 0.0, Vector3.ONE * rng.randf_range(0.85, 1.2), _shade(rng), yaw)
			else:
				_add(ctx["batches"], &"grass", &"grass", point, 0.0, Vector3.ONE * rng.randf_range(0.8, 1.3), _vary(rng, REED, 0.04), yaw)
		else:
			_add(ctx["batches"], &"grass", &"grass", point, 0.0, Vector3.ONE * rng.randf_range(0.8, 1.4), _vary(rng, grass_color, 0.04), yaw)
	# Borde de los caminos (v0.68.0): orla de hierba y piedrecitas donde el camino acaba.
	for i in roundi(CHUNK * CHUNK * 0.35 * density):
		var point := rect.position + Vector2(rng.randf(), rng.randf()) * CHUNK
		if maxf(absf(point.x) - half.x, absf(point.y) - half.y) > 1.0 or not _grass_room(ctx, point):
			continue
		var wobble := noise.get_noise_2d(point.x * 4.0, point.y * 4.0) * 0.35
		var amount := ForestLayout.path_amount_in(point, ctx["paths"], ctx["glades"], wobble)
		if amount < 0.3 or amount > 0.44:
			continue
		if _pairs_distance(point, ctx["river"]) < ForestLayout.RIVER_WIDTH * 0.5 + 0.4:
			continue
		var roll := rng.randf()
		if roll < 0.55:
			_add(ctx["batches"], &"grass", &"grass", point, 0.0, Vector3.ONE * rng.randf_range(0.7, 1.1), _vary(rng, grass_color, 0.04), rng.randf() * TAU)
		elif roll < 0.8:
			_add(ctx["batches"], &"stone", &"flat", point, 0.03, Vector3(0.13, 0.08, 0.12) * rng.randf_range(0.7, 1.4), _vary(rng, STONE, 0.06), rng.randf() * TAU)
		else:
			# Raíces que asoman (v0.70.0).
			_add(ctx["batches"], &"root", &"flat", point, 0.0, Vector3.ONE * rng.randf_range(1.0, 1.6), _vary(rng, DEAD_WOOD_DARK, 0.05), rng.randf() * TAU)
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


## La hierba no atraviesa el arco del portal, las puertas ni los sitios reservados
## (piedras de misión, cofres…): con más matas (v0.68.0) se notaba.
func _grass_room(ctx: Dictionary, point: Vector2) -> bool:
	if _in_fall_water(ctx, point):
		return false
	# v1.0.2: el talud de una meseta y sus escalinatas, limpios.
	if ForestLayout.plateau_edge_distance(point) < (0.5 if ForestLayout.plateau_at(point) > 0.0 else 1.5):
		return false
	for stair in _stairs:
		if stair.has_point(point):
			return false
	for door: Vector3 in [RegionOne.PLAZA_PORTAL, RegionOne.CAVE_DOOR, RegionOne.TEMPLE_DOOR]:
		if point.distance_squared_to(Vector2(door.x, door.z)) < 9.0:
			return false
	for spot: Vector2 in ctx["reserved"]:
		if point.distance_squared_to(spot) < 1.44:
			return false
	return true


## Flores que salen con el color: alrededor de las higueras y en la aldea.
func _flowers(ctx: Dictionary, rng: RandomNumberGenerator) -> void:
	var rect: Rect2 = ctx["rect"]
	var noise: FastNoiseLite = ctx["noise"]
	for entry: Array in _bloom_centers:
		var center: Vector2 = entry[0]
		if not rect.grow(float(entry[2])).has_point(center):
			continue
		# Manchas de flores (v0.70.0): menos y más llenas, con un color principal y otro
		# salpicado, más apretadas en el centro.
		for cluster in roundi(7 * density):
			var at := rect.position + Vector2(rng.randf(), rng.randf()) * CHUNK
			var d := at.distance_to(center)
			if d < float(entry[1]) or d > float(entry[2]):
				continue
			var main_color: Color = FLOWERS[rng.randi() % FLOWERS.size()]
			var accent: Color = FLOWERS[rng.randi() % FLOWERS.size()]
			for k in rng.randi_range(6, 11):
				var color := accent if rng.randf() < 0.25 else main_color
				var spread := rng.randf_range(0.0, 1.0)
				var angle := rng.randf() * TAU
				var point := at + Vector2(cos(angle), sin(angle)) * spread * spread * 1.4
				var wobble := noise.get_noise_2d(point.x * 4.0, point.y * 4.0) * 0.35
				if ForestLayout.path_amount_in(point, ctx["paths"], ctx["glades"], wobble) > 0.3:
					continue
				_add(ctx["blooms"], &"flower", &"grass", point, 0.0, Vector3.ONE * rng.randf_range(0.8, 1.25), color, rng.randf() * TAU)


# --- Piezas ------------------------------------------------------------------------------

## ¿Cae en lo quemado de la Cresta?
static func _burnt(at: Vector2) -> bool:
	return at.distance_squared_to(ForestDressing.ASH_CENTER) < ForestDressing.ASH_RADIUS * ForestDressing.ASH_RADIUS


func _pine(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator, zone: StringName, solid: bool = true) -> void:
	var dry := zone == &"ridge"
	# Casi la mitad del bosque está seco (en la Cresta, todo).
	if not dry and rng.randf() < 0.45:
		_dead_tree(ctx, at, size, rng, solid)
		return
	_contact(ctx, at, 1.1 * size)
	_add(ctx["batches"], &"dry_pine" if dry or _burnt(at) else &"pine", &"foliage", at, 0.0, Vector3.ONE * size, _shade(rng), rng.randf() * TAU)
	if solid:
		_obstacle(ctx, at, 0.45 * size)


func _dead_tree(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator, solid: bool = true) -> void:
	_contact(ctx, at, 0.8 * size)
	_add(ctx["batches"], StringName("dead%d" % (rng.randi() % DEAD_VARIANTS)), &"solid", at, 0.0, Vector3.ONE * size, _shade(rng), rng.randf() * TAU)
	if solid:
		_obstacle(ctx, at, 0.4 * size)


## Copa de árbol o mata. v1.0.1: una sola variante por trozo (cada malla distinta son dos
## llamadas de dibujo por trozo); el giro, el tamaño y el tono siguen siendo de cada una.
func _crown_key(ctx: Dictionary, rng: RandomNumberGenerator) -> StringName:
	rng.randi()  # la tirada de la variante: que lo que viene después no cambie de sitio.
	return StringName("blob%d" % posmod(hash((ctx["rect"] as Rect2).position), BLOB_VARIANTS))


func _round_tree(ctx: Dictionary, at: Vector2, size: float, leaf: Color, rng: RandomNumberGenerator, solid: bool = true) -> void:
	if _burnt(at):
		leaf = BURNT_LEAF
	var batches: Dictionary = ctx["batches"]
	_contact(ctx, at, 0.95 * size)
	_add(batches, &"trunk", &"solid", at, 0.6 * size, Vector3(0.2, 1.2, 0.2) * size, _vary(rng, DEAD_WOOD))
	_add(batches, _crown_key(ctx, rng), &"foliage", at, 1.75 * size, Vector3(1.0, 0.82, 1.0) * size, _vary(rng, leaf, 0.04), rng.randf() * TAU)
	if solid:
		_obstacle(ctx, at, 0.4 * size)


func _bush(ctx: Dictionary, at: Vector2, size: float, leaf: Color, rng: RandomNumberGenerator, solid: bool = false) -> void:
	if _burnt(at):
		leaf = BURNT_LEAF
	_contact(ctx, at, 0.85 * size)
	_add(ctx["batches"], _crown_key(ctx, rng), &"foliage", at, 0.3 * size, Vector3(0.7, 0.45, 0.65) * size, _vary(rng, leaf, 0.04), rng.randf() * TAU)
	if solid:
		_obstacle(ctx, at, 0.45 * size)


func _stump(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	_contact(ctx, at, 0.9 * size)
	_add(ctx["batches"], &"stump", &"solid", at, 0.0, Vector3.ONE * size, _shade(rng), rng.randf() * TAU)
	_obstacle(ctx, at, 0.6 * size)


## Seta grande de la Hondonada: pie claro y sombrero frío; a veces con dos pequeñas al lado.
func _mushroom(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	var batches: Dictionary = ctx["batches"]
	var cap := StringName("mushroom%d" % (rng.randi() % CAPS.size()))
	_contact(ctx, at, 0.9 * size)
	_add(batches, cap, &"solid", at, 0.0, Vector3.ONE * size, _shade(rng), rng.randf() * TAU)
	_obstacle(ctx, at, 0.35 * size)
	if rng.randf() < 0.5:
		for k in 2:
			var angle := rng.randf() * TAU
			var small := size * rng.randf_range(0.3, 0.45)
			var spot := at + Vector2(cos(angle), sin(angle)) * size * 0.9
			_add(batches, cap, &"flat", spot, 0.0, Vector3.ONE * small, _shade(rng), rng.randf() * TAU)


## Roca grande de la Cresta (con colisión).
func _boulder(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	_contact(ctx, at, 1.4 * size)
	_add(ctx["batches"], StringName("rock%d" % (rng.randi() % ROCK_VARIANTS)), &"solid", at, size * 0.4, Vector3(size, size * 0.9, size * 0.85), _vary(rng, RIDGE_ROCK, 0.05), rng.randf() * TAU)
	_obstacle(ctx, at, 0.85 * size)


func _rock(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	_contact(ctx, at, 1.6 * size)
	_add(ctx["batches"], &"stone", &"solid", at, size * 0.25, Vector3(size, size * 0.7, size * 0.85), _vary(rng, STONE_DARK, 0.06), rng.randf() * TAU)


func _cliff_rock(ctx: Dictionary, crag: Dictionary) -> void:
	var at: Vector2 = crag["at"]
	var size: float = crag["size"]
	if crag["shadow"]:
		_contact(ctx, at, 1.2 * size)
	_add(ctx["batches"], StringName("crag%d" % crag["variant"]), &"solid", at, -0.15, Vector3(size, size * float(crag["tall"]), size), crag["color"], crag["yaw"])
	for circle: Array in crag_footprint(crag):
		_obstacle(ctx, circle[0], circle[1])


## Charco de la Ciénaga (sin colisión: se pisa).
func _puddle(ctx: Dictionary, at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	_add(ctx["batches"], &"puddle", &"puddle", at, 0.04, Vector3(1.3, 1.0, 1.05) * size, _shade(rng, 0.04), rng.randf() * TAU)
	var angle := rng.randf() * TAU
	var spot := at + Vector2(cos(angle), sin(angle)) * size * 1.25
	_add(ctx["batches"], &"reeds", &"grass", spot, 0.0, Vector3.ONE * rng.randf_range(0.9, 1.15), _shade(rng), rng.randf() * TAU)


## Poza y arroyo de la cascada (el río va aparte: `ctx["river"]`).
func _in_fall_water(ctx: Dictionary, point: Vector2) -> bool:
	return point.distance_to(_flat(RegionOne.POOL)) < RegionOne.POOL_RADIUS + 0.35 \
		or _pairs_distance(point, ctx["stream"]) < RegionOne.FALL_STREAM_WIDTH * 0.5 + 0.25


# --- Suelo y lotes -----------------------------------------------------------------------

func _ground(origin: Vector2, ctx: Dictionary) -> MeshInstance3D:
	var noise: FastNoiseLite = ctx["noise"]
	var river: Array = ctx["river"]
	var half := RegionOne.HALF_EXTENTS
	var cells := int(CHUNK / GROUND_STEP)
	var row := cells + 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors := PackedColorArray()
	var heights := PackedFloat32Array()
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
			# Poza y arroyo (v1.0.1): lecho y orilla de arena, como el río. Antes asomaban la
			# hierba y el borde del claro por debajo del agua.
			var pool := point.distance_to(_flat(RegionOne.POOL)) - RegionOne.POOL_RADIUS
			if pool < 3.0:
				path = lerpf(maxf(path, (1.0 - smoothstep(0.0, 1.1, pool + wobble)) * 0.72), 0.72, 1.0 - smoothstep(-0.3, 0.4, pool))
			if not (ctx["stream"] as Array).is_empty():
				var bank := _pairs_distance(point, ctx["stream"]) - RegionOne.FALL_STREAM_WIDTH * 0.5
				path = maxf(path, (1.0 - smoothstep(-0.1, 0.9, bank + wobble)) * 0.72)
			var variation := noise.get_noise_2d(x, z) * 0.5 + 0.5
			var patches := noise.get_noise_2d(x * 2.2 + 100.0, z * 2.2) * 0.5 + 0.5
			var outside := clampf(maxf(absf(x) - half.x, absf(z) - half.y) / 3.5, 0.0, 0.85)
			var color := Color(path, variation, patches, outside)
			var height := ground_height(x, z, noise)
			colors.append(color)
			heights.append(height)
			tool.set_color(color)
			tool.add_vertex(Vector3(x, height, z))
	# v1.0: bloques de GROUND_BLOCK × GROUND_BLOCK celdas. Si dos triángulos reproducen el
	# bloque (color y altura de cada punto de la rejilla fina, por interpolación), van dos;
	# si no (borde de camino, orilla, talud), se parte en cuatro y se prueba otra vez. Mismo aspecto, muchos
	# menos triángulos: en el bosque casi todo es suelo llano con manchas suaves.
	for bz in range(0, cells, GROUND_BLOCK):
		for bx in range(0, cells, GROUND_BLOCK):
			_ground_block(tool, colors, heights, row, bx, bz, GROUND_BLOCK)
	tool.generate_normals()
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = tool.commit()
	ground.material_override = materials[&"ground"]
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ground


## Un bloque de `size` × `size` celdas: dos triángulos si basta; si no, sus cuatro cuartos
## (y así hasta la celda de la rejilla fina).
static func _ground_block(tool: SurfaceTool, colors: PackedColorArray, heights: PackedFloat32Array, row: int, bx: int, bz: int, size: int) -> void:
	if size == 1 or _block_is_smooth(colors, heights, row, bx, bz, size):
		_quad(tool, colors, bz * row + bx, size, row)
		return
	var half := size / 2
	for dz in [0, half]:
		for dx in [0, half]:
			_ground_block(tool, colors, heights, row, bx + dx, bz + dz, half)


## Dos triángulos de `size` celdas cuya esquina de arriba a la izquierda es el vértice `i`.
## v1.0.1: se parte por la diagonal cuyas esquinas se parecen más. Con una diagonal fija,
## el borde de un camino que la cruzaba salía en dientes de sierra.
static func _quad(tool: SurfaceTool, colors: PackedColorArray, i: int, size: int, row: int) -> void:
	var right := i + size
	var down := i + size * row
	if absf(colors[i].r - colors[down + size].r) < absf(colors[right].r - colors[down].r):
		tool.add_index(i)
		tool.add_index(right)
		tool.add_index(down + size)
		tool.add_index(i)
		tool.add_index(down + size)
		tool.add_index(down)
		return
	tool.add_index(i)
	tool.add_index(right)
	tool.add_index(down)
	tool.add_index(right)
	tool.add_index(down + size)
	tool.add_index(down)


## ¿Basta con dos triángulos para este bloque? Compara cada punto de la rejilla fina con
## lo que daría la interpolación bilineal de las cuatro esquinas (la GPU interpola por
## triángulo, casi igual en un cuadrado tan pequeño). El canal del camino es el que dibuja
## el borde, así que es el más estricto; la altura, casi exacta (sin grietas en las juntas).
static func _block_is_smooth(colors: PackedColorArray, heights: PackedFloat32Array, row: int, bx: int, bz: int, n: int) -> bool:
	var i00 := bz * row + bx
	var i10 := i00 + n
	var i01 := i00 + n * row
	var i11 := i01 + n
	for dz in n + 1:
		for dx in n + 1:
			var u := float(dx) / n
			var v := float(dz) / n
			var i := i00 + dz * row + dx
			var expected := colors[i00].lerp(colors[i10], u).lerp(colors[i01].lerp(colors[i11], u), v)
			var actual := colors[i]
			# Se compara lo que pinta shaders/ground.gdshader, no el valor en bruto: fuera
			# del camino (< 0,3) no hay borde; las manchas tienen el corte en 0,56–0,6.
			if maxf(actual.r, expected.r) > 0.3 and absf(actual.r - expected.r) > GROUND_PATH_TOLERANCE:
				return false
			if absf(smoothstep(0.35, 0.75, actual.g) - smoothstep(0.35, 0.75, expected.g)) > GROUND_LIGHT_TOLERANCE:
				return false
			if absf(smoothstep(0.56, 0.6, actual.b) - smoothstep(0.56, 0.6, expected.b)) > GROUND_PATCH_TOLERANCE:
				return false
			if absf(actual.a - expected.a) > GROUND_TINT_TOLERANCE:
				return false
			var height := lerpf(lerpf(heights[i00], heights[i10], u), lerpf(heights[i01], heights[i11], u), v)
			if absf(heights[i] - height) > GROUND_HEIGHT_TOLERANCE:
				return false
	return true


## Altura del suelo: llano dentro del mapa; fuera, un talud y lomas (como ArenaBuilder).
static func ground_height(x: float, z: float, noise: FastNoiseLite) -> float:
	var outside := ForestLayout.edge_distance(Vector2(x, z)) - ArenaBuilder.EDGE_RISE_START
	if outside <= 0.0:
		# v1.0.2: dentro del mapa, llano salvo en las mesetas.
		return ForestLayout.plateau_lift(Vector2(x, z))
	var bank := smoothstep(0.0, ArenaBuilder.EDGE_RISE_WIDTH, outside) * ArenaBuilder.EDGE_RISE
	var height := bank + clampf((outside - ArenaBuilder.EDGE_RISE_WIDTH) / 10.0, 0.0, 1.0) * (0.6 + noise.get_noise_2d(x * 1.5, z * 1.5) * 0.8)
	# v1.0: el río sale del mapa por un valle (antes el talud tapaba el agua en recto).
	var from_river := ForestLayout.river_distance(Vector2(x, z)) - ForestLayout.RIVER_WIDTH * 0.5
	return maxf(height * smoothstep(0.3, 5.0, from_river), ForestLayout.plateau_lift(Vector2(x, z)))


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
	# v1.0.2: lo que cae en una meseta va arriba.
	var local := Vector3(at.x, height + ForestLayout.plateau_at(at), at.y)
	var buffer: PackedFloat32Array = batch["buffer"]
	buffer.append_array([basis.x.x, basis.y.x, basis.z.x, local.x, basis.x.y, basis.y.y, basis.z.y, local.y,
		basis.x.z, basis.y.z, basis.z.z, local.z, color.r, color.g, color.b, color.a])
	batch["buffer"] = buffer
	batch["count"] = int(batch["count"]) + 1


func _pack(batches: Dictionary, parent: Node3D) -> void:
	var solid: Array = []
	var casters: Array = []
	# v1.0: con el decorado sólido fundido, las sombras del trozo van todas en una malla sólo
	# de sombra (`_shadow_proxy`).
	var proxy := materials.has(&"solid_merged")
	for key: String in batches:
		var batch: Dictionary = batches[key]
		var shadow: bool = batch["key"] == &"solid" or batch["key"] == &"foliage"
		if shadow and proxy:
			casters.append(batch)
		# v1.0: el decorado sólido (no se mece) va en una malla por trozo (`_merge_solid`).
		if batch["key"] == &"solid" and materials.has(&"solid_merged"):
			solid.append(batch)
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = batch["mesh"]
		multimesh.instance_count = int(batch["count"])
		multimesh.buffer = batch["buffer"]
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = batch["material"]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and not proxy else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)
	if not solid.is_empty():
		var merged := _merge_solid(solid)
		if proxy:
			merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(merged)
	if not casters.is_empty():
		parent.add_child(_shadow_proxy(casters))


## Sombra de todo el decorado de un trozo en una malla (v1.0). Las copas y los matorrales
## van en un MultiMesh por variante (pino, pino seco, dos copas) porque el viento mueve cada
## uno por su cuenta, y cada uno costaba una llamada de sombra; con el sólido, unas cinco por
## trozo y 25 de las 45 de una pelea del bosque. Aquí sólo hacen falta las posiciones: la
## sombra no se mece (el vaivén de las copas es de centímetros). Corre en el hilo del trozo.
func _shadow_proxy(batches: Array) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	for batch: Dictionary in batches:
		var soup: PackedVector3Array = _soups[(batch["mesh"] as Mesh).get_instance_id()]
		var buffer: PackedFloat32Array = batch["buffer"]
		for n in int(batch["count"]):
			var o := n * 16
			var xform := Transform3D(Basis(Vector3(buffer[o], buffer[o + 4], buffer[o + 8]), Vector3(buffer[o + 1], buffer[o + 5], buffer[o + 9]), Vector3(buffer[o + 2], buffer[o + 6], buffer[o + 10])), Vector3(buffer[o + 3], buffer[o + 7], buffer[o + 11]))
			vertices.append_array(xform * soup)
	return MeshBatcher.shadow_proxy(vertices)




## Decorado sólido de un trozo en una sola malla (v1.0). Rocas, piedras, tocones, troncos,
## árboles secos, peñas, setas y raíces eran un MultiMesh por malla y variante: unos 8–14
## por trozo, cada uno con su llamada, la de su contorno y la de su sombra. Con seis trozos
## en pantalla eso era la mitad del presupuesto de una pelea. No se mecen (el viento toma
## la fase de cada instancia, por eso la vegetación sigue en MultiMesh), así que fundirlos
## no cambia nada a la vista: mismo color por pieza (el de la instancia por el del vértice),
## mismo sombreado y el contorno de cada pieza desde su propio centro (en la tangente:
## ToonMaterials.tangent_outline). Corre en el hilo del trozo.
func _merge_solid(solid: Array) -> MeshInstance3D:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for batch: Dictionary in solid:
		var mesh: Mesh = batch["mesh"]
		var buffer: PackedFloat32Array = batch["buffer"]
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var mesh_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var mesh_colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var mesh_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var has_colors := mesh_colors.size() == vertices.size()
			# Dirección de contorno de cada vértice en la pieza (la del sombreador de
			# contorno de siempre: su posición desde el centro, o la normal en el centro).
			var outward := PackedVector3Array()
			outward.resize(vertices.size())
			for i in vertices.size():
				outward[i] = vertices[i] if vertices[i].length_squared() > 1e-8 else mesh_normals[i]
			for n in int(batch["count"]):
				var o := n * 16
				var basis := Basis(Vector3(buffer[o], buffer[o + 4], buffer[o + 8]), Vector3(buffer[o + 1], buffer[o + 5], buffer[o + 9]), Vector3(buffer[o + 2], buffer[o + 6], buffer[o + 10]))
				var xform := Transform3D(basis, Vector3(buffer[o + 3], buffer[o + 7], buffer[o + 11]))
				var tint := Color(buffer[o + 12], buffer[o + 13], buffer[o + 14], buffer[o + 15])
				var normal_basis := basis.inverse().transposed()
				var base := positions.size()
				for i in vertices.size():
					positions.append(xform * vertices[i])
					normals.append((normal_basis * mesh_normals[i]).normalized())
					var direction := (basis * outward[i]).normalized()
					tangents.append_array([direction.x, direction.y, direction.z, 1.0])
					colors.append(tint * mesh_colors[i] if has_colors else tint)
				if mesh_indices.is_empty():
					for i in vertices.size():
						indices.append(base + i)
				else:
					for index in mesh_indices:
						indices.append(base + index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var merged := ArrayMesh.new()
	merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.name = "Solid"
	instance.mesh = merged
	instance.material_override = materials[&"solid_merged"]
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return instance


## Color de instancia de una pieza pintada: sólo aclara u oscurece un poco.
static func _shade(rng: RandomNumberGenerator, amount: float = 0.07) -> Color:
	var value := 1.0 + rng.randf_range(-amount, amount)
	return Color(value, value, value)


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


## Una pieza suelta por nombre (tools/preview/forest_pieces.gd, para las hojas de vista
## previa): el mismo código que en los trozos.
func preview_piece(ctx: Dictionary, piece: String, at: Vector2, rng: RandomNumberGenerator) -> void:
	match piece:
		"mushroom":
			_mushroom(ctx, at, 1.2, rng)
		"pine":
			_pine(ctx, at, 1.0, rng, &"withered_green")
		"dry_pine":
			_pine(ctx, at, 1.0, rng, &"ridge")
		"dead_tree":
			_dead_tree(ctx, at, 1.0, rng)
		"round_tree":
			_round_tree(ctx, at, 1.0, ASH_LEAF, rng)
		"bush":
			_bush(ctx, at, 1.2, ASH_LEAF.darkened(0.12), rng)
		"stump":
			_stump(ctx, at, 1.0, rng)
		"boulder":
			_boulder(ctx, at, 1.3, rng)
		"rock":
			_rock(ctx, at, 1.0, rng)
		"cliff":
			_cliff_rock(ctx, _crag(at, 2.5, rng, true))
		"puddle":
			_puddle(ctx, at, 1.2, rng)
		"reeds":
			_add(ctx["batches"], &"reeds", &"grass", at, 0.0, Vector3.ONE * 1.1, _shade(rng), rng.randf() * TAU)
		"grass":
			for k in 6:
				_add(ctx["batches"], &"grass", &"grass", at + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8)), 0.0, Vector3.ONE * 1.1, _vary(rng, ASH_GRASS, 0.04), rng.randf() * TAU)


func pack_into(batches: Dictionary, parent: Node3D) -> void:
	_pack(batches, parent)


## Una pieza de cada malla con cada material (para precalentar sombreadores al entrar).
func warm_up_node() -> Node3D:
	var root := Node3D.new()
	root.name = "WarmUp"
	for mesh_key: StringName in _meshes:
		for material_key: StringName in materials:
			if material_key == &"ground" or material_key == &"solid_merged":
				continue
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.use_colors = true
			multimesh.mesh = _meshes[mesh_key]
			multimesh.instance_count = 1
			# Con sus datos: un búfer sin escribir es basura en Vulkan (AUDIT §52). Diminuta,
			# que sólo está para que se compile su variante.
			multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
			multimesh.set_instance_color(0, Color.WHITE)
			var instance := MultiMeshInstance3D.new()
			instance.multimesh = multimesh
			instance.material_override = materials[material_key]
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if material_key == &"solid" or material_key == &"foliage" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.extra_cull_margin = 16384.0
			root.add_child(instance)
	# El decorado sólido fundido es una malla normal (otra variante del sombreador).
	if materials.has(&"solid_merged"):
		# v1.0.1: el nodo que devuelve, no sólo su malla: suelto, se quedaba uno sin liberar
		# por cada entrada al bosque.
		var sample := _merge_solid([{"mesh": _meshes[&"stone"], "count": 1, "buffer": PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 1, 1, 1])}])
		sample.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sample.extra_cull_margin = 16384.0
		root.add_child(sample)
		var shadow := _shadow_proxy([{"mesh": _meshes[&"stone"], "count": 1, "buffer": PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 1, 1, 1])}])
		shadow.extra_cull_margin = 16384.0
		root.add_child(shadow)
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
