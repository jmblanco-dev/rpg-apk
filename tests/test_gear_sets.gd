extends "res://tests/test_case.gd"
## Conjuntos: 2/4/6 piezas Épicas o mejores, sin el arma, sin sumar dos veces.

const G := WeaponQuality.Grade


func _hero() -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, "knight"))


func _wear(hero: CharacterProgression, id: StringName, grade: int) -> GearItem:
	var item := GearItem.create(id, grade)
	hero.inventory.add(item)
	assert_eq(hero.equip_item(item), "", "se pone %s" % id)
	return item


func test_catalog_sets_have_six_pieces_and_a_free_slot() -> void:
	var catalog := GearSetCatalog.get_default()
	assert_eq(catalog.sets.size(), 10, "5 estándar (uno por clase) y 5 avanzados del Bosque")
	var free_slots: Array[int] = []
	for gear_set in catalog.sets:
		assert_eq(gear_set.pieces.size(), 6, "%s: 6 piezas" % gear_set.id)
		var slots: Array[int] = []
		for piece in gear_set.pieces:
			var item := GearItem.create(piece)
			assert_true(item != null and not item.is_weapon(), "%s es armadura o accesorio" % piece)
			assert_false(slots.has(item.slot()), "%s: una pieza por ranura" % gear_set.id)
			slots.append(item.slot())
			assert_eq(catalog.for_item(piece), gear_set)
		assert_true(gear_set.free_slot() >= 0, "%s deja una ranura libre" % gear_set.id)
		free_slots.append(gear_set.free_slot())
		for threshold in GearSet.THRESHOLDS:
			assert_false(gear_set.bonus(threshold).is_empty(), "%s tiene bonus de %d" % [gear_set.id, threshold])
	assert_eq(free_slots.size(), 10)


func test_bonuses_need_epic_pieces() -> void:
	var hero := _hero()
	var base := hero.stats.get_value(Stat.CRIT_CHANCE)
	_wear(hero, &"duelist_hood", G.RARE)
	_wear(hero, &"duelist_band", G.RARE)
	assert_true(hero.inventory.set_counts().is_empty(), "las Raras no cuentan")
	_wear(hero, &"duelist_hood", G.EPIC)
	assert_eq(int(hero.inventory.set_counts().get(&"duelist_edge", 0)), 1)
	_wear(hero, &"duelist_band", G.MYTHIC)
	assert_eq(int(hero.inventory.set_counts()[&"duelist_edge"]), 2, "se mezclan calidades")
	var with_bonus := hero.stats.get_value(Stat.CRIT_CHANCE)
	var pieces_only := 0.0
	for item in [hero.inventory.get_equipped(GearSlot.Slot.HEAD), hero.inventory.get_equipped(GearSlot.Slot.RING)]:
		for modifier in item.modifiers():
			if modifier.stat == Stat.CRIT_CHANCE:
				pieces_only += modifier.value
	assert_true(absf(with_bonus - (base + pieces_only + 0.04)) < 0.0001, "bonus de 2 piezas: +4 % crítico")


func test_six_pieces_stack_once_and_unequip_removes() -> void:
	var hero := _hero()
	var gear_set := GearSetCatalog.get_default().find(&"stone_guardian")
	for piece in gear_set.pieces:
		_wear(hero, piece, G.EPIC)
	assert_eq(int(hero.inventory.set_counts()[&"stone_guardian"]), 6)
	var mods := hero.inventory.set_modifiers()
	assert_eq(mods.size(), gear_set.bonus_2.size() + gear_set.bonus_4.size() + gear_set.bonus_6.size(), "cada umbral una sola vez")
	var taken := hero.stats.get_value(Stat.DAMAGE_TAKEN)
	hero.unequip_slot(GearSlot.Slot.NECK)
	assert_eq(int(hero.inventory.set_counts()[&"stone_guardian"]), 5)
	assert_true(hero.stats.get_value(Stat.DAMAGE_TAKEN) > taken, "con 5 se pierde el bonus de 6")
	assert_eq(hero.inventory.set_modifiers().size(), gear_set.bonus_2.size() + gear_set.bonus_4.size())


func test_weapon_does_not_count() -> void:
	var hero := _hero()
	var counts_before := hero.inventory.set_counts()
	_wear(hero, &"antler_aegis", G.EPIC)
	assert_eq(hero.inventory.set_counts(), counts_before)
