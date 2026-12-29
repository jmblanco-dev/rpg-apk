extends SceneTree
## Presupuesto de oro de la región 1 (docs/AUDIT_V1.md §55): de dónde sale el oro, cuántas
## piezas caen y en qué se va.
##   Godot --headless --path . -s res://tools/region/gold_budget.gd [-- pasadas]
##
## Recorre los mismos enemigos que XpBudget (tramos de la región, con sus pasadas de más
## por los campamentos) y comprueba que la experiencia que suma coincide con la de
## XpBudget: si alguien cambia una lista y no la otra, sale aquí. El oro y las piezas se
## tiran con las reglas del juego (LootRoll, RegionChest) en muchas partidas y se da la
## media; lo que se funde o se vende al final sale de QuickFusion y de la venta rápida
## sobre la mochila de cada partida, sin equipar nada de lo que cae.

const G := WeaponQuality.Grade
const QUALITY_NAMES: Array[String] = ["Común", "Poco común", "Rara", "Épica", "Legendaria", "Mítica"]

var _data := {}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args.size() > 0 else 200
	var stages := _stages()
	_check_against_xp(stages)
	_print_income(stages, runs)
	_print_costs()
	quit()


# --- La lista de enemigos, tramo a tramo (como XpBudget.stages) ------------------------------

func _enemy(id: String) -> EnemyData:
	if not _data.has(id):
		_data[id] = load("res://resources/enemies/%s.tres" % id)
	return _data[id]


## [[nombre, [[id, jefe de grupo, veces], …], oro de misiones, XP de misiones], …]
func _stages() -> Array:
	var quest_gold := {"prologue": 0, "forest": 0, "temple": 0, "late": 0, "other": 0}
	var quest_xp := quest_gold.duplicate()
	var others: PackedStringArray = []
	for quest in QuestCatalog.get_default().quests:
		var id := String(quest.id)
		var key := "other"
		if id.begins_with("prologue_"):
			key = "prologue"
		elif quest.id in XpBudget.TEMPLE_QUESTS:
			key = "temple"
		elif quest.id in XpBudget.LATE_QUESTS:
			key = "late"
		elif id.begins_with("forest_") or id.begins_with("r1_"):
			key = "forest"
		quest_gold[key] += quest.reward_gold
		quest_xp[key] += quest.reward_xp
		if key == "other" and quest.reward_gold > 0:
			others.append("%s %d" % [id, quest.reward_gold])
	if quest_gold["other"] > 0:
		print("(misiones fuera de los tramos, no contadas: %s)" % ", ".join(others))

	var prologue: Array = [["gel_guard", false, 1.0]]
	var clearing := ClearingBuilder.new()
	for camp: Dictionary in clearing.camp_layout():
		for member: StringName in camp["members"]:
			prologue.append([XpBudget.NAMES[member], false, 1.0])
	clearing.free()

	var forest: Array = [["withered_root", false, 1.0]]
	forest.append_array(_camps([RegionOne.FOREST], 1.0 + XpBudget.FOREST_SWEEPS))
	forest.append_array(_camps([RegionOne.CAVE], 1.0 + XpBudget.CAVE_SWEEPS))
	for k in RegionOne.VERMIN_COUNT:
		forest.append([XpBudget.NAMES[RegionDirector.VERMIN_MEMBERS[k % RegionDirector.VERMIN_MEMBERS.size()]], false, 1.0])
	forest.append(["root_wraith", false, RegionOne.CORRUPTION.size() * 2.0])
	for id: StringName in RegionEncounters.LIST:
		for member: Array in RegionEncounters.LIST[id]["members"]:
			forest.append([XpBudget.NAMES[member[0]], member[1] != "", 1.0])

	var temple: Array = [["slime_king", false, 1.0], ["ash_stag", false, 1.0]]
	temple.append_array(_camps(["temple_1", "temple_2", "temple_3"], 1.0 + XpBudget.TEMPLE_SWEEPS))
	for id: StringName in TempleLayout.CHALLENGES:
		var challenge: Array = TempleLayout.CHALLENGES[id]
		temple.append_array(_waves(challenge[2], challenge[3] if challenge.size() > 3 else {}))

	var sap: Array = _camps([RegionOne.camp_key(RegionOne.CAVE, 1)], 1.0 + XpBudget.CAVE_SWEEPS)
	sap.append_array(_waves(CaveDepths.WAVES, CaveDepths.LEADERS))

	var late: Array = []
	for wave: Array in SideQuests.DUSK_WAVES:
		for member: Array in wave:
			late.append([XpBudget.NAMES[member[0]], member[1] != "", 1.0])

	return [
		["Prólogo", prologue, quest_gold["prologue"], quest_xp["prologue"]],
		["Bosque y cueva", forest, quest_gold["forest"], quest_xp["forest"]],
		["Templo y Rama", temple, quest_gold["temple"], quest_xp["temple"]],
		["Cántaro y Raíces hondas", sap, 0, 0],
		["Secundarias y la Prueba", late, quest_gold["late"], quest_xp["late"]],
	]


func _camps(keys: Array, times: float) -> Array:
	var kills: Array = []
	for key: String in keys:
		for camp: Dictionary in RegionOne.CAMPS.get(key, []):
			var members: Array = camp["members"]
			for k in members.size():
				kills.append([XpBudget.NAMES[members[k]], k == 0 and camp.has("leader"), times])
	return kills


func _waves(waves: Array, leaders: Dictionary) -> Array:
	var kills: Array = []
	for w in waves.size():
		var wave: Array = waves[w]
		for k in wave.size():
			kills.append([XpBudget.NAMES[wave[k]], k == 0 and leaders.has(w), 1.0])
	return kills


func _kill_xp(kill: Array) -> float:
	var xp := float(_enemy(kill[0]).xp_reward)
	return (roundi(xp * EnemyData.LEADER_XP) if kill[1] else xp) * float(kill[2])


## La XP de esta lista debe ser la de XpBudget (salvo el redondeo de las medias pasadas).
func _check_against_xp(stages: Array) -> void:
	var official := XpBudget.stages()
	var worst := 0.0
	for i in stages.size():
		var xp := float(stages[i][3])
		for kill: Array in stages[i][1]:
			xp += _kill_xp(kill)
		worst = maxf(worst, absf(xp - float(official[i][1])))
	print("Lista de enemigos comprobada con XpBudget: diferencia máxima de %.0f XP en un tramo%s" % [worst, "" if worst <= 3.0 else "  ← NO COINCIDE: revisar _stages()"])


# --- Lo que entra -----------------------------------------------------------------------------

func _print_income(stages: Array, runs: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	var count := stages.size()
	var kills_total: Array[float] = []
	var gold_kills: Array[float] = []
	var pieces: Array = []
	var sale: Array[float] = []
	var levels: Array[int] = []
	var xp_before := 0
	for i in count:
		kills_total.append(0.0)
		gold_kills.append(0.0)
		sale.append(0.0)
		pieces.append([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
		var stage_xp := 0.0 + float(stages[i][3])
		for kill: Array in stages[i][1]:
			stage_xp += _kill_xp(kill)
			kills_total[i] += float(kill[2])
		# Nivel a mitad de tramo: con él caen las piezas (GearItem.create(…, nivel del héroe)).
		levels.append(XpBudget.level_for(xp_before + roundi(stage_xp * 0.5)).x)
		xp_before += roundi(stage_xp)
	var final_level := XpBudget.level_for(xp_before).x

	# Cofres de la región (sin los de llaves, mapa y brújula del templo, que dan el objeto).
	var chest_ids: Array[StringName] = []
	for id: StringName in RegionOne.CHESTS:
		if not TempleLayout.CHEST_ITEMS.has(id):
			chest_ids.append(id)
	var chest_count := [0, 0, 0, 0]
	for id in chest_ids:
		chest_count[int(RegionOne.CHESTS[id][3])] += 1

	var chest_gold := 0.0
	var chest_pieces := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var fusion_steps := 0.0
	var fusion_gold := 0.0
	var fusion_rares := 0.0
	var bag_after_fusion := 0.0
	var sell_spare_count := 0.0
	var sell_spare_gold := 0.0
	var sell_all_gold := 0.0
	var bag_size := 0.0
	var commons_by_slot := {}
	var uncommons_by_slot := {}
	var rares_by_slot := {}
	var rare_trios := 0.0
	for run in runs:
		var profile := CharacterProfile.create("Oro", CharacterProfile.Sex.MALE, "ranger")
		profile.level = final_level
		var hero := CharacterProgression.create(profile)
		for i in count:
			for kill: Array in stages[i][1]:
				var data := _enemy(kill[0])
				var rank: int = EnemyData.Rank.ELITE if kill[1] else data.rank
				var times := int(floorf(kill[2])) + (1 if rng.randf() < fmod(kill[2], 1.0) else 0)
				for k in times:
					var drop := LootRoll.roll(data.loot, rank, levels[i], rng)
					gold_kills[i] += drop.gold
					for item in drop.gear:
						pieces[i][item.quality] += 1.0
						sale[i] += item.sell_value()
						hero.inventory.add(item)
		for id in chest_ids:
			var info: Array = RegionOne.CHESTS[id]
			var drop := RegionChest.roll(info[3], final_level - 2, rng, RegionOne.UNIQUE_ITEMS.get(id, []))
			chest_gold += drop.gold
			for item in drop.gear:
				chest_pieces[item.quality] += 1.0
				hero.inventory.add(item)
		bag_size += hero.inventory.bag.size()
		var rares_here := {}
		for item in hero.inventory.bag:
			sell_all_gold += item.sell_value()
			match item.quality:
				G.COMMON:
					commons_by_slot[item.slot()] = float(commons_by_slot.get(item.slot(), 0.0)) + 1.0
				G.UNCOMMON:
					uncommons_by_slot[item.slot()] = float(uncommons_by_slot.get(item.slot(), 0.0)) + 1.0
				G.RARE:
					rares_by_slot[item.slot()] = float(rares_by_slot.get(item.slot(), 0.0)) + 1.0
					rares_here[item.slot()] = int(rares_here.get(item.slot(), 0)) + 1
		# Épicas que salen de fundir Raras a mano: un trío por cada tres de la misma ranura.
		for slot: int in rares_here:
			rare_trios += int(rares_here[slot]) / 3
		for item in hero.quick_sell_items(G.RARE):
			sell_spare_count += 1.0
			sell_spare_gold += item.sell_value()
		hero.wallet.add_gold(1000000)
		var plan := QuickFusion.plan_spares(hero)
		fusion_steps += plan.steps.size()
		fusion_gold += plan.gold
		fusion_rares += plan.count_at(G.UNCOMMON)
		bag_after_fusion += hero.inventory.bag.size() - plan.consumed.size()

	var n := float(runs)
	print("\n== Lo que entra, por tramos (media de %d partidas; nivel final %d) ==" % [runs, final_level])
	print("Tramo | nivel | enemigos | oro de enemigos | oro de misiones | piezas (C/PC/R/É) | valor de venta")
	var sum_kills := 0.0
	var sum_gold := 0.0
	var sum_quests := 0
	var sum_sale := 0.0
	var sum_pieces := [0.0, 0.0, 0.0, 0.0]
	for i in count:
		var p: Array = pieces[i]
		print("%s | %d | %.0f | %.0f | %d | %.1f / %.1f / %.1f / %.1f | %.0f" % [stages[i][0], levels[i], kills_total[i], gold_kills[i] / n, stages[i][2], p[0] / n, p[1] / n, p[2] / n, p[3] / n, sale[i] / n])
		sum_kills += kills_total[i]
		sum_gold += gold_kills[i] / n
		sum_quests += int(stages[i][2])
		sum_sale += sale[i] / n
		for q in 4:
			sum_pieces[q] += p[q] / n
	print("TOTAL enemigos | | %.0f | %.0f | %d | %.1f / %.1f / %.1f / %.1f | %.0f" % [sum_kills, sum_gold, sum_quests, sum_pieces[0], sum_pieces[1], sum_pieces[2], sum_pieces[3], sum_sale])

	print("\n== Cofres de la región ==")
	print("%d comunes, %d raros, %d épicos, %d legendarios: %.0f de oro y %.1f piezas (%.1f Raras, %.1f Épicas, %.1f Legendarias)" % [chest_count[0], chest_count[1], chest_count[2], chest_count[3], chest_gold / n, (chest_pieces[2] + chest_pieces[3] + chest_pieces[4]) / n, chest_pieces[2] / n, chest_pieces[3] / n, chest_pieces[4] / n])
	var milestones := 0
	for id: StringName in RegionCompletion.MILESTONE_GOLD:
		milestones += int(RegionCompletion.MILESTONE_GOLD[id])
	print("Metas del Diario (50, 75 y 100 %%): %d de oro" % milestones)

	var income := sum_gold + sum_quests + chest_gold / n
	print("\n== Resumen del oro ==")
	print("Enemigos %.0f + misiones %d + cofres %.0f = %.0f de oro en mano al acabar la región" % [sum_gold, sum_quests, chest_gold / n, income])
	print("Con las metas del Diario: %.0f" % (income + milestones))
	print("Por enemigo: %.1f de oro de media" % (sum_gold / maxf(1.0, sum_kills)))

	print("\n== La mochila al acabar (sin equipar ni vender nada por el camino) ==")
	print("Piezas: %.0f. Venderlo todo daría %.0f de oro." % [bag_size / n, sell_all_gold / n])
	print("Venta rápida hasta Raras (lo que sobra): %.0f piezas por %.0f de oro." % [sell_spare_count / n, sell_spare_gold / n])
	print("Fusión rápida (lo que sobra, hasta Rara): %.1f fusiones por %.0f de oro; salen %.1f Raras y la mochila queda en %.0f piezas." % [fusion_steps / n, fusion_gold / n, fusion_rares / n, bag_after_fusion / n])
	print("Fundiendo a mano las Raras de tres en tres: %.1f Épicas por %.0f de oro." % [rare_trios / n, rare_trios / n * GearForge.FUSION_GOLD[G.RARE]])
	print("Por ranura (Comunes / Poco comunes / Raras):")
	for slot in GearSlot.all():
		print("  %s: %.1f / %.1f / %.1f" % [GearSlot.display_name(slot), float(commons_by_slot.get(slot, 0.0)) / n, float(uncommons_by_slot.get(slot, 0.0)) / n, float(rares_by_slot.get(slot, 0.0)) / n])

	# Lo que se repite: una pasada entera por los campamentos del bosque y el Draco semanal.
	var sweep_gold := 0.0
	var sweep_pieces := 0.0
	var sweep_kills := 0.0
	var sweep := _camps([RegionOne.FOREST], 1.0)
	for run in runs:
		for kill: Array in sweep:
			var data := _enemy(kill[0])
			var drop := LootRoll.roll(data.loot, EnemyData.Rank.ELITE if kill[1] else data.rank, final_level, rng)
			sweep_gold += drop.gold
			sweep_pieces += drop.gear.size()
	for kill: Array in sweep:
		sweep_kills += float(kill[2])
	print("\n== Lo que se repite ==")
	print("Una pasada por los campamentos del bosque (%.0f enemigos): %.0f de oro y %.1f piezas." % [sweep_kills, sweep_gold / n, sweep_pieces / n])
	print("Draco semanal: %d de oro, %d de esencia y una pieza Épica (o Legendaria, %d %%)." % [WeeklyBoss.GOLD_PER_WEEK, WeeklyBoss.ESSENCE_PER_WEEK, roundi(WeeklyBoss.LEGENDARY_CHANCE * 100.0)])


# --- En qué se va -----------------------------------------------------------------------------

func _print_costs() -> void:
	print("\n== En qué se va ==")
	for top: int in [6, 10, 12]:
		var armor := GearItem.create(&"iron_helm")
		var gold := 0
		var ore := 0
		while armor.level < top:
			var cost := GearForge.level_cost(armor)
			gold += cost.gold
			ore += int(cost.materials.get(GearForge.ORE, 0))
			armor.level += 1
		var weapon := GearItem.create(&"knight_sword")
		var weapon_gold := 0
		while weapon.level < top:
			weapon_gold += GearForge.level_cost(weapon).gold
			weapon.level += 1
		print("Subir una pieza de armadura del nivel 1 al %d: %d de oro y %d de mineral. Un arma: %d de oro. Las 8 ranuras: %d de oro." % [top, gold, ore, weapon_gold, gold * 7 + weapon_gold])
	var f := GearForge.FUSION_GOLD
	print("Fusión: %d / %d / %d de oro por paso (Común, Poco común, Rara)." % [f[0], f[1], f[2]])
	print("  Común → Rara: 4 fusiones, %d de oro y 8 Comunes más." % (3 * f[0] + f[1]))
	print("  Común → Épica: 13 fusiones, %d de oro y 26 Comunes más." % (9 * f[0] + 3 * f[1] + f[2]))
	print("  Seis piezas de un conjunto a Épica desde Común: %d de oro y 156 Comunes más (26 por ranura)." % (6 * (9 * f[0] + 3 * f[1] + f[2])))
	print("  Rara → Épica (con dos Raras que ya tengas): %d de oro." % f[2])
	print("Afinar: %d de oro por hueco en una Rara, %d en una Épica (más gel o polvo)." % [GearForge.TUNE_GOLD_PER_GRADE * G.RARE, GearForge.TUNE_GOLD_PER_GRADE * G.EPIC])
	print("Poción: %d de oro." % PotionBelt.PRICE)
	print("Fabricar un arma avanzada: %d de oro y %d de esencia; ascenderla: %d (Épica) y %d (Legendaria)." % [GearForge.CRAFT_COST[1], GearForge.CRAFT_COST[0], GearForge.ASCEND_COST[G.EPIC][1], GearForge.ASCEND_COST[G.LEGENDARY][1]])
	print("Fabricar una pieza de conjunto avanzado: %d de oro y %d de esencia; ascenderla: %d y %d." % [GearForge.SET_CRAFT_COST[1], GearForge.SET_CRAFT_COST[0], GearForge.SET_ASCEND_COST[G.EPIC][1], GearForge.SET_ASCEND_COST[G.LEGENDARY][1]])
	print("Morir en una incursión: se pierde el %d %% del oro y los materiales ganados en ella." % roundi(RaidLedger.DEATH_LOSS * 100.0))
