class_name MomentumPassive
extends WeaponPassive
## Impulso (mandoble): cada ataque que alcanza a alguien suma una carga de
## daño. Se pierden al esquivar o tras unos segundos sin golpear.

@export var damage_per_stack: float = 0.08
@export var max_stacks: int = 5
## Segundos sin acertar antes de perder las cargas.
@export var decay_time: float = 2.5


func damage_multiplier(combat: PlayerCombat) -> float:
	return 1.0 + damage_per_stack * combat.passive_stacks


func on_attack_resolved(combat: PlayerCombat, hits: int) -> void:
	if hits <= 0:
		return
	combat.passive_stacks = mini(max_stacks, combat.passive_stacks + 1)
	combat.passive_timer = decay_time


func on_dodge(combat: PlayerCombat) -> void:
	combat.passive_stacks = 0


func tick(combat: PlayerCombat, delta: float) -> void:
	if combat.passive_stacks <= 0:
		return
	combat.passive_timer -= delta
	if combat.passive_timer <= 0.0:
		combat.passive_stacks = 0


func get_display_stacks(combat: PlayerCombat) -> int:
	return combat.passive_stacks


func get_max_stacks() -> int:
	return max_stacks
