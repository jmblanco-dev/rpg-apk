class_name AttributeRules
extends Resource
## ÚNICO lugar con las fórmulas de atributos → estadísticas.
## Los coeficientes son datos (resources/progression/attribute_rules.tres).
##
## Atributo base      = inicial + crecimiento × (nivel − 1) + puntos asignados por el jugador
##                       (con crecimiento 0, todo el crecimiento lo decide el jugador:
##                        ProgressionConfig.attribute_points_per_level por nivel)
## Atributo efectivo   = (base + Σ planos) × (1 + Σ %)           (CharacterStats)
##
## Derivadas (antes de aplicar modificadores):
##   Vida máx.      = vida base + vida por nivel × (nivel − 1)
##   Defensa        = defensa base + defensa por nivel × (nivel − 1)
##   Daño físico    = 1 + FUE × strength_physical_damage
##   Crítico        = crítico base + AGI × agility_crit_chance
##   Vel. ataque    = 1 + min(AGI × agility_attack_speed, agility_attack_speed_cap)
##   Coste esquiva  = 1 − min(AGI × agility_dodge_cost, agility_dodge_cost_cap)
##   Daño mágico    = 1 + ESP × spirit_magic_damage
##   Energía        = energy_base + ESP × spirit_energy
##   Potencia       = 1 + ESP × spirit_effect_power
## Daño recibido = bruto × (1 − DEF / (DEF + defense_constant)) × multiplicador de daño recibido.

@export_group("Atributos por nivel")
@export var strength_base: float = 5.0
## Crecimiento automático por nivel (0: todo llega por puntos asignados).
@export var strength_per_level: float = 0.0
@export var agility_base: float = 5.0
@export var agility_per_level: float = 0.0
@export var spirit_base: float = 5.0
@export var spirit_per_level: float = 0.0

@export_group("Fuerza")
## Multiplicador de daño físico por punto (0.02 = +2 %).
@export var strength_physical_damage: float = 0.02

@export_group("Agilidad")
@export var agility_crit_chance: float = 0.004
@export var agility_attack_speed: float = 0.005
@export var agility_attack_speed_cap: float = 0.4
@export var agility_dodge_cost: float = 0.005
@export var agility_dodge_cost_cap: float = 0.25

@export_group("Espíritu")
@export var spirit_magic_damage: float = 0.02
@export var energy_base: float = 50.0
@export var spirit_energy: float = 4.0
@export var spirit_effect_power: float = 0.01

@export_group("Defensa")
## Con DEF = defense_constant el daño recibido se reduce a la mitad.
@export var defense_constant: float = 100.0
@export_range(0.0, 0.95) var max_mitigation: float = 0.75

@export_group("Límites finales")
@export var max_crit_chance: float = 0.5
@export var max_attack_speed: float = 1.6
@export var min_dodge_cost: float = 0.5
@export var min_damage_taken: float = 0.4
@export var min_spell_cost: float = 0.5


func attribute_at(attribute: StringName, level: int) -> float:
	var steps := float(maxi(0, level - 1))
	match attribute:
		Stat.STRENGTH:
			return strength_base + strength_per_level * steps
		Stat.AGILITY:
			return agility_base + agility_per_level * steps
		Stat.SPIRIT:
			return spirit_base + spirit_per_level * steps
	return 0.0


## Valores derivados antes de modificadores. `attributes` son los efectivos.
func derive(base: StatBlock, level: int, attributes: Dictionary) -> Dictionary:
	var steps := float(maxi(0, level - 1))
	var strength: float = attributes.get(Stat.STRENGTH, 0.0)
	var agility: float = attributes.get(Stat.AGILITY, 0.0)
	var spirit: float = attributes.get(Stat.SPIRIT, 0.0)
	return {
		Stat.MAX_HEALTH: base.max_health + base.health_per_level * steps,
		Stat.DEFENSE: base.defense + base.defense_per_level * steps,
		Stat.DAMAGE_TAKEN: 1.0,
		Stat.MAX_STAMINA: base.max_stamina,
		Stat.STAMINA_REGEN: base.stamina_regen,
		Stat.DODGE_COST: 1.0 - minf(agility * agility_dodge_cost, agility_dodge_cost_cap),
		Stat.MOVE_SPEED: base.move_speed,
		Stat.PHYSICAL_DAMAGE: 1.0 + strength * strength_physical_damage,
		Stat.CRIT_CHANCE: base.crit_chance + agility * agility_crit_chance,
		Stat.CRIT_DAMAGE: base.crit_multiplier,
		Stat.ATTACK_SPEED: 1.0 + minf(agility * agility_attack_speed, agility_attack_speed_cap),
		Stat.MAGIC_DAMAGE: 1.0 + spirit * spirit_magic_damage,
		Stat.MAX_ENERGY: energy_base + spirit * spirit_energy,
		Stat.EFFECT_POWER: 1.0 + spirit * spirit_effect_power,
		Stat.SPELL_COST: 1.0,
		Stat.ON_HIT_MAGIC: 0.0,
	}


## Límites tras aplicar todos los modificadores.
func clamp_stat(stat: StringName, value: float) -> float:
	match stat:
		Stat.CRIT_CHANCE:
			return clampf(value, 0.0, max_crit_chance)
		Stat.ATTACK_SPEED:
			return clampf(value, 0.25, max_attack_speed)
		Stat.DODGE_COST:
			return maxf(min_dodge_cost, value)
		Stat.DAMAGE_TAKEN:
			return maxf(min_damage_taken, value)
		Stat.SPELL_COST:
			return maxf(min_spell_cost, value)
		Stat.MAX_HEALTH, Stat.MAX_STAMINA:
			return maxf(1.0, value)
	return maxf(0.0, value)


## Fracción del daño que absorbe la defensa (0..max_mitigation).
func mitigation(defense: float) -> float:
	if defense <= 0.0:
		return 0.0
	return minf(max_mitigation, defense / (defense + defense_constant))
