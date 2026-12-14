class_name AuraSkill
extends WeaponSkill
## Habilidad de datos: unos segundos de daño continuo alrededor del héroe, que
## se puede mover (tormenta de cuchillas, bastión). Puede curar en cada pulso y
## dar un efecto temporal mientras dura.

@export var duration: float = 3.0
@export var tick_interval: float = 0.25
@export var radius: float = 3.0
@export_range(0.0, 1.0) var move_multiplier: float = 0.7
@export var elemental: bool = false
## Fracción de la vida máxima que cura en cada pulso.
@export var heal_per_tick: float = 0.0
@export var buff_modifiers: Array[StatModifier] = []
@export var fx_color: Color = Color(0.7, 0.5, 1.0)


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.locks_movement = false
	action.move_multiplier = move_multiplier
	if not buff_modifiers.is_empty():
		player.add_buff(id if id != &"" else &"aura", buff_modifiers, duration)
	return action


class Action extends SkillAction:
	var _tick_left := 0.0
	var _ring: MeshInstance3D

	func _init() -> void:
		trail_boost = 2.2

	func tick(delta: float) -> void:
		var aura := skill as AuraSkill
		if _ring == null:
			_ring = CombatFX.create_ground_marker(aura.radius, Color(aura.fx_color, 0.7))
			_ring.set_instance_shader_parameter(&"fill", 0.25)
			player.add_child(_ring)
			_ring.position.y = 0.06
		elapsed += delta
		_ring.rotation.y += delta * 3.0
		_tick_left -= delta
		if _tick_left <= 0.0:
			_tick_left = aura.tick_interval
			var origin := player.global_position
			var kind := CharacterStats.DamageKind.ELEMENTAL if aura.elemental else -1
			if aura.damage_multiplier > 0.0:
				for enemy in player.combat.enemies_in_radius(origin, aura.radius):
					player.combat.deal_damage(enemy, aura.damage_multiplier, aura.knockback, origin, kind, true)
			if aura.heal_per_tick > 0.0:
				player.health.heal(maxi(1, roundi(player.health.max_health * aura.heal_per_tick)))
			CombatFX.burst(origin + Vector3(0, 0.6, 0), aura.fx_color * 1.3, 6, 3.6, 0.12, 0.3, 0.0, 180.0)
		if elapsed >= aura.duration:
			finished = true
			_end()

	func cancel() -> void:
		super.cancel()
		_end()

	func _end() -> void:
		if _ring and is_instance_valid(_ring):
			_ring.queue_free()
		_ring = null
