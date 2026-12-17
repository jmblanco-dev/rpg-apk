extends "res://tests/test_case.gd"
## Tormenta arcana (v0.66.0): los meteoros caen sobre el grupo de enemigos, no en corro
## alrededor del héroe (ArcaneStormSkill.plan_storm).


func _all_within(points: Array, center: Vector3, radius: float) -> bool:
	for point: Vector3 in points:
		if TargetFinder.flat_distance(point, center) > radius:
			return false
	return true


func test_one_enemy_gets_every_meteor_around_it() -> void:
	var enemy := Vector3(6, 0, 0)
	var plan := ArcaneStormSkill.plan_storm(Vector3.ZERO, Vector3(0, 0, 1), [enemy] as Array[Vector3], 6)
	var points: Array = plan["points"]
	assert_eq(points.size(), 6, "caen todos los meteoros")
	assert_true((points[0] as Vector3).is_equal_approx(enemy), "el primero, justo sobre el enemigo")
	assert_true(_all_within(points, enemy, 2.0), "y el resto alrededor de él, no del héroe")
	assert_true(TargetFinder.flat_distance(plan["center"], enemy) < 0.01, "la zona está en el enemigo")


func test_picks_the_biggest_group() -> void:
	var lone := Vector3(-3, 0, 0)
	var group: Array[Vector3] = [Vector3(7, 0, 5), Vector3(8, 0, 6), Vector3(7.5, 0, 4)]
	var all: Array[Vector3] = [lone]
	all.append_array(group)
	var plan := ArcaneStormSkill.plan_storm(Vector3.ZERO, Vector3(0, 0, 1), all, 6)
	var center: Vector3 = plan["center"]
	assert_true(TargetFinder.flat_distance(center, Vector3(7.5, 0, 5)) < 0.5, "va al grupo de tres aunque el solitario esté más cerca (%s)" % center)
	var points: Array = plan["points"]
	for member in group:
		assert_true(points.slice(0, 3).has(Vector3(member.x, 0, member.z)), "un meteoro sobre cada miembro del grupo")
	assert_true(_all_within(points, center, float(plan["radius"]) + 0.01), "todos caen dentro de la zona marcada")


func test_same_size_groups_prefer_the_nearest() -> void:
	var near: Array[Vector3] = [Vector3(3, 0, 0), Vector3(3.5, 0, 1)]
	var far: Array[Vector3] = [Vector3(-9, 0, 0), Vector3(-9.5, 0, 1)]
	var all: Array[Vector3] = []
	all.append_array(far)
	all.append_array(near)
	var plan := ArcaneStormSkill.plan_storm(Vector3.ZERO, Vector3(0, 0, 1), all, 6)
	assert_true((plan["center"] as Vector3).x > 0.0, "a igualdad, el grupo más cercano")


func test_without_enemies_it_falls_in_front() -> void:
	var plan := ArcaneStormSkill.plan_storm(Vector3(1, 0, 1), Vector3(0, 0, 1), [] as Array[Vector3], 6)
	var center: Vector3 = plan["center"]
	assert_true(center.is_equal_approx(Vector3(1, 0, 1 + ArcaneStormSkill.FRONT_DISTANCE)), "delante del héroe (%s)" % center)
	assert_eq((plan["points"] as Array).size(), 6, "con todos sus meteoros")
	assert_true(_all_within(plan["points"], center, float(plan["radius"]) + 0.01), "agrupados en la zona")
