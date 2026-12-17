class_name LootRoll
extends RefCounted
## Tira el botín de un enemigo. Sin nodos: recibe la tabla, el rango y un RNG.
## Subjefes y jefes multiplican el oro, sueltan equipo más a menudo y de más calidad.

const ELITE_GOLD := 3.0
const BOSS_GOLD := 10.0
const ELITE_GEAR_CHANCE := 0.45
## Calidad mínima garantizada.
const ELITE_MIN_QUALITY := WeaponQuality.Grade.UNCOMMON
const BOSS_MIN_QUALITY := WeaponQuality.Grade.RARE
## Nivel de mundo (WorldRegions, fase D): cada cristal recuperado suma a las Épicas y a
## las Legendarias este tanto del peso total de la tabla. La Mítica nunca sale de botín.
const WORLD_EPIC_SHARE := 0.02
const WORLD_LEGENDARY_SHARE := 0.005


## Resultado de una tirada (antes de entregarlo).
class Drop:
	extends RefCounted
	var gold: int = 0
	## id → cantidad
	var materials: Dictionary = {}
	var gear: Array[GearItem] = []


static func roll(table: LootTable, rank: int, hero_level: int, rng: RandomNumberGenerator, world_level: int = 0) -> Drop:
	var drop := Drop.new()
	if table == null:
		return drop
	var gold := rng.randi_range(table.gold_min, maxi(table.gold_min, table.gold_max))
	match rank:
		EnemyData.Rank.ELITE:
			gold = roundi(gold * ELITE_GOLD)
		EnemyData.Rank.BOSS:
			gold = roundi(gold * BOSS_GOLD)
	drop.gold = gold
	for entry: Dictionary in table.materials:
		var chance := float(entry.get("chance", 0.0))
		if rank != EnemyData.Rank.NORMAL:
			chance = 1.0
		if rng.randf() < chance:
			var amount := rng.randi_range(int(entry.get("min", 1)), maxi(int(entry.get("min", 1)), int(entry.get("max", 1))))
			var id := StringName(str(entry.get("id", "")))
			drop.materials[id] = int(drop.materials.get(id, 0)) + amount
	var gear_chance := table.gear_chance
	var min_quality := WeaponQuality.Grade.COMMON
	match rank:
		EnemyData.Rank.ELITE:
			gear_chance = maxf(gear_chance, ELITE_GEAR_CHANCE)
			min_quality = ELITE_MIN_QUALITY
		EnemyData.Rank.BOSS:
			gear_chance = 1.0
			min_quality = BOSS_MIN_QUALITY
	if rng.randf() < gear_chance:
		var item := GearItem.create(_pick_gear(table, rng), maxi(min_quality, _pick_quality(table, rng, world_level)), "", hero_level)
		if item:
			drop.gear.append(item)
	return drop


## Todas las piezas que existen (armas y armadura).
static func all_gear_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for weapon in WeaponCatalog.get_default().weapons:
		if not weapon.advanced:
			ids.append(weapon.variant_id)
	for armor in ArmorCatalog.get_default().items:
		if not armor.unique:
			ids.append(armor.id)
	return ids


static func _pick_gear(table: LootTable, rng: RandomNumberGenerator) -> StringName:
	var pool := table.gear_pool if not table.gear_pool.is_empty() else all_gear_ids()
	return pool[rng.randi_range(0, pool.size() - 1)]


static func _pick_quality(table: LootTable, rng: RandomNumberGenerator, world_level: int = 0) -> int:
	var weights := quality_weights(table, world_level)
	var total := 0.0
	for weight in weights:
		total += weight
	if total <= 0.0:
		return WeaponQuality.Grade.COMMON
	var pick := rng.randf() * total
	for grade in weights.size():
		pick -= weights[grade]
		if pick < 0.0:
			return grade
	return WeaponQuality.Grade.COMMON


## Pesos de calidad de la tabla con el nivel de mundo aplicado (sin negativos).
static func quality_weights(table: LootTable, world_level: int = 0) -> PackedFloat32Array:
	var weights := PackedFloat32Array()
	var total := 0.0
	for weight in table.quality_weights:
		weights.append(maxf(0.0, weight))
		total += maxf(0.0, weight)
	if world_level <= 0 or total <= 0.0:
		return weights
	while weights.size() <= WeaponQuality.Grade.LEGENDARY:
		weights.append(0.0)
	weights[WeaponQuality.Grade.EPIC] += total * WORLD_EPIC_SHARE * world_level
	weights[WeaponQuality.Grade.LEGENDARY] += total * WORLD_LEGENDARY_SHARE * world_level
	return weights
