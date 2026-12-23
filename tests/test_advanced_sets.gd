extends "res://tests/test_case.gd"
## Conjuntos avanzados (docs/EQUIPMENT.md §7c): uno por clase y región, piezas de sitios
## fijos, efecto de 6 piezas ligado al arma y ascenso con escamas.

const G := WeaponQuality.Grade
const T := GearPassive.Trigger
const FOREST := WorldRegions.FOREST
const SOURCES: Array[StringName] = [&"withered_root", &"chest:e_ledge", &"slime_king", &"ash_stag", &"chest:e_dusk", &"sylvaryn"]


func _hero(look: String = "knight") -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, look))


func _wear(hero: CharacterProgression, id: StringName, grade: int = G.EPIC) -> GearItem:
	var item := GearItem.create(id, grade)
	hero.inventory.add(item)
	assert_eq(hero.equip_item(item), "", "se pone %s" % id)
	return item


func _wear_set(hero: CharacterProgression, set_id: StringName, grade: int = G.EPIC) -> Array[GearItem]:
	var items: Array[GearItem] = []
	for piece in GearSetCatalog.get_default().find(set_id).pieces:
		items.append(_wear(hero, piece, grade))
	return items


func _runner(hero: CharacterProgression, heals: Array, health: Array) -> GearPassiveRunner:
	var runner := GearPassiveRunner.new()
	runner.setup(hero.stats, func(f: float) -> void: heals.append(f), Callable(), func() -> float: return float(health[0]))
	runner.rebuild(hero.inventory)
	return runner


func test_one_advanced_set_per_weapon_style() -> void:
	var sets := SetRewards.region_sets(FOREST)
	assert_eq(sets.size(), 5)
	var styles: Array[int] = []
	for gear_set in sets:
		assert_false(styles.has(gear_set.style), "%s: un conjunto por arma" % gear_set.id)
		styles.append(gear_set.style)
		assert_eq(gear_set.essence_id, &"sylvaryn_scale")
		assert_eq(gear_set.free_slot(), GearSlot.Slot.NECK, "%s deja libre el collar" % gear_set.id)
		assert_true(gear_set.effect != null and gear_set.effect.effect == GearPassive.Effect.HEAL, "%s: su efecto cura (el Bosque es vida)" % gear_set.id)
		assert_true(gear_set.describe_effect().contains("Sólo con"), "dice con qué arma funciona")
		for piece in gear_set.pieces:
			var armor := ArmorCatalog.get_default().find(piece)
			assert_true(armor.unique, "%s no sale al azar" % piece)
			assert_false(SetRewards.source_text(piece).is_empty(), "%s dice de dónde sale" % piece)
	assert_eq(styles.size(), WeaponData.Style.size(), "todas las armas tienen el suyo")


func test_standard_sets_cover_the_five_classes() -> void:
	var looks := {}
	for gear_set in GearSetCatalog.get_default().sets:
		if gear_set.advanced:
			continue
		assert_true(gear_set.effect == null and gear_set.style == -1, "los estándar sólo dan estadísticas")
		for piece in gear_set.pieces:
			var armor := ArmorCatalog.get_default().find(piece)
			if armor.slot == GearSlot.Slot.CHEST:
				looks[armor.look.get_slice("/", 0)] = true
	assert_eq(looks.size(), 5, "un conjunto estándar con el aspecto de cada clase: %s" % [looks.keys()])


func test_pieces_come_from_six_places_once() -> void:
	var hero := _hero("barbarian")
	var slots: Array[int] = []
	for source in SOURCES:
		assert_false(SetRewards.has_claimed(hero, source))
		var item := SetRewards.claim(hero, source)
		assert_true(item != null, "%s da pieza" % source)
		assert_eq(item.quality, G.EPIC, "siempre Épica")
		assert_eq(GearSetCatalog.get_default().for_item(item.id).id, &"living_cinder", "bárbaro → Ceniza Viva")
		assert_false(slots.has(item.slot()), "cada fuente, una ranura distinta")
		slots.append(item.slot())
		assert_true(hero.inventory.owns(item))
		assert_true(SetRewards.claim(hero, source) == null, "%s no la repite" % source)
	assert_eq(SetRewards.claimed_count(hero, FOREST), 6)
	assert_true(SetRewards.claim(hero, &"slime") == null, "un enemigo normal no da pieza")
	assert_true(SetRewards.claim(hero, &"chest:e_cave") == null, "ni un cofre cualquiera")
	for id in [&"e_ledge", &"e_dusk"]:
		assert_true(RegionOne.CHESTS.has(id) and int(RegionOne.CHESTS[id][3]) == RegionOne.Chest.EPIC, "el cofre épico %s existe" % id)


func test_set_follows_the_weapon_worn_and_stays() -> void:
	var hero := _hero("knight")
	assert_eq(SetRewards.set_for(hero, FOREST).id, &"antler_guard", "sin más, el de su clase")
	_wear(hero, &"hunter_bow", G.COMMON)
	assert_eq(SetRewards.set_for(hero, FOREST).id, &"moss_trail", "manda el arma que lleva")
	var boots := SetRewards.claim(hero, &"withered_root")
	assert_eq(boots.id, &"moss_boots")
	_wear(hero, &"arcane_staff", G.COMMON)
	assert_eq(SetRewards.claim(hero, &"slime_king").id, &"moss_breeches", "ya elegido: no cambia con el arma")
	var loaded := CharacterProgression.create(CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(hero.profile.to_dict()))))
	assert_true(SetRewards.has_claimed(loaded, &"withered_root"), "se guarda con la partida")
	assert_eq(SetRewards.set_for(loaded, FOREST).id, &"moss_trail")
	assert_eq(SetRewards.claimed_count(loaded, FOREST), 2)


func test_chest_piece_is_returned_for_its_loot() -> void:
	var hero := _hero("mage")
	var item := SetRewards.claim(hero, SetRewards.chest_source(&"e_ledge"), false)
	assert_eq(item.id, &"sap_sleeves")
	assert_false(hero.inventory.owns(item), "la mete el botín del cofre")
	assert_true(SetRewards.has_claimed(hero, &"chest:e_ledge"))


func test_piece_arrives_at_hero_level() -> void:
	var hero := _hero()
	hero.grant_xp(5000)
	assert_eq(SetRewards.claim(hero, &"ash_stag").level, hero.profile.level)


func test_six_piece_effect_needs_the_set_and_its_weapon() -> void:
	var hero := _hero("knight")
	var items := _wear_set(hero, &"antler_guard")
	assert_eq(int(hero.inventory.set_counts()[&"antler_guard"]), 6)
	assert_eq(hero.inventory.set_effects().size(), 1, "con espada y escudo, activo")
	var heals: Array = []
	var runner := _runner(hero, heals, [1.0])
	assert_eq(runner.notify(T.HIT), 0, "Savia de asta sólo salta al bloquear")
	assert_eq(runner.notify(T.BLOCK), 1)
	_near(heals[0], 0.04, "cura el 4 % a Épica")
	assert_eq(runner.notify(T.BLOCK), 0, "en enfriamiento")
	runner.tick(8.1)
	assert_eq(runner.notify(T.BLOCK), 1)
	_wear(hero, &"greatsword", G.COMMON)
	assert_true(hero.inventory.set_effects().is_empty(), "con otra arma no hay efecto")
	assert_eq(int(hero.inventory.set_counts()[&"antler_guard"]), 6, "pero los bonos de estadísticas siguen")
	_wear(hero, &"knight_sword", G.COMMON)
	hero.unequip_slot(items[5].slot())
	assert_true(hero.inventory.set_effects().is_empty(), "con cinco piezas, tampoco")


func test_effect_level_is_the_lowest_piece() -> void:
	var hero := _hero("knight")
	hero.story.reach(&"chapter2_done")
	var items := _wear_set(hero, &"antler_guard", G.LEGENDARY)
	assert_eq(int(hero.inventory.set_effects()[0]["tier"]), 1, "todo Legendario → nivel Legendario")
	items[0].quality = G.EPIC
	assert_eq(int(hero.inventory.set_effects()[0]["tier"]), 0, "una Épica lo deja en Épico")
	for item in items:
		item.quality = G.MYTHIC
	var heals: Array = []
	var runner := _runner(hero, heals, [1.0])
	runner.notify(T.BLOCK)
	_near(heals[0], 0.06, "todo Mítico: 6 %")


func test_cinder_only_heals_when_hurt() -> void:
	var hero := _hero("barbarian")
	_wear_set(hero, &"living_cinder")
	var heals: Array = []
	var health := [1.0]
	var runner := _runner(hero, heals, health)
	assert_eq(runner.notify(T.HIT), 0, "con la vida entera no salta")
	health[0] = 0.5
	assert_eq(runner.notify(T.HIT), 0, "justo al 50 %, tampoco")
	health[0] = 0.49
	assert_eq(runner.notify(T.HIT), 1, "por debajo del 50 %, sí")
	_near(heals[0], 0.02)
	assert_true(GearSetCatalog.get_default().find(&"living_cinder").describe_effect().begins_with("Brasa viva: Con menos del 50 % de la vida"))


func test_bonuses_are_life_and_regeneration() -> void:
	var hero := _hero("knight")
	var base_health := hero.stats.get_value(Stat.MAX_HEALTH)
	var base_regen := hero.stats.get_value(Stat.HEALTH_REGEN)
	_wear_set(hero, &"antler_guard")
	assert_true(hero.stats.get_value(Stat.MAX_HEALTH) >= base_health + 30.0, "2 piezas: vida")
	assert_true(hero.stats.get_value(Stat.HEALTH_REGEN) >= base_regen + 1.0, "4 piezas: regeneración")


func test_pieces_ascend_with_scales_and_never_fuse() -> void:
	var hero := _hero()
	hero.story.reach(&"chapter2_done")
	var boots := SetRewards.claim(hero, &"withered_root")
	assert_true(GearForge.is_advanced(boots) and GearForge.advanced_set(boots).id == &"antler_guard")
	assert_eq(boots.set_tuning(0, &"move_speed"), "")
	assert_false(GearForge.fuse(hero, boots).is_empty(), "no se fusiona")
	var twin := GearItem.create(boots.id, G.EPIC)
	hero.inventory.add(twin)
	assert_false(GearForge.can_fuse_with(boots, twin), "ni con otra igual")
	assert_false(CharacterProgression.is_quick_sellable(boots, G.MYTHIC), "no entra en la venta rápida")
	assert_true(GearForge.ascend(hero, boots).begins_with("Te faltan"))
	hero.wallet.add_gold(2000)
	hero.wallet.add_material(&"sylvaryn_scale", 12)
	assert_eq(GearForge.ascend(hero, boots), "")
	assert_eq(boots.quality, G.LEGENDARY)
	assert_eq(hero.wallet.material(&"sylvaryn_scale"), 8, "4 escamas la primera subida")
	assert_eq(boots.tunings[0], &"move_speed", "conserva la afinación")
	assert_eq(GearForge.ascend(hero, boots), "")
	assert_eq(boots.quality, G.MYTHIC)
	assert_eq(hero.wallet.material(&"sylvaryn_scale"), 0, "8 la segunda")
	assert_false(GearForge.ascend(hero, boots).is_empty(), "ya es Mítica")
	# El conjunto entero a Legendaria cuesta lo mismo en semanas que dos armas.
	assert_eq(6 * int(GearForge.SET_ASCEND_COST[G.EPIC][0]), 2 * int(GearForge.ASCEND_COST[G.EPIC][0]))


func test_ascend_respects_the_region_cap() -> void:
	var hero := _hero()
	var boots := SetRewards.claim(hero, &"withered_root")
	hero.wallet.add_gold(2000)
	hero.wallet.add_material(&"sylvaryn_scale", 12)
	assert_false(GearForge.ascend(hero, boots).is_empty(), "antes de acabar la región, Épica es el tope")
	assert_eq(boots.quality, G.EPIC)


func test_bram_crafts_other_sets_after_the_boss() -> void:
	var hero := _hero()
	hero.wallet.add_gold(2000)
	hero.wallet.add_material(&"sylvaryn_scale", 12)
	assert_eq(GearForge.craft_piece(hero, &"sap_robe"), "Derrota antes al jefe de esa región.")
	BossRewards.claim(hero, &"ash_stag")
	assert_eq(GearForge.craft_piece(hero, &"sap_robe"), "")
	var robe := hero.inventory.find_in_bag(&"sap_robe")
	assert_true(robe != null and robe.quality == G.EPIC and robe.level == hero.profile.level)
	assert_eq(hero.wallet.material(&"sylvaryn_scale"), 6)
	assert_false(GearForge.craft_piece(hero, &"stone_plate").is_empty(), "sólo piezas de conjuntos avanzados")
	assert_false(GearForge.craft_piece(hero, &"ivy_bow").is_empty(), "las armas van por su lado")


func test_advanced_bow_matches_the_other_four() -> void:
	var bow := WeaponCatalog.get_default().find(&"ivy_bow")
	assert_true(bow != null and bow.advanced and bow.style == WeaponData.Style.BOW)
	assert_eq(bow.region, FOREST)
	assert_true(bow.model != null, "con modelo propio")
	var passive := GearPassiveCatalog.get_default().for_item(&"ivy_bow")
	assert_true(passive != null and passive.trigger == T.DODGE, "su pasiva premia esquivar")
	assert_true(GearPassiveCatalog.get_default().for_item(&"hunter_bow") != null, "el arco estándar ya tiene pasiva, como las otras armas")
	var hero := _hero("ranger")
	assert_eq(BossRewards.claim(hero, &"ash_stag").weapon.id, &"ivy_bow", "explorador → arco avanzado")
	var model := HeroModel.new()
	model.set_weapon_visual(WeaponInstance.create(bow, G.EPIC))
	model._build()
	assert_eq(model.sword.find_children("Blade*", "MeshInstance3D", true, false).size(), 1, "las palas del modelo")
	assert_true(model._blade_parts.size() == 1, "brillan con la calidad")
	model.free()


func _near(value: float, expected: float, message: String = "") -> void:
	assert_true(absf(value - expected) < 0.001, "%s (obtenido %s, esperado %s)" % [message, value, expected])
