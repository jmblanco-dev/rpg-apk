class_name ArmorCatalog
extends Resource
## Todas las piezas de armadura y accesorios que existen.

const DEFAULT_PATH := "res://resources/items/armor_catalog.tres"

@export var items: Array[ArmorData] = []

static var _default: ArmorCatalog


static func get_default() -> ArmorCatalog:
	if _default == null:
		_default = load(DEFAULT_PATH) as ArmorCatalog
	return _default


func find(id: StringName) -> ArmorData:
	for item in items:
		if item and item.id == id:
			return item
	return null
