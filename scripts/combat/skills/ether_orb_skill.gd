class_name EtherOrbSkill
extends WeaponSkill
## Esfera de Éter (bastón): gasta energía y lanza un orbe lento que atraviesa
## a los enemigos dañando periódicamente a todo lo que toca. El orbe (y sus
## fragmentos) llevan contorno, anillos que giran y estela (EtherOrbFX).

@export var cast_time: float = 0.25
@export var orb: ProjectileData
@export_group("División")
## Orbes pequeños en los que se divide al terminar (variante «Éter fragmentado»). 0 = no se divide.
@export var split_count: int = 0
## Abanico en el que salen, centrado en la dirección del orbe.
@export var split_spread_degrees: float = 100.0
@export var split_multiplier: float = 0.55
## Tamaño y alcance de los fragmentos respecto al orbe.
@export var split_scale: float = 0.6

var _split_orb: ProjectileData


## Datos de los fragmentos: el orbe, más pequeño y de menos alcance.
func get_split_orb() -> ProjectileData:
	if _split_orb == null and orb:
		_split_orb = orb.duplicate() as ProjectileData
		_split_orb.size = orb.size * split_scale
		_split_orb.hit_radius = orb.hit_radius * split_scale
		_split_orb.max_distance = orb.max_distance * split_scale
	return _split_orb


## Lanza los fragmentos desde donde terminó el orbe.
func split(at: Vector3, heading: Vector3, combat: PlayerCombat) -> void:
	if split_count <= 0 or not is_instance_valid(combat):
		return
	var data := get_split_orb()
	for i in split_count:
		var t := 0.5 if split_count == 1 else float(i) / float(split_count - 1)
		var angle := deg_to_rad(lerpf(-split_spread_degrees * 0.5, split_spread_degrees * 0.5, t))
		var aim := heading.rotated(Vector3.UP, angle)
		EtherOrbFX.attach(MagicProjectile.launch(combat, data, at, aim, split_multiplier, knockback * 0.5, CharacterStats.DamageKind.ELEMENTAL, false), data.color)
	CombatFX.burst(at + Vector3(0, 1.0, 0), color * 1.5, 16, 4.0, 0.14, 0.4, 0.0, 180.0)


func start(player: Player) -> SkillAction:
	var action := Action.new()
	action.setup(player, self)
	action.direction = action.aim_direction()
	return action


class Action extends SkillAction:
	var direction: Vector3
	var _cast := false

	func tick(delta: float) -> void:
		elapsed += delta
		var ether := skill as EtherOrbSkill
		player.facing = direction
		if not _cast and elapsed >= ether.cast_time * 0.6:
			_cast = true
			var origin := player.global_position + direction * 0.6
			var projectile := MagicProjectile.launch(player.combat, ether.orb, origin, direction, ether.damage_multiplier, ether.knockback, CharacterStats.DamageKind.ELEMENTAL)
			EtherOrbFX.attach(projectile, ether.orb.color)
			if projectile and ether.split_count > 0:
				projectile.ended.connect(ether.split.bind(player.combat))
			CombatFX.burst(origin + Vector3(0, 1.0, 0), ether.color * 1.4, 14, 4.0, 0.14, 0.4, 0.0, 180.0)
		if elapsed >= ether.cast_time:
			finished = true
