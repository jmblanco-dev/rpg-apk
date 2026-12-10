extends "res://tests/test_case.gd"
## Inventario y equipo: equipo inicial por clase, equipar/quitar, estadísticas,
## guardado y partidas antiguas.

const S := GearSlot.Slot


func _hero(look: String = "knight") -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, look))


func test_starting_kit_follows_class_affinity() -> void:
	assert_eq(String(_hero("mage").inventory.get_weapon().id), "arcane_staff", "la Arcanista empieza con bastón")
	assert_eq(String(_hero("barbarian").inventory.get_weapon().id), "greatsword")
	assert_eq(String(_hero("ranger").inventory.get_weapon().id), "knight_sword", "sin arco, espada")
	var hero := _hero()
	assert_true(hero.inventory.get_equipped(S.CHEST) != null and hero.inventory.get_equipped(S.FEET) != null, "túnica y botas puestas")
	assert_true(hero.inventory.get_equipped(S.HEAD) == null, "sin casco al empezar")
	assert_true(hero.inventory.bag.is_empty(), "la mochila empieza vacía: lo demás llega como botín")
	assert_eq(hero.profile.equipped_weapon, "knight_sword")


func test_equipping_swaps_with_the_slot_and_changes_stats() -> void:
	var hero := _hero()
	hero.inventory.add(GearItem.create(&"chain_mail", WeaponQuality.Grade.RARE))
	var base_defense := hero.stats.get_value(Stat.DEFENSE)
	var mail: GearItem = null
	for item in hero.inventory.bag:
		if item.id == &"chain_mail":
			mail = item
	assert_true(mail != null)
	var tunic := hero.inventory.get_equipped(S.CHEST)
	var events := [0]
	hero.equipment_changed.connect(func() -> void: events[0] += 1)
	assert_eq(hero.equip_item(mail), "")
	assert_true(hero.inventory.get_equipped(S.CHEST) == mail)
	assert_true(hero.inventory.bag.has(tunic), "la túnica vuelve a la mochila")
	assert_false(hero.inventory.bag.has(mail))
	# Cota rara: 6 × 1,2 = 7,2 → 7 de defensa frente a 3 de la túnica.
	assert_true(absf(hero.stats.get_value(Stat.DEFENSE) - (base_defense - 3.0 + 7.0)) < 0.01, "la defensa cambia con la pieza y su calidad")
	assert_eq(events[0], 1)
	assert_true(hero.equip_item(mail) != "", "lo ya puesto no está en la mochila")


func test_unequip_goes_to_bag_but_weapon_stays() -> void:
	var hero := _hero()
	var boots := hero.inventory.get_equipped(S.FEET)
	assert_eq(hero.unequip_slot(S.FEET), "")
	assert_true(hero.inventory.get_equipped(S.FEET) == null)
	assert_true(hero.inventory.bag.has(boots))
	assert_true(hero.unequip_slot(S.WEAPON) != "", "siempre llevas un arma")
	assert_true(hero.unequip_slot(S.HEAD) != "", "nada que quitar")


func test_compare_shows_gain_and_loss_per_stat() -> void:
	var cap := GearItem.create(&"leather_cap")
	var helm := GearItem.create(&"iron_helm")
	var diff := HeroInventory.compare(helm, cap)
	assert_eq(diff[Stat.DEFENSE], [4.0, 2.0])
	assert_eq(diff[Stat.MAX_HEALTH], [6.0, 12.0])
	assert_eq(HeroInventory.compare(cap, null)[Stat.DEFENSE], [2.0, 0.0])
	assert_eq(HeroInventory.compare_base(helm, cap)[Stat.DEFENSE], [4.0, 2.0], "también sin la afinación")
	assert_eq(HeroInventory.compare_base(cap, null)[Stat.MAX_HEALTH], [12.0, 0.0])


func test_inventory_survives_save_and_drops_unknown_items() -> void:
	var hero := _hero()
	hero.inventory.add(GearItem.create(&"ember_ring", WeaponQuality.Grade.RARE))
	var ring: GearItem = null
	for item in hero.inventory.bag:
		if item.id == &"ember_ring":
			ring = item
	hero.equip_item(ring)
	var data := hero.profile.to_dict()
	(data["inventory"]["bag"] as Array).append({"uid": "x", "id": "no_existe", "q": 2})
	var loaded := CharacterProgression.create(CharacterProfile.from_dict(JSON.parse_string(JSON.stringify(data))))
	var worn := loaded.inventory.get_equipped(S.RING)
	assert_true(worn != null and worn.id == &"ember_ring" and worn.quality == WeaponQuality.Grade.RARE and worn.uid == ring.uid, "el anillo sigue puesto con su calidad")
	assert_eq(loaded.inventory.bag.size(), hero.inventory.bag.size(), "lo desconocido se descarta")


func test_old_save_gets_kit_and_keeps_its_weapon() -> void:
	var old := {"schema": 3, "meta": {}, "profile": {"name": "Viejo", "sex": "male", "level": 4, "equipped_weapon": "greatsword", "mastery": {}}}
	var migrated := SaveSystem.migrate(old)
	assert_eq(int(migrated["schema"]), SaveSystem.SCHEMA_VERSION)
	var hero := CharacterProgression.create(CharacterProfile.from_dict(migrated["profile"]))
	assert_eq(String(hero.inventory.get_weapon().id), "greatsword", "conserva el arma que llevaba")
	assert_true(hero.inventory.get_equipped(S.CHEST) != null, "recibe el equipo inicial")


func test_gear_look_tints_only_better_than_common() -> void:
	var hero := _hero()
	assert_true(GearLook.tints(hero.inventory).is_empty(), "lo común no tiñe")
	hero.inventory.add(GearItem.create(&"chain_mail", WeaponQuality.Grade.RARE))
	for item in hero.inventory.bag.duplicate():
		if item.id == &"chain_mail":
			hero.equip_item(item)
	var tints := GearLook.tints(hero.inventory)
	assert_eq(tints.get(&"chest"), WeaponQuality.Grade.RARE)
	assert_true(GearLook.tint_for("Knight_Cape", tints) != Color.WHITE, "la capa toma el color")
	assert_eq(GearLook.tint_for("Knight_Head", tints), Color.WHITE, "la cara no")


func test_eight_slots_and_old_amulet_key_loads_into_neck() -> void:
	assert_eq(GearSlot.all().size(), 8)
	assert_eq(GearSlot.from_key("amulet"), GearSlot.Slot.NECK, "las partidas de la v0.13.0 guardaban «amulet»")
	var profile := CharacterProfile.create("Viejo", CharacterProfile.Sex.MALE, "knight")
	profile.inventory = {"bag": [], "equipped": {"weapon": {"uid": "w", "id": "knight_sword", "q": 0}, "amulet": {"uid": "a", "id": "sun_amulet", "q": 3}}}
	var hero := CharacterProgression.create(profile)
	assert_true(hero.inventory.get_equipped(S.NECK) != null and hero.inventory.get_equipped(S.NECK).uid == "a", "el amuleto sigue puesto, ahora en Collar")
	assert_true(hero.inventory.get_equipped(S.LEGS) != null, "el kit anterior recibe los pantalones")
	assert_true(hero.inventory.find_in_bag(&"leather_gloves") != null, "y los guantes nuevos en la mochila")
	assert_eq(int(hero.profile.inventory["kit"]), StarterKit.VERSION)


func test_level_grows_armor_stats() -> void:
	var low := GearItem.create(&"iron_helm", WeaponQuality.Grade.COMMON, "", 1)
	var high := GearItem.create(&"iron_helm", WeaponQuality.Grade.COMMON, "", 11)
	assert_eq(HeroInventory.compare_base(high, low)[Stat.DEFENSE], [7.0, 4.0], "nivel 11: +80 % (4 → 7)")
	var weapon := GearItem.create(&"knight_sword", WeaponQuality.Grade.COMMON, "", 3)
	assert_eq(weapon.make_weapon_instance().level, 3, "el arma conserva su nivel")


func test_tuning_slots_follow_quality_and_rules() -> void:
	assert_eq(GearItem.create(&"leather_gloves", WeaponQuality.Grade.COMMON).tunings.size(), 0)
	var gloves := GearItem.create(&"leather_gloves", WeaponQuality.Grade.RARE)
	assert_eq(gloves.tunings.size(), 2)
	assert_eq(gloves.set_tuning(0, &"crit_damage"), "")
	assert_true(gloves.set_tuning(1, &"crit_damage") != "", "no se repite en dos huecos")
	assert_true(gloves.set_tuning(1, &"max_health") != "", "vida no se afina en guantes")
	assert_true(gloves.set_tuning(2, &"strength") != "", "no hay tercer hueco en Rara")
	var before := 0.0
	for modifier in gloves.modifiers():
		if modifier.stat == &"crit_damage":
			before += modifier.value
	assert_true(absf(before - 0.1) < 0.0001, "daño crítico afinado en Rara: 0,08 × 1,25")
	var restored := GearItem.from_dict(JSON.parse_string(JSON.stringify(gloves.to_dict())))
	assert_eq(restored.tunings, [&"crit_damage", &""] as Array[StringName], "la afinación se guarda")
	assert_eq(GearItem.create(&"duelist_gloves", WeaponQuality.Grade.MYTHIC).tunings.size(), 3)
