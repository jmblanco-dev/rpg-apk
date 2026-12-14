class_name SkillLoadout
extends RefCounted
## Qué habilidad lleva cada ranura con cada tipo de arma (dentro de CharacterProgression).
##
## Reglas cerradas (sistema de personaje, v0.46.0):
##   - Dos ranuras fijas: 0 = ESTÁNDAR, 1 = ULTI. No se intercambian: una habilidad
##     estándar nunca va en la ranura de ulti ni al revés.
##   - Sólo habilidades del arma equipada: la elección se guarda por tipo de arma y,
##     al cambiar de arma, se ponen las suyas.
##   - Se elige entre las desbloqueadas: la inicial del arma (siempre) y las que
##     abren los nodos de su rama de talentos (SkillCatalog).
## Si un nodo deja de estar activo (reinicio), la ranura vuelve a la inicial.

signal changed(style: int)

const INITIAL := &""

var profile: CharacterProfile
var talents: TalentTree
var catalog: SkillCatalog


func _init(character: CharacterProfile, tree: TalentTree, skill_catalog: SkillCatalog = null) -> void:
	profile = character
	talents = tree
	catalog = skill_catalog if skill_catalog else SkillCatalog.get_default()


## Id elegido (INITIAL = la del arma). Si ya no está desbloqueado, la inicial.
func selected_id(style: int, slot: int) -> StringName:
	var entry: Variant = profile.skills.get(str(style), {})
	var id := StringName(str((entry as Dictionary).get(str(slot), ""))) if entry is Dictionary else INITIAL
	if id != INITIAL and not is_unlocked(style, slot, id):
		return INITIAL
	return id


func is_unlocked(style: int, slot: int, id: StringName) -> bool:
	if id == INITIAL:
		return true
	var skill := catalog.find(id)
	return skill != null and skill.style == style and skill.slot == slot and id in talents.unlocked_skills(style)


## Habilidades que se pueden poner en la ranura con un arma: la inicial y las desbloqueadas.
func options(weapon: WeaponData, slot: int) -> Array[WeaponSkill]:
	var result: Array[WeaponSkill] = []
	if weapon == null:
		return result
	if weapon.get_skill(slot):
		result.append(weapon.get_skill(slot))
	for skill in catalog.for_slot(weapon.style, slot):
		if is_unlocked(weapon.style, slot, skill.id):
			result.append(skill)
	return result


## "" si se pudo; si no, el motivo.
func select(style: int, slot: int, id: StringName) -> String:
	if slot < 0 or slot > 1:
		return "Ranura desconocida."
	if id != INITIAL:
		var skill := catalog.find(id)
		if skill == null:
			return "Habilidad desconocida."
		if skill.style != style:
			return "Esa habilidad es de otra arma."
		if skill.slot != slot:
			return "Una habilidad %s no va en la ranura %s." % ["ulti" if skill.slot == 1 else "estándar", "ulti" if slot == 1 else "estándar"]
		if not is_unlocked(style, slot, id):
			return "Desbloquéala antes en la rama de talentos."
	var entry: Dictionary = profile.skills.get(str(style), {}) if profile.skills.get(str(style), {}) is Dictionary else {}
	entry[str(slot)] = String(id)
	profile.skills[str(style)] = entry
	changed.emit(style)
	return ""


## La habilidad que usa el jugador en la ranura con ese arma (sin variantes, que aplica WeaponMastery).
func resolve(weapon: WeaponData, slot: int) -> WeaponSkill:
	if weapon == null:
		return null
	var id := selected_id(weapon.style, slot)
	if id == INITIAL:
		return weapon.get_skill(slot)
	return catalog.find(id)


## Copia para un set y restauración.
func snapshot() -> Dictionary:
	return profile.skills.duplicate(true)


func restore(data: Dictionary) -> void:
	profile.skills = data.duplicate(true)
	changed.emit(-1)
