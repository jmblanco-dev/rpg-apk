extends "res://tests/test_case.gd"
## Armas: catálogo, combo, tipos de daño, pasivas, habilidades y arma equipada.

var catalog: WeaponCatalog
var progression: CharacterProgression


func before_each() -> void:
	catalog = WeaponCatalog.get_default()
	progression = CharacterProgression.create(CharacterProfile.create("Aria", CharacterProfile.Sex.FEMALE))


func _near(a: float, b: float, message: String = "") -> void:
	assert_true(absf(a - b) < 0.0001, "%s (obtenido %f, esperado %f)" % [message, a, b])


# --- Catálogo ---------------------------------------------------------------------

func test_catalog_has_five_complete_weapons() -> void:
	assert_eq(catalog.weapons.size(), 10, "5 estándar y 5 avanzadas (una por estilo)")
	assert_eq(catalog.weapons.filter(func(w: WeaponData) -> bool: return w.advanced).size(), 5)
	var ids := {}
	for weapon in catalog.weapons:
		assert_true(weapon.is_valid(), "%s es válida" % weapon.variant_id)
		assert_true(weapon.passive != null and not weapon.passive.display_name.is_empty(), "%s tiene pasiva" % weapon.variant_id)
		assert_true(weapon.skill != null and weapon.skill.cooldown > 0.0, "%s tiene habilidad secundaria" % weapon.variant_id)
		assert_true(weapon.ultimate != null and weapon.ultimate.cooldown > weapon.skill.cooldown, "%s: la principal tarda más en recargar" % weapon.variant_id)
		assert_true(weapon.get_skill(PlayerSkill.Slot.MAIN) == weapon.ultimate and weapon.get_skill(PlayerSkill.Slot.SECONDARY) == weapon.skill)
		ids[weapon.variant_id] = true
	assert_eq(ids.size(), 10, "ids únicos")
	assert_eq(catalog.get_fallback().variant_id, &"knight_sword")


func test_weapons_play_differently() -> void:
	var sword := catalog.find(&"knight_sword")
	var greatsword := catalog.find(&"greatsword")
	var daggers := catalog.find(&"twin_daggers")
	var staff := catalog.find(&"arcane_staff")
	assert_true(greatsword.attack_range > sword.attack_range and greatsword.attacks_per_second < sword.attacks_per_second, "mandoble: más alcance, más lento")
	assert_true(greatsword.attack_move_multiplier < sword.attack_move_multiplier, "mandoble: más lento al atacar")
	_near(daggers.attack_move_multiplier, 1.0, "dagas: sin penalización al moverse")
	assert_true(daggers.attacks_per_second > 3.0)
	assert_true(staff.is_ranged() and staff.is_magic(), "bastón: proyectil mágico")
	assert_false(sword.is_ranged() or sword.is_magic())
	assert_true(staff.skill.energy_cost > 0.0, "la Esfera de Éter gasta energía")


func test_combo_finisher_every_third_hit() -> void:
	var sword := catalog.find(&"knight_sword")
	assert_false(sword.is_finisher_step(0))
	assert_false(sword.is_finisher_step(1))
	assert_true(sword.is_finisher_step(2))
	assert_true(sword.is_finisher_step(5))
	assert_eq(catalog.find(&"greatsword").finisher.arc_degrees, 360.0, "remate del mandoble: giro completo")
	# v0.64.0: también el bastón y el arco rematan cada tercer golpe.
	var staff := catalog.find(&"arcane_staff")
	assert_false(staff.is_finisher_step(0) or staff.is_finisher_step(1))
	assert_true(staff.is_finisher_step(2), "el bastón remata al tercer golpe")
	assert_eq(staff.finisher.projectiles, 3, "Triple descarga: tres disparos")
	assert_true(staff.finisher.spread_degrees > 10.0, "abiertos en abanico")
	assert_eq(catalog.find(&"sap_staff").finisher.projectiles, 3, "también el cetro")
	var bow := catalog.find(&"hunter_bow")
	assert_true(bow.is_finisher_step(2), "el arco remata al tercer golpe")
	assert_true(bow.finisher.projectile != null and bow.finisher.projectile.pierce, "Flecha cargada: atraviesa")
	assert_true(bow.finisher.damage_multiplier > 1.5, "y pega más fuerte")


func test_every_weapon_has_a_sequence() -> void:
	for weapon: WeaponData in catalog.weapons:
		assert_true(weapon.combo_length >= 3 and weapon.finisher != null, "%s tiene serie de golpes con remate" % weapon.variant_id)
	# Dagas: izquierda, derecha y remate con las dos.
	var daggers := HeroClips.attacks(WeaponData.Style.DAGGERS)
	assert_eq(daggers, [HeroClips.DAGGER_LEFT, HeroClips.DAGGER_RIGHT] as Array[StringName], "las dagas alternan izquierda y derecha")
	assert_eq(HeroClips.finisher(WeaponData.Style.DAGGERS), &"Melee_Dualwield_Attack_Slice", "y rematan con las dos")
	for style in [WeaponData.Style.STAFF, WeaponData.Style.BOW, WeaponData.Style.SWORD_SHIELD]:
		assert_false(HeroClips.finisher(style) in HeroClips.attacks(style), "el remate de %d se ve distinto" % style)


# --- Daño ------------------------------------------------------------------------

func test_damage_kinds_use_their_attribute() -> void:
	var stats := progression.stats
	var physical := stats.outgoing_damage(20, false)
	var magic := stats.outgoing_damage(20, false, CharacterStats.DamageKind.MAGIC)
	progression.profile.bonus_attribute_points = 3
	assert_eq(progression.allocate_attributes({Stat.INTELLECT: 3}), "")
	assert_eq(stats.outgoing_damage(20, false), physical, "el Intelecto no cambia el daño físico")
	assert_true(stats.outgoing_damage(20, false, CharacterStats.DamageKind.MAGIC) > magic, "el Intelecto aumenta el daño mágico")
	var elemental := stats.outgoing_damage(20, false, CharacterStats.DamageKind.ELEMENTAL)
	assert_true(elemental >= stats.outgoing_damage(20, false, CharacterStats.DamageKind.MAGIC), "lo elemental suma la potencia mágica")
	assert_eq(stats.outgoing_damage(20, true, CharacterStats.DamageKind.MAGIC), roundi(20 * stats.get_value(Stat.MAGIC_DAMAGE) * stats.get_value(Stat.CRIT_DAMAGE)), "la magia también hace crítico")


func test_crit_bonus_adds_to_chance() -> void:
	var stats := progression.stats
	var chance := stats.get_value(Stat.CRIT_CHANCE)
	assert_false(stats.roll_critical(chance + 0.1))
	assert_true(stats.roll_critical(chance + 0.1, 0.5), "la puñalada suma probabilidad")
	assert_true(stats.roll_critical(0.99, 5.0), "con bonificación enorme, siempre crítico")


# --- Pasivas ----------------------------------------------------------------------

func test_guard_only_covers_the_front() -> void:
	var facing := Vector3(0, 0, 1)
	assert_true(GuardPassive.is_frontal(Vector3.ZERO, facing, Vector3(0.3, 0, 2), 120.0))
	assert_false(GuardPassive.is_frontal(Vector3.ZERO, facing, Vector3(0, 0, -2), 120.0), "por la espalda no bloquea")
	assert_false(GuardPassive.is_frontal(Vector3.ZERO, facing, Vector3(2, 0, 0), 120.0), "de lado no bloquea")


func test_guard_blocks_by_chance_only_in_front() -> void:
	var guard := catalog.find(&"knight_sword").passive as GuardPassive
	assert_true(guard != null, "la espada y escudo lleva Guardia")
	var player := Player.new()
	player.facing = Vector3(0, 0, 1)
	_near(guard.block_chance_against(player, Vector3(0, 0, 3)), guard.block_chance)
	_near(guard.block_chance_against(player, Vector3(0, 0, -3)), 0.0)
	assert_true(guard.block_chance > 0.0 and guard.block_chance < 1.0, "es probabilidad, no bloqueo seguro")
	player.free()
	var bow := catalog.find(&"hunter_bow").passive
	_near(bow.block_chance_against(null, Vector3.ZERO), 0.0)


## v1.0: la defensa del caballero suma daño (docs/AUDIT_V1.md §46).
func test_guard_turns_defense_into_damage() -> void:
	for id: StringName in [&"knight_sword", &"antler_aegis"]:
		var guard := catalog.find(id).passive as GuardPassive
		assert_true(guard != null, "%s lleva Guardia" % id)
		_near(guard.damage_bonus(0.0), 0.0)
		_near(guard.damage_bonus(-20.0), 0.0, "una defensa negativa no resta daño")
		_near(guard.damage_bonus(80.0), 80.0 * guard.damage_per_defense)
		_near(guard.damage_bonus(100000.0), guard.max_damage_bonus, "con tope")
		assert_true(guard.damage_per_defense > 0.0 and guard.max_damage_bonus > 0.0, "%s: suma daño" % id)
		# El texto que lee el jugador dice los mismos números que la regla.
		var every := roundi(0.01 / guard.damage_per_defense)
		assert_true(guard.description.contains("+1 %% por cada %d puntos" % every), "%s: el texto dice cada cuántos puntos (%d)" % [id, every])
		assert_true(guard.description.contains("hasta +%d %%" % roundi(guard.max_damage_bonus * 100.0)), "%s: el texto dice el tope" % id)
	# Con las estadísticas de un héroe: más defensa, más daño; y sólo con la Guardia.
	var guard := catalog.find(&"knight_sword").passive as GuardPassive
	var knight := CharacterProgression.create(CharacterProfile.create("Caballero", CharacterProfile.Sex.MALE, "knight"))
	var before := guard.stat_damage_multiplier(knight.stats)
	_near(before, 1.0 + guard.damage_bonus(knight.stats.get_value(Stat.DEFENSE)))
	assert_true(before > 1.0, "la defensa de partida ya suma algo (×%.3f)" % before)
	var plate := GearItem.create(&"stone_plate", WeaponQuality.Grade.EPIC, "", 10)
	knight.inventory.add(plate)
	assert_eq(knight.equip_item(plate), "", "se pone la coraza")
	assert_true(guard.stat_damage_multiplier(knight.stats) > before + 0.01, "con una coraza de defensa pega más (×%.3f → ×%.3f)" % [before, guard.stat_damage_multiplier(knight.stats)])
	for id: StringName in [&"greatsword", &"twin_daggers", &"arcane_staff", &"hunter_bow"]:
		_near(catalog.find(id).passive.stat_damage_multiplier(knight.stats), 1.0, "%s no saca daño de la defensa" % id)


func test_damage_number_kinds() -> void:
	assert_eq(CombatFX.hit_kind(false, false, false), CombatFX.Hit.NORMAL)
	assert_eq(CombatFX.hit_kind(false, false, true), CombatFX.Hit.ADVANTAGE)
	assert_eq(CombatFX.hit_kind(false, true, true), CombatFX.Hit.ELEMENTAL, "elemental antes que ventaja")
	assert_eq(CombatFX.hit_kind(true, true, true), CombatFX.Hit.CRITICAL, "manda el crítico")
	assert_true(CombatFX.HIT_COLORS[CombatFX.Hit.CRITICAL].r > 0.9 and CombatFX.HIT_COLORS[CombatFX.Hit.CRITICAL].g < 0.4, "crítico en rojo")


func test_momentum_stacks_and_resets() -> void:
	var momentum := catalog.find(&"greatsword").passive as MomentumPassive
	var combat := PlayerCombat.new()
	momentum.on_attack_resolved(combat, 0)
	assert_eq(combat.passive_stacks, 0, "fallar no suma")
	for i in 8:
		momentum.on_attack_resolved(combat, 2)
	assert_eq(combat.passive_stacks, momentum.max_stacks, "tope de cargas")
	_near(momentum.damage_multiplier(combat), 1.0 + momentum.damage_per_stack * momentum.max_stacks)
	momentum.on_dodge(combat)
	assert_eq(combat.passive_stacks, 0, "se pierde al esquivar")
	momentum.on_attack_resolved(combat, 1)
	momentum.tick(combat, momentum.decay_time + 0.1)
	assert_eq(combat.passive_stacks, 0, "se pierde sin acertar")
	combat.free()


func test_overload_counts_attacks() -> void:
	var overload := catalog.find(&"arcane_staff").passive as OverloadPassive
	var combat := PlayerCombat.new()
	combat.attack_count = 3
	assert_eq(overload.get_display_stacks(combat), 3)
	assert_eq(overload.get_max_stacks(), 3, "al 4.º ataque se libera")
	combat.free()


# --- Habilidades ------------------------------------------------------------------

func test_energy_cost_respects_spell_cost() -> void:
	var skill := catalog.find(&"arcane_staff").skill
	var stats := progression.stats
	_near(skill.get_energy_cost(stats), skill.energy_cost)
	stats.set_source(&"test", [StatModifier.make(Stat.SPELL_COST, -0.2, StatModifier.Op.FLAT)])
	_near(skill.get_energy_cost(stats), skill.energy_cost * 0.8, "Coste de hechizos abarata la habilidad")


# --- Arma equipada -----------------------------------------------------------------

func test_equip_weapon_updates_profile_and_signals() -> void:
	var seen: Array[StringName] = []
	progression.weapon_changed.connect(func(id: StringName) -> void: seen.append(id))
	assert_eq(progression.profile.equipped_weapon, "twin_daggers", "la Pícara empieza con su arma afín")
	assert_false(progression.equip_weapon(&"greatsword"), "sin tenerla no se equipa")
	progression.inventory.add(GearItem.create(&"greatsword"))
	assert_true(progression.equip_weapon(&"greatsword"))
	assert_false(progression.equip_weapon(&"greatsword"), "repetir no hace nada")
	assert_eq(progression.profile.equipped_weapon, "greatsword")
	assert_eq(seen.size(), 1)
	assert_true(progression.inventory.find_in_bag(&"twin_daggers") != null, "la anterior vuelve a la mochila")
	assert_false(progression.equip_weapon(&"dark_knight_sword"), "un arma que no tienes no se equipa")


func test_equipped_weapon_round_trip_and_old_saves() -> void:
	var profile := CharacterProfile.create("Kael", CharacterProfile.Sex.MALE)
	profile.equipped_weapon = "arcane_staff"
	assert_eq(CharacterProfile.from_dict(profile.to_dict()).equipped_weapon, "arcane_staff")
	var old := profile.to_dict()
	old.erase("equipped_weapon")
	assert_eq(CharacterProfile.from_dict(old).equipped_weapon, CharacterProfile.DEFAULT_WEAPON, "partidas antiguas usan la espada")


func test_bow_scales_with_agility_and_rewards_distance() -> void:
	var bow := catalog.find(&"hunter_bow")
	assert_true(bow != null and bow.style == WeaponData.Style.BOW and bow.is_ranged(), "el arco dispara")
	assert_eq(WeaponScaling.primary(WeaponData.Style.BOW), Stat.AGILITY)
	assert_eq(WeaponScaling.secondary(WeaponData.Style.BOW), Stat.INTELLECT)
	assert_eq(WeaponScaling.crit_attribute(WeaponData.Style.BOW), Stat.AGILITY)
	var passive := bow.passive as DistancePassive
	assert_true(passive != null, "Lejanía")
	assert_true(is_equal_approx(1.0 + passive.max_bonus * clampf(inverse_lerp(passive.near, passive.far, 20.0), 0.0, 1.0), 1.0 + passive.max_bonus), "a lo lejos, el máximo")


# --- Enemigos: escalado por zona (prompt de combate) ---------------------------------

func test_enemy_scaling_is_soft_and_capped_by_zone() -> void:
	var data := EnemyData.new()
	data.max_health = 100
	data.attack_damage = 20
	data.base_level = 2
	var old_zone := EnemyScaling.zone_levels
	EnemyScaling.zone_levels = Vector2i.ZERO
	assert_true(EnemyScaling.apply(data, 30) == data, "sin zona no escala")
	EnemyScaling.zone_levels = Vector2i(2, 10)
	var at_ten := EnemyScaling.apply(data, 10)
	assert_eq(at_ten.max_health, 156, "+7 % de vida por nivel")
	assert_eq(at_ten.attack_damage, 30, "+6,5 % de daño por nivel")
	assert_eq(EnemyScaling.apply(data, 40).max_health, 156, "no pasa del tope de la zona")
	assert_eq(data.max_health, 100, "los datos compartidos no se tocan")
	EnemyScaling.zone_levels = old_zone


## v1.0: los enemigos comunes multiplican su vida por 0,75 × su nivel (AUDIT §48–49). Con su
## primer equipo el héroe limpiaba un campamento en 1–2 s en toda la región.
func test_common_enemies_gain_health_with_level() -> void:
	var wolf := load("res://resources/enemies/ash_wolf.tres") as EnemyData
	var old_zone := EnemyScaling.zone_levels
	EnemyScaling.zone_levels = Vector2i.ZERO
	assert_true(EnemyScaling.apply(wolf, 9) == wolf, "sin zona no cambia")
	EnemyScaling.zone_levels = Vector2i(2, 9)
	# Lobo: 55 de vida a nivel 3. A nivel 5, ×1,14 del escalado normal y ×3,75 de la regla.
	assert_eq(EnemyScaling.apply(wolf, 5).max_health, roundi(55 * 1.14 * 3.75), "×3,75 a nivel 5")
	assert_eq(EnemyScaling.apply(wolf, 2).max_health, roundi(55 * 0.93 * 1.5), "×1,5 a nivel 2")
	assert_eq(EnemyScaling.apply(wolf, 5).attack_damage, roundi(wolf.attack_damage * EnemyScaling.damage_factor(wolf.base_level, 5)), "la regla no toca el daño")
	assert_eq(wolf.max_health, 55, "los datos compartidos no se tocan")
	# Nunca baja la vida y deja de crecer en el nivel 12 (hasta donde está medida).
	assert_true(is_equal_approx(EnemyScaling.level_health_factor(wolf, 1), 1.0), "a nivel 1 no la baja")
	assert_true(is_equal_approx(EnemyScaling.level_health_factor(wolf, 12), 9.0), "×9 a nivel 12")
	assert_true(is_equal_approx(EnemyScaling.level_health_factor(wolf, 40), 9.0), "no crece por encima del nivel 12")
	# El jefe de grupo y la élite la conservan: su vida extra va encima.
	var leader := wolf.as_leader("Lobo alfa")
	assert_eq(EnemyScaling.apply(leader, 5).max_health, roundi(roundi(55 * EnemyData.LEADER_HEALTH) * 1.14 * 3.75), "el jefe de grupo, ×2,6 encima")
	assert_true(is_equal_approx(EliteAffix.make_data(wolf, EliteAffix.ARMORED).level_health, 0.75), "la élite la conserva")
	EnemyScaling.zone_levels = old_zone
	# La llevan los cuatro comunes de la región; jefes, sus ayudantes y el prólogo, no.
	for id: String in ["ash_wolf", "hop_shroom", "root_wraith", "armored_beetle"]:
		assert_true(is_equal_approx((load("res://resources/enemies/%s.tres" % id) as EnemyData).level_health, 0.75), "%s lleva la vida por nivel" % id)
	for id: String in ["withered_root", "slime_king", "ash_stag", "sylvaryn", "gel_guard", "dim_slime", "dim_spore", "slime", "spore_caster", "training_dummy"]:
		assert_true(is_zero_approx((load("res://resources/enemies/%s.tres" % id) as EnemyData).level_health), "%s no la lleva" % id)
	# Y a cambio el daño de campamento vuelve a ×1,0.
	assert_true(is_equal_approx(EnemySpawner.CAMP_DAMAGE, 1.0), "daño de campamento ×1,0")
