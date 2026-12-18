extends "res://tests/test_case.gd"
## Misiones, hitos y funciones por hitos (docs/STORY.md §8 y §13).


func _profile() -> CharacterProfile:
	return CharacterProfile.create("Lia", CharacterProfile.Sex.FEMALE, "rogue")


func _catalog() -> QuestCatalog:
	var first := QuestData.new()
	first.id = &"q1"
	first.title = "Primera"
	first.objectives = [QuestObjective.make(QuestObjective.Type.KILL, &"", 2, "Derrota enemigos"), QuestObjective.make(QuestObjective.Type.USE_SKILL, &"secondary", 1, "Usa la habilidad")] as Array[QuestObjective]
	first.milestones = [&"prologue_subboss"] as Array[StringName]
	first.reward_xp = 30
	first.reward_gold = 50
	var second := QuestData.new()
	second.id = &"q2"
	second.title = "Segunda"
	second.prerequisites = [&"q1"] as Array[StringName]
	second.objectives = [QuestObjective.make(QuestObjective.Type.DEFEAT_BOSS, &"slime_king", 1, "Derrota al jefe")] as Array[QuestObjective]
	var manual := QuestData.new()
	manual.id = &"q3"
	manual.auto_start = false
	manual.objectives = [QuestObjective.make(QuestObjective.Type.TALK, &"forge", 1, "Habla")] as Array[QuestObjective]
	var catalog := QuestCatalog.new()
	catalog.quests = [first, second, manual] as Array[QuestData]
	return catalog


func test_new_heroes_start_with_features_closed() -> void:
	var story := StoryProgress.new(_profile())
	assert_false(story.is_legacy())
	for feature in StoryFeatures.all_features():
		assert_false(story.is_unlocked(feature), "%s cerrada al empezar" % feature)
	assert_true(story.is_unlocked(&"settings"), "lo que no tiene hito está siempre abierto")
	var opened := story.reach(&"first_kill")
	assert_eq(opened, [StoryFeatures.SECONDARY_SKILL] as Array[StringName])
	assert_true(story.is_unlocked(StoryFeatures.SECONDARY_SKILL))
	assert_true(story.reach(&"first_kill").is_empty(), "un hito sólo se alcanza una vez")


func test_old_saves_keep_everything_open() -> void:
	var migrated := SaveSystem.migrate({"schema": 7, "meta": {}, "profile": {"name": "Veterano", "level": 9}})
	assert_eq(int(migrated["schema"]), SaveSystem.SCHEMA_VERSION)
	var profile := CharacterProfile.from_dict(migrated["profile"])
	var story := StoryProgress.new(profile)
	assert_true(story.is_legacy())
	for feature in StoryFeatures.all_features():
		assert_true(story.is_unlocked(feature), "%s abierta en partidas antiguas" % feature)


func test_quests_advance_step_by_step_and_chain() -> void:
	var story := StoryProgress.new(_profile(), _catalog())
	var completed: Array = []
	story.quest_completed.connect(func(quest: QuestData) -> void: completed.append(quest.id))
	story.start_available()
	assert_true(story.is_active(&"q1"))
	assert_false(story.is_active(&"q2"), "espera a sus requisitos")
	assert_false(story.is_active(&"q3"), "las manuales no empiezan solas")
	var quest := story.tracked()
	assert_eq(quest.id, &"q1")
	assert_eq(story.progress_text(quest), "0 / 2")
	assert_false(story.notify(QuestObjective.Type.USE_SKILL, &"secondary"), "un paso que aún no toca no cuenta")
	story.notify(QuestObjective.Type.KILL, &"slime")
	assert_eq(story.progress_text(quest), "1 / 2")
	story.notify(QuestObjective.Type.KILL, &"mushroom")
	assert_eq(story.step_of(quest), 1, "pasa al siguiente paso")
	assert_false(story.notify(QuestObjective.Type.USE_SKILL, &"main"), "otra habilidad no vale")
	story.notify(QuestObjective.Type.USE_SKILL, &"secondary")
	assert_eq(completed, [&"q1"])
	assert_true(story.is_done(&"q1"))
	assert_true(story.is_unlocked(StoryFeatures.MAIN_SKILL), "completarla alcanza su hito")
	assert_true(story.is_active(&"q2"), "la siguiente empieza sola")
	story.notify(QuestObjective.Type.DEFEAT_BOSS, &"other_boss")
	assert_true(story.is_active(&"q2"), "otro jefe no cuenta")
	story.notify(QuestObjective.Type.DEFEAT_BOSS, &"slime_king")
	assert_true(story.is_done(&"q2"))
	assert_true(story.start(&"q3"), "las manuales se empiezan a mano")
	assert_false(story.start(&"q3"), "y no dos veces")


func test_story_survives_save_and_load() -> void:
	var profile := _profile()
	var story := StoryProgress.new(profile, _catalog())
	story.start_available()
	story.notify(QuestObjective.Type.KILL)
	story.reach(&"first_loot")
	story.mark_seen("intro")
	var loaded := CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(profile.to_dict())))
	var again := StoryProgress.new(loaded, _catalog())
	assert_true(again.is_active(&"q1"))
	assert_eq(again.count_of(again.tracked()), 1, "conserva el contador")
	assert_true(again.is_unlocked(StoryFeatures.EQUIPMENT))
	assert_true(again.has_seen("intro"))


func test_progression_rewards_quests_and_reads_gates() -> void:
	var progression := CharacterProgression.create(_profile())
	progression.story.catalog = _catalog()
	var gold := progression.wallet.gold()
	assert_false(progression.is_feature_unlocked(StoryFeatures.TALENTS), "talentos cerrados hasta su hito")
	progression.story.start_available()
	progression.story.notify(QuestObjective.Type.KILL, &"", 2)
	progression.story.notify(QuestObjective.Type.USE_SKILL, &"secondary")
	assert_eq(progression.wallet.gold(), gold + 50, "la misión da su oro")
	assert_true(progression.profile.xp > 0 or progression.profile.level > 1, "y su experiencia")
	progression.story.reach(&"prologue_boss")
	progression.profile.level = 5
	assert_true(progression.is_feature_unlocked(StoryFeatures.TALENTS))


func test_gems_and_loot_open_their_features() -> void:
	var progression := CharacterProgression.create(_profile())
	progression.wallet.add_gems(5)
	assert_true(progression.story.is_unlocked(StoryFeatures.SHOP), "las primeras gemas abren la tienda")
	var drop := LootRoll.Drop.new()
	drop.gear.append(GearItem.create(&"leather_gloves"))
	progression.collect_loot(drop)
	assert_true(progression.story.is_unlocked(StoryFeatures.EQUIPMENT), "el primer botín abre el equipo")
	assert_false(progression.story.is_unlocked(StoryFeatures.FUSION), "fusión sólo con la forja abierta")


func test_quest_chain_is_valid() -> void:
	var catalog := QuestCatalog.get_default()
	assert_true(catalog.quests.size() >= 3)
	for quest in catalog.quests:
		assert_false(quest.objectives.is_empty(), "%s tiene pasos" % quest.id)
		for required in quest.prerequisites:
			assert_true(catalog.find(required) != null, "%s: requisito %s existe" % [quest.id, required])
		for milestone in quest.milestones:
			assert_true(StoryFeatures.MILESTONES.has(milestone), "%s: hito %s existe" % [quest.id, milestone])
		for line in quest.intro + quest.outro:
			assert_true(StorySpeakers.INFO.has(line.speaker), "%s: habla alguien conocido" % quest.id)
	# El prólogo va en orden y acaba en la Plaza.
	var previous: StringName = &""
	for quest_id in StoryProgress.PROLOGUE_QUESTS:
		var quest := catalog.find(quest_id)
		assert_true(quest != null, "%s existe" % quest_id)
		if quest and previous != &"":
			assert_true(quest.prerequisites.has(previous), "%s va después de %s" % [quest_id, previous])
		previous = quest_id
	assert_true(catalog.find(StoryProgress.PROLOGUE_END).milestones.has(&"reach_plaza"), "cruzar el portal lleva a la Plaza")


func test_new_heroes_start_in_the_prologue() -> void:
	var profile := CharacterProfile.new()
	var story := StoryProgress.new(profile)
	assert_true(story.in_prologue(), "un héroe nuevo empieza en el claro")
	profile.story["legacy"] = true
	assert_false(story.in_prologue(), "las partidas de antes de la historia van a la Plaza")


func test_old_arena_chain_counts_as_prologue() -> void:
	var finished := CharacterProfile.new()
	finished.story = {"milestones": {"prologue_boss": true}, "active": {"arena_bram": {"step": 0, "count": 0}}, "done": {"arena_awakening": true, "arena_slime_king": true}}
	var story := StoryProgress.new(finished)
	assert_false(story.in_prologue(), "quien venció al Rey Limo en la cadena antigua no repite el prólogo")
	assert_true(story.is_active(&"arena_bram"), "y sigue con Bram")
	var halfway := CharacterProfile.new()
	halfway.story = {"milestones": {"first_kill": true}, "active": {"arena_awakening": {"step": 1, "count": 0}}, "done": {}}
	var restarted := StoryProgress.new(halfway)
	assert_true(restarted.in_prologue() and restarted.active_quests().is_empty(), "quien la dejó a medias empieza el prólogo")
	assert_true(restarted.has_milestone(&"first_kill"), "sin perder lo que ya había abierto")


## v0.51.0: la Raíz Apagada deja el prólogo. Quien iba a enfrentarse a ella sigue con
## el portal y recibe lo que abría.
func test_prologue_root_is_retired() -> void:
	var waiting := CharacterProfile.new()
	waiting.story = {"milestones": {"prologue_subboss": true}, "active": {"prologue_root": {"step": 0, "count": 0}}, "done": {"prologue_arrival": true, "prologue_gel_guard": true}}
	var story := StoryProgress.new(waiting)
	assert_false(story.is_active(&"prologue_root"), "la misión de la Raíz desaparece")
	assert_true(story.is_unlocked(StoryFeatures.TALENTS), "y abre lo que abría la Raíz")
	story.start_available()
	assert_true(story.is_active(&"prologue_portal") and story.in_prologue(), "sigue con el portal")
	var beaten := CharacterProfile.new()
	beaten.story = {"milestones": {"prologue_boss": true}, "active": {"prologue_portal": {"step": 0, "count": 0}}, "done": {"prologue_arrival": true, "prologue_gel_guard": true, "prologue_root": true}}
	var after := StoryProgress.new(beaten)
	assert_true(after.is_active(&"prologue_portal") and after.is_unlocked(StoryFeatures.TALENTS), "quien ya la venció no pierde nada")


## Dónde juega el héroe: el claro en el prólogo; después la Plaza o la región (guardado).
func test_location_follows_the_story_and_is_saved() -> void:
	var profile := CharacterProfile.new()
	var story := StoryProgress.new(profile)
	assert_eq(story.location(), StoryProgress.CLEARING, "en el prólogo, el claro")
	story.set_location(RegionOne.FOREST)
	assert_eq(story.location(), StoryProgress.CLEARING, "el prólogo manda aunque haya otro lugar guardado")
	profile.story["done"][String(StoryProgress.PROLOGUE_END)] = true
	assert_eq(story.location(), RegionOne.FOREST)
	RegionState.new(story).discover(&"withered")
	var reloaded := CharacterProfile.from_dict(profile.to_dict())
	var again := StoryProgress.new(reloaded)
	assert_eq(again.location(), RegionOne.FOREST, "el lugar se guarda")
	assert_true(RegionState.new(again).is_discovered(&"withered"), "las fogatas descubiertas se guardan")
	for place in [RegionOne.CAVE, RegionOne.TEMPLE]:
		again.set_location(place)
		assert_eq(again.location(), place, "%s es un lugar válido" % place)
	again.set_location("nowhere")
	assert_eq(again.location(), StoryProgress.PLAZA, "un lugar desconocido vuelve a la Plaza")


## Región 1 (prompt 4): tras Bram, la llamada del bosque y Rama; la historia secundaria
## de las higueras (4-5 misiones encadenadas) abre el templo; el templo y el final.
func test_chapter_one_chain() -> void:
	var catalog := QuestCatalog.get_default()
	var call := catalog.find(&"forest_call")
	assert_true(call != null and call.prerequisites.has(&"arena_bram"), "el bosque se abre tras ver a Bram")
	assert_eq(call.objectives[0].target, &"forest", "primero se llega al bosque")
	assert_eq(call.objectives[1].target, &"rama", "y se habla con la Abuela Rama")
	var side: Array[StringName] = [&"r1_figs_call", &"r1_seeds", &"r1_vermin", &"r1_corruption", &"r1_clues"]
	var previous := &"forest_call"
	for quest_id in side:
		var quest := catalog.find(quest_id)
		assert_true(quest != null and quest.kind == QuestData.Kind.REGION, "%s es secundaria" % quest_id)
		if quest:
			assert_true(quest.prerequisites.has(previous), "%s llega tras %s" % [quest_id, previous])
		previous = quest_id
	var temple := catalog.find(&"r1_temple")
	# v0.73.0: entre las pistas y el templo, «El sello de raíces» (pide el mapa de Sefi y
	# las tres llamas de los guardianes).
	var seal := catalog.find(&"r1_seal")
	assert_true(seal != null and seal.prerequisites.has(&"r1_clues") and seal.prerequisites.has(&"r1_sefi"), "el sello pide las pistas y el mapa de Sefi")
	assert_true(temple.prerequisites.has(&"r1_seal"), "el sello abre el templo")
	assert_eq(seal.objectives.map(func(o: QuestObjective) -> StringName: return o.target), [&"guardian_flame", &"temple_seal"])
	assert_eq(seal.objectives[0].count, RegionOne.GUARDIAN_FLAMES.size(), "una por llama")
	var targets := temple.objectives.map(func(o: QuestObjective) -> StringName: return o.target)
	assert_eq(targets, [&"temple", &"puzzle_torches", &"puzzle_blocks", &"slime_king", &"puzzle_beam", &"ash_stag", &"crystal"])
	assert_true(catalog.find(&"r1_heart").milestones.has(&"chapter1_done"), "el final abre los portales")

	var story := StoryProgress.new(CharacterProfile.new())
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	story.start_available()
	story.notify(QuestObjective.Type.REACH, &"forest")
	story.notify(QuestObjective.Type.TALK, &"rama")
	assert_true(story.is_active(&"r1_figs_call"), "Rama habla de las higueras")
	assert_false(story.is_active(&"r1_temple"), "el templo sigue cerrado")
	story.notify(QuestObjective.Type.REACH, &"fig_glade")
	story.notify(QuestObjective.Type.REACH, &"fig_0")
	for i in 3:
		story.notify(QuestObjective.Type.COLLECT, &"seed")
	story.notify(QuestObjective.Type.REACH, &"fig_0")
	for i in RegionOne.VERMIN_COUNT:
		story.notify(QuestObjective.Type.KILL, &"vermin")
	story.notify(QuestObjective.Type.REACH, &"fig_1")
	for i in 3:
		story.notify(QuestObjective.Type.REACH, &"corruption")
	# v0.51.0: tras los focos, la Raíz Apagada (subjefe del bosque).
	assert_false(story.notify(QuestObjective.Type.REACH, &"fig_2"), "la higuera espera a que caiga la Raíz")
	story.notify(QuestObjective.Type.DEFEAT_BOSS, &"withered_root")
	story.notify(QuestObjective.Type.REACH, &"fig_2")
	assert_true(story.is_active(&"r1_clues"))
	story.notify(QuestObjective.Type.TALK, &"rama")
	assert_false(story.is_active(&"r1_temple"), "las pistas solas no abren el templo")
	assert_false(story.is_active(&"r1_seal"), "sin el mapa de Sefi el sello no empieza")
	story.profile.story["done"]["r1_sefi"] = true
	story.start_available()
	assert_true(story.is_active(&"r1_seal"), "con el mapa, Rama habla del sello")
	for i in RegionOne.GUARDIAN_FLAMES.size():
		assert_false(story.notify(QuestObjective.Type.REACH, &"temple_seal"), "el sello espera a las llamas")
		story.notify(QuestObjective.Type.REACH, &"guardian_flame")
	story.notify(QuestObjective.Type.REACH, &"temple_seal")
	assert_true(story.is_active(&"r1_temple"), "con el sello abierto, el templo")
	for target: StringName in [&"temple", &"puzzle_torches", &"puzzle_blocks"]:
		story.notify(QuestObjective.Type.REACH, target)
	story.notify(QuestObjective.Type.DEFEAT_BOSS, &"slime_king")
	story.notify(QuestObjective.Type.REACH, &"puzzle_beam")
	story.notify(QuestObjective.Type.DEFEAT_BOSS, &"ash_stag")
	story.notify(QuestObjective.Type.REACH, &"crystal")
	story.notify(QuestObjective.Type.TALK, &"rama")
	assert_true(story.is_done(&"r1_heart") and story.is_unlocked(StoryFeatures.PORTALS), "el cristal vuelve a Rama y se abren los portales")


## Sefi (misión de región que empieza hablando): fogatas y pistas de esquirlas.
func test_chapter_one_side_quests() -> void:
	var sefi := QuestCatalog.get_default().find(&"r1_sefi")
	assert_true(sefi != null and not sefi.auto_start, "la de Sefi no empieza sola")
	assert_true(sefi.prerequisites.has(&"forest_call"))
	assert_eq(sefi.objectives[0].target, &"waypoint")
	for old in StoryProgress.OLD_FOREST_QUESTS:
		assert_true(QuestCatalog.get_default().find(StringName(old)) == null, "%s ya no existe" % old)


## Seguimiento: una sola misión activa, la elegida con «Seguir»; principales y secundarias.
func test_tracked_quest_and_tabs() -> void:
	var story := StoryProgress.new(CharacterProfile.new())
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram", &"forest_call"]:
		story.profile.story["done"][String(quest_id)] = true
	story.start_available()
	assert_true(story.start(&"r1_sefi"))
	assert_true(story.side_quests(true).size() >= 2, "las de región van a Secundarias")
	assert_true(story.main_quests(true).is_empty())
	assert_eq(story.tracked().id, &"r1_figs_call", "sin elegir: la primera activa")
	assert_true(story.set_tracked(&"r1_sefi"))
	assert_eq(story.tracked().id, &"r1_sefi", "«Seguir» cambia la seguida")
	assert_false(story.set_tracked(&"r1_temple"), "no se sigue una que no está activa")
	var reloaded := StoryProgress.new(CharacterProfile.from_dict(story.profile.to_dict()))
	assert_eq(reloaded.tracked().id, &"r1_sefi", "la seguida se guarda")


## Partidas con el capítulo 1 anterior: terminado → la región cuenta como hecha; a medias
## → empieza la región nueva. Las misiones viejas desaparecen.
func test_old_forest_saves_migrate() -> void:
	var finished := CharacterProfile.new()
	finished.story = {"milestones": {"chapter1_done": true}, "active": {}, "flags": {"location": "sanctuary"},
		"done": {"prologue_portal": true, "arena_bram": true, "forest_call": true, "forest_bonfires": true, "forest_sanctuary": true, "forest_bloom": true}}
	var story := StoryProgress.new(finished)
	for quest_id in StoryProgress.REGION_ONE_STORY:
		assert_true(story.is_done(quest_id), "%s cuenta como hecha" % quest_id)
	assert_false(story.is_done(&"forest_bloom"), "la misión vieja se borra")
	assert_eq(story.location(), RegionOne.FOREST, "el santuario ya no existe: al bosque")
	var region := RegionState.new(story)
	assert_eq(region.figs_restored(), 3, "las higueras ya están despiertas")
	assert_eq(region.temple_puzzles_solved(), 3)
	assert_eq(region.shard_count(), 0, "las esquirlas siguen por encontrar")
	var halfway := CharacterProfile.new()
	halfway.story = {"milestones": {}, "active": {"forest_bonfires": {"step": 0, "count": 2}}, "flags": {},
		"done": {"prologue_portal": true, "arena_bram": true, "forest_call": true}}
	var restarted := StoryProgress.new(halfway)
	restarted.start_available()
	assert_false(restarted.is_active(&"forest_bonfires"), "la vieja a medias desaparece")
	assert_true(restarted.is_active(&"r1_figs_call"), "y empieza la región nueva")
