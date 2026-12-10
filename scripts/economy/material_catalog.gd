class_name MaterialCatalog
extends Resource
## Todos los materiales que existen.

const DEFAULT_PATH := "res://resources/economy/material_catalog.tres"

@export var materials: Array[MaterialData] = []

static var _default: MaterialCatalog


static func get_default() -> MaterialCatalog:
	if _default == null:
		_default = load(DEFAULT_PATH) as MaterialCatalog
	return _default


func find(id: StringName) -> MaterialData:
	for material in materials:
		if material and material.id == id:
			return material
	return null


func display_name(id: StringName) -> String:
	var material := find(id)
	return material.display_name if material else String(id)
