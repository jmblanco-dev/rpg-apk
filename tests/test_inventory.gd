extends "res://tests/test_case.gd"
## Inventario y equipo: equipo inicial por clase, equipar/quitar, estadísticas,
## guardado y partidas antiguas.

const S := GearSlot.Slot


func _hero(look: String = "knight") -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, look))


func test_starting_kit_follows_class_affinity() -> void:
	assert_eq(String(_hero("mage").inventory.get_weapon().id), "arcane_staff", "la Arcanista empieza con bastón")
	assert_eq(String(_hero("barbarian").inventory.get_weapon().id), "greatsword")
	assert_eq(String(_hero("ranger").inventory.get_weapon().id), "hunter_bow", "el Explorador empieza con arco")
	var hero := _hero()
	for id: StringName in StarterKit.OUTFITS["knight"]:
		var item := GearItem.create(id)
		assert_eq(hero.inventory.get_equipped(item.slot()).id, id, "lleva puesta su ropa de clase")
		assert_eq(item.quality, WeaponQuality.Grade.COMMON, "de la menor calidad")
	assert_eq(hero.inventory.get_equipped(S.HEAD).id, &"squire_helm", "el Caballero empieza con su yelmo")
	assert_eq(_hero("rogue").inventory.get_equipped(S.HEAD).id, &"rogue_hood", "la Pícara, con capucha y máscara")
	assert_true(_hero("ranger").inventory.get_equipped(S.HEAD) == null, "el Explorador no lleva nada en la cabeza")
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
	assert_true(hero.inventory.bag.has(tunic), "la coraza vuelve a la mochila")
	assert_false(hero.inventory.bag.has(mail))
	# Cota rara: 6 × 1,2 = 7,2 → 7 de defensa frente a 5 de la coraza de escudero.
	assert_true(absf(hero.stats.get_value(Stat.DEFENSE) - (base_defense - 5.0 + 7.0)) < 0.01, "la defensa cambia con la pieza y su calidad")
	assert_eq(events[0], 1)
	assert_true(hero.equip_item(mail) != "", "lo ya puesto no está en la mochila")


func test_unequip_goes_to_bag_but_weapon_stays() -> void:
	var hero := _hero()
	var boots := hero.inventory.get_equipped(S.FEET)
	assert_eq(hero.unequip_slot(S.FEET), "")
	assert_true(hero.inventory.get_equipped(S.FEET) == null)
	assert_true(hero.inventory.bag.has(boots))
	assert_true(hero.unequip_slot(S.WEAPON) != "", "siempre llevas un arma")
	assert_true(_hero("ranger").unequip_slot(S.HEAD) != "", "nada que quitar")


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


func test_every_wearable_piece_has_a_look() -> void:
	for armor: ArmorData in ArmorCatalog.get_default().items:
		if armor.slot in Wardrobe.BODY_SLOTS:
			assert_true(Wardrobe.has_look(armor.look), "%s tiene aspecto" % armor.id)
			assert_false(Wardrobe.parts(armor.look).is_empty(), "%s pone piezas" % armor.id)
	for look: String in StarterKit.OUTFITS:
		for id: StringName in StarterKit.OUTFITS[look]:
			assert_true(ArmorCatalog.get_default().find(id) != null, "%s existe" % id)


func test_outfit_follows_equipment_not_quality() -> void:
	var hero := _hero()
	var outfit := Wardrobe.outfit(hero.inventory)
	assert_eq(outfit[S.CHEST][0], &"knight_plate", "coraza de escudero")
	hero.inventory.add(GearItem.create(&"ether_robe", WeaponQuality.Grade.LEGENDARY))
	hero.equip_item(hero.inventory.find_in_bag(&"ether_robe"))
	outfit = Wardrobe.outfit(hero.inventory)
	assert_eq(outfit[S.CHEST][0], &"mage_robe", "la túnica cambia la forma")
	assert_eq(outfit[S.CHEST][1], ArmorCatalog.get_default().find(&"ether_robe").dye, "y el color es el de la pieza, no el de la calidad")
	hero.inventory.unequip(S.CHEST)
	assert_eq(Wardrobe.outfit(hero.inventory)[S.CHEST], Wardrobe.BASE[S.CHEST], "sin pechera: ropa sencilla")
	hero.inventory.add(GearItem.create(&"sun_amulet"))
	hero.equip_item(hero.inventory.find_in_bag(&"sun_amulet"))
	assert_true(Wardrobe.outfit(hero.inventory).has(S.NECK), "el collar se ve")


func test_boots_and_pants_are_separate_halves_of_the_leg() -> void:
	var legs := Wardrobe.parts(&"knight_legs")
	var feet := Wardrobe.parts(&"knight_feet")
	assert_eq(legs.size(), 2)
	assert_eq(feet.size(), 2)
	var leg_mesh := legs[0].mesh as Mesh
	var foot_mesh := feet[0].mesh as Mesh
	assert_true(leg_mesh.get_faces().size() > 0 and foot_mesh.get_faces().size() > 0, "las dos mitades tienen triángulos")
	var leg_low := INF
	for v in leg_mesh.get_faces():
		leg_low = minf(leg_low, v.y)
	var foot_high := -INF
	for v in foot_mesh.get_faces():
		foot_high = maxf(foot_high, v.y)
	assert_true(foot_high < 0.45, "el pie queda abajo (%.2f)" % foot_high)
	assert_false(Wardrobe.replaces_head(&"hood_mask"), "la capucha respeta la cara elegida")
	assert_true(Wardrobe.is_hood(&"hood_mask") and not Wardrobe.is_hood(&"knight_helm"))
	var shell := Wardrobe.parts(&"hood")[0].mesh as Mesh
	assert_true(shell.get_faces().size() > 0, "la capucha tiene tela")


## En las costuras de UV un mismo punto de la capucha está repetido con normales
## distintas. Al inflarla, todas sus copias tienen que acabar en el mismo sitio:
## si se separan, se abren rajas en la nuca y el costado.
func test_hood_seams_stay_closed_when_inflated() -> void:
	var source := Wardrobe._source_mesh(&"rogue", "Head").mesh as Mesh
	var shell := Wardrobe.parts(&"hood")[0].mesh as Mesh
	assert_eq(shell.get_surface_count(), source.get_surface_count(), "una superficie de tela por cada una de la cabeza")
	if shell.get_surface_count() != source.get_surface_count():
		return
	var seams := 0
	var widest := 0.0
	for surface in shell.get_surface_count():
		var before: PackedVector3Array = source.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var arrays := shell.surface_get_arrays(surface)
		var after: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var used := {}
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			used[index] = true
		# Copias de cada punto original (sólo las que forman parte de la tela).
		var copies := {}
		for index: int in used:
			var key := Wardrobe._weld_key(before[index])
			if not copies.has(key):
				copies[key] = []
			copies[key].append(index)
		for key: Vector3i in copies:
			var group: Array = copies[key]
			if group.size() < 2:
				continue
			seams += 1
			for index: int in group:
				widest = maxf(widest, after[index].distance_to(after[group[0]]))
	assert_true(seams > 0, "la capucha tiene costuras que comprobar")
	assert_true(widest < 0.001, "las copias de un punto no se separan (máx. %.4f m)" % widest)


func test_rogue_and_shadow_are_one_class() -> void:
	assert_false(HeroAppearance.PATHS.has("rogue_hooded"), "ya no se elige aparte")
	var old := CharacterProfile.create("Vieja", CharacterProfile.Sex.FEMALE, "rogue_hooded")
	assert_eq(old.get_look(), "rogue", "las partidas de Sombra pasan a Pícara")
	assert_eq(HeroAppearance.for_profile(old).display_name, "Pícara")
	assert_eq(old.get_style().hair, &"ponytail", "con su peinado de siempre")
	assert_eq(HeroOrigin.affinity(old.get_look()), WeaponData.Style.DAGGERS)


func test_test_wardrobe_brings_every_piece() -> void:
	StarterKit.test_wardrobe = true
	var hero := _hero("mage")
	StarterKit.test_wardrobe = false
	for armor: ArmorData in ArmorCatalog.get_default().items:
		assert_true(hero.inventory.owns_id(armor.id), "trae %s" % armor.id)
	for weapon: WeaponData in WeaponCatalog.get_default().weapons:
		assert_true(hero.inventory.owns_id(weapon.variant_id), "trae %s" % weapon.variant_id)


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


func test_class_name_and_style_follow_sex() -> void:
	var M := CharacterProfile.Sex.MALE
	var F := CharacterProfile.Sex.FEMALE
	assert_eq(HeroAppearance.by_id("rogue").name_for(M), "Pícaro")
	assert_eq(HeroAppearance.by_id("rogue").name_for(F), "Pícara")
	assert_eq(HeroAppearance.by_id("knight").name_for(F), "Caballera")
	assert_eq(HeroAppearance.by_id("mage").name_for(F), "Arcanista")
	assert_eq(HeroAppearance.default_style("rogue", M).beard, &"none")
	assert_eq(HeroAppearance.default_style("barbarian", F).beard, &"none", "una Bárbara no hereda la barba")
	var profile := CharacterProfile.create("Lia", F, "knight", {"hair": &"long", "hair_color": &"black"})
	var loaded := CharacterProfile.from_dict(profile.to_dict())
	assert_eq(loaded.get_style().hair, &"long", "el peinado se guarda")
	var appearance := HeroAppearance.for_profile(loaded)
	assert_eq(appearance.display_name, "Caballera")
	assert_eq(appearance.model_scene, HairKit.face_scene(F), "el rostro es el de su sexo")
	assert_eq(appearance.hair, &"long")
	var old := CharacterProfile.create("Viejo", M, "barbarian")
	assert_eq(old.get_style().beard, &"full", "las partidas sin estilo conservan el de su clase")


func test_new_heroes_start_without_the_test_wardrobe() -> void:
	assert_false(StarterKit.test_wardrobe, "las piezas de prueba están apagadas")
	var hero := _hero("rogue")
	assert_true(hero.inventory.bag.is_empty(), "la mochila empieza vacía")


## Lo que se lleva en la cabeza dice qué tapa: con máscara, ni boca ni barba.
func test_head_cover_hides_the_beard_under_a_mask() -> void:
	assert_eq(Wardrobe.head_cover(&"hood_mask"), Wardrobe.Cover.FACE)
	assert_eq(Wardrobe.head_cover(&"hood"), Wardrobe.Cover.HAIR)
	assert_eq(Wardrobe.head_cover(&"knight_helm_open"), Wardrobe.Cover.HAIR)
	assert_eq(Wardrobe.head_cover(&"bear_hat"), Wardrobe.Cover.HAIR, "el gorro de oso tapa el pelo (lo atravesaba)")
	assert_eq(Wardrobe.head_cover(&"wizard_hat"), Wardrobe.Cover.NONE)
	assert_eq(Wardrobe.head_cover(&""), Wardrobe.Cover.NONE)
	assert_true(Wardrobe.shows_hair(&"wizard_hat", &"long") and not Wardrobe.shows_hair(&"wizard_hat", &"ponytail"), "el sombrero de mago sólo deja ver el pelo largo")
	var masked: Mesh = HairKit.masked_face(&"knight").mesh
	var lowest_front := INF
	for v in masked.get_faces():
		if v.z > 0.2:
			lowest_front = minf(lowest_front, v.y)
	assert_true(masked.get_faces().size() > 0 and lowest_front >= HairKit.MASK_LINE - 0.1, "bajo la máscara no queda boca ni barbilla (%.2f)" % lowest_front)


## Creación de personaje (v0.48.1): rostro, cejas, pelo y barba son piezas aparte.
func test_hair_kit_splits_heads_into_parts() -> void:
	for source: StringName in HairKit.SOURCES:
		assert_false(HairKit.part(source, HairKit.Part.FACE).is_empty(), "%s: tiene rostro" % source)
		assert_false(HairKit.part(source, HairKit.Part.BROWS).is_empty(), "%s: tiene cejas" % source)
	for hair: StringName in HairKit.HAIRSTYLES:
		assert_eq(HairKit.hairstyle(hair).is_empty(), hair == &"shaved", "peinado %s" % hair)
	for beard: StringName in HairKit.BEARDS:
		assert_eq(HairKit.beard(beard).is_empty(), beard == &"none", "barba %s" % beard)
	# La barba va bajo los ojos; el pelo sube por encima del rostro. (Las piezas comparten
	# los vértices de la cabeza: se miden sus triángulos, no su AABB.)
	var top := func(mesh: Mesh) -> float:
		var high := -INF
		for v in mesh.get_faces():
			high = maxf(high, v.y)
		return high
	assert_true(top.call(HairKit.beard(&"full").mesh) <= HairKit.EYE_LINE + 0.05, "la barba está bajo los ojos")
	assert_true(top.call(HairKit.hairstyle(&"short").mesh) > top.call(HairKit.part(&"knight", HairKit.Part.FACE).mesh) + 0.1, "el pelo queda por encima del rostro")
	assert_false(HairKit.skull(true).is_empty() or HairKit.skull(false).is_empty(), "hay cráneo para el rapado y para la nuca")


func test_hair_style_is_sanitized_per_sex() -> void:
	var her := HeroAppearance.sanitize_style({"hair": &"short", "hair_color": &"red", "beard": &"full", "beard_color": &"grey"}, CharacterProfile.Sex.FEMALE)
	assert_eq(her.beard, &"none", "la heroína no lleva barba")
	assert_eq(her.hair_color, &"red")
	var him := HeroAppearance.sanitize_style({"hair": &"no_existe", "hair_color": &"azul"}, CharacterProfile.Sex.MALE)
	assert_eq(him.hair, &"short", "peinado desconocido → corto")
	assert_eq(him.hair_color, &"brown", "color desconocido → castaño")
	var look := HeroAppearance.compose("ranger", CharacterProfile.Sex.MALE, {"hair": &"long", "hair_color": &"black", "beard": &"goatee", "beard_color": &"red"})
	assert_eq([look.hair, look.hair_color, look.beard, look.beard_color], [&"long", &"black", &"goatee", &"red"])
	assert_eq(look.model_scene, HairKit.face_scene(CharacterProfile.Sex.MALE), "rostro fijo por sexo")
