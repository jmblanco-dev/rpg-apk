class_name GearPassive
extends Resource
## Pasiva de una pieza (docs/EQUIPMENT.md §5). Sólo Arma, Guantes, Collar y Anillo.
## Se activa desde Épica; Legendaria y Mítica la mejoran (mismos efectos, más fuertes).
## Cada número tiene tres valores: [Épica, Legendaria, Mítica].
## Ninguna pasiva hace daño ni dispara a otra: no hay bucles. Todas tienen enfriamiento.
##
## También es el efecto de 6 piezas de un conjunto avanzado (GearSet.effect): entonces no
## tiene `item_id` y su nivel lo marca la pieza de menor calidad del conjunto.

## BLOCK: un bloqueo completo con el escudo (sólo espada y escudo).
enum Trigger { HIT, CRIT, KILL, DAMAGED, DODGE, SKILL, BLOCK }
enum Effect { BUFF, HEAL, ENERGY }

const TRIGGER_TEXT := {
	Trigger.HIT: "Al golpear",
	Trigger.CRIT: "Al hacer un crítico",
	Trigger.KILL: "Al derrotar a un enemigo",
	Trigger.DAMAGED: "Al recibir daño",
	Trigger.DODGE: "Al esquivar",
	Trigger.SKILL: "Al usar una habilidad",
	Trigger.BLOCK: "Al bloquear con el escudo",
}

@export var id: StringName
@export var display_name: String = ""
## Pieza que la lleva (id de WeaponCatalog o ArmorCatalog).
@export var item_id: StringName
@export var trigger: Trigger = Trigger.HIT
@export var effect: Effect = Effect.BUFF
## BUFF: estadística que sube un rato (se suma como FLAT).
@export var stat: StringName
## BUFF: cantidad; HEAL: fracción de la vida máxima; ENERGY: puntos de energía.
@export var values: PackedFloat32Array = PackedFloat32Array([0, 0, 0])
@export var durations: PackedFloat32Array = PackedFloat32Array([0, 0, 0])
@export var chances: PackedFloat32Array = PackedFloat32Array([1, 1, 1])
@export var cooldowns: PackedFloat32Array = PackedFloat32Array([5, 5, 5])
## Sólo se activa con la vida por debajo de esta fracción (0 = siempre).
@export var below_health: float = 0.0
@export var color: Color = Color(1.0, 0.8, 0.4)


## 0 Épica, 1 Legendaria, 2 Mítica; -1 si la calidad aún no la activa.
static func tier(quality: int) -> int:
	return quality - WeaponQuality.Grade.EPIC if quality >= WeaponQuality.Grade.EPIC else -1


func value(t: int) -> float:
	return values[clampi(t, 0, 2)]


func duration(t: int) -> float:
	return durations[clampi(t, 0, 2)]


func chance(t: int) -> float:
	return chances[clampi(t, 0, 2)]


func cooldown(t: int) -> float:
	return cooldowns[clampi(t, 0, 2)]


## «Al hacer un crítico, +15 % Vel. de ataque durante 3 s. Enfriamiento 5 s.»
## Con una calidad que aún no la activa, describe la de Épica.
func describe(quality: int) -> String:
	var t := maxi(0, tier(quality))
	var text: String = TRIGGER_TEXT[trigger]
	if below_health > 0.0:
		text = "Con menos del %s %% de la vida, %s" % [Stat.decimal_text(below_health * 100.0), text.to_lower()]
	var odds := chance(t)
	if odds < 1.0:
		text += " (%s %%)" % Stat.decimal_text(odds * 100.0)
	match effect:
		Effect.BUFF:
			text += ", %s %s durante %s s" % [Stat.format_amount(stat, StatModifier.Op.FLAT, value(t)), Stat.display_name(stat), Stat.decimal_text(duration(t))]
		Effect.HEAL:
			text += ", recuperas el %s %% de tu vida" % Stat.decimal_text(value(t) * 100.0)
		Effect.ENERGY:
			text += ", recuperas %s de maná" % Stat.decimal_text(value(t))
	return text + ". Enfriamiento %s s." % Stat.decimal_text(cooldown(t))
