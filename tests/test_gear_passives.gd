extends "res://tests/test_case.gd"
## Pasivas del equipo: datos, activación por calidad, enfriamientos y subidas temporales.

const G := WeaponQuality.Grade
const T := GearPassive.Trigger


func _hero() -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, "knight"))


func _runner(hero: CharacterProgression, heals: Array = [], energy: Array = []) -> GearPassiveRunner:
	var runner := GearPassiveRunner.new()
	runner.setup(hero.stats, func(f: float) -> void: heals.append(f), func(e: float) -> void: energy.append(e))
	runner.rng.seed = 3
	runner.rebuild(hero.inventory)
	return runner


func _wear(hero: CharacterProgression, id: StringName, grade: int) -> GearItem:
	var item := GearItem.create(id, grade)
	hero.inventory.add(item)
	assert_eq(hero.equip_item(item), "")
	return item


func test_catalog_only_in_passive_slots() -> void:
	var catalog := GearPassiveCatalog.get_default()
	assert_eq(catalog.passives.size(), 16, "11 de equipo (con el arco) y 5 de armas avanzadas")
	var items: Array[StringName] = []
	for passive in catalog.passives:
		var item := GearItem.create(passive.item_id)
		assert_true(item != null, "%s existe" % passive.item_id)
		assert_true(GearPassiveRunner.SLOTS.has(item.slot()), "%s: sólo Arma, Guantes, Collar o Anillo" % passive.id)
		assert_false(items.has(passive.item_id), "una pasiva por pieza")
		items.append(passive.item_id)
		for t in 3:
			assert_true(passive.cooldown(t) > 0.0, "%s tiene enfriamiento" % passive.id)
		assert_true(passive.value(2) >= passive.value(0), "%s mejora con la calidad" % passive.id)
		assert_true(passive.describe(G.EPIC).ends_with("s."))


func test_only_epic_or_better_activates() -> void:
	var hero := _hero()
	assert_eq(GearPassive.tier(G.RARE), -1)
	assert_eq(GearPassive.tier(G.MYTHIC), 2)
	_wear(hero, &"ember_ring", G.RARE)
	var runner := _runner(hero)
	assert_true(runner.active_passives().is_empty(), "una Rara no tiene pasiva activa")
	_wear(hero, &"ember_ring", G.EPIC)
	runner.rebuild(hero.inventory)
	assert_eq(runner.active_passives().size(), 1)


func test_buff_lasts_and_cooldown_blocks() -> void:
	var hero := _hero()
	_wear(hero, &"ember_ring", G.EPIC)
	var runner := _runner(hero)
	var base := hero.stats.get_value(Stat.CRIT_DAMAGE)
	assert_eq(runner.notify(T.HIT), 0, "Brasa sólo salta con críticos")
	assert_eq(runner.notify(T.CRIT), 1)
	assert_almost_eq(hero.stats.get_value(Stat.CRIT_DAMAGE), base + 0.1, 0.001, "+10 % de daño crítico")
	assert_eq(runner.notify(T.CRIT), 0, "en enfriamiento")
	runner.tick(3.5)
	assert_eq(runner.notify(T.CRIT), 1, "pasado el enfriamiento vuelve a saltar")
	runner.tick(4.1)
	assert_almost_eq(hero.stats.get_value(Stat.CRIT_DAMAGE), base, 0.001, "la subida se acaba")


func test_heal_energy_and_chance() -> void:
	var hero := _hero()
	_wear(hero, &"greatsword", G.LEGENDARY)
	_wear(hero, &"glow_amulet", G.MYTHIC)
	var heals: Array = []
	var energy: Array = []
	var runner := _runner(hero, heals, energy)
	runner.notify(T.KILL)
	runner.notify(T.DAMAGED)
	assert_eq(heals.size(), 2, "Sed de sangre y Luz serena")
	assert_almost_eq(heals[0], 0.06, 0.0001, "Sed de sangre Legendaria")
	assert_almost_eq(heals[1], 0.1, 0.0001, "Luz serena Mítica")
	_wear(hero, &"arcane_staff", G.EPIC)
	runner.rebuild(hero.inventory)
	var procs := 0
	for i in 400:
		procs += runner.notify(T.HIT)
		runner.tick(2.1)
	assert_true(procs > 30 and procs < 100, "Eco arcano salta ~15 %% de las veces (%d/400)" % procs)
	assert_almost_eq(energy[0], 6.0, 0.001, "6 de energía")


func test_unequip_removes_buff_but_keeps_cooldown() -> void:
	var hero := _hero()
	var gloves := _wear(hero, &"duelist_gloves", G.EPIC)
	var runner := _runner(hero)
	var base := hero.stats.get_value(Stat.CRIT_CHANCE)
	runner.notify(T.DODGE)
	assert_true(hero.stats.get_value(Stat.CRIT_CHANCE) > base)
	hero.unequip_slot(GearSlot.Slot.HANDS)
	runner.rebuild(hero.inventory)
	hero.equip_item(gloves)
	runner.rebuild(hero.inventory)
	assert_almost_eq(hero.stats.get_value(Stat.CRIT_CHANCE), base, 0.001, "quitarse los guantes quita la subida")
	assert_eq(runner.notify(T.DODGE), 0, "quitar y poner no salta el enfriamiento")
	runner.reset()
	assert_eq(runner.notify(T.DODGE), 1)


func assert_almost_eq(actual: float, expected: float, tolerance: float, message: String = "") -> void:
	assert_true(absf(actual - expected) <= tolerance, "%s (%s ≠ %s)" % [message, actual, expected])
