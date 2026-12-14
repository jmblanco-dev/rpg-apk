extends "res://tests/test_case.gd"
## Forja de Bram: nivel, fusión y afinación, siempre cobrando por la cartera.

const G := WeaponQuality.Grade


func _hero(level: int = 10) -> CharacterProgression:
	var profile := CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, "knight")
	profile.level = level
	return CharacterProgression.create(profile)


func _rich(hero: CharacterProgression) -> void:
	hero.wallet.add_gold(100000)
	for id in [GearForge.ORE, GearForge.GEL, GearForge.DUST]:
		hero.wallet.add_material(id, 500)


func test_level_up_costs_and_caps_at_hero_level() -> void:
	var hero := _hero(3)
	var helm := GearItem.create(&"iron_helm", G.RARE)
	hero.inventory.add(helm)
	var cost := GearForge.level_cost(helm)
	assert_eq(cost.gold, GearForge.ARMOR_BASE_GOLD)
	assert_eq(int(cost.materials[GearForge.ORE]), 1)
	assert_true(GearForge.level_up(hero, helm).begins_with("Te faltan"), "sin dinero no sube")
	assert_eq(helm.level, 1)
	_rich(hero)
	var gold := hero.wallet.gold()
	assert_eq(GearForge.level_up(hero, helm), "")
	assert_eq(helm.level, 2)
	assert_eq(hero.wallet.gold(), gold - cost.gold, "cobra el oro")
	assert_eq(GearForge.level_up(hero, helm), "")
	assert_true(GearForge.level_up(hero, helm).contains("tu nivel"), "no pasa del nivel del héroe")
	assert_eq(helm.level, 3)
	assert_true(GearForge.level_cost(helm).gold > cost.gold, "cada nivel cuesta más")


func test_leveling_equipped_gear_updates_stats() -> void:
	var hero := _hero()
	_rich(hero)
	var tunic := hero.inventory.get_equipped(GearSlot.Slot.CHEST)
	var before := hero.stats.get_value(Stat.MAX_HEALTH)
	assert_eq(GearForge.level_up(hero, tunic), "")
	assert_true(hero.stats.get_value(Stat.MAX_HEALTH) > before, "la pieza puesta suma más al subir")
	var weapon := hero.inventory.get_weapon()
	var damage := weapon.weapon_damage()
	assert_eq(GearForge.level_up(hero, weapon), "")
	assert_true(weapon.weapon_damage() > damage, "el arma pega más")
	assert_eq(int(hero.profile.inventory["equipped"]["weapon"].get("lv", 1)), 2, "se guarda")


func test_fusion_keeps_base_tuning_and_best_level() -> void:
	var hero := _hero()
	_rich(hero)
	var base := GearItem.create(&"iron_helm", G.UNCOMMON, "", 2)
	base.set_tuning(0, &"intellect")
	var high := GearItem.create(&"iron_helm", G.UNCOMMON, "", 5)
	high.set_tuning(0, &"defense")
	var low := GearItem.create(&"iron_helm", G.UNCOMMON, "", 1)
	for item in [base, high, low]:
		hero.inventory.add(item)
	assert_eq(GearForge.fusion_partners(hero.inventory, base).size(), 2)
	var gold := hero.wallet.gold()
	assert_eq(GearForge.fuse(hero, base), "")
	assert_eq(base.quality, G.RARE)
	assert_eq(base.level, 5, "nivel más alto de las tres")
	assert_eq(base.tunings, [&"intellect", &""] as Array[StringName], "afinación de la base y un hueco nuevo")
	assert_false(hero.inventory.owns(high) or hero.inventory.owns(low), "las otras dos se consumen")
	assert_eq(hero.wallet.gold(), gold - GearForge.FUSION_GOLD[G.UNCOMMON])


func test_fusion_rejects_and_changes_nothing() -> void:
	var hero := _hero()
	var a := GearItem.create(&"iron_helm", G.RARE)
	var b := GearItem.create(&"iron_helm", G.RARE)
	var c := GearItem.create(&"iron_helm", G.UNCOMMON)
	for item in [a, b, c]:
		hero.inventory.add(item)
	assert_true(GearForge.fusion_partners(hero.inventory, a).is_empty(), "sólo 2 Raras")
	assert_false(GearForge.fuse(hero, a).is_empty())
	_rich(hero)
	var third := GearItem.create(&"iron_helm", G.RARE)
	hero.inventory.add(third)
	hero.wallet.pay(Wallet.Cost.make(hero.wallet.gold()))
	assert_true(GearForge.fuse(hero, a).begins_with("Te faltan"))
	assert_eq(hero.inventory.bag.size(), 4, "nada se consume si no alcanza")
	assert_eq(a.quality, G.RARE)
	var mythic := GearItem.create(&"copper_ring", G.MYTHIC)
	assert_true(GearForge.fusion_cost(mythic) == null)


func test_fusion_uses_any_model_of_same_slot_and_quality() -> void:
	var hero := _hero()
	_rich(hero)
	var base := GearItem.create(&"stone_plate", G.RARE, "", 3)
	var other_model := GearItem.create(&"chain_mail", G.RARE, "", 1)
	var another := GearItem.create(&"traveler_tunic", G.RARE, "", 2)
	var wrong_slot := GearItem.create(&"iron_helm", G.RARE)
	var wrong_quality := GearItem.create(&"chain_mail", G.UNCOMMON)
	for item in [base, other_model, another, wrong_slot, wrong_quality]:
		hero.inventory.add(item)
	var candidates := GearForge.fusion_candidates(hero.inventory, base)
	assert_eq(candidates, [other_model, another] as Array[GearItem], "sólo pecheras Raras, la de menor nivel primero")
	assert_eq(GearForge.fuse(hero, base, [another, wrong_slot] as Array[GearItem]), "Las piezas deben ser de la misma ranura y calidad, y estar en la mochila.")
	assert_eq(GearForge.fuse(hero, base, [another, other_model] as Array[GearItem]), "")
	assert_eq(base.id, &"stone_plate", "la base conserva su modelo (y su conjunto)")
	assert_eq(base.quality, G.EPIC)
	assert_true(hero.inventory.owns(wrong_slot) and hero.inventory.owns(wrong_quality))


func test_fusion_base_can_be_equipped() -> void:
	var hero := _hero()
	_rich(hero)
	var boots := hero.inventory.get_equipped(GearSlot.Slot.FEET)
	hero.inventory.add(GearItem.create(boots.id))
	hero.inventory.add(GearItem.create(boots.id))
	var stamina := hero.stats.get_value(Stat.MAX_STAMINA)
	assert_eq(GearForge.fuse(hero, boots), "")
	assert_eq(hero.inventory.get_equipped(GearSlot.Slot.FEET), boots, "sigue puesta")
	assert_true(hero.stats.get_value(Stat.MAX_STAMINA) > stamina)
	assert_true(hero.inventory.bag.is_empty())


func test_tuning_pays_and_retune_is_unlimited() -> void:
	var hero := _hero()
	var ring := GearItem.create(&"ember_ring", G.RARE)
	hero.inventory.add(ring)
	assert_true(GearForge.tune(hero, ring, 0, &"crit_chance").begins_with("Te faltan"))
	assert_eq(ring.tunings[0], &"", "sin pagar no cambia")
	_rich(hero)
	var gel := hero.wallet.material(GearForge.GEL)
	assert_eq(GearForge.tune(hero, ring, 0, &"crit_chance"), "")
	assert_eq(hero.wallet.material(GearForge.GEL), gel - G.RARE)
	assert_eq(GearForge.tune(hero, ring, 1, &"crit_chance"), "Ya tiene esa estadística en otro hueco.")
	assert_eq(GearForge.tune(hero, ring, 0, &"max_health").is_empty(), false, "fuera de la lista del anillo")
	assert_eq(GearForge.tune(hero, ring, 0, &"agility"), "", "se puede volver a afinar")
	assert_eq(ring.tunings[0], &"agility")
	var neck := GearItem.create(&"sun_amulet", G.EPIC)
	hero.inventory.add(neck)
	var dust := hero.wallet.material(GearForge.DUST)
	assert_eq(GearForge.tune(hero, neck, 0, &"magic_damage"), "")
	assert_eq(hero.wallet.material(GearForge.DUST), dust - G.EPIC, "lo mágico, con Polvo de esporas")


func test_missing_text() -> void:
	var hero := _hero()
	assert_eq(GearForge.missing_text(hero.wallet, Wallet.Cost.make(20, {GearForge.GEL: 2})), "Te faltan 20 de oro y 2 Gel de limo.")


func test_each_weapon_style_has_its_own_tuning_options() -> void:
	var seen := {}
	for style: int in GearTuning.WEAPON_BY_STYLE:
		var options: Array = GearTuning.WEAPON_BY_STYLE[style]
		assert_eq(options.size(), 6, "seis opciones por arma")
		for stat: StringName in options:
			assert_true(GearTuning.value(stat, WeaponQuality.Grade.UNCOMMON) != 0.0, "%s tiene valor" % stat)
		seen[str(options)] = true
	assert_eq(seen.size(), GearTuning.WEAPON_BY_STYLE.size(), "ninguna lista repetida")
	var staff := GearItem.create(&"arcane_staff")
	staff.quality = WeaponQuality.Grade.RARE
	staff.fit_tunings()
	assert_eq(staff.set_tuning(0, &"spell_cost"), "", "el bastón afina el coste de maná")
	assert_true(staff.set_tuning(1, &"dodge_cost") != "", "la esquiva barata es de las dagas")
