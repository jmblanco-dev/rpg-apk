class_name WeaponQuality
extends RefCounted
## Grados de calidad de todo el equipo (armas, armadura y accesorios). Es el único
## sistema de "rareza" del juego. Ver docs/EQUIPMENT.md §2.
##   - Multiplica la base un poco (+10 % por grado): la potencia la da sobre todo el nivel.
##   - Da huecos de afinación (estadísticas que el jugador elige en la forja).

enum Grade { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY, MYTHIC }

## Unidades idénticas necesarias para subir un grado. Nunca cambia con el grado.
const FUSION_COST := 3

const _NAMES: Array[String] = ["Común", "Poco común", "Rara", "Épica", "Legendaria", "Mítica"]
const _COLORS: Array[Color] = [
	Color(0.78, 0.8, 0.84),
	Color(0.4, 0.85, 0.42),
	Color(0.32, 0.6, 1.0),
	Color(0.72, 0.4, 1.0),
	Color(1.0, 0.7, 0.2),
	Color(1.0, 0.36, 0.45),
]
## Multiplicador aplicado a las estadísticas base del arma.
const _STAT_MULTIPLIERS: Array[float] = [1.0, 1.1, 1.2, 1.3, 1.4, 1.5]
## Huecos de afinación por grado.
const _TUNING_SLOTS: Array[int] = [0, 1, 2, 2, 3, 3]


static func is_valid(grade: int) -> bool:
	return grade >= Grade.COMMON and grade <= Grade.MYTHIC


static func is_max(grade: int) -> bool:
	return grade == Grade.MYTHIC


static func next_grade(grade: int) -> int:
	assert(is_valid(grade) and not is_max(grade), "No existe un grado superior a %d" % grade)
	return grade + 1


static func display_name(grade: int) -> String:
	return _NAMES[grade] if is_valid(grade) else "?"


static func color(grade: int) -> Color:
	return _COLORS[grade] if is_valid(grade) else Color.WHITE


static func stat_multiplier(grade: int) -> float:
	return _STAT_MULTIPLIERS[grade] if is_valid(grade) else 1.0


static func tuning_slots(grade: int) -> int:
	return _TUNING_SLOTS[grade] if is_valid(grade) else 0
