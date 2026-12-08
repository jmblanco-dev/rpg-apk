class_name StatModifier
extends Resource
## Una bonificación sobre una estadística. La aportan talentos, equipo y,
## en el futuro, efectos temporales. CharacterStats las agrega así:
##
##   final = (base + Σ FLAT) × (1 + Σ PERCENT)

enum Op { FLAT, PERCENT }

@export var stat: StringName
@export var op: Op = Op.FLAT
@export var value: float = 0.0


static func make(target: StringName, amount: float, operation: Op = Op.FLAT) -> StatModifier:
	var modifier := StatModifier.new()
	modifier.stat = target
	modifier.value = amount
	modifier.op = operation
	return modifier


func scaled(factor: float) -> StatModifier:
	return make(stat, value * factor, op)


func describe() -> String:
	return Stat.format_modifier(stat, op, value)
