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
## Estadísticas «mágicas»: se afinan con Polvo de esporas; el resto, con Gel de limo.
const MAGIC_STATS: Array[StringName] = [&"magic_damage", &"effect_power", &"spirit", &"max_energy"]


# --- Nivel -------------------------------------------------------------------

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

## Las otras dos piezas para fusionar con `base`: misma pieza y calidad, en la
## mochila (no la puesta), las de menor nivel primero. Vacío si no hay dos.
static func fusion_partners(inventory: HeroInventory, base: GearItem) -> Array[GearItem]:
	var partners: Array[GearItem] = []
	if base == null or WeaponQuality.is_max(base.quality):
		return partners
	for item in inventory.bag:
		if item != base and item.id == base.id and item.quality == base.quality:
			partners.append(item)
	if partners.size() < WeaponQuality.FUSION_COST - 1:
		partners.clear()
		return partners
	partners.sort_custom(func(a: GearItem, b: GearItem) -> bool: return a.level < b.level)
	return partners.slice(0, WeaponQuality.FUSION_COST - 1)


static func fusion_cost(base: GearItem) -> Wallet.Cost:
	if base == null or WeaponQuality.is_max(base.quality):
		return null
	return Wallet.Cost.make(FUSION_GOLD[base.quality])


## Fusiona `base` (puede estar puesta) con dos iguales de la mochila. El resultado
## es la propia base: sube de calidad, conserva su afinación (gana los huecos nuevos)
## y se queda con el nivel más alto de las tres.
static func fuse(progression: CharacterProgression, base: GearItem, partners: Array[GearItem] = []) -> String:
	var inventory := progression.inventory
	if base == null or not inventory.owns(base):
		return "No tienes esa pieza."
	if WeaponQuality.is_max(base.quality):
		return "Las piezas míticas no se pueden fusionar."
	if partners.is_empty():
		partners = fusion_partners(inventory, base)
	if partners.size() != WeaponQuality.FUSION_COST - 1:
		return "Necesitas 3 %s %s iguales." % [base.display_name().to_lower(), base.quality_name().to_lower()]
	for other in partners:
		if other == base or not inventory.bag.has(other) or other.id != base.id or other.quality != base.quality:
			return "Las piezas deben ser iguales, de la misma calidad y estar en la mochila."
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
