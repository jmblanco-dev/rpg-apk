class_name HeroInventory
extends RefCounted
## Mochila y equipo puesto del héroe. Vive dentro del perfil (`profile.inventory`)
## y lo reescribe en cada cambio, así el guardado no necesita saber nada de él.
##
##   profile.inventory = {
##     "kit": 3,                                   ← versión del equipo inicial recibido
##     "bag": [{"uid", "id", "q", "lv", "t"}, …],
##     "equipped": {"weapon": {…}, "head": {…}, …},
##   }
## El arma nunca queda vacía. `profile.equipped_weapon` se mantiene al día
## (lo usan el jugador, la ficha y las partidas antiguas).

## Algo del equipo puesto o de la mochila ha cambiado.
signal changed
## Ha cambiado lo que hay en una ranura.
signal slot_changed(slot: int)

## La mochila no tiene límite (docs/EQUIPMENT.md §8): las piezas sobrantes son el
## material de fusión, y la venta rápida y la venta al recoger mantienen el orden.

var bag: Array[GearItem] = []
## GearSlot.Slot → GearItem
var equipped: Dictionary = {}

var _profile: CharacterProfile
var _kit_version: int = 0


func _init(profile: CharacterProfile) -> void:
	_profile = profile
	if profile.inventory.is_empty():
		StarterKit.fill(self, profile)
	else:
		_load(profile.inventory)
	_kit_version = StarterKit.VERSION
	_ensure_weapon()
	_store()


# --- Consultas -------------------------------------------------------------------

func get_equipped(slot: int) -> GearItem:
	return equipped.get(slot)


func get_weapon() -> GearItem:
	return equipped.get(GearSlot.Slot.WEAPON)


func owns(item: GearItem) -> bool:
	return bag.has(item) or equipped.values().has(item)


## Tiene una pieza con ese id (en la mochila o puesta).
func owns_id(item_id: StringName) -> bool:
	if find_in_bag(item_id) != null:
		return true
	for item: GearItem in equipped.values():
		if item and item.id == item_id:
			return true
	return false


## La pieza con ese identificador único (en la mochila o puesta), o null.
func find_by_uid(item_uid: String) -> GearItem:
	if item_uid.is_empty():
		return null
	for item in bag:
		if item.uid == item_uid:
			return item
	for item: GearItem in equipped.values():
		if item and item.uid == item_uid:
			return item
	return null


## Piezas que usa algún Set guardado (HeroSets): identificador único → nombre del set.
## Una pieza guardada que no se lleva puesta está en la mochila como cualquier otra: la
## forja y la venta rápida la respetan (GearSpares).
func saved_uids() -> Dictionary:
	var result := {}
	for index in _profile.sets.size():
		var entry: Variant = _profile.sets[index]
		if not entry is Dictionary:
			continue
		var gear: Variant = (entry as Dictionary).get("gear", {})
		if not gear is Dictionary:
			continue
		for key: Variant in gear:
			var item_uid := str(gear[key])
			if not item_uid.is_empty() and not result.has(item_uid):
				result[item_uid] = str((entry as Dictionary).get("name", "Set %d" % (index + 1)))
	return result


func find_in_bag(item_id: StringName) -> GearItem:
	var best: GearItem = null
	for item in bag:
		if item.id == item_id and (best == null or item.quality > best.quality):
			best = item
	return best


## Suma de lo que aporta todo el equipo puesto.
func build_modifiers() -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	for slot: int in equipped:
		result.append_array((equipped[slot] as GearItem).modifiers())
	result.append_array(set_modifiers())
	return result


## Piezas puestas de cada conjunto que cuentan (Épicas o mejores): id → número.
func set_counts() -> Dictionary:
	var counts := {}
	var catalog := GearSetCatalog.get_default()
	for slot: int in equipped:
		var item := equipped[slot] as GearItem
		var gear_set := catalog.for_item(item.id)
		if gear_set and GearSet.counts(item):
			counts[gear_set.id] = int(counts.get(gear_set.id, 0)) + 1
	return counts


## Bonificaciones de conjunto activas (cada umbral se suma una sola vez).
func set_modifiers() -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	var counts := set_counts()
	for id: StringName in counts:
		result.append_array(GearSetCatalog.get_default().find(id).modifiers_for(int(counts[id])))
	return result


## Efectos de 6 piezas activos (conjuntos avanzados): [{passive, tier}]. Hace falta el
## conjunto entero en Épica o mejor y, si va ligado a un arma, llevar una de ese estilo.
## El nivel del efecto lo marca la pieza de menor calidad: ascender una sola no basta.
func set_effects() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var counts := set_counts()
	var weapon := get_weapon()
	for id: StringName in counts:
		var gear_set := GearSetCatalog.get_default().find(id)
		if gear_set.effect == null or int(counts[id]) < GearSet.THRESHOLDS[-1]:
			continue
		if gear_set.style >= 0 and (weapon == null or weapon.weapon == null or int(weapon.weapon.style) != gear_set.style):
			continue
		var lowest := WeaponQuality.Grade.MYTHIC
		for slot: int in equipped:
			var item := equipped[slot] as GearItem
			if gear_set.pieces.has(item.id):
				lowest = mini(lowest, item.quality)
		result.append({"passive": gear_set.effect, "tier": GearPassive.tier(lowest)})
	return result


## Comparación con lo que hay puesto en su ranura: stat → [con este, con el actual].
## Sólo los modificadores de la pieza (no las estadísticas finales). Incluye la afinación.
static func compare(candidate: GearItem, current: GearItem) -> Dictionary:
	return _compare(candidate.modifiers() if candidate else [], current.modifiers() if current else [])


## Igual, pero sólo las estadísticas principales (la afinación se enseña aparte).
static func compare_base(candidate: GearItem, current: GearItem) -> Dictionary:
	return _compare(_base_modifiers(candidate), _base_modifiers(current))


static func _base_modifiers(item: GearItem) -> Array[StatModifier]:
	if item and item.armor:
		return item.armor.modifiers_for(item.quality, item.level)
	return []


static func _compare(candidate_mods: Array, current_mods: Array) -> Dictionary:
	var totals := {}
	for modifier: StatModifier in candidate_mods:
		totals[modifier.stat] = [_sum(totals, modifier.stat, 0) + modifier.value, 0.0]
	for modifier: StatModifier in current_mods:
		var pair: Array = totals.get(modifier.stat, [0.0, 0.0])
		totals[modifier.stat] = [pair[0], pair[1] + modifier.value]
	return totals


static func _sum(totals: Dictionary, stat: StringName, index: int) -> float:
	return (totals[stat] as Array)[index] if totals.has(stat) else 0.0


# --- Cambios -----------------------------------------------------------------------

## Mete en la mochila. false sólo si no hay objeto.
func add(item: GearItem) -> bool:
	if item == null:
		return false
	bag.append(item)
	_store()
	changed.emit()
	return true


## Avisa de que una pieza cambió por dentro (nivel, calidad, afinación): se guarda
## y, si está puesta, se recalculan las estadísticas.
func item_changed(item: GearItem) -> void:
	_store()
	changed.emit()
	if item and get_equipped(item.slot()) == item:
		slot_changed.emit(item.slot())


## Pone o quita el candado de una pieza propia (puesta o de la mochila). false si no es suya.
func set_locked(item: GearItem, on: bool) -> bool:
	if item == null or not owns(item):
		return false
	if item.locked != on:
		item.locked = on
		_store()
		changed.emit()
	return true


## Quita de la mochila (para venderlo). false si no está en la mochila: lo puesto no se toca.
func remove_from_bag(item: GearItem) -> bool:
	if item == null or not bag.has(item):
		return false
	bag.erase(item)
	_store()
	changed.emit()
	return true


## Se pone un objeto de la mochila; lo que había en su ranura vuelve a la mochila.
## "" si se hizo; si no, el motivo.
func equip(item: GearItem) -> String:
	if item == null or not bag.has(item):
		return "Ese objeto no está en la mochila."
	var slot := item.slot()
	var previous: GearItem = equipped.get(slot)
	bag.erase(item)
	equipped[slot] = item
	if previous:
		bag.append(previous)
	_store()
	slot_changed.emit(slot)
	changed.emit()
	return ""


## Se quita lo de una ranura y va a la mochila. "" si se hizo; si no, el motivo.
func unequip(slot: int) -> String:
	if slot == GearSlot.Slot.WEAPON:
		return "Siempre llevas un arma: cámbiala por otra."
	var item: GearItem = equipped.get(slot)
	if item == null:
		return "No llevas nada ahí."
	equipped.erase(slot)
	bag.append(item)
	_store()
	slot_changed.emit(slot)
	changed.emit()
	return ""


# --- Guardado ----------------------------------------------------------------------

func to_dict() -> Dictionary:
	var stored_bag: Array = []
	for item in bag:
		stored_bag.append(item.to_dict())
	var stored_equipped := {}
	for slot: int in equipped:
		stored_equipped[GearSlot.key(slot)] = (equipped[slot] as GearItem).to_dict()
	return {"kit": _kit_version, "bag": stored_bag, "equipped": stored_equipped}


## Tolerante: objetos desconocidos se descartan; uno en la ranura equivocada vuelve a la mochila.
func _load(data: Dictionary) -> void:
	var raw_bag: Variant = data.get("bag", [])
	if raw_bag is Array:
		for entry: Variant in raw_bag:
			var item := GearItem.from_dict(entry)
			if item:
				bag.append(item)
	var raw_equipped: Variant = data.get("equipped", {})
	if raw_equipped is Dictionary:
		for key: Variant in raw_equipped:
			var slot := GearSlot.from_key(str(key))
			var item := GearItem.from_dict(raw_equipped[key])
			if item == null or slot < 0:
				continue
			if item.slot() == slot and not equipped.has(slot):
				equipped[slot] = item
			else:
				bag.append(item)


## Sin arma puesta: la del perfil (partidas antiguas) o la primera del catálogo.
func _ensure_weapon() -> void:
	if equipped.has(GearSlot.Slot.WEAPON):
		return
	var item := find_in_bag(StringName(_profile.equipped_weapon))
	if item:
		bag.erase(item)
	else:
		item = GearItem.create(StringName(_profile.equipped_weapon))
	if item == null:
		var fallback := WeaponCatalog.get_default().get_fallback()
		item = GearItem.create(fallback.variant_id) if fallback else null
	if item:
		equipped[GearSlot.Slot.WEAPON] = item


func _store() -> void:
	_profile.inventory = to_dict()
	var weapon := get_weapon()
	if weapon:
		_profile.equipped_weapon = String(weapon.id)
