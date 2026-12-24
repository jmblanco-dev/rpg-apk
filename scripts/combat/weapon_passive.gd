class_name WeaponPassive
extends Resource
## Pasiva de un arma: una mecánica que premia un estilo de juego.
## Es un dato compartido (Resource): el estado de cada partida (cargas,
## contadores) vive en PlayerCombat (`passive_stacks`, `passive_timer`,
## `attack_count`). Para una pasiva nueva, hereda y sobrescribe los ganchos.

@export var display_name: String = ""
@export_multiline var description: String = ""


## Multiplicador del daño de los golpes del portador.
func damage_multiplier(_combat: PlayerCombat) -> float:
	return 1.0


## La parte de `damage_multiplier` que sale sólo de las estadísticas del portador, sin
## estado de combate (v1.0: la Guardia convierte defensa en daño). La ficha del héroe y
## GearAdvisor la cuentan: para ese portador, esas estadísticas también son ataque.
func stat_damage_multiplier(_stats: CharacterStats) -> float:
	return 1.0


## Multiplicador del daño contra un enemigo concreto (p. ej. según la distancia).
func damage_against(_combat: PlayerCombat, _enemy: Enemy) -> float:
	return 1.0


## Probabilidad de crítico extra contra `enemy` desde `from_position`.
func crit_bonus(_combat: PlayerCombat, _enemy: Enemy, _from_position: Vector3) -> float:
	return 0.0


## Probabilidad (0..1) de bloquear por completo un golpe desde `source_position`
## (sólo la Guardia del escudo).
func block_chance_against(_player: Player, _source_position: Vector3) -> float:
	return 0.0


## Tras resolver un ataque básico (con `hits` enemigos alcanzados).
func on_attack_resolved(_combat: PlayerCombat, _hits: int) -> void:
	pass


func on_dodge(_combat: PlayerCombat) -> void:
	pass


func tick(_combat: PlayerCombat, _delta: float) -> void:
	pass


## Cargas a mostrar en el HUD (0: nada que mostrar).
func get_display_stacks(_combat: PlayerCombat) -> int:
	return 0


func get_max_stacks() -> int:
	return 0
