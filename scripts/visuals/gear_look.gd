class_name GearLook
extends RefCounted
## Cómo se nota el equipo en el modelo sin piezas nuevas: las partes que ya trae
## cada personaje (capa, casco/sombrero, ropa, piernas) se tiñen con el color de
## la calidad de la pieza puesta en esa ranura. Lo común no cambia nada.

## Grupo → partes del modelo (sufijo del nombre de la malla) y cuánto se tiñen.
const PARTS := {
	&"head": {"Helmet": 0.55, "HelmetVisor": 0.45, "Hat": 0.55, "BearHat": 0.45, "Hood": 0.5},
	&"chest": {"Cape": 0.6, "Body": 0.28},
	&"legs": {"LegLeft": 0.32, "LegRight": 0.32},
}
## Guantes, botas y accesorios no tienen pieza propia en el modelo: no tiñen.
const SLOT_GROUPS := {GearSlot.Slot.HEAD: &"head", GearSlot.Slot.CHEST: &"chest", GearSlot.Slot.LEGS: &"legs"}


## Grupo → calidad de la pieza puesta (sólo las no comunes).
static func tints(inventory: HeroInventory) -> Dictionary:
	var result := {}
	if inventory == null:
		return result
	for slot: int in SLOT_GROUPS:
		var item := inventory.get_equipped(slot)
		if item and item.quality > WeaponQuality.Grade.COMMON:
			result[SLOT_GROUPS[slot]] = item.quality
	return result


## Color multiplicador de una parte (blanco = sin cambio).
static func tint_for(mesh_name: String, grades: Dictionary) -> Color:
	for group: StringName in PARTS:
		if not grades.has(group):
			continue
		var parts: Dictionary = PARTS[group]
		for suffix: String in parts:
			if mesh_name.ends_with("_" + suffix):
				var target := WeaponQuality.color(grades[group])
				return Color.WHITE.lerp(target.lightened(0.15), parts[suffix])
	return Color.WHITE


## Brillo suave para las piezas épicas y legendarias.
static func glow_for(mesh_name: String, grades: Dictionary) -> float:
	for group: StringName in PARTS:
		if grades.has(group) and grades[group] >= WeaponQuality.Grade.EPIC:
			for suffix: String in PARTS[group]:
				if mesh_name.ends_with("_" + suffix) and suffix in ["Cape", "Helmet", "Hat", "BearHat", "Hood"]:
					return 0.18 if grades[group] == WeaponQuality.Grade.EPIC else 0.3
	return 0.0
