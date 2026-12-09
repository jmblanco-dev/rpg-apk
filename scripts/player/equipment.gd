class_name Equipment
extends Node
## Arma en las manos del jugador (WeaponInstance) para el combate.
## El inventario y lo que suma cada pieza viven en HeroInventory; CharacterProgression
## entrega sus modificadores a CharacterStats como la fuente "equipment".

signal weapon_changed(weapon: WeaponInstance)

var weapon: WeaponInstance


func equip(new_weapon: WeaponInstance) -> void:
	weapon = new_weapon
	weapon_changed.emit(weapon)


func get_weapon_data() -> WeaponData:
	return weapon.data if weapon else null
