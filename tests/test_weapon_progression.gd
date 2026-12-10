extends "res://tests/test_case.gd"
## Nivel de arma: mejora estadísticas, nunca la calidad.

const Grade := WeaponQuality.Grade

var knight: WeaponData


func before_each() -> void:
	knight = load("res://resources/weapons/knight_sword.tres")


func test_level_up_increases_damage_but_not_quality() -> void:
	var weapon := WeaponInstance.create(knight, Grade.RARE)
	var damage_before := weapon.get_damage()
	assert_true(WeaponUpgrade.apply_level_up(weapon))
	assert_eq(weapon.level, 2)
	assert_eq(weapon.quality, Grade.RARE, "subir de nivel no cambia la calidad")
	assert_true(weapon.get_damage() > damage_before)


func test_quality_multiplies_damage() -> void:
	var common := WeaponInstance.create(knight, Grade.COMMON)
	var legendary := WeaponInstance.create(knight, Grade.LEGENDARY)
	assert_eq(common.get_damage(), knight.base_damage)
	assert_true(legendary.get_damage() > common.get_damage())
	assert_eq(legendary.get_damage(), roundi(knight.base_damage * 1.4), "+10 % por grado")


func test_upgrade_cost_grows_with_level() -> void:
	var weapon := WeaponInstance.create(knight)
	var first := WeaponUpgrade.get_upgrade_cost(weapon)
	WeaponUpgrade.apply_level_up(weapon)
	var second := WeaponUpgrade.get_upgrade_cost(weapon)
	assert_eq(first.gold, knight.base_upgrade_gold)
	assert_true(second.gold > first.gold)
	assert_true(second.material_amount > first.material_amount)


func test_cannot_exceed_max_level() -> void:
	var weapon := WeaponInstance.create(knight, Grade.COMMON, knight.max_level)
	assert_false(WeaponUpgrade.can_level_up(weapon))
	assert_eq(WeaponUpgrade.get_upgrade_cost(weapon), null)
	assert_false(WeaponUpgrade.apply_level_up(weapon))
	assert_eq(weapon.level, knight.max_level)


func test_quality_names_cover_six_grades() -> void:
	assert_eq(Grade.size(), 6)
	assert_eq(WeaponQuality.display_name(Grade.MYTHIC), "Mítica")
	assert_eq([0, 1, 2, 3, 4, 5].map(func(g: int) -> int: return WeaponQuality.tuning_slots(g)), [0, 1, 2, 2, 3, 3], "huecos de afinación por calidad")
	assert_eq(WeaponQuality.display_name(Grade.COMMON), "Común")
	assert_eq(WeaponQuality.display_name(Grade.LEGENDARY), "Legendaria")
	assert_eq(WeaponQuality.FUSION_COST, 3)
