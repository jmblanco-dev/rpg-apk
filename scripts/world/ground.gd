class_name Ground
extends RefCounted
## Alto del suelo (v0.85.0). Hasta ahora todo vivía en el plano y = 0; ahora hay lomas,
## cornisas y gradas (Terrace) a las que se sube andando por escaleras y de las que se baja
## por toboganes. Las registra el constructor del lugar y main.gd las borra al cargar cada
## escena (`reset`): sólo hay una escena de juego a la vez.
##
## El héroe y los enemigos ponen su y con `height_at`. Los bordes de cada loma tienen
## colisión (no se salta al vacío); las escaleras y toboganes son los huecos. Capas:
##   ENEMY_BARRIER (6): al pie de cada rampa. La pisan los enemigos, no el héroe: las
##     lomas son sitios tranquilos y el combate sigue en el suelo.
## El tobogán no se sube: empuja al héroe hacia abajo más deprisa de lo que anda.

const ENEMY_BARRIER_LAYER := 6
## Velocidad de bajada por el tobogán (m/s) y lo que aún deja girar el joystick.
const SLIDE_SPEED := 7.5
const SLIDE_STEER := 2.0

static var _terraces: Array[Terrace] = []


static func reset() -> void:
	_terraces.clear()


static func add(terrace: Terrace) -> void:
	_terraces.append(terrace)


static func terraces() -> Array[Terrace]:
	return _terraces


static func height_at(point: Vector3) -> float:
	if _terraces.is_empty():
		return 0.0
	var flat := Vector2(point.x, point.z)
	var best := 0.0
	for terrace in _terraces:
		best = maxf(best, terrace.height_at(flat))
	return best


## Dirección de bajada del tobogán bajo `point` (XZ), o cero si no hay ninguno.
static func slide_at(point: Vector3) -> Vector3:
	var flat := Vector2(point.x, point.z)
	for terrace in _terraces:
		var ramp := terrace.slide_at(flat)
		if not ramp.is_empty():
			var out := Terrace.outward(int(ramp["side"]))
			return Vector3(out.x, 0, out.y)
	return Vector3.ZERO


## ¿Algún llano elevado o rampa en `point` (con margen)?
static func is_raised(point: Vector3, margin: float = 0.0) -> bool:
	var flat := Vector2(point.x, point.z)
	for terrace in _terraces:
		if terrace.covers(flat, margin):
			return true
	return false
