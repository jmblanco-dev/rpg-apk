class_name Detour
extends RefCounted
## Rodeo de lo sólido al andar (v1.0). Los enemigos iban en línea recta hacia el héroe: con
## un tronco, una roca o una columna en medio se quedaban empujando contra ello hasta que
## el jugador se movía (docs/AUDIT_V1.md §48 y §51). Ahora, al chocar de frente con el
## decorado, lo bordean por el lado que más acerca al destino, siempre con el mismo giro
## mientras dura el rodeo (como quien sigue una pared con la mano), y sueltan en cuanto el
## camino queda libre.
##
## Aquí sólo va la decisión, sin física: `EnemyBrain.steer` le da lo que el enemigo tocó
## en el último paso (`Enemy.world_contacts`) y a qué distancia está de donde va.

## Empuja de frente contra algo si su normal se opone al menos esto a donde quiere ir.
const BLOCK := 0.2
## Cuánto aprieta contra lo que bordea, para no perder el contacto.
const HUG := 0.3
## Segundos sin estorbo para dar el rodeo por terminado.
const KEEP := 0.4
## Segundos bordeando por un lado antes de probar el otro.
const LIMIT := 3.0
## Metros que puede alejarse del destino mientras bordea, antes de probar el otro lado.
const SLACK := 2.5
## Segundos sin rodear tras rendirse por los dos lados (un muro sin paso): empuja de
## frente, como antes, y luego lo vuelve a intentar.
const REST := 2.5

## Giro del rodeo en curso: +1 o −1; 0 si no bordea nada.
var side := 0
var _normal := Vector3.ZERO
var _heading := Vector3.ZERO
var _free := 0.0
var _time := 0.0
var _best := INF
var _flipped := false
var _rest := 0.0


func is_active() -> bool:
	return side != 0


## Olvida el rodeo en curso y el descanso (tras parar a atacar o ser aturdido).
func reset() -> void:
	side = 0
	_rest = 0.0
	_free = 0.0


## Dirección (unitaria) en la que andar.
##   wanted: a dónde quiere ir (unitaria).
##   contacts: normales, en el plano, de lo sólido que tocó en el último paso.
##   distance: lo que le falta para llegar; 0 si no va a un punto (rondar, retirarse).
##   even: de frente da igual un lado que otro; cada enemigo tiene el suyo y una manada se abre.
##   pick: Callable(normal: Vector3, liked: int) -> int que dice por qué lado hay paso al
##     empezar a bordear. Sin él, el lado que más acerca a `wanted`.
func steer(wanted: Vector3, contacts: Array[Vector3], distance: float, delta: float, even: bool, pick: Callable = Callable()) -> Vector3:
	if _rest > 0.0:
		_rest -= delta
		return wanted
	var blocked := false
	for normal in contacts:
		if normal.dot(wanted) < -BLOCK:
			blocked = true
			break
	if blocked:
		# Bordea lo que le corta el paso que lleva (en un rincón, la segunda pared).
		var heading := _heading if side != 0 else wanted
		var lowest := INF
		for normal in contacts:
			var against := normal.dot(heading)
			if against < lowest:
				lowest = against
				_normal = normal
		_free = 0.0
		if side == 0:
			var along := _normal.cross(Vector3.UP).dot(wanted)
			var liked := (1 if even else -1) if absf(along) < 0.12 else (1 if along > 0.0 else -1)
			side = int(pick.call(_normal, liked)) if pick.is_valid() else liked
			_time = 0.0
			_best = INF
			_flipped = false
	else:
		_free += delta
		if side != 0 and _free > KEEP:
			side = 0
	if side == 0:
		_heading = wanted
		return wanted
	_time += delta
	_best = minf(_best, distance)
	if _time > LIMIT or distance > _best + SLACK:
		if _flipped:
			side = 0
			_rest = REST
			_heading = wanted
			return wanted
		_flipped = true
		side = -side
		_time = 0.0
		_best = distance
	if not blocked:
		# Acaba de librar la esquina: hacia el destino. Si vuelve a tocar, sigue el mismo giro.
		_heading = wanted
		return wanted
	_heading = (_normal.cross(Vector3.UP) * side - _normal * HUG).normalized()
	return _heading
