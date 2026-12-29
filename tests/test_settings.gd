extends "res://tests/test_case.gd"
## Ajustes del jugador (GameSettings) y borrado de la partida.

const PATH := "user://test_settings/settings.cfg"
const SAVE_DIR := "user://test_settings_save"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	DirAccess.remove_absolute(PATH)
	GameSettings.use_path(PATH)


func test_defaults_without_file() -> void:
	GameSettings.ensure_loaded()
	assert_true(GameSettings.vibration, "vibración activada por defecto")
	assert_true(GameSettings.damage_numbers)
	assert_false(GameSettings.show_fps)
	assert_eq(GameSettings.quality, GameSettings.Quality.HIGH)


func test_settings_survive_save_and_load() -> void:
	GameSettings.ensure_loaded()
	GameSettings.vibration = false
	GameSettings.damage_numbers = false
	GameSettings.show_fps = true
	GameSettings.quality = GameSettings.Quality.LOW
	GameSettings.set_music_volume(0.3)
	assert_eq(GameSettings.save(), OK)
	GameSettings.use_path(PATH)
	GameSettings.ensure_loaded()
	assert_false(GameSettings.vibration)
	assert_false(GameSettings.damage_numbers)
	assert_true(GameSettings.show_fps)
	assert_eq(GameSettings.quality, GameSettings.Quality.LOW)
	assert_true(is_equal_approx(GameSettings.music_volume, 0.3))


func test_bad_values_are_clamped() -> void:
	var file := ConfigFile.new()
	file.set_value("audio", "music", 7.0)
	file.set_value("display", "quality", 99)
	file.save(PATH)
	GameSettings.ensure_loaded()
	assert_eq(GameSettings.music_volume, 1.0)
	assert_eq(GameSettings.quality, GameSettings.Quality.HIGH)


## v0.70.0: tres niveles, y cada uno quita algo más que el de encima.
func test_quality_levels_scale_down_the_work() -> void:
	GameSettings.ensure_loaded()
	GameSettings.quality = GameSettings.Quality.MEDIUM
	assert_eq(GameSettings.save(), OK)
	GameSettings.use_path(PATH)
	GameSettings.ensure_loaded()
	assert_eq(GameSettings.quality, GameSettings.Quality.MEDIUM, "la calidad media se guarda")
	var heights: Array[float] = []
	var decor: Array[float] = []
	var particles: Array[float] = []
	for quality: int in [GameSettings.Quality.LOW, GameSettings.Quality.MEDIUM, GameSettings.Quality.HIGH]:
		GameSettings.quality = quality as GameSettings.Quality
		heights.append(GraphicsSettings.target_height())
		decor.append(GraphicsSettings.decor_scale())
		particles.append(GraphicsSettings.particle_scale())
	for i in 2:
		assert_true(heights[i] < heights[i + 1], "más resolución 3D al subir la calidad")
		assert_true(decor[i] < decor[i + 1], "más hierba y adornos al subir la calidad")
		assert_true(particles[i] < particles[i + 1], "más partículas al subir la calidad")
	GameSettings.quality = GameSettings.Quality.LOW
	assert_false(GraphicsSettings.shadows(), "en Baja no hay sombras del sol")
	assert_false(GraphicsSettings.clouds())
	GameSettings.quality = GameSettings.Quality.MEDIUM
	assert_true(GraphicsSettings.shadows())
	assert_false(GraphicsSettings.light_shafts(), "los rayos de luz, sólo en Alta")
	GameSettings.quality = GameSettings.Quality.HIGH
	assert_true(GraphicsSettings.light_shafts())


func test_volume_drives_audio_buses() -> void:
	GameSettings.ensure_loaded()
	GameSettings.set_sfx_volume(0.0)
	var sfx := AudioServer.get_bus_index(GameSettings.SFX_BUS)
	assert_true(sfx >= 0, "existe el bus de efectos")
	assert_true(AudioServer.is_bus_mute(sfx), "volumen 0 silencia")
	GameSettings.set_sfx_volume(0.5)
	assert_false(AudioServer.is_bus_mute(sfx))
	assert_true(AudioServer.get_bus_index(GameSettings.MUSIC_BUS) >= 0, "existe el bus de música")


func test_vibration_respects_setting_and_gap() -> void:
	GameSettings.ensure_loaded()
	GameSettings.vibration = false
	assert_false(GameSettings.vibrate(GameSettings.Haptic.HURT), "apagada no vibra")
	GameSettings.vibration = true
	assert_true(GameSettings.vibrate(GameSettings.Haptic.HURT))
	assert_false(GameSettings.vibrate(GameSettings.Haptic.HURT), "dos golpes seguidos: una vibración")
	assert_true(GameSettings.vibrate(GameSettings.Haptic.BIG_KILL), "matar a un jefe siempre vibra")
	assert_eq(GameSettings.haptic_count, 2)


func test_damage_numbers_can_be_hidden() -> void:
	GameSettings.damage_numbers = false
	# Sin escena no debe intentar crear nada ni fallar.
	CombatFX.damage_number(Vector3.ZERO, 12, false)
	GameSettings.damage_numbers = true


func test_low_quality_renders_fewer_pixels() -> void:
	assert_true(GraphicsSettings.scale_for(1080.0, GraphicsSettings.LOW_3D_HEIGHT) < GraphicsSettings.scale_for(1080.0))


func test_delete_hero_removes_save_but_not_settings() -> void:
	GameSettings.vibration = false
	GameSettings.save()
	GameSession.use_storage(SAVE_DIR)
	assert_eq(GameSession.start_new("Nia", CharacterProfile.Sex.FEMALE), OK)
	GameSession.save_now()
	assert_true(GameSession.get_storage().has_save())
	GameSession.delete_hero()
	assert_false(GameSession.has_hero())
	assert_false(GameSession.get_storage().has_save(), "no queda partida")
	GameSession.use_storage(SAVE_DIR)
	assert_false(GameSession.ensure_loaded(), "al volver a abrir no hay héroe")
	assert_true(FileAccess.file_exists(PATH), "los ajustes siguen ahí")
	GameSession.get_storage().delete_all()
	GameSettings.use_path(GameSettings.DEFAULT_PATH)


## v1.0.1: los números no se pisan entre sí ni con la barra de vida.
func test_floating_numbers_never_share_a_place() -> void:
	var label := Label3D.new()
	CombatFX._texts = [{"label": label, "at": Vector2(1.0, 2.0), "half": Vector2(0.3, 0.15)}]
	assert_false(CombatFX._text_fits(Vector2(1.2, 2.1), Vector2(0.3, 0.15)), "encima de otro no cabe")
	assert_true(CombatFX._text_fits(Vector2(-1.0, 2.0), Vector2(0.3, 0.15)), "al otro lado de la barra, sí")
	assert_true(CombatFX._text_fits(Vector2(1.0, 2.4), Vector2(0.3, 0.15)), "un renglón más arriba, sí")
	label.free()
	CombatFX._forget_old_texts()
	assert_true(CombatFX._texts.is_empty(), "un texto que ya no existe deja su sitio")


func test_ground_marks_speak_with_shape_not_only_colour() -> void:
	var seen := {}
	for style: CombatFX.Marker in CombatFX.Marker.values():
		var material := CombatFX.marker_material(style)
		assert_eq(int(material.get_shader_parameter(&"style")), int(style))
		seen[material] = true
	assert_eq(seen.size(), CombatFX.Marker.size(), "un material por clase de marca")


## v1.0.1: cada familia de armas deja su propia marca, no la misma con otro color.
func test_each_weapon_family_leaves_its_own_mark() -> void:
	var seen: Array = []
	for family: StringName in [&"sword", &"greatsword", &"dagger", &"bow", &"staff"]:
		assert_true(CombatFX.WEAPON_MARKS.has(family), "%s tiene marca" % family)
		var mark: int = CombatFX.WEAPON_MARKS[family][0]
		assert_true(not seen.has(mark), "la de %s no la usa otra arma" % family)
		seen.append(mark)
		assert_eq(CombatFX.mark_material(mark).get_shader_parameter(&"style"), mark, "y su dibujo es el suyo")
