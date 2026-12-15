class_name Wardrobe
extends RefCounted
## Equipo visible. Cada prenda (ArmorData.look) viste una zona del héroe con piezas
## de los personajes KayKit, que comparten esqueleto (Rig_Medium): casco o sombrero,
## torso (cuerpo, capa), brazos, piernas y pies. ArmorData.dye las tiñe (sin tocar
## la piel). La calidad NO cambia el color: lo que se ve es la pieza.
##
## Las piernas de KayKit traen los pies: se parten por los pesos del esqueleto
## (pie y dedos → «Foot», el resto → «Legs»), así pantalones y botas son prendas
## distintas. Collar y anillo se dibujan aparte (HeroModel), con su color de icono.

const SCENES := {
	&"knight": "res://assets/characters/kaykit/Knight.glb",
	&"barbarian": "res://assets/characters/kaykit/Barbarian.glb",
	&"mage": "res://assets/characters/kaykit/Mage.glb",
	&"ranger": "res://assets/characters/kaykit/Ranger.glb",
	&"rogue": "res://assets/characters/kaykit/Rogue_Hooded.glb",
}

## Aspecto → piezas [personaje, pieza]. «LegLeft>legs» / «LegLeft>foot» son las dos
## mitades de una pierna. «Head>hood» es sólo la tela de la capucha (sin cara ni pelo):
## se pone sobre la cara elegida. Una pieza «Head» entera sustituiría la cara.
const LOOKS := {
	# Cabeza
	&"knight_helm": [[&"knight", "Helmet"], [&"knight", "HelmetVisor"]],
	&"knight_helm_open": [[&"knight", "Helmet"]],
	&"bear_hat": [[&"barbarian", "BearHat"]],
	&"wizard_hat": [[&"mage", "Hat"]],
	&"hood_mask": [[&"rogue", "Head>hood"], [&"rogue", "Mask>front"]],
	&"hood": [[&"rogue", "Head>hood"]],
	# Torso
	&"knight_plate": [[&"knight", "Body"], [&"knight", "Cape"]],
	&"knight_mail": [[&"knight", "Body"]],
	&"barbarian_hide": [[&"barbarian", "Body"]],
	&"mage_robe": [[&"mage", "Body"], [&"mage", "Cape"]],
	&"ranger_tunic": [[&"ranger", "Body"], [&"ranger", "Cape"], [&"ranger", "Quiver"]],
	&"ranger_shirt": [[&"ranger", "Body"]],
	&"rogue_vest": [[&"rogue", "Body"], [&"rogue", "Cape"]],
	&"rogue_jerkin": [[&"rogue", "Body"]],
	# Brazos (guantes)
	&"knight_arms": [[&"knight", "ArmLeft"], [&"knight", "ArmRight"]],
	&"barbarian_arms": [[&"barbarian", "ArmLeft"], [&"barbarian", "ArmRight"]],
	&"mage_arms": [[&"mage", "ArmLeft"], [&"mage", "ArmRight"]],
	&"ranger_arms": [[&"ranger", "ArmLeft"], [&"ranger", "ArmRight"]],
	&"rogue_arms": [[&"rogue", "ArmLeft"], [&"rogue", "ArmRight"]],
	# Piernas (pantalones)
	&"knight_legs": [[&"knight", "LegLeft>legs"], [&"knight", "LegRight>legs"]],
	&"barbarian_legs": [[&"barbarian", "LegLeft>legs"], [&"barbarian", "LegRight>legs"]],
	&"mage_legs": [[&"mage", "LegLeft>legs"], [&"mage", "LegRight>legs"]],
	&"ranger_legs": [[&"ranger", "LegLeft>legs"], [&"ranger", "LegRight>legs"]],
	&"rogue_legs": [[&"rogue", "LegLeft>legs"], [&"rogue", "LegRight>legs"]],
	# Pies (botas)
	&"knight_feet": [[&"knight", "LegLeft>foot"], [&"knight", "LegRight>foot"]],
	&"barbarian_feet": [[&"barbarian", "LegLeft>foot"], [&"barbarian", "LegRight>foot"]],
	&"mage_feet": [[&"mage", "LegLeft>foot"], [&"mage", "LegRight>foot"]],
	&"ranger_feet": [[&"ranger", "LegLeft>foot"], [&"ranger", "LegRight>foot"]],
	&"rogue_feet": [[&"rogue", "LegLeft>foot"], [&"rogue", "LegRight>foot"]],
}

## Ranuras que se ven sobre el cuerpo, en orden de construcción.
const BODY_SLOTS: Array[int] = [GearSlot.Slot.CHEST, GearSlot.Slot.HANDS, GearSlot.Slot.LEGS, GearSlot.Slot.FEET, GearSlot.Slot.HEAD]

## Lo que se ve con la ranura vacía: ropa interior sencilla y sin casco.
const BASE := {
	GearSlot.Slot.CHEST: [&"ranger_shirt", Color(0.62, 0.6, 0.56, 0.75)],
	GearSlot.Slot.HANDS: [&"barbarian_arms", Color(1, 1, 1, 0)],
	GearSlot.Slot.LEGS: [&"rogue_legs", Color(0.48, 0.46, 0.44, 0.8)],
	GearSlot.Slot.FEET: [&"rogue_feet", Color(0.42, 0.36, 0.3, 0.8)],
}

const FOOT_BONES := ["foot.l", "toes.l", "foot.r", "toes.r"]

## "personaje|pieza" → {mesh, skin}.
static var _parts: Dictionary = {}


static func has_look(look: StringName) -> bool:
	return LOOKS.has(look)


## Ranura → [aspecto, tinte] de lo que lleva puesto el inventario (o lo de base).
## La cabeza vacía no está en el resultado.
static func outfit(inventory: HeroInventory) -> Dictionary:
	var result := {}
	for slot: int in BODY_SLOTS:
		var item: GearItem = inventory.get_equipped(slot) if inventory else null
		if item and item.armor and LOOKS.has(item.armor.look):
			result[slot] = [item.armor.look, item.armor.dye]
		elif BASE.has(slot):
			result[slot] = BASE[slot]
	for slot: int in [GearSlot.Slot.NECK, GearSlot.Slot.RING]:
		var item: GearItem = inventory.get_equipped(slot) if inventory else null
		if item and item.armor:
			result[slot] = ItemIcon.PALETTE.get(item.armor.icon_material, ItemIcon.PALETTE[ItemIcon.Fabric.GOLD])
	return result


## Lo mismo para una lista de piezas sueltas (vista previa de la creación de héroe).
static func outfit_of(ids: Array) -> Dictionary:
	var result := {}
	for slot: int in BASE:
		result[slot] = BASE[slot]
	for id: StringName in ids:
		var armor := ArmorCatalog.get_default().find(id)
		if armor and LOOKS.has(armor.look):
			result[armor.slot] = [armor.look, armor.dye]
	return result


## Qué tapa lo que se lleva en la cabeza (HeroModel enseña u oculta las piezas de
## HairKit según esto; desde v0.48.1 ya no se recorta la cabeza por alturas):
## - NONE: nada (sombreros: se ve el peinado).
## - HAIR: el pelo (capuchas, yelmos, gorro de oso): se ven rostro, cejas y barba.
## - FACE: además la boca y la barbilla (máscaras): sin barba mientras se lleve.
enum Cover { NONE, HAIR, FACE }

## Aspecto de cabeza → qué tapa (lo que no está aquí no tapa nada).
## El gorro de oso tapa el pelo (v0.48.1): se hizo para el Bárbaro, calvo, y cualquier
## peinado lo atravesaba.
const HEAD_COVER := {
	&"hood": Cover.HAIR,
	&"hood_mask": Cover.FACE,
	&"knight_helm": Cover.HAIR,
	&"knight_helm_open": Cover.HAIR,
	&"bear_hat": Cover.HAIR,
}
## Sombreros que sólo dejan ver algunos peinados: los demás lo atravesaban (v0.48.1).
## El de mago se hizo para el pelo largo de la Maga.
const HAT_HAIRSTYLES := {
	&"wizard_hat": [&"long", &"shaved"],
}
## La máscara va un poco por delante del rostro (no se mete en la nariz).
const MASK_FORWARD := 0.02


static func head_cover(look: StringName) -> Cover:
	return HEAD_COVER.get(look, Cover.HAIR if is_hood(look) else Cover.NONE)


## ¿Se ve el peinado `hair` con `look` en la cabeza?
static func shows_hair(look: StringName, hair: StringName) -> bool:
	if head_cover(look) != Cover.NONE:
		return false
	return not HAT_HAIRSTYLES.has(look) or hair in HAT_HAIRSTYLES[look]


static func is_hood(look: StringName) -> bool:
	for entry: Array in LOOKS.get(look, []):
		if entry[1] == "Head>hood":
			return true
	return false


## El aspecto pone su propia cara (capuchas).
static func replaces_head(look: StringName) -> bool:
	for entry: Array in LOOKS.get(look, []):
		if entry[1] == "Head":
			return true
	return false


## Piezas de un aspecto: [{name, mesh, skin}].
static func parts(look: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Array in LOOKS.get(look, []):
		var part := _part(entry[0], entry[1])
		if not part.is_empty():
			result.append(part)
	return result


static func _part(character: StringName, piece: String) -> Dictionary:
	var key := "%s|%s" % [character, piece]
	if _parts.has(key):
		return _parts[key]
	var split := piece.split(">")
	var source := _source_mesh(character, split[0])
	var part := {}
	if not source.is_empty():
		part = {"name": "%s_%s" % [String(character).capitalize(), piece.replace(">", "_")], "mesh": source.mesh, "skin": source.skin}
		if split.size() > 1 and split[1] == "hood":
			part.mesh = _hood_shell(source.mesh)
		elif split.size() > 1 and split[1] == "front":
			part.mesh = _shifted(source.mesh, Vector3(0, 0, MASK_FORWARD))
		elif split.size() > 1:
			part.mesh = _split_leg(source.mesh, source.skin, source.bones, split[1] == "foot")
	_parts[key] = part
	return part


## Malla original del .glb (se instancia una vez por personaje y se guarda todo).
static func _source_mesh(character: StringName, suffix: String) -> Dictionary:
	var key := "src|%s|%s" % [character, suffix]
	if _parts.has(key):
		return _parts[key]
	var scene := load(SCENES.get(character, "")) as PackedScene if SCENES.has(character) else null
	if scene == null:
		return {}
	var root := scene.instantiate()
	var skeleton := root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var bones := PackedStringArray()
	for bone in skeleton.get_bone_count():
		bones.append(skeleton.get_bone_name(bone))
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var name_suffix := String(mesh.name).get_slice("_", String(mesh.name).get_slice_count("_") - 1)
		_parts["src|%s|%s" % [character, name_suffix]] = {"mesh": mesh.mesh, "skin": mesh.skin, "bones": bones}
	root.free()
	return _parts.get(key, {})


## Mitad de una pierna: los triángulos que pesan sobre el pie y los dedos (foot)
## o el resto (legs). Conserva vértices y pesos: sólo cambia la lista de índices.
static func _split_leg(source: Mesh, skin: Skin, bones: PackedStringArray, foot: bool) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var bone_ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var per_vertex := bone_ids.size() / maxi(1, vertices.size())
		var foot_weight := PackedFloat32Array()
		foot_weight.resize(vertices.size())
		for vertex in vertices.size():
			var total := 0.0
			for k in per_vertex:
				var bind := bone_ids[vertex * per_vertex + k]
				if _bind_bone_name(skin, bind, bones) in FOOT_BONES:
					total += weights[vertex * per_vertex + k]
			foot_weight[vertex] = total
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var avg := (foot_weight[indices[i]] + foot_weight[indices[i + 1]] + foot_weight[indices[i + 2]]) / 3.0
			if (avg > 0.5) == foot:
				kept.append_array([indices[i], indices[i + 1], indices[i + 2]])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		var flags: int = source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(surface))
	return result


## Tela de la capucha: los triángulos de color verde en la textura (fuera cara, pelo y
## ojos), algo inflados por la normal para que el pelo y las orejas de la cara elegida no asomen.
const HOOD_INFLATE := 0.09


static func _hood_shell(source: Mesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var material := source.surface_get_material(surface) as BaseMaterial3D
		var image: Image = material.albedo_texture.get_image() if material and material.albedo_texture else null
		if image == null:
			continue
		if image.is_compressed():
			image.decompress()
		var arrays := source.surface_get_arrays(surface)
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var box := source.get_aabb()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var kept := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var uv := (uvs[indices[i]] + uvs[indices[i + 1]] + uvs[indices[i + 2]]) / 3.0
			var x := clampi(int(fposmod(uv.x, 1.0) * image.get_width()), 0, image.get_width() - 1)
			var y := clampi(int(fposmod(uv.y, 1.0) * image.get_height()), 0, image.get_height() - 1)
			var c := image.get_pixel(x, y)
			if c.g > c.r + 0.05:
				kept.append_array([indices[i], indices[i + 1], indices[i + 2]])
		if kept.is_empty():
			continue
		var middle := box.get_center()
		# En las costuras de UV un punto está repetido con normales distintas: si cada
		# copia se empujara por la suya, se separarían y abrirían grietas (rajas en
		# la nuca y el costado). Todas las copias se mueven con la normal media del punto.
		var shared := _welded_normals(vertices, normals)
		for v in vertices.size():
			var normal: Vector3 = shared[_weld_key(vertices[v])]
			# Sólo se infla lo que mira hacia fuera de la cabeza: el borde interior mira
			# hacia la cara, y al inflarlo la cruzaría.
			var outward := normal.dot((vertices[v] - middle).normalized())
			vertices[v] += normal * HOOD_INFLATE * clampf(outward, 0.0, 1.0)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_INDEX] = kept
		var flags: int = source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		result.surface_set_material(result.get_surface_count() - 1, material)
	return result


## Normal media de cada posición (clave de _weld_key), sumando todas sus copias.
static func _welded_normals(vertices: PackedVector3Array, normals: PackedVector3Array) -> Dictionary:
	var sums := {}
	for v in vertices.size():
		var key := _weld_key(vertices[v])
		sums[key] = sums.get(key, Vector3.ZERO) + normals[v]
	for key: Vector3i in sums:
		sums[key] = (sums[key] as Vector3).normalized()
	return sums


## Posición redondeada a 0,1 mm: las copias de un mismo punto caen en la misma clave.
static func _weld_key(at: Vector3) -> Vector3i:
	return Vector3i((at * 10000.0).round())


## Copia de la malla desplazada (la máscara, delante de la cara adelantada).
static func _shifted(source: Mesh, offset: Vector3) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in vertices.size():
			vertices[v] += offset
		arrays[Mesh.ARRAY_VERTEX] = vertices
		var flags: int = source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(surface))
	return result


static func _bind_bone_name(skin: Skin, bind: int, bones: PackedStringArray) -> String:
	if skin == null or bind < 0 or bind >= skin.get_bind_count():
		return bones[bind] if bind >= 0 and bind < bones.size() else ""
	var named := skin.get_bind_name(bind)
	if named != &"":
		return String(named)
	var bone := skin.get_bind_bone(bind)
	return bones[bone] if bone >= 0 and bone < bones.size() else ""
