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
## Personaje → luminancia lineal de su tela principal (acero del caballero, piel del bárbaro,
## morado del mago, cuero claro del explorador, verde del pícaro). Medidas de sus texturas.
const DYE_REFERENCE := {&"knight": 0.23, &"barbarian": 0.12, &"mage": 0.07, &"ranger": 0.24, &"rogue": 0.21}
## Clave, en el resultado de outfit(), del aura de un conjunto avanzado completo (su color).
const AURA := &"aura"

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
			result[slot] = entry_for(item.armor)
		elif BASE.has(slot):
			result[slot] = BASE[slot]
	for slot: int in [GearSlot.Slot.NECK, GearSlot.Slot.RING]:
		var item: GearItem = inventory.get_equipped(slot) if inventory else null
		if item and item.armor:
			result[slot] = ItemIcon.PALETTE.get(item.armor.icon_material, ItemIcon.PALETTE[ItemIcon.Fabric.GOLD])
	if inventory:
		var counts := inventory.set_counts()
		for id: StringName in counts:
			var gear_set := GearSetCatalog.get_default().find(id)
			if gear_set and gear_set.advanced and int(counts[id]) >= GearSet.THRESHOLDS[-1]:
				result[AURA] = gear_set.color
	return result


## Lo que se ve de una prenda: [aspecto, tinte] y, si es de conjunto, además
## [ribete, brillo del ribete, adorno, referencia del tinte, capa] (ArmorData.trim, glow,
## ornament, true_dye y cape).
static func entry_for(armor: ArmorData) -> Array:
	if armor.trim.a > 0.0 or armor.ornament != &"" or armor.true_dye:
		return [armor.look, armor.dye, armor.trim, armor.glow, armor.ornament, dye_reference(armor.look) if armor.true_dye else 0.0, armor.cape if armor.cape.a > 0.0 else armor.trim]
	return [armor.look, armor.dye]


## Luminancia (lineal) de la tela principal del personaje del que sale una prenda: la que
## toma el color exacto de un tinte con ArmorData.true_dye.
static func dye_reference(look: StringName) -> float:
	var pieces: Array = LOOKS.get(look, [])
	return float(DYE_REFERENCE.get(pieces[0][0], 0.2)) if not pieces.is_empty() else 0.2


## Lo mismo para una lista de piezas sueltas (vista previa de la creación de héroe).
static func outfit_of(ids: Array) -> Dictionary:
	var result := {}
	for slot: int in BASE:
		result[slot] = BASE[slot]
	var counts := {}
	for id: StringName in ids:
		var armor := ArmorCatalog.get_default().find(id)
		if armor and LOOKS.has(armor.look):
			result[armor.slot] = entry_for(armor)
		elif armor and armor.slot in [GearSlot.Slot.NECK, GearSlot.Slot.RING]:
			result[armor.slot] = ItemIcon.PALETTE.get(armor.icon_material, ItemIcon.PALETTE[ItemIcon.Fabric.GOLD])
		var gear_set := GearSetCatalog.get_default().for_item(id)
		if gear_set and gear_set.advanced:
			counts[gear_set] = int(counts.get(gear_set, 0)) + 1
	for gear_set: GearSet in counts:
		if int(counts[gear_set]) >= GearSet.THRESHOLDS[-1]:
			result[AURA] = gear_set.color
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
		elif piece == "Cape":
			part.merge(_cape(source.mesh, source.skin, source.bones), true)
		if part.mesh != source.mesh:
			part.mesh = with_lods(part.mesh)
	_parts[key] = part
	return part


## Niveles de detalle (v1.0) para una malla rehecha aquí: las del .glb los traen de la
## importación, pero al rehacerlas (capucha, piernas, pies, máscara, capa) se perdían y el
## héroe dibujaba siempre la malla entera (~3 400 triángulos de más). Godot elige el nivel
## cuyo error no llega a un píxel en pantalla, así que no se nota.
static func with_lods(mesh: ArrayMesh) -> ArrayMesh:
	if mesh == null or mesh.get_surface_count() == 0:
		return mesh
	var importer := ImporterMesh.new()
	for surface in mesh.get_surface_count():
		var flags: int = mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(surface), [], {}, mesh.surface_get_material(surface), "", flags)
	importer.generate_lods(25.0, 60.0, [])
	var result := importer.get_mesh()
	return result if result and result.get_surface_count() == mesh.get_surface_count() else mesh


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


# --- Capa que ondea (v0.70.0) ------------------------------------------------------------
## El esqueleto KayKit no tiene hueso de capa: la capa va pegada al pecho y se movía como
## una tabla. Aquí se le da uno propio («cape», hijo de «chest», arriba y detrás) y la tela
## pasa a pesar sobre él más cuanto más abajo está (lo de arriba sigue en el pecho).
## HeroModel crea el hueso con el reposo `cape_rest` y lo mueve con la marcha.
const CAPE_BONE := &"cape"
## Cuánto de la tela del bajo sigue al hueso de la capa (el resto, al cuerpo).
const CAPE_FOLLOW := 0.95


## → {mesh, skin, cape_rest}: la capa con pesos nuevos, su piel con el hueso «cape» y el
## reposo de ese hueso respecto al pecho.
static func _cape(source: Mesh, skin: Skin, bones: PackedStringArray) -> Dictionary:
	var chest_bind := -1
	for bind in skin.get_bind_count():
		if _bind_bone_name(skin, bind, bones) == "chest":
			chest_bind = bind
	if chest_bind < 0:
		return {}
	var top := -INF
	var bottom := INF
	for surface in source.get_surface_count():
		for v: Vector3 in source.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			top = maxf(top, v.y)
			bottom = minf(bottom, v.y)
	var height := maxf(top - bottom, 0.01)
	# Pivote: arriba de la capa, a la profundidad media de su borde de arriba.
	var depth := 0.0
	var count := 0
	for surface in source.get_surface_count():
		for v: Vector3 in source.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if v.y > top - height * 0.15:
				depth += v.z
				count += 1
	var pivot := Vector3(0.0, top - height * 0.08, depth / maxi(count, 1))
	var chest_pose := skin.get_bind_pose(chest_bind)
	var rest := Transform3D(Basis(), chest_pose * pivot)
	var new_skin := skin.duplicate() as Skin
	var cape_bind := new_skin.get_bind_count()
	new_skin.add_named_bind(String(CAPE_BONE), rest.affine_inverse() * chest_pose)
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bone_ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per_vertex := bone_ids.size() / maxi(1, vertices.size())
		for vertex in vertices.size():
			var base := vertex * per_vertex
			var follow := pow(clampf((pivot.y - vertices[vertex].y) / height, 0.0, 1.0), 1.1) * CAPE_FOLLOW
			# La influencia más floja deja su hueco al hueso de la capa.
			var weakest := 0
			for k in per_vertex:
				if weights[base + k] < weights[base + weakest]:
					weakest = k
			var rest_sum := 0.0
			for k in per_vertex:
				if k != weakest:
					rest_sum += weights[base + k]
			for k in per_vertex:
				if k == weakest:
					bone_ids[base + k] = cape_bind
					weights[base + k] = follow
				elif rest_sum > 0.0:
					weights[base + k] = weights[base + k] / rest_sum * (1.0 - follow)
		arrays[Mesh.ARRAY_BONES] = bone_ids
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		var flags: int = source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(surface))
	return {"mesh": result, "skin": new_skin, "cape_rest": rest}
