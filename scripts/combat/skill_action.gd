class_name SkillAction
extends RefCounted
## Una ejecución de una habilidad. PlayerSkill llama a tick() cada frame de
## física hasta que `finished` sea true. Mientras dura:
##   - si `locks_movement`, el jugador se mueve con `velocity` (y no con el joystick);
##   - si no, se mueve con el joystick a `move_multiplier` de su velocidad;
##   - el ataque automático y la esquiva quedan en pausa.

var player: Player
var skill: WeaponSkill
var finished: bool = false
var locks_movement: bool = true
var velocity: Vector3 = Vector3.ZERO
var move_multiplier: float = 1.0
var elapsed: float = 0.0
## Cuánto más dura la estela del arma mientras dura la habilidad (1 = normal).
var trail_boost: float = 1.0


func setup(owner_player: Player, owner_skill: WeaponSkill) -> SkillAction:
	player = owner_player
	skill = owner_skill
	return self


func tick(delta: float) -> void:
	elapsed += delta
	finished = true


## Interrumpida (muerte, cambio de arma): debe dejar al jugador en estado normal.
func cancel() -> void:
	finished = true


## Dirección de la habilidad: hacia el objetivo si lo hay, si no hacia donde mira.
func aim_direction() -> Vector3:
	var combat := player.combat
	if combat.has_valid_target():
		var to_target := combat.target.global_position - player.global_position
		to_target.y = 0.0
		if to_target.length_squared() > 0.0001:
			return to_target.normalized()
	var input := player.move_input
	if input.length_squared() > 0.01:
		return Vector3(input.x, 0, input.z).normalized()
	return player.facing
