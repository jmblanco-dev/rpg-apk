class_name CharacterStats
extends RefCounted
## Estadísticas finales del héroe. Es el ÚNICO sitio que las calcula:
## jugador, combate e interfaz sólo le preguntan.
##
##   1. Atributos: base por nivel (AttributeRules) + modificadores.
##   2. Derivadas: AttributeRules.derive(nivel, atributos efectivos) + modificadores.
##   3. Límites: AttributeRules.clamp_stat.
##
## Los modificadores llegan agrupados por fuente ("talents", "equipment"…).
## Añadir una fuente nueva (p. ej. efectos temporales) no cambia las fórmulas.

signal changed

enum DamageKind { PHYSICAL, MAGIC, ELEMENTAL }

var base: StatBlock
var rules: AttributeRules
var level: int = 1
## Tipo del arma equipada (WeaponData.Style): decide el escalado 80/20 (WeaponScaling).
var weapon_style: int = WeaponData.Style.SWORD_SHIELD

## Puntos de atributo asignados por el jugador ({&"strength": n, …}).
var _allocated: Dictionary = {}
var _sources: Dictionary = {}
var _values: Dictionary = {}
var _attribute_base: Dictionary = {}
var _dirty: bool = true


func _init(base_stats: StatBlock, attribute_rules: AttributeRules, start_level: int = 1) -> void:
	base = base_stats
	rules = attribute_rules
	level = maxi(1, start_level)


func set_weapon_style(style: int) -> void:
	if style == weapon_style:
		return
	weapon_style = style
	_invalidate()


func set_level(value: int) -> void:
	if value == level:
		return
	level = maxi(1, value)
	_invalidate()


## Copia con otro reparto de atributos: vista previa de un reparto sin aplicarlo.
func preview_with_allocated(points: Dictionary) -> CharacterStats:
	var copy := CharacterStats.new(base, rules, level)
	copy.weapon_style = weapon_style
	copy._sources = _sources.duplicate()
	copy._allocated = points.duplicate()
	return copy


## Copia con otra lista de modificadores en una fuente (v0.84.0, GearAdvisor: ¿cómo
## quedaría el héroe con esta pieza puesta?).
func preview_with_source(source: StringName, modifiers: Array) -> CharacterStats:
	var copy := preview_with_allocated(_allocated)
	copy._sources[source] = modifiers.duplicate()
	return copy


func set_allocated(points: Dictionary) -> void:
	_allocated = points.duplicate()
	_invalidate()


func set_source(source: StringName, modifiers: Array) -> void:
	_sources[source] = modifiers.duplicate()
	_invalidate()


func clear_source(source: StringName) -> void:
	if _sources.erase(source):
		_invalidate()


func get_value(stat: StringName) -> float:
	_ensure()
	return _values.get(stat, 0.0)


func get_int(stat: StringName) -> int:
	return roundi(get_value(stat))


## Atributo sin bonificaciones de talentos ni equipo (inicial + puntos asignados).
func get_base_attribute(attribute: StringName) -> int:
	_ensure()
	return roundi(_attribute_base.get(attribute, 0.0))


## Fracción del daño que absorbe la defensa actual.
func get_mitigation() -> float:
	return rules.mitigation(get_value(Stat.DEFENSE))


# --- Combate: única fórmula de daño saliente y entrante ----------------------------

## `bonus` suma probabilidad de crítico a este golpe (p. ej. puñalada por la espalda).
func roll_critical(roll: float, bonus: float = 0.0) -> bool:
	return roll < minf(1.0, get_value(Stat.CRIT_CHANCE) + bonus)


## Daño de un golpe del héroe. El arma aporta el daño base (ya escalado por
## el golpe: remate, habilidad…).
##   PHYSICAL  = arma × daño físico × crítico + arma × daño rúnico × daño mágico × potencia
##   MAGIC     = arma × daño mágico × crítico
##   ELEMENTAL = arma × daño mágico × potencia mágica × crítico  (novas, orbes)
func outgoing_damage(weapon_damage: float, critical: bool, kind: DamageKind = DamageKind.PHYSICAL) -> int:
	var crit := get_value(Stat.CRIT_DAMAGE) if critical else 1.0
	match kind:
		DamageKind.MAGIC:
			return maxi(1, roundi(weapon_damage * get_value(Stat.MAGIC_DAMAGE) * crit))
		DamageKind.ELEMENTAL:
			return maxi(1, roundi(weapon_damage * get_value(Stat.MAGIC_DAMAGE) * get_value(Stat.EFFECT_POWER) * crit))
	var physical := weapon_damage * get_value(Stat.PHYSICAL_DAMAGE) * crit
	var magic := weapon_damage * get_value(Stat.ON_HIT_MAGIC) * get_value(Stat.MAGIC_DAMAGE) * get_value(Stat.EFFECT_POWER)
	return maxi(1, roundi(physical + magic))


## Daño que recibe el héroe a partir del daño bruto del atacante.
func incoming_damage(raw: int) -> int:
	if raw <= 0:
		return 0
	var reduced := raw * (1.0 - get_mitigation()) * get_value(Stat.DAMAGE_TAKEN)
	return maxi(1, roundi(reduced))


# --- Cálculo ------------------------------------------------------------------------

func _invalidate() -> void:
	_dirty = true
	changed.emit()


func _ensure() -> void:
	if _dirty:
		_recompute()


func _recompute() -> void:
	_dirty = false
	var flat := {}
	var percent := {}
	for modifiers: Array in _sources.values():
		for modifier: StatModifier in modifiers:
			if modifier == null:
				continue
			var bucket := percent if modifier.op == StatModifier.Op.PERCENT else flat
			bucket[modifier.stat] = bucket.get(modifier.stat, 0.0) + modifier.value
	_values.clear()
	var attributes := {}
	for attribute in Stat.ATTRIBUTES:
		var attribute_base := rules.attribute_at(attribute, level) + float(_allocated.get(attribute, 0))
		_attribute_base[attribute] = attribute_base
		attributes[attribute] = maxf(0.0, _apply(attribute, attribute_base, flat, percent))
		_values[attribute] = attributes[attribute]
	var derived := rules.derive(base, level, attributes, weapon_style)
	for stat: StringName in derived:
		_values[stat] = rules.clamp_stat(stat, _apply(stat, derived[stat], flat, percent))


static func _apply(stat: StringName, base_value: float, flat: Dictionary, percent: Dictionary) -> float:
	return (base_value + flat.get(stat, 0.0)) * (1.0 + percent.get(stat, 0.0))
