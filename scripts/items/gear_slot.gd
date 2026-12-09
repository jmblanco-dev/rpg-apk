class_name GearSlot
extends RefCounted
## Las seis ranuras de equipo del héroe y cómo se llaman y guardan.

enum Slot { WEAPON, HEAD, CHEST, FEET, RING, AMULET }

const KEYS := {
	Slot.WEAPON: "weapon", Slot.HEAD: "head", Slot.CHEST: "chest",
	Slot.FEET: "feet", Slot.RING: "ring", Slot.AMULET: "amulet",
}
const NAMES := {
	Slot.WEAPON: "Arma", Slot.HEAD: "Casco", Slot.CHEST: "Pechera",
	Slot.FEET: "Botas", Slot.RING: "Anillo", Slot.AMULET: "Amuleto",
}


static func all() -> Array[int]:
	return [Slot.WEAPON, Slot.HEAD, Slot.CHEST, Slot.FEET, Slot.RING, Slot.AMULET]


static func key(slot: int) -> String:
	return KEYS.get(slot, "")


static func from_key(value: String) -> int:
	for slot: int in KEYS:
		if KEYS[slot] == value:
			return slot
	return -1


static func display_name(slot: int) -> String:
	return NAMES.get(slot, "?")
