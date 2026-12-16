class_name GearTuning
extends RefCounted
## Afinación: estadísticas que el jugador elige para los huecos de una pieza
## (docs/EQUIPMENT.md §4). Sin azar: qué se puede poner depende de la ranura y
## cuánto da, de la estadística y la calidad.

const S := GearSlot.Slot

## Ranura → estadísticas que se pueden afinar en ella.
const ALLOWED := {
	S.WEAPON: [&"physical_damage", &"magic_damage", &"crit_chance", &"crit_damage"],
	S.HEAD: [&"max_health", &"defense", &"intellect", &"max_energy"],
	S.CHEST: [&"max_health", &"defense", &"damage_taken", &"vitality", &"health_regen"],
	S.HANDS: [&"crit_chance", &"crit_damage", &"attack_speed", &"strength"],
	S.LEGS: [&"max_health", &"defense", &"max_stamina", &"vitality"],
	S.FEET: [&"move_speed", &"agility", &"stamina_regen"],
	S.NECK: [&"max_energy", &"magic_damage", &"effect_power", &"intellect", &"mana_regen"],
	S.RING: [&"crit_chance", &"crit_damage", &"physical_damage", &"agility"],
}

## Armas: cada estilo tiene sus propias opciones (prompt de combate, v0.48), seis
## por arma, pensadas para su forma de jugar. Las afinaciones que ya tuviera un arma con
## la lista común anterior (ALLOWED[WEAPON]) se conservan, pero ya no se ofrecen.
const W := WeaponData.Style
const WEAPON_BY_STYLE := {
	# Espada y escudo: aguantar y golpear seguido; algo de daño rúnico.
	W.SWORD_SHIELD: [&"physical_damage", &"crit_chance", &"defense", &"damage_taken", &"cooldown", &"on_hit_magic"],
	# Mandoble: golpes pesados y con empuje.
	W.GREATSWORD: [&"physical_damage", &"crit_damage", &"impact", &"attack_speed", &"max_health", &"cooldown"],
	# Dagas: críticos, velocidad y esquivar más.
	W.DAGGERS: [&"physical_damage", &"crit_chance", &"crit_damage", &"attack_speed", &"dodge_cost", &"move_speed"],
	# Bastón: magia, maná y enfriamientos.
	W.STAFF: [&"magic_damage", &"effect_power", &"max_energy", &"spell_cost", &"cooldown", &"crit_chance"],
	# Arco: críticos a distancia, cadencia y movilidad; flechas rúnicas.
	W.BOW: [&"physical_damage", &"crit_chance", &"crit_damage", &"attack_speed", &"on_hit_magic", &"move_speed"],
}

## Valor de cada estadística en calidad Poco común (la primera con huecos).
const BASE_VALUES := {
	&"max_health": 12.0, &"defense": 3.0, &"intellect": 2.0, &"strength": 2.0, &"agility": 2.0, &"vitality": 2.0,
	&"max_energy": 8.0, &"damage_taken": -0.03, &"max_stamina": 8.0, &"move_speed": 0.15,
	&"stamina_regen": 2.0, &"health_regen": 0.4, &"mana_regen": 0.3, &"physical_damage": 0.04, &"magic_damage": 0.04, &"crit_chance": 0.02,
	&"crit_damage": 0.08, &"attack_speed": 0.04, &"effect_power": 0.04,
	&"cooldown": -0.03, &"impact": 0.08, &"dodge_cost": -0.06, &"spell_cost": -0.04, &"on_hit_magic": 0.04,
}

## Factor del valor por calidad (Común no tiene huecos).
const GRADE_FACTORS: Array[float] = [0.0, 1.0, 1.25, 1.5, 1.75, 2.0]


static func allowed(slot: int) -> Array:
	return ALLOWED.get(slot, [])


static func is_allowed(slot: int, stat: StringName) -> bool:
	return allowed(slot).has(stat)


## Opciones para una pieza concreta: las armas, según su estilo.
static func allowed_for(item: GearItem) -> Array:
	if item.is_weapon() and item.weapon and WEAPON_BY_STYLE.has(item.weapon.style):
		return WEAPON_BY_STYLE[item.weapon.style]
	return allowed(item.slot())


## Cuánto da una estadística afinada en una pieza de esa calidad.
static func value(stat: StringName, grade: int) -> float:
	var factor: float = GRADE_FACTORS[grade] if WeaponQuality.is_valid(grade) else 0.0
	var amount: float = BASE_VALUES.get(stat, 0.0) * factor
	if Stat.INFO.has(stat) and Stat.INFO[stat][1] == Stat.Format.INTEGER:
		amount = roundf(amount)
	return amount


static func modifier(stat: StringName, grade: int) -> StatModifier:
	return StatModifier.make(stat, value(stat, grade))
