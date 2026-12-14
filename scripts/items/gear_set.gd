class_name GearSet
extends Resource
## Conjunto de piezas (docs/EQUIPMENT.md §7). Bonificaciones con 2, 4 y 6 piezas
## puestas; sólo cuentan las Épicas o mejores (se pueden mezclar calidades). Cada
## conjunto tiene 6 piezas en 6 de las 7 ranuras de armadura y accesorios: el arma
## no cuenta y siempre queda una ranura libre para combinar.
## TODO(prompt 5, pendiente — no implementar sin que lo pida el usuario): sets de armadura avanzados
## que se mejoran como las armas avanzadas (ascender con esencias y fragmentos; docs/PENDING.md).

const THRESHOLDS: Array[int] = [2, 4, 6]
const MIN_QUALITY := WeaponQuality.Grade.EPIC

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var color: Color = Color(0.9, 0.8, 0.5)
## Ids de sus piezas (ArmorCatalog).
@export var pieces: Array[StringName] = []
@export var bonus_2: Array[StatModifier] = []
@export var bonus_4: Array[StatModifier] = []
@export var bonus_6: Array[StatModifier] = []


static func counts(item: GearItem) -> bool:
	return item != null and item.quality >= MIN_QUALITY


func bonus(threshold: int) -> Array[StatModifier]:
	match threshold:
		2: return bonus_2
		4: return bonus_4
		6: return bonus_6
	var none: Array[StatModifier] = []
	return none


## Todas las bonificaciones activas con `count` piezas (cada umbral una sola vez).
func modifiers_for(count: int) -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	for threshold in THRESHOLDS:
		if count >= threshold:
			result.append_array(bonus(threshold))
	return result


## «+20 Vida · +3 Defensa»
func describe_bonus(threshold: int) -> String:
	var parts: PackedStringArray = []
	for modifier in bonus(threshold):
		parts.append("%s %s" % [Stat.format_amount(modifier.stat, modifier.op, modifier.value), Stat.display_name(modifier.stat)])
	return " · ".join(parts)


## La ranura de armadura que el conjunto deja libre.
func free_slot() -> int:
	var used: Array[int] = []
	for piece_id in pieces:
		var armor := ArmorCatalog.get_default().find(piece_id)
		if armor:
			used.append(armor.slot)
	for slot in GearSlot.all():
		if slot != GearSlot.Slot.WEAPON and not used.has(slot):
			return slot
	return -1
