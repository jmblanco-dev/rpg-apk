extends "res://tests/test_case.gd"
## Maestría de arma: curva, experiencia, mejora de habilidades (prompt 5: mejora, no
## desbloquea), variantes abiertas por talento, guardado y migración.
## (Usar las variantes en combate: smoke_main.gd.)

const GREAT := WeaponData.Style.GREATSWORD
const STAFF := WeaponData.Style.STAFF


func _hero() -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE))


func test_curve_grows_and_stops_at_max() -> void:
	var config := load(CharacterProgression.DEFAULT_MASTERY) as MasteryConfig
	assert_eq(config.xp_to_next(1), 60)
	assert_true(config.xp_to_next(2) > config.xp_to_next(1), "cada nivel pide más")
	assert_eq(config.xp_to_next(config.max_level), 0, "en el máximo no hay siguiente")
	for variant in config.variants:
		var nodes: Array = (load(CharacterProgression.DEFAULT_CATALOG) as TalentCatalog).talents.filter(func(t: TalentData) -> bool: return t.unlocks_variant == variant.id)
		assert_eq(nodes.size(), 1, "%s tiene su nodo de talento" % variant.id)


func test_new_hero_starts_at_mastery_one_with_original_skills() -> void:
	var hero := _hero()
	for style: WeaponData.Style in WeaponMastery.STYLE_KEYS:
		assert_eq(hero.mastery.level(style), 1)
		assert_eq(hero.mastery.selected_variant(style, 0), null)
	assert_true(hero.profile.mastery.is_empty(), "sin progreso no se guarda nada")


func test_xp_levels_up_only_that_weapon_type() -> void:
	var hero := _hero()
	var levels: Array = []
	hero.mastery_leveled_up.connect(func(style: WeaponData.Style, level: int) -> void: levels.append([style, level]))
	var gained := hero.grant_mastery_xp(GREAT, 60.0 + 10.0)
	assert_eq(gained, 1)
	assert_eq(hero.mastery.level(GREAT), 2)
	assert_eq(hero.mastery.xp(GREAT), 10, "lo que sobra pasa al nivel siguiente")
	assert_eq(hero.mastery.level(STAFF), 1, "las demás armas no suben")
	assert_eq(levels, [[GREAT, 2]])


func test_hit_xp_matches_attack_speed_and_fractions_add_up() -> void:
	var hero := _hero()
	var mastery := hero.mastery
	# Dagas rápidas dan menos por golpe; por segundo de ataques, lo mismo que el mandoble.
	assert_true(mastery.xp_for_hit(2.5) < mastery.xp_for_hit(0.8))
	assert_true(absf(mastery.xp_for_hit(2.5) * 2.5 - mastery.xp_for_hit(0.8) * 0.8) < 0.001)
	for i in 4:
		hero.grant_mastery_xp(STAFF, 0.5)
	assert_eq(mastery.xp(STAFF), 2, "las fracciones no se pierden")


func test_multiplier_is_the_single_bonus_point() -> void:
	var hero := _hero()
	hero.mastery.xp_multipliers[GREAT] = 1.25
	hero.grant_mastery_xp(GREAT, 40.0)
	assert_eq(hero.mastery.xp(GREAT), 50)


func test_max_level_caps_and_reports_full_progress() -> void:
	var hero := _hero()
	hero.grant_mastery_xp(GREAT, 100000.0)
	assert_eq(hero.mastery.level(GREAT), hero.mastery.config.max_level)
	assert_eq(hero.mastery.xp(GREAT), 0)
	assert_eq(hero.mastery.get_progress(GREAT), 1.0)
	assert_eq(hero.grant_mastery_xp(GREAT, 50.0), 0, "en el máximo no se gana más")


## Prompt 5: la maestría mejora todas las habilidades de su arma (+5 % de daño y −3 % de
## recarga por nivel) y no abre nada, ni siquiera en el máximo.
func test_mastery_improves_skills_but_unlocks_nothing() -> void:
	var hero := _hero()
	assert_eq(hero.skill_power(GREAT), 1.0)
	assert_eq(hero.skill_cooldown(GREAT), 1.0)
	_reach(hero, GREAT, hero.mastery.config.max_level)
	assert_true(absf(hero.skill_power(GREAT) - 1.2) < 0.001, "nivel 5: +20 % de daño")
	assert_true(absf(hero.skill_cooldown(GREAT) - 0.88) < 0.001, "nivel 5: −12 % de recarga")
	assert_eq(hero.skill_power(STAFF), 1.0, "sólo su arma")
	assert_false(hero.mastery.is_unlocked(hero.mastery.config.find_variant(&"slam_aftershock")), "la maestría no abre la variante")
	assert_eq(hero.select_skill_variant(GREAT, 0, &"slam_aftershock"), "Se abre en la rama de talentos de mandoble")


func test_variant_opens_with_its_talent() -> void:
	var hero := _hero()
	assert_eq(hero.select_skill_variant(GREAT, 0, &"orb_split"), "Esa variante no es de este arma")
	_learn(hero, &"gs_variant")
	var changes: Array = []
	hero.skill_variant_changed.connect(func(style: WeaponData.Style, slot: int) -> void: changes.append([style, slot]))
	assert_eq(hero.select_skill_variant(GREAT, 0, &"slam_aftershock"), "")
	assert_eq(hero.mastery.selected_variant(GREAT, 0).id, &"slam_aftershock")
	assert_eq(changes, [[GREAT, 0]])
	assert_eq(hero.select_skill_variant(GREAT, 0, &""), "", "se puede volver a la original")
	assert_eq(hero.mastery.selected_variant(GREAT, 0), null)


func test_variant_skill_copies_original_without_touching_it() -> void:
	var hero := _hero()
	var greatsword := WeaponCatalog.get_default().find(&"greatsword")
	var base := greatsword.skill as SeismicSlamSkill
	_learn(hero, &"gs_variant")
	hero.select_skill_variant(GREAT, 0, &"slam_aftershock")
	var skill := hero.mastery.resolve_skill(GREAT, 0, base) as SeismicSlamSkill
	assert_true(skill != base)
	assert_true(skill.is_variant())
	assert_eq(skill.display_name, "Tierra quebrada")
	assert_true(skill.aftershock_duration > 0.0)
	assert_eq(skill.damage_multiplier, base.damage_multiplier, "lo no cambiado se conserva")
	assert_eq(base.aftershock_duration, 0.0, "la original sigue igual")
	assert_false(base.is_variant())
	assert_true(hero.mastery.resolve_skill(GREAT, 0, base) == skill, "la copia se reutiliza")
	assert_true(hero.mastery.resolve_skill(GREAT, 1, greatsword.ultimate) == greatsword.ultimate, "la principal no cambia")


func test_every_weapon_has_a_secondary_variant_with_valid_overrides() -> void:
	var hero := _hero()
	for weapon in WeaponCatalog.get_default().weapons:
		var variants := hero.mastery.variants_for(weapon.style, 0)
		assert_eq(variants.size(), 1, weapon.display_name)
		for variant in variants:
			for property: Variant in variant.overrides:
				assert_true(str(property) in _property_names(weapon.skill), "%s.%s existe" % [variant.id, property])


func test_mastery_survives_save_and_sanitizes_bad_data() -> void:
	var hero := _hero()
	_reach(hero, GREAT, 3)
	_learn(hero, &"gs_variant")
	hero.grant_mastery_xp(GREAT, 7.0)
	hero.select_skill_variant(GREAT, 0, &"slam_aftershock")
	var copy := CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(hero.profile.to_dict())))
	var loaded := CharacterProgression.create(copy)
	assert_eq(loaded.mastery.level(GREAT), 3)
	assert_eq(loaded.mastery.xp(GREAT), 7)
	assert_eq(loaded.mastery.selected_variant(GREAT, 0).id, &"slam_aftershock")
	var broken := CharacterProfile.create("Rota", CharacterProfile.Sex.FEMALE)
	broken.mastery = {"staff": {"level": 99, "xp": -4, "variants": {"0": "slam_aftershock"}}, "lanza": {"level": 3}}
	var fixed := CharacterProgression.create(broken)
	assert_eq(fixed.mastery.level(STAFF), fixed.mastery.config.max_level)
	assert_eq(fixed.mastery.selected_variant(STAFF, 0), null, "una variante de otra arma se descarta")
	assert_false(broken.mastery.has("lanza"))


func test_schema_2_save_migrates_to_mastery_one() -> void:
	var document := {"schema": 2, "meta": {}, "profile": {"name": "Antigua", "level": 4, "attributes": {}}}
	var migrated := SaveSystem.migrate(document)
	assert_eq(int(migrated["schema"]), SaveSystem.SCHEMA_VERSION)
	assert_eq(migrated["profile"]["mastery"], {})
	var hero := CharacterProgression.create(CharacterProfile.from_dict(migrated["profile"]))
	assert_eq(hero.mastery.level(GREAT), 1)


## Formato 9: quien tenía una variante elegida conserva su nodo de talento y un punto
## extra para pagarlo; quien no, no recibe nada.
func test_schema_8_variants_become_talents() -> void:
	var document := {"schema": 8, "meta": {}, "profile": {"name": "Veterana", "level": 6, "talents": {"gs_p1": 2},
		"mastery": {"greatsword": {"level": 3, "xp": 0, "variants": {"0": "slam_aftershock"}}, "staff": {"level": 4, "xp": 0}}}}
	var migrated := SaveSystem.migrate(document)
	assert_eq(migrated["profile"]["talents"], {"gs_p1": 2, "gs_variant": 1})
	assert_eq(int(migrated["profile"]["bonus_talent_points"]), 1, "el nodo sale gratis")
	var hero := CharacterProgression.create(CharacterProfile.from_dict(migrated["profile"]))
	assert_eq(hero.talents.rank(&"gs_variant"), 1, "el talento sobrevive al saneado")
	assert_eq(hero.mastery.selected_variant(GREAT, 0).id, &"slam_aftershock", "y la variante sigue elegida")
	assert_eq(hero.talents.rank(&"st_variant"), 0, "sin variante elegida no hay regalo")


## Aprende un nodo de talento sin pasar por sus requisitos (con su punto de regalo).
func _learn(hero: CharacterProgression, id: StringName) -> void:
	hero.profile.bonus_talent_points += 1
	hero.profile.talents[String(id)] = 1


func _reach(hero: CharacterProgression, style: WeaponData.Style, level: int) -> void:
	while hero.mastery.level(style) < level:
		hero.grant_mastery_xp(style, float(hero.mastery.xp_to_next(style)))


func _property_names(object: Object) -> PackedStringArray:
	var names: PackedStringArray = []
	for property in object.get_property_list():
		names.append(property.name)
	return names


func test_class_affinity_speeds_up_its_weapon_only() -> void:
	var knight := CharacterProgression.create(CharacterProfile.create("Kael", CharacterProfile.Sex.MALE, "knight"))
	knight.grant_mastery_xp(WeaponData.Style.SWORD_SHIELD, 40.0)
	knight.grant_mastery_xp(GREAT, 40.0)
	assert_eq(knight.mastery.xp(WeaponData.Style.SWORD_SHIELD), 50, "Caballero: +25 % con espada y escudo")
	assert_eq(knight.mastery.xp(GREAT), 40, "las demás armas, normal")
	var mage := CharacterProgression.create(CharacterProfile.create("Nia", CharacterProfile.Sex.FEMALE, "mage"))
	assert_true(mage.mastery.get_xp_multiplier(STAFF) > 1.0, "Arcanista: afinidad con el bastón")


func test_every_class_describes_its_affinity() -> void:
	for look in HeroAppearance.ids():
		var text := HeroOrigin.describe(look)
		assert_true(text.begins_with("Afinidad: "), "%s explica su afinidad" % look)
	assert_eq(HeroOrigin.affinity("rogue"), WeaponData.Style.DAGGERS)
	assert_eq(HeroOrigin.affinity("barbarian"), WeaponData.Style.GREATSWORD)
	assert_eq(HeroOrigin.affinity("ranger"), WeaponData.Style.BOW, "el Explorador, con el arco")
	assert_true(HeroOrigin.describe("ranger").contains("Arco"))
	var ranger := CharacterProgression.create(CharacterProfile.create("Lyra", CharacterProfile.Sex.FEMALE, "ranger"))
	assert_true(ranger.mastery.get_xp_multiplier(WeaponData.Style.BOW) > 1.0, "+25 % de maestría con el arco")
