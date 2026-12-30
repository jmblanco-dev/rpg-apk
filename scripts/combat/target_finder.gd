class_name TargetFinder
extends RefCounted
## Búsqueda de objetivos en el plano XZ (la arena es plana).


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Enemigo vivo más cercano a `origin` dentro de `max_range`, o null.
static func find_nearest(origin: Vector3, candidates: Array, max_range: float) -> Enemy:
	var best: Enemy = null
	var best_distance := max_range
	for node in candidates:
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive() or not Ground.same_level(origin, enemy.global_position):
			continue
		var distance := flat_distance(origin, enemy.global_position)
		if distance <= best_distance:
			best = enemy
			best_distance = distance
	return best
