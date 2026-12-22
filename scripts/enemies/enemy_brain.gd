class_name EnemyBrain
extends Node
## Base de la inteligencia artificial de un enemigo.
## Enemy llama a physics_tick() cada frame de física y usa la velocidad
## devuelta. Para un comportamiento nuevo, hereda de esta clase.

var enemy: Enemy


## Freno de ráfagas (v1.0, BossGuard): sólo los jefes grandes. null = sin freno.
var guard: BossGuard
## Vida máxima a partir de la cual un jefe lleva freno (los subjefes pequeños, como la
## Guardia de gel, caen en segundos de todas formas y el freno les cortaría el daño normal).
const GUARD_MIN_HEALTH := 1000


func setup(owner_enemy: Enemy) -> void:
	enemy = owner_enemy
	if enemy.data and enemy.data.rank == EnemyData.Rank.BOSS and enemy.data.max_health >= GUARD_MIN_HEALTH:
		guard = BossGuard.new(0.25)


## Daño que entra de verdad (Enemy.take_hit, tras la coraza).
func limit_damage(amount: int) -> int:
	if guard == null:
		return amount
	return guard.limit(amount, enemy.health.current, enemy.health.max_health, phase_floor())


## Vida (0–1) por debajo de la cual no puede bajar un golpe hasta cambiar de fase
## (-1 = ninguno). Por defecto, la mitad de la vida si el jefe tiene la fase genérica
## (BossPhase) y aún no ha entrado en ella. Sylvaryn lo sobrescribe con sus tres fases.
func phase_floor() -> float:
	var boss_phase := enemy.get_node_or_null(^"BossPhase") as BossPhase
	if boss_phase and not boss_phase.config.is_empty() and boss_phase.phase == 1:
		return BossPhase.RATIO
	return -1.0


## Devuelve la velocidad horizontal deseada.
func physics_tick(_delta: float) -> Vector3:
	return Vector3.ZERO


## El enemigo ha recibido daño (para aturdimientos, cambiar de estado…).
func on_hit() -> void:
	pass


## Aturdimiento: devuelve true si se aplicó (p. ej. no en mitad de un salto).
func stun(_duration: float) -> bool:
	return false


func on_death() -> void:
	pass


## Ventana de castigo: recuperándose de un ataque o aturdido. Los golpes que recibe
## así cuentan "con ventaja" (número amarillo y algo más de daño, PlayerCombat).
func is_exposed() -> bool:
	return false


## Si es false, Enemy no aplica retroceso (p. ej. durante un salto).
func accepts_knockback() -> bool:
	return true


func find_player() -> Player:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.health.is_dead:
		return null
	return player
