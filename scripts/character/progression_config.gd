class_name ProgressionConfig
extends Resource
## Configuración de la progresión por nivel (resources/progression/progression_config.tres).
## Ajustar la curva o las recompensas no requiere tocar código.
##
## XP para pasar del nivel n al n+1 = redondear(xp_base × n ^ xp_exponent, a múltiplos de xp_rounding)
## Con 60 · n^1.5: 60, 170, 310, 480, 670 … 4 970 (nivel 19 → 20).
## Nivel máximo 80 y la región 1 deja al héroe en el ~10–12 (test en
## test_character_progression.gd). La curva es provisional: se afina jugando.
## TODO(prompt 5, pendiente — no implementar sin que lo pida el usuario): curva fina de experiencia por tramos de
## nivel (p. ej. 1–12, 13–30, 31–80) en lugar de una sola fórmula.

@export var max_level: int = 80

@export_group("Curva de experiencia")
@export var xp_base: float = 60.0
@export var xp_exponent: float = 1.5
@export var xp_rounding: int = 5

@export_group("Puntos de atributo")
## Nivel a partir del cual cada subida concede puntos de atributo.
@export var attribute_points_from_level: int = 2
## Puntos para repartir libremente entre Fuerza, Agilidad, Intelecto y Vitalidad.
@export var attribute_points_per_level: int = 3

@export_group("Puntos de talento")
## Nivel a partir del cual cada subida concede puntos.
@export var talent_points_from_level: int = 2
@export var talent_points_per_level: int = 1
## Sólo dan puntos los niveles múltiplos de este número (niveles clave). Con 2: los pares.
@export var talent_point_level_step: int = 1
## Puntos extra en niveles concretos: {nivel: puntos}.
@export var bonus_talent_points: Dictionary = {}

@export_group("Desbloqueos")
## Funciones del juego que se abren al alcanzar un nivel: {&"feature_id": nivel}.
@export var feature_unlocks: Dictionary = {&"talents": 2}


func xp_to_next(level: int) -> int:
	if level >= max_level:
		return 0
	var raw := xp_base * pow(float(maxi(1, level)), xp_exponent)
	var step := maxi(1, xp_rounding)
	return maxi(1, roundi(raw / step) * step)


## Puntos de atributo ganados en total al haber alcanzado `level`.
func attribute_points_at(level: int) -> int:
	if level < attribute_points_from_level:
		return 0
	return (level - attribute_points_from_level + 1) * attribute_points_per_level


## Puntos de talento ganados en total al haber alcanzado `level`.
func talent_points_at(level: int) -> int:
	var total := 0
	var step := maxi(1, talent_point_level_step)
	for at in range(talent_points_from_level, level + 1):
		if at % step == 0:
			total += talent_points_per_level
	for at: int in bonus_talent_points:
		if level >= at:
			total += int(bonus_talent_points[at])
	return total


func unlock_level(feature: StringName) -> int:
	return int(feature_unlocks.get(feature, 1))


func is_unlocked(feature: StringName, level: int) -> bool:
	return level >= unlock_level(feature)


## Funciones que se abren al pasar de `from_level` a `to_level`.
func features_unlocked_between(from_level: int, to_level: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for feature: StringName in feature_unlocks:
		var at := int(feature_unlocks[feature])
		if at > from_level and at <= to_level:
			result.append(feature)
	return result
