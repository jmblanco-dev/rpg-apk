class_name HeroSets
extends RefCounted
## Sets del héroe (sistema de personaje, v0.46.0): hasta MAX_SETS configuraciones
## con nombre libre. Cada una guarda los atributos asignados, los talentos, las
## habilidades elegidas para cada arma, el arma equipada y la armadura puesta.
##
## Decisiones:
##   - Guardar o renombrar un set se puede en cualquier sitio; CARGARLO entero sólo en la
##     base principal (la Plaza del Corazón), como reiniciar atributos y talentos.
##   - v0.75.0: EQUIPAR un set (sólo el arma y la armadura) se puede en cualquier sitio
##     fuera de combate: cambiar de piezas no toca atributos ni talentos.
##   - Se guardan las piezas por su identificador único: si una ya no está (vendida
##     o fundida), esa ranura se deja como esté y se avisa; lo demás se aplica.
##   - Si un set pide más puntos de los que hay (no debería: los puntos sólo suben),
##     no se aplica esa parte y se avisa.
## Se guarda en CharacterProfile.sets (lista de diccionarios).

const MAX_SETS := 5
const MAX_NAME := 18

var _progression: CharacterProgression


func _init(progression: CharacterProgression) -> void:
	_progression = progression


func count() -> int:
	return _progression.profile.sets.size()


func get_set(index: int) -> Dictionary:
	var sets := _progression.profile.sets
	return sets[index] if index >= 0 and index < sets.size() and sets[index] is Dictionary else {}


func set_name(index: int) -> String:
	return str(get_set(index).get("name", "Set %d" % (index + 1)))


## Guarda la configuración actual en `index` (o en uno nuevo con index -1). Devuelve
## el índice usado, o -1 si ya hay MAX_SETS.
func save(index: int, set_label: String = "") -> int:
	var sets := _progression.profile.sets
	if index < 0 or index >= sets.size():
		if sets.size() >= MAX_SETS:
			return -1
		sets.append({})
		index = sets.size() - 1
	var label := _clean_name(set_label)
	if label.is_empty():
		label = set_name(index) if get_set(index).has("name") else "Set %d" % (index + 1)
	sets[index] = snapshot(label)
	_progression.changed.emit()
	return index


func rename(index: int, set_label: String) -> bool:
	var data := get_set(index)
	var label := _clean_name(set_label)
	if data.is_empty() or label.is_empty():
		return false
	data["name"] = label
	_progression.changed.emit()
	return true


func remove(index: int) -> bool:
	if get_set(index).is_empty():
		return false
	_progression.profile.sets.remove_at(index)
	_progression.changed.emit()
	return true


## Configuración actual como diccionario de set.
func snapshot(label: String) -> Dictionary:
	var gear := {}
	for slot: int in _progression.inventory.equipped:
		var item: GearItem = _progression.inventory.equipped[slot]
		if item:
			gear[str(slot)] = item.uid
	return {
		"name": label,
		"attributes": _progression.attributes.allocated_all().duplicate(),
		"talents": _progression.profile.talents.duplicate(),
		"skills": _progression.loadout.snapshot(),
		"gear": gear,
	}


## "" si se puede cargar; si no, el motivo.
func check_load(index: int) -> String:
	if get_set(index).is_empty():
		return "Ese set está vacío."
	if not _progression.at_base:
		return "Los sets sólo se cambian en la Plaza del Corazón."
	if _progression.in_combat:
		return "No puedes cambiar de set en combate."
	return ""


## "" si se puede equipar sólo el arma y la armadura del set (v0.75.0); si no, el motivo.
func check_equip(index: int) -> String:
	if get_set(index).is_empty():
		return "Ese set está vacío."
	if _progression.in_combat:
		return "No puedes cambiar de equipo en combate."
	var gear: Variant = get_set(index).get("gear", {})
	if not (gear is Dictionary) or (gear as Dictionary).is_empty():
		return "Ese set no guarda equipo."
	return ""


## Pone el arma y la armadura del set sin tocar atributos, talentos ni habilidades
## (v0.75.0). Devuelve los avisos, como load_set.
func equip_set(index: int) -> PackedStringArray:
	var warnings: PackedStringArray = []
	var problem := check_equip(index)
	if not problem.is_empty():
		warnings.append(problem)
		return warnings
	warnings.append_array(_equip_gear(get_set(index)))
	_progression.changed.emit()
	return warnings


func _equip_gear(data: Dictionary) -> PackedStringArray:
	var warnings: PackedStringArray = []
	var gear: Variant = data.get("gear", {})
	if gear is Dictionary:
		for key: Variant in gear:
			var item := _progression.inventory.find_by_uid(str(gear[key]))
			if item == null:
				warnings.append("Falta una pieza de %s: se queda la que llevas." % GearSlot.display_name(int(key)))
			elif _progression.inventory.get_equipped(item.slot()) != item:
				_progression.inventory.equip(item)
	return warnings


## Aplica el set. Devuelve los avisos (lista vacía: todo aplicado). Si no se puede
## cargar, devuelve el motivo como único aviso y no cambia nada.
func load_set(index: int) -> PackedStringArray:
	var warnings: PackedStringArray = []
	var problem := check_load(index)
	if not problem.is_empty():
		warnings.append(problem)
		return warnings
	var data := get_set(index)
	var profile := _progression.profile
	# Equipo primero: el arma decide qué talentos valen.
	warnings.append_array(_equip_gear(data))
	# Atributos.
	var attributes: Variant = data.get("attributes", {})
	if attributes is Dictionary:
		var total := 0
		for key: Variant in attributes:
			total += maxi(0, int(attributes[key]))
		if total <= _progression.attributes.points_earned():
			profile.attributes.clear()
			for key: Variant in attributes:
				if int(attributes[key]) > 0:
					profile.attributes[str(key)] = int(attributes[key])
			_progression.attributes.changed.emit()
		else:
			warnings.append("Los atributos del set piden más puntos de los que tienes.")
	# Talentos (se validan con las reglas de siempre).
	var talents: Variant = data.get("talents", {})
	if talents is Dictionary:
		var before := profile.talents.duplicate()
		profile.talents.clear()
		for key: Variant in talents:
			if int(talents[key]) > 0:
				profile.talents[str(key)] = int(talents[key])
		var sanitized := _progression.talents.sanitize()
		if sanitized and profile.talents.is_empty() and not (talents as Dictionary).is_empty():
			profile.talents = before
			warnings.append("Los talentos del set ya no son válidos: se quedan los actuales.")
		_progression.talents.changed.emit()
	# Habilidades elegidas.
	var skills: Variant = data.get("skills", {})
	if skills is Dictionary:
		_progression.loadout.restore(skills)
	_progression.changed.emit()
	return warnings


static func _clean_name(value: String) -> String:
	return value.strip_edges().substr(0, MAX_NAME)
