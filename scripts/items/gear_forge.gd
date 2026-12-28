class_name GearForge
extends RefCounted
## Reglas de la forja de Bram (docs/EQUIPMENT.md §2, §4, §6): subir de nivel,
## fusionar y afinar piezas del inventario. Cobra a través de la cartera
## (Wallet.pay, todo o nada); si algo falla no se cobra ni se cambia nada.
## Cada operación devuelve "" si se hizo, o el motivo en texto para la interfaz.

const ORE := &"iron_ore"
const GEL := &"slime_gel"
const DUST := &"spore_dust"

## Armadura y accesorios: oro del nivel 1→2 y crecimiento por nivel.
const ARMOR_BASE_GOLD := 30
const ARMOR_GOLD_GROWTH := 1.2
const ARMOR_MAX_LEVEL := 30
## Fusión: oro según la calidad de las tres piezas (Común→Poco común = 40).
const FUSION_GOLD: Array[int] = [40, 120, 360, 1000, 3000]
## Afinar un hueco: oro y material según la calidad de la pieza.
const TUNE_GOLD_PER_GRADE := 20
## Armas avanzadas: ascender de calidad con la esencia de su jefe (sin duplicados).
## Épica→Legendaria y Legendaria→Mítica: [esencia, oro].
const ASCEND_COST := {WeaponQuality.Grade.EPIC: [12, 600], WeaponQuality.Grade.LEGENDARY: [24, 1500]}
## Fabricar otra arma avanzada de una región ya liberada: [esencia, oro].
const CRAFT_COST := [20, 800]
## Piezas de los conjuntos avanzados (docs/EQUIPMENT.md §7c): son seis, así que cada una
## cuesta un tercio que el arma. El conjunto entero a Legendaria, 24 esencias.
const SET_ASCEND_COST := {WeaponQuality.Grade.EPIC: [4, 200], WeaponQuality.Grade.LEGENDARY: [8, 500]}
const SET_CRAFT_COST := [6, 300]
## Estadísticas «mágicas»: se afinan con Polvo de esporas; el resto, con Gel de limo.
const MAGIC_STATS: Array[StringName] = [&"magic_damage", &"effect_power", &"intellect", &"max_energy"]


# --- Nivel -------------------------------------------------------------------

## Tope de calidad que se puede alcanzar en la forja (fusión y Ascender), según cómo
## vaya la historia (v0.51.0, docs/EQUIPMENT.md §2b). En la región 1, Épica; al acabarla,
## Legendaria. La Mítica no se alcanza en la región 1: llegará con regiones posteriores.
## Las Legendarias de la región 1 sólo vienen del jefe final y de un secreto.
static func quality_cap(progression: CharacterProgression) -> int:
	if progression == null or progression.story == null:
		return WeaponQuality.Grade.MYTHIC
	# Hitos alcanzados de verdad: las partidas «legacy» los dan todos por abiertos
	# (has_milestone) y no deben saltarse el tope.
	var reached: Dictionary = progression.story.profile.story.get("milestones", {})
	# (Hito de la región 2, cuando exista: allí se abre la Mítica.)
	if reached.has("chapter2_done"):
		return WeaponQuality.Grade.MYTHIC
	if reached.has("chapter1_done"):
		return WeaponQuality.Grade.LEGENDARY
	return WeaponQuality.Grade.EPIC


## Texto para el jugador cuando el tope no deja subir de calidad.
static func cap_text(progression: CharacterProgression) -> String:
	var cap := quality_cap(progression)
	if cap < WeaponQuality.Grade.LEGENDARY:
		return "Por ahora sólo se llega a %s. Recupera el Cristal de Vida para ir más allá." % WeaponQuality.display_name(cap)
	return "Por ahora sólo se llega a %s." % WeaponQuality.display_name(cap)


static func max_level(item: GearItem) -> int:
	return item.weapon.max_level if item.weapon else ARMOR_MAX_LEVEL


## Hasta dónde se puede subir ahora: el nivel del héroe (y el máximo de la pieza).
static func level_cap(item: GearItem, hero_level: int) -> int:
	return mini(max_level(item), maxi(1, hero_level))


## Coste de subir un nivel desde el actual (null si ya está al máximo).
static func level_cost(item: GearItem) -> Wallet.Cost:
	if item == null or item.level >= max_level(item):
		return null
	var step := item.level - 1
	if item.weapon:
		var data := item.weapon
		return Wallet.Cost.make(roundi(data.base_upgrade_gold * pow(data.gold_growth, step)),
			{data.upgrade_material_id: data.base_upgrade_materials + data.materials_per_level * step})
	return Wallet.Cost.make(roundi(ARMOR_BASE_GOLD * pow(ARMOR_GOLD_GROWTH, step)), {ORE: 1 + step / 2})


static func level_up(progression: CharacterProgression, item: GearItem) -> String:
	if item == null or not progression.inventory.owns(item):
		return "No tienes esa pieza."
	if item.level >= max_level(item):
		return "Ya está al nivel máximo."
	if item.level >= level_cap(item, progression.profile.level):
		return "No puede pasar de tu nivel (%d)." % progression.profile.level
	var cost := level_cost(item)
	if not progression.wallet.pay(cost):
		return missing_text(progression.wallet, cost)
	item.level += 1
	progression.inventory.item_changed(item)
	return ""


# --- Fusión ------------------------------------------------------------------

## ¿Puede `other` servir de material para fusionar `base`? Misma ranura y misma
## calidad (el modelo da igual), ninguna de las dos avanzada y `other` sin candado.
static func can_fuse_with(base: GearItem, other: GearItem) -> bool:
	return base != null and other != null and other != base \
		and other.slot() == base.slot() and other.quality == base.quality \
		and not is_advanced(base) and not is_advanced(other) and not other.locked


## Todas las piezas de la mochila que sirven de material para `base`, de la que menos
## se pierde a la que más: primero las que sobran (GearSpares), de menor a mayor nivel;
## después las afinadas y las mejores copias de algo con nombre; al final, las que
## están en un Set guardado. Las que tienen candado no salen.
static func fusion_candidates(inventory: HeroInventory, base: GearItem) -> Array[GearItem]:
	var candidates: Array[GearItem] = []
	if base == null or WeaponQuality.is_max(base.quality) or is_advanced(base):
		return candidates
	for item in inventory.bag:
		if can_fuse_with(base, item):
			candidates.append(item)
	var ctx := GearSpares.context(inventory, base)
	var rank := {}
	var order := {}
	for item in candidates:
		rank[item] = _material_rank(GearSpares.keep_reason(item, ctx))
		order[item] = order.size()
	candidates.sort_custom(func(a: GearItem, b: GearItem) -> bool:
		if rank[a] != rank[b]:
			return rank[a] < rank[b]
		if a.level != b.level:
			return a.level < b.level
		if a.tuned_count() != b.tuned_count():
			return a.tuned_count() < b.tuned_count()
		return order[a] < order[b])
	return candidates


## 0: sobra · 1: se puede proponer si no hay otra · 2: sólo si el jugador la elige.
static func _material_rank(reason: int) -> int:
	match reason:
		GearSpares.Keep.NONE:
			return 0
		GearSpares.Keep.SAVED, GearSpares.Keep.LOCKED:
			return 2
	return 1


## Las dos piezas que se usarían por defecto (vacío si no hay dos). Nunca una que esté
## en un Set guardado: ésa sólo se gasta si el jugador la toca.
static func fusion_partners(inventory: HeroInventory, base: GearItem) -> Array[GearItem]:
	var saved := inventory.saved_uids()
	var partners: Array[GearItem] = []
	for item in fusion_candidates(inventory, base):
		if not saved.has(item.uid):
			partners.append(item)
		if partners.size() == WeaponQuality.FUSION_COST - 1:
			return partners
	partners.clear()
	return partners


static func fusion_cost(base: GearItem) -> Wallet.Cost:
	if base == null or WeaponQuality.is_max(base.quality):
		return null
	return Wallet.Cost.make(FUSION_GOLD[base.quality])


## Fusiona `base` (puede estar puesta) con otras dos piezas de la mochila de la misma
## ranura y calidad (del modelo que sea). El resultado es la propia base: sube de
## calidad, conserva su modelo, conjunto y afinación (gana los huecos nuevos) y se
## queda con el nivel más alto de las tres.
static func fuse(progression: CharacterProgression, base: GearItem, partners: Array[GearItem] = []) -> String:
	var inventory := progression.inventory
	if base == null or not inventory.owns(base):
		return "No tienes esa pieza."
	if WeaponQuality.is_max(base.quality):
		return "Las piezas míticas no se pueden fusionar."
	if is_advanced(base):
		return "Las armas avanzadas no se fusionan: se ascienden con esencia."
	if base.quality + 1 > quality_cap(progression):
		return cap_text(progression)
	if partners.is_empty():
		partners = fusion_partners(inventory, base)
	if partners.size() != WeaponQuality.FUSION_COST - 1:
		return "Necesitas 3 piezas de %s %s." % [GearSlot.display_name(base.slot()), base.quality_name()]
	for other in partners:
		if other != null and other.locked and inventory.bag.has(other):
			return "%s tiene candado: quítaselo en la mochila para gastarla." % other.display_name()
		if not inventory.bag.has(other) or not can_fuse_with(base, other):
			return "Las piezas deben ser de la misma ranura y calidad, y estar en la mochila."
	if partners[0] == partners[1]:
		return "No se puede usar la misma pieza dos veces."
	var cost := fusion_cost(base)
	if not progression.wallet.pay(cost):
		return missing_text(progression.wallet, cost)
	var best_level := base.level
	for other in partners:
		best_level = maxi(best_level, other.level)
		inventory.bag.erase(other)
	base.quality += 1
	base.level = best_level
	base.fit_tunings()
	inventory.item_changed(base)
	return ""


# --- Armas y conjuntos avanzados -------------------------------------------------

## Arma avanzada o pieza de un conjunto avanzado: no se fusionan, se ascienden.
static func is_advanced(item: GearItem) -> bool:
	return item != null and ((item.weapon != null and item.weapon.advanced) or advanced_set(item) != null)


## El conjunto avanzado al que pertenece una pieza de armadura (null si ninguno).
static func advanced_set(item: GearItem) -> GearSet:
	if item == null or item.armor == null:
		return null
	var gear_set := GearSetCatalog.get_default().for_item(item.id)
	return gear_set if gear_set and gear_set.advanced else null


## Esencia con la que se asciende (&"" si no es avanzada).
static func essence_of(item: GearItem) -> StringName:
	if item and item.weapon and item.weapon.advanced:
		return item.weapon.essence_id
	var gear_set := advanced_set(item)
	return gear_set.essence_id if gear_set else &""


## Coste de subirla a la calidad siguiente (null si no es avanzada o ya es Mítica).
## `wallet`: si se da, la esencia que falte se cubre con fragmentos comodín.
static func ascend_cost(item: GearItem, wallet: Wallet = null) -> Wallet.Cost:
	var table := SET_ASCEND_COST if advanced_set(item) else ASCEND_COST
	if not is_advanced(item) or not table.has(item.quality):
		return null
	var spec: Array = table[item.quality]
	return essence_cost(essence_of(item), spec[0], spec[1], wallet)


## Oro + esencia; con `wallet`, lo que falte de esencia lo ponen los fragmentos
## comodín que haya (nunca son la única vía: sólo completan).
static func essence_cost(essence_id: StringName, amount: int, gold: int, wallet: Wallet = null) -> Wallet.Cost:
	var materials := {essence_id: amount}
	if wallet:
		var short := amount - wallet.material(essence_id)
		var fragments := mini(maxi(0, short), wallet.material(ChestOpening.FRAGMENT))
		if fragments > 0:
			materials = {essence_id: amount - fragments, ChestOpening.FRAGMENT: fragments}
	return Wallet.Cost.make(gold, materials)


## Sube una calidad un arma o una pieza de conjunto avanzada. Conserva nivel y afinación
## (gana huecos).
static func ascend(progression: CharacterProgression, item: GearItem) -> String:
	if item == null or not progression.inventory.owns(item):
		return "No tienes esa pieza."
	if not is_advanced(item):
		return "Sólo las armas y los conjuntos avanzados se ascienden."
	var cost := ascend_cost(item, progression.wallet)
	if cost == null:
		return "Ya es Mítica: la calidad más alta."
	if item.quality + 1 > quality_cap(progression):
		return cap_text(progression)
	if not progression.wallet.pay(cost):
		return missing_text(progression.wallet, cost)
	item.quality += 1
	item.fit_tunings()
	progression.inventory.item_changed(item)
	return ""


static func craft_cost(weapon: WeaponData, wallet: Wallet = null) -> Wallet.Cost:
	return essence_cost(weapon.essence_id, CRAFT_COST[0], CRAFT_COST[1], wallet)


## Fabrica un arma avanzada (Épica) de una región cuyo jefe ya se ha vencido.
static func craft(progression: CharacterProgression, weapon_id: StringName) -> String:
	var weapon := WeaponCatalog.get_default().find(weapon_id)
	if weapon == null or not weapon.advanced:
		return "Bram no sabe fabricar eso."
	if not BossRewards.region_unlocked(progression, weapon.region):
		return "Derrota antes al jefe de esa región."
	var cost := craft_cost(weapon, progression.wallet)
	if not progression.wallet.pay(cost):
		return missing_text(progression.wallet, cost)
	progression.inventory.add(GearItem.create(weapon_id, WeaponQuality.Grade.EPIC))
	return ""


static func craft_piece_cost(gear_set: GearSet, wallet: Wallet = null) -> Wallet.Cost:
	return essence_cost(gear_set.essence_id, SET_CRAFT_COST[0], SET_CRAFT_COST[1], wallet)


## Fabrica una pieza (Épica, al nivel del héroe) de un conjunto avanzado de una región cuyo
## jefe ya se ha vencido: las de otras clases, o una propia que se vendió.
static func craft_piece(progression: CharacterProgression, piece_id: StringName) -> String:
	var gear_set := GearSetCatalog.get_default().for_item(piece_id)
	if gear_set == null or not gear_set.advanced:
		return "Bram no sabe fabricar eso."
	if not BossRewards.region_unlocked(progression, gear_set.region):
		return "Derrota antes al jefe de esa región."
	var cost := craft_piece_cost(gear_set, progression.wallet)
	if not progression.wallet.pay(cost):
		return missing_text(progression.wallet, cost)
	progression.inventory.add(GearItem.create(piece_id, WeaponQuality.Grade.EPIC, "", maxi(1, progression.profile.level)))
	return ""


# --- Afinación ---------------------------------------------------------------

static func tune_cost(item: GearItem, stat: StringName) -> Wallet.Cost:
	if item == null or stat == &"":
		return Wallet.Cost.make(0)
	var material := DUST if MAGIC_STATS.has(stat) else GEL
	return Wallet.Cost.make(TUNE_GOLD_PER_GRADE * item.quality, {material: item.quality})


## Pone `stat` en el hueco `index`. Dejarlo libre es gratis; volver a poner lo
## mismo no hace nada.
static func tune(progression: CharacterProgression, item: GearItem, index: int, stat: StringName) -> String:
	if item == null or not progression.inventory.owns(item):
		return "No tienes esa pieza."
	if index < 0 or index >= item.tunings.size():
		return "Esta pieza no tiene ese hueco."
	if item.tunings[index] == stat:
		return ""
	var previous := item.tunings[index]
	var problem := item.set_tuning(index, stat)
	if not problem.is_empty():
		return problem
	item.tunings[index] = previous
	var cost := tune_cost(item, stat)
	if not progression.wallet.pay(cost):
		return missing_text(progression.wallet, cost)
	item.set_tuning(index, stat)
	progression.inventory.item_changed(item)
	return ""


# --- Textos ------------------------------------------------------------------

## «Te faltan 20 de oro y 2 Gel de limo.»
static func missing_text(wallet: Wallet, cost: Wallet.Cost) -> String:
	var parts: PackedStringArray = []
	if wallet.gold() < cost.gold:
		parts.append("%d de oro" % (cost.gold - wallet.gold()))
	for id: StringName in cost.materials:
		var short := int(cost.materials[id]) - wallet.material(id)
		if short > 0:
			parts.append("%d %s" % [short, MaterialCatalog.get_default().display_name(id)])
	if parts.is_empty():
		return "No te alcanza."
	return "Te faltan " + (", ".join(parts.slice(0, parts.size() - 1)) + " y " + parts[parts.size() - 1] if parts.size() > 1 else parts[0]) + "."
