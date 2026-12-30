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


# --- Rodear lo sólido (v1.0, Detour) -----------------------------------------------

## El rodeo en curso, si lo hay.
var detour := Detour.new()
var _detour_frame := 0
## El héroe en lo alto de una loma no se alcanza: las lomas son sitios tranquilos (Ground).
const DETOUR_STEP := 0.4


## Velocidad para andar hacia `goal` queriendo ir con `velocity`: la misma, salvo que algo
## sólido del decorado le corte el paso; entonces, a lo largo de ello (Detour). Sólo para
## andar: las embestidas, los saltos y lo que va en línea recta a propósito no pasan por
## aquí. `goal` = Vector3.INF si no va a un punto (retirarse, rondar).
func steer(velocity: Vector3, goal: Vector3, delta: float) -> Vector3:
	var speed := velocity.length()
	if speed < 0.05:
		return velocity
	# Tras un rato sin andar (atacó, lo aturdieron), lo de antes ya no vale.
	var frame := Engine.get_physics_frames()
	if frame - _detour_frame > 30:
		detour.reset()
	_detour_frame = frame
	var here := enemy.global_position
	var to_point := goal != Vector3.INF
	if to_point and Ground.height_at(goal) > Ground.height_at(here) + DETOUR_STEP:
		detour.reset()
		return velocity
	var distance := TargetFinder.flat_distance(here, goal) if to_point else 0.0
	return detour.steer(velocity / speed, enemy.world_contacts, distance, delta, enemy.get_instance_id() % 2 == 0, _open_side) * speed


## Alturas a las que se mira si hay paso (lo bajo, como una columna caída, también corta).
const DETOUR_LOOK := 0.5
## Hasta dónde busca un hueco a cada lado, en metros a lo largo del estorbo.
const DETOUR_REACH: Array[float] = [1.5, 3.0, 4.5, 6.0]

## Por qué lado hay paso más cerca: el primer punto, a lo largo del estorbo, desde el que se
## puede seguir de frente (el final de una roca, la puerta de un muro). A igual distancia,
## `liked`. Si no se ve hueco a ningún lado, también `liked`. Sólo se mira al empezar a
## bordear: unos pocos rayos, no cada paso.
func _open_side(normal: Vector3, liked: int) -> int:
	var tangent := normal.cross(Vector3.UP)
	var from := enemy.global_position + Vector3(0, DETOUR_LOOK, 0)
	for reach in DETOUR_REACH:
		for side: int in [liked, -liked]:
			var beside := from + tangent * side * reach
			if WorldQuery.hit_point(enemy, from, beside) == null and WorldQuery.hit_point(enemy, beside, beside - normal * (enemy.get_radius() + 1.6)) == null:
				return side
	return liked


## Fotogramas de física que un enemigo sigue buscando al héroe después de perderlo de nivel
## (3 s): el que le pisaba los talones en una escalinata no se rinde por un peldaño.
const LEVEL_GRACE := 180
var _level_frame := -100000
var _gave_up := false


## El héroe, si está vivo y en el mismo nivel (v1.0.2, Ground.same_level). Si ha subido por
## una escala o está en otra altura, no existe para este enemigo: pasados 3 s se rinde, y si
## no es un jefe se cura (no sirve para ir a golpes sueltos desde un refugio).
func find_player() -> Player:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.health.is_dead:
		return null
	var frame := Engine.get_physics_frames()
	if Ground.linked(enemy.global_position, player.global_position):
		_level_frame = frame
		_gave_up = false
		return player
	if frame - _level_frame <= LEVEL_GRACE:
		return player
	if not _gave_up:
		_gave_up = true
		if enemy.data and enemy.data.rank == EnemyData.Rank.NORMAL and enemy.is_alive() and enemy.health.current < enemy.health.max_health:
			enemy.health.heal(enemy.health.max_health)
			CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.4, 0), "Se recupera", Color(0.6, 1.0, 0.6))
	return null
