class_name Stat
extends RefCounted
## Identificadores de las estadísticas del héroe y cómo se muestran.
##
## Hay dos niveles:
##   - Atributos principales (STRENGTH, AGILITY, INTELLECT, VITALITY): los reparte
##     el jugador (3 puntos por nivel) y reciben bonificaciones de talentos y equipo.
##   - Estadísticas derivadas: se calculan a partir del nivel, de los valores
##     base (StatBlock) y de los atributos efectivos (AttributeRules.derive).
## Los modificadores (StatModifier) pueden apuntar a cualquiera de ellas.
## Las que terminan en "multiplicador" valen 1.0 de base: +0.04 = +4 %.

# Atributos principales.
const STRENGTH := &"strength"
const AGILITY := &"agility"
const INTELLECT := &"intellect"
const VITALITY := &"vitality"

# Supervivencia.
const MAX_HEALTH := &"max_health"
const DEFENSE := &"defense"
## Multiplicador del daño recibido tras la defensa (1.0 = normal).
const DAMAGE_TAKEN := &"damage_taken"
const MAX_STAMINA := &"max_stamina"
## Puntos de resistencia por segundo.
const STAMINA_REGEN := &"stamina_regen"
## Multiplicador del coste de resistencia de la esquiva.
const DODGE_COST := &"dodge_cost"
const MOVE_SPEED := &"move_speed"
## Vida por segundo, siempre (base + Vitalidad según el arma).
const HEALTH_REGEN := &"health_regen"
## Maná por segundo, siempre (base + Intelecto).
const MANA_REGEN := &"mana_regen"
## Segundos de invulnerabilidad extra al rodar (evasión, Agilidad).
const DODGE_GRACE := &"dodge_grace"
## Multiplicador de empuje y duración de aturdimientos (impacto, Fuerza según el arma).
const IMPACT := &"impact"

# Ofensiva física.
## Multiplicador del daño físico.
const PHYSICAL_DAMAGE := &"physical_damage"
## Probabilidad de crítico (0..1).
const CRIT_CHANCE := &"crit_chance"
## Multiplicador del golpe crítico.
const CRIT_DAMAGE := &"crit_damage"
## Multiplicador de la velocidad de ataque del arma.
const ATTACK_SPEED := &"attack_speed"

# Poder mágico.
## Multiplicador del daño mágico.
const MAGIC_DAMAGE := &"magic_damage"
## Maná (se sigue llamando «energy» en el código y en el guardado).
const MAX_ENERGY := &"max_energy"
## Multiplicador de los enfriamientos de las habilidades (Intelecto).
const COOLDOWN := &"cooldown"
## Multiplicador de la potencia de efectos mágicos/elementales.
const EFFECT_POWER := &"effect_power"
## Multiplicador del coste de energía de las habilidades mágicas.
const SPELL_COST := &"spell_cost"
## Fracción del daño del arma que se añade como daño mágico en cada golpe.
const ON_HIT_MAGIC := &"on_hit_magic"

const ATTRIBUTES: Array[StringName] = [STRENGTH, AGILITY, INTELLECT, VITALITY]

enum Format { INTEGER, PERCENT, MULTIPLIER, DECIMAL }

## Nombre visible y formato de cada estadística (sólo presentación).
const INFO := {
	&"strength": ["Fuerza", Format.INTEGER],
	&"agility": ["Agilidad", Format.INTEGER],
	&"intellect": ["Intelecto", Format.INTEGER],
	&"vitality": ["Vitalidad", Format.INTEGER],
	&"health_regen": ["Regeneración de vida", Format.DECIMAL],
	&"mana_regen": ["Regeneración de maná", Format.DECIMAL],
	&"dodge_grace": ["Evasión", Format.DECIMAL],
	&"impact": ["Impacto", Format.MULTIPLIER],
	&"cooldown": ["Enfriamiento", Format.MULTIPLIER],
	&"max_health": ["Vida", Format.INTEGER],
	&"defense": ["Defensa", Format.INTEGER],
	&"damage_taken": ["Daño recibido", Format.MULTIPLIER],
	&"max_stamina": ["Resistencia", Format.INTEGER],
	&"stamina_regen": ["Regeneración", Format.DECIMAL],
	&"dodge_cost": ["Coste de esquiva", Format.MULTIPLIER],
	&"move_speed": ["Velocidad", Format.DECIMAL],
	&"physical_damage": ["Daño físico", Format.MULTIPLIER],
	&"crit_chance": ["Crítico", Format.PERCENT],
	&"crit_damage": ["Daño crítico", Format.PERCENT],
	&"attack_speed": ["Vel. de ataque", Format.MULTIPLIER],
	&"magic_damage": ["Daño mágico", Format.MULTIPLIER],
	&"max_energy": ["Maná", Format.INTEGER],
	&"effect_power": ["Potencia mágica", Format.MULTIPLIER],
	&"spell_cost": ["Coste de maná", Format.MULTIPLIER],
	&"on_hit_magic": ["Daño rúnico", Format.PERCENT],
}


static func display_name(stat: StringName) -> String:
	return INFO[stat][0] if INFO.has(stat) else String(stat)


static func format_value(stat: StringName, value: float) -> String:
	var format: int = INFO[stat][1] if INFO.has(stat) else Format.DECIMAL
	match format:
		Format.INTEGER:
			return str(roundi(value))
		Format.PERCENT:
			return decimal_text(value * 100.0) + " %"
		Format.MULTIPLIER:
			var delta := (value - 1.0) * 100.0
			if absf(delta) < 0.05:
				return "—"
			return ("+" if delta > 0.0 else "−") + decimal_text(absf(delta)) + " %"
	return decimal_text(value)


## Texto de un modificador para descripciones ("+4 % daño físico").
static func format_modifier(stat: StringName, op: int, value: float) -> String:
	return "%s %s" % [format_amount(stat, op, value), display_name(stat).to_lower()]


## Sólo la cantidad con signo: "+10", "+4 %".
static func format_amount(stat: StringName, op: int, value: float) -> String:
	var sign_text := "+" if value >= 0.0 else "−"
	var magnitude := absf(value)
	var format: int = INFO[stat][1] if INFO.has(stat) else Format.DECIMAL
	var amount := ""
	if op == StatModifier.Op.PERCENT or format in [Format.PERCENT, Format.MULTIPLIER]:
		amount = decimal_text(magnitude * 100.0) + " %"
	else:
		amount = decimal_text(magnitude)
	return sign_text + amount


## 0.125 → "12,5 %".
static func percent_text(fraction: float) -> String:
	return decimal_text(snappedf(fraction * 100.0, 0.1)) + " %"


## "12", "12,5", "1,95": hasta dos decimales, sólo los necesarios, con coma.
static func decimal_text(value: float) -> String:
	var text := "%.2f" % value
	text = text.rstrip("0").rstrip(".")
	return text.replace(".", ",")
