extends "res://tests/test_case.gd"
## Jefe, armas avanzadas y esencia (docs/EQUIPMENT.md §6).

const G := WeaponQuality.Grade


func _hero(look: String = "knight") -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, look))


func test_first_win_gives_affinity_weapon_once() -> void:
	var hero := _hero("barbarian")
	var reward := BossRewards.claim(hero, &"slime_king")
	assert_true(reward.first)
	assert_eq(reward.weapon.id, &"royal_cleaver", "bárbaro → mandoble avanzado")
	assert_eq(reward.weapon.quality, G.EPIC, "siempre Épica")
	assert_true(hero.inventory.bag.has(reward.weapon))
	assert_true(GearPassiveCatalog.active_for(reward.weapon) != null, "con su habilidad activa")
	var again := BossRewards.claim(hero, &"slime_king")
	assert_false(again.first, "no se repite")
	assert_eq(again.essence, BossRewards.ESSENCE_PER_WIN)
	assert_eq(hero.wallet.material(&"royal_essence"), 3)
	assert_eq(BossRewards.wins(hero, &"slime_king"), 2)
	assert_true(BossRewards.claim(hero, &"slime") == null, "un enemigo normal no da nada")


func test_first_weapon_is_kept_and_saved() -> void:
	var hero := _hero("mage")
	var reward := BossRewards.claim(hero, &"slime_king")
	assert_eq(reward.weapon.id, &"royal_scepter")
	assert_true(hero.inventory.owns(reward.weapon), "un arma única no se pierde")
	var loaded := CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(hero.profile.to_dict())))
	assert_eq(int(loaded.boss_kills.get("slime_king", 0)), 1)
	var old := SaveSystem.migrate({"schema": 5, "meta": {}, "profile": {"name": "Viejo", "sex": "male"}})
	assert_eq(CharacterProfile.from_dict(old["profile"]).boss_kills, {})


func test_advanced_never_drops_as_loot() -> void:
	for id in LootRoll.all_gear_ids():
		var item := GearItem.create(id)
		assert_false(GearForge.is_advanced(item), "%s no es botín" % id)


func test_ascend_with_essence_not_duplicates() -> void:
	var hero := _hero()
	# Sin tope de región (v0.51.0): aquí se prueba la mecánica hasta Mítica.
	hero.story.reach(&"chapter2_done")
	var reward := BossRewards.claim(hero, &"slime_king")
	var weapon := reward.weapon
	weapon.set_tuning(0, &"crit_chance")
	assert_false(GearForge.fuse(hero, weapon).is_empty(), "no se fusiona")
	assert_true(GearForge.fusion_partners(hero.inventory, weapon).is_empty())
	assert_true(GearForge.ascend(hero, weapon).begins_with("Te faltan"))
	hero.wallet.add_gold(5000)
	hero.wallet.add_material(&"royal_essence", 36)
	assert_eq(GearForge.ascend(hero, weapon), "")
	assert_eq(weapon.quality, G.LEGENDARY)
	assert_eq(weapon.tunings[0], &"crit_chance", "conserva la afinación")
	assert_eq(weapon.tunings.size(), 3)
	assert_eq(hero.wallet.material(&"royal_essence"), 24)
	assert_eq(GearForge.ascend(hero, weapon), "")
	assert_eq(weapon.quality, G.MYTHIC)
	assert_eq(hero.wallet.material(&"royal_essence"), 0)
	assert_false(GearForge.ascend(hero, weapon).is_empty(), "ya es Mítica")
	var dagger := GearItem.create(&"twin_daggers", G.EPIC)
	hero.inventory.add(dagger)
	assert_false(GearForge.ascend(hero, dagger).is_empty(), "las estándar no se ascienden")


func test_craft_needs_the_boss_first() -> void:
	var hero := _hero()
	hero.wallet.add_gold(5000)
	hero.wallet.add_material(&"royal_essence", 40)
	assert_eq(GearForge.craft(hero, &"royal_fangs"), "Derrota antes al jefe de esa región.")
	BossRewards.claim(hero, &"slime_king")
	assert_eq(GearForge.craft(hero, &"royal_fangs"), "")
	var fangs := hero.inventory.find_in_bag(&"royal_fangs")
	assert_true(fangs != null and fangs.quality == G.EPIC)
	assert_eq(hero.wallet.material(&"royal_essence"), 20)
	assert_false(GearForge.craft(hero, &"twin_daggers").is_empty(), "sólo armas avanzadas")


## Las armas con modelo propio (WeaponData.model, hecho en tools/blender/) lo llevan en
## las dos manos si son dagas, con la hoja que brilla según la calidad.
func test_custom_model_replaces_procedural_blades() -> void:
	var fangs := WeaponCatalog.get_default().find(&"royal_fangs")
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
		assert_true(weapon.style != WeaponData.Style.BOW, "%s: el arco no usa modelo" % weapon.variant_id)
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
	var aegis := WeaponCatalog.get_default().find(&"royal_aegis")
	assert_true(aegis.offhand_model != null, "la Égida tiene escudo propio")
	var model := HeroModel.new()
	model.set_weapon_visual(WeaponInstance.create(aegis, G.EPIC))
	model._build()
	assert_eq(model.sword.find_children("Blade*", "MeshInstance3D", true, false).size(), 1, "espada del modelo")
	assert_eq(model.offhand.find_children("Blade*", "MeshInstance3D", true, false).size(), 1, "escudo del modelo")
	assert_eq(model._blade_parts.size(), 2, "espada y escudo brillan con la calidad")
	model.free()
	var scepter := HeroModel.new()
	scepter.set_weapon_visual(WeaponInstance.create(WeaponCatalog.get_default().find(&"royal_scepter")))
	scepter._build()
	var orb := scepter.sword.find_children("Blade*", "MeshInstance3D", true, false)
	assert_eq(orb.size(), 1, "el cetro lleva su orbe")
	if not orb.is_empty():
		assert_true((orb[0] as MeshInstance3D).material_override != null, "el orbe brilla")
	scepter.free()
