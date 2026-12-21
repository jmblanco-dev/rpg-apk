class_name ModelMerger
extends RefCounted
## Funde las piezas de un modelo procedural que cuelgan del mismo pivote y comparten
## material en una sola malla: una llamada de dibujo (y otra de contorno) en lugar de una
## por pieza. Los pivotes siguen siendo los mismos nodos, así que la animación no cambia.
##
## Sólo funde piezas sin hijos, sin `material_overlay` y con un único surface. Lo que el
## modelo guarde por referencia (un ojo que parpadea…) se pasa en `keep` y no se toca.
## Las mallas fundidas se guardan en caché: dos enemigos iguales comparten la misma.
## v0.83.0: la caché guarda referencias débiles. Antes retenía cada malla fundida para
## siempre; los modelos que crean sus piezas en cada escena dejaban cientos de mallas por
## viaje en la memoria de la GPU (≈1 MB y 334 mallas por viaje entre fogatas).

static var _cache: Dictionary = {}
static var _stores := 0


## Devuelve la nueva lista de mallas del modelo (para `get_meshes`, `flash`, `set_overlay`).
static func merge(meshes: Array[MeshInstance3D], keep: Array = []) -> Array[MeshInstance3D]:
	var groups: Dictionary = {}
	var order: Array = []
	var result: Array[MeshInstance3D] = []
	for part in meshes:
		if not _mergeable(part) or part in keep:
			result.append(part)
			continue
		var key := "%d|%d|%d|%d" % [part.get_parent().get_instance_id(), part.material_override.get_instance_id(), part.cast_shadow, part.layers]
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		groups[key].append(part)
	for key: String in order:
		var parts: Array = groups[key]
		if parts.size() == 1:
			result.append(parts[0])
			continue
		result.append(_fuse(parts))
	return result


## Quita las entradas cuya malla ya nadie usa.
static func _prune() -> void:
	for key: int in _cache.keys():
		if (_cache[key] as WeakRef).get_ref() == null:
			_cache.erase(key)


static func cached_count() -> int:
	return _cache.size()


static func _mergeable(part: MeshInstance3D) -> bool:
	return part.get_parent() != null and part.get_child_count() == 0 and part.material_overlay == null \
		and part.material_override != null and part.mesh != null and part.mesh.get_surface_count() == 1 and part.visible


static func _fuse(parts: Array) -> MeshInstance3D:
	var first: MeshInstance3D = parts[0]
	var signature: Array = []
	for part: MeshInstance3D in parts:
		signature.append(part.mesh.get_instance_id())
		signature.append(part.transform)
	var cache_key := hash(signature)
	var held: WeakRef = _cache.get(cache_key)
	var mesh: ArrayMesh = held.get_ref() if held else null
	if mesh == null:
		mesh = _build(parts)
		_cache[cache_key] = weakref(mesh)
		_stores += 1
		if _stores % 256 == 0:
			_prune()
	var fused := MeshInstance3D.new()
	fused.name = "Merged"
	fused.mesh = mesh
	fused.material_override = first.material_override
	fused.cast_shadow = first.cast_shadow
	fused.layers = first.layers
	var parent := first.get_parent()
	parent.add_child(fused)
	for part: MeshInstance3D in parts:
		parent.remove_child(part)
		part.free()
	return fused


static func _build(parts: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var any_color := false
	for part: MeshInstance3D in parts:
		var arrays: Array = part.mesh.surface_get_arrays(0)
		if arrays[Mesh.ARRAY_COLOR] != null and not (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).is_empty():
			any_color = true
	for part: MeshInstance3D in parts:
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var xform: Transform3D = part.transform
		var normal_basis := xform.basis.inverse().transposed()
		var flip := xform.basis.determinant() < 0.0
		var base := vertices.size()
		var part_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var part_normals: Variant = arrays[Mesh.ARRAY_NORMAL]
		var part_colors: Variant = arrays[Mesh.ARRAY_COLOR]
		var part_uvs: Variant = arrays[Mesh.ARRAY_TEX_UV]
		var count := part_vertices.size()
		for i in count:
			vertices.append(xform * part_vertices[i])
		var has_normals := part_normals != null and (part_normals as PackedVector3Array).size() == count
		for i in count:
			normals.append((normal_basis * (part_normals as PackedVector3Array)[i]).normalized() if has_normals else Vector3.UP)
		if any_color:
			var has_colors := part_colors != null and (part_colors as PackedColorArray).size() == count
			for i in count:
				colors.append((part_colors as PackedColorArray)[i] if has_colors else Color.WHITE)
		var has_uvs := part_uvs != null and (part_uvs as PackedVector2Array).size() == count
		for i in count:
			uvs.append((part_uvs as PackedVector2Array)[i] if has_uvs else Vector2.ZERO)
		var part_indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if part_indices == null or (part_indices as PackedInt32Array).is_empty():
			part_indices = PackedInt32Array(range(count))
		var tris: PackedInt32Array = part_indices
		for t in range(0, tris.size(), 3):
			if flip:
				indices.append(base + tris[t])
				indices.append(base + tris[t + 2])
				indices.append(base + tris[t + 1])
			else:
				indices.append(base + tris[t])
				indices.append(base + tris[t + 1])
				indices.append(base + tris[t + 2])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = vertices
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TEX_UV] = uvs
	if any_color:
		out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh
