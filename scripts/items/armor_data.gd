class_name ArmorData
extends Resource
## Una pieza de armadura o accesorio (casco, pechera, botas, anillo, amuleto).
## Sólo da estadísticas: los modificadores base se multiplican por la calidad.

@export var id: StringName
@export var display_name: String = ""
@export var slot: GearSlot.Slot = GearSlot.Slot.HEAD
@export_multiline var description: String = ""
@export var modifiers: Array[StatModifier] = []


## Modificadores con la calidad aplicada. Las estadísticas enteras (vida,
## defensa…) se redondean para no enseñar decimales.
func modifiers_for(grade: int) -> Array[StatModifier]:
	var factor := WeaponQuality.stat_multiplier(grade)
	var result: Array[StatModifier] = []
	for modifier in modifiers:
		if modifier == null:
			continue
		var scaled := modifier.scaled(factor)
		if Stat.INFO.has(scaled.stat) and Stat.INFO[scaled.stat][1] == Stat.Format.INTEGER:
			scaled.value = roundf(scaled.value)
		result.append(scaled)
	return result
