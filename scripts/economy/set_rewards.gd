class_name SetRewards
extends RefCounted
## Piezas de los conjuntos avanzados (docs/EQUIPMENT.md §7c): cada región tiene uno por
## clase y sus seis piezas salen de seis sitios fijos, una vez cada una, siempre Épicas y al
## nivel del héroe. Los bonos de 2, 4 y 6 piezas siguen el viaje por la región: dos en las
## zonas abiertas, dos en el templo y dos al final (la prueba y el Draco).
##
## Qué conjunto toca se decide con la primera pieza: el del arma que lleva el héroe (el que
## está usando) o, si la región no tiene conjunto para esa arma, el de su clase. Las demás
## piezas siguen ese conjunto. Los de las otras clases los fabrica Bram (GearForge).
##
## Se guarda en la historia: `set_<región>` = conjunto elegido, `set_<región>_<ranura>` = 1.

## Región → fuente → ranura. Los jefes, por su id; los cofres, «chest:<id>» (RegionOne.CHESTS).
const SOURCES := {
	WorldRegions.FOREST: {
		&"withered_root": GearSlot.Slot.FEET,
		&"chest:e_ledge": GearSlot.Slot.HANDS,
		&"slime_king": GearSlot.Slot.LEGS,
		&"ash_stag": GearSlot.Slot.HEAD,
		&"chest:e_dusk": GearSlot.Slot.CHEST,
		&"sylvaryn": GearSlot.Slot.RING,
	},
}
## Dónde está cada fuente, para el jugador (Códice y forja).
const SOURCE_TEXT := {
	&"withered_root": "Raíz Apagada (Ciénaga de raíces)",
	&"chest:e_ledge": "Cofre de la galería alta (Cueva de raíces)",
	&"slime_king": "Rey Limo (Templo, piso 2)",
	&"ash_stag": "Ciervo de Ceniza (Templo, piso 3)",
	&"chest:e_dusk": "La Prueba de la Penumbra",
	&"sylvaryn": "Sylvaryn, el Draco de Musgo",
}


static func chest_source(chest_id: StringName) -> StringName:
	return StringName("chest:%s" % chest_id)


## Región de una fuente (&"" si no da pieza).
static func region_of(source: StringName) -> StringName:
	for region: StringName in SOURCES:
		if (SOURCES[region] as Dictionary).has(source):
			return region
	return &""


## Fuente de la pieza de esa ranura en la región (&"" si ninguna).
static func source_of(region: StringName, slot: int) -> StringName:
	var sources: Dictionary = SOURCES.get(region, {})
	for source: StringName in sources:
		if int(sources[source]) == slot:
			return source
	return &""


## Dónde sale una pieza de conjunto avanzado («Rey Limo (Templo, piso 2)»), o "".
static func source_text(item_id: StringName) -> String:
	var gear_set := GearSetCatalog.get_default().for_item(item_id)
	var armor := ArmorCatalog.get_default().find(item_id)
	if gear_set == null or not gear_set.advanced or armor == null:
		return ""
	return str(SOURCE_TEXT.get(source_of(gear_set.region, armor.slot), ""))


## Conjuntos avanzados de una región.
static func region_sets(region: StringName) -> Array[GearSet]:
	var list: Array[GearSet] = []
	for gear_set in GearSetCatalog.get_default().sets:
		if gear_set and gear_set.advanced and gear_set.region == region:
			list.append(gear_set)
	return list


## El conjunto que le toca al héroe en una región: el ya elegido; si no, el del arma que
## lleva; si no, el de su clase; si no, el primero.
static func set_for(progression: CharacterProgression, region: StringName) -> GearSet:
	var chosen := GearSetCatalog.get_default().find(StringName(str(progression.story.flag("set_%s" % region, ""))))
	if chosen and chosen.advanced and chosen.region == region:
		return chosen
	var options := region_sets(region)
	var worn := progression.inventory.get_weapon()
	if worn and worn.weapon:
		for gear_set in options:
			if gear_set.style == int(worn.weapon.style):
				return gear_set
	var affinity := HeroOrigin.affinity(progression.profile.get_look())
	for gear_set in options:
		if gear_set.style == affinity:
			return gear_set
	return options[0] if not options.is_empty() else null


static func has_claimed(progression: CharacterProgression, source: StringName) -> bool:
	var region := region_of(source)
	return region != &"" and int(progression.story.flag(_key(region, source), 0)) > 0


## Piezas del conjunto de la región ya recibidas de sus fuentes (0–6).
static func claimed_count(progression: CharacterProgression, region: StringName) -> int:
	var count := 0
	for source: StringName in SOURCES.get(region, {}):
		if has_claimed(progression, source):
			count += 1
	return count


## Entrega la pieza de una fuente la primera vez y fija el conjunto. Con `add`, ya en la
## mochila; sin él, la devuelve para meterla en un botín (los cofres: `collect_loot`).
## null si la fuente no da pieza o ya la dio.
static func claim(progression: CharacterProgression, source: StringName, add: bool = true) -> GearItem:
	var region := region_of(source)
	if region == &"" or progression.story == null or has_claimed(progression, source):
		return null
	var gear_set := set_for(progression, region)
	if gear_set == null:
		return null
	var slot := int(SOURCES[region][source])
	var piece := piece_for(gear_set, slot)
	if piece == null:
		return null
	var item := GearItem.create(piece.id, WeaponQuality.Grade.EPIC, "", maxi(1, progression.profile.level))
	if item == null:
		return null
	progression.story.set_flag("set_%s" % region, String(gear_set.id))
	progression.story.set_flag(_key(region, source), 1)
	if add:
		progression.inventory.add(item)
		progression.story.reach(&"first_set_piece")
	return item


## La pieza de un conjunto que va en una ranura (null si no tiene).
static func piece_for(gear_set: GearSet, slot: int) -> ArmorData:
	for piece_id in gear_set.pieces:
		var armor := ArmorCatalog.get_default().find(piece_id)
		if armor and armor.slot == slot:
			return armor
	return null


static func _key(region: StringName, source: StringName) -> String:
	return "set_%s_%s" % [region, GearSlot.key(int(SOURCES[region][source]))]
