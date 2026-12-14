extends "res://tests/test_case.gd"
## Cartera, botín y venta.

const G := WeaponQuality.Grade


func _hero() -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, "knight"))


func test_wallet_pays_all_or_nothing() -> void:
	var hero := _hero()
	var wallet := hero.wallet
	wallet.add_gold(100)
	wallet.add_material(&"iron_ore", 3)
	assert_false(wallet.pay(Wallet.Cost.make(50, {&"iron_ore": 5})), "faltan materiales")
	assert_eq(wallet.gold(), 100, "no se cobra nada si no alcanza")
	assert_eq(wallet.material(&"iron_ore"), 3)
	assert_true(wallet.pay(Wallet.Cost.make(50, {&"iron_ore": 3})))
	assert_eq(wallet.gold(), 50)
	assert_eq(wallet.material(&"iron_ore"), 0)
	assert_false(wallet.materials().has(&"iron_ore"), "lo que llega a 0 desaparece")


func test_wallet_survives_save_and_old_saves_start_empty() -> void:
	var hero := _hero()
	hero.wallet.add_gold(42)
	hero.wallet.add_gems(3)
	hero.wallet.add_material(&"slime_gel", 7)
	var loaded := CharacterProgression.create(CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(hero.profile.to_dict()))))
	assert_eq(loaded.wallet.gold(), 42)
	assert_eq(loaded.wallet.gems(), 3)
	assert_eq(loaded.wallet.material(&"slime_gel"), 7)
	var old := SaveSystem.migrate({"schema": 4, "meta": {}, "profile": {"name": "Viejo", "sex": "male"}})
	assert_eq(int(old["schema"]), SaveSystem.SCHEMA_VERSION)
	assert_eq(CharacterProgression.create(CharacterProfile.from_dict(old["profile"])).wallet.gold(), 0)


func test_loot_roll_gives_gold_and_respects_ranks() -> void:
	var table := load("res://resources/economy/loot/slime.tres") as LootTable
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var total_gear := 0
	for i in 400:
		var drop := LootRoll.roll(table, EnemyData.Rank.NORMAL, 3, rng)
		assert_true(drop.gold >= table.gold_min and drop.gold <= table.gold_max)
		total_gear += drop.gear.size()
		for item in drop.gear:
			assert_eq(item.level, 3, "las piezas caen al nivel del héroe")
	assert_true(total_gear > 8 and total_gear < 60, "un enemigo normal suelta equipo a veces (%d de 400)" % total_gear)
	for i in 30:
		var boss := LootRoll.roll(table, EnemyData.Rank.BOSS, 1, rng)
		assert_eq(boss.gear.size(), 1, "un jefe siempre suelta una pieza")
		assert_true(boss.gear[0].quality >= G.RARE, "de calidad Rara o mejor")
		assert_true(boss.materials.has(&"slime_gel"), "y sus materiales")
	assert_eq(LootRoll.roll(null, 0, 1, rng).gold, 0, "sin tabla, sin botín")


func test_collect_loot_and_full_bag_turns_gear_into_gold() -> void:
	var hero := _hero()
	var drop := LootRoll.Drop.new()
	drop.gold = 5
	drop.materials = {&"slime_gel": 2}
	drop.gear.append(GearItem.create(&"iron_helm", G.RARE))
	var kept := hero.collect_loot(drop)
	assert_eq(kept.size(), 1)
	assert_eq(hero.wallet.gold(), 5)
	assert_eq(hero.wallet.material(&"slime_gel"), 2)
	assert_true(hero.inventory.bag.has(kept[0]))
	for i in 60:
		hero.inventory.add(GearItem.create(&"copper_ring"))
	var extra := LootRoll.Drop.new()
	var helm := GearItem.create(&"iron_helm", G.EPIC)
	extra.gear.append(helm)
	assert_eq(hero.collect_loot(extra), [helm] as Array[GearItem], "la mochila no tiene límite")


func test_auto_sell_and_quick_sell() -> void:
	var hero := _hero()
	hero.set_auto_sell(G.COMMON)
	var drop := LootRoll.Drop.new()
	var common := GearItem.create(&"iron_helm", G.COMMON)
	var common_set := GearItem.create(&"stone_helm", G.COMMON)
	var rare := GearItem.create(&"iron_helm", G.RARE)
	drop.gear.append_array([common, common_set, rare])
	var kept := hero.collect_loot(drop)
	assert_eq(kept, [common_set, rare] as Array[GearItem], "se vende la común; la de conjunto no")
	assert_eq(hero.wallet.gold(), common.sell_value())
	var loaded := CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(hero.profile.to_dict())))
	assert_eq(loaded.auto_sell_quality, G.COMMON, "se guarda por partida")
	hero.set_auto_sell(-1)
	var tuned := GearItem.create(&"chain_mail", G.UNCOMMON)
	tuned.set_tuning(0, &"defense")
	var plain := GearItem.create(&"chain_mail", G.UNCOMMON)
	for item in [tuned, plain, GearItem.create(&"copper_ring", G.COMMON)]:
		hero.inventory.add(item)
	var preview := hero.quick_sell_items(G.UNCOMMON)
	assert_eq(preview.size(), 2, "ni afinadas ni de conjunto")
	var before := hero.wallet.gold()
	var gold := hero.quick_sell(G.UNCOMMON)
	assert_eq(hero.wallet.gold(), before + gold)
	assert_true(hero.inventory.owns(tuned) and hero.inventory.owns(common_set) and hero.inventory.owns(rare))
	assert_false(hero.inventory.owns(plain))


func test_selling_only_from_bag() -> void:
	var hero := _hero()
	var helm := GearItem.create(&"iron_helm", G.RARE, "", 3)
	hero.inventory.add(helm)
	assert_eq(helm.sell_value(), (5 + 3 * 2) * 4)
	assert_eq(hero.sell_item(helm), helm.sell_value())
	assert_false(hero.inventory.owns(helm))
	assert_eq(hero.wallet.gold(), helm.sell_value())
	assert_eq(hero.sell_item(hero.inventory.get_weapon()), 0, "lo puesto no se vende")
	assert_true(hero.inventory.get_weapon() != null)


# --- Incursión (prompt de combate) ---------------------------------------------------

func test_raid_death_costs_30_percent_of_gains_only() -> void:
	var hero := _hero()
	var wallet := hero.wallet
	wallet.add_gold(500)
	wallet.add_material(&"iron_ore", 4)
	RaidLedger.begin(hero.story, wallet)
	assert_true(RaidLedger.is_active(hero.story))
	wallet.add_gold(101)
	wallet.add_material(&"iron_ore", 10)
	wallet.add_material(&"slime_gel", 2)
	var lost := RaidLedger.apply_death(hero.story, wallet)
	assert_eq(lost.gold, 30, "30 % de 101, hacia abajo")
	assert_eq(int(lost.materials.get(&"iron_ore", 0)), 3, "sólo de lo ganado en la incursión")
	assert_false(lost.materials.has(&"slime_gel"), "30 % de 2 no llega a 1")
	assert_eq(wallet.gold(), 571)
	assert_eq(wallet.material(&"iron_ore"), 11)
	RaidLedger.clear(hero.story)
	assert_eq(RaidLedger.apply_death(hero.story, wallet).gold, 0, "sin incursión (Plaza, prólogo) no se pierde nada")


func test_raid_start_is_kept_once_begun() -> void:
	var hero := _hero()
	hero.wallet.add_gold(50)
	RaidLedger.begin(hero.story, hero.wallet)
	hero.wallet.add_gold(50)
	RaidLedger.begin(hero.story, hero.wallet)
	assert_eq(RaidLedger.gains(hero.story, hero.wallet).gold, 50, "cambiar de mapa no reinicia la incursión")
