class_name OverloadPassive
extends WeaponPassive
## Sobrecarga (bastón): cada N ataques libera una nova elemental alrededor
## del portador.

@export var every: int = 4
@export var nova_radius: float = 3.5
## Daño de la nova respecto al daño del arma (daño elemental).
@export var nova_damage: float = 1.2
@export var nova_knockback: float = 7.0
@export var color: Color = Color(0.55, 0.8, 1.0)


func on_attack_resolved(combat: PlayerCombat, _hits: int) -> void:
	if combat.attack_count % every != 0:
		return
	var player := combat.get_player()
	var origin := player.global_position
	CombatFX.shockwave(origin, Color(color, 0.95), nova_radius, 0.35)
	CombatFX.burst(origin + Vector3(0, 0.5, 0), color * 1.5, 22, 7.0, 0.14, 0.45, 0.0, 10.0)
	CombatFX.shake(0.25)
	for enemy in combat.enemies_in_radius(origin, nova_radius):
		combat.deal_damage(enemy, nova_damage, nova_knockback, origin, CharacterStats.DamageKind.ELEMENTAL)


func get_display_stacks(combat: PlayerCombat) -> int:
	return combat.attack_count % every


func get_max_stacks() -> int:
	return every - 1
