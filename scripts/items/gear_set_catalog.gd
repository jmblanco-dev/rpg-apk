class_name GearSetCatalog
extends Resource
## Todos los conjuntos.

const DEFAULT_PATH := "res://resources/items/set_catalog.tres"

@export var sets: Array[GearSet] = []

static var _default: GearSetCatalog


static func get_default() -> GearSetCatalog:
	if _default == null:
		_default = load(DEFAULT_PATH) as GearSetCatalog
	return _default


func find(id: StringName) -> GearSet:
	for gear_set in sets:
		if gear_set and gear_set.id == id:
			return gear_set
	return null


## El conjunto al que pertenece una pieza, o null.
func for_item(item_id: StringName) -> GearSet:
	for gear_set in sets:
		if gear_set and gear_set.pieces.has(item_id):
			return gear_set
	return null
