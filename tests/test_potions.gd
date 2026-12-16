extends "res://tests/test_case.gd"
## Regeneración de vida y maná, pociones y botica (v0.62.0).

var progression: CharacterProgression


func before_each() -> void:
	progression = CharacterProgression.create(CharacterProfile.create("Aria", CharacterProfile.Sex.FEMALE))


# --- Regeneración --------------------------------------------------------------------

func test_mana_regen_is_slow_and_grows_with_intellect() -> void:
	var stats := progression.stats
	var start := stats.get_value(Stat.MANA_REGEN)
	assert_true(start > 0.0 and start < 2.0, "el maná se recupera despacio (%.2f/s, antes 6)" % start)
	progression.grant_xp(5000)
	assert_eq(progression.allocate_attributes({Stat.INTELLECT: 10}), "")
	assert_true(stats.get_value(Stat.MANA_REGEN) > start, "el Intelecto sube la regeneración de maná")
	# Llenar la barra entera lleva casi un minuto o más: se nota lo que se gasta.
	assert_true(stats.get_value(Stat.MAX_ENERGY) / stats.get_value(Stat.MANA_REGEN) > 45.0, "la barra no se llena en segundos")


func test_health_regen_has_a_base_for_every_weapon() -> void:
	var stats := progression.stats
	stats.set_weapon_style(WeaponData.Style.GREATSWORD)
	var greatsword := stats.get_value(Stat.HEALTH_REGEN)
	assert_true(greatsword > 0.0, "todas las armas regeneran algo de vida")
	stats.set_weapon_style(WeaponData.Style.SWORD_SHIELD)
	assert_true(stats.get_value(Stat.HEALTH_REGEN) > greatsword, "la espada suma la Vitalidad")


func test_regen_stats_can_be_tuned_on_gear() -> void:
	assert_true(GearTuning.is_allowed(GearSlot.Slot.CHEST, &"health_regen"), "el pecho afina regeneración de vida")
	assert_true(GearTuning.is_allowed(GearSlot.Slot.NECK, &"mana_regen"), "el collar afina regeneración de maná")
	assert_eq(Stat.display_name(Stat.MANA_REGEN), "Regeneración de maná")


# --- Pociones ------------------------------------------------------------------------

func test_new_belt_starts_full() -> void:
	var belt := progression.potions
	assert_eq(belt.capacity(), 3)
	assert_eq(belt.count(PotionBelt.HEALTH), 3)
	assert_eq(belt.count(PotionBelt.MANA), 3)
	assert_eq(belt.refill_price(), 0)


func test_consume_buy_and_cap() -> void:
	var belt := progression.potions
	var wallet := progression.wallet
	assert_true(belt.consume(PotionBelt.HEALTH))
	assert_true(belt.consume(PotionBelt.HEALTH))
	assert_eq(belt.count(PotionBelt.HEALTH), 1)
	assert_eq(belt.refill_price(), 2 * PotionBelt.PRICE)
	assert_eq(belt.buy(PotionBelt.HEALTH, 5, wallet), 0, "sin oro no se compra")
	wallet.add_gold(PotionBelt.PRICE)
	assert_eq(belt.buy(PotionBelt.HEALTH, 5, wallet), 1, "sólo las que se pueden pagar")
	assert_eq(wallet.gold(), 0)
	wallet.add_gold(1000)
	assert_eq(belt.buy(PotionBelt.HEALTH, 5, wallet), 1, "y nunca más del tope")
	assert_eq(belt.count(PotionBelt.HEALTH), 3)
	assert_eq(wallet.gold(), 1000 - PotionBelt.PRICE)


func test_upgrades_cost_gold_and_change_the_numbers() -> void:
	var belt := progression.potions
	var wallet := progression.wallet
	var heal := belt.potency(PotionBelt.HEALTH)
	assert_false(belt.upgrade(PotionBelt.POTENCY, wallet), "sin oro no se mejora")
	wallet.add_gold(5000)
	assert_true(belt.upgrade(PotionBelt.POTENCY, wallet))
	assert_true(belt.potency(PotionBelt.HEALTH) > heal, "Potencia: cura más")
	assert_true(belt.upgrade(PotionBelt.CAPACITY, wallet))
	assert_eq(belt.capacity(), 4, "Capacidad: una más de cada")
	assert_eq(belt.missing(PotionBelt.MANA), 1, "el hueco nuevo hay que comprarlo")
	var wait := belt.cooldown()
	assert_true(belt.upgrade(PotionBelt.DISTILL, wallet))
	assert_true(belt.cooldown() < wait, "Destilado: menos espera")
	assert_true(belt.is_maxed(PotionBelt.DISTILL))
	assert_false(belt.upgrade(PotionBelt.DISTILL, wallet), "al máximo no se compra más")
	assert_eq(wallet.gold(), 5000 - 150 - 300 - 600)


func test_belt_is_saved_and_loaded() -> void:
	var belt := progression.potions
	progression.wallet.add_gold(1000)
	belt.upgrade(PotionBelt.CAPACITY, progression.wallet)
	belt.consume(PotionBelt.MANA)
	var data := progression.profile.to_dict()
	var loaded := CharacterProgression.create(CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(data))))
	assert_eq(loaded.potions.capacity(), 4)
	assert_eq(loaded.potions.count(PotionBelt.MANA), 2)
	assert_eq(loaded.potions.count(PotionBelt.HEALTH), 3)


func test_old_saves_get_a_full_belt() -> void:
	var data := progression.profile.to_dict()
	data.erase("supplies")
	var loaded := CharacterProgression.create(CharacterProfile.from_dict(data))
	assert_eq(loaded.potions.count(PotionBelt.HEALTH), 3, "una partida anterior empieza con pociones")
