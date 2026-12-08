class_name SquashSpring
extends RefCounted
## Muelle amortiguado para deformaciones "gelatina" (squash & stretch) y
## balanceos. Los animadores procedurales le dan golpes (kick/impulse) y en cada
## frame suman `tick()` a su pose: la deformación rebota y se asienta sola.
##   var spring := SquashSpring.new()
##   spring.kick(Vector3(0.3, -0.3, 0.3))        # aplastamiento instantáneo
##   rig.scale = base_scale + spring.tick(delta)

## Rigidez: más alta = rebote más rápido.
var stiffness: float = 260.0
## Amortiguación: más baja = más oscilaciones antes de asentarse.
var damping: float = 12.0
var offset := Vector3.ZERO
var velocity := Vector3.ZERO

const _STEP := 1.0 / 120.0


func _init(stiffness_: float = 260.0, damping_: float = 12.0) -> void:
	stiffness = stiffness_
	damping = damping_


## Desplaza la pose de golpe (p. ej. aplastar al recibir un impacto).
func kick(amount: Vector3) -> void:
	offset += amount


## Empuja la velocidad (el desplazamiento crece y luego vuelve).
func impulse(amount: Vector3) -> void:
	velocity += amount


func reset() -> void:
	offset = Vector3.ZERO
	velocity = Vector3.ZERO


## Avanza la simulación (en subpasos fijos, estable aunque baje el FPS).
func tick(delta: float) -> Vector3:
	var remaining := minf(delta, 0.1)
	while remaining > 0.0:
		var step := minf(remaining, _STEP)
		var acceleration := -stiffness * offset - damping * velocity
		velocity += acceleration * step
		offset += velocity * step
		remaining -= step
	return offset
