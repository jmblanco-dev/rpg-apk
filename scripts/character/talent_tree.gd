class_name TalentTree
extends RefCounted
## Reparto de puntos de talento. Lógica pura sobre el perfil, sin interfaz.
##
## Puntos disponibles = ganados por nivel (ProgressionConfig) + extra del perfil − invertidos.
## Los disponibles no se guardan: se derivan. Así, si cambia la configuración,
## ninguna partida queda con puntos imposibles.
## Los caminos se combinan libremente: un requisito sólo pide puntos en el
## mismo camino, nunca completar otra rama.

signal changed

var profile: CharacterProfile
var catalog: TalentCatalog
var config: ProgressionConfig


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


func path_points(path: TalentData.Path, except: StringName = &"") -> int:
	var total := 0
	for talent in catalog.in_path(path):
		if talent.id != except:
			total += rank(talent.id) * talent.cost
	return total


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
		return "Requiere %d puntos en el camino %s." % [talent.required_path_points, TalentData.path_name(talent.path).to_lower()]
	for required in talent.required_talents:
		if rank(required) <= 0:
			var other := catalog.find(required)
			return "Requiere «%s»." % (other.display_name if other else String(required))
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


## Devuelve todos los puntos. Base para la futura redistribución (con coste o sin él).
func reset() -> int:
	var refunded := points_spent()
	if profile.talents.is_empty():
		return 0
	profile.talents.clear()
	changed.emit()
	return refunded


## Modificadores de todos los talentos invertidos (fuente "talents" de CharacterStats).
func build_modifiers() -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	for key: String in profile.talents:
		var talent := catalog.find(StringName(key))
		if talent:
			result.append_array(talent.modifiers_for_rank(int(profile.talents[key])))
	return result


## Repara datos cargados: quita talentos que ya no existen, recorta rangos y,
## si se han invertido más puntos de los disponibles (cambio de reglas), los
## devuelve todos. Devuelve true si cambió algo.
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
	if points_available() < 0:
		profile.talents.clear()
		changed_any = true
	return changed_any
