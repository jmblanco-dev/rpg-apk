class_name Equipment
extends Node
## Equipamiento del personaje.
##
## Ranuras: arma principal, casco, pechera, guantes, pantalones, botas y dos
## accesorios. Hoy sólo el arma tiene objeto (WeaponInstance). Cada ranura
## puede aportar modificadores (StatModifier); Player los entrega a
## CharacterStats como la fuente "equipment", así el equipo se suma a las
## mismas fórmulas que los talentos sin rehacerlas.

signal weapon_changed(weapon: WeaponInstance)
signal modifiers_changed

enum Slot { MAIN_HAND, HEAD, CHEST, HANDS, LEGS, FEET, ACCESSORY_1, ACCESSORY_2 }

var weapon: WeaponInstance

var _slot_modifiers: Dictionary = {}


func equip(new_weapon: WeaponInstance) -> void:
	weapon = new_weapon
	weapon_changed.emit(weapon)


func get_weapon_data() -> WeaponData:
	return weapon.data if weapon else null


## Punto de enganche para el futuro inventario: fija lo que aporta una ranura.
func set_slot_modifiers(slot: Slot, modifiers: Array[StatModifier]) -> void:
	if modifiers.is_empty():
		_slot_modifiers.erase(slot)
	else:
		_slot_modifiers[slot] = modifiers.duplicate()
	modifiers_changed.emit()


## Todos los modificadores del equipo puesto.
func get_modifiers() -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	for slot: int in _slot_modifiers:
		result.append_array(_slot_modifiers[slot])
	return result
