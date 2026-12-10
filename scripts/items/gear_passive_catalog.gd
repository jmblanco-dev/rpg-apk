class_name GearPassiveCatalog
extends Resource
## Todas las pasivas de equipo. Una por pieza como mucho.

const DEFAULT_PATH := "res://resources/items/passive_catalog.tres"

@export var passives: Array[GearPassive] = []

static var _default: GearPassiveCatalog


static func get_default() -> GearPassiveCatalog:
	if _default == null:
		_default = load(DEFAULT_PATH) as GearPassiveCatalog
	return _default


## La pasiva de una pieza (aunque su calidad aún no la active), o null.
func for_item(item_id: StringName) -> GearPassive:
	for passive in passives:
		if passive and passive.item_id == item_id:
			return passive
	return null


## La pasiva de una pieza si está activa (Épica o mejor).
static func active_for(item: GearItem) -> GearPassive:
	if item == null or GearPassive.tier(item.quality) < 0:
		return null
	return get_default().for_item(item.id)
