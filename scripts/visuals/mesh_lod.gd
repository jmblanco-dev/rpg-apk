class_name MeshLod
extends RefCounted
## Niveles de detalle para las mallas de decorado que se repiten en MultiMesh (v1.0).
## Rocas, matorrales, peñas y troncos se dibujan decenas de veces por pantalla y, desde la
## cámara alta del juego, ocupan pocos píxeles: con sus LOD, Godot dibuja la versión ligera
## sin que se note. Se calcula una vez por malla (caché débil por id) y la primera vez cuesta
## poco: son mallas de 100–300 triángulos.

## Por debajo de esto no merece la pena (matas de hierba, flores, piedrecitas).
const MIN_TRIANGLES := 90

static var _cache: Dictionary = {}


## La malla con niveles de detalle (la misma si es pequeña o no se pueden calcular).
static func of(mesh: Mesh) -> Mesh:
	if mesh == null or mesh.get_surface_count() != 1:
		return mesh
	var key := mesh.get_instance_id()
	var held: WeakRef = _cache.get(key)
	var cached: Mesh = held.get_ref() if held else null
	if cached:
		return cached
	var arrays := mesh.surface_get_arrays(0)
	var index: Variant = arrays[Mesh.ARRAY_INDEX]
	var count: int = (index as PackedInt32Array).size() / 3 if index != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	var result := mesh
	if count >= MIN_TRIANGLES and index != null:
		var importer := ImporterMesh.new()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mesh.surface_get_material(0))
		importer.generate_lods(25.0, 60.0, [])
		var built := importer.get_mesh()
		if built and built.get_surface_count() == 1:
			result = built
	_cache[key] = weakref(result)
	return result
