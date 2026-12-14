class_name MasteryConfig
extends Resource
## Ajustes de la maestría de arma (docs/WEAPONS.md, «Maestría»). Todo el
## equilibrio vive aquí: curva, experiencia por golpe y por baja, y las variantes de habilidad.

@export var max_level: int = 5
## Para pasar del nivel n al n+1 hace falta redondear_a_5(xp_base · n^xp_exponent).
@export var xp_base: float = 60.0
@export var xp_exponent: float = 1.5
## Experiencia por cada segundo de ataques acertados: un golpe da
## xp_per_attack_second / ataques por segundo del arma. Así las dagas (rápidas)
## y el mandoble (lento) avanzan al mismo ritmo.
@export var xp_per_attack_second: float = 2.0
## Experiencia fija por cada enemigo derrotado con el arma.
@export var xp_per_kill: int = 8
## Variantes de habilidad (las abre su nodo de talento, TalentData.unlocks_variant; prompt 5).
@export var variants: Array[SkillVariant] = []


func xp_to_next(level: int) -> int:
	if level >= max_level:
		return 0
	return maxi(5, roundi(xp_base * pow(float(level), xp_exponent) / 5.0) * 5)


func variants_for(style: WeaponData.Style, slot: int) -> Array[SkillVariant]:
	var result: Array[SkillVariant] = []
	for variant in variants:
		if variant and variant.style == style and variant.slot == slot:
			result.append(variant)
	return result


func find_variant(id: StringName) -> SkillVariant:
	for variant in variants:
		if variant and variant.id == id:
			return variant
	return null
