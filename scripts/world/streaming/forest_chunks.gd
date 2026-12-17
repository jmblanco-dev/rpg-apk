class_name ForestChunks
extends RefCounted
## Generador de trozos de bosque para ChunkStreamer (prototipo de la fase 2).
##
## Cada trozo sale sólo de su coordenada y de `world_seed`: el mismo trozo es siempre
## igual, se genere cuando se genere y en el hilo que sea. Lleva la misma densidad que el
## bosque de la región 1 (ForestBuilder: 240 árboles y 1100 matas de hierba en 80×80 m),
## las mismas piezas (PropFactory) y los mismos materiales compartidos (ToonMaterials),
## agrupados en MultiMesh por trozo como hace MeshBatcher.
##
## `build` corre en un hilo: no toca el árbol de escena, ni la física, ni cachés que se
## creen sobre la marcha (todo eso se calienta antes en `prepare`). Las colisiones se
## ponen en `finish`, ya en el hilo principal.

const GRASS := Color(0.3, 0.52, 0.3)
const GRASS_DRY := Color(0.4, 0.58, 0.3)
const PATH := Color(0.86, 0.77, 0.6)
const TREES_PER_M2 := 240.0 / 6400.0
const TUFTS_PER_M2 := 1100.0 / 6400.0
const STONES_PER_M2 := 80.0 / 6400.0

var world_seed := 31
var chunk_size := 16.0
var density := 1.0

var _meshes: Dictionary = {}
var _materials: Dictionary = {}
var _triangles: Dictionary = {}  # id de malla -> triángulos
var _ground_material: Material
var _shapes: Dictionary = {}


## En el hilo principal, una vez: crea mallas y materiales compartidos.
func prepare() -> void:
	_meshes = {
		&"trunk": PropFactory.trunk(), &"cone": PropFactory.cone(), &"blob0": PropFactory.blob_lite(0),
		&"blob1": PropFactory.blob_lite(1), &"blob2": PropFactory.blob_lite(2), &"blob3": PropFactory.blob_lite(3),
		&"grass": PropFactory.grass_tuft(), &"stone": PropFactory.pebble(1),
	}
	var contact := PlaneMesh.new()
	contact.size = Vector2.ONE * 2.0
	_meshes[&"contact"] = contact
	_materials = {
		&"solid": ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.NONE, 0.25, true),
		&"foliage": ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.FOLIAGE, 0.25, true),
		&"grass": ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.GRASS, 0.0, false),
		&"flat": ToonMaterials.vertex_colored(0.0, false),
		&"contact": ToonMaterials.contact_shadow(),
	}
	_ground_material = ToonMaterials.vertex_colored(0.0, false)
	for key: StringName in _meshes:
		var mesh: Mesh = _meshes[key]
		_triangles[mesh.get_instance_id()] = mesh.get_faces().size() / 3


## Cuánto camino hay en un punto (0 = hierba, 1 = camino). Dos caminos largos que serpentean.
static func path_amount(x: float, z: float) -> float:
	var road_a := absf(z - (sin(x * 0.035) * 18.0 + sin(x * 0.011) * 30.0))
	var road_b := absf(x - (sin(z * 0.03) * 20.0 + 12.0))
	return 1.0 - smoothstep(1.2, 2.0, minf(road_a, road_b))


## En un hilo. Devuelve {"node", "obstacles": [[Vector3, radio]…], "triangles", "instances"}.
func build(coord: Vector2i) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, coord.x, coord.y])
	var noise := FastNoiseLite.new()
	noise.seed = world_seed
	noise.frequency = 0.05
	var origin := Vector3(coord.x * chunk_size, 0.0, coord.y * chunk_size)
	var root := Node3D.new()
	root.position = origin
	var batches: Dictionary = {}
	var obstacles: Array = []
	var area := chunk_size * chunk_size
	# Árboles: en grupos (donde el ruido lo deja), lejos de los caminos y entre sí.
	var trees := roundi(area * TREES_PER_M2 * density * 1.6)
	var placed: Array[Vector3] = []
	for attempt in trees * 3:
		if placed.size() >= trees:
			break
		var local := Vector3(rng.randf_range(0.5, chunk_size - 0.5), 0, rng.randf_range(0.5, chunk_size - 0.5))
		var world := origin + local
		if path_amount(world.x, world.z) > 0.05 or noise.get_noise_2d(world.x, world.z) < -0.15:
			continue
		var crowded := false
		for other in placed:
			if other.distance_squared_to(local) < 2.6:
				crowded = true
				break
		if crowded:
			continue
		placed.append(local)
		var size := rng.randf_range(0.85, 1.25)
		var kind := rng.randf()
		_add(batches, &"contact", &"contact", local + Vector3(0, 0.035, 0), Vector3(size, 1, size), Color.WHITE, rng.randf() * TAU)
		if kind < 0.55:
			_add(batches, &"trunk", &"solid", local + Vector3(0, 0.45 * size, 0), Vector3(0.22, 0.9, 0.22) * size, _vary(rng, ClearingBuilder.DEAD_WOOD))
			var color := _vary(rng, ClearingBuilder.ASH_PINE, 0.04)
			for tier: Array in [[1.25, 1.3, 1.25], [0.98, 1.1, 2.0], [0.68, 0.95, 2.7]]:
				_add(batches, &"cone", &"foliage", local + Vector3(0, tier[2] * size, 0), Vector3(tier[0], tier[1], tier[0]) * size, color, rng.randf() * TAU)
				color = color.lightened(0.05)
			obstacles.append([origin + local, 0.45 * size])
		elif kind < 0.7:
			_add(batches, &"trunk", &"solid", local + Vector3(0, 0.2 * size, 0), Vector3(0.36, 0.4, 0.36) * size, _vary(rng, ClearingBuilder.DEAD_WOOD))
		else:
			_add(batches, &"trunk", &"solid", local + Vector3(0, 0.6 * size, 0), Vector3(0.2, 1.2, 0.2) * size, _vary(rng, ClearingBuilder.DEAD_WOOD))
			_add(batches, StringName("blob%d" % (rng.randi() % 4)), &"foliage", local + Vector3(0, 1.75 * size, 0), Vector3(1.0, 0.82, 1.0) * size, _vary(rng, ClearingBuilder.ASH_LEAF, 0.04), rng.randf() * TAU)
			obstacles.append([origin + local, 0.4 * size])
	# Hierba y piedras sueltas.
	for i in roundi(area * TUFTS_PER_M2 * density):
		var local := Vector3(rng.randf_range(0, chunk_size), 0, rng.randf_range(0, chunk_size))
		var world := origin + local
		if path_amount(world.x, world.z) > 0.4:
			continue
		_add(batches, &"grass", &"grass", local, Vector3.ONE * rng.randf_range(0.8, 1.4), _vary(rng, ClearingBuilder.ASH_GRASS, 0.04), rng.randf() * TAU)
	for i in roundi(area * STONES_PER_M2 * density):
		var local := Vector3(rng.randf_range(0, chunk_size), 0.05, rng.randf_range(0, chunk_size))
		_add(batches, &"stone", &"solid", local, Vector3(0.22, 0.14, 0.2) * rng.randf_range(0.8, 1.6), _vary(rng, ArenaBuilder.STONE, 0.05), rng.randf() * TAU)
	var triangles := 0
	var instances := 0
	for key: String in batches:
		var batch: Dictionary = batches[key]
		var count: int = batch["count"]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = batch["mesh"]
		multimesh.instance_count = count
		multimesh.buffer = batch["buffer"]
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = batch["material"]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if batch["material"] == _materials[&"contact"] or batch["material"] == _materials[&"grass"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(instance)
		triangles += int(_triangles.get((batch["mesh"] as Mesh).get_instance_id(), 0)) * count
		instances += count
	var ground := _ground(origin, noise)
	root.add_child(ground)
	triangles += int(chunk_size * chunk_size) * 2
	return {"node": root, "obstacles": obstacles, "triangles": triangles, "instances": instances}


## En el hilo principal: colisiones de los troncos (la física no se toca desde los hilos).
func finish(chunk: Dictionary) -> void:
	var obstacles: Array = chunk["obstacles"]
	if obstacles.is_empty():
		return
	var root := chunk["node"] as Node3D
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	for entry: Array in obstacles:
		var shape := CollisionShape3D.new()
		var radius := snappedf(entry[1], 0.05)
		if not _shapes.has(radius):
			var cylinder := CylinderShape3D.new()
			cylinder.radius = radius
			cylinder.height = 3.0
			_shapes[radius] = cylinder
		shape.shape = _shapes[radius]
		shape.position = (entry[0] as Vector3) - root.position + Vector3(0, 1.5, 0)
		body.add_child(shape)
	root.add_child(body)


func _add(batches: Dictionary, mesh_key: StringName, material_key: StringName, at: Vector3, scale_: Vector3, color: Color, yaw: float = 0.0) -> void:
	var key := "%s|%s" % [mesh_key, material_key]
	if not batches.has(key):
		batches[key] = {"mesh": _meshes[mesh_key], "material": _materials[material_key], "buffer": PackedFloat32Array(), "count": 0}
	var batch: Dictionary = batches[key]
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(scale_)
	var buffer: PackedFloat32Array = batch["buffer"]
	# Formato de MultiMesh: 3×4 de la transformación (por filas) y el color.
	buffer.append_array([basis.x.x, basis.y.x, basis.z.x, at.x, basis.x.y, basis.y.y, basis.z.y, at.y, basis.x.z, basis.y.z, basis.z.z, at.z, color.r, color.g, color.b, color.a])
	batch["buffer"] = buffer
	batch["count"] = int(batch["count"]) + 1


func _ground(origin: Vector3, noise: FastNoiseLite) -> MeshInstance3D:
	var cells := int(chunk_size)
	var row := cells + 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in row:
		for ix in row:
			var x := origin.x + ix
			var z := origin.z + iz
			var grass := GRASS.lerp(GRASS_DRY, noise.get_noise_2d(x * 2.2 + 100.0, z * 2.2) * 0.5 + 0.5)
			tool.set_color(grass.lerp(PATH, path_amount(x, z)))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(ix, 0.0, iz))
	for iz in cells:
		for ix in cells:
			var i := iz * row + ix
			tool.add_index(i)
			tool.add_index(i + 1)
			tool.add_index(i + row)
			tool.add_index(i + 1)
			tool.add_index(i + row + 1)
			tool.add_index(i + row)
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = tool.commit()
	ground.material_override = _ground_material
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ground


static func _vary(rng: RandomNumberGenerator, color: Color, amount: float = 0.06) -> Color:
	var shift := rng.randf_range(-amount, amount)
	return Color(color.r + shift, color.g + shift * 0.8, color.b + shift * 0.6)
