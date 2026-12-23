extends "res://tests/test_case.gd"
## Sendas de talentos (v1.0, docs/TALENTS.md): forma del árbol, una senda por rama, la
## región 1 llega a la forma, las formas se aplican solas y las reglas tienen sus números.
## Lo que necesita escena (estados sobre enemigos de verdad, reglas golpeando) lo prueba
## tests/smoke_main.gd (_check_sendas).

var progression: CharacterProgression


func before_each() -> void:
	progression = CharacterProgression.create(CharacterProfile.create("Aria", CharacterProfile.Sex.FEMALE))


func _at_level(level: int) -> void:
	progression.profile.level = level
	progression.stats.set_level(level)


func _learn(ids: Array) -> void:
	for id: StringName in ids:
		assert_eq(progression.invest_talent(id), "", "se aprende %s" % id)


# --- Datos ---------------------------------------------------------------------------

func test_every_branch_has_two_sendas_of_the_same_cost() -> void:
	var catalog := progression.catalog
	assert_eq(catalog.sendas.size(), 10)
	for path in TalentCatalog.PATHS:
		var sendas := catalog.sendas_of(path)
		assert_eq(sendas.size(), 2, "rama %d: dos sendas" % path)
		assert_eq(sendas[0].lane, 0, "la primera va por arriba")
		assert_eq(sendas[1].lane, 2, "la segunda va por abajo")
		assert_eq(catalog.senda_points(sendas[0].id), catalog.senda_points(sendas[1].id), "rama %d: cuestan lo mismo" % path)
		assert_eq(catalog.path_max_ranks(path), TalentCatalog.BRANCH_POINTS, "rama %d: tronco + una senda = 42" % path)
		for senda in sendas:
			assert_true(senda.display_name != "" and senda.motto != "" and senda.description != "", "%s tiene textos" % senda.id)
			assert_true(senda.color.a > 0.0 and senda.icon != &"", "%s tiene color e icono" % senda.id)
			assert_true(senda.upcoming.size() >= 2, "%s dice lo que vendrá" % senda.id)
			var rule := catalog.find(senda.rule_talent)
			assert_true(rule != null and rule.senda == senda.id and rule.max_rank == 1, "%s: su regla es un nodo de un punto" % senda.id)
			assert_eq(rule.tree_column, senda.lane, "%s: la regla va en su carril" % senda.id)
			assert_true(rule.modifiers_per_rank.is_empty(), "%s: la regla no es un pasivo de porcentaje" % senda.id)


func test_every_senda_has_a_form_of_the_first_skill() -> void:
	var catalog := progression.catalog
	var skills := SkillCatalog.get_default()
	assert_eq(catalog.forms.size(), 10)
	for senda in catalog.sendas:
		var node: TalentData = null
		for talent in catalog.in_path(senda.path):
			if talent.senda == senda.id and talent.is_form_node():
				node = talent
		assert_true(node != null, "%s tiene nodo de forma" % senda.id)
		var form := catalog.form(node.unlocks_form)
		assert_true(form != null and form.senda == senda.id, "%s: la forma es suya" % senda.id)
		var base := skills.find(form.base_skill)
		assert_true(base != null and base.style == int(senda.path), "%s: transforma una habilidad de su arma" % senda.id)
		assert_true(senda.rule_talent in node.required_talents, "%s: la forma pide la regla" % senda.id)
		var shaped := form.apply(base)
		assert_true(shaped != base, "%s: la forma es una copia" % senda.id)
		assert_eq(shaped.display_name, form.display_name)
		assert_eq(shaped.form_senda, senda.id)
		assert_eq(shaped.color, senda.color, "%s: el botón toma el color de la senda" % senda.id)
		assert_eq(shaped.cooldown, base.cooldown, "%s: la forma no cambia la recarga" % senda.id)
		# Todas las claves de la forma existen en la habilidad (un nombre mal escrito no haría nada).
		for key: Variant in form.overrides:
			var path := str(key)
			var owner: Object = shaped if not ":" in path else shaped.get(StringName(path.get_slice(":", 0)))
			assert_true(owner != null and StringName(path.get_slice(":", 1) if ":" in path else path) in owner, "%s: «%s» existe" % [form.id, path])


func test_forms_do_not_touch_the_original_skill() -> void:
	var catalog := progression.catalog
	var skills := SkillCatalog.get_default()
	var arrow := skills.find(&"bw_frost_arrow") as ShotSkill
	var hawk := catalog.form(&"bw_halcon_form1").apply(arrow) as ShotSkill
	assert_true(hawk.projectile != arrow.projectile, "el proyectil también se copia")
	assert_true(hawk.projectile.pierce and not arrow.projectile.pierce)
	assert_eq(hawk.projectile.freeze_time, 0.0)
	assert_true(arrow.projectile.freeze_time > 0.0, "la flecha helada sigue congelando")
	assert_true(hawk.rule_charge and not arrow.rule_charge)
	var nova := skills.find(&"st_frost_nova") as BurstSkill
	var fire := catalog.form(&"st_ascua_form1").apply(nova) as BurstSkill
	assert_true(fire.field_duration > 0.0 and nova.field_duration == 0.0)
	assert_eq(fire.freeze_time, 0.0, "la nova ígnea no congela")
	assert_true(nova.freeze_time > 0.0)
	assert_eq(catalog.form(&"st_ascua_form1").apply(nova), fire, "la copia se reutiliza")


# --- Reglas del árbol ----------------------------------------------------------------

func test_only_one_senda_per_branch() -> void:
	_at_level(30)
	_learn([&"st_g1", &"st_g1", &"st_g1", &"st_ascua_rule"])
	assert_eq(progression.talents.chosen_senda(TalentData.Path.STAFF), &"st_ascua")
	var refused := progression.talents.check_invest(&"st_escarcha_rule")
	assert_true(refused.contains("Ascua") and refused.contains("Plaza"), "la otra senda queda cerrada y dice cómo cambiar: %s" % refused)
	assert_false(progression.talents.is_reachable(&"st_escarcha_form1"))
	# Otra rama no se ve afectada: cada arma elige la suya.
	_learn([&"dg_g1", &"dg_g1", &"dg_g1", &"dg_sombra_rule"])
	assert_eq(progression.talents.chosen_senda(TalentData.Path.DAGGERS), &"dg_sombra")
	# Reiniciar (gratis, en la Plaza) deja elegir de nuevo.
	progression.talents.reset()
	assert_eq(progression.talents.chosen_senda(TalentData.Path.STAFF), &"")
	_learn([&"st_g1", &"st_g1", &"st_g1", &"st_escarcha_rule"])


func test_region_one_reaches_skill_rule_and_form() -> void:
	# Nivel 12, el tope de la región 1: seis puntos.
	_at_level(12)
	assert_eq(progression.talents.points_available(), 6)
	assert_true(progression.talents.check_invest(&"st_ascua_rule").contains("3 puntos"), "la senda se abre con tres puntos en la rama")
	_learn([&"st_p1", &"st_p1", &"st_p1"])
	assert_true(progression.talents.check_invest(&"st_ascua_form1").contains("5 puntos"))
	_learn([&"st_skill_frost_nova", &"st_ascua_rule"])
	_learn([&"st_ascua_form1"])
	assert_eq(progression.talents.points_available(), 0)


func test_form_needs_its_rule_and_its_skill() -> void:
	_at_level(30)
	_learn([&"st_g1", &"st_g1", &"st_g1", &"st_g2", &"st_g2"])
	assert_true(progression.talents.check_invest(&"st_ascua_form1").contains("Ascua viva"), "sin la regla no hay forma")
	_learn([&"st_ascua_rule"])
	assert_true(progression.talents.check_invest(&"st_ascua_form1").contains("Nova de escarcha"), "sin la habilidad no hay forma")
	_learn([&"st_skill_frost_nova", &"st_ascua_form1"])


func test_two_sendas_in_a_save_are_repaired() -> void:
	_at_level(30)
	progression.profile.talents = {"st_ascua_rule": 1, "st_escarcha_rule": 1, "st_g1": 3}
	assert_true(progression.talents.sanitize(), "dos sendas en una rama no valen")
	assert_true(progression.profile.talents.is_empty(), "se devuelven los puntos")


func test_active_senda_and_form_follow_talents() -> void:
	_at_level(30)
	var tree := progression.talents
	var staff := int(TalentData.Path.STAFF)
	assert_true(tree.active_senda(staff) == null)
	assert_true(tree.active_form(staff, &"st_frost_nova") == null)
	_learn([&"st_g1", &"st_g1", &"st_g1", &"st_escarcha_rule"])
	assert_eq(tree.active_senda(staff).id, &"st_escarcha")
	assert_true(tree.active_senda(int(TalentData.Path.BOW)) == null, "la senda es de su arma")
	assert_true(tree.active_form(staff, &"st_frost_nova") == null, "la regla sola no cambia la habilidad")
	_learn([&"st_skill_frost_nova", &"st_g2", &"st_escarcha_form1"])
	var form := tree.active_form(staff, &"st_frost_nova")
	assert_eq(form.display_name, "Nova glacial")
	assert_true(tree.active_form(staff, &"st_blink") == null, "las demás habilidades siguen igual")
	assert_true(tree.active_form(staff, &"") == null, "la inicial del arma también")


# --- Números -------------------------------------------------------------------------

func test_fury_grows_with_missing_health_up_to_its_cap() -> void:
	assert_eq(SendaRules.fury_bonus(1.0), 0.0)
	assert_true(absf(SendaRules.fury_bonus(0.75) - 0.15) < 0.0001)
	assert_true(absf(SendaRules.fury_bonus(0.5) - SendaRules.FURY_MAX) < 0.0001, "tope con media vida")
	assert_true(absf(SendaRules.fury_bonus(0.1) - SendaRules.FURY_MAX) < 0.0001)


func test_status_tables_are_complete() -> void:
	for kind: int in EnemyStatus.KINDS:
		assert_true(EnemyStatus.NAMES.has(kind) and EnemyStatus.COLORS.has(kind), "estado %d con nombre y color" % kind)
		assert_true(int(EnemyStatus.MAX_STACKS[kind]) >= 1 and float(EnemyStatus.DURATION[kind]) > 0.0)
	assert_eq(int(EnemyStatus.MAX_STACKS[EnemyStatus.Kind.BURN]), 1, "la Quemadura no acumula")
	# La Brecha al máximo no pasa de un cuarto más de daño; la Escarcha no para del todo.
	assert_true(EnemyStatus.BREACH_BONUS * int(EnemyStatus.MAX_STACKS[EnemyStatus.Kind.BREACH]) <= 0.25)
	assert_true(EnemyStatus.CHILL_SLOW * int(EnemyStatus.MAX_STACKS[EnemyStatus.Kind.CHILL]) < 0.5)
