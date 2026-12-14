class_name SkillCatalog
extends Resource
## Habilidades que se desbloquean en las ramas de talentos (resources/progression/skills/catalog.tres).
##
## Cada arma tiene 3 estándar y 2 ultis (decisión v0.46.0): la estándar y la ulti
## iniciales vienen en el propio WeaponData (`skill` y `ultimate`) y las otras tres,
## aquí, cada una con su `id`, su tipo de arma (`style`) y su ranura (`slot`:
## 0 estándar, 1 ulti). Las desbloquea un nodo de talento (TalentData.unlocks_skill)
## y el jugador elige cuál lleva en cada ranura (SkillLoadout).

const DEFAULT_PATH := "res://resources/progression/skills/catalog.tres"

@export var skills: Array[WeaponSkill] = []

static var _default: SkillCatalog
var _by_id: Dictionary = {}


static func get_default() -> SkillCatalog:
	if _default == null:
		_default = load(DEFAULT_PATH) as SkillCatalog if ResourceLoader.exists(DEFAULT_PATH) else SkillCatalog.new()
	return _default


func find(id: StringName) -> WeaponSkill:
	if _by_id.size() != skills.size():
		_by_id.clear()
		for skill in skills:
			if skill:
				_by_id[skill.id] = skill
	return _by_id.get(id)


## Habilidades desbloqueables de un tipo de arma y una ranura.
func for_slot(style: int, slot: int) -> Array[WeaponSkill]:
	var result: Array[WeaponSkill] = []
	for skill in skills:
		if skill and skill.style == style and skill.slot == slot:
			result.append(skill)
	return result
