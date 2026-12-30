class_name Ground
extends RefCounted
## Alto del suelo (v0.85.0). Hay lomas, cornisas, gradas y mesetas (Terrace). Las registra el
## constructor del lugar y main.gd las borra al cargar cada escena (`reset`): sólo hay una
## escena de juego a la vez.
##
## El héroe y los enemigos ponen su y con `height_at`. Los bordes de cada loma tienen
## colisión (no se salta al vacío). v1.0.2: se sube por escalinata (andando; los enemigos
## también, y se pelea en ella) o por escala (Ladder: con el botón de acción, sólo el héroe),
## y sólo se pelea en el mismo nivel (`same_level`). Ya no hay barrera de enemigos al pie
## de las rampas; el tobogán sigue existiendo en Terrace, pero
## la región 1 no tiene ninguno.

## Velocidad de bajada por el tobogán (m/s) y lo que aún deja girar el joystick.
const SLIDE_SPEED := 7.5
const SLIDE_STEER := 2.0

static var _terraces: Array[Terrace] = []


static func reset() -> void:
	_terraces.clear()


static func add(terrace: Terrace) -> void:
	_terraces.append(terrace)


## Quita un llano (v1.1: la balsa de un estanque del templo, cuando baja).
static func remove(terrace: Terrace) -> void:
	_terraces.erase(terrace)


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


## Sólo se pelea en el mismo nivel (v1.0.2): con más de LEVEL_GAP de alto entre los dos no
## hay golpe, proyectil, habilidad ni apuntado, ni del héroe ni de los enemigos. Una
## escalinata une sus dos niveles poco a poco (dos que pelean en ella están a menos de eso);
## una escala vertical, no.
const LEVEL_GAP := 1.15


static func same_level(a: Vector3, b: Vector3) -> bool:
	if _terraces.is_empty():
		return true
	return absf(height_at(a) - height_at(b)) <= LEVEL_GAP


## `at`, puesto sobre el suelo de ese punto (más `lift`). Para lo que se dibuja a ras de
## suelo o a una altura fija sobre él: marcas, avisos, charcos, disparos.
static func on(at: Vector3, lift: float = 0.0) -> Vector3:
	return Vector3(at.x, height_at(at) + lift, at.z)


## ¿Puede un enemigo en `a` ir a por el héroe en `b`? Si están en el mismo nivel, o si los
## dos están junto a la misma escalinata (uno arriba y otro al pie): por ella se llega.
const STAIR_REACH := 4.0


static func linked(a: Vector3, b: Vector3) -> bool:
	if same_level(a, b):
		return true
	var flat_a := Vector2(a.x, a.z)
	var flat_b := Vector2(b.x, b.z)
	for terrace in _terraces:
		for ramp in terrace.ramps:
			if not Terrace.is_ramp(ramp) or ramp["slide"]:
				continue
			var area := terrace.ramp_rect(ramp).grow(STAIR_REACH)
			if area.has_point(flat_a) and area.has_point(flat_b):
				return true
	return false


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
