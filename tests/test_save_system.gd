extends "res://tests/test_case.gd"
## Guardado local: ciclo completo, atomicidad, copia de seguridad, migración.

const DIR := "user://tests/save_system"

var save: SaveSystem


func before_each() -> void:
	save = SaveSystem.new(DIR)
	save.delete_all()
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func _sample() -> CharacterProfile:
	var profile := CharacterProfile.create("Aria", CharacterProfile.Sex.FEMALE, "ranger")
	profile.level = 7
	profile.xp = 340
	profile.talents = {"def_vigor": 2, "mys_energy_well": 1}
	profile.attributes = {"strength": 10, "agility": 8}
	return profile


func test_no_save_initially() -> void:
	assert_false(save.has_save())
	assert_eq(save.load_profile().status, SaveSystem.Status.NO_SAVE)


func test_round_trip() -> void:
	var profile := _sample()
	assert_eq(save.save_profile(profile), OK)
	var loaded := SaveSystem.new(DIR).load_profile()
	assert_eq(loaded.status, SaveSystem.Status.OK)
	assert_eq(loaded.profile.to_dict(), profile.to_dict())
	assert_eq(loaded.profile.sex, CharacterProfile.Sex.FEMALE)
	assert_eq(loaded.profile.get_look(), "ranger")


func test_save_without_look_keeps_old_appearance() -> void:
	# Las partidas anteriores a los personajes KayKit sólo guardaban el sexo.
	var female := CharacterProfile.from_dict({"name": "Lyra", "sex": "female"})
	var male := CharacterProfile.from_dict({"name": "Kael", "sex": "male"})
	assert_eq(female.get_look(), "rogue")
	assert_eq(male.get_look(), "knight")
	assert_eq(HeroAppearance.for_profile(female).id, "rogue")


## Partidas anteriores a v0.48.1: la «cara» se traduce a peinado y barba; el estilo
## nuevo se guarda y se recupera.
func test_old_face_becomes_hair_and_beard() -> void:
	var bearded := CharacterProfile.from_dict({"name": "Kael", "sex": "male", "look": "barbarian", "face": "bearded"})
	assert_eq(bearded.get_style(), {"hair": &"shaved", "hair_color": &"grey", "beard": &"full", "beard_color": &"grey"})
	var raven := CharacterProfile.from_dict({"name": "Lyra", "sex": "female", "look": "mage", "face": "raven"})
	assert_eq(raven.get_style().hair, &"long")
	assert_eq(raven.get_style().beard, &"none")
	var fresh := CharacterProfile.from_dict({"name": "Nia", "sex": "female", "look": "rogue"})
	assert_eq(fresh.get_style().hair, &"ponytail", "sin cara ni estilo, el de su clase")
	var chosen := CharacterProfile.create("Aria", CharacterProfile.Sex.MALE, "knight", {"hair": &"tousled", "hair_color": &"platinum", "beard": &"goatee", "beard_color": &"red"})
	var loaded := CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(chosen.to_dict())))
	assert_eq(loaded.get_style(), {"hair": &"tousled", "hair_color": &"platinum", "beard": &"goatee", "beard_color": &"red"}, "el estilo sobrevive al guardado")
	assert_eq(HeroAppearance.by_id("no_existe").id, HeroAppearance.DEFAULT_ID)


func test_file_is_versioned_without_derived_stats() -> void:
	save.save_profile(_sample())
	var document: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save.main_path()))
	assert_eq(int(document["schema"]), SaveSystem.SCHEMA_VERSION)
	assert_false(str(document["meta"]["save_id"]).is_empty())
	for derived in ["max_health", "strength", "defense", "talent_points", "attribute_points"]:
		assert_false(document["profile"].has(derived), "no guarda %s" % derived)


func test_revision_increments_and_keeps_save_id() -> void:
	save.save_profile(_sample())
	var first_id: String = save.meta["save_id"]
	save.save_profile(_sample())
	assert_eq(int(save.meta["revision"]), 2)
	assert_eq(save.meta["save_id"], first_id)


func test_backup_is_used_when_main_is_corrupt() -> void:
	var profile := _sample()
	save.save_profile(profile)
	profile.level = 8
	save.save_profile(profile)
	var file := FileAccess.open(save.main_path(), FileAccess.WRITE)
	file.store_string("{ roto")
	file.close()
	var loaded := SaveSystem.new(DIR).load_profile()
	assert_eq(loaded.status, SaveSystem.Status.RECOVERED_FROM_BACKUP)
	assert_eq(loaded.profile.level, 7, "la copia es la versión anterior")


func test_missing_main_uses_backup() -> void:
	save.save_profile(_sample())
	save.save_profile(_sample())
	DirAccess.remove_absolute(save.main_path())
	assert_eq(SaveSystem.new(DIR).load_profile().status, SaveSystem.Status.RECOVERED_FROM_BACKUP)


func test_both_corrupt_reports_corrupt() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for path in [save.main_path(), save.backup_path()]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string("nope")
		file.close()
	assert_eq(save.load_profile().status, SaveSystem.Status.CORRUPT)
	save.quarantine()
	assert_false(save.has_save(), "los archivos ilegibles se apartan, no se borran")


func test_newer_schema_is_not_loaded() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open(save.main_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema": SaveSystem.SCHEMA_VERSION + 1, "profile": {"name": "Futuro"}}))
	file.close()
	assert_eq(save.load_profile().status, SaveSystem.Status.TOO_NEW)


## v0.80.0: sólo hay partidas de prueba; un formato anterior no se convierte.
func test_old_format_is_not_loaded() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open(save.main_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify({"name": "Antiguo", "level": 3}))
	file.close()
	assert_eq(save.load_profile().status, SaveSystem.Status.CORRUPT)
	assert_true(SaveSystem.migrate({"schema": SaveSystem.SCHEMA_VERSION - 1, "profile": {"name": "Viejo"}}).is_empty())


func test_no_temp_file_left_behind() -> void:
	save.save_profile(_sample())
	assert_false(FileAccess.file_exists(save.temp_path()))


func test_session_creates_saves_and_reloads() -> void:
	GameSession.use_storage(DIR)
	assert_false(GameSession.ensure_loaded())
	assert_eq(GameSession.start_new("  Kael  ", CharacterProfile.Sex.MALE), OK)
	GameSession.progression.grant_xp(915)
	GameSession.progression.invest_talent(&"sw_g1")
	GameSession.progression.allocate_attributes({Stat.AGILITY: 4, Stat.STRENGTH: 2})
	GameSession.save_now()
	var id := GameSession.progression.profile.character_id
	# "Cerrar y abrir el juego".
	GameSession.use_storage(DIR)
	assert_true(GameSession.ensure_loaded())
	var hero := GameSession.progression
	assert_eq(hero.profile.character_id, id)
	assert_eq(hero.profile.display_name, "Kael")
	assert_eq(hero.profile.level, 4)
	assert_eq(hero.talents.rank(&"sw_g1"), 1)
	assert_eq(hero.talents.points_available(), 1)
	assert_eq(hero.stats.get_int(Stat.AGILITY), 9)
	assert_eq(hero.attributes.points_available(), 6)
	GameSession.use_storage(DIR)


func test_session_rejects_invalid_name() -> void:
	GameSession.use_storage(DIR)
	assert_eq(GameSession.start_new(" ", CharacterProfile.Sex.MALE), ERR_INVALID_PARAMETER)
	assert_false(GameSession.has_hero())


func test_slots_are_independent() -> void:
	GameSession.use_storage(DIR)
	for n in range(1, GameSession.SLOT_COUNT + 1):
		SaveSystem.new(GameSession.slot_directory(n)).delete_all()
	assert_eq(GameSession.slot_directory(1), DIR, "la ranura 1 es la carpeta de siempre")
	assert_eq(GameSession.start_new("Uno", CharacterProfile.Sex.MALE), OK)
	GameSession.select_slot(2)
	assert_false(GameSession.ensure_loaded(), "la ranura 2 empieza vacía")
	assert_eq(GameSession.start_new("Dos", CharacterProfile.Sex.FEMALE), OK)
	assert_eq(GameSession.peek_slot(1).display_name, "Uno")
	assert_eq(GameSession.peek_slot(2).display_name, "Dos")
	assert_true(GameSession.peek_slot(3) == null)
	GameSession.select_slot(1)
	assert_true(GameSession.ensure_loaded())
	assert_eq(GameSession.progression.profile.display_name, "Uno", "cada ranura carga su héroe")
	GameSession.delete_slot(2)
	assert_true(GameSession.peek_slot(2) == null, "borrar una ranura")
	assert_eq(GameSession.peek_slot(1).display_name, "Uno", "no toca las demás")
	GameSession.delete_slot(1)
	GameSession.use_storage(DIR)


## v0.76.0: en partida el guardado escribe en otro hilo; dos seguidos no se pisan y lo
## último guardado es lo que queda.
func test_background_saves_write_the_latest_state() -> void:
	GameSession.use_storage(DIR)
	GameSession.get_storage().delete_all()
	assert_eq(GameSession.start_new("Nara", CharacterProfile.Sex.FEMALE), OK)
	GameSession.background = true
	GameSession.progression.wallet.add_gold(10)
	GameSession.save_now()
	GameSession.progression.wallet.add_gold(25)
	GameSession.save_now()
	assert_true(GameSession.busy(), "el segundo espera al primero")
	for i in 200:
		GameSession.flush_if_due()
		if not GameSession.busy():
			break
		OS.delay_msec(5)
	GameSession.background = false
	assert_false(GameSession.busy())
	var reloaded := SaveSystem.new(DIR).load_profile()
	assert_true(reloaded.has_profile())
	assert_eq(int(reloaded.profile.wallet.get("gold", 0)), GameSession.progression.wallet.gold(), "queda el último estado")
	assert_true(int(GameSession.get_storage().meta.get("revision", 0)) >= 3, "cada guardado sube la revisión")
	GameSession.use_storage(DIR)


## v1.0: con una partida más nueva se pide actualizar; crear otro héroe necesita dos
## pulsaciones y no toca la partida.
func test_too_new_notice_needs_two_presses_to_continue() -> void:
	var notice := SaveTooNewNotice.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(notice)
	var passed := [false]
	notice.dismissed.connect(func() -> void: passed[0] = true)
	notice._on_create()
	assert_false(passed[0], "la primera pulsación sólo avisa")
	notice._on_create()
	assert_true(passed[0], "la segunda deja crear otro héroe")
	if is_instance_valid(notice):
		notice.free()
