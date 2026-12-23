class_name TalentTree
extends RefCounted
## Reparto de puntos de talento. Lógica pura sobre el perfil, sin interfaz.
##
## Puntos disponibles = ganados por nivel (ProgressionConfig) + extra del perfil − invertidos.
## Los disponibles no se guardan: se derivan. Así, si cambia la configuración,
## ninguna partida queda con puntos imposibles.
##
## Reglas del sistema de personaje (v0.46.0):
##   - Una rama por arma; todas cuestan TalentCatalog.BRANCH_POINTS.
##   - Se pueden repartir puntos entre ramas, pero sólo se puede COMPLETAR una
##     (al nivel máximo hay justo los puntos de una rama; además se comprueba aquí).
##   - Los modificadores de un nodo sólo valen con un arma de su rama, salvo los
##     generales (TalentData.general). Ver build_modifiers().
##   - Los nodos que piden atributos quedan inactivos si ya no se cumplen.
##   - Desbloquear (habilidades y variantes) es SÓLO del árbol; la maestría mejora (prompt 5).
##   - v1.0: cada rama se bifurca en dos SENDAS (SendaData). Se sigue una: con un nodo de
##     una senda, los de la otra no se pueden aprender. Llenar la rama = tronco + una senda.
## TODO(prompt 5, pendiente — no implementar sin que lo pida el usuario): nodos mixtos que piden puntos en DOS
## atributos a la vez, para builds híbridas (docs/PENDING.md).

signal changed

var profile: CharacterProfile
var catalog: TalentCatalog
var config: ProgressionConfig
## Valor base de un atributo (inicial + asignados, sin equipo). Lo pone CharacterProgression.
var attribute_lookup: Callable


func _init(character: CharacterProfile, talent_catalog: TalentCatalog, progression_config: ProgressionConfig) -> void:
	profile = character
	catalog = talent_catalog
	config = progression_config


func points_earned() -> int:
	return config.talent_points_at(profile.level) + profile.bonus_talent_points


func points_spent() -> int:
	var total := 0
	for key: String in profile.talents:
		var talent := catalog.find(StringName(key))
		if talent:
			total += int(profile.talents[key]) * talent.cost
	return total


func points_available() -> int:
	return points_earned() - points_spent()


func rank(id: StringName) -> int:
	return int(profile.talents.get(String(id), 0))


func path_points(path: int, except: StringName = &"") -> int:
	var total := 0
	for talent in catalog.in_path(path):
		if talent.id != except:
			total += rank(talent.id) * talent.cost
	return total


func is_path_complete(path: int) -> bool:
	var full := catalog.path_max_ranks(path)
	return full > 0 and path_points(path) >= full


## Rama completa (o -1).
func completed_path() -> int:
	for path in TalentCatalog.PATHS:
		if is_path_complete(path):
			return path
	return -1


## ¿Cumple ahora los atributos que pide el talento?
func meets_attributes(talent: TalentData) -> bool:
	for attribute: StringName in talent.required_attributes:
		if _attribute(attribute) < int(talent.required_attributes[attribute]):
			return false
	return true


## "" si se puede invertir un punto más; si no, el motivo (para la interfaz).
## `ignore_points`: sólo requisitos (nivel, rama, talentos previos), no los puntos libres.
func check_invest(id: StringName, ignore_points: bool = false) -> String:
	var talent := catalog.find(id)
	if talent == null:
		return "Talento desconocido."
	if not config.is_unlocked(&"talents", profile.level):
		return "Se desbloquea en el nivel %d." % config.unlock_level(&"talents")
	if rank(id) >= talent.max_rank:
		return "Rango máximo."
	if profile.level < talent.required_level:
		return "Requiere nivel %d." % talent.required_level
	if path_points(talent.path, id) < talent.required_path_points:
		return "Requiere %d puntos en la rama %s." % [talent.required_path_points, TalentData.path_name(talent.path)]
	for required in talent.required_talents:
		if rank(required) <= 0:
			var other := catalog.find(required)
			return "Requiere «%s»." % (other.display_name if other else String(required))
	if not meets_attributes(talent):
		return talent.describe_requirements() + "."
	# v1.0: una senda por rama. Con un nodo de una, los de la otra quedan cerrados.
	if talent.senda != &"":
		var followed := chosen_senda(talent.path)
		if followed != &"" and followed != talent.senda:
			var other_senda := catalog.senda(followed)
			return "Ya sigues la otra senda (%s). Para cambiar, reinicia los talentos en la Plaza." % (other_senda.display_name if other_senda else String(followed))
	# Sólo una rama completa: el punto que llenaría una segunda no se puede poner.
	var done := completed_path()
	if done >= 0 and done != int(talent.path) and path_points(talent.path) + talent.cost >= catalog.path_max_ranks(talent.path):
		return "Ya completaste la rama %s: no se pueden completar dos." % TalentData.path_name(done)
	if not ignore_points and points_available() < talent.cost:
		return "No tienes puntos de talento."
	return ""


func can_invest(id: StringName) -> bool:
	return check_invest(id).is_empty()


## Requisitos cumplidos (aunque ahora no haya puntos para invertir).
func is_reachable(id: StringName) -> bool:
	return check_invest(id, true).is_empty()


func invest(id: StringName) -> bool:
	if not can_invest(id):
		return false
	profile.talents[String(id)] = rank(id) + 1
	changed.emit()
	return true


## Devuelve todos los puntos (gratis).
func reset() -> int:
	var refunded := points_spent()
	if profile.talents.is_empty():
		return 0
	profile.talents.clear()
	changed.emit()
	return refunded


# --- Sendas (v1.0, docs/TALENTS.md) --------------------------------------------------

## La senda que el héroe sigue en esa rama: la de cualquier nodo de senda con puntos.
## Vacío si aún no ha elegido.
func chosen_senda(path: int) -> StringName:
	for talent in catalog.in_path(path):
		if talent.senda != &"" and rank(talent.id) > 0:
			return talent.senda
	return &""


## La senda cuya regla está aprendida y activa para ese tipo de arma (o null).
func active_senda(style: int) -> SendaData:
	var data := catalog.senda(chosen_senda(style))
	if data == null or not is_active(catalog.find(data.rule_talent)):
		return null
	return data


## La forma que una senda da a esa habilidad del catálogo (`skill_id` vacío: la inicial
## del arma en esa ranura), si su nodo está aprendido y activo. null si no hay.
func active_form(style: int, skill_id: StringName, slot: int = 0) -> SkillVariant:
	for talent: TalentData in catalog.form_nodes(style):
		if not is_active(talent):
			continue
		var form := catalog.form(talent.unlocks_form)
		if form and form.base_skill == skill_id and form.slot == slot:
			return form
	return null


## ¿Hay un nodo aprendido y activo que abra esa variante de habilidad?
func has_variant(variant_id: StringName) -> bool:
	for talent in catalog.talents:
		if talent and talent.unlocks_variant == variant_id and is_active(talent):
			return true
	return false


## ¿El talento está aprendido y activo (atributos cumplidos)?
func is_active(talent: TalentData) -> bool:
	return talent != null and rank(talent.id) > 0 and meets_attributes(talent)


## Modificadores de los talentos que valen con el arma `style` equipada (fuente
## "talents" de CharacterStats): los de su rama y los generales de cualquier rama.
func build_modifiers(style: int = -1) -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	for key: String in profile.talents:
		var talent := catalog.find(StringName(key))
		if talent and (style < 0 or talent.applies_to(style)) and is_active(talent):
			result.append_array(talent.modifiers_for_rank(int(profile.talents[key])))
	return result


## Habilidades desbloqueadas de un tipo de arma (ids de SkillCatalog).
func unlocked_skills(style: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for talent in catalog.in_path(style):
		if talent.is_skill_node() and is_active(talent):
			result.append(talent.unlocks_skill)
	return result


## Repara datos cargados: quita talentos que ya no existen, recorta rangos y,
## si se han invertido más puntos de los disponibles (cambio de reglas) o hay dos
## ramas completas, los devuelve todos. Devuelve true si cambió algo.
func sanitize() -> bool:
	var changed_any := false
	for key: String in profile.talents.keys():
		var talent := catalog.find(StringName(key))
		var current := int(profile.talents[key])
		if talent == null or current <= 0:
			profile.talents.erase(key)
			changed_any = true
		elif current > talent.max_rank:
			profile.talents[key] = talent.max_rank
			changed_any = true
	var complete := 0
	for path in TalentCatalog.PATHS:
		if is_path_complete(path):
			complete += 1
	if points_available() < 0 or complete > 1 or _has_two_sendas():
		profile.talents.clear()
		changed_any = true
	return changed_any


## Puntos en las dos sendas de una misma rama (datos de antes de un cambio de reglas).
func _has_two_sendas() -> bool:
	for path in TalentCatalog.PATHS:
		var seen: StringName = &""
		for talent in catalog.in_path(path):
			if talent.senda == &"" or rank(talent.id) <= 0:
				continue
			if seen != &"" and seen != talent.senda:
				return true
			seen = talent.senda
	return false


func _attribute(attribute: StringName) -> int:
	if attribute_lookup.is_valid():
		return int(attribute_lookup.call(attribute))
	return 5 + int(profile.attributes.get(String(attribute), 0))
