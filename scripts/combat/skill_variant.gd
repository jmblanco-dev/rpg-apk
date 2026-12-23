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
## Propiedad de la habilidad → valor nuevo (p. ej. {"dashes": 4}). Con dos puntos se
## cambia una propiedad de un recurso suyo ({"projectile:pierce": true}): ese recurso se
## copia antes, para no tocar el de la habilidad original.
@export var overrides: Dictionary = {}

@export_group("Forma de senda")
## v1.0: si es una FORMA de senda (TalentData.unlocks_form), la senda que la da y la
## habilidad del catálogo que transforma (vacío: la inicial del arma). Las formas no se
## eligen: se aplican solas mientras su nodo esté activo (PlayerSkill.get_skill).
@export var senda: StringName = &""
@export var base_skill: StringName = &""

var _cache: Dictionary = {}


## La habilidad con esta variante aplicada (se reutiliza para la misma original).
func apply(base: WeaponSkill) -> WeaponSkill:
	if base == null:
		return null
	var key := base.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var skill := base.duplicate() as WeaponSkill
	var copied := {}
	for property: Variant in overrides:
		var path := str(property)
		if not ":" in path:
			skill.set(StringName(path), overrides[property])
			continue
		var owner_name := StringName(path.get_slice(":", 0))
		if not copied.has(owner_name):
			var part := skill.get(owner_name) as Resource
			if part == null:
				push_error("SkillVariant %s: «%s» no tiene el recurso «%s»" % [id, base.display_name, owner_name])
				continue
			copied[owner_name] = part.duplicate()
			skill.set(owner_name, copied[owner_name])
		(copied[owner_name] as Resource).set(StringName(path.get_slice(":", 1)), overrides[property])
	if display_name != "":
		skill.display_name = display_name
	if description != "":
		skill.description = description
	skill.variant_id = id
	skill.form_senda = senda
	_cache[key] = skill
	return skill
