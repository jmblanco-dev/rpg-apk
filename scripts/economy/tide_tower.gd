class_name TideTower
extends RefCounted
## Reglas de la Torre de la Marea (v1.4, fase 1): qué hay en cada piso, a qué nivel y cómo
## se guarda la marca. Sin estado: lo usan TidePlay, la tarjeta de resultado y las pruebas.
##
## Bloques de cinco pisos: cuatro de oleadas y el quinto con un jefe. No tiene techo: tras
## el último jefe de la lista vuelven a empezar, cada vez con más nivel. La dificultad sale
## del piso y no del nivel del héroe.
##
## Los pisos salen de una semilla: con la misma, la misma torre (en la fase 2 la semilla
## será la semana).

const BLOCK := 5
## Jefes, en orden (el Centinela sale como jefe de grupo: es una bestia).
const BOSSES: Array[StringName] = [&"withered_root", &"slime_king", &"gel_guard", &"ash_stag", &"ash_sentinel"]
const BOSS_NAMES := {
	&"withered_root": "Raíz Apagada", &"slime_king": "Rey Limo", &"gel_guard": "Guardián de gel",
	&"ash_stag": "Ciervo de ceniza", &"ash_sentinel": "Centinela de ceniza",
}
## Comunes, por el piso en que empiezan a salir.
const POOL: Array = [[&"slime", 1], [&"spore", 1], [&"wolf", 1], [&"shroom", 3], [&"beetle", 4], [&"wraith", 6]]
const LEADERS := {&"wolf": "Lobo de la Marea", &"beetle": "Escarabajo de la Marea", &"shroom": "Champiñón de la Marea", &"wraith": "Espectro de la Marea"}
const BASE_LEVEL := 7
const LEVEL_PER_FLOOR := 0.6
const MAX_LEVEL := 80
## Marcas de la historia.
const BEST_FLOOR := "tide_best_floor"
const BEST_TIME := "tide_best_time"
const RUNS := "tide_runs"


static func is_boss_floor(floor_: int) -> bool:
	return floor_ > 0 and floor_ % BLOCK == 0


static func boss_of(floor_: int) -> StringName:
	return BOSSES[(floor_ / BLOCK - 1) % BOSSES.size()]


## Nivel de los enemigos del piso.
static func level_of(floor_: int) -> int:
	return clampi(BASE_LEVEL + ceili(floor_ * LEVEL_PER_FLOOR), 1, MAX_LEVEL)


## Oleadas de un piso sin jefe: [[tipo, título de jefe de grupo o ""], …] por oleada.
static func waves_of(floor_: int, seed_: int = 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_, floor_])
	var kinds: Array[StringName] = []
	for entry: Array in POOL:
		if floor_ >= int(entry[1]):
			kinds.append(entry[0])
	var count := clampi(3 + (floor_ - 1) / BLOCK, 3, 6)
	var waves: Array = []
	for w in (3 if floor_ > 2 * BLOCK else 2):
		var members: Array = []
		for k in count:
			members.append([kinds[rng.randi_range(0, kinds.size() - 1)], ""])
		waves.append(members)
	# El cuarto piso de cada bloque acaba con un jefe de grupo.
	if floor_ % BLOCK == BLOCK - 1:
		var last: Array = waves[waves.size() - 1]
		var options := LEADERS.keys().filter(func(kind: StringName) -> bool: return kind in kinds)
		var kind: StringName = options[rng.randi_range(0, options.size() - 1)]
		last[0] = [kind, LEADERS[kind]]
	return waves


## ¿Es mejor (a_floor, a_time) que (b_floor, b_time)? Más pisos; a igualdad, menos tiempo.
static func better(a_floor: int, a_time: float, b_floor: int, b_time: float) -> bool:
	if a_floor != b_floor:
		return a_floor > b_floor
	return a_floor > 0 and a_time < b_time


static func best_floor(story: StoryProgress) -> int:
	return int(story.flag(BEST_FLOOR, 0))


static func best_time(story: StoryProgress) -> float:
	return float(story.flag(BEST_TIME, 0.0))


## Apunta una subida acabada. Devuelve si es la mejor marca.
static func record(story: StoryProgress, floors: int, seconds: float) -> bool:
	story.set_flag(RUNS, int(story.flag(RUNS, 0)) + 1)
	if not better(floors, seconds, best_floor(story), best_time(story)):
		return false
	story.set_flag(BEST_FLOOR, floors)
	story.set_flag(BEST_TIME, seconds)
	return true


static func format_time(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


## «3 pisos · 2:41», o «sin marca».
static func describe(floors: int, seconds: float) -> String:
	if floors <= 0:
		return "sin marca"
	return "%d %s · %s" % [floors, "piso" if floors == 1 else "pisos", format_time(seconds)]


## ¿Está abierta? Al terminar el capítulo del Bosque.
static func unlocked(story: StoryProgress) -> bool:
	return WorldRegions.is_restored(story, WorldRegions.FOREST)
