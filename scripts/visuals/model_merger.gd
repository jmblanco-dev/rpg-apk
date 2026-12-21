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
## `by_color` (v0.98.0): las piezas toon lisas del mismo pivote se funden aunque tengan
## otro color (se guarda en el vértice); sólo si nada cambia luego el color de una pieza.
static func merge(meshes: Array[MeshInstance3D], keep: Array = [], by_color: bool = false) -> Array[MeshInstance3D]:
	var groups: Dictionary = {}
	var order: Array = []
	var result: Array[MeshInstance3D] = []
	for part in meshes:
		if not _mergeable(part) or part in keep:
			result.append(part)
			continue
		var key := "%d|%d|%d|%d" % [part.get_parent().get_instance_id(), part.material_override.get_instance_id(), part.cast_shadow, part.layers]
		var plain := _plain_toon(part.material_override) if by_color else ""
		if plain != "":
			key = "%d|plain|%s|%d|%d" % [part.get_parent().get_instance_id(), plain, part.cast_shadow, part.layers]
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		groups[key].append(part)
	for key: String in order:
		var parts: Array = groups[key]
		if parts.size() == 1:
			result.append(parts[0])
			continue
		result.append(_fuse(parts, key.contains("|plain|")))
	return result


## Clave de un material toon liso (color de uniforme, sin textura ni brillo propio) o "".
static func _plain_toon(material: Material) -> String:
	var toon := material as ShaderMaterial
	if toon == null or toon.shader != ToonMaterials.TOON_SHADER:
		return ""
	if toon.get_shader_parameter(&"use_texture") or toon.get_shader_parameter(&"use_vertex_color"):
		return ""
	if toon.get_shader_parameter(&"emission") != null:
		return ""
	if toon.get_shader_parameter(&"dye") != null:
		return ""
	var outline := "none"
	if toon.next_pass:
		if toon.next_pass != ToonMaterials.outline(ToonMaterials.CHARACTER_OUTLINE):
			return ""
		outline = "char"
	var gloss: Variant = toon.get_shader_parameter(&"gloss")
	# El brillo de borde, por tramos de 0,2: 0,3 y 0,35 son la misma pieza a la vista.
	var rim_band := floori(float(toon.get_shader_parameter(&"rim")) * 5.0 + 0.001)
	return "%d|%.2f|%s" % [rim_band, gloss if gloss != null else 0.0, outline]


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


static func _fuse(parts: Array, by_color: bool = false) -> MeshInstance3D:
	var first: MeshInstance3D = parts[0]
	var signature: Array = [by_color]
	for part: MeshInstance3D in parts:
		signature.append(part.mesh.get_instance_id())
		signature.append(part.transform)
		if by_color:
			signature.append(part.material_override.get_shader_parameter(&"albedo"))
	var cache_key := hash(signature)
	var held: WeakRef = _cache.get(cache_key)
	var mesh: ArrayMesh = held.get_ref() if held else null
	if mesh == null:
		mesh = _build(parts, by_color)
		_cache[cache_key] = weakref(mesh)
		_stores += 1
		if _stores % 256 == 0:
			_prune()
	var fused := MeshInstance3D.new()
	fused.name = "Merged"
	fused.mesh = mesh
	fused.material_override = first.material_override
	if by_color:
		var source := first.material_override as ShaderMaterial
		var gloss: Variant = source.get_shader_parameter(&"gloss")
		var rim := 0.0
		for part: MeshInstance3D in parts:
			rim += float((part.material_override as ShaderMaterial).get_shader_parameter(&"rim"))
		rim = snappedf(rim / parts.size(), 0.05)
		fused.material_override = ToonMaterials.toon_vertex(rim, source.next_pass != null, gloss if gloss != null else 0.0)
	fused.cast_shadow = first.cast_shadow
	fused.layers = first.layers
	var parent := first.get_parent()
	parent.add_child(fused)
	for part: MeshInstance3D in parts:
		parent.remove_child(part)
		part.free()
	return fused


static func _build(parts: Array, by_color: bool = false) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var any_color := by_color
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
		if by_color:
			var albedo: Color = part.material_override.get_shader_parameter(&"albedo")
			for i in count:
				colors.append(albedo)
		elif any_color:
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
