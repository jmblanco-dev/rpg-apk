class_name GearSlot
extends RefCounted
## Las ocho ranuras de equipo del héroe y cómo se llaman y guardan (docs/EQUIPMENT.md §3).

enum Slot { WEAPON, HEAD, CHEST, HANDS, LEGS, FEET, NECK, RING }

const KEYS := {
	Slot.WEAPON: "weapon", Slot.HEAD: "head", Slot.CHEST: "chest", Slot.HANDS: "hands",
	Slot.LEGS: "legs", Slot.FEET: "feet", Slot.NECK: "neck", Slot.RING: "ring",
}
const NAMES := {
	Slot.WEAPON: "Arma", Slot.HEAD: "Casco", Slot.CHEST: "Pechera", Slot.HANDS: "Guantes",
	Slot.LEGS: "Pantalones", Slot.FEET: "Botas", Slot.NECK: "Collar", Slot.RING: "Anillo",
}
## Claves antiguas que se siguen aceptando al cargar (v0.13.0 tenía «amulet»).
const LEGACY_KEYS := {"amulet": Slot.NECK}


static func all() -> Array[int]:
	return [Slot.WEAPON, Slot.HEAD, Slot.CHEST, Slot.HANDS, Slot.LEGS, Slot.FEET, Slot.NECK, Slot.RING]


static func key(slot: int) -> String:
	return KEYS.get(slot, "")


static func from_key(value: String) -> int:
	for slot: int in KEYS:
		if KEYS[slot] == value:
			return slot
	return LEGACY_KEYS.get(value, -1)


static func display_name(slot: int) -> String:
	return NAMES.get(slot, "?")
