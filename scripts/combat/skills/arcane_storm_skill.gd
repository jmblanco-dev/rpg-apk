class_name ArcaneStormSkill
extends WeaponSkill
## Tormenta arcana (bastón, principal): marca el suelo bajo los enemigos
## cercanos y hace caer meteoros de Éter sobre ellos, uno tras otro. Al lanzarla,
## un círculo de runas gira bajo el héroe hasta que cae el último meteoro.

@export var cast_time: float = 0.4
@export var search_radius: float = 9.0
@export var meteors: int = 6
@export var blast_radius: float = 1.7
## Segundos de aviso del primer meteoro y separación entre los siguientes.
@export var first_delay: float = 0.45
@export var stagger: float = 0.14


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.targets = _pick_points(player)
	return action


## Bajo los enemigos más cercanos; si sobran meteoros, alrededor del héroe.
func _pick_points(player: Player) -> Array[Vector3]:
	var origin := player.global_position
	var enemies := player.combat.enemies_in_radius(origin, search_radius)
	enemies.sort_custom(func(a: Enemy, b: Enemy) -> bool: return TargetFinder.flat_distance(origin, a.global_position) < TargetFinder.flat_distance(origin, b.global_position))
	var points: Array[Vector3] = []
	for enemy in enemies:
		if points.size() >= meteors:
			break
		points.append(enemy.global_position)
	var i := 0
	while points.size() < meteors:
		var angle := TAU * i / meteors + 0.4
		points.append(origin + Vector3(sin(angle), 0.0, cos(angle)) * 3.2)
		i += 1
	return points


class Action extends SkillAction:
	var targets: Array[Vector3] = []
	var _cast := false

	func tick(delta: float) -> void:
		elapsed += delta
		var storm := skill as ArcaneStormSkill
		if not _cast and elapsed >= storm.cast_time * 0.5:
			_cast = true
			CombatFX.shockwave(player.global_position, Color(storm.color, 0.9), 2.5, 0.35)
			var last_fall := storm.first_delay + (targets.size() - 1) * storm.stagger
			var circle := JudgmentSealFX.spawn(player.global_position, 2.2, last_fall, storm.color, false, 2.4)
			if circle:
				circle.name = "StormCircle"
			CombatFX.burst(player.global_position + Vector3(0, 1.6, 0), storm.color * 1.5, 18, 5.0, 0.14, 0.5, 0.0, 180.0)
			for i in targets.size():
				DelayedBlast.spawn(player.combat, targets[i], storm.blast_radius, storm.first_delay + i * storm.stagger, storm.damage_multiplier, storm.knockback, storm.color)
		if elapsed >= storm.cast_time:
			finished = true
