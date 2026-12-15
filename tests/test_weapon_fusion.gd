extends "res://tests/test_case.gd"
## Reglas críticas de fusión: 3 armas idénticas (variante + grado) → 1 del grado siguiente.

const Grade := WeaponQuality.Grade
const FE := WeaponFusion.FusionError

var knight: WeaponData
var dark_knight: WeaponData
var inventory: WeaponInventory


func before_each() -> void:
	knight = load("res://resources/weapons/knight_sword.tres")
	dark_knight = load("res://resources/weapons/dark_knight_sword.tres")
	inventory = WeaponInventory.new()


func _give(data: WeaponData, grade: int, count: int, level: int = 1) -> Array[WeaponInstance]:
	var created: Array[WeaponInstance] = []
	for i in count:
		var weapon := WeaponInstance.create(data, grade, level)
		inventory.add(weapon)
		created.append(weapon)
	return created


func _assert_unchanged(before: Array[WeaponInstance]) -> void:
	assert_eq(inventory.size(), before.size(), "el inventario no debe cambiar de tamaño")
	for weapon in before:
		assert_true(inventory.has(weapon), "no se debe perder ninguna arma original")


func test_three_identical_commons_produce_one_uncommon() -> void:
	var items := _give(knight, Grade.COMMON, 3)
	var result := WeaponFusion.fuse(inventory, items)
	assert_true(result.is_ok(), WeaponFusion.error_message(result.error))
	assert_eq(inventory.size(), 1, "3 consumidas, 1 producida")
	assert_eq(result.weapon.quality, Grade.UNCOMMON)
	assert_eq(result.weapon.get_variant_id(), &"knight_sword")
	assert_true(inventory.has(result.weapon))
	for weapon in items:
		assert_false(inventory.has(weapon), "las originales se consumen")


## v0.51.0: con tope de región (GearForge.quality_cap) no se pasa de él y no se pierde nada.
func test_region_cap_stops_fusion() -> void:
	var items := _give(knight, Grade.EPIC, 3)
	var result := WeaponFusion.fuse(inventory, items, Grade.EPIC)
	assert_eq(result.error, FE.QUALITY_CAP)
	_assert_unchanged(items)
	assert_true(WeaponFusion.fuse(inventory, items, Grade.LEGENDARY).is_ok(), "con el tope siguiente, sí")


func test_every_grade_step_requires_exactly_three() -> void:
	for grade in [Grade.COMMON, Grade.UNCOMMON, Grade.RARE, Grade.EPIC, Grade.LEGENDARY]:
		inventory = WeaponInventory.new()
		assert_false(WeaponFusion.fuse(inventory, _give(knight, grade, 2)).is_ok(), "2 no bastan en grado %d" % grade)
		inventory = WeaponInventory.new()
		var result := WeaponFusion.fuse(inventory, _give(knight, grade, 3))
		assert_true(result.is_ok(), "3 bastan en grado %d" % grade)
		assert_eq(result.weapon.quality, grade + 1)


func test_insufficient_quantity_fails_without_changes() -> void:
	var items := _give(knight, Grade.COMMON, 2)
	var before := inventory.get_all()
	var result := WeaponFusion.fuse(inventory, items)
	assert_eq(result.error, FE.WRONG_COUNT)
	assert_eq(result.weapon, null)
	_assert_unchanged(before)


func test_more_than_three_is_rejected() -> void:
	var items := _give(knight, Grade.COMMON, 4)
	var before := inventory.get_all()
	assert_eq(WeaponFusion.fuse(inventory, items).error, FE.WRONG_COUNT)
	_assert_unchanged(before)


func test_same_family_different_variant_cannot_fuse() -> void:
	var items := _give(knight, Grade.COMMON, 2)
	items.append_array(_give(dark_knight, Grade.COMMON, 1))
	var before := inventory.get_all()
	assert_eq(knight.family_id, dark_knight.family_id, "precondición: misma familia")
	assert_eq(WeaponFusion.fuse(inventory, items).error, FE.DIFFERENT_VARIANT)
	_assert_unchanged(before)


func test_different_grades_cannot_fuse() -> void:
	var items := _give(knight, Grade.COMMON, 2)
	items.append_array(_give(knight, Grade.UNCOMMON, 1))
	var before := inventory.get_all()
	assert_eq(WeaponFusion.fuse(inventory, items).error, FE.DIFFERENT_QUALITY)
	_assert_unchanged(before)


func test_mythic_cannot_fuse() -> void:
	var items := _give(knight, Grade.MYTHIC, 3)
	var before := inventory.get_all()
	assert_eq(WeaponFusion.fuse(inventory, items).error, FE.MAX_QUALITY)
	_assert_unchanged(before)


func test_same_instance_three_times_is_rejected() -> void:
	var single := _give(knight, Grade.COMMON, 1)[0]
	var before := inventory.get_all()
	assert_eq(WeaponFusion.fuse(inventory, [single, single, single]).error, FE.DUPLICATE_ITEM)
	_assert_unchanged(before)


func test_weapon_outside_inventory_is_rejected_atomically() -> void:
	var items := _give(knight, Grade.COMMON, 2)
	items.append(WeaponInstance.create(knight, Grade.COMMON))  # no está en el inventario
	var before := inventory.get_all()
	assert_eq(WeaponFusion.fuse(inventory, items).error, FE.NOT_IN_INVENTORY)
	_assert_unchanged(before)


func test_null_item_is_rejected() -> void:
	var items: Array = _give(knight, Grade.COMMON, 2)
	items.append(null)
	var before := inventory.get_all()
	assert_eq(WeaponFusion.fuse(inventory, items).error, FE.INVALID_ITEM)
	_assert_unchanged(before)


func test_transaction_rolls_back_on_failure() -> void:
	var items := _give(knight, Grade.COMMON, 3)
	var before := inventory.get_all()
	# Simula un fallo a mitad: el segundo elemento a quitar ya no existe.
	var ok := inventory.apply_transaction([items[0], WeaponInstance.create(knight)], [WeaponInstance.create(knight, Grade.UNCOMMON)])
	assert_false(ok)
	_assert_unchanged(before)


func test_unrelated_weapons_are_untouched() -> void:
	var others := _give(dark_knight, Grade.COMMON, 2)
	var items := _give(knight, Grade.COMMON, 3)
	assert_true(WeaponFusion.fuse(inventory, items).is_ok())
	for weapon in others:
		assert_true(inventory.has(weapon))
	assert_eq(inventory.size(), 3)


func test_result_keeps_highest_level() -> void:
	var items := _give(knight, Grade.COMMON, 2, 1)
	items.append_array(_give(knight, Grade.COMMON, 1, 7))
	var result := WeaponFusion.fuse(inventory, items)
	assert_true(result.is_ok())
	assert_eq(result.weapon.level, 7)


func test_81_commons_become_one_legendary() -> void:
	_give(knight, Grade.COMMON, 243)
	var safety := 0
	var groups := WeaponFusion.find_fusable_groups(inventory)
	while not groups.is_empty() and safety < 200:
		assert_true(WeaponFusion.fuse(inventory, groups[0]).is_ok())
		groups = WeaponFusion.find_fusable_groups(inventory)
		safety += 1
	assert_eq(inventory.size(), 1, "3^5 = 243 comunes → 1 mítica")
	assert_eq(inventory.get_all()[0].quality, Grade.MYTHIC)


func test_find_fusable_groups_respects_variant_and_grade() -> void:
	_give(knight, Grade.COMMON, 4)
	_give(knight, Grade.RARE, 2)
	_give(dark_knight, Grade.COMMON, 3)
	var groups := WeaponFusion.find_fusable_groups(inventory)
	assert_eq(groups.size(), 2, "1 grupo de knight común + 1 de dark knight común")
	for group in groups:
		assert_eq(WeaponFusion.validate(group, inventory), FE.OK)
