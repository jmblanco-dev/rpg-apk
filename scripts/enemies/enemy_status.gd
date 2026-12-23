class_name EnemyStatus
extends Node
## Estados que las sendas del héroe dejan en un enemigo (docs/TALENTS.md §2). Hay cuatro y
## cada uno hace una sola cosa, para que se lean en un móvil:
##   - Quemadura: daño cada medio segundo. No acumula: se renueva y se queda la más fuerte.
##   - Escarcha: frena por carga; con la tercera, congela (un aturdimiento) y el enemigo no
##     se puede volver a congelar durante unos segundos, para que no se le pueda tener
##     parado siempre. En esa pausa se le sigue frenando, hasta una carga menos que el tope.
##   - Veneno: daño cada medio segundo por carga; cada carga nueva renueva la duración.
##   - Brecha: recibe más daño de los golpes del héroe por carga.
## Los jefes los resisten a medias (BOSS_RESIST): la mitad de daño en el tiempo, de freno y
## de Brecha, y el doble de pausa entre congelaciones por cargas. El nodo se crea la primera vez que hace
## falta (`EnemyStatus.of`): un enemigo sin estados no tiene nada.

enum Kind { BURN, CHILL, POISON, BREACH }

const KINDS := [Kind.BURN, Kind.CHILL, Kind.POISON, Kind.BREACH]
const NAMES := {Kind.BURN: "Quemadura", Kind.CHILL: "Escarcha", Kind.POISON: "Veneno", Kind.BREACH: "Brecha"}
const COLORS := {
	Kind.BURN: Color(1.0, 0.52, 0.18),
	Kind.CHILL: Color(0.55, 0.88, 1.0),
	Kind.POISON: Color(0.6, 0.95, 0.3),
	Kind.BREACH: Color(1.0, 0.86, 0.4),
}
const MAX_STACKS := {Kind.BURN: 1, Kind.CHILL: 3, Kind.POISON: 5, Kind.BREACH: 3}
const DURATION := {Kind.BURN: 4.0, Kind.CHILL: 4.0, Kind.POISON: 5.0, Kind.BREACH: 5.0}
const TICK := 0.5
## Fracción de velocidad que quita cada carga de Escarcha.
const CHILL_SLOW := 0.12
const FREEZE_TIME := 1.5
## Segundos sin poder congelarse otra vez tras descongelarse (sí se le puede frenar).
const FREEZE_IMMUNITY := 5.0
## Daño extra que recibe por carga de Brecha.
const BREACH_BONUS := 0.08
const BOSS_RESIST := 0.5
## Parte del tiempo de hielo que dura de verdad en un jefe.
const BOSS_FREEZE := 0.6

## Cambió algún estado (para lo que lo dibuja).
signal changed

var enemy: Enemy
var _stacks: Array[int] = [0, 0, 0, 0]
var _left: Array[float] = [0.0, 0.0, 0.0, 0.0]
## Daño por segundo: de la Quemadura entera y del Veneno por carga.
var _dps: Array[float] = [0.0, 0.0, 0.0, 0.0]
## Fracciones de daño que aún no llegan a un punto.
var _carry: Array[float] = [0.0, 0.0, 0.0, 0.0]
## Segundos desde la última carga de cada estado (para las reglas que no quieren que un
## golpe múltiple dé varias cargas de golpe: SendaRules).
var _since: Array[float] = [99.0, 99.0, 99.0, 99.0]
var _tick_left := TICK
var _immune_left := 0.0
var _frozen_left := 0.0


## Los estados de un enemigo (crea el nodo si no lo tenía). null si no vale (muerto, libre).
static func of(target: Enemy) -> EnemyStatus:
	if not is_instance_valid(target) or not target.is_alive():
		return null
	if target.status == null:
		var node := EnemyStatus.new()
		node.name = "Status"
		node.enemy = target
		target.status = node
		target.add_child(node)
	return target.status


## Los estados si ya los tiene (no crea nada): para leer sin coste.
static func peek(target: Enemy) -> EnemyStatus:
	return target.status if is_instance_valid(target) else null


## Pone `stacks` cargas de un estado. `dps`: daño por segundo (Quemadura entera, Veneno por
## carga); no hace falta en los otros. Devuelve true si el estado quedó puesto.
func apply(kind: Kind, stacks: int = 1, dps: float = 0.0) -> bool:
	if enemy == null or not enemy.is_alive() or enemy.dormant or stacks <= 0:
		return false
	if kind == Kind.CHILL and _frozen_left > 0.0:
		return false
	var before := _stacks[kind]
	# En la pausa tras un hielo la Escarcha frena pero no congela: se queda a una carga.
	var top: int = MAX_STACKS[kind] - (1 if kind == Kind.CHILL and _immune_left > 0.0 else 0)
	_stacks[kind] = mini(top, before + stacks)
	_left[kind] = DURATION[kind]
	_dps[kind] = maxf(_dps[kind], dps)
	_since[kind] = 0.0
	if before == 0:
		CombatFX.burst(_center(), COLORS[kind] * 1.3, 7, 2.6, 0.1, 0.4, -2.0, 120.0)
	if kind == Kind.CHILL and _stacks[kind] >= MAX_STACKS[kind]:
		freeze(FREEZE_TIME)
	changed.emit()
	return true


## Segundos desde que ganó la última carga de ese estado.
func since(kind: Kind) -> float:
	return _since[kind]


## Congela al enemigo `time` segundos: un aturdimiento con su corona de hielo. Gasta las
## cargas de Escarcha y, al acabar, las cargas no le vuelven a congelar durante
## FREEZE_IMMUNITY segundos. `forced`: lo congela una habilidad (Nova de escarcha, Flecha
## helada y sus formas), que no mira esa pausa: una habilidad que dice que congela, congela
## siempre que la IA del enemigo admita el aturdimiento. Devuelve true si quedó congelado.
func freeze(time: float, forced: bool = false) -> bool:
	if enemy == null or not enemy.is_alive() or enemy.dormant or (_immune_left > 0.0 and not forced):
		return false
	_clear(Kind.CHILL)
	# Sin rebaja propia para los jefes: su IA ya acorta los aturdimientos (Sylvaryn, la
	# mitad). Lo que sí resisten es volver a enfriarse (el doble de pausa).
	enemy.stun(time, "¡Congelado!")
	# Si su IA no admite el aturdimiento ahora (un salto, un jefe cambiando de fase), no se
	# congela, pero tampoco se queda con las cargas: vuelve a empezar tras media pausa.
	if not enemy.is_stunned():
		_immune_left = FREEZE_IMMUNITY * 0.5
		changed.emit()
		return false
	# Un jefe sale antes del aturdimiento (su IA lo acorta a 0,5–0,6): el hielo dura eso.
	_frozen_left = maxf(_frozen_left, time * (BOSS_FREEZE if _resist() < 1.0 else 1.0))
	StatusFX.freeze(enemy, _frozen_left)
	changed.emit()
	return true


func stacks(kind: Kind) -> int:
	return _stacks[kind]


func has(kind: Kind) -> bool:
	return _stacks[kind] > 0


func time_left(kind: Kind) -> float:
	return _left[kind]


func is_frozen() -> bool:
	return _frozen_left > 0.0


func any() -> bool:
	return _stacks[Kind.BURN] > 0 or _stacks[Kind.CHILL] > 0 or _stacks[Kind.POISON] > 0 or _stacks[Kind.BREACH] > 0 or _frozen_left > 0.0


## Multiplicador del daño que recibe de un golpe del héroe (Brecha).
func damage_taken_multiplier() -> float:
	return 1.0 + BREACH_BONUS * _stacks[Kind.BREACH] * _resist()


## Multiplicador de su velocidad (Escarcha).
func speed_multiplier() -> float:
	return 1.0 - CHILL_SLOW * _stacks[Kind.CHILL] * _resist()


## Quita las cargas de un estado y las devuelve (para lo que las consume).
func consume(kind: Kind) -> int:
	var had := _stacks[kind]
	_clear(kind)
	if had > 0:
		changed.emit()
	return had


func clear_all() -> void:
	for kind: int in KINDS:
		_clear(kind)
	_frozen_left = 0.0
	changed.emit()


func _physics_process(delta: float) -> void:
	if enemy == null or not enemy.is_alive():
		return
	_immune_left = maxf(0.0, _immune_left - delta)
	for kind: int in KINDS:
		_since[kind] += delta
	if _frozen_left > 0.0:
		_frozen_left = maxf(0.0, _frozen_left - delta)
		if _frozen_left <= 0.0:
			# Los jefes tardan el doble en poder volver a enfriarse.
			_immune_left = FREEZE_IMMUNITY / _resist()
			changed.emit()
	var ended := false
	for kind: int in KINDS:
		if _stacks[kind] <= 0:
			continue
		_left[kind] -= delta
		if _left[kind] <= 0.0:
			_clear(kind)
			ended = true
	if ended:
		changed.emit()
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += TICK
		_tick_damage(Kind.BURN, _dps[Kind.BURN])
		_tick_damage(Kind.POISON, _dps[Kind.POISON] * _stacks[Kind.POISON])


func _tick_damage(kind: Kind, dps: float) -> void:
	if _stacks[kind] <= 0 or dps <= 0.0 or not enemy.is_alive():
		return
	_carry[kind] += dps * TICK * _resist()
	var amount := floori(_carry[kind])
	if amount <= 0:
		return
	_carry[kind] -= amount
	enemy.take_status_damage(amount, COLORS[kind])


func _clear(kind: int) -> void:
	_stacks[kind] = 0
	_left[kind] = 0.0
	_dps[kind] = 0.0
	_carry[kind] = 0.0


func _resist() -> float:
	return BOSS_RESIST if enemy.data and enemy.data.rank == EnemyData.Rank.BOSS else 1.0


func _center() -> Vector3:
	return enemy.global_position + Vector3(0, enemy.get_bar_height() * 0.55, 0)
