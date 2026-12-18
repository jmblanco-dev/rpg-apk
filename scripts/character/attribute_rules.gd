class_name AttributeRules
extends Resource
## ÚNICO lugar con las fórmulas de atributos → estadísticas.
## Los coeficientes son datos (resources/progression/attribute_rules.tres); qué atributo
## pesa en cada arma está en WeaponScaling.
##
## Cuatro atributos: Fuerza (FUE), Agilidad (AGI), Intelecto (INT) y Vitalidad (VIT).
## Atributo base     = inicial + puntos asignados (3 por nivel, ProgressionConfig)
## Atributo efectivo = (base + Σ planos) × (1 + Σ %)                  (CharacterStats)
## TODO(prompt 5, pendiente — no implementar sin que lo pida el usuario): puntos de atributo por tramos de nivel (la XP por tramos ya está, v0.81.0).
##
## Curva por tramos (rendimiento decreciente). Cada fórmula usa el valor del tramo
## T(x), no el atributo tal cual:
##   T(x) = x hasta tier_1_end; después, cada punto rinde tier_2_rate hasta
##          tier_2_end y tier_3_rate a partir de ahí.
##   Con 40/70 y 70 % / 40 %: T(40) = 40, T(70) = 61, T(245) = 131.
##
## Derivadas (antes de modificadores; P/S/C = principal, secundario y crítico del arma;
## w(...) = peso del efecto en el arma, WeaponScaling.WEIGHTS):
##   Poder del arma  = 0,8 · T(P) + 0,2 · T(S)
##   Daño del arma   = 1 + poder × weapon_damage   (físico o mágico, según el arma)
##   Daño físico     = 1 + T(FUE) × weapon_damage  (si el arma es mágica)
##   Daño mágico     = 1 + T(INT) × weapon_damage  (si el arma es física: daño rúnico…)
##   Vida máx.       = vida base + vida por nivel × (nivel − 1) + T(VIT) × vit_health + T(FUE) × str_health
##   Defensa         = defensa base + por nivel × (nivel − 1) + T(VIT) × vit_defense
##                     + T(FUE) × str_defense × w(defense)
##   Resistencia     = base + T(VIT) × vit_stamina
##   Aguante         = regen. de resistencia × (1 + T(VIT) × vit_endurance × w(endurance))
##   Regeneración    = vida/s base + T(VIT) × vit_health_regen × w(regen)   (siempre)
##   Crítico         = crítico base + T(C) × crit_chance_per_point
##   Precisión       = daño crítico base + T(C) × crit_damage_per_point
##   Vel. ataque     = 1 + min(T(AGI) × agility_attack_speed, tope)
##   Evasión         = coste de esquiva 1 − min(T(AGI) × agility_dodge_cost, tope)
##                     + invulnerabilidad extra al rodar min(T(AGI) × agility_dodge_grace, tope)
##   Movimiento      = velocidad × (1 + min(T(AGI) × agility_move × w(move), tope))
##   Impacto         = 1 + T(FUE) × str_impact × w(impact)   (empuje y aturdimiento)
##   Maná            = mana_base + T(INT) × int_mana
##   Regen. de maná  = maná/s base + T(INT) × int_mana_regen   (siempre)
##   Enfriamiento    = 1 − min(T(INT) × int_cooldown, tope)
##   Efectos         = 1 + T(INT) × int_effects × w(effects)
##   Utilidad        = coste de maná 1 − min(T(INT) × int_utility × w(utility), tope)
## Daño recibido = bruto × (1 − DEF / (DEF + defense_constant)) × multiplicador de daño recibido.

@export_group("Atributos iniciales")
@export var strength_base: float = 5.0
@export var agility_base: float = 5.0
@export var intellect_base: float = 5.0
@export var vitality_base: float = 5.0

@export_group("Tramos")
@export var tier_1_end: float = 40.0
@export var tier_2_end: float = 70.0
@export_range(0.0, 1.0) var tier_2_rate: float = 0.7
@export_range(0.0, 1.0) var tier_3_rate: float = 0.4

@export_group("Daño")
## Multiplicador de daño por punto de poder (0.02 = +2 %).
@export var weapon_damage: float = 0.02

@export_group("Fuerza")
@export var str_health: float = 1.5
@export var str_defense: float = 0.5
@export var str_impact: float = 0.008
@export var max_impact: float = 2.0

@export_group("Agilidad")
@export var agility_attack_speed: float = 0.005
@export var agility_attack_speed_cap: float = 0.4
@export var agility_dodge_cost: float = 0.005
@export var agility_dodge_cost_cap: float = 0.25
## Segundos de invulnerabilidad extra al rodar por punto.
@export var agility_dodge_grace: float = 0.002
@export var agility_dodge_grace_cap: float = 0.15
@export var agility_move: float = 0.003
@export var agility_move_cap: float = 0.15

@export_group("Crítico (atributo de crítico del arma)")
@export var crit_chance_per_point: float = 0.004
@export var crit_damage_per_point: float = 0.006

@export_group("Intelecto")
@export var mana_base: float = 50.0
@export var int_mana: float = 4.0
## Maná por segundo por punto de Intelecto (v0.62.0).
@export var int_mana_regen: float = 0.04
@export var int_cooldown: float = 0.003
@export var int_cooldown_cap: float = 0.25
@export var int_effects: float = 0.01
@export var int_utility: float = 0.004
@export var int_utility_cap: float = 0.3

@export_group("Vitalidad")
@export var vit_health: float = 6.0
@export var vit_defense: float = 0.5
@export var vit_stamina: float = 0.6
@export var vit_endurance: float = 0.006
@export var vit_health_regen: float = 0.05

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
@export var min_cooldown: float = 0.6


func attribute_at(attribute: StringName, _level: int = 1) -> float:
	match attribute:
		Stat.STRENGTH:
			return strength_base
		Stat.AGILITY:
			return agility_base
		Stat.INTELLECT:
			return intellect_base
		Stat.VITALITY:
			return vitality_base
	return 0.0


## Valor del tramo: cada punto rinde menos cuanto más alto está el atributo.
func tiered(value: float) -> float:
	var x := maxf(0.0, value)
	var first := minf(x, tier_1_end)
	var second := clampf(x - tier_1_end, 0.0, tier_2_end - tier_1_end) * tier_2_rate
	var third := maxf(0.0, x - tier_2_end) * tier_3_rate
	return first + second + third


## Poder del arma: 80 % de su atributo principal + 20 % del secundario (ya en tramos).
func weapon_power(style: int, attributes: Dictionary) -> float:
	return WeaponScaling.PRIMARY_SHARE * tiered(attributes.get(WeaponScaling.primary(style), 0.0)) \
		+ WeaponScaling.SECONDARY_SHARE * tiered(attributes.get(WeaponScaling.secondary(style), 0.0))


## Valores derivados antes de modificadores. `attributes` son los efectivos;
## `style` es el tipo del arma equipada (WeaponData.Style).
func derive(base: StatBlock, level: int, attributes: Dictionary, style: int = WeaponData.Style.SWORD_SHIELD) -> Dictionary:
	var steps := float(maxi(0, level - 1))
	var strength := tiered(attributes.get(Stat.STRENGTH, 0.0))
	var agility := tiered(attributes.get(Stat.AGILITY, 0.0))
	var intellect := tiered(attributes.get(Stat.INTELLECT, 0.0))
	var vitality := tiered(attributes.get(Stat.VITALITY, 0.0))
	var crit := tiered(attributes.get(WeaponScaling.crit_attribute(style), 0.0))
	var weapon := 1.0 + weapon_power(style, attributes) * weapon_damage
	var magic_weapon := WeaponScaling.primary(style) == Stat.INTELLECT
	var w := func(effect: StringName) -> float: return WeaponScaling.weight(style, effect)
	return {
		Stat.MAX_HEALTH: base.max_health + base.health_per_level * steps + vitality * vit_health + strength * str_health,
		Stat.DEFENSE: base.defense + base.defense_per_level * steps + vitality * vit_defense + strength * str_defense * w.call(&"defense"),
		Stat.DAMAGE_TAKEN: 1.0,
		Stat.MAX_STAMINA: base.max_stamina + vitality * vit_stamina,
		Stat.STAMINA_REGEN: base.stamina_regen * (1.0 + vitality * vit_endurance * w.call(&"endurance")),
		Stat.HEALTH_REGEN: base.health_regen + vitality * vit_health_regen * w.call(&"regen"),
		Stat.MANA_REGEN: base.energy_regen + intellect * int_mana_regen,
		Stat.DODGE_COST: 1.0 - minf(agility * agility_dodge_cost, agility_dodge_cost_cap),
		Stat.DODGE_GRACE: minf(agility * agility_dodge_grace, agility_dodge_grace_cap),
		Stat.MOVE_SPEED: base.move_speed * (1.0 + minf(agility * agility_move * w.call(&"move"), agility_move_cap)),
		Stat.PHYSICAL_DAMAGE: 1.0 + strength * weapon_damage if magic_weapon else weapon,
		Stat.MAGIC_DAMAGE: weapon if magic_weapon else 1.0 + intellect * weapon_damage,
		Stat.CRIT_CHANCE: base.crit_chance + crit * crit_chance_per_point,
		Stat.CRIT_DAMAGE: base.crit_multiplier + crit * crit_damage_per_point,
		Stat.ATTACK_SPEED: 1.0 + minf(agility * agility_attack_speed, agility_attack_speed_cap),
		Stat.IMPACT: 1.0 + strength * str_impact * w.call(&"impact"),
		Stat.MAX_ENERGY: mana_base + intellect * int_mana,
		Stat.COOLDOWN: 1.0 - minf(intellect * int_cooldown, int_cooldown_cap),
		Stat.EFFECT_POWER: 1.0 + intellect * int_effects * w.call(&"effects"),
		Stat.SPELL_COST: 1.0 - minf(intellect * int_utility * w.call(&"utility"), int_utility_cap),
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
		Stat.COOLDOWN:
			return clampf(value, min_cooldown, 1.0)
		Stat.IMPACT:
			return clampf(value, 0.0, max_impact)
		Stat.MAX_HEALTH, Stat.MAX_STAMINA:
			return maxf(1.0, value)
	return maxf(0.0, value)


## Fracción del daño que absorbe la defensa (0..max_mitigation).
func mitigation(defense: float) -> float:
	if defense <= 0.0:
		return 0.0
	return minf(max_mitigation, defense / (defense + defense_constant))
