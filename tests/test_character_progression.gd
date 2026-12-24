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
	assert_eq(config.xp_to_next(1), 130)
	assert_eq(config.xp_to_next(2), 300)
	assert_eq(config.xp_to_next(10), 2060)
	assert_eq(config.xp_to_next(config.max_level), 0)


## v0.81.0: curva por tramos. Siempre sube, cada tramo arranca un poco por encima de donde
## acaba el anterior y crece más deprisa que él.
func test_xp_curve_by_tiers() -> void:
	assert_eq(config.tier_of(1), 0)
	assert_eq(config.tier_of(11), 0)
	assert_eq(config.tier_of(12), 1)
	assert_eq(config.tier_of(30), 2)
	for level in range(1, config.max_level - 1):
		assert_true(config.xp_to_next(level + 1) > config.xp_to_next(level), "la XP siempre sube (%d → %d)" % [level, level + 1])
	var jump_12 := float(config.xp_to_next(12)) / config.xp_to_next(11)
	var jump_30 := float(config.xp_to_next(30)) / config.xp_to_next(29)
	assert_true(jump_12 > 1.15 and jump_12 < 1.35, "al pasar al tramo 2 se nota, sin saltar (%.2f)" % jump_12)
	assert_true(jump_30 > 1.15 and jump_30 < 1.35, "al pasar al tramo 3 igual (%.2f)" % jump_30)
	var total := 0
	for level in range(1, config.max_level):
		total += config.xp_to_next(level)
	assert_true(total > 1500000 and total < 3500000, "hasta el 80: %d" % total)


func test_levels_up_exactly_at_threshold() -> void:
	assert_eq(progression.grant_xp(129), 0)
	assert_eq(progression.profile.level, 1)
	assert_eq(progression.grant_xp(1), 1)
	assert_eq(progression.profile.level, 2)
	assert_eq(progression.profile.xp, 0)


func test_multiple_levels_from_one_grant() -> void:
	var events: Array[int] = []
	progression.leveled_up.connect(func(level: int, _rewards: LevelRewards) -> void: events.append(level))
	# 130 + 300 + 485 = 915 → nivel 4 y sobran 10.
	assert_eq(progression.grant_xp(925), 3)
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
	progression.grant_xp(915)
	assert_eq(talent_points, [1, 0, 1], "puntos de talento sólo en niveles pares")
	assert_eq(attribute_points, [3, 3, 3])
	assert_eq(progression.talents.points_available(), 2)
	assert_eq(progression.attributes.points_available(), 12, "3 del nivel 1 + 3 por subida")
	assert_eq(unlocked_all, [&"talents"])


func test_level_grows_health_and_defense_but_not_attributes() -> void:
	var stats := progression.stats
	stats.clear_source(CharacterProgression.SOURCE_EQUIPMENT)  # sólo lo que da el nivel
	assert_eq(stats.get_int(Stat.STRENGTH), 5)
	assert_eq(stats.get_int(Stat.MAX_HEALTH), 120)
	_near(stats.get_value(Stat.CRIT_CHANCE), 0.12, "crítico nivel 1")
	progression.grant_xp(915)
	for attribute in Stat.ATTRIBUTES:
		assert_eq(stats.get_int(attribute), 5, "%s no sube solo" % attribute)
	assert_eq(stats.get_int(Stat.MAX_HEALTH), 165)
	# 2 por nivel + Vitalidad y Fuerza iniciales (5 · 0,5 + 5 · 0,5 con espada y escudo).
	stats.set_weapon_style(WeaponData.Style.SWORD_SHIELD)
	assert_eq(stats.get_int(Stat.DEFENSE), 11)


# --- Atributos ------------------------------------------------------------------------------

func test_attribute_points_can_be_concentrated() -> void:
	progression.grant_xp(915)
	assert_eq(progression.allocate_attributes({Stat.STRENGTH: 9}), "")
	var stats := progression.stats
	stats.set_weapon_style(WeaponData.Style.SWORD_SHIELD)
	assert_eq(stats.get_int(Stat.STRENGTH), 14)
	assert_eq(stats.get_int(Stat.AGILITY), 5)
	assert_eq(stats.get_base_attribute(Stat.STRENGTH), 14)
	_near(stats.get_value(Stat.PHYSICAL_DAMAGE), 1.0 + (0.8 * 14 + 0.2 * 5) * 0.02, "espada: 80 % de 14 FUE + 20 % de 5 VIT")
	assert_eq(progression.attributes.points_available(), 3)


func test_attribute_allocation_is_atomic() -> void:
	progression.grant_xp(130)
	assert_false(progression.allocate_attributes({Stat.STRENGTH: 4, Stat.INTELLECT: 3}).is_empty(), "7 > 6 puntos")
	assert_eq(progression.attributes.points_spent(), 0, "nada se aplica si el reparto no es válido")
	assert_false(progression.allocate_attributes({Stat.STRENGTH: -1}).is_empty())
	assert_false(progression.allocate_attributes({&"luck": 1}).is_empty())
	assert_eq(progression.allocate_attributes({Stat.STRENGTH: 1, Stat.AGILITY: 1, Stat.INTELLECT: 1}), "")
	assert_eq(progression.stats.get_int(Stat.INTELLECT), 6)


func test_attribute_reset_refunds_points() -> void:
	progression.grant_xp(130)
	progression.allocate_attributes({Stat.AGILITY: 3})
	assert_eq(progression.reset_attributes(), 3)
	assert_eq(progression.attributes.points_available(), 6)
	assert_eq(progression.stats.get_int(Stat.AGILITY), 5)


func test_attribute_preview_does_not_apply() -> void:
	progression.grant_xp(130)
	var preview := progression.stats.preview_with_allocated({Stat.STRENGTH: 3})
	assert_eq(preview.get_int(Stat.STRENGTH), 8)
	assert_eq(progression.stats.get_int(Stat.STRENGTH), 5)


func test_sanitize_drops_overspent_attributes() -> void:
	var profile := CharacterProfile.create("Test", CharacterProfile.Sex.MALE)
	profile.level = 2
	profile.attributes = {"strength": 50, "luck": 3}
	var hero := CharacterProgression.create(profile)
	assert_true(profile.attributes.is_empty())
	assert_eq(hero.attributes.points_available(), 6)


# --- Talentos ---------------------------------------------------------------------------

func test_talents_locked_before_unlock_level() -> void:
	progression.profile.bonus_talent_points = 5
	assert_false(progression.talents.can_invest(&"sw_p1"))
	assert_true(progression.invest_talent(&"sw_p1").contains("nivel"))


func test_talent_points_only_at_key_levels() -> void:
	assert_eq(config.talent_points_at(1), 0)
	assert_eq(config.talent_points_at(2), 1)
	assert_eq(config.talent_points_at(3), 1, "los niveles impares no dan")
	assert_eq(config.talent_points_at(39), 19)
	assert_eq(config.talent_points_at(40), 21, "punto extra en el 40")
	assert_eq(config.talent_points_at(80), 42, "punto extra en el 80")
	assert_eq(config.talent_points_at(80), TalentCatalog.BRANCH_POINTS, "al máximo, justo una rama")
	for path in TalentCatalog.PATHS:
		assert_eq(progression.catalog.path_max_ranks(path), TalentCatalog.BRANCH_POINTS, "rama %d" % path)


func test_points_can_be_spread_across_branches() -> void:
	progression.grant_xp(915)
	assert_eq(progression.talents.points_available(), 2)
	assert_eq(progression.invest_talent(&"sw_p1"), "")
	assert_eq(progression.invest_talent(&"gs_p1"), "")
	assert_eq(progression.talents.points_available(), 0)
	assert_true(not progression.invest_talent(&"dg_p1").is_empty(), "sin puntos no se invierte")


func test_only_the_equipped_weapon_branch_applies() -> void:
	_at_level(30)
	var stats := progression.stats
	_equip(&"twin_daggers")
	var physical := stats.get_value(Stat.PHYSICAL_DAMAGE)
	progression.invest_talent(&"sw_p1")
	_near(stats.get_value(Stat.PHYSICAL_DAMAGE), physical, "el pasivo de espada no vale con dagas")
	progression.invest_talent(&"dg_p1")
	_near(stats.get_value(Stat.PHYSICAL_DAMAGE), physical + 0.03, "el de dagas sí")
	_equip(&"knight_sword")
	var sword_physical := stats.get_value(Stat.PHYSICAL_DAMAGE)
	_equip(&"twin_daggers")
	_near(stats.get_value(Stat.PHYSICAL_DAMAGE), physical + 0.03)
	assert_true(sword_physical > 0.0)


func test_general_nodes_work_with_any_weapon() -> void:
	_at_level(30)
	_equip(&"arcane_staff")
	var health := progression.stats.get_value(Stat.MAX_HEALTH)
	assert_true(progression.catalog.find(&"sw_g1").general)
	assert_eq(progression.invest_talent(&"sw_g1"), "")
	_near(progression.stats.get_value(Stat.MAX_HEALTH), health * 1.03, "vida de la rama de espada con el bastón")


func test_branch_thresholds() -> void:
	_at_level(30)
	# v1.0: el primer umbral es 3 (antes 5 y, antes, 8): en la región 1 da tiempo a la
	# habilidad, a la regla de la senda y a su forma (tests/test_sendas.gd).
	assert_true(progression.talents.check_invest(&"dg_skill_blade_fan").contains("3 puntos"))
	for id in [&"dg_g1", &"dg_g1", &"dg_g1"]:
		progression.invest_talent(id)
	assert_eq(progression.invest_talent(&"dg_skill_blade_fan"), "")
	assert_true(progression.talents.check_invest(&"dg_p2").contains("5 puntos"))


func test_attribute_requirement() -> void:
	_at_level(60)
	_fill(TalentData.Path.DAGGERS, 16)
	assert_true(progression.talents.check_invest(&"dg_p3").contains("Agilidad"), "pide 30 de Agilidad")
	assert_eq(progression.allocate_attributes({&"agility": 25}), "")
	assert_eq(progression.invest_talent(&"dg_p3"), "")
	_equip(&"twin_daggers")
	var speed := progression.stats.get_value(Stat.ATTACK_SPEED)
	progression.reset_attributes()
	assert_true(progression.stats.get_value(Stat.ATTACK_SPEED) < speed, "sin los atributos, el nodo se apaga")


func test_only_one_branch_can_be_completed() -> void:
	_at_level(80)
	progression.profile.bonus_talent_points = 60
	progression.allocate_attributes({&"strength": 60, &"agility": 60})
	_fill(TalentData.Path.SWORD_SHIELD, 999)
	assert_true(progression.talents.is_path_complete(TalentData.Path.SWORD_SHIELD))
	_fill(TalentData.Path.GREATSWORD, TalentCatalog.BRANCH_POINTS - 1)
	var missing := &""
	for talent in progression.catalog.in_path(TalentData.Path.GREATSWORD):
		if progression.talents.rank(talent.id) < talent.max_rank:
			missing = talent.id
	assert_true(progression.invest_talent(missing).contains("dos"), "no se completa una segunda rama")
	assert_false(progression.talents.is_path_complete(TalentData.Path.GREATSWORD))


func test_max_rank_respected() -> void:
	_at_level(20)
	for i in 7:
		progression.invest_talent(&"dg_g1")
	assert_eq(progression.talents.rank(&"dg_g1"), 3)


func test_reset_is_free_but_only_at_base() -> void:
	progression.grant_xp(915)
	progression.invest_talent(&"sw_g1")
	progression.invest_talent(&"sw_g1")
	progression.at_base = false
	assert_eq(progression.reset_talents(), -1, "fuera de la Plaza no se reinicia")
	assert_eq(progression.reset_attributes(), -1)
	assert_eq(progression.talents.points_available(), 0)
	progression.at_base = true
	var health_with := progression.stats.get_value(Stat.MAX_HEALTH)
	assert_eq(progression.reset_talents(), 2)
	assert_eq(progression.talents.points_available(), 2)
	assert_true(progression.stats.get_value(Stat.MAX_HEALTH) < health_with)


func test_skills_unlock_and_fill_their_slot() -> void:
	_at_level(40)
	var daggers := WeaponCatalog.get_default().find(&"twin_daggers")
	var loadout := progression.loadout
	assert_eq(loadout.options(daggers, 0).size(), 1, "al principio, sólo la inicial")
	assert_true(not progression.select_skill(WeaponData.Style.DAGGERS, 0, &"dg_blade_fan").is_empty(), "bloqueada")
	_fill(TalentData.Path.DAGGERS, 8)
	assert_eq(progression.invest_talent(&"dg_skill_blade_fan"), "")
	assert_eq(loadout.options(daggers, 0).size(), 2)
	assert_true(progression.select_skill(WeaponData.Style.DAGGERS, 1, &"dg_blade_fan").contains("ranura"), "una estándar no va en la ulti")
	assert_true(progression.select_skill(WeaponData.Style.STAFF, 0, &"dg_blade_fan").contains("otra arma"))
	assert_eq(progression.select_skill(WeaponData.Style.DAGGERS, 0, &"dg_blade_fan"), "")
	assert_eq(loadout.resolve(daggers, 0).id, &"dg_blade_fan")
	assert_eq(loadout.resolve(daggers, 1), daggers.ultimate, "la ulti sigue siendo la inicial")
	progression.reset_talents()
	assert_eq(loadout.resolve(daggers, 0), daggers.skill, "sin el nodo vuelve la inicial")


func test_every_weapon_has_three_standard_and_two_ultis() -> void:
	var skills := SkillCatalog.get_default()
	for weapon in WeaponCatalog.get_default().weapons:
		if weapon.advanced:
			continue
		assert_eq(skills.for_slot(weapon.style, 0).size() + 1, 3, "%s estándar" % weapon.display_name)
		assert_eq(skills.for_slot(weapon.style, 1).size() + 1, 2, "%s ultis" % weapon.display_name)
	for skill in skills.skills:
		var unlocked_by := 0
		for talent in progression.catalog.talents:
			if talent.unlocks_skill == skill.id:
				unlocked_by += 1
				assert_eq(int(talent.path), skill.style, "la habilidad está en la rama de su arma")
		assert_eq(unlocked_by, 1, String(skill.id))


func test_mastery_boosts_all_skills() -> void:
	assert_eq(progression.skill_power(WeaponData.Style.DAGGERS), 1.0)
	progression.grant_mastery_xp(WeaponData.Style.DAGGERS, 100000.0)
	var level := progression.mastery.level(WeaponData.Style.DAGGERS)
	_near(progression.skill_power(WeaponData.Style.DAGGERS), 1.0 + 0.05 * (level - 1))


func test_weapon_change_only_out_of_combat() -> void:
	var staff := GearItem.create(&"arcane_staff")
	progression.inventory.add(staff)
	progression.in_combat = true
	assert_true(progression.equip_item(staff).contains("combate"))
	assert_false(progression.equip_weapon(&"arcane_staff"))
	progression.in_combat = false
	assert_eq(progression.equip_item(staff), "")


func test_sanitize_drops_unknown_and_overspent_talents() -> void:
	var profile := CharacterProfile.create("Test", CharacterProfile.Sex.MALE)
	profile.level = 3
	profile.talents = {"talento_borrado": 2, "sw_p1": 99}
	var hero := CharacterProgression.create(profile)
	assert_false(profile.talents.has("talento_borrado"))
	assert_true(hero.talents.points_available() >= 0)


# --- Sets -----------------------------------------------------------------------------

func test_sets_save_and_load_only_at_base() -> void:
	_at_level(30)
	_equip(&"twin_daggers")
	progression.allocate_attributes({&"agility": 10})
	progression.invest_talent(&"dg_g1")
	var sets := progression.sets
	assert_eq(sets.save(-1, "  Asesina  "), 0)
	assert_eq(sets.set_name(0), "Asesina")
	progression.reset_attributes()
	progression.reset_talents()
	_equip(&"arcane_staff")
	progression.at_base = false
	assert_true(sets.load_set(0)[0].contains("Plaza"), "fuera de la Plaza no se carga")
	assert_eq(progression.stats.weapon_style, WeaponData.Style.STAFF)
	progression.at_base = true
	assert_eq(sets.load_set(0).size(), 0)
	assert_eq(progression.stats.weapon_style, WeaponData.Style.DAGGERS, "vuelve el arma")
	assert_eq(progression.attributes.allocated(&"agility"), 10)
	assert_eq(progression.talents.rank(&"dg_g1"), 1)
	for i in 4:
		sets.save(-1)
	assert_eq(sets.count(), HeroSets.MAX_SETS)
	assert_eq(sets.save(-1), -1, "como mucho cinco")
	var data := progression.profile.to_dict()
	assert_eq(CharacterProfile.from_dict(data).sets.size(), HeroSets.MAX_SETS, "se guardan")


## v0.75.0: «Equipar» un set cambia arma y armadura en cualquier sitio fuera de combate,
## sin tocar atributos ni talentos.
func test_sets_equip_anywhere_without_touching_talents() -> void:
	_at_level(30)
	_equip(&"twin_daggers")
	var sets := progression.sets
	assert_eq(sets.save(-1, "Dagas"), 0)
	_equip(&"arcane_staff")
	progression.allocate_attributes({&"intellect": 4})
	progression.at_base = false
	assert_eq(sets.check_equip(0), "", "fuera de la Plaza se puede equipar")
	assert_eq(sets.equip_set(0).size(), 0)
	assert_eq(progression.stats.weapon_style, WeaponData.Style.DAGGERS, "vuelve el arma del set")
	assert_eq(progression.attributes.allocated(&"intellect"), 4, "los atributos no cambian")
	progression.in_combat = true
	assert_true(sets.equip_set(0)[0].contains("combate"), "en combate, no")
	progression.in_combat = false
	assert_true(sets.check_equip(3) != "", "un hueco vacío no se equipa")


func _at_level(level: int) -> void:
	progression.profile.level = level
	progression.stats.set_level(level)


func _equip(weapon_id: StringName) -> void:
	var item := progression.inventory.find_in_bag(weapon_id)
	var current := progression.inventory.get_weapon()
	if current and current.id == weapon_id:
		return
	if item == null:
		item = GearItem.create(weapon_id)
		progression.inventory.add(item)
	assert_eq(progression.equip_item(item), "")


## Invierte en la rama, por orden de umbral, hasta llegar a `points` puntos en ella.
func _fill(path: int, points: int) -> void:
	var talents := progression.catalog.in_path(path)
	talents.sort_custom(func(a: TalentData, b: TalentData) -> bool: return a.required_path_points < b.required_path_points)
	for talent in talents:
		while progression.talents.path_points(path) < points and progression.talents.can_invest(talent.id):
			progression.talents.invest(talent.id)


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
	stats.set_weapon_style(WeaponData.Style.SWORD_SHIELD)
	stats.set_source(&"equipment", [StatModifier.make(Stat.STRENGTH, 3.0)])
	assert_eq(stats.get_int(Stat.STRENGTH), 8)
	assert_eq(stats.get_base_attribute(Stat.STRENGTH), 5, "la base no incluye el equipo")
	_near(stats.get_value(Stat.PHYSICAL_DAMAGE), 1.0 + (0.8 * 8 + 0.2 * 5) * 0.02, "la fuerza del equipo alimenta la misma fórmula")


func test_caps_are_applied() -> void:
	var stats := progression.stats
	stats.set_source(&"test", [StatModifier.make(Stat.CRIT_CHANCE, 5.0), StatModifier.make(Stat.DAMAGE_TAKEN, -5.0)])
	_near(stats.get_value(Stat.CRIT_CHANCE), stats.rules.max_crit_chance, "tope de crítico")
	_near(stats.get_value(Stat.DAMAGE_TAKEN), stats.rules.min_damage_taken, "suelo de daño recibido")


# --- Sistema de personaje (v0.46.0): 4 atributos, 80/20, tramos, nivel 80 ------------------

func test_four_attributes_and_level_eighty() -> void:
	assert_eq(Stat.ATTRIBUTES, [Stat.STRENGTH, Stat.AGILITY, Stat.INTELLECT, Stat.VITALITY] as Array[StringName])
	assert_eq(progression.config.max_level, 80, "nivel máximo 80")
	assert_eq(progression.config.attribute_points_per_level, 3)
	progression.grant_xp(999999999)
	assert_eq(progression.profile.level, 80)
	assert_eq(progression.attributes.points_earned(), 240, "3 por nivel desde el 1: 240 al 80")


func test_damage_is_always_eighty_twenty() -> void:
	var rules := progression.stats.rules
	var shares := {
		WeaponData.Style.SWORD_SHIELD: [Stat.STRENGTH, Stat.VITALITY],
		WeaponData.Style.GREATSWORD: [Stat.STRENGTH, Stat.AGILITY],
		WeaponData.Style.DAGGERS: [Stat.AGILITY, Stat.STRENGTH],
		WeaponData.Style.STAFF: [Stat.INTELLECT, Stat.VITALITY],
	}
	for style: int in shares:
		var main: StringName = shares[style][0]
		var second: StringName = shares[style][1]
		assert_eq(WeaponScaling.primary(style), main)
		assert_eq(WeaponScaling.secondary(style), second)
		var base := {Stat.STRENGTH: 10.0, Stat.AGILITY: 10.0, Stat.INTELLECT: 10.0, Stat.VITALITY: 10.0}
		var more_main := base.duplicate()
		more_main[main] = 20.0
		var more_second := base.duplicate()
		more_second[second] = 20.0
		var p0 := rules.weapon_power(style, base)
		_near(rules.weapon_power(style, more_main) - p0, 8.0, "%d: +10 al principal → +8 de poder" % style)
		_near(rules.weapon_power(style, more_second) - p0, 2.0, "%d: +10 al secundario → +2 (nunca un solo atributo)" % style)


func test_staff_damage_is_magic_and_crit_follows_weapon() -> void:
	var stats := progression.stats
	progression.grant_xp(915)
	assert_eq(progression.allocate_attributes({Stat.INTELLECT: 6}), "")
	stats.set_weapon_style(WeaponData.Style.STAFF)
	_near(stats.get_value(Stat.MAGIC_DAMAGE), 1.0 + (0.8 * 11 + 0.2 * 5) * 0.02, "bastón: 80 % INT + 20 % VIT")
	var staff_crit := stats.get_value(Stat.CRIT_CHANCE)
	stats.set_weapon_style(WeaponData.Style.DAGGERS)
	assert_true(staff_crit > stats.get_value(Stat.CRIT_CHANCE), "con bastón el crítico sale del Intelecto")


func test_tiers_reduce_returns() -> void:
	var rules := progression.stats.rules
	_near(rules.tiered(40.0), 40.0, "hasta 40, completo")
	_near(rules.tiered(70.0), 40.0 + 30.0 * 0.7, "de 41 a 70, al 70 %")
	_near(rules.tiered(100.0), 61.0 + 30.0 * 0.4, "desde 71, al 40 %")


func test_vitality_and_strength_give_health() -> void:
	var stats := progression.stats
	var before := stats.get_value(Stat.MAX_HEALTH)
	progression.grant_xp(130)
	var leveled := stats.get_value(Stat.MAX_HEALTH)
	assert_eq(progression.allocate_attributes({Stat.VITALITY: 2, Stat.STRENGTH: 1}), "")
	_near(stats.get_value(Stat.MAX_HEALTH) - leveled, 2 * stats.rules.vit_health + stats.rules.str_health, "VIT da vida y FUE un poco (1/4)")
	assert_true(stats.rules.str_health * 4.0 == stats.rules.vit_health, "la Fuerza da 1/4 de la vida de la Vitalidad")
	assert_true(leveled > before)


func test_weapon_dependent_effects() -> void:
	var stats := progression.stats
	progression.grant_xp(5000)
	assert_eq(progression.allocate_attributes({Stat.STRENGTH: 6, Stat.AGILITY: 6, Stat.INTELLECT: 6}), "")
	stats.set_weapon_style(WeaponData.Style.SWORD_SHIELD)
	assert_true(stats.get_value(Stat.IMPACT) > 1.0, "la espada gana impacto con la Fuerza")
	assert_true(stats.get_value(Stat.HEALTH_REGEN) > 0.0, "y regeneración con la Vitalidad")
	var sword_speed := stats.get_value(Stat.MOVE_SPEED)
	stats.set_weapon_style(WeaponData.Style.DAGGERS)
	_near(stats.get_value(Stat.IMPACT), 1.0, "las dagas no ganan impacto")
	assert_true(stats.get_value(Stat.MOVE_SPEED) > sword_speed, "las dagas ganan movimiento con la Agilidad")
	stats.set_weapon_style(WeaponData.Style.STAFF)
	assert_true(stats.get_value(Stat.SPELL_COST) < 1.0 and stats.get_value(Stat.EFFECT_POWER) > 1.0, "el bastón gana utilidad y efectos")
	assert_true(stats.get_value(Stat.COOLDOWN) < 1.0 and stats.get_value(Stat.DODGE_GRACE) > 0.0, "Intelecto y Agilidad valen con cualquier arma")


func test_equipping_a_weapon_changes_the_scaling() -> void:
	var inventory := progression.inventory
	var staff := GearItem.create(&"arcane_staff")
	inventory.add(staff)
	assert_eq(progression.equip_item(staff), "")
	assert_eq(progression.stats.weapon_style, WeaponData.Style.STAFF, "al equipar el bastón cambia el escalado")


# --- Ritmo de la región 1 (prompt de combate) ---------------------------------------

## Experiencia de la región 1 por tramos (XpBudget, v0.54.0): misiones, jefes, enemigos
## de la historia y cada campamento una vez y media (con jefes de grupo). El bosque (con
## la cueva y, v0.75.0, los encuentros hechos a mano) deja al héroe en el nivel 8–9 y la
## región entera en el 10–12. v0.81.0 (curva por tramos): el prólogo en el 3 y el templo en
## el 10; lo opcional del final da un nivel más.
func test_region_one_takes_the_hero_to_level_10_to_12() -> void:
	var stages := XpBudget.stages()
	assert_eq(XpBudget.level_for(int(stages[0][1])).x, 3, "el prólogo deja en el nivel 3")
	var through_temple := int(stages[0][1]) + int(stages[1][1]) + int(stages[2][1])
	var all := through_temple + int(stages[3][1]) + int(stages[4][1])
	assert_eq(XpBudget.level_for(through_temple).x, 10, "el templo deja en el nivel 10")
	assert_true(XpBudget.level_for(all).x > XpBudget.level_for(through_temple).x, "lo opcional del final da al menos un nivel")
	var forest := XpBudget.level_for(int(stages[0][1]) + int(stages[1][1])).x
	assert_true(forest >= 8 and forest <= 9, "el bosque deja al héroe en el nivel %d" % forest)
	var total := 0
	for stage: Array in stages:
		total += int(stage[1])
	var level := XpBudget.level_for(total).x
	assert_true(level >= 10 and level <= 12, "la región 1 deja al héroe en el nivel %d" % level)


## v0.73.0: «Equipar» al recoger sólo se ofrece si mejora lo puesto (armas, del mismo tipo).
func test_quick_equip_offers_only_upgrades() -> void:
	var hero := CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, "knight"))
	var low := GearItem.create(&"knight_sword", WeaponQuality.Grade.COMMON)
	var high := GearItem.create(&"knight_sword", WeaponQuality.Grade.EPIC)
	var other := GearItem.create(&"greatsword", WeaponQuality.Grade.LEGENDARY)
	hero.inventory.add(low)
	hero.equip_item(low)
	assert_true(QuickEquip.is_upgrade(hero, high), "más calidad, mismo tipo")
	hero.inventory.add(high)
	hero.equip_item(high)
	assert_false(QuickEquip.is_upgrade(hero, low), "peor, no")
	assert_false(QuickEquip.is_upgrade(hero, other), "otro tipo de arma es otra decisión")


## v0.84.0: la recomendación mira tu clase y tu arma, no sólo la calidad.
func test_gear_advice_follows_the_class() -> void:
	var rogue := CharacterProgression.create(CharacterProfile.create("Pícara", CharacterProfile.Sex.FEMALE, "rogue"))
	var mage := CharacterProgression.create(CharacterProfile.create("Maga", CharacterProfile.Sex.FEMALE, "mage"))
	for hero: CharacterProgression in [rogue, mage]:
		var worn := GearItem.create(&"rogue_hood", WeaponQuality.Grade.COMMON) if hero == rogue else GearItem.create(&"apprentice_hat", WeaponQuality.Grade.COMMON)
		hero.inventory.add(worn)
		assert_eq(hero.equip_item(worn), "", "se pone la capucha de partida")
	var mage_hat := GearItem.create(&"apprentice_hat", WeaponQuality.Grade.EPIC)
	var rogue_hood := GearItem.create(&"rogue_hood", WeaponQuality.Grade.EPIC)
	assert_false(GearAdvisor.is_upgrade(rogue, mage_hat), "a la pícara no le ofrece un sombrero de maga Épico (%.3f)" % GearAdvisor.gain(rogue, mage_hat))
	assert_true(GearAdvisor.is_upgrade(rogue, rogue_hood), "sí su capucha Épica (%.3f)" % GearAdvisor.gain(rogue, rogue_hood))
	assert_true(GearAdvisor.is_upgrade(mage, mage_hat), "a la maga sí su sombrero Épico (%.3f)" % GearAdvisor.gain(mage, mage_hat))
	var empty := CharacterProgression.create(CharacterProfile.create("Nadie", CharacterProfile.Sex.MALE, "knight"))
	if empty.inventory.get_equipped(GearSlot.Slot.HEAD):
		empty.unequip_slot(GearSlot.Slot.HEAD)
	assert_true(GearAdvisor.is_upgrade(empty, GearItem.create(&"iron_helm")), "ranura vacía, sí")


## v1.0: para quien lleva espada y escudo, la defensa también es ataque (la Guardia la
## convierte en daño), y la recomendación lo cuenta.
func test_gear_advice_counts_the_guard() -> void:
	var knight := CharacterProgression.create(CharacterProfile.create("Caballero", CharacterProfile.Sex.MALE, "knight"))
	var barbarian := CharacterProgression.create(CharacterProfile.create("Bárbaro", CharacterProfile.Sex.MALE, "barbarian"))
	var guard := knight.inventory.get_weapon().weapon.passive
	assert_true(guard is GuardPassive, "el caballero empieza con espada y escudo")
	_near(GearAdvisor.offense(knight.stats, false, guard) / GearAdvisor.offense(knight.stats, false), guard.stat_damage_multiplier(knight.stats))
	var momentum := barbarian.inventory.get_weapon().weapon.passive
	_near(GearAdvisor.offense(barbarian.stats, false, momentum), GearAdvisor.offense(barbarian.stats, false), "al bárbaro la defensa no le da ataque")
	# Una pieza de pura defensa: al caballero le vale más que por el aguante solo.
	for hero: CharacterProgression in [knight, barbarian]:
		if hero.inventory.get_equipped(GearSlot.Slot.HEAD):
			hero.unequip_slot(GearSlot.Slot.HEAD)
		var worn := GearItem.create(&"iron_helm", WeaponQuality.Grade.COMMON)
		hero.inventory.add(worn)
		assert_eq(hero.equip_item(worn), "", "se pone un casco común")
	var helm := GearItem.create(&"stone_helm", WeaponQuality.Grade.EPIC, "", 10)
	var with_guard := GearAdvisor.gain(knight, helm)
	var after := knight.stats.preview_with_source(CharacterProgression.SOURCE_EQUIPMENT, GearAdvisor._modifiers_with(knight.inventory, helm))
	var toughness_only := GearAdvisor.TOUGHNESS_SHARE * log(GearAdvisor.toughness(after) / GearAdvisor.toughness(knight.stats))
	assert_true(with_guard > toughness_only + 0.001, "el casco de piedra le sube también el ataque (%.4f > %.4f)" % [with_guard, toughness_only])


## v0.95.0: el grito, la nova y el muro tienen su propio efecto (antes, todos la misma onda
## fina que se perdía en la hierba).
func test_mastery_bursts_have_their_own_effect() -> void:
	var expected := {&"gs_war_cry": &"roar", &"st_frost_nova": &"frost", &"sw_shield_wall": &"shield"}
	for id: StringName in expected:
		var skill := load("res://resources/progression/skills/%s.tres" % id) as BurstSkill
		assert_true(skill != null, "%s es un estallido" % id)
		assert_eq(skill.fx_style, expected[id], "%s con su efecto" % id)
	var spin := load("res://resources/progression/skills/sw_spinning_slash.tres") as BurstSkill
	assert_eq(spin.fx_style, &"", "el tajo giratorio sigue con la onda y el tajo circular")
