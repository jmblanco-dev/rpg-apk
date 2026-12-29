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


## v1.0: clave de una malla para las cachés. Las primitivas (esferas, cápsulas…) se crean
## nuevas en cada enemigo, así que con su id la caché no acertaba nunca y cada aparición
## volvía a fundir (y no se podían guardar niveles de detalle). Dos primitivas con los
## mismos parámetros dan la misma clave; cualquier otra malla, su id.
static func mesh_key(mesh: Mesh) -> int:
	if not mesh is PrimitiveMesh:
		return mesh.get_instance_id()
	var values: Array = [mesh.get_class()]
	for property: Dictionary in mesh.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_STORAGE and not str(property["name"]).begins_with("resource_") and property["name"] != "script":
			values.append(mesh.get(property["name"]))
	return hash(values)


## Quita las entradas cuya malla ya nadie usa.
static func _prune() -> void:
	for cache: Dictionary in [_cache, _skin_cache]:
		for key: int in cache.keys():
			if (cache[key] as WeakRef).get_ref() == null:
				cache.erase(key)


## Malla con niveles de detalle (como SkinMerger._with_lods).
static func with_lods(arrays: Array, flags: int = 0) -> ArrayMesh:
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", flags)
	importer.generate_lods(25.0, 60.0, [])
	var mesh := importer.get_mesh()
	if mesh == null or mesh.get_surface_count() == 0:
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh


static func cached_count() -> int:
	return _cache.size()


static func _mergeable(part: MeshInstance3D) -> bool:
	return part.get_parent() != null and part.get_child_count() == 0 and part.material_overlay == null \
		and part.material_override != null and part.mesh != null and part.mesh.get_surface_count() == 1 and part.visible


static func _fuse(parts: Array, by_color: bool = false) -> MeshInstance3D:
	var first: MeshInstance3D = parts[0]
	var lods := in_enemy(first)
	var signature: Array = [by_color, lods]
	for part: MeshInstance3D in parts:
		signature.append(mesh_key(part.mesh))
		signature.append(part.transform)
		if by_color:
			signature.append(part.material_override.get_shader_parameter(&"albedo"))
	var cache_key := hash(signature)
	var held: WeakRef = _cache.get(cache_key)
	var mesh: ArrayMesh = held.get_ref() if held else null
	if mesh == null:
		mesh = _build(parts, by_color, lods)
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
	if lods:
		fused.lod_bias = LOD_BIAS
	var parent := first.get_parent()
	parent.add_child(fused)
	for part: MeshInstance3D in parts:
		parent.remove_child(part)
		part.free()
	return fused


static func _build(parts: Array, by_color: bool = false, lods: bool = false) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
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
		append_outline_directions(tangents, arrays, xform.basis)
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
	out[Mesh.ARRAY_TANGENT] = tangents
	out[Mesh.ARRAY_TEX_UV] = uvs
	if any_color:
		out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_INDEX] = indices
	if lods:
		return with_lods(out)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh


## Dirección del contorno de cada vértice, en la tangente (ToonMaterials.tangent_outline):
## la que usaba la pieza suelta (su posición local, o la normal en el centro), girada a donde
## queda la pieza. Si la malla ya viene fundida, la suya.
## `use_given = false`: no mira la tangente de la malla (las primitivas traen la suya, que no
## es una dirección de contorno).
static func append_outline_directions(tangents: PackedFloat32Array, arrays: Array, basis: Basis, use_given: bool = true) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
	var given: Variant = arrays[Mesh.ARRAY_TANGENT]
	var has_given := use_given and given != null and (given as PackedFloat32Array).size() == vertices.size() * 4
	var has_normals := normals != null and (normals as PackedVector3Array).size() == vertices.size()
	for i in vertices.size():
		var direction: Vector3
		if has_given:
			var packed: PackedFloat32Array = given
			direction = Vector3(packed[i * 4], packed[i * 4 + 1], packed[i * 4 + 2])
		elif vertices[i].length_squared() > 1e-8:
			direction = vertices[i].normalized()
		else:
			direction = (normals as PackedVector3Array)[i] if has_normals else Vector3.UP
		direction = basis * direction
		if direction.length_squared() < 1e-10:
			direction = Vector3.UP
		direction = direction.normalized()
		tangents.append_array([direction.x, direction.y, direction.z, 1.0])


# --- Piezas de varios pivotes, con esqueleto (v0.99.1) -----------------------------------

## Mueve cada hueso con su pivote: la animación del modelo no cambia.
class RigDriver extends Node:
	var skeleton: Skeleton3D
	var model: Node3D
	var pivots: Array[Node3D] = []

	func _ready() -> void:
		# Después de los animadores (que mueven los pivotes en su _process).
		process_priority = 100

	func _process(_delta: float) -> void:
		for i in pivots.size():
			var pivot := pivots[i]
			if not is_instance_valid(pivot):
				continue
			var pose := ModelMerger.relative(pivot, model)
			if not pivot.visible:
				pose.basis = Basis.from_scale(Vector3.ONE * 0.0001)
			skeleton.set_bone_pose(i, pose)


## Las piezas toon lisas (o ya fundidas por color) que cuelgan de pivotes distintos se funden
## en una malla con esqueleto: un hueso por pivote, que lo sigue en cada fotograma. Patas,
## brazos y articulaciones dejan de ser una llamada de dibujo (y otra de contorno) cada una.
## Llamar después de `merge(..., true)`. Lo que el modelo cambie luego por pieza (color,
## visibilidad de una pieza suelta…) va en `keep`.
static func rig(model: Node3D, meshes: Array[MeshInstance3D], keep: Array = []) -> Array[MeshInstance3D]:
	var groups: Dictionary = {}
	var order: Array = []
	var result: Array[MeshInstance3D] = []
	for part in meshes:
		var key := _rig_key(part, model)
		if key == "" or part in keep:
			result.append(part)
			continue
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		groups[key].append(part)
	var skeleton: Skeleton3D = null
	var driver: RigDriver = null
	for key: String in order:
		var parts: Array = groups[key]
		var pivots: Dictionary = {}
		for part: MeshInstance3D in parts:
			pivots[part.get_parent()] = true
		if pivots.size() < 2:
			for part: MeshInstance3D in parts:
				result.append(part)
			continue
		if skeleton == null:
			skeleton = Skeleton3D.new()
			skeleton.name = "RigSkin"
			model.add_child(skeleton)
			driver = RigDriver.new()
			driver.name = "RigDriver"
			driver.skeleton = skeleton
			driver.model = model
			model.add_child(driver)
		result.append(_skin(model, skeleton, driver, parts))
	if model.get_parent() is Enemy:
		for part in result:
			_lod_primitive(part)
	return result


## v1.0: en los enemigos, las piezas que quedan sueltas (el cuerpo del limo, que brilla
## aparte; piezas únicas en su pivote) también llevan niveles de detalle. Las primitivas
## se cambian por una malla igual con niveles (en caché por sus parámetros: la primera
## aparición de cada enemigo la calcula). Las fundidas los llevan desde `_fuse`.
static var _primitive_cache: Dictionary = {}


static func _lod_primitive(part: MeshInstance3D) -> void:
	if not part.mesh is PrimitiveMesh or part.mesh.get_surface_count() != 1:
		return
	var key := mesh_key(part.mesh)
	var cached: ArrayMesh = _primitive_cache.get(key)
	if cached == null:
		cached = with_lods(part.mesh.surface_get_arrays(0))
		_primitive_cache[key] = cached
	part.mesh = cached
	part.lod_bias = LOD_BIAS


## ¿Es pieza de un enemigo? (Model cuelga del nodo Enemy.)
static func in_enemy(node: Node) -> bool:
	var current := node.get_parent()
	while current:
		if current is Enemy:
			return true
		current = current.get_parent()
	return false


## Clave de grupo para `rig`, o "" si la pieza no vale.
static func _rig_key(part: MeshInstance3D, model: Node3D) -> String:
	if not _mergeable(part) or not model.is_ancestor_of(part):
		return ""
	var material := part.material_override as ShaderMaterial
	if material == null or material.shader != ToonMaterials.TOON_SHADER:
		return ""
	var tail := "|%d|%d" % [part.cast_shadow, part.layers]
	var plain := _plain_toon(material)
	if plain != "":
		return plain + tail
	# Ya fundida por color (toon_vertex): mismo tramo de borde, brillo y contorno.
	if not material.get_shader_parameter(&"use_vertex_color") or material.get_shader_parameter(&"emission") != null:
		return ""
	if material.next_pass and material.next_pass != ToonMaterials.tangent_outline(ToonMaterials.CHARACTER_OUTLINE):
		return ""
	var gloss: Variant = material.get_shader_parameter(&"gloss")
	var rim_band := floori(float(material.get_shader_parameter(&"rim")) * 5.0 + 0.001)
	return "%d|%.2f|%s" % [rim_band, gloss if gloss != null else 0.0, "char" if material.next_pass else "none"] + tail


## Transformación de `node` en el espacio de `model` (su antepasado).
static func relative(node: Node3D, model: Node3D) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var current: Node = node
	while current and current != model:
		xform = (current as Node3D).transform * xform
		current = current.get_parent()
	return xform


## v1.0: las mallas con esqueleto también se guardan (por referencia débil) y llevan
## niveles de detalle: la primera aparición de cada enemigo los calcula y las demás la
## comparten. LOD_BIAS como el del héroe (SkinMerger): desde la cámara del juego no se
## nota y dibuja bastante menos.
const LOD_BIAS := 0.3
static var _skin_cache: Dictionary = {}


static func _skin(model: Node3D, skeleton: Skeleton3D, driver: RigDriver, parts: Array) -> MeshInstance3D:
	# Los huesos se asignan en el mismo orden que abajo: así la firma sabe cuál toca a cada pieza.
	var signature: Array = []
	var planned: Array = driver.pivots.duplicate()
	for part: MeshInstance3D in parts:
		var pivot := part.get_parent() as Node3D
		var bone := planned.find(pivot)
		if bone == -1:
			bone = planned.size()
			planned.append(pivot)
		var material := part.material_override as ShaderMaterial
		signature.append_array([mesh_key(part.mesh), relative(part, model), bone, material.get_shader_parameter(&"rim"),
			Color.WHITE if material.get_shader_parameter(&"use_vertex_color") else material.get_shader_parameter(&"albedo")])
	var cache_key := hash(signature)
	var held: WeakRef = _skin_cache.get(cache_key)
	var cached: ArrayMesh = held.get_ref() if held else null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var rim := 0.0
	for part: MeshInstance3D in parts:
		var pivot := part.get_parent() as Node3D
		var bone := driver.pivots.find(pivot)
		if bone == -1:
			bone = skeleton.add_bone("p%d" % driver.pivots.size())
			driver.pivots.append(pivot)
			skeleton.set_bone_pose(bone, relative(pivot, model))
		var material := part.material_override as ShaderMaterial
		rim += float(material.get_shader_parameter(&"rim"))
		var tint := Color.WHITE
		if not material.get_shader_parameter(&"use_vertex_color"):
			tint = material.get_shader_parameter(&"albedo")
		if cached:
			continue
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var xform := relative(part, model)
		var normal_basis := xform.basis.inverse().transposed()
		var flip := xform.basis.determinant() < 0.0
		var base := vertices.size()
		var part_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var part_normals: Variant = arrays[Mesh.ARRAY_NORMAL]
		var part_colors: Variant = arrays[Mesh.ARRAY_COLOR]
		var count := part_vertices.size()
		var has_normals := part_normals != null and (part_normals as PackedVector3Array).size() == count
		var has_colors := part_colors != null and (part_colors as PackedColorArray).size() == count
		for i in count:
			vertices.append(xform * part_vertices[i])
			normals.append((normal_basis * (part_normals as PackedVector3Array)[i]).normalized() if has_normals else Vector3.UP)
			colors.append(tint * ((part_colors as PackedColorArray)[i] if has_colors else Color.WHITE))
			bones.append_array([bone, 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])
		append_outline_directions(tangents, arrays, xform.basis)
		var part_indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if part_indices == null or (part_indices as PackedInt32Array).is_empty():
			part_indices = PackedInt32Array(range(count))
		var tris: PackedInt32Array = part_indices
		for t in range(0, tris.size(), 3):
			indices.append(base + tris[t])
			indices.append(base + tris[t + (2 if flip else 1)])
			indices.append(base + tris[t + (1 if flip else 2)])
	# Las binds deben cubrir todos los huesos (también los de otros grupos ya creados).
	var full := Skin.new()
	for bone in driver.pivots.size():
		full.add_bind(bone, relative(driver.pivots[bone], model).affine_inverse())
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = vertices
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TANGENT] = tangents
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := cached
	if mesh == null:
		mesh = with_lods(out)
		# v1.0: la malla con esqueleto guarda las piezas de las que sale. Si no, las fundidas
		# morían al montarla (sólo las tenía la caché, con WeakRef), el siguiente enemigo igual
		# no las encontraba y volvía a fundir y a montar la piel: 20–27 ms por lobo o espectro.
		mesh.set_meta(&"sources", parts.map(func(part: MeshInstance3D) -> Mesh: return part.mesh))
		_skin_cache[cache_key] = weakref(mesh)
		_stores += 1
		if _stores % 256 == 0:
			_prune()
	var first: MeshInstance3D = parts[0]
	var source := first.material_override as ShaderMaterial
	var gloss: Variant = source.get_shader_parameter(&"gloss")
	var fused := MeshInstance3D.new()
	fused.name = "Rigged"
	fused.mesh = mesh
	fused.skin = full
	fused.lod_bias = LOD_BIAS
	fused.material_override = ToonMaterials.toon_vertex(snappedf(rim / parts.size(), 0.05), source.next_pass != null, gloss if gloss != null else 0.0)
	fused.cast_shadow = first.cast_shadow
	fused.layers = first.layers
	skeleton.add_child(fused)
	# v1.0.1: hay que decirle cuál es su esqueleto. En Godot 4.7 viene vacío, y sin él la malla
	# se dibuja en su postura inicial: los enemigos no movían patas, brazos ni cabeza.
	fused.skeleton = NodePath("..")
	for part: MeshInstance3D in parts:
		part.get_parent().remove_child(part)
		part.free()
	return fused


# --- Modelo entero en una malla (v1.0.1) ---------------------------------------------------

## Funde todas las piezas opacas del modelo en una sola malla, aunque cada una tenga otro
## color, borde de luz, brillo, emisión o contorno: esos valores van en el vértice
## (ToonMaterials.toon_pieces). Los pivotes se siguen moviendo igual (un hueso cada uno, como
## `rig`; con un solo pivote, sin esqueleto). Lo que no se sepa pasar al vértice queda suelto.
## Se llama con las piezas recién hechas, en lugar de `merge` y `rig`.
static func whole(model: Node3D, meshes: Array[MeshInstance3D]) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var parts: Array[MeshInstance3D] = []
	var looks: Array = []
	var pivots: Array[Node3D] = []
	var signature: Array = ["whole"]
	for part in meshes:
		var look := _piece_look(part.material_override)
		if look.is_empty() or not _mergeable(part) or not model.is_ancestor_of(part) \
				or part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or part.layers != 1:
			result.append(part)
			continue
		var pivot := part.get_parent() as Node3D
		if pivot not in pivots:
			pivots.append(pivot)
		parts.append(part)
		looks.append(look)
	if parts.size() < 2:
		return meshes
	var single := pivots.size() == 1
	var root: Node3D = pivots[0] if single else model
	for i in parts.size():
		signature.append_array([mesh_key(parts[i].mesh), relative(parts[i], root), pivots.find(parts[i].get_parent()), looks[i]])
	var key := hash(signature)
	var held: WeakRef = _skin_cache.get(key)
	var mesh: ArrayMesh = held.get_ref() if held else null
	if mesh == null:
		mesh = _build_whole(root, parts, looks, pivots, single)
		_skin_cache[key] = weakref(mesh)
		_stores += 1
		if _stores % 256 == 0:
			_prune()
	var fused := MeshInstance3D.new()
	fused.name = "Whole"
	fused.mesh = mesh
	fused.lod_bias = LOD_BIAS
	fused.material_override = ToonMaterials.toon_pieces()
	fused.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if single:
		root.add_child(fused)
	else:
		var skeleton := Skeleton3D.new()
		skeleton.name = "RigSkin"
		model.add_child(skeleton)
		var driver := RigDriver.new()
		driver.name = "RigDriver"
		driver.skeleton = skeleton
		driver.model = model
		driver.pivots = pivots
		var skin := Skin.new()
		for i in pivots.size():
			var pose := relative(pivots[i], model)
			skeleton.add_bone("p%d" % i)
			skeleton.set_bone_pose(i, pose)
			skin.add_bind(i, pose.affine_inverse())
		model.add_child(driver)
		fused.skin = skin
		skeleton.add_child(fused)
		fused.skeleton = NodePath("..")
	for part in parts:
		part.get_parent().remove_child(part)
		part.free()
	result.append(fused)
	return result


## Lo que `toon_pieces` guarda de un material: [color, borde, brillo, emisión, contorno], o
## vacío si no sabe representarlo (textura, tinte, transparencia, emisión de otro color…).
static func _piece_look(material: Material) -> Array:
	var flat := material as StandardMaterial3D
	if flat:
		if flat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED or flat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or flat.albedo_texture or flat.next_pass:
			return []
		return [flat.albedo_color, 0.0, 0.0, -1.0, false]
	var toon := material as ShaderMaterial
	if toon == null or toon.shader != ToonMaterials.TOON_SHADER:
		return []
	for parameter: StringName in [&"use_texture", &"use_vertex_color", &"dye"]:
		if toon.get_shader_parameter(parameter):
			return []
	if toon.next_pass and toon.next_pass != ToonMaterials.outline(ToonMaterials.CHARACTER_OUTLINE):
		return []
	var albedo: Color = toon.get_shader_parameter(&"albedo")
	var emission: Variant = toon.get_shader_parameter(&"emission")
	if emission != null and emission != albedo:
		return []
	var energy: float = toon.get_shader_parameter(&"emission_energy") if emission != null else 0.0
	return [albedo, float(toon.get_shader_parameter(&"rim")), float(toon.get_shader_parameter(&"gloss")), energy, toon.next_pass != null]


static func _build_whole(root: Node3D, parts: Array[MeshInstance3D], looks: Array, pivots: Array[Node3D], single: bool) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var directions := PackedFloat32Array()
	var colors := PackedColorArray()
	var light := PackedVector2Array()
	var extra := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for p in parts.size():
		var look: Array = looks[p]
		var arrays: Array = parts[p].mesh.surface_get_arrays(0)
		var xform := relative(parts[p], root)
		var normal_basis := xform.basis.inverse().transposed()
		var flip := xform.basis.determinant() < 0.0
		var base := vertices.size()
		var bone := pivots.find(parts[p].get_parent())
		var part_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var part_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in part_vertices.size():
			vertices.append(xform * part_vertices[i])
			normals.append((normal_basis * part_normals[i]).normalized())
			colors.append(look[0])
			light.append(Vector2(look[1], look[2]))
			extra.append(Vector2(look[3], 1.0 if look[4] else 0.0))
			if not single:
				bones.append_array([bone, 0, 0, 0])
				weights.append_array([1.0, 0.0, 0.0, 0.0])
		append_outline_directions(directions, arrays, xform.basis, false)
		var part_indices: Variant = arrays[Mesh.ARRAY_INDEX]
		var tris: PackedInt32Array = part_indices if part_indices != null else PackedInt32Array()
		if tris.is_empty():
			tris = PackedInt32Array(range(part_vertices.size()))
		for t in range(0, tris.size(), 3):
			indices.append(base + tris[t])
			indices.append(base + tris[t + (2 if flip else 1)])
			indices.append(base + tris[t + (1 if flip else 2)])
	# La dirección del contorno, medida desde la normal y una tangente propia: el esqueleto gira
	# las dos y la dirección va con ellas. En la tangente no puede ir: Godot la endereza para que
	# quede perpendicular a la normal. Y la que traen las primitivas no es la del contorno
	# (`use_given = false`): por tomarla, patas y piezas fundidas casi no tenían contorno.
	var tangents := PackedFloat32Array()
	tangents.resize(directions.size())
	for i in normals.size():
		var normal := normals[i]
		var tangent := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
		var direction := Vector3(directions[i * 4], directions[i * 4 + 1], directions[i * 4 + 2])
		var local := Vector3(direction.dot(normal), direction.dot(tangent), direction.dot(normal.cross(tangent)))
		for k in 3:
			tangents[i * 4 + k] = tangent[k]
			directions[i * 4 + k] = local[k]
		tangents[i * 4 + 3] = 1.0
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = vertices
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TANGENT] = tangents
	out[Mesh.ARRAY_CUSTOM0] = directions
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_TEX_UV] = light
	out[Mesh.ARRAY_TEX_UV2] = extra
	if not single:
		out[Mesh.ARRAY_BONES] = bones
		out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_INDEX] = indices
	return with_lods(out, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
