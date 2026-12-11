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


## Dónde juega el héroe: el claro en el prólogo; después la Plaza o el bosque (guardado).
func test_location_follows_the_story_and_is_saved() -> void:
	var profile := CharacterProfile.new()
	var story := StoryProgress.new(profile)
	assert_eq(story.location(), StoryProgress.CLEARING, "en el prólogo, el claro")
	story.set_location(StoryProgress.FOREST)
	assert_eq(story.location(), StoryProgress.CLEARING, "el prólogo manda aunque haya otro lugar guardado")
	profile.story["done"][String(StoryProgress.PROLOGUE_END)] = true
	assert_eq(story.location(), StoryProgress.FOREST)
	story.set_flag("forest_bonfire_1", true)
	var reloaded := CharacterProfile.from_dict(profile.to_dict())
	var again := StoryProgress.new(reloaded)
	assert_eq(again.location(), StoryProgress.FOREST, "el lugar se guarda")
	assert_true(again.flag("forest_bonfire_1", false), "las hogueras encendidas se guardan")
	again.set_location("nowhere")
	assert_eq(again.location(), StoryProgress.PLAZA, "un lugar desconocido vuelve a la Plaza")


## Capítulo 1: tras Bram, la llamada del bosque; Rama; y las tres hogueras.
func test_chapter_one_chain() -> void:
	var catalog := QuestCatalog.get_default()
	var call := catalog.find(&"forest_call")
	var bonfires := catalog.find(&"forest_bonfires")
	assert_true(call != null and bonfires != null, "existen las misiones del bosque")
	assert_true(call.prerequisites.has(&"arena_bram"), "el bosque se abre tras ver a Bram")
	assert_eq(call.objectives[0].target, &"forest", "primero se llega al bosque")
	assert_eq(call.objectives[1].target, &"rama", "y se habla con la Abuela Rama")
	assert_true(bonfires.prerequisites.has(&"forest_call"))
	assert_eq(bonfires.objectives[0].count, 3, "tres hogueras")
	var story := StoryProgress.new(CharacterProfile.new())
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	story.start_available()
	assert_true(story.is_active(&"forest_call"))
	story.notify(QuestObjective.Type.REACH, &"forest")
	story.notify(QuestObjective.Type.TALK, &"rama")
	assert_true(story.is_active(&"forest_bonfires"), "hablar con Rama abre las hogueras")
	for i in 3:
		story.notify(QuestObjective.Type.REACH, &"bonfire")
	assert_true(story.is_done(&"forest_bonfires"))


## C2: misiones de región (empiezan hablando) y el reto de Lumo.
func test_chapter_one_side_quests() -> void:
	var catalog := QuestCatalog.get_default()
	for quest_id: StringName in [&"forest_pip", &"forest_sefi", &"forest_dance"]:
		var quest := catalog.find(quest_id)
		assert_true(quest != null, "%s existe" % quest_id)
		if quest:
			assert_false(quest.auto_start, "%s no empieza sola" % quest_id)
			assert_true(quest.prerequisites.has(&"forest_call"), "%s llega tras hablar con Rama" % quest_id)
	assert_eq(catalog.find(&"forest_pip").objectives[0].count, 6, "seis luciérnagas")
	assert_true(catalog.find(&"forest_sefi").milestones.has(&"map_charted"), "Sefi abre el mapa")
	assert_true(catalog.find(&"forest_dance").reward_mastery > 0, "el reto da maestría")


func test_reset_count_restarts_a_step() -> void:
	var story := StoryProgress.new(CharacterProfile.new())
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram", &"forest_call"]:
		story.profile.story["done"][String(quest_id)] = true
	assert_true(story.start(&"forest_dance"))
	story.notify(QuestObjective.Type.USE_SKILL, &"main")
	story.notify(QuestObjective.Type.KILL, &"flawless")
	story.notify(QuestObjective.Type.KILL, &"flawless")
	var dance := story.catalog.find(&"forest_dance")
	assert_eq(story.count_of(dance), 2)
	story.reset_count(&"forest_dance")
	assert_eq(story.count_of(dance), 0, "la cuenta vuelve a 0")
	assert_eq(story.step_of(dance), 1, "sin cambiar de paso")


## C3: santuario (sellos, Rey Limo, Ciervo, cristal) y el final del capítulo.
func test_chapter_one_finale_chain() -> void:
	var catalog := QuestCatalog.get_default()
	var sanctuary := catalog.find(&"forest_sanctuary")
	var bloom := catalog.find(&"forest_bloom")
	assert_true(sanctuary != null and bloom != null, "existen las misiones del final")
	assert_true(sanctuary.prerequisites.has(&"forest_bonfires"), "el santuario llega tras las hogueras")
	var targets := sanctuary.objectives.map(func(o: QuestObjective) -> StringName: return o.target)
	assert_eq(targets, [&"sanctuary", &"seal", &"slime_king", &"ash_stag", &"crystal"])
	assert_true(bloom.milestones.has(&"chapter1_done"), "el final abre los portales")
	assert_true(ResourceLoader.exists("res://scenes/enemies/ash_stag.tscn"), "el Ciervo tiene escena")
	var story := StoryProgress.new(CharacterProfile.new())
	story.profile.story["done"]["prologue_portal"] = true
	story.set_location(StoryProgress.SANCTUARY)
	assert_eq(story.location(), StoryProgress.SANCTUARY, "el santuario es un lugar válido")
