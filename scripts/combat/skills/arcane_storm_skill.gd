class_name ArcaneStormSkill
extends WeaponSkill
## Tormenta arcana (bastón, principal): los meteoros de Éter caen sobre el grupo de
## enemigos más nutrido de alrededor, uno tras otro. Un círculo de runas marca la zona
## hasta que cae el último. (v0.66.0: antes, si había pocos enemigos, el resto de los
## meteoros caía en corro alrededor del héroe y parecía al azar.)

@export var cast_time: float = 0.4
@export var search_radius: float = 11.0
@export var meteors: int = 6
@export var blast_radius: float = 1.7
## Segundos de aviso del primer meteoro y separación entre los siguientes.
@export var first_delay: float = 0.45
@export var stagger: float = 0.14
## Enemigos a menos de esto de otro cuentan como el mismo grupo.
const CLUSTER_RADIUS := 3.5
## Sin enemigos: la tormenta cae a esta distancia delante del héroe.
const FRONT_DISTANCE := 4.0


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	var positions: Array[Vector3] = []
	for enemy in player.combat.enemies_in_radius(player.global_position, search_radius):
		positions.append(enemy.global_position)
	var aim := player.combat.get_aim_direction()
	if aim == Vector3.ZERO:
		aim = player.model.global_basis.z if player.model else Vector3.FORWARD
	var plan := plan_storm(player.global_position, aim, positions, meteors)
	action.targets = plan["points"]
	action.center = plan["center"]
	action.zone = plan["radius"]
	return action


## Dónde caen los meteoros (lógica pura, para los tests): {"center", "radius", "points"}.
## Elige el grupo con más enemigos (a igualdad, el más cercano), pone un meteoro sobre
## cada uno y reparte los que sobran en espiral por esa misma zona. Sin enemigos, la
## zona está delante del héroe.
static func plan_storm(origin: Vector3, aim: Vector3, enemies: Array[Vector3], count: int) -> Dictionary:
	var group: Array[Vector3] = []
	for candidate in enemies:
		var members: Array[Vector3] = []
		for other in enemies:
			if TargetFinder.flat_distance(candidate, other) <= CLUSTER_RADIUS:
				members.append(other)
		var better := members.size() > group.size()
		if members.size() == group.size() and not group.is_empty():
			better = TargetFinder.flat_distance(origin, _centroid(members)) < TargetFinder.flat_distance(origin, _centroid(group))
		if better:
			group = members
	var center: Vector3
	var spread := 1.6
	if group.is_empty():
		var forward := Vector3(aim.x, 0.0, aim.z)
		forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
		center = origin + forward * FRONT_DISTANCE
		spread = 2.0
	else:
		center = _centroid(group)
		for member in group:
			spread = maxf(spread, TargetFinder.flat_distance(center, member) + 0.6)
		group.sort_custom(func(a: Vector3, b: Vector3) -> bool: return TargetFinder.flat_distance(center, a) < TargetFinder.flat_distance(center, b))
	center.y = origin.y
	var points: Array[Vector3] = []
	for member in group:
		if points.size() >= count:
			break
		points.append(Vector3(member.x, origin.y, member.z))
	# El resto, en espiral (ángulo áureo) por la zona: tapa los huecos entre enemigos.
	var extra := count - points.size()
	for i in extra:
		var t := (i + 0.5) / float(maxi(extra, 1))
		var angle := i * 2.39996 + 0.3
		points.append(center + Vector3(sin(angle), 0.0, cos(angle)) * spread * sqrt(t))
	return {"center": center, "radius": spread, "points": points}


static func _centroid(points: Array[Vector3]) -> Vector3:
	var sum := Vector3.ZERO
	for point in points:
		sum += point
	return sum / maxf(1.0, points.size())


class Action extends SkillAction:
	var targets: Array[Vector3] = []
	var center := Vector3.ZERO
	var zone := 2.0
	var _cast := false

	func tick(delta: float) -> void:
		elapsed += delta
		var storm := skill as ArcaneStormSkill
		if not _cast and elapsed >= storm.cast_time * 0.5:
			_cast = true
			CombatFX.shockwave(player.global_position, Color(storm.color, 0.9), 2.5, 0.35)
			var last_fall := storm.first_delay + (targets.size() - 1) * storm.stagger
			# El círculo de runas marca dónde va a caer la tormenta.
			var circle := JudgmentSealFX.spawn(center, zone + storm.blast_radius * 0.5, last_fall, storm.color, false, 2.4)
			if circle:
				circle.name = "StormCircle"
			CombatFX.burst(player.global_position + Vector3(0, 1.6, 0), storm.color * 1.5, 18, 5.0, 0.14, 0.5, 0.0, 180.0)
			for i in targets.size():
				DelayedBlast.spawn(player.combat, targets[i], storm.blast_radius, storm.first_delay + i * storm.stagger, storm.damage_multiplier, storm.knockback, storm.color)
		if elapsed >= storm.cast_time:
			finished = true
