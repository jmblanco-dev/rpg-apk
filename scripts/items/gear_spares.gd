class_name GearSpares
extends RefCounted
## Qué piezas de la mochila «sobran». Son las únicas que el juego gasta por su cuenta:
## la fusión rápida, subir una pieza de un toque (QuickFusion), el material que la forja
## propone al fusionar a mano (GearForge.fusion_partners) y la venta rápida
## (CharacterProgression.quick_sell_items).
##
## La fusión admite cualquier pieza de la misma ranura y calidad, así que sin esta regla
## un automatismo se comería lo que el jugador está guardando. Una pieza NO sobra si:
##   - tiene candado (GearItem.locked);
##   - está en un Set guardado (HeroSets): si desaparece, ese set queda cojo;
##   - está afinada;
##   - es la mejor copia que tiene de algo «con nombre»: un arma, una pieza de conjunto
##     o una pieza con pasiva. Lo puesto cuenta: si ya lleva ese casco en Épica, el Común
##     de la mochila sí sobra. Con 30 de los 73 modelos del botín en algún conjunto, no
##     tocar ninguno dejaba casi la mitad sin fundir; guardar sólo la mejor copia no pierde
##     ningún conjunto (docs/AUDIT_V1.md §53).
## Al subir una pieza concreta (`base`), las demás copias de su modelo sobran: la base
## queda por encima de todas.

enum Keep { NONE, LOCKED, SAVED, TUNED, BEST }

## Orden en que se cuentan al explicarlo.
const KEEP_ORDER: Array[int] = [Keep.BEST, Keep.SAVED, Keep.TUNED, Keep.LOCKED]


## Lo que hace falta saber de la mochila para decidir, calculado una vez.
class Context:
	extends RefCounted
	## Identificador único → nombre del set guardado que la usa.
	var saved: Dictionary = {}
	## Modelo → la mejor copia que tiene el héroe (puesta o en la mochila).
	var best: Dictionary = {}
	## Pieza que se está subiendo (null en la fusión rápida).
	var base: GearItem


static func context(inventory: HeroInventory, base: GearItem = null) -> Context:
	var result := Context.new()
	result.saved = inventory.saved_uids()
	result.best = best_copies(inventory)
	result.base = base
	return result


## Arma, pieza de conjunto o pieza con pasiva: su modelo importa, no sólo su ranura.
static func is_named(item: GearItem) -> bool:
	if item == null:
		return false
	return item.is_weapon() or GearSetCatalog.get_default().for_item(item.id) != null \
		or GearPassiveCatalog.get_default().for_item(item.id) != null


## La mejor copia de cada modelo con nombre: más calidad, luego más nivel, luego más
## afinada. En un empate gana la que lleva puesta y, si no, la primera de la mochila.
static func best_copies(inventory: HeroInventory) -> Dictionary:
	var owned: Array[GearItem] = []
	for slot in GearSlot.all():
		var worn := inventory.get_equipped(slot)
		if worn:
			owned.append(worn)
	owned.append_array(inventory.bag)
	var best := {}
	for item in owned:
		if not is_named(item):
			continue
		var current: GearItem = best.get(item.id)
		if current == null or _better(item, current):
			best[item.id] = item
	return best


static func _better(a: GearItem, b: GearItem) -> bool:
	if a.quality != b.quality:
		return a.quality > b.quality
	if a.level != b.level:
		return a.level > b.level
	return a.tuned_count() > b.tuned_count()


## Por qué no se gasta una pieza de la mochila (Keep.NONE: sobra).
static func keep_reason(item: GearItem, ctx: Context) -> int:
	if item.locked:
		return Keep.LOCKED
	if ctx.saved.has(item.uid):
		return Keep.SAVED
	if item.tuned_count() > 0:
		return Keep.TUNED
	if ctx.base and ctx.base.id == item.id:
		return Keep.NONE
	if ctx.best.get(item.id) == item:
		return Keep.BEST
	return Keep.NONE


static func is_spare(item: GearItem, ctx: Context) -> bool:
	return keep_reason(item, ctx) == Keep.NONE


## «3 mejores copias · 1 de un set guardado»: lo que no se toca, para enseñarlo.
static func kept_text(kept: Dictionary) -> String:
	var parts: PackedStringArray = []
	for reason in KEEP_ORDER:
		var count := int(kept.get(reason, 0))
		if count <= 0:
			continue
		match reason:
			Keep.BEST:
				parts.append("%d que %s tu mejor copia de un arma, un conjunto o una pasiva" % [count, "es" if count == 1 else "son"])
			Keep.SAVED:
				parts.append("%d de tus sets guardados" % count)
			Keep.TUNED:
				parts.append("%d %s" % [count, "afinada" if count == 1 else "afinadas"])
			Keep.LOCKED:
				parts.append("%d con candado" % count)
	return " · ".join(parts)


static func kept_total(kept: Dictionary) -> int:
	var total := 0
	for reason: int in kept:
		total += int(kept[reason])
	return total
