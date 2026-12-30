extends "res://tests/test_case.gd"
## Jefe, armas avanzadas y escamas (docs/EQUIPMENT.md §6). v0.82.0: el arma la da el
## Ciervo de Ceniza (jefe del templo) y las escamas, el Draco semanal (WeeklyBoss).

const G := WeaponQuality.Grade


func _hero(look: String = "knight") -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, look))


func test_first_win_gives_affinity_weapon_once() -> void:
	var hero := _hero("barbarian")
	var reward := BossRewards.claim(hero, &"ash_stag")
	assert_true(reward.first)
	assert_eq(reward.weapon.id, &"ember_cleaver", "bárbaro → mandoble avanzado")
	assert_eq(reward.weapon.quality, G.EPIC, "siempre Épica")
	assert_true(hero.inventory.bag.has(reward.weapon))
	assert_true(GearPassiveCatalog.active_for(reward.weapon) != null, "con su habilidad activa")
	var again := BossRewards.claim(hero, &"ash_stag")
	assert_false(again.first, "no se repite")
	assert_true(again.weapon == null)
	assert_eq(hero.wallet.material(&"sylvaryn_scale"), 0, "las escamas son del Draco semanal")
	assert_eq(BossRewards.wins(hero, &"ash_stag"), 2)
	assert_true(BossRewards.claim(hero, &"slime") == null, "un enemigo normal no da nada")
	assert_true(BossRewards.claim(hero, &"slime_king") == null, "el Rey Limo (subjefe) ya no da el arma")


func test_first_weapon_is_kept_and_saved() -> void:
	var hero := _hero("mage")
	var reward := BossRewards.claim(hero, &"ash_stag")
	assert_eq(reward.weapon.id, &"sap_staff")
	assert_true(hero.inventory.owns(reward.weapon), "un arma única no se pierde")
	var loaded := CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(hero.profile.to_dict())))
	assert_eq(int(loaded.boss_kills.get("ash_stag", 0)), 1)


func test_boss_weapon_arrives_at_hero_level() -> void:
	# v1.0: a nivel 1 el trofeo del Ciervo (héroe ~10) era peor que el arma que ya llevaba.
	var hero := _hero("knight")
	hero.profile.level = 10
	var reward := BossRewards.claim(hero, &"ash_stag")
	assert_eq(reward.weapon.level, 10, "llega al nivel del héroe")


func test_boss_weapon_follows_the_worn_style() -> void:
	# Un pícaro que juega con mandoble recibe el mandoble avanzado, no las dagas de su clase.
	var hero := _hero("rogue")
	var greatsword := GearItem.create(&"greatsword")
	hero.inventory.add(greatsword)
	hero.equip_weapon(&"greatsword")
	var reward := BossRewards.claim(hero, &"ash_stag")
	assert_eq(reward.weapon.id, &"ember_cleaver", "el estilo que usa manda sobre el de su clase")


func test_advanced_never_drops_as_loot() -> void:
	for id in LootRoll.all_gear_ids():
		var item := GearItem.create(id)
		assert_false(GearForge.is_advanced(item), "%s no es botín" % id)


func test_ascend_with_essence_not_duplicates() -> void:
	var hero := _hero()
	# Sin tope de región (v0.51.0): aquí se prueba la mecánica hasta Mítica.
	hero.story.reach(&"chapter2_done")
	var reward := BossRewards.claim(hero, &"ash_stag")
	var weapon := reward.weapon
	weapon.set_tuning(0, &"crit_chance")
	assert_false(GearForge.fuse(hero, weapon).is_empty(), "no se fusiona")
	assert_true(GearForge.fusion_partners(hero.inventory, weapon).is_empty())
	assert_true(GearForge.ascend(hero, weapon).begins_with("Te faltan"))
	hero.wallet.add_gold(5000)
	hero.wallet.add_material(&"sylvaryn_scale", 36)
	assert_eq(GearForge.ascend(hero, weapon), "")
	assert_eq(weapon.quality, G.LEGENDARY)
	assert_eq(weapon.tunings[0], &"crit_chance", "conserva la afinación")
	assert_eq(weapon.tunings.size(), 3)
	assert_eq(hero.wallet.material(&"sylvaryn_scale"), 24)
	assert_eq(GearForge.ascend(hero, weapon), "")
	assert_eq(weapon.quality, G.MYTHIC)
	assert_eq(hero.wallet.material(&"sylvaryn_scale"), 0)
	assert_false(GearForge.ascend(hero, weapon).is_empty(), "ya es Mítica")
	var dagger := GearItem.create(&"twin_daggers", G.EPIC)
	hero.inventory.add(dagger)
	assert_false(GearForge.ascend(hero, dagger).is_empty(), "las estándar no se ascienden")


func test_craft_needs_the_boss_first() -> void:
	var hero := _hero()
	hero.wallet.add_gold(5000)
	hero.wallet.add_material(&"sylvaryn_scale", 40)
	assert_eq(GearForge.craft(hero, &"bark_fangs"), "Derrota antes al jefe de esa región.")
	BossRewards.claim(hero, &"ash_stag")
	assert_eq(GearForge.craft(hero, &"bark_fangs"), "")
	var fangs := hero.inventory.find_in_bag(&"bark_fangs")
	assert_true(fangs != null and fangs.quality == G.EPIC)
	assert_eq(hero.wallet.material(&"sylvaryn_scale"), 20)
	assert_false(GearForge.craft(hero, &"twin_daggers").is_empty(), "sólo armas avanzadas")


## Las armas con modelo propio (WeaponData.model, hecho en tools/blender/) lo llevan en
## las dos manos si son dagas, con la hoja que brilla según la calidad.
func test_custom_model_replaces_procedural_blades() -> void:
	var fangs := WeaponCatalog.get_default().find(&"bark_fangs")
	assert_true(fangs.model != null, "los Colmillos de gel tienen modelo propio")
	var model := HeroModel.new()
	model.set_weapon_visual(WeaponInstance.create(fangs, G.EPIC))
	model._build()
	for pivot: Node3D in [model.sword, model.offhand]:
		var blades := pivot.find_children("Blade*", "MeshInstance3D", true, false)
		assert_eq(blades.size(), 1, "%s lleva la hoja del modelo" % pivot.name)
		if not blades.is_empty():
			assert_true((blades[0] as MeshInstance3D).material_override != null, "con el material de calidad")
	assert_true(model._blade_parts.size() == 2, "las dos hojas brillan con la calidad")
	model.free()
	var plain := HeroModel.new()
	plain.set_weapon_visual(WeaponInstance.create(WeaponCatalog.get_default().find(&"twin_daggers")))
	plain._build()
	assert_true(plain.sword.find_children("Blade*", "MeshInstance3D", true, false).is_empty(), "sin modelo, piezas procedurales")
	plain.free()


## Cada pieza de un modelo propio tiene un papel conocido (si no, se pintaría como metal),
## y el arco (procedural) no tiene.
func test_custom_models_only_use_known_parts() -> void:
	for weapon: WeaponData in WeaponCatalog.get_default().weapons:
		if weapon.model == null:
			continue
		for packed: PackedScene in [weapon.model, weapon.offhand_model]:
			if packed == null:
				continue
			var scene := packed.instantiate()
			for mesh in scene.find_children("*", "MeshInstance3D", true, false):
				var known := false
				for prefix: String in HeroModel.MODEL_ROLES:
					known = known or String(mesh.name).begins_with(prefix)
				assert_true(known, "%s: pieza «%s» con papel" % [weapon.variant_id, mesh.name])
			scene.free()


## v0.64.1: todas las armas avanzadas tienen diseño propio; la Égida, también su escudo.
func test_every_advanced_weapon_has_its_own_model() -> void:
	for weapon: WeaponData in WeaponCatalog.get_default().weapons:
		if weapon.advanced:
			assert_true(weapon.model != null, "%s tiene modelo propio" % weapon.variant_id)
	var aegis := WeaponCatalog.get_default().find(&"antler_aegis")
	assert_true(aegis.offhand_model != null, "la Égida tiene escudo propio")
	var model := HeroModel.new()
	model.set_weapon_visual(WeaponInstance.create(aegis, G.EPIC))
	model._build()
	assert_eq(model.sword.find_children("Blade*", "MeshInstance3D", true, false).size(), 1, "espada del modelo")
	assert_eq(model.offhand.find_children("Blade*", "MeshInstance3D", true, false).size(), 1, "escudo del modelo")
	assert_eq(model._blade_parts.size(), 2, "espada y escudo brillan con la calidad")
	model.free()
	var scepter := HeroModel.new()
	scepter.set_weapon_visual(WeaponInstance.create(WeaponCatalog.get_default().find(&"sap_staff")))
	scepter._build()
	var orb := scepter.sword.find_children("Blade*", "MeshInstance3D", true, false)
	assert_eq(orb.size(), 1, "el cetro lleva su orbe")
	if not orb.is_empty():
		assert_true((orb[0] as MeshInstance3D).material_override != null, "el orbe brilla")
	scepter.free()


# --- Draco semanal (v0.82.0) --------------------------------------------------------------

## Las semanas empiezan el lunes a medianoche (hora local).
func test_weekly_boss_weeks_start_on_monday() -> void:
	# 2026-12-14 fue lunes; 2026-12-20, domingo; 2026-12-21, lunes.
	var monday := int(Time.get_unix_time_from_datetime_string("2026-12-14T00:00:00"))
	var sunday_night := int(Time.get_unix_time_from_datetime_string("2026-12-20T23:59:00"))
	var next_monday := int(Time.get_unix_time_from_datetime_string("2026-12-21T00:00:00"))
	assert_eq(WeeklyBoss.week_of(monday), WeeklyBoss.week_of(sunday_night))
	assert_eq(WeeklyBoss.week_of(next_monday), WeeklyBoss.week_of(monday) + 1)
	assert_eq(WeeklyBoss.seconds_to_reset(sunday_night), 60)
	assert_eq(WeeklyBoss.seconds_to_reset(monday), 7 * 24 * 3600)
	assert_eq(WeeklyBoss.countdown_text(3 * 86400 + 4 * 3600 + 120), "3 d 4 h")
	assert_eq(WeeklyBoss.countdown_text(5 * 3600 + 12 * 60), "5 h 12 min")
	# Cambio de año: el 31-12-2026 (jueves) y el 1-1-2027 (viernes), la misma semana.
	assert_eq(WeeklyBoss.week_of(int(Time.get_unix_time_from_datetime_string("2026-12-31T12:00:00"))), WeeklyBoss.week_of(int(Time.get_unix_time_from_datetime_string("2027-01-01T12:00:00"))))


## Se abre al vencer al Ciervo; premio una vez por semana; luego, sólo práctica.
func test_weekly_boss_rewards_once_a_week() -> void:
	var hero := _hero()
	var region := WorldRegions.FOREST
	var now := int(Time.get_unix_time_from_datetime_string("2026-12-16T18:00:00"))
	assert_false(WeeklyBoss.is_unlocked(hero, region), "cerrado hasta vencer al Ciervo")
	assert_true(WeeklyBoss.claim(hero, hero.story, region, now) == null)
	BossRewards.claim(hero, &"ash_stag")
	assert_true(WeeklyBoss.reward_ready(hero, hero.story, region, now))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var drop := WeeklyBoss.claim(hero, hero.story, region, now, rng)
	assert_true(drop != null)
	assert_eq(int(drop.materials[&"sylvaryn_scale"]), WeeklyBoss.ESSENCE_PER_WEEK)
	assert_eq(drop.gold, WeeklyBoss.GOLD_PER_WEEK)
	assert_true(drop.gear.size() == 1 and drop.gear[0].quality >= G.EPIC, "una pieza Épica o mejor")
	assert_false(WeeklyBoss.reward_ready(hero, hero.story, region, now + 3600))
	assert_true(WeeklyBoss.claim(hero, hero.story, region, now + 3600) == null, "otra vez esta semana: sólo práctica")
	assert_eq(WeeklyBoss.wins(hero.story, region), 2, "pero cuenta la victoria")
	assert_true(WeeklyBoss.reward_ready(hero, hero.story, region, now + 6 * 86400), "el lunes siguiente vuelve")
	assert_eq(ceili(float(GearForge.ASCEND_COST[G.EPIC][0]) / WeeklyBoss.ESSENCE_PER_WEEK), 2, "Legendaria en dos semanas")
	assert_eq(WeeklyBoss.essence_name(region), "Escama de Sylvaryn")
	assert_eq(WeeklyBoss.essence_count(region, 6), "6 Escamas de Sylvaryn")
	assert_eq(WeeklyBoss.essence_count(region, 1), "1 Escama de Sylvaryn")


func test_dragon_lair_opens_when_sefi_marks_it() -> void:
	var hero := _hero()
	var story := hero.story
	var quest := story.catalog.find(DragonLair.QUEST)
	assert_true(quest != null, "existe «El latido bajo el templo»")
	assert_false(DragonLair.is_open(story), "cerrada sin la misión")
	assert_false(story.start(DragonLair.QUEST), "pide haber devuelto el cristal")
	story.profile.story["done"]["r1_heart"] = true
	assert_true(story.start(DragonLair.QUEST))
	assert_false(DragonLair.is_open(story), "cerrada mientras se habla con Rama")
	story.notify(QuestObjective.Type.TALK, &"rama")
	assert_false(DragonLair.is_open(story), "cerrada mientras se busca a Sefi")
	story.notify(QuestObjective.Type.TALK, &"sefi")
	assert_true(DragonLair.is_open(story), "Sefi la marca: abierta")
	var at := int(Time.get_unix_time_from_datetime_string("2026-12-16T18:00:00"))
	assert_eq(WeeklyBoss.status_text(hero, story, WorldRegions.FOREST, at), "Dormido")
	BossRewards.claim(hero, &"ash_stag")
	assert_eq(WeeklyBoss.status_text(hero, story, WorldRegions.FOREST, at), "Disponible")
	WeeklyBoss.claim(hero, story, WorldRegions.FOREST, at)
	assert_eq(WeeklyBoss.status_text(hero, story, WorldRegions.FOREST, at), "Vuelve en 4 d 6 h")


## v1.0: las piezas del arma se funden por pivote (menos llamadas de dibujo); la hoja va
## aparte y sigue recibiendo el material de la calidad.
func test_procedural_weapon_pieces_are_merged() -> void:
	var model := HeroModel.new()
	model.set_weapon_visual(WeaponInstance.create(WeaponCatalog.get_default().find(&"twin_daggers"), G.EPIC))
	model._build()
	assert_eq(model._blade_parts.size(), 2, "una hoja fundida por daga")
	for blade in model._blade_parts:
		assert_true(blade.material_override != null and blade.material_override == model._blade_parts[0].material_override, "las hojas comparten el material de la calidad")
	assert_eq(model._weapon_meshes.size(), 2, "v1.0.1: cada daga, una sola malla")
	var glow: PackedByteArray = model._blade_parts[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM1]
	var quality := WeaponQuality.color(G.EPIC)
	var lit := false
	for i in range(0, glow.size(), 4):
		lit = lit or (glow[i] == quality.r8 and glow[i + 1] == quality.g8 and glow[i + 2] == quality.b8)
	assert_true(lit, "la hoja guarda el color de la calidad en sus vértices")
	model.free()
