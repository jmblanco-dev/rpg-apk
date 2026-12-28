class_name EnemyScaling
extends RefCounted
## Escalado suave de los enemigos por zona (prompt de combate, v0.48).
##
## Cada mapa tiene una franja de niveles (`zone_levels`, la pone main.gd al montar el
## mapa). El enemigo toma el nivel del héroe acotado a esa franja y crece desde el
## nivel para el que se ajustaron sus datos (`EnemyData.base_level`): +7 % de vida y
## +6,5 % de daño por nivel. Por encima del tope de la zona deja de crecer, así que
## volver a una zona baja con un héroe fuerte se nota fácil (a propósito).
## Sin franja (Plaza, pruebas): sin escalado.
##
## Vida por nivel de los enemigos comunes (v1.0, docs/AUDIT_V1.md §48–49). El héroe gana
## daño mucho más deprisa que ese +7 %: con su primer equipo limpiaba un campamento en
## 1–2 s en toda la región, antes de que los enemigos llegaran a atacar. Los que llevan
## `EnemyData.level_health` multiplican además su vida por ese valor × su nivel (lobo, seta,
## espectro y escarabajo: 0,75). Los jefes y lo que ellos invocan no la llevan.

const HEALTH_PER_LEVEL := 0.07
## v0.76.0: 0,05 → 0,065 (72 min sin caer ni una vez en el bosque).
const DAMAGE_PER_LEVEL := 0.065
## Nunca por debajo de esto aunque el héroe vaya bajo de nivel.
const MIN_FACTOR := 0.85
## La vida por nivel deja de crecer aquí: es hasta donde está medida (la región 1 llega al
## nivel 12). El nivel de mundo sube los enemigos por encima; siguen con el +7 % normal.
const LEVEL_HEALTH_CAP := 12

## Franja de niveles del mapa actual (x = mínimo, y = máximo). (0, 0) = sin escalado.
static var zone_levels := Vector2i.ZERO


static func effective_level(hero_level: int) -> int:
	if zone_levels == Vector2i.ZERO:
		return 0
	return clampi(hero_level, zone_levels.x, zone_levels.y)


static func health_factor(base_level: int, level: int) -> float:
	return maxf(MIN_FACTOR, 1.0 + HEALTH_PER_LEVEL * (level - base_level))


static func damage_factor(base_level: int, level: int) -> float:
	return maxf(MIN_FACTOR, 1.0 + DAMAGE_PER_LEVEL * (level - base_level))


## Lo que multiplica la vida de `data` su vida por nivel (1 si no la lleva). Nunca la baja.
static func level_health_factor(data: EnemyData, level: int) -> float:
	if data.level_health <= 0.0:
		return 1.0
	return maxf(1.0, data.level_health * mini(level, LEVEL_HEALTH_CAP))


## Vida de `data` a ese nivel: el escalado normal y, si la lleva, la vida por nivel.
static func health_at(data: EnemyData, level: int) -> int:
	return maxi(1, roundi(data.max_health * health_factor(data.base_level, level) * level_health_factor(data, level)))


## Copia de `data` escalada para un héroe de `hero_level` (o `data` si no toca).
static func apply(data: EnemyData, hero_level: int) -> EnemyData:
	var level := effective_level(hero_level)
	if level <= 0:
		return data
	var scaled := data.duplicate() as EnemyData
	scaled.max_health = health_at(data, level)
	scaled.attack_damage = maxi(1, roundi(data.attack_damage * damage_factor(data.base_level, level)))
	return scaled
