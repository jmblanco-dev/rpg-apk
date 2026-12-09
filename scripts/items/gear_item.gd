class_name GearItem
extends RefCounted
## Un objeto concreto que posee el héroe: un arma (WeaponCatalog) o una pieza de
## armadura (ArmorCatalog), con su calidad. Se guarda como {"uid", "id", "q"}.

var uid: String = ""
var id: StringName = &""
var quality: int = WeaponQuality.Grade.COMMON
var weapon: WeaponData
var armor: ArmorData


## null si el id no existe en ningún catálogo.
static func create(item_id: StringName, grade: int = WeaponQuality.Grade.COMMON, item_uid: String = "") -> GearItem:
	var weapon_data := WeaponCatalog.get_default().find(item_id)
	var armor_data: ArmorData = null if weapon_data else ArmorCatalog.get_default().find(item_id)
	if weapon_data == null and armor_data == null:
		return null
	var item := GearItem.new()
	item.uid = item_uid if not item_uid.is_empty() else IdUtil.uuid_v4()
	item.id = item_id
	item.quality = clampi(grade, WeaponQuality.Grade.COMMON, WeaponQuality.Grade.LEGENDARY)
	item.weapon = weapon_data
	item.armor = armor_data
	return item


static func from_dict(data: Variant) -> GearItem:
	if not data is Dictionary:
		return null
	return create(StringName(str(data.get("id", ""))), int(data.get("q", 0)), str(data.get("uid", "")))


func to_dict() -> Dictionary:
	return {"uid": uid, "id": String(id), "q": quality}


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


## Lo que suma a las estadísticas del héroe (las armas aportan su daño aparte).
func modifiers() -> Array[StatModifier]:
	if armor:
		return armor.modifiers_for(quality)
	return []


## Daño por golpe si es un arma (0 si no).
func weapon_damage() -> int:
	return WeaponInstance.create(weapon, quality).get_damage() if weapon else 0


func make_weapon_instance() -> WeaponInstance:
	return WeaponInstance.create(weapon, quality) if weapon else null
