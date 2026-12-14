class_name HairKit
extends RefCounted
## Rostro, cejas, pelo y barba del héroe como piezas sueltas (v0.48.1).
##
## BUG «creación de personaje» (v0.48.1). Causa: cada cabeza KayKit es UNA malla con
## cara, pelo y barba juntos, así que elegir «cara» era elegir también peinado y barba
## (no se podían combinar), y para ponerle un casco o una capucha se recortaba la malla
## entera por alturas (Wardrobe.hooded_face): se perdían los lados de la cabeza (por la
## abertura del yelmo se veía el hueco) y asomaban mechones cortados del flequillo.
## Solución: las cabezas se parten aquí por el color de su textura y por «islas» (grupos
## de triángulos unidos):
## - Rostro: piel, ojos y pendientes (lo que en la textura es piel o azulado).
## - Cejas: islas pequeñas delante, sobre los ojos. Toman el color del pelo.
## - Barba: islas delante y por debajo de los ojos (bigote, perilla, barba).
## - Pelo: el resto.
## El rostro es fijo por sexo (decisión v0.48.1): el del Caballero para él y el de la
## Pícara para ella. Peinados y barbas salen de las cabezas de las cinco clases y se
## colocan sobre ese rostro (comparten esqueleto y proporciones). Como los rostros no
## traen cuero cabelludo donde su pelo original lo tapaba, debajo va siempre el cráneo
## calvo del Bárbaro: casi a su tamaño con el pelo rapado (es la cabeza que se ve) y,
## bajo un peinado, sólo la nuca y algo encogida (la coronilla y las sienes las tapa el
## pelo; si estuvieran, asomarían a través de los peinados finos).
## Con capucha, yelmo o gorro no hace falta: la prenda tapa la nuca y, si estuviera,
## se vería por las rendijas de la tela.
## Pelo, cejas y barba se pintan de un color liso (HAIR_COLORS) con el sombreado toon.

const SOURCES := {
	&"knight": "res://assets/characters/kaykit/Knight.glb",
	&"barbarian": "res://assets/characters/kaykit/Barbarian.glb",
	&"ranger": "res://assets/characters/kaykit/Ranger.glb",
	&"rogue": "res://assets/characters/kaykit/Rogue.glb",
	&"mage": "res://assets/characters/kaykit/Mage.glb",
}

enum Part { FACE, BROWS, HAIR, BEARD }

## Peinados: id → [cabeza de la que sale, nombre]. Para los dos sexos (decisión v0.48.1).
## «Rapado» no tiene malla: se ve el cráneo.
const HAIRSTYLES := {
	&"shaved": [&"", "Rapado"],
	&"short": [&"knight", "Corto"],
	&"tousled": [&"ranger", "Despeinado"],
	&"ponytail": [&"rogue", "Coleta"],
	&"long": [&"mage", "Largo"],
}
## Barbas: sólo para el héroe masculino (decisión v0.48.1).
const BEARDS := {
	&"none": [&"", "Sin barba"],
	&"full": [&"barbarian", "Completa"],
	&"goatee": [&"ranger", "Perilla"],
}
## Ocho colores naturales (decisión v0.48.1), para el pelo y la barba por separado.
const HAIR_COLORS := {
	&"black": [Color(0.12, 0.11, 0.12), "Negro"],
	&"dark_brown": [Color(0.27, 0.17, 0.12), "Castaño oscuro"],
	&"brown": [Color(0.48, 0.31, 0.19), "Castaño"],
	&"auburn": [Color(0.55, 0.24, 0.16), "Caoba"],
	&"red": [Color(0.82, 0.38, 0.2), "Pelirrojo"],
	&"blond": [Color(0.9, 0.72, 0.44), "Rubio"],
	&"platinum": [Color(0.95, 0.9, 0.78), "Platino"],
	&"grey": [Color(0.66, 0.65, 0.63), "Canoso"],
}
## Rostro de cada sexo.
const FACE_SOURCE := {CharacterProfile.Sex.MALE: &"knight", CharacterProfile.Sex.FEMALE: &"rogue"}

## Cejas: más oscuras que el pelo, para que se lean sobre la piel.
const BROW_DARKEN := 0.18
## El cráneo se encoge hacia su centro: un poco con el pelo rapado y más bajo un peinado.
const SKULL_SHAVED := 0.985
const SKULL_UNDER_HAIR := 0.95
## Bajo un peinado, el cráneo sólo cubre la nuca: detrás y por debajo de esta altura.
const NAPE_TOP := 1.72
## Altura de los ojos en el esqueleto compartido: lo de debajo y delante es barba.
const EYE_LINE := 1.55
## Bajo una máscara sólo queda lo que está por encima de los ojos (y la nuca).
const MASK_LINE := 1.5

## "fuente|parte" → {mesh, skin}.
static var _cache: Dictionary = {}


static func face_source(sex: CharacterProfile.Sex) -> StringName:
	return FACE_SOURCE.get(sex, &"knight")


static func face_scene(sex: CharacterProfile.Sex) -> PackedScene:
	return load(SOURCES[face_source(sex)]) as PackedScene


static func hair_color(id: StringName) -> Color:
	return HAIR_COLORS.get(id, HAIR_COLORS[&"brown"])[0]


static func brow_color(id: StringName) -> Color:
	return hair_color(id).darkened(BROW_DARKEN)


## {mesh, skin} de una parte de la cabeza `source`; vacío si no existe.
static func part(source: StringName, which: Part) -> Dictionary:
	if not SOURCES.has(source):
		return {}
	var key := "%s|%d" % [source, which]
	if not _cache.has(key):
		_split(source)
	return _cache.get(key, {})


## Pelo del peinado (vacío para «Rapado»).
static func hairstyle(id: StringName) -> Dictionary:
	return part(HAIRSTYLES.get(id, HAIRSTYLES[&"short"])[0], Part.HAIR)


static func beard(id: StringName) -> Dictionary:
	return part(BEARDS.get(id, BEARDS[&"none"])[0], Part.BEARD)


## Rostro bajo una máscara: sin boca ni barbilla (lo de delante bajo los ojos).
static func masked_face(source: StringName) -> Dictionary:
	var key := "%s|masked" % source
	if _cache.has(key):
		return _cache[key]
	var face := part(source, Part.FACE)
	var result := {}
	if not face.is_empty():
		result = {"mesh": _filtered(face.mesh, func(center: Vector3) -> bool: return not (center.y < MASK_LINE and center.z > 0.05)), "skin": face.skin}
	_cache[key] = result
	return result


## Cráneo calvo del Bárbaro sin la cara ni las orejas, encogido hacia su centro
## (`shaved`: es la cabeza que se ve; si no, va bajo un peinado).
static func skull(shaved: bool) -> Dictionary:
	var key := "skull|%s" % shaved
	if _cache.has(key):
		return _cache[key]
	var face := part(&"barbarian", Part.FACE)
	var result := {}
	if not face.is_empty():
		var center: Vector3 = (face.mesh as Mesh).get_aabb().get_center()
		# Fuera la cara (delante y bajo la frente) y las orejas; la frente se queda para
		# cerrar el borde dentado donde el rostro tenía el nacimiento del pelo.
		var keep := func(c: Vector3) -> bool: return not (c.z > 0.1 and c.y < 1.78 and absf(c.x) < 0.36) and absf(c.x) < 0.46
		if not shaved:
			keep = func(c: Vector3) -> bool: return c.z < 0.0 and c.y < NAPE_TOP and absf(c.x) < 0.46
		var mesh := _filtered(face.mesh, keep)
		result = {"mesh": _scaled(mesh, center, SKULL_SHAVED if shaved else SKULL_UNDER_HAIR), "skin": face.skin}
	_cache[key] = result
	return result


# --- Partición -------------------------------------------------------------------

## Parte la cabeza de `source` y guarda sus cuatro piezas en la caché.
static func _split(source: StringName) -> void:
	var head := _head_of(source)
	for which in Part.values():
		_cache["%s|%d" % [source, which]] = {}
	if head.is_empty():
		return
	var mesh: Mesh = head.mesh
	var lists := {}
	for which in Part.values():
		lists[which] = []
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var groups := _classify(arrays, mesh.surface_get_material(surface) as BaseMaterial3D)
		for which in Part.values():
			lists[which].append([surface, arrays, groups[which]])
	for which: int in Part.values():
		var result := ArrayMesh.new()
		for entry: Array in lists[which]:
			var indices: PackedInt32Array = entry[2]
			if indices.is_empty():
				continue
			var arrays: Array = (entry[1] as Array).duplicate()
			arrays[Mesh.ARRAY_INDEX] = indices
			var flags: int = mesh.surface_get_format(entry[0]) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
			result.surface_set_material(result.get_surface_count() - 1, mesh.surface_get_material(entry[0]))
		if result.get_surface_count() > 0:
			_cache["%s|%d" % [source, which]] = {"mesh": result, "skin": head.skin}


## {mesh, skin} de la cabeza del .glb (el personaje se instancia y se libera).
static func _head_of(source: StringName) -> Dictionary:
	var scene := load(SOURCES[source]) as PackedScene
	if scene == null:
		return {}
	var root := scene.instantiate()
	var result := {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if String(node.name).ends_with("_Head"):
			result = {"mesh": (node as MeshInstance3D).mesh, "skin": (node as MeshInstance3D).skin}
			break
	root.free()
	return result


## Índices de cada parte (Part → PackedInt32Array) de una superficie.
static func _classify(arrays: Array, material: BaseMaterial3D) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var image: Image = material.albedo_texture.get_image() if material and material.albedo_texture else null
	if image and image.is_compressed():
		image.decompress()
	# Los PackedInt32Array se copian por valor: se rellenan en variables y se guardan al final.
	var face := PackedInt32Array()
	var by_part := {Part.BROWS: PackedInt32Array(), Part.HAIR: PackedInt32Array(), Part.BEARD: PackedInt32Array()}
	# Vértices soldados por posición (la malla parte vértices en las costuras de la UV).
	var welded := PackedInt32Array()
	welded.resize(vertices.size())
	var ids := {}
	var parent := PackedInt32Array()
	for v in vertices.size():
		var key := Vector3i((vertices[v] * 1000.0).round())
		if not ids.has(key):
			ids[key] = parent.size()
			parent.append(parent.size())
		welded[v] = ids[key]
	var hair_triangles := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		if image == null or _is_face_color(_texel(image, (uvs[indices[i]] + uvs[indices[i + 1]] + uvs[indices[i + 2]]) / 3.0)):
			face.append_array([indices[i], indices[i + 1], indices[i + 2]])
			continue
		hair_triangles.append(i)
		var a := _root(parent, welded[indices[i]])
		parent[_root(parent, welded[indices[i + 1]])] = a
		parent[_root(parent, welded[indices[i + 2]])] = a
	# Islas de pelo: centro, tamaño y triángulos.
	var islands := {}
	for i in hair_triangles:
		var root := _root(parent, welded[indices[i]])
		if not islands.has(root):
			islands[root] = {"sum": Vector3.ZERO, "low": Vector3.INF, "high": -Vector3.INF, "tris": []}
		var island: Dictionary = islands[root]
		var center := (vertices[indices[i]] + vertices[indices[i + 1]] + vertices[indices[i + 2]]) / 3.0
		island.sum += center
		island.low = (island.low as Vector3).min(center)
		island.high = (island.high as Vector3).max(center)
		(island.tris as Array).append(i)
	for root in islands:
		var island: Dictionary = islands[root]
		var tris: Array = island.tris
		var center: Vector3 = island.sum / float(tris.size())
		var which := _island_part(center, island.high.y - island.low.y)
		var list: PackedInt32Array = by_part[which]
		for i: int in tris:
			list.append_array([indices[i], indices[i + 1], indices[i + 2]])
		by_part[which] = list
	by_part[Part.FACE] = face
	return by_part


## Ceja: isla baja y delante, sobre un ojo. Barba: delante y bajo los ojos. Si no, pelo.
static func _island_part(center: Vector3, height: float) -> Part:
	if center.z > 0.3 and center.y > 1.6 and center.y < 1.85 and height < 0.2 and absf(center.x) > 0.1 and absf(center.x) < 0.35:
		return Part.BROWS
	if center.z > 0.0 and center.y < EYE_LINE:
		return Part.BEARD
	return Part.HAIR


## Piel (tonos claros anaranjados) o azulado (ojos, pendientes): va con el rostro.
static func _is_face_color(color: Color) -> bool:
	var skin := color.r >= 0.94 and color.g / color.r > 0.6 and color.g / color.r < 0.85
	return skin or color.b - color.r > 0.008


static func _texel(image: Image, uv: Vector2) -> Color:
	var x := clampi(int(fposmod(uv.x, 1.0) * image.get_width()), 0, image.get_width() - 1)
	var y := clampi(int(fposmod(uv.y, 1.0) * image.get_height()), 0, image.get_height() - 1)
	return image.get_pixel(x, y)


static func _root(parent: PackedInt32Array, x: int) -> int:
	while parent[x] != x:
		parent[x] = parent[parent[x]]
		x = parent[x]
	return x


## Copia con los triángulos cuyo centro cumple `keep`.
static func _filtered(source: Mesh, keep: Callable) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			if keep.call((vertices[indices[i]] + vertices[indices[i + 1]] + vertices[indices[i + 2]]) / 3.0):
				kept.append_array([indices[i], indices[i + 1], indices[i + 2]])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		var flags: int = source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(surface))
	return result


## Copia encogida (o agrandada) hacia `center`.
static func _scaled(source: Mesh, center: Vector3, factor: float) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in vertices.size():
			vertices[v] = center + (vertices[v] - center) * factor
		arrays[Mesh.ARRAY_VERTEX] = vertices
		var flags: int = source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(surface))
	return result
