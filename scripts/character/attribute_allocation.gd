class_name AttributeAllocation
extends RefCounted
## Reparto de puntos de atributo. Lógica pura sobre el perfil, sin interfaz.
##
## Cada nivel concede ProgressionConfig.attribute_points_per_level puntos que el
## jugador reparte libremente entre Fuerza, Agilidad, Intelecto y Vitalidad. Así decide
## hacia dónde crece el héroe, sin clases.
##
## Puntos disponibles = ganados por nivel + extra del perfil − asignados.
## Los disponibles no se guardan: se derivan (igual que los de talento).

signal changed

var profile: CharacterProfile
var config: ProgressionConfig


func _init(character: CharacterProfile, progression_config: ProgressionConfig) -> void:
	profile = character
	config = progression_config


func points_earned() -> int:
	return config.attribute_points_at(profile.level) + profile.bonus_attribute_points


func points_spent() -> int:
	var total := 0
	for attribute in Stat.ATTRIBUTES:
		total += allocated(attribute)
	return total


func points_available() -> int:
	return points_earned() - points_spent()


func allocated(attribute: StringName) -> int:
	return int(profile.attributes.get(String(attribute), 0))


## Todos los puntos asignados ({&"strength": 3, …}), para CharacterStats.
func allocated_all() -> Dictionary:
	var result := {}
	for attribute in Stat.ATTRIBUTES:
		result[attribute] = allocated(attribute)
	return result


## "" si el reparto es válido; si no, el motivo. `changes` = {atributo: puntos a sumar}.
## Sólo se suman puntos: para quitarlos está reset().
func check(changes: Dictionary) -> String:
	var total := 0
	for attribute: StringName in changes:
		if not attribute in Stat.ATTRIBUTES:
			return "Atributo desconocido."
		var amount := int(changes[attribute])
		if amount < 0:
			return "No se pueden quitar puntos; usa «Reiniciar»."
		total += amount
	if total == 0:
		return "No hay puntos que asignar."
	if total > points_available():
		return "No tienes suficientes puntos de atributo."
	return ""


## Aplica todo el reparto o nada (atómico).
func apply(changes: Dictionary) -> bool:
	if not check(changes).is_empty():
		return false
	for attribute: StringName in changes:
		var amount := int(changes[attribute])
		if amount > 0:
			profile.attributes[String(attribute)] = allocated(attribute) + amount
	changed.emit()
	return true


## Devuelve todos los puntos asignados. Base de una futura redistribución con coste.
func reset() -> int:
	var refunded := points_spent()
	if refunded == 0:
		return 0
	profile.attributes.clear()
	changed.emit()
	return refunded


## Repara datos cargados: atributos desconocidos, valores negativos o más
## puntos asignados de los ganados (cambio de reglas) → se devuelven todos.
func sanitize() -> bool:
	var changed_any := false
	for key: String in profile.attributes.keys():
		if not StringName(key) in Stat.ATTRIBUTES or int(profile.attributes[key]) <= 0:
			profile.attributes.erase(key)
			changed_any = true
	if points_available() < 0:
		profile.attributes.clear()
		changed_any = true
	return changed_any
