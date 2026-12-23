class_name StarterKit
extends RefCounted
## Equipo con el que empieza cada héroe (también las partidas anteriores al inventario).
## VERSION: versión del kit inicial (se guarda en el inventario como «kit»).
##
## - Puesto: el arma afín de su clase (HeroOrigin) y la ropa de su clase (OUTFITS):
##   piezas comunes de verdad, que se ven en el héroe y se cambian por otras.
## - Mochila: vacía; lo demás llega como botín. Mientras test_wardrobe esté activo,
##   trae una pieza de cada armadura y arma para probar cómo se ven.

const G := WeaponQuality.Grade
const VERSION := 3

## Pruebas: la mochila trae TODO el equipo. Apagado: los héroes nuevos empiezan
## sólo con su kit (sus pruebas lo encienden un momento).
static var test_wardrobe: bool = false

## Clase → su ropa inicial (cabeza, torso, manos, piernas y pies).
const OUTFITS := {
	"knight": [&"squire_helm", &"squire_plate", &"squire_gauntlets", &"squire_greaves", &"squire_sabatons"],
	"barbarian": [&"bear_hat", &"hide_harness", &"hide_bracers", &"hide_breeches", &"hide_boots"],
	"mage": [&"apprentice_hat", &"apprentice_robe", &"apprentice_sleeves", &"apprentice_breeches", &"apprentice_boots"],
	"ranger": [&"scout_tunic", &"scout_gloves", &"scout_breeches", &"scout_boots"],
	"rogue": [&"rogue_hood", &"rogue_jerkin", &"rogue_gloves", &"rogue_breeches", &"rogue_boots"],
}


## Clase → arma con la que empieza.
const START_WEAPON := {
	"knight": &"knight_sword",
	"barbarian": &"greatsword",
	"rogue": &"twin_daggers",
	"mage": &"arcane_staff",
	"ranger": &"hunter_bow",
}


static func start_weapon(look: String) -> StringName:
	return START_WEAPON.get(look, StringName(CharacterProfile.DEFAULT_WEAPON))


static func outfit_ids(look: String) -> Array:
	return OUTFITS.get(look, OUTFITS["knight"])


## Llena un inventario vacío. Una partida anterior que había elegido otra arma la conserva.
static func fill(inventory: HeroInventory, profile: CharacterProfile) -> void:
	var weapon_id := start_weapon(profile.get_look())
	if profile.equipped_weapon != CharacterProfile.DEFAULT_WEAPON and GearItem.create(StringName(profile.equipped_weapon)):
		weapon_id = StringName(profile.equipped_weapon)
	var weapon := GearItem.create(weapon_id)
	if weapon == null:
		weapon = GearItem.create(StringName(CharacterProfile.DEFAULT_WEAPON))
	inventory.equipped[GearSlot.Slot.WEAPON] = weapon
	for id: StringName in outfit_ids(profile.get_look()):
		var item := GearItem.create(id)
		inventory.equipped[item.slot()] = item
	if test_wardrobe:
		_add_wardrobe(inventory)


## Una pieza de cada armadura y cada arma (las avanzadas, épicas). Sólo pruebas.
static func _add_wardrobe(inventory: HeroInventory) -> void:
	var owned := {}
	for item: GearItem in inventory.bag:
		owned[item.id] = true
	for item: GearItem in inventory.equipped.values():
		owned[item.id] = true
	for armor: ArmorData in ArmorCatalog.get_default().items:
		if armor and not owned.has(armor.id):
			var advanced := GearSetCatalog.get_default().for_item(armor.id)
			inventory.bag.append(GearItem.create(armor.id, G.EPIC if advanced and advanced.advanced else G.COMMON))
	for weapon: WeaponData in WeaponCatalog.get_default().weapons:
		if weapon and not owned.has(weapon.variant_id):
			inventory.bag.append(GearItem.create(weapon.variant_id, G.EPIC if weapon.advanced else G.COMMON))
