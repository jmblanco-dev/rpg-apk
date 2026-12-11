class_name StarterKit
extends RefCounted
## Equipo con el que empieza cada héroe (también las partidas anteriores al inventario).
## VERSION sube cuando el kit cambia: las partidas con un kit anterior reciben lo nuevo (top_up).
##
## - Puesto: el arma afín de su clase (HeroOrigin) y la ropa de su clase (OUTFITS):
##   piezas comunes de verdad, que se ven en el héroe y se cambian por otras.
## - Mochila: vacía; lo demás llega como botín. Mientras test_wardrobe esté activo,
##   trae una pieza de cada armadura y arma para probar cómo se ven.

const G := WeaponQuality.Grade
const VERSION := 3

## Pruebas: la mochila trae TODO el equipo. Poner a false antes de abrir el juego
## al público. (Los tests lo apagan para comprobar el kit real.)
static var test_wardrobe: bool = true

## Clase → su ropa inicial (cabeza, torso, manos, piernas y pies).
const OUTFITS := {
	"knight": [&"squire_helm", &"squire_plate", &"squire_gauntlets", &"squire_greaves", &"squire_sabatons"],
	"barbarian": [&"bear_hat", &"hide_harness", &"hide_bracers", &"hide_breeches", &"hide_boots"],
	"mage": [&"apprentice_hat", &"apprentice_robe", &"apprentice_sleeves", &"apprentice_breeches", &"apprentice_boots"],
	"ranger": [&"scout_tunic", &"scout_gloves", &"scout_breeches", &"scout_boots"],
	"rogue": [&"rogue_hood", &"rogue_jerkin", &"rogue_gloves", &"rogue_breeches", &"rogue_boots"],
}


## Clase → arma con la que empieza. El Explorador, hasta que exista el arco, con espada.
const START_WEAPON := {
	"knight": &"knight_sword",
	"barbarian": &"greatsword",
	"rogue": &"twin_daggers",
	"mage": &"arcane_staff",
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


## Partidas con un kit anterior: reciben lo que se añadió después (sin tocar lo que tienen).
static func top_up(inventory: HeroInventory, from_version: int, profile: CharacterProfile = null) -> void:
	if from_version < 2:
		var pants := GearItem.create(&"traveler_pants")
		if inventory.get_equipped(GearSlot.Slot.LEGS) == null:
			inventory.equipped[GearSlot.Slot.LEGS] = pants
		else:
			inventory.bag.append(pants)
		for entry: Array in [[&"leather_gloves", G.UNCOMMON], [&"duelist_gloves", G.MYTHIC], [&"iron_greaves", G.RARE]]:
			inventory.bag.append(GearItem.create(entry[0], entry[1]))
	if from_version < 3:
		# La ropa de su clase: se pone donde no hay nada; lo demás, a la mochila.
		for id: StringName in outfit_ids(profile.get_look() if profile else "knight"):
			var item := GearItem.create(id)
			if inventory.get_equipped(item.slot()) == null:
				inventory.equipped[item.slot()] = item
			else:
				inventory.bag.append(item)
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
			inventory.bag.append(GearItem.create(armor.id))
	for weapon: WeaponData in WeaponCatalog.get_default().weapons:
		if weapon and not owned.has(weapon.variant_id):
			inventory.bag.append(GearItem.create(weapon.variant_id, G.EPIC if weapon.advanced else G.COMMON))
