class_name WeaponCatalog
extends Resource
## Armas disponibles para equipar. Mientras no haya inventario ni botín, el
## héroe tiene acceso a todo el arsenal inicial desde la ficha («Armas»).

const DEFAULT_PATH := "res://resources/weapons/catalog.tres"

@export var weapons: Array[WeaponData] = []

static var _default: WeaponCatalog


static func get_default() -> WeaponCatalog:
	if _default == null:
		_default = load(DEFAULT_PATH) as WeaponCatalog
	return _default


func find(variant_id: StringName) -> WeaponData:
	for weapon in weapons:
		if weapon and weapon.variant_id == variant_id:
			return weapon
	return null


## Primera arma del catálogo: la que se usa si el perfil apunta a una que ya no existe.
func get_fallback() -> WeaponData:
	return weapons[0] if not weapons.is_empty() else null
