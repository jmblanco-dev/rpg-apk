class_name HeroOrigin
extends RefCounted
## Afinidad de arma de cada clase (docs/PROGRESSION.md, «Orígenes»). Por ahora la
## clase es el aspecto elegido al crear el héroe (`CharacterProfile.look`).
##
## La afinidad acelera la progresión, no da poder: +25 % de experiencia de
## maestría con el arma afín. Todas las armas se pueden usar y dominar.

const XP_BONUS := 0.25

## look → arma afín. El Explorador tendrá el arco (todavía no existe).
const AFFINITY := {
	"knight": WeaponData.Style.SWORD_SHIELD,
	"barbarian": WeaponData.Style.GREATSWORD,
	"rogue": WeaponData.Style.DAGGERS,
	"rogue_hooded": WeaponData.Style.DAGGERS,
	"mage": WeaponData.Style.STAFF,
}
## Clases cuya arma aún no está en el juego: look → nombre del arma.
const PENDING := {
	"ranger": "Arco",
}


static func has_affinity(look: String) -> bool:
	return AFFINITY.has(look)


## Arma afín, o -1 si la clase no tiene (o su arma aún no existe).
static func affinity(look: String) -> int:
	return int(AFFINITY.get(look, -1))


## Multiplicadores para WeaponMastery.xp_multipliers.
static func xp_multipliers(look: String) -> Dictionary:
	if not has_affinity(look):
		return {}
	return {affinity(look): 1.0 + XP_BONUS}


## Nombre del arma afín para la interfaz ("" si no hay ninguna).
static func affinity_name(look: String) -> String:
	if has_affinity(look):
		return WeaponsTab.style_name(affinity(look) as WeaponData.Style)
	return str(PENDING.get(look, ""))


## Texto para la creación de héroe.
static func describe(look: String) -> String:
	var weapon := affinity_name(look)
	if weapon.is_empty():
		return "Sin afinidad de arma."
	if has_affinity(look):
		return "Afinidad: %s · +%d %% de experiencia de maestría con ella." % [weapon, roundi(XP_BONUS * 100.0)]
	return "Afinidad: %s (llegará con esa arma). Mientras, progresa igual con todas." % weapon
