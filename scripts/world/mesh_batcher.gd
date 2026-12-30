class_name MeshBatcher
extends RefCounted
## Agrupa instancias de la misma malla+material en un MultiMeshInstance3D.
## Cientos de piezas de decorado cuestan unas pocas llamadas de dibujo.
##
## Con `cell_size` > 0 (v0.52.0) los lotes grandes (más de `split_min` piezas: hierba,
## copas, troncos…) se parten en celdas de ese lado: cada MultiMesh tiene la caja de su
## celda y la cámara deja de dibujar las que no ve (un lote para todo el mapa se dibujaba
## siempre entero). Los pequeños siguen en uno: partirlos sólo sumaba llamadas de dibujo.

var cell_size := 0.0
var split_min := 24
## Para escenarios pequeños (el templo, v0.57.1): los lotes partidos no proyectan sombra
## cada celda por su cuenta, sino un único lote «sólo sombra» con todas las piezas. La
## sombra cuesta una llamada por malla en lugar de una por celda. En el bosque no: la
## sombra dibujaría el mapa entero.
var shadow_whole := false
## v1.0: los lotes pequeños (no partidos) de decorado quieto se funden en una malla por
## celda de este lado (0 = no). Antes era un MultiMesh por malla para todo el mapa: rocas,
## losas y setas de la cascada sumaban ~20 llamadas aunque sólo asomara una pieza. Sólo
## materiales toon de color de vértice sin viento; la dirección del contorno de cada pieza
## va en CUSTOM0 (outline.gdshader `use_custom`).
var bake_cell := 0.0
## v1.0.1: con `bake_cell`, también se funden los trozos de un lote partido que se queden en
## esta cantidad de piezas o menos (0 = no). En la Plaza, un lote de 30 rocas partido en
## celdas eran 10 mallas de 3.
var bake_split := 0
## v1.0: las sombras del decorado toon (quieto o con viento) van en una malla «sólo sombra»
## por celda de este lado (0 = no). Cada malla de cada celda proyectaba la suya: en una
## pelea del bosque, 8 de las 31 llamadas de sombra. La sombra no se mece (el vaivén es de
## centímetros).
var shadow_cell := 0.0
## Se llama con cada copia de material que crea la fusión, para que quien lleve los
## materiales del decorado (la Penumbra del bosque: ClearingBuilder._dim) la apunte también.
var material_added: Callable
## v1.0.2: lo que hay que subir una pieza según dónde cae (las mesetas del bosque). Recibe
## el origen de la pieza y devuelve los metros.
var lift: Callable
var _batches: Dictionary = {}
## Datos de cada malla mientras dura `commit` (v1.0.1): pedirlos a la tarjeta gráfica por cada
## pieza, y no por cada malla, era casi todo lo que tardaba en fundir.
var _mesh_arrays: Dictionary = {}
## Material de origen → su copia con el contorno por CUSTOM0.
static var _baked_materials: Dictionary = {}


func add(mesh: Mesh, material: Material, xform: Transform3D, color: Color = Color.WHITE, cast_shadow: bool = true) -> void:
	if lift.is_valid():
		xform.origin.y += lift.call(xform.origin)
	var key := "%d|%d|%s" % [mesh.get_instance_id(), material.get_instance_id(), cast_shadow]
	if not _batches.has(key):
		_batches[key] = {"mesh": mesh, "material": material, "shadow": cast_shadow, "xforms": [], "colors": []}
	_batches[key]["xforms"].append(xform)
	_batches[key]["colors"].append(color)


func commit(parent: Node3D) -> void:
	var bakes := {}
	var proxies := {}
	for key: String in _batches:
		var batch: Dictionary = _batches[key]
		var xforms: Array = batch["xforms"]
		if shadow_cell > 0.0 and batch["shadow"] and _proxyable(batch):
			for xform: Transform3D in xforms:
				var cell := Vector2i(floori(xform.origin.x / shadow_cell), floori(xform.origin.z / shadow_cell))
				if not proxies.has(cell):
					proxies[cell] = []
				proxies[cell].append([batch["mesh"], xform])
			batch["shadow"] = false
		if cell_size <= 0.0 or xforms.size() <= split_min:
			if bake_cell > 0.0 and _bakeable(batch):
				_queue_bake(bakes, batch)
			else:
				_emit(parent, batch, xforms, batch["colors"])
			continue
		var cells := {}
		for i in xforms.size():
			var origin: Vector3 = (xforms[i] as Transform3D).origin
			var cell := Vector2i(floori(origin.x / cell_size), floori(origin.z / cell_size))
			if not cells.has(cell):
				cells[cell] = [[], []]
			cells[cell][0].append(xforms[i])
			cells[cell][1].append(batch["colors"][i])
		var whole_shadow: bool = shadow_whole and batch["shadow"]
		for cell: Vector2i in cells:
			if bake_cell > 0.0 and (cells[cell][0] as Array).size() <= bake_split and _bakeable(batch):
				_queue_bake(bakes, {"mesh": batch["mesh"], "material": batch["material"], "shadow": batch["shadow"] and not whole_shadow, "xforms": cells[cell][0], "colors": cells[cell][1]})
				continue
			_emit(parent, batch, cells[cell][0], cells[cell][1], GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if whole_shadow else -1)
		if whole_shadow:
			_emit(parent, batch, xforms, batch["colors"], GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	for key: String in bakes:
		_emit_baked(parent, bakes[key])
	for cell: Vector2i in proxies:
		_emit_shadow(parent, proxies[cell])
	_batches.clear()
	_mesh_arrays.clear()


static var _shadow_mat: StandardMaterial3D


## Material de las mallas «sólo sombra» (MeshBatcher y ForestDecor), compartido. Por las
## dos caras: al unir piezas en espejo (escala negativa) sus caras quedan del revés. Se
## crea la primera vez en el hilo principal.
static func shadow_material() -> StandardMaterial3D:
	if _shadow_mat == null:
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _shadow_mat


## Sólo materiales toon opacos: su sombra es la de la malla tal cual.
static func _proxyable(batch: Dictionary) -> bool:
	var material := batch["material"] as ShaderMaterial
	return material != null and material.shader == ToonMaterials.TOON_SHADER and batch["mesh"] is Mesh


## Una malla sólo de sombra con todas las piezas de la celda: cada pieza es su lista de
## triángulos sin índices (`triangle_soup`) transformada de una vez, todo en C++. Vértice a
## vértice en GDScript costaba unos 0,3 s al cargar el bosque.
func _emit_shadow(parent: Node3D, parts: Array) -> void:
	var vertices := PackedVector3Array()
	for part: Array in parts:
		vertices.append_array((part[1] as Transform3D) * cached_soup(part[0]))
	parent.add_child(shadow_proxy(vertices))


static var _soups: Dictionary = {}

## `triangle_soup` con caché (sólo en el hilo principal).
static func cached_soup(mesh: Mesh) -> PackedVector3Array:
	var id := mesh.get_instance_id()
	if not _soups.has(id):
		_soups[id] = triangle_soup(mesh)
	return _soups[id]


## Los triángulos de una malla (todas sus superficies) como lista de vértices sin índices,
## tres por triángulo.
static func triangle_soup(mesh: Mesh) -> PackedVector3Array:
	var soup := PackedVector3Array()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if indices == null or (indices as PackedInt32Array).is_empty():
			soup.append_array(vertices)
			continue
		for index in indices as PackedInt32Array:
			soup.append(vertices[index])
	return soup


## La malla «sólo sombra» con estos triángulos (tres vértices cada uno).
static func shadow_proxy(vertices: PackedVector3Array) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	if not vertices.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.name = "ShadowProxy"
	instance.mesh = mesh
	instance.material_override = shadow_material()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return instance


static func _bakeable(batch: Dictionary) -> bool:
	var material := batch["material"] as ShaderMaterial
	if material == null or material.shader != ToonMaterials.TOON_SHADER:
		return false
	if not material.get_shader_parameter(&"use_vertex_color"):
		return false
	var sway: Variant = material.get_shader_parameter(&"sway")
	if sway != null and float(sway) > 0.0:
		return false
	var mesh := batch["mesh"] as Mesh
	return mesh != null and mesh.get_surface_count() == 1


func _queue_bake(bakes: Dictionary, batch: Dictionary) -> void:
	var xforms: Array = batch["xforms"]
	for i in xforms.size():
		var origin: Vector3 = (xforms[i] as Transform3D).origin
		var cell := Vector2i(floori(origin.x / bake_cell), floori(origin.z / bake_cell))
		var key := "%d|%s|%s" % [batch["material"].get_instance_id(), batch["shadow"], cell]
		if not bakes.has(key):
			bakes[key] = {"material": batch["material"], "shadow": batch["shadow"], "parts": []}
		bakes[key]["parts"].append([batch["mesh"], xforms[i], batch["colors"][i]])


func _arrays_of(mesh: Mesh) -> Array:
	var id := mesh.get_instance_id()
	if not _mesh_arrays.has(id):
		_mesh_arrays[id] = mesh.surface_get_arrays(0)
	return _mesh_arrays[id]


## Una malla con todas las piezas de la celda: posición, normal y contorno girados por su
## transformación y el color de la instancia multiplicado por el de sus vértices.
func _emit_baked(parent: Node3D, bake: Dictionary) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var directions := PackedFloat32Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part: Array in bake["parts"]:
		var arrays := _arrays_of(part[0])
		var xform: Transform3D = part[1]
		var tint: Color = part[2]
		var normal_basis := xform.basis.inverse().transposed()
		var flip := xform.basis.determinant() < 0.0
		var base := vertices.size()
		var part_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var count := part_vertices.size()
		var part_normals: Variant = arrays[Mesh.ARRAY_NORMAL]
		var has_normals := part_normals != null and (part_normals as PackedVector3Array).size() == count
		var part_colors: Variant = arrays[Mesh.ARRAY_COLOR]
		var has_colors := part_colors != null and (part_colors as PackedColorArray).size() == count
		for i in count:
			vertices.append(xform * part_vertices[i])
			normals.append((normal_basis * (part_normals as PackedVector3Array)[i]).normalized() if has_normals else Vector3.UP)
			colors.append(((part_colors as PackedColorArray)[i] if has_colors else Color.WHITE) * tint)
		ModelMerger.append_outline_directions(directions, arrays, xform.basis, false)
		var part_indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if part_indices == null or (part_indices as PackedInt32Array).is_empty():
			part_indices = PackedInt32Array(range(count))
		var tris: PackedInt32Array = part_indices
		for t in range(0, tris.size(), 3):
			indices.append(base + tris[t])
			indices.append(base + tris[t + 2] if flip else base + tris[t + 1])
			indices.append(base + tris[t + 1] if flip else base + tris[t + 2])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = vertices
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_CUSTOM0] = directions
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_INDEX] = indices
	var instance := MeshInstance3D.new()
	instance.name = "Baked"
	# Con niveles de detalle, como los MultiMesh (MeshLod): CUSTOM0 se conserva al generarlos.
	var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, null, "", flags)
	importer.generate_lods(25.0, 60.0, [])
	var mesh := importer.get_mesh()
	if mesh == null or mesh.get_surface_count() == 0:
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, flags)
	instance.mesh = mesh
	instance.material_override = _baked_material(bake["material"])
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bake["shadow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


## La copia del material con el contorno por CUSTOM0 (y en la lista del hueco para el
## héroe si el original lo estaba: todo el decorado con contorno lo está).
func _baked_material(source: ShaderMaterial) -> ShaderMaterial:
	if source.next_pass == null:
		return source
	var held: WeakRef = _baked_materials.get(source.get_instance_id())
	var cached: ShaderMaterial = held.get_ref() if held else null
	if cached:
		return cached
	var copy := source.duplicate() as ShaderMaterial
	var line := (source.next_pass as ShaderMaterial).duplicate() as ShaderMaterial
	line.set_shader_parameter(&"use_custom", true)
	copy.next_pass = line
	ToonMaterials.track_cutaway(copy)
	ModelMerger.drop_dead(_baked_materials)
	_baked_materials[source.get_instance_id()] = weakref(copy)
	if material_added.is_valid():
		material_added.call(copy)
	return copy


## `shadow`: -1 sigue al lote; si no, un `ShadowCastingSetting`.
func _emit(parent: Node3D, batch: Dictionary, xforms: Array, colors: Array, shadow: int = -1) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	# v1.0: con niveles de detalle (MeshLod): desde la cámara del juego no se nota.
	multimesh.mesh = MeshLod.of(batch["mesh"])
	multimesh.instance_count = xforms.size()
	for i in xforms.size():
		multimesh.set_instance_transform(i, xforms[i])
		multimesh.set_instance_color(i, colors[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = batch["material"]
	if shadow >= 0:
		instance.cast_shadow = shadow as GeometryInstance3D.ShadowCastingSetting
	else:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if batch["shadow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
