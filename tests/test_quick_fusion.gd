extends "res://tests/test_case.gd"
## Fusión rápida y «subir una pieza» (QuickFusion), qué piezas sobran (GearSpares), el
## candado y la protección de los Sets guardados.

const G := WeaponQuality.Grade
const Keep := GearSpares.Keep


## Un explorador: empieza sin casco, así la ranura de cabeza sólo tiene lo que mete la prueba.
func _hero(level: int = 10) -> CharacterProgression:
	var profile := CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, "ranger")
	profile.level = level
	return CharacterProgression.create(profile)


func _rich(hero: CharacterProgression) -> void:
	hero.wallet.add_gold(100000)


func _add(hero: CharacterProgression, id: StringName, grade: int = G.COMMON, count: int = 1, level: int = 1) -> Array[GearItem]:
	var items: Array[GearItem] = []
	for i in count:
		var item := GearItem.create(id, grade, "", level)
		hero.inventory.add(item)
		items.append(item)
	return items


## Deja `item` guardada en un set y de vuelta en la mochila.
func _save_in_set(hero: CharacterProgression, item: GearItem, label: String = "Tanque") -> int:
	hero.inventory.equip(item)
	var index := hero.sets.save(-1, label)
	hero.inventory.unequip(item.slot())
	return index


func test_models_used_here_are_what_the_tests_assume() -> void:
	assert_false(GearSpares.is_named(GearItem.create(&"iron_helm")), "casco sin conjunto ni pasiva")
	assert_true(GearSpares.is_named(GearItem.create(&"stone_helm")), "casco de conjunto")
	assert_true(GearSpares.is_named(GearItem.create(&"knight_sword")), "toda arma tiene nombre")
	assert_eq(GearItem.create(&"iron_helm").slot(), GearItem.create(&"stone_helm").slot())


func test_lock_is_saved_and_blocks_selling_and_spending() -> void:
	var hero := _hero()
	_rich(hero)
	var helms := _add(hero, &"iron_helm", G.COMMON, 3)
	var kept := helms[0]
	assert_true(hero.inventory.set_locked(kept, true))
	assert_true(bool(kept.to_dict().get("lk", false)), "se guarda")
	assert_true(GearItem.from_dict(kept.to_dict()).locked, "y se recupera")
	assert_false(helms[1].to_dict().has("lk"), "sin candado no ocupa sitio en el guardado")
	assert_eq(hero.sell_item(kept), 0, "con candado no se vende")
	assert_false(hero.quick_sell_items(G.RARE).has(kept), "ni en la venta rápida")
	assert_false(GearForge.can_fuse_with(helms[1], kept), "ni sirve de material")
	assert_true(GearForge.fuse(hero, helms[1], [kept, helms[2]] as Array[GearItem]).contains("candado"))
	assert_eq(hero.inventory.bag.size(), 3, "nada se ha gastado")
	assert_true(GearForge.fusion_partners(hero.inventory, kept).size() == 2, "pero sí puede ser la base")
	hero.inventory.set_locked(kept, false)
	assert_true(hero.sell_item(kept) > 0, "sin candado vuelve a venderse")
	assert_false(hero.inventory.set_locked(kept, true), "lo que ya no es suyo no se bloquea")


func test_saved_set_piece_is_not_sold_or_proposed() -> void:
	var hero := _hero()
	_rich(hero)
	var saved := _add(hero, &"iron_helm")[0]
	var index := _save_in_set(hero, saved)
	assert_true(hero.inventory.bag.has(saved), "la pieza guardada está en la mochila")
	assert_eq(str(hero.inventory.saved_uids().get(saved.uid, "")), "Tanque")
	assert_false(hero.quick_sell_items(G.COMMON).has(saved), "la venta rápida no la vende")
	var base := _add(hero, &"iron_helm")[0]
	var spare := _add(hero, &"iron_helm")[0]
	assert_true(GearForge.fusion_candidates(hero.inventory, base).has(saved), "a mano sí se puede elegir")
	assert_eq(GearForge.fusion_candidates(hero.inventory, base).back(), saved, "y sale la última")
	assert_true(GearForge.fusion_partners(hero.inventory, base).is_empty(), "con una sola que sobra no propone nada")
	assert_false(GearForge.fuse(hero, base).is_empty(), "y sin elegir no fusiona")
	var second := _add(hero, &"iron_helm")[0]
	assert_eq(GearForge.fusion_partners(hero.inventory, base), [spare, second] as Array[GearItem])
	assert_eq(GearForge.fuse(hero, base), "")
	assert_true(hero.inventory.bag.has(saved), "sigue ahí tras fusionar")
	assert_true(hero.sets.equip_set(index).is_empty(), "y el set se carga entero")


func test_best_copy_of_a_named_piece_is_kept() -> void:
	var hero := _hero()
	var copies := _add(hero, &"stone_helm", G.COMMON, 3)
	var better := _add(hero, &"stone_helm", G.UNCOMMON)[0]
	var plain := _add(hero, &"iron_helm", G.COMMON, 2)
	var ctx := GearSpares.context(hero.inventory)
	assert_eq(GearSpares.keep_reason(better, ctx), Keep.BEST, "la de más calidad se guarda")
	for copy in copies:
		assert_eq(GearSpares.keep_reason(copy, ctx), Keep.NONE, "las demás copias sobran")
	for item in plain:
		assert_true(GearSpares.is_spare(item, ctx), "lo que no tiene nombre sobra siempre")
	# Si ya lleva puesta una mejor, la de la mochila también sobra.
	var worn := _add(hero, &"stone_helm", G.EPIC)[0]
	hero.inventory.equip(worn)
	ctx = GearSpares.context(hero.inventory)
	assert_eq(GearSpares.keep_reason(better, ctx), Keep.NONE)
	# Al subir una pieza, las otras copias de su modelo sobran aunque sean la mejor.
	var solo := _hero()
	var pair := _add(solo, &"stone_helm", G.COMMON, 2)
	assert_eq(GearSpares.keep_reason(pair[0], GearSpares.context(solo.inventory)), Keep.BEST, "empate: la primera")
	assert_eq(GearSpares.keep_reason(pair[0], GearSpares.context(solo.inventory, pair[1])), Keep.NONE)


func test_quick_plan_fuses_spares_up_to_rare() -> void:
	var hero := _hero()
	_rich(hero)
	_add(hero, &"iron_helm", G.COMMON, 9, 1)
	var plan := QuickFusion.plan_spares(hero)
	assert_eq(plan.steps.size(), 4, "9 Comunes → 3 Poco comunes → 1 Rara")
	assert_eq(plan.count_at(G.COMMON), 3)
	assert_eq(plan.count(GearSlot.Slot.HEAD, G.UNCOMMON), 1)
	assert_eq(plan.gold, 3 * GearForge.FUSION_GOLD[G.COMMON] + GearForge.FUSION_GOLD[G.UNCOMMON])
	assert_eq(plan.consumed.size(), 8)
	assert_eq(hero.inventory.bag.size(), 9, "planear no cambia nada")
	assert_eq(QuickFusion.plan_spares(hero, G.UNCOMMON).steps.size(), 3, "sólo Comunes")
	var gold := hero.wallet.gold()
	var outcome := QuickFusion.run(hero, plan)
	assert_eq(outcome.problem, "")
	assert_eq(outcome.done, 4)
	assert_eq(hero.wallet.gold(), gold - plan.gold)
	assert_eq(hero.inventory.bag.size(), 1)
	assert_eq(hero.inventory.bag[0].quality, G.RARE, "no hace Épicas")
	assert_true(QuickFusion.plan_spares(hero).is_empty(), "con una Rara ya no hay nada que fundir")
	assert_false(QuickFusion.run(hero, QuickFusion.plan_spares(hero)).problem.is_empty())


func test_quick_plan_never_touches_what_is_kept() -> void:
	var hero := _hero()
	_rich(hero)
	var saved := _add(hero, &"iron_helm", G.UNCOMMON)[0]
	_save_in_set(hero, saved)
	var locked := _add(hero, &"iron_helm", G.UNCOMMON)[0]
	hero.inventory.set_locked(locked, true)
	var tuned := _add(hero, &"iron_helm", G.UNCOMMON)[0]
	assert_eq(tuned.set_tuning(0, GearTuning.allowed_for(tuned)[0]), "")
	var best := _add(hero, &"stone_helm", G.UNCOMMON)[0]
	var epic := _add(hero, &"iron_helm", G.EPIC)[0]
	var spares := _add(hero, &"iron_helm", G.UNCOMMON, 2)
	var plan := QuickFusion.plan_spares(hero)
	assert_true(plan.is_empty(), "sólo sobran dos")
	assert_eq(plan.kept, {Keep.SAVED: 1, Keep.LOCKED: 1, Keep.TUNED: 1, Keep.BEST: 1})
	assert_eq(GearSpares.kept_total(plan.kept), 4)
	assert_true(GearSpares.kept_text(plan.kept).contains("candado") and GearSpares.kept_text(plan.kept).contains("sets guardados"))
	spares.append_array(_add(hero, &"iron_helm", G.UNCOMMON))
	plan = QuickFusion.plan_spares(hero)
	assert_eq(plan.steps.size(), 1)
	assert_eq(QuickFusion.run(hero, plan).done, 1)
	for item: GearItem in [saved, locked, tuned, best, epic]:
		assert_true(hero.inventory.owns(item), "%s sigue ahí" % item.display_name())
	assert_eq(saved.quality, G.UNCOMMON)
	assert_eq(epic.quality, G.EPIC, "lo Épico no entra")


func test_quick_plan_keeps_plain_base_and_spends_named_duplicates() -> void:
	var hero := _hero()
	_rich(hero)
	var sets := _add(hero, &"stone_helm", G.COMMON, 3)
	var plain := _add(hero, &"iron_helm", G.COMMON, 1, 4)[0]
	var plan := QuickFusion.plan_spares(hero)
	assert_eq(plan.steps.size(), 1)
	assert_eq(plan.steps[0].base, plain, "la base es la que no tiene nombre")
	assert_eq(plan.kept, {Keep.BEST: 1})
	QuickFusion.run(hero, plan)
	assert_eq(plain.quality, G.UNCOMMON)
	assert_eq(plain.level, 4)
	var left := 0
	for item in sets:
		if hero.inventory.owns(item):
			left += 1
	assert_eq(left, 1, "queda una copia del casco de conjunto: no se pierde el modelo")
	# Sólo copias repetidas de algo con nombre: el resultado es una copia mejor y se queda.
	var other := _hero()
	_rich(other)
	_add(other, &"stone_helm", G.COMMON, 10)
	plan = QuickFusion.plan_spares(other)
	assert_eq(plan.steps.size(), 3, "9 sobran (la décima es la mejor copia)")
	assert_eq(plan.count_at(G.UNCOMMON), 0, "las Poco comunes que salen ya no son material")
	QuickFusion.run(other, plan)
	assert_eq(other.inventory.bag.size(), 4)


func test_quick_plan_stops_where_gold_runs_out() -> void:
	var hero := _hero()
	_add(hero, &"iron_helm", G.COMMON, 9)
	hero.wallet.pay(Wallet.Cost.make(hero.wallet.gold()))
	hero.wallet.add_gold(GearForge.FUSION_GOLD[G.COMMON] * 2 + 10)
	var plan := QuickFusion.plan_spares(hero)
	assert_eq(plan.steps.size(), 2)
	assert_eq(plan.unpaid, 1)
	var outcome := QuickFusion.run(hero, plan)
	assert_eq(outcome.done, 2)
	assert_eq(hero.wallet.gold(), 10)
	assert_eq(hero.inventory.bag.size(), 5)


func test_raise_builds_the_material_it_needs() -> void:
	var hero := _hero()
	_rich(hero)
	var base := _add(hero, &"stone_helm", G.COMMON, 1, 2)[0]
	_add(hero, &"iron_helm", G.COMMON, 8, 6)
	var plan := QuickFusion.plan_raise(hero, base)
	assert_eq(plan.goal, G.EPIC)
	assert_eq(plan.reach, G.RARE, "con 8 Comunes llega a Rara: 2 + 6 (dos Poco comunes)")
	assert_eq(plan.steps.size(), 4)
	assert_eq(plan.gold, 3 * GearForge.FUSION_GOLD[G.COMMON] + GearForge.FUSION_GOLD[G.UNCOMMON])
	assert_eq(plan.consumed.size(), 8)
	var outcome := QuickFusion.run(hero, plan)
	assert_eq(outcome.problem, "")
	assert_eq(base.quality, G.RARE)
	assert_eq(base.id, &"stone_helm", "conserva su modelo")
	assert_eq(base.level, 6, "y el nivel más alto de lo gastado")
	assert_eq(hero.inventory.bag, [base] as Array[GearItem])
	# Con 26 llega a Épica: 2 + 6 + 18.
	var full := _hero()
	_rich(full)
	var target := _add(full, &"stone_helm")[0]
	_add(full, &"iron_helm", G.COMMON, 26)
	plan = QuickFusion.plan_raise(full, target)
	assert_eq(plan.reach, G.EPIC)
	assert_eq(plan.steps.size(), 13)
	assert_eq(plan.gold, 9 * 40 + 3 * 120 + 360)
	assert_eq(QuickFusion.run(full, plan).done, 13)
	assert_eq(target.quality, G.EPIC)
	assert_eq(full.inventory.bag.size(), 1)
	assert_true(QuickFusion.plan_raise(full, target).is_empty(), "ya es Épica: el tope de la región")


func test_raise_uses_what_exists_before_building() -> void:
	var hero := _hero()
	_rich(hero)
	var base := _add(hero, &"iron_helm", G.UNCOMMON)[0]
	var uncommon := _add(hero, &"iron_helm", G.UNCOMMON, 2)
	var rare := _add(hero, &"iron_helm", G.RARE, 1)[0]
	_add(hero, &"iron_helm", G.UNCOMMON, 3, 3)
	var plan := QuickFusion.plan_raise(hero, base)
	assert_eq(plan.reach, G.EPIC)
	assert_eq(plan.steps.size(), 3, "una Rara hecha con 3 Poco comunes, y las dos subidas")
	assert_eq(plan.steps[0].quality, G.UNCOMMON)
	assert_true(plan.consumed.has(rare) and plan.consumed.has(uncommon[0]))
	assert_eq(QuickFusion.run(hero, plan).problem, "")
	assert_eq(base.quality, G.EPIC)
	assert_eq(hero.inventory.bag, [base] as Array[GearItem])


func test_raise_is_all_or_nothing_with_gold() -> void:
	var hero := _hero()
	var base := _add(hero, &"iron_helm")[0]
	_add(hero, &"iron_helm", G.COMMON, 8)
	hero.wallet.pay(Wallet.Cost.make(hero.wallet.gold()))
	hero.wallet.add_gold(100)
	var plan := QuickFusion.plan_raise(hero, base)
	assert_eq(plan.reach, G.RARE)
	var outcome := QuickFusion.run(hero, plan)
	assert_true(outcome.problem.begins_with("Te faltan"), outcome.problem)
	assert_eq(outcome.done, 0)
	assert_eq(hero.inventory.bag.size(), 9, "no empieza una cadena que no puede pagar")
	assert_eq(hero.wallet.gold(), 100)


func test_raise_respects_other_kept_pieces() -> void:
	var hero := _hero()
	_rich(hero)
	var base := _add(hero, &"stone_helm")[0]
	var twins := _add(hero, &"stone_helm", G.COMMON, 2)
	var other_set := _add(hero, &"duelist_hood")[0]
	var locked := _add(hero, &"iron_helm")[0]
	hero.inventory.set_locked(locked, true)
	var plan := QuickFusion.plan_raise(hero, base)
	assert_eq(plan.reach, G.UNCOMMON, "sólo con las otras copias de su modelo")
	assert_eq(plan.steps.size(), 1)
	assert_eq(plan.kept, {Keep.BEST: 1, Keep.LOCKED: 1})
	QuickFusion.run(hero, plan)
	assert_false(hero.inventory.owns(twins[0]) or hero.inventory.owns(twins[1]))
	assert_true(hero.inventory.owns(other_set) and hero.inventory.owns(locked))
	# Una avanzada no se sube así, ni lo que no es suyo.
	assert_true(QuickFusion.plan_raise(hero, GearItem.create(&"iron_helm")).is_empty())
	var advanced := _add(hero, &"antler_helm", G.EPIC)[0]
	assert_true(QuickFusion.plan_raise(hero, advanced, G.LEGENDARY).is_empty())


# --- Venta rápida: la misma regla que la forja -------------------------------

func test_quick_sell_sells_repeated_named_pieces_and_keeps_the_best() -> void:
	var hero := _hero()
	var low := _add(hero, &"stone_helm", G.COMMON, 1, 2)[0]
	var best := _add(hero, &"stone_helm", G.COMMON, 1, 5)[0]
	var other := _add(hero, &"stone_helm", G.COMMON, 1, 3)[0]
	var swords := _add(hero, &"knight_sword", G.COMMON, 2)
	var plain := _add(hero, &"iron_helm", G.UNCOMMON)[0]
	var sold := hero.quick_sell_items(G.COMMON)
	assert_true(sold.has(low) and sold.has(other), "las copias repetidas de una pieza de conjunto se venden")
	assert_false(sold.has(best), "la mejor copia se queda")
	assert_true(sold.has(swords[1]) and not sold.has(swords[0]), "de dos espadas iguales se queda una")
	assert_false(sold.has(plain), "lo que pasa de la calidad elegida no entra")
	assert_eq(hero.quick_sell_kept(G.COMMON), {Keep.BEST: 2})
	var gold := hero.quick_sell(G.UNCOMMON)
	assert_eq(gold, low.sell_value() + other.sell_value() + swords[1].sell_value() + plain.sell_value())
	assert_eq(hero.inventory.bag, [best, swords[0]] as Array[GearItem])


func test_quick_sell_counts_what_is_worn_as_the_best_copy() -> void:
	var hero := _hero()
	var worn := _add(hero, &"stone_helm", G.EPIC)[0]
	hero.inventory.equip(worn)
	var spare := _add(hero, &"stone_helm", G.COMMON)[0]
	assert_eq(hero.quick_sell_items(G.COMMON), [spare] as Array[GearItem], "ya lleva ese casco en Épica: el Común sobra")
	assert_true(hero.quick_sell_kept(G.COMMON).is_empty())


func test_quick_sell_says_why_the_rest_stays() -> void:
	var hero := _hero()
	var saved := _add(hero, &"iron_helm")[0]
	_save_in_set(hero, saved)
	var locked := _add(hero, &"iron_helm")[0]
	hero.inventory.set_locked(locked, true)
	var tuned := _add(hero, &"chain_mail", G.UNCOMMON)[0]
	assert_eq(tuned.set_tuning(0, GearTuning.allowed_for(tuned)[0]), "")
	var only := _add(hero, &"stone_plate")[0]
	var plain := _add(hero, &"iron_helm")[0]
	assert_eq(hero.quick_sell_items(G.RARE), [plain] as Array[GearItem])
	assert_eq(hero.quick_sell_kept(G.RARE), {Keep.SAVED: 1, Keep.LOCKED: 1, Keep.TUNED: 1, Keep.BEST: 1})
	assert_eq(hero.quick_sell_kept(G.COMMON), {Keep.SAVED: 1, Keep.LOCKED: 1, Keep.BEST: 1}, "la afinada es Poco común: no entra en la cuenta de Comunes")
	assert_true(hero.quick_sell_kept(-1).is_empty() and hero.quick_sell_items(-1).is_empty())
	hero.quick_sell(G.RARE)
	assert_true(hero.inventory.owns(saved) and hero.inventory.owns(locked) and hero.inventory.owns(tuned) and hero.inventory.owns(only))

