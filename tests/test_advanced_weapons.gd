extends "res://tests/test_case.gd"
## Jefe, armas avanzadas y esencia (docs/EQUIPMENT.md §6).

const G := WeaponQuality.Grade


func _hero(look: String = "knight") -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, look))


func test_first_win_gives_affinity_weapon_once() -> void:
	var hero := _hero("barbarian")
	var reward := BossRewards.claim(hero, &"slime_king")
	assert_true(reward.first)
	assert_eq(reward.weapon.id, &"royal_cleaver", "bárbaro → mandoble avanzado")
	assert_eq(reward.weapon.quality, G.EPIC, "siempre Épica")
	assert_true(hero.inventory.bag.has(reward.weapon))
	assert_true(GearPassiveCatalog.active_for(reward.weapon) != null, "con su habilidad activa")
	var again := BossRewards.claim(hero, &"slime_king")
	assert_false(again.first, "no se repite")
	assert_eq(again.essence, BossRewards.ESSENCE_PER_WIN)
	assert_eq(hero.wallet.material(&"royal_essence"), 3)
	assert_eq(BossRewards.wins(hero, &"slime_king"), 2)
	assert_true(BossRewards.claim(hero, &"slime") == null, "un enemigo normal no da nada")


func test_first_weapon_fits_even_with_full_bag_and_is_saved() -> void:
	var hero := _hero("mage")
	while not hero.inventory.is_bag_full():
		hero.inventory.add(GearItem.create(&"copper_ring"))
	var reward := BossRewards.claim(hero, &"slime_king")
	assert_eq(reward.weapon.id, &"royal_scepter")
	assert_true(hero.inventory.owns(reward.weapon), "un arma única no se pierde")
	var loaded := CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(hero.profile.to_dict())))
	assert_eq(int(loaded.boss_kills.get("slime_king", 0)), 1)
	var old := SaveSystem.migrate({"schema": 5, "meta": {}, "profile": {"name": "Viejo", "sex": "male"}})
	assert_eq(CharacterProfile.from_dict(old["profile"]).boss_kills, {})


func test_advanced_never_drops_as_loot() -> void:
	for id in LootRoll.all_gear_ids():
		var item := GearItem.create(id)
		assert_false(GearForge.is_advanced(item), "%s no es botín" % id)


func test_ascend_with_essence_not_duplicates() -> void:
	var hero := _hero()
	var reward := BossRewards.claim(hero, &"slime_king")
	var weapon := reward.weapon
	weapon.set_tuning(0, &"crit_chance")
	assert_false(GearForge.fuse(hero, weapon).is_empty(), "no se fusiona")
	assert_true(GearForge.fusion_partners(hero.inventory, weapon).is_empty())
	assert_true(GearForge.ascend(hero, weapon).begins_with("Te faltan"))
	hero.wallet.add_gold(5000)
	hero.wallet.add_material(&"royal_essence", 36)
	assert_eq(GearForge.ascend(hero, weapon), "")
	assert_eq(weapon.quality, G.LEGENDARY)
	assert_eq(weapon.tunings[0], &"crit_chance", "conserva la afinación")
	assert_eq(weapon.tunings.size(), 3)
	assert_eq(hero.wallet.material(&"royal_essence"), 24)
	assert_eq(GearForge.ascend(hero, weapon), "")
	assert_eq(weapon.quality, G.MYTHIC)
	assert_eq(hero.wallet.material(&"royal_essence"), 0)
	assert_false(GearForge.ascend(hero, weapon).is_empty(), "ya es Mítica")
	var dagger := GearItem.create(&"twin_daggers", G.EPIC)
	hero.inventory.add(dagger)
	assert_false(GearForge.ascend(hero, dagger).is_empty(), "las estándar no se ascienden")


func test_craft_needs_the_boss_first() -> void:
	var hero := _hero()
	hero.wallet.add_gold(5000)
	hero.wallet.add_material(&"royal_essence", 40)
	assert_eq(GearForge.craft(hero, &"royal_fangs"), "Derrota antes al jefe de esa región.")
	BossRewards.claim(hero, &"slime_king")
	assert_eq(GearForge.craft(hero, &"royal_fangs"), "")
	var fangs := hero.inventory.find_in_bag(&"royal_fangs")
	assert_true(fangs != null and fangs.quality == G.EPIC)
	assert_eq(hero.wallet.material(&"royal_essence"), 20)
	assert_false(GearForge.craft(hero, &"twin_daggers").is_empty(), "sólo armas avanzadas")
