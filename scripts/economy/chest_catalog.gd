class_name ChestCatalog
extends Resource
## Cofres de gemas que existen.

const DEFAULT_PATH := "res://resources/economy/chest_catalog.tres"

@export var chests: Array[ChestData] = []

static var _default: ChestCatalog


static func get_default() -> ChestCatalog:
	if _default == null:
		_default = load(DEFAULT_PATH) as ChestCatalog
	return _default


func find(id: StringName) -> ChestData:
	for chest in chests:
		if chest and chest.id == id:
			return chest
	return null
