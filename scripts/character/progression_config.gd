class_name ProgressionConfig
extends Resource
## Configuración de la progresión por nivel (resources/progression/progression_config.tres).
## Ajustar la curva o las recompensas no requiere tocar código.
##
## Curva por tramos (v0.81.0, `xp_tiers`). Cada tramo cubre hasta el nivel `to` (el nivel
## desde el que se sube) con su propia fórmula:
##   - el primero: base × n ^ exponente;
##   - los siguientes siguen al anterior: arrancan en lo que pediría la fórmula del tramo
##     anterior en su primer nivel × `jump` y crecen con su exponente: ancla × (n / inicio) ^ e.
## Todo se redondea a múltiplos de xp_rounding. Valores (resources/progression/progression_config.tres):
##   1–11 (región 1):   130 · n^1,2  → 130, 300, 485, 685 … 2 305 (nivel 11 → 12).
##   12–29 (regiones 2–3): ×1,1 y n^1,6 → 2 820 … 11 575.
##   30–79 (más allá):  ×1,15 y n^1,8 → 14 055 … 80 290 (2,3 millones hasta el 80).
## Región 1 (XpBudget): el prólogo deja en el 3, el bosque en el 8, el templo en el 10 y lo
## opcional del final en el 11; el 12 llega repitiendo campamentos (test en
## test_character_progression.gd). Sin tramos se usa xp_base × n ^ xp_exponent.

@export var max_level: int = 80

@export_group("Curva de experiencia")
@export var xp_base: float = 60.0
@export var xp_exponent: float = 1.5
@export var xp_rounding: int = 5
## [{"to": nivel, "base": b, "exponent": e} para el primero;
##  {"to": nivel, "exponent": e, "jump": j} para los siguientes]. Vacío = la fórmula de arriba.
@export var xp_tiers: Array = []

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
	var raw := _tier_xp(level) if not xp_tiers.is_empty() else xp_base * pow(float(maxi(1, level)), xp_exponent)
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


## XP sin redondear para subir desde `level` según los tramos.
func _tier_xp(level: int) -> float:
	var n := maxi(1, level)
	for t in xp_tiers.size():
		var tier: Dictionary = xp_tiers[t]
		if n <= int(tier.get("to", max_level)) or t == xp_tiers.size() - 1:
			return _tier_formula(t, n)
	return 0.0


## La fórmula del tramo `t` evaluada en `n` (aunque `n` no le toque: sirve de ancla).
func _tier_formula(t: int, n: int) -> float:
	var tier: Dictionary = xp_tiers[t]
	var exponent := float(tier.get("exponent", 1.0))
	if t == 0:
		return float(tier.get("base", xp_base)) * pow(float(n), exponent)
	var start := int((xp_tiers[t - 1] as Dictionary).get("to", 1)) + 1
	var anchor := _tier_formula(t - 1, start) * float(tier.get("jump", 1.0))
	return anchor * pow(float(n) / float(start), exponent)


## Tramo (0, 1, 2…) al que pertenece `level` (para textos y tests).
func tier_of(level: int) -> int:
	for t in xp_tiers.size():
		if level <= int((xp_tiers[t] as Dictionary).get("to", max_level)):
			return t
	return maxi(0, xp_tiers.size() - 1)
