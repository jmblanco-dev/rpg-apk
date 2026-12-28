class_name GearItem
extends RefCounted
## Un objeto concreto que posee el héroe: un arma (WeaponCatalog) o una pieza de
## armadura (ArmorCatalog), con su calidad, su nivel y su afinación.
## Se guarda como {"uid", "id", "q", "lv", "t", "lk"} (lv, t y lk sólo si no son los de partida).

var uid: String = ""
var id: StringName = &""
var quality: int = WeaponQuality.Grade.COMMON
var level: int = 1
## Estadística elegida en cada hueco de afinación (&"" = libre). Tantos como da la calidad.
var tunings: Array[StringName] = []
## Candado: el jugador la guarda. No se vende ni se gasta como material hasta quitárselo
## (HeroInventory.set_locked). Se puede llevar puesta, mejorar y usar de base.
var locked: bool = false
var weapon: WeaponData
var armor: ArmorData


## null si el id no existe en ningún catálogo.
static func create(item_id: StringName, grade: int = WeaponQuality.Grade.COMMON, item_uid: String = "", item_level: int = 1) -> GearItem:
	var weapon_data := WeaponCatalog.get_default().find(item_id)
	var armor_data: ArmorData = null if weapon_data else ArmorCatalog.get_default().find(item_id)
	if weapon_data == null and armor_data == null:
		return null
	var item := GearItem.new()
	item.uid = item_uid if not item_uid.is_empty() else IdUtil.uuid_v4()
	item.id = item_id
	item.quality = clampi(grade, WeaponQuality.Grade.COMMON, WeaponQuality.Grade.MYTHIC)
	item.weapon = weapon_data
	item.armor = armor_data
	item.level = clampi(item_level, 1, weapon_data.max_level if weapon_data else 99)
	item.fit_tunings()
	return item


static func from_dict(data: Variant) -> GearItem:
	if not data is Dictionary:
		return null
	var item := create(StringName(str(data.get("id", ""))), int(data.get("q", 0)), str(data.get("uid", "")), int(data.get("lv", 1)))
	var raw_tunings: Variant = data.get("t", [])
	if item and raw_tunings is Array:
		for i in mini(item.tunings.size(), (raw_tunings as Array).size()):
			item.set_tuning(i, StringName(str(raw_tunings[i])))
	if item:
		item.locked = bool(data.get("lk", false))
	return item


func to_dict() -> Dictionary:
	var data := {"uid": uid, "id": String(id), "q": quality}
	if level > 1:
		data["lv"] = level
	if tunings.any(func(stat: StringName) -> bool: return stat != &""):
		data["t"] = tunings.map(func(stat: StringName) -> String: return String(stat))
	if locked:
		data["lk"] = true
	return data


## Ajusta los huecos a la calidad (al crear o al cambiar de calidad); conserva los ya elegidos.
func fit_tunings() -> void:
	var count := WeaponQuality.tuning_slots(quality)
	while tunings.size() < count:
		tunings.append(&"")
	tunings.resize(count)


## Pone una estadística en un hueco (&"" lo deja libre). "" si se hizo; si no, el motivo.
func set_tuning(index: int, stat: StringName) -> String:
	if index < 0 or index >= tunings.size():
		return "Esta pieza no tiene ese hueco."
	if stat != &"":
		if not GearTuning.allowed_for(self).has(stat):
			return "Eso no se puede afinar en %s." % GearSlot.display_name(slot()).to_lower()
		for i in tunings.size():
			if i != index and tunings[i] == stat:
				return "Ya tiene esa estadística en otro hueco."
	tunings[index] = stat
	return ""


## Huecos libres.
func free_tunings() -> int:
	return tunings.count(&"")


## Huecos con una estadística puesta.
func tuned_count() -> int:
	return tunings.size() - free_tunings()


func is_weapon() -> bool:
	return weapon != null


func slot() -> int:
	return GearSlot.Slot.WEAPON if weapon else armor.slot


func display_name() -> String:
	return weapon.display_name if weapon else armor.display_name


func description() -> String:
	return weapon.description if weapon else armor.description


func quality_name() -> String:
	return WeaponQuality.display_name(quality)


func color() -> Color:
	return WeaponQuality.color(quality)


## Lo que suma a las estadísticas del héroe: principales (armadura) + afinación.
## El daño del arma no está aquí: va por WeaponInstance.get_damage().
func modifiers() -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	if armor:
		result.append_array(armor.modifiers_for(quality, level))
	result.append_array(tuning_modifiers())
	return result


func tuning_modifiers() -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	for stat in tunings:
		if stat != &"":
			result.append(GearTuning.modifier(stat, quality))
	return result


## Daño por golpe si es un arma (0 si no).
func weapon_damage() -> int:
	return make_weapon_instance().get_damage() if weapon else 0


## Oro que se recibe al venderla (o si llega con la mochila llena).
func sell_value() -> int:
	const BY_QUALITY: Array[int] = [1, 2, 4, 8, 16, 32]
	return (5 + 3 * (level - 1)) * BY_QUALITY[clampi(quality, 0, BY_QUALITY.size() - 1)]


func make_weapon_instance() -> WeaponInstance:
	return WeaponInstance.create(weapon, quality, level) if weapon else null
