extends "res://tests/test_case.gd"
## Gemas y cofres: sólo se ganan jugando, se abren de forma transaccional, la
## semilla guardada fija el resultado y la garantía funciona.

const G := WeaponQuality.Grade


func _hero() -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, "knight"))


func _chest(id: StringName) -> ChestData:
	return ChestCatalog.get_default().find(id)


func test_catalog_and_odds_add_up() -> void:
	var catalog := ChestCatalog.get_default()
	assert_eq(catalog.chests.size(), 3)
	for chest in catalog.chests:
		var total := 0.0
		for entry: Array in chest.odds():
			if not String(entry[0]).begins_with("+"):
				total += float(entry[1])
		assert_true(absf(total - 1.0) < 0.001, "%s: las probabilidades suman 100 %%" % chest.id)
		assert_true(chest.cost_gems > 0)
	assert_eq(_chest(&"legendary").gear_chance, 1.0, "el legendario siempre da pieza")


func test_cannot_open_without_gems_and_nothing_is_charged() -> void:
	var hero := _hero()
	var chest := _chest(&"adventurer")
	hero.wallet.add_gems(4)
	assert_eq(ChestOpening.check(hero, chest), "Te faltan 6 gemas.")
	assert_true(ChestOpening.open(hero, chest) == null)
	assert_eq(hero.wallet.gems(), 4, "no se cobra")


func test_saved_seed_fixes_the_next_result() -> void:
	var hero := _hero()
	hero.wallet.add_gems(100)
	ChestOpening.pity(hero, _chest(&"magic"))
	var saved := hero.profile.to_dict()
	var first := ChestOpening.open(hero, _chest(&"magic"))
	assert_eq(hero.wallet.gems(), 70)
	# «Reiniciar la app»: el mismo guardado da el mismo resultado.
	var again_hero := CharacterProgression.create(CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(saved))))
	var again := ChestOpening.open(again_hero, _chest(&"magic"))
	assert_eq(_describe(again), _describe(first), "mismo resultado tras reiniciar")
	var next := ChestOpening.open(hero, _chest(&"magic"))
	assert_true(int(hero.profile.chests["seed"]) != int(saved["chests"]["seed"]), "la semilla avanza")
	assert_true(next != null)


func test_pity_guarantees_a_high_piece() -> void:
	var hero := _hero()
	var chest := _chest(&"adventurer")
	hero.wallet.add_gems(10 * 40)
	var since_high := 0
	var worst := 0
	for i in 40:
		var result := ChestOpening.open(hero, chest)
		hero.inventory.bag.clear()
		if result.item and result.item.quality >= chest.pity_quality:
			since_high = 0
		else:
			since_high += 1
		worst = maxi(worst, since_high)
	assert_true(worst <= chest.pity_after, "nunca más de %d seguidas sin pieza Rara (%d)" % [chest.pity_after, worst])


## v0.51.0: el cofre Legendario está cerrado hasta acabar la región 1, y ningún cofre da
## más calidad que el tope de la región.
func test_region_cap_locks_and_clamps_chests() -> void:
	var hero := _hero()
	hero.wallet.add_gems(2000)
	assert_true(ChestOpening.is_locked(hero, _chest(&"legendary")), "en la región 1 el Legendario está cerrado")
	assert_false(ChestOpening.check(hero, _chest(&"legendary")).is_empty())
	assert_true(ChestOpening.open(hero, _chest(&"legendary")) == null and hero.wallet.gems() == 2000, "y no cobra")
	for i in 40:
		var result := ChestOpening.open(hero, _chest(&"magic"))
		assert_true(result.item == null or result.item.quality <= G.EPIC, "el Mágico no pasa de Épica")
	hero.story.reach(&"chapter1_done")
	assert_false(ChestOpening.is_locked(hero, _chest(&"legendary")), "al acabar la región se abre")


func test_forge_cap_by_region() -> void:
	var hero := _hero()
	assert_eq(GearForge.quality_cap(hero), G.EPIC, "región 1: Épica")
	hero.wallet.add_gold(99999)
	var base := GearItem.create(&"iron_helm", G.EPIC)
	for item in [base, GearItem.create(&"iron_helm", G.EPIC), GearItem.create(&"iron_helm", G.EPIC)]:
		hero.inventory.add(item)
	assert_false(GearForge.fuse(hero, base).is_empty(), "tres Épicas no se funden en la región 1")
	assert_eq(base.quality, G.EPIC)
	hero.story.reach(&"chapter1_done")
	assert_eq(GearForge.quality_cap(hero), G.LEGENDARY, "acabada la región: Legendaria")
	assert_eq(GearForge.fuse(hero, base), "")
	assert_eq(base.quality, G.LEGENDARY)
	for item in [GearItem.create(&"iron_helm", G.LEGENDARY), GearItem.create(&"iron_helm", G.LEGENDARY)]:
		hero.inventory.add(item)
	assert_false(GearForge.fuse(hero, base).is_empty(), "la Mítica no se alcanza aún")


func test_legendary_never_gives_advanced_weapons() -> void:
	var hero := _hero()
	hero.story.reach(&"chapter1_done")
	var chest := _chest(&"legendary")
	hero.wallet.add_gems(80 * 30)
	for i in 30:
		var result := ChestOpening.open(hero, chest)
		assert_true(result.item.quality >= G.EPIC)
		assert_false(GearForge.is_advanced(result.item), "las avanzadas sólo salen de su jefe")
		hero.inventory.bag.clear()


func test_fragments_cover_missing_essence() -> void:
	var hero := _hero()
	hero.story.reach(&"chapter2_done")
	var reward := BossRewards.claim(hero, &"ash_stag")
	hero.wallet.add_gold(1000)
	hero.wallet.add_material(&"sylvaryn_scale", 10)
	hero.wallet.add_material(ChestOpening.FRAGMENT, 1)
	assert_false(GearForge.ascend(hero, reward.weapon).is_empty(), "10 + 1 no llega a 12")
	hero.wallet.add_material(ChestOpening.FRAGMENT, 1)
	assert_eq(GearForge.ascend(hero, reward.weapon), "")
	assert_eq(hero.wallet.material(&"sylvaryn_scale"), 0)
	assert_eq(hero.wallet.material(ChestOpening.FRAGMENT), 0)


func test_gems_only_from_achievements_and_secrets_once() -> void:
	var hero := _hero()
	var achievement := GemRewards.boss_achievement(&"slime_king")
	assert_eq(GemRewards.claim(hero, achievement), 20, "logro: primer Rey Limo")
	assert_eq(GemRewards.claim(hero, achievement), 0, "un logro se cobra una vez")
	assert_eq(GemRewards.claim(hero, &"arena_rocks"), 10, "secreto")
	assert_eq(GemRewards.claim(hero, &"arena_rocks"), 0)
	assert_eq(GemRewards.claim(hero, &"no_existe"), 0)
	assert_eq(hero.wallet.gems(), 30)
	var again := CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(hero.profile.to_dict())))
	assert_true(again.gem_awards.has("arena_rocks"), "se guarda lo cobrado")
	for id: StringName in ArenaBuilder.SECRET_SPOTS:
		assert_true(GemRewards.SECRETS.has(id), "%s tiene recompensa" % id)
	# Subir de nivel no da gemas.
	var leveler := _hero()
	leveler.grant_xp(5000)
	assert_eq(leveler.wallet.gems(), 0)




func test_treasure_chest_roll() -> void:
	var chest := TreasureChest.new()
	chest.rng.seed = 5
	for i in 20:
		var drop := chest.roll()
		assert_true(drop.gold >= TreasureChest.GOLD.x and drop.gold <= TreasureChest.GOLD.y)
	chest.free()


func _describe(result: ChestOpening.Result) -> String:
	if result.item:
		return "%s|%d|%d" % [result.item.id, result.item.quality, result.fragments]
	return "%d|%s|%d" % [result.gold, str(result.materials), result.fragments]


## v1.0: las armas de los cofres de gemas son del estilo que lleva el héroe.
func test_gem_chest_weapons_match_worn_style() -> void:
	var hero := _hero()
	var worn := hero.inventory.get_weapon()
	assert_true(worn != null, "el héroe empieza con arma")
	for id: StringName in ChestOpening.gear_pool(hero):
		var weapon := WeaponCatalog.get_default().find(id)
		if weapon:
			assert_eq(weapon.style, worn.weapon.style, "%s es de otro estilo" % id)
