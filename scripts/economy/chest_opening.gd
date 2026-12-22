class_name ChestOpening
extends RefCounted
## Abre cofres de gemas de forma transaccional (docs/EQUIPMENT.md §9):
## - Si algo impide abrirlo (faltan gemas), no se cobra nada.
## - El azar sale de una semilla guardada en el perfil: reiniciar la app no cambia
##   el resultado siguiente. Tras abrir, la semilla avanza y se guarda con el resto.
## - Garantía por cofre: tras varias aperturas sin una pieza alta, la siguiente la asegura.
## Perfil: profile.chests = {"seed": int, "pity": {id: aperturas sin pieza alta}}.
## TODO(prompt 5, pendiente — no implementar sin que lo pida el usuario): gacha/tienda ampliada (vitrinas,
## rotaciones, más cofres). Sólo con gemas ganadas jugando: ningún poder puede venir del
## pago, ni dinero real, anuncios o SDK de pago (docs/PENDING.md).

const MATERIALS: Array[StringName] = [&"iron_ore", &"slime_gel", &"spore_dust"]
const FRAGMENT := &"wild_fragment"


class Result:
	extends RefCounted
	var chest: ChestData
	var item: GearItem
	var gold: int = 0
	## id → cantidad
	var materials: Dictionary = {}
	var fragments: int = 0
	## La pieza alta salió por la garantía.
	var guaranteed: bool = false


static func pity(progression: CharacterProgression, chest: ChestData) -> int:
	var state := _state(progression)
	return int((state["pity"] as Dictionary).get(String(chest.id), 0))


## Aperturas que faltan para la garantía (0 = la siguiente la asegura; -1 = sin garantía).
static func pity_left(progression: CharacterProgression, chest: ChestData) -> int:
	if chest.pity_after <= 0:
		return -1
	return maxi(0, chest.pity_after - pity(progression, chest))


## "" si se puede abrir; si no, el motivo.
static func check(progression: CharacterProgression, chest: ChestData) -> String:
	if chest == null:
		return "Ese cofre no existe."
	if is_locked(progression, chest):
		return "Se abre al recuperar el Cristal de Vida del Templo del Bosque."
	if progression.wallet.gems() < chest.cost_gems:
		return "Te faltan %d gemas." % (chest.cost_gems - progression.wallet.gems())
	return ""


## v0.51.0: un cofre cuya calidad mínima de garantía pasa del tope de la región
## (GearForge.quality_cap) está cerrado: el Legendario, hasta acabar la región 1.
static func is_locked(progression: CharacterProgression, chest: ChestData) -> bool:
	return chest != null and chest.pity_quality > GearForge.quality_cap(progression)


## Lo abre. Devuelve null (sin cobrar nada) si no se puede: ver check().
static func open(progression: CharacterProgression, chest: ChestData) -> Result:
	if not check(progression, chest).is_empty():
		return null
	var state := _state(progression)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(state["seed"])
	var result := Result.new()
	result.chest = chest
	var misses := pity(progression, chest)
	var forced := chest.pity_after > 0 and misses >= chest.pity_after
	if forced or rng.randf() < chest.gear_chance:
		var grade := _roll_quality(chest, rng)
		if forced and grade < chest.pity_quality:
			grade = chest.pity_quality
			result.guaranteed = true
		# Nunca por encima del tope de la región (v0.51.0).
		grade = mini(grade, GearForge.quality_cap(progression))
		var pool := gear_pool(progression)
		result.item = GearItem.create(pool[rng.randi_range(0, pool.size() - 1)], grade, "", progression.profile.level)
	else:
		result.gold = rng.randi_range(chest.gold_min, chest.gold_max)
		for i in rng.randi_range(chest.materials_min, chest.materials_max):
			var id := MATERIALS[rng.randi_range(0, MATERIALS.size() - 1)]
			result.materials[id] = int(result.materials.get(id, 0)) + 1
	if rng.randf() < chest.fragment_chance:
		result.fragments = chest.fragments
	# Cobro y entrega (ya comprobado que cabe y alcanza).
	progression.wallet.pay(Wallet.Cost.make(0, {}, chest.cost_gems))
	if result.item:
		progression.inventory.add(result.item)
	if result.gold > 0:
		progression.wallet.add_gold(result.gold)
	for id: StringName in result.materials:
		progression.wallet.add_material(id, int(result.materials[id]))
	if result.fragments > 0:
		progression.wallet.add_material(FRAGMENT, result.fragments)
	var high := result.item != null and result.item.quality >= chest.pity_quality
	(state["pity"] as Dictionary)[String(chest.id)] = 0 if high else misses + 1
	state["seed"] = rng.randi()
	progression.profile.chests = state
	return result


## v1.0: piezas que puede traer un cofre: toda la armadura y sólo las armas del estilo que
## lleva el héroe (antes salía un arco a quien jugaba con mandoble, y la garantía se
## gastaba en una pieza que no usaría).
static func gear_pool(progression: CharacterProgression) -> Array[StringName]:
	var pool := LootRoll.all_gear_ids()
	var worn := progression.inventory.get_weapon()
	if worn == null or worn.weapon == null:
		return pool
	var catalog := WeaponCatalog.get_default()
	return pool.filter(func(id: StringName) -> bool:
		var weapon := catalog.find(id)
		return weapon == null or weapon.style == worn.weapon.style)


static func _roll_quality(chest: ChestData, rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for weight in chest.quality_weights:
		total += maxf(0.0, weight)
	var pick := rng.randf() * total
	for grade in chest.quality_weights.size():
		pick -= maxf(0.0, chest.quality_weights[grade])
		if pick < 0.0:
			return grade
	return WeaponQuality.Grade.COMMON


## Estado guardado, con semilla nueva si aún no había.
static func _state(progression: CharacterProgression) -> Dictionary:
	var state := progression.profile.chests
	if not state.has("seed"):
		state["seed"] = randi()
	if not state.get("pity") is Dictionary:
		state["pity"] = {}
	progression.profile.chests = state
	return state
