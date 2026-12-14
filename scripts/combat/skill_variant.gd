class_name SkillVariant
extends Resource
## Variante de una habilidad de un tipo de arma. La abre su nodo de talento
## (TalentData.unlocks_variant, prompt 5: la maestría mejora, no desbloquea).
## No es una habilidad nueva: copia la habilidad original del arma
## equipada y cambia algunos de sus parámetros (`overrides`). Así vale para
## cualquier arma de ese tipo y la original no se toca.

@export var id: StringName
## Tipo de arma al que pertenece (WeaponData.Style).
@export var style: WeaponData.Style = WeaponData.Style.SWORD_SHIELD
## Ranura de la habilidad que sustituye (PlayerSkill.Slot: 0 secundaria, 1 principal).
@export var slot: int = 0
@export var display_name: String = ""
@export_multiline var description: String = ""
## Propiedad de la habilidad → valor nuevo (p. ej. {"dashes": 4}).
@export var overrides: Dictionary = {}

var _cache: Dictionary = {}


## La habilidad con esta variante aplicada (se reutiliza para la misma original).
func apply(base: WeaponSkill) -> WeaponSkill:
	if base == null:
		return null
	var key := base.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var skill := base.duplicate() as WeaponSkill
	for property: Variant in overrides:
		skill.set(StringName(str(property)), overrides[property])
	if display_name != "":
		skill.display_name = display_name
	if description != "":
		skill.description = description
	skill.variant_id = id
	_cache[key] = skill
	return skill
