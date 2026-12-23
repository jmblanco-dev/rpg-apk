class_name GearSet
extends Resource
## Conjunto de piezas (docs/EQUIPMENT.md §7). Bonificaciones con 2, 4 y 6 piezas
## puestas; sólo cuentan las Épicas o mejores (se pueden mezclar calidades). Cada
## conjunto tiene 6 piezas en 6 de las 7 ranuras de armadura y accesorios: el arma
## no cuenta y siempre queda una ranura libre para combinar.
##
## Conjuntos avanzados (`advanced`, docs/EQUIPMENT.md §7c): uno por clase y región. Sus piezas
## no salen al azar: cada una tiene una fuente fija en su región (SetRewards), siempre Épica,
## y se ascienden con la esencia del Draco (GearForge). Con 6 piezas, además de sus
## estadísticas, dan un efecto de combate (`effect`) que sólo funciona con su arma (`style`).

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
@export_group("Avanzado")
@export var advanced: bool = false
## Región a la que pertenece (WorldRegions) y esencia con la que se asciende.
@export var region: StringName
@export var essence_id: StringName
## Arma a la que va ligado (WeaponData.Style; -1 = ninguna).
@export var style: int = -1
## Efecto con 6 piezas: una pasiva de equipo cuyo nivel lo marca la pieza de menor calidad.
@export var effect: GearPassive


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


## Efecto de 6 piezas a esa calidad: «Savia de asta: Al bloquear con el escudo, recuperas
## el 4 % de tu vida. Enfriamiento 8 s. Sólo con espada y escudo.» ("" si no tiene).
func describe_effect(quality: int = MIN_QUALITY) -> String:
	if effect == null:
		return ""
	var text := "%s: %s" % [effect.display_name, effect.describe(quality)]
	if style >= 0:
		text += " Sólo con %s." % WeaponsTab.style_name(style as WeaponData.Style).to_lower()
	return text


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
