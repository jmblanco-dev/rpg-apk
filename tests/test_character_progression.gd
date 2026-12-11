extends "res://tests/test_case.gd"
## Creación, experiencia, atributos, talentos y estadísticas del héroe.

var config: ProgressionConfig
var progression: CharacterProgression


func before_each() -> void:
	config = load(CharacterProgression.DEFAULT_CONFIG) as ProgressionConfig
	progression = CharacterProgression.create(CharacterProfile.create("Aria", CharacterProfile.Sex.FEMALE))


func _near(a: float, b: float, message: String = "") -> void:
	assert_true(absf(a - b) < 0.0001, "%s (obtenido %f, esperado %f)" % [message, a, b])


# --- Nombre ------------------------------------------------------------------------

func test_name_is_trimmed_and_collapsed() -> void:
	var result := NameValidator.validate("   Sir   Ñoño  ")
	assert_true(result.ok, result.error)
	assert_eq(result.name, "Sir Ñoño")


func test_name_rejects_empty_and_short() -> void:
	assert_false(NameValidator.validate("    ").ok)
	assert_false(NameValidator.validate("Al").ok)


func test_name_whitespace_is_normalized() -> void:
	assert_eq(NameValidator.validate("Ana\n").name, "Ana")
	assert_eq(NameValidator.validate("Ana\tLuz").name, "Ana Luz")


func test_name_rejects_too_long() -> void:
	assert_false(NameValidator.validate("A".repeat(NameValidator.MAX_LENGTH + 1)).ok)
	assert_true(NameValidator.validate("A".repeat(NameValidator.MAX_LENGTH)).ok)


func test_name_rejects_unsafe_characters() -> void:
	for bad in ["Ana\"", "Ana/..", "Ana\\x", "{Ana}", "An" + char(7) + "a", "<b>Ana", "1Ana", "Ana😀"]:
		assert_false(NameValidator.validate(bad).ok, "debería rechazar %s" % bad.c_escape())
	for good in ["Élodie", "O'Brien", "Jean-Luc", "Zoë 2", "Ægir"]:
		assert_true(NameValidator.validate(good).ok, "debería aceptar %s" % good)


# --- Sexo ----------------------------------------------------------------------------

func test_sex_does_not_change_stats() -> void:
	var male := CharacterProgression.create(CharacterProfile.create("Aren", CharacterProfile.Sex.MALE, "knight"))
	var female := CharacterProgression.create(CharacterProfile.create("Aria", CharacterProfile.Sex.FEMALE, "knight"))
	for hero: CharacterProgression in [male, female]:
		hero.grant_xp(5000)
		hero.allocate_attributes({Stat.STRENGTH: 10, Stat.AGILITY: 5})
	assert_eq(male.profile.level, female.profile.level)
	for stat: StringName in Stat.INFO:
		_near(male.stats.get_value(stat), female.stats.get_value(stat), String(stat))


# --- Experiencia -----------------------------------------------------------------------

func test_starts_at_level_one() -> void:
	assert_eq(progression.profile.level, 1)
	assert_eq(progression.profile.xp, 0)
	assert_eq(progression.talents.points_available(), 0)


func test_xp_curve_matches_config() -> void:
	assert_eq(config.xp_to_next(1), 60)
	assert_eq(config.xp_to_next(2), 170)
	assert_eq(config.xp_to_next(10), 1895)
	assert_eq(config.xp_to_next(config.max_level), 0)


func test_levels_up_exactly_at_threshold() -> void:
	assert_eq(progression.grant_xp(59), 0)
	assert_eq(progression.profile.level, 1)
	assert_eq(progression.grant_xp(1), 1)
	assert_eq(progression.profile.level, 2)
	assert_eq(progression.profile.xp, 0)


func test_multiple_levels_from_one_grant() -> void:
	var events: Array[int] = []
	progression.leveled_up.connect(func(level: int, _rewards: LevelRewards) -> void: events.append(level))
	# 60 + 170 + 310 = 540 → nivel 4 y sobran 10.
	assert_eq(progression.grant_xp(550), 3)
	assert_eq(progression.profile.level, 4)
	assert_eq(progression.profile.xp, 10)
	assert_eq(events, [2, 3, 4])


func test_max_level_stops_progression() -> void:
	progression.grant_xp(100000000)
	assert_eq(progression.profile.level, config.max_level)
	assert_eq(progression.profile.xp, 0)
	assert_eq(progression.grant_xp(500), 0)


func test_negative_xp_ignored() -> void:
	assert_eq(progression.grant_xp(-50), 0)
	assert_eq(progression.profile.xp, 0)


# --- Recompensas de nivel ---------------------------------------------------------------

func test_level_rewards() -> void:
	var talent_points: Array[int] = []
	var attribute_points: Array[int] = []
	var unlocked_all: Array[StringName] = []
	progression.leveled_up.connect(func(_level: int, rewards: LevelRewards) -> void:
		talent_points.append(rewards.talent_points)
		attribute_points.append(rewards.attribute_points)
		unlocked_all.append_array(rewards.unlocked))
	progression.grant_xp(550)
	assert_eq(talent_points, [1, 1, 1])
	assert_eq(attribute_points, [3, 3, 3])
	assert_eq(progression.talents.points_available(), 3)
	assert_eq(progression.attributes.points_available(), 9)
	assert_eq(unlocked_all, [&"talents"])


func test_level_grows_health_and_defense_but_not_attributes() -> void:
	var stats := progression.stats
	stats.clear_source(CharacterProgression.SOURCE_EQUIPMENT)  # sólo lo que da el nivel
	assert_eq(stats.get_int(Stat.STRENGTH), 5)
	assert_eq(stats.get_int(Stat.MAX_HEALTH), 120)
	_near(stats.get_value(Stat.CRIT_CHANCE), 0.12, "crítico nivel 1")
	progression.grant_xp(550)
	for attribute in Stat.ATTRIBUTES:
		assert_eq(stats.get_int(attribute), 5, "%s no sube solo" % attribute)
	assert_eq(stats.get_int(Stat.MAX_HEALTH), 165)
	assert_eq(stats.get_int(Stat.DEFENSE), 6)


# --- Atributos ------------------------------------------------------------------------------

func test_attribute_points_can_be_concentrated() -> void:
	progression.grant_xp(550)
	assert_eq(progression.allocate_attributes({Stat.STRENGTH: 9}), "")
	var stats := progression.stats
	assert_eq(stats.get_int(Stat.STRENGTH), 14)
	assert_eq(stats.get_int(Stat.AGILITY), 5)
	assert_eq(stats.get_base_attribute(Stat.STRENGTH), 14)
	_near(stats.get_value(Stat.PHYSICAL_DAMAGE), 1.28, "14 FUE → +28 %")
	assert_eq(progression.attributes.points_available(), 0)


func test_attribute_allocation_is_atomic() -> void:
	progression.grant_xp(60)
	assert_false(progression.allocate_attributes({Stat.STRENGTH: 2, Stat.SPIRIT: 2}).is_empty(), "4 > 3 puntos")
	assert_eq(progression.attributes.points_spent(), 0, "nada se aplica si el reparto no es válido")
	assert_false(progression.allocate_attributes({Stat.STRENGTH: -1}).is_empty())
	assert_false(progression.allocate_attributes({&"luck": 1}).is_empty())
	assert_eq(progression.allocate_attributes({Stat.STRENGTH: 1, Stat.AGILITY: 1, Stat.SPIRIT: 1}), "")
	assert_eq(progression.stats.get_int(Stat.SPIRIT), 6)


func test_attribute_reset_refunds_points() -> void:
	progression.grant_xp(60)
	progression.allocate_attributes({Stat.AGILITY: 3})
	assert_eq(progression.reset_attributes(), 3)
	assert_eq(progression.attributes.points_available(), 3)
	assert_eq(progression.stats.get_int(Stat.AGILITY), 5)


func test_attribute_preview_does_not_apply() -> void:
	progression.grant_xp(60)
	var preview := progression.stats.preview_with_allocated({Stat.STRENGTH: 3})
	assert_eq(preview.get_int(Stat.STRENGTH), 8)
	assert_eq(progression.stats.get_int(Stat.STRENGTH), 5)


func test_sanitize_drops_overspent_attributes() -> void:
	var profile := CharacterProfile.create("Test", CharacterProfile.Sex.MALE)
	profile.level = 2
	profile.attributes = {"strength": 50, "luck": 3}
	var hero := CharacterProgression.create(profile)
	assert_true(profile.attributes.is_empty())
	assert_eq(hero.attributes.points_available(), 3)


# --- Talentos ---------------------------------------------------------------------------

func test_talents_locked_before_unlock_level() -> void:
	progression.profile.bonus_talent_points = 5
	assert_false(progression.talents.can_invest(&"off_sharpened_edge"))
	assert_true(progression.invest_talent(&"off_sharpened_edge").contains("nivel"))


func test_invest_in_all_three_paths() -> void:
	progression.grant_xp(550)
	assert_eq(progression.invest_talent(&"off_sharpened_edge"), "")
	assert_eq(progression.invest_talent(&"def_vigor"), "")
	assert_eq(progression.invest_talent(&"mys_arcane_affinity"), "")
	assert_eq(progression.talents.points_available(), 0)
	assert_true(not progression.invest_talent(&"off_keen_eye").is_empty(), "sin puntos no se invierte")


func test_talents_modify_stats() -> void:
	progression.grant_xp(550)
	var stats := progression.stats
	var physical := stats.get_value(Stat.PHYSICAL_DAMAGE)
	var health := stats.get_value(Stat.MAX_HEALTH)
	var taken := stats.get_value(Stat.DAMAGE_TAKEN)
	progression.invest_talent(&"off_sharpened_edge")
	progression.invest_talent(&"def_vigor")
	progression.invest_talent(&"def_iron_skin")
	_near(stats.get_value(Stat.PHYSICAL_DAMAGE), physical + 0.04, "filo afilado")
	_near(stats.get_value(Stat.MAX_HEALTH), health * 1.05, "vigor")
	_near(stats.get_value(Stat.DAMAGE_TAKEN), taken - 0.03, "piel de hierro")


func test_path_requirement_without_completing_branch() -> void:
	progression.profile.level = 10
	assert_false(progression.talents.can_invest(&"off_brutal_strike"))
	for i in 3:
		progression.invest_talent(&"off_keen_eye")
	assert_eq(progression.invest_talent(&"off_brutal_strike"), "")
	# Los demás caminos siguen abiertos sin completar el ofensivo.
	assert_eq(progression.invest_talent(&"mys_energy_well"), "")


func test_max_rank_respected() -> void:
	progression.profile.level = 20
	for i in 7:
		progression.invest_talent(&"off_keen_eye")
	assert_eq(progression.talents.rank(&"off_keen_eye"), 5)


func test_reset_refunds_all_points() -> void:
	progression.grant_xp(550)
	progression.invest_talent(&"def_vigor")
	progression.invest_talent(&"def_vigor")
	var health_with := progression.stats.get_value(Stat.MAX_HEALTH)
	assert_eq(progression.reset_talents(), 2)
	assert_eq(progression.talents.points_available(), 3)
	assert_true(progression.stats.get_value(Stat.MAX_HEALTH) < health_with)


func test_rune_blade_adds_magic_damage() -> void:
	progression.profile.level = 10
	var stats := progression.stats
	stats.set_level(10)
	var before := stats.outgoing_damage(20, false)
	for i in 3:
		progression.invest_talent(&"mys_arcane_affinity")
	progression.invest_talent(&"mys_rune_blade")
	assert_true(stats.outgoing_damage(20, false) > before, "hoja rúnica aumenta el daño del golpe")


func test_sanitize_drops_unknown_and_overspent_talents() -> void:
	var profile := CharacterProfile.create("Test", CharacterProfile.Sex.MALE)
	profile.level = 3
	profile.talents = {"talento_borrado": 2, "def_vigor": 99}
	var hero := CharacterProgression.create(profile)
	assert_false(profile.talents.has("talento_borrado"))
	assert_true(hero.talents.points_available() >= 0)


# --- Combate y equipo --------------------------------------------------------------------

func test_damage_formulas() -> void:
	var stats := progression.stats
	stats.clear_source(CharacterProgression.SOURCE_EQUIPMENT)  # sin el equipo inicial
	# Nivel 1: FUE 5 → ×1,10. Crítico ×1,8.
	assert_eq(stats.outgoing_damage(20, false), 22)
	assert_eq(stats.outgoing_damage(20, true), 40)
	# Defensa 0 al nivel 1: daño íntegro.
	assert_eq(stats.incoming_damage(16), 16)
	stats.set_source(&"equipment", [StatModifier.make(Stat.DEFENSE, 100.0)])
	assert_eq(stats.incoming_damage(16), 8, "DEF 100 → mitad de daño")


func test_equipment_source_adds_to_attributes() -> void:
	var stats := progression.stats
	stats.set_source(&"equipment", [StatModifier.make(Stat.STRENGTH, 3.0)])
	assert_eq(stats.get_int(Stat.STRENGTH), 8)
	assert_eq(stats.get_base_attribute(Stat.STRENGTH), 5, "la base no incluye el equipo")
	_near(stats.get_value(Stat.PHYSICAL_DAMAGE), 1.16, "la fuerza del equipo alimenta la misma fórmula")


func test_caps_are_applied() -> void:
	var stats := progression.stats
	stats.set_source(&"test", [StatModifier.make(Stat.CRIT_CHANCE, 5.0), StatModifier.make(Stat.DAMAGE_TAKEN, -5.0)])
	_near(stats.get_value(Stat.CRIT_CHANCE), stats.rules.max_crit_chance, "tope de crítico")
	_near(stats.get_value(Stat.DAMAGE_TAKEN), stats.rules.min_damage_taken, "suelo de daño recibido")
