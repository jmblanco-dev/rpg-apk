class_name SkinMerger
extends RefCounted
## Funde las prendas con piel (KayKit, sobre el mismo esqueleto) que comparten material
## en una sola malla con una piel común (v0.98.0). Cada prenda era una llamada de dibujo
## y su contorno otra: el héroe con capucha, capa, brazos, piernas y botas eran 22; ahora
## lo que lleva el mismo tinte es una malla.
##
## Sólo funde piezas hijas directas del esqueleto, sin transformación propia, con un único
## surface, sin blend shapes y sin `material_overlay`. Las mallas fundidas se guardan en
## caché (débil): vestir otra vez lo mismo, o los retratos y vistas previas del héroe,
## reutilizan la misma malla.

## Nivel de detalle de las prendas fundidas: 0,3 acepta unos 3 px de error. En el juego
## el héroe pasa de ~15 000 a ~8 600 triángulos dibujados (con el contorno) sin cambio
## visible a su tamaño; en retratos y vistas previas, de cerca, sigue entero.
const LOD_BIAS := 0.3

static var _cache: Dictionary = {}
static var _stores := 0


## Devuelve las mallas que quedan (fundidas y sueltas) en el orden de `meshes`. Las piezas
## fundidas se liberan; la nueva malla lleva en la meta `parts` los nombres que reúne.
static func merge(meshes: Array[MeshInstance3D]) -> Array[MeshInstance3D]:
	var groups: Dictionary = {}
	var order: Array = []
	var result: Array[MeshInstance3D] = []
	for part in meshes:
		if not _mergeable(part):
			result.append(part)
			continue
		var key := "%d|%d|%d" % [part.get_parent().get_instance_id(), _material(part).get_instance_id(), _bones_per_vertex(part.mesh)]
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


## Nombres de las prendas que forman una malla (la suya si no está fundida).
static func part_names(mesh: MeshInstance3D) -> PackedStringArray:
	return mesh.get_meta(&"parts", PackedStringArray([String(mesh.name)]))


static func cached_count() -> int:
	return _cache.size()


static func _mergeable(part: MeshInstance3D) -> bool:
	return part.get_parent() is Skeleton3D and part.skin != null and part.mesh is ArrayMesh \
		and part.mesh.get_surface_count() == 1 and part.mesh.get_blend_shape_count() == 0 \
		and part.material_overlay == null and part.transform.is_equal_approx(Transform3D.IDENTITY) \
		and part.get_child_count() == 0 and part.visible and _material(part) != null \
		and _bones_per_vertex(part.mesh) > 0


static func _material(part: MeshInstance3D) -> Material:
	return part.material_override if part.material_override else part.get_active_material(0)


static func _bones_per_vertex(mesh: Mesh) -> int:
	var format := (mesh as ArrayMesh).surface_get_format(0)
	if format & Mesh.ARRAY_FORMAT_BONES == 0:
		return 0
	return 8 if format & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS else 4


static func _fuse(parts: Array) -> MeshInstance3D:
	var first: MeshInstance3D = parts[0]
	var signature: Array = []
	var names := PackedStringArray()
	for part: MeshInstance3D in parts:
		signature.append(part.mesh.get_instance_id())
		signature.append(part.skin.get_instance_id())
		names.append(String(part.name))
	var cache_key := hash(signature)
	var held: Array = _cache.get(cache_key, [])
	var mesh: ArrayMesh = (held[0] as WeakRef).get_ref() if held.size() == 2 else null
	var skin: Skin = (held[1] as WeakRef).get_ref() if held.size() == 2 else null
	if mesh == null or skin == null:
		var built := _build(parts)
		mesh = built[0]
		skin = built[1]
		_cache[cache_key] = [weakref(mesh), weakref(skin)]
		_stores += 1
		if _stores % 64 == 0:
			_prune()
	var fused := MeshInstance3D.new()
	fused.name = "Outfit_" + names[0]
	fused.mesh = mesh
	fused.skin = skin
	fused.lod_bias = LOD_BIAS
	fused.set_surface_override_material(0, _material(first))
	fused.cast_shadow = first.cast_shadow
	fused.layers = first.layers
	fused.set_meta(&"parts", names)
	var skeleton := first.get_parent() as Skeleton3D
	skeleton.add_child(fused)
	fused.skeleton = NodePath("..")
	for part: MeshInstance3D in parts:
		skeleton.remove_child(part)
		part.free()
	return fused


## Une los arrays de las piezas y una piel con cada (hueso, pose) una sola vez.
static func _build(parts: Array) -> Array:
	var skin := Skin.new()
	var binds: Dictionary = {}
	var per_vertex := _bones_per_vertex((parts[0] as MeshInstance3D).mesh)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var all_tangents := true
	var any_color := false
	for part: MeshInstance3D in parts:
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if arrays[Mesh.ARRAY_TANGENT] == null or (arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size() != count * 4:
			all_tangents = false
		if arrays[Mesh.ARRAY_COLOR] != null and (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).size() == count:
			any_color = true
	for part: MeshInstance3D in parts:
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var part_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var count := part_vertices.size()
		var base := vertices.size()
		# Índices de la piel de esta pieza → índices de la piel común.
		var remap := PackedInt32Array()
		for bind in part.skin.get_bind_count():
			var pose := part.skin.get_bind_pose(bind)
			var bind_name := part.skin.get_bind_name(bind)
			var bone := part.skin.get_bind_bone(bind)
			var key := "%s|%d|%s" % [bind_name, bone, pose]
			if not binds.has(key):
				binds[key] = skin.get_bind_count()
				if bind_name != &"":
					skin.add_named_bind(bind_name, pose)
				else:
					skin.add_bind(bone, pose)
			remap.append(binds[key])
		vertices.append_array(part_vertices)
		var part_normals: Variant = arrays[Mesh.ARRAY_NORMAL]
		if part_normals != null and (part_normals as PackedVector3Array).size() == count:
			normals.append_array(part_normals)
		else:
			for i in count:
				normals.append(Vector3.UP)
		var part_uvs: Variant = arrays[Mesh.ARRAY_TEX_UV]
		if part_uvs != null and (part_uvs as PackedVector2Array).size() == count:
			uvs.append_array(part_uvs)
		else:
			for i in count:
				uvs.append(Vector2.ZERO)
		if all_tangents:
			tangents.append_array(arrays[Mesh.ARRAY_TANGENT])
		if any_color:
			var part_colors: Variant = arrays[Mesh.ARRAY_COLOR]
			if part_colors != null and (part_colors as PackedColorArray).size() == count:
				colors.append_array(part_colors)
			else:
				for i in count:
					colors.append(Color.WHITE)
		var part_bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var part_weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for i in count * per_vertex:
			var old := part_bones[i]
			bones.append(remap[old] if old >= 0 and old < remap.size() else 0)
		weights.append_array(part_weights)
		var part_indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if part_indices != null and not (part_indices as PackedInt32Array).is_empty():
			for index: int in part_indices:
				indices.append(base + index)
		else:
			for i in count:
				indices.append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	if all_tangents:
		arrays[Mesh.ARRAY_TANGENT] = tangents
	if any_color:
		arrays[Mesh.ARRAY_COLOR] = colors
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per_vertex == 8 else 0
	return [_with_lods(arrays, flags), skin]


## v1.0: las prendas KayKit se importan con niveles de detalle, pero al fundirlas con sus
## arrays se perdían y el héroe se dibujaba siempre entero (~9 000 triángulos, el doble
## con el contorno) aunque en pantalla mida 100 px. Se vuelven a generar sobre la malla
## fundida: Godot elige el nivel por el error en píxeles (un píxel por defecto), así que
## de cerca (retratos, vistas previas) se ve la malla completa y en el juego, la ligera.
static func _with_lods(arrays: Array, flags: int) -> ArrayMesh:
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", flags)
	importer.generate_lods(25.0, 60.0, [])
	var mesh := importer.get_mesh()
	if mesh == null or mesh.get_surface_count() == 0:
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh


static func _prune() -> void:
	for key: int in _cache.keys():
		var held: Array = _cache[key]
		if (held[0] as WeakRef).get_ref() == null:
			_cache.erase(key)
