class_name BossGuard
extends RefCounted
## Freno de ráfagas para jefes (v1.0). Sin él, la Tormenta arcana del bastón (seis
## meteoros de ×2,2 en menos de un segundo) quitaba al Draco la mitad de la vida y se
## saltaba sus fases: moría antes de enseñar el vuelo o la Penumbra.
##
## Dos reglas, aplicadas en Enemy.take_hit a través de EnemyBrain.limit_damage:
##   1. Ráfaga: un cubo que se vacía solo. Lo que entra por encima de `burst_ratio` de la
##      vida máxima en `window` segundos sólo cuenta en un `overflow` (no se pierde del
##      todo: la ulti sigue siendo el mejor golpe, pero no borra al jefe).
##   2. Umbral de fase: un golpe no baja la vida por debajo del siguiente umbral
##      (`floor_ratio`) hasta que la fase nueva ha empezado. El que lo cruza se queda en él.
## El daño normal de un héroe a su nivel (~3–4 % por segundo) nunca toca el cubo.

## Vida máxima que puede entrar entera en `window` segundos.
var burst_ratio := 0.1
var window := 1.5
## Parte que cuenta del daño que desborda el cubo.
var overflow := 0.25

var _recent := 0.0


func _init(ratio: float = 0.1, seconds: float = 1.5, rest: float = 0.25) -> void:
	burst_ratio = ratio
	window = seconds
	overflow = rest


## Vacía el cubo con el tiempo (llamar desde physics_tick).
func tick(delta: float, max_health: int) -> void:
	_recent = maxf(0.0, _recent - max_health * burst_ratio * delta / window)


## Daño que entra de verdad. `floor_ratio`: vida (0–1) por debajo de la cual no puede bajar
## este golpe (-1 = sin umbral).
func limit(amount: int, current: int, max_health: int, floor_ratio: float = -1.0) -> int:
	if amount <= 0:
		return amount
	var room := maxf(0.0, max_health * burst_ratio - _recent)
	var taken := minf(float(amount), room) + maxf(0.0, amount - room) * overflow
	var result := maxi(1, roundi(taken))
	if floor_ratio >= 0.0:
		# Hacia abajo: quedarse justo en el umbral ya cuenta como cruzarlo (ratio <= umbral).
		var floor_health := floori(max_health * floor_ratio)
		if current > floor_health:
			result = mini(result, current - floor_health)
	_recent += result
	return result
