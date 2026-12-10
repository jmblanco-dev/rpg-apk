class_name StarterKit
extends RefCounted
## Equipo con el que empieza cada héroe (también las partidas anteriores al inventario).
## VERSION sube cuando el kit cambia: las partidas con un kit anterior reciben lo nuevo (top_up).
##
## - Puesto: el arma afín de su clase (HeroOrigin), túnica y botas comunes.
## - Mochila: SUMINISTRO DE PRUEBA. Mientras no haya botín ni tienda, el héroe trae
##   las demás armas y algunas piezas de varias calidades para probar el inventario.
##   Se quitará cuando los enemigos suelten objetos.

const G := WeaponQuality.Grade
const VERSION := 2

const WORN := [[&"traveler_tunic", G.COMMON], [&"traveler_pants", G.COMMON], [&"worn_boots", G.COMMON]]

const TEST_SUPPLY := [
	[&"leather_cap", G.UNCOMMON],
	[&"leather_gloves", G.UNCOMMON],
	[&"duelist_gloves", G.MYTHIC],
	[&"iron_greaves", G.RARE],
	[&"iron_helm", G.COMMON],
	[&"chain_mail", G.RARE],
	[&"swift_boots", G.UNCOMMON],
	[&"copper_ring", G.COMMON],
	[&"ember_ring", G.RARE],
	[&"glow_amulet", G.UNCOMMON],
	[&"sun_amulet", G.EPIC],
]

## Clase → arma con la que empieza. El Explorador, hasta que exista el arco, con espada.
const START_WEAPON := {
	"knight": &"knight_sword",
	"barbarian": &"greatsword",
	"rogue": &"twin_daggers",
	"rogue_hooded": &"twin_daggers",
	"mage": &"arcane_staff",
}


static func start_weapon(look: String) -> StringName:
	return START_WEAPON.get(look, StringName(CharacterProfile.DEFAULT_WEAPON))


## Llena un inventario vacío. Una partida anterior que había elegido otra arma la conserva.
static func fill(inventory: HeroInventory, profile: CharacterProfile) -> void:
	var weapon_id := start_weapon(profile.get_look())
	if profile.equipped_weapon != CharacterProfile.DEFAULT_WEAPON and GearItem.create(StringName(profile.equipped_weapon)):
		weapon_id = StringName(profile.equipped_weapon)
	var weapon := GearItem.create(weapon_id)
	if weapon == null:
		weapon = GearItem.create(StringName(CharacterProfile.DEFAULT_WEAPON))
	inventory.equipped[GearSlot.Slot.WEAPON] = weapon
	for entry: Array in WORN:
		var item := GearItem.create(entry[0], entry[1])
		inventory.equipped[item.slot()] = item
	for other in WeaponCatalog.get_default().weapons:
		if other.variant_id != weapon.id:
			inventory.bag.append(GearItem.create(other.variant_id))
	for entry: Array in TEST_SUPPLY:
		inventory.bag.append(GearItem.create(entry[0], entry[1]))


## Partidas con un kit anterior: reciben lo que se añadió después (sin tocar lo que tienen).
static func top_up(inventory: HeroInventory, from_version: int) -> void:
	if from_version < 2:
		var pants := GearItem.create(&"traveler_pants")
		if inventory.get_equipped(GearSlot.Slot.LEGS) == null:
			inventory.equipped[GearSlot.Slot.LEGS] = pants
		elif not inventory.is_bag_full():
			inventory.bag.append(pants)
		for entry: Array in [[&"leather_gloves", G.UNCOMMON], [&"duelist_gloves", G.MYTHIC], [&"iron_greaves", G.RARE]]:
			if not inventory.is_bag_full():
				inventory.bag.append(GearItem.create(entry[0], entry[1]))
