class_name GearAdvisor
extends RefCounted
## ¿Esta pieza te mejora de verdad? (v0.84.0). Antes «mejor que lo tuyo» miraba sólo la
## calidad y el nivel: a una pícara le ofrecía una coraza de Fuerza por ser Rara. Ahora se
## calculan tus estadísticas finales (CharacterStats) con la pieza puesta y con la de ahora,
## con el escalado de tu arma (la de tu clase, si la llevas: WeaponScaling), y se compara
## lo que pesa en combate:
##   ataque   = daño del arma × (1 + crítico × (precisión − 1)) × vel. de ataque ÷ √enfriamiento
##   aguante  = vida ÷ (1 − mitigación) ÷ daño recibido
##   valor    = 0,6 · ln(ataque nuevo / ataque) + 0,4 · ln(aguante nuevo / aguante)
## Se recomienda si el valor sube algo de verdad (MARGIN, 0,05 %: una pieza suelta mueve poco). Las armas siguen su regla propia
## (mismo tipo y más daño): cambiar de tipo es otra decisión.

const MARGIN := 0.0005
const OFFENSE_SHARE := 0.6
const TOUGHNESS_SHARE := 0.4


## Mejora relativa al ponerse `candidate` en lugar de lo que hay en su ranura (0 = igual).
static func gain(progression: CharacterProgression, candidate: GearItem) -> float:
	if progression == null or candidate == null or candidate.is_weapon():
		return 0.0
	var now := progression.stats
	var after := now.preview_with_source(CharacterProgression.SOURCE_EQUIPMENT, _modifiers_with(progression.inventory, candidate))
	var magic := _uses_magic(progression)
	return OFFENSE_SHARE * log(offense(after, magic) / offense(now, magic)) \
		+ TOUGHNESS_SHARE * log(toughness(after) / toughness(now))


## ¿Merece la pena ofrecerla? Ranura vacía o más valor para tu forma de luchar.
static func is_upgrade(progression: CharacterProgression, candidate: GearItem) -> bool:
	if candidate == null:
		return false
	var current := progression.inventory.get_equipped(candidate.slot()) if progression else null
	if current == null:
		return true
	if candidate.is_weapon():
		return candidate.weapon.style == current.weapon.style and candidate.weapon_damage() > current.weapon_damage()
	return gain(progression, candidate) > MARGIN


static func offense(stats: CharacterStats, magic: bool) -> float:
	var damage := stats.get_value(Stat.MAGIC_DAMAGE) if magic else \
		stats.get_value(Stat.PHYSICAL_DAMAGE) + stats.get_value(Stat.ON_HIT_MAGIC) * stats.get_value(Stat.MAGIC_DAMAGE) * stats.get_value(Stat.EFFECT_POWER)
	var crit := clampf(stats.get_value(Stat.CRIT_CHANCE), 0.0, 1.0)
	var per_hit := damage * (1.0 + crit * maxf(0.0, stats.get_value(Stat.CRIT_DAMAGE) - 1.0))
	return maxf(0.001, per_hit * maxf(0.1, stats.get_value(Stat.ATTACK_SPEED)) / sqrt(maxf(0.1, stats.get_value(Stat.COOLDOWN))))


static func toughness(stats: CharacterStats) -> float:
	var taken := maxf(0.05, (1.0 - stats.get_mitigation()) * maxf(0.05, stats.get_value(Stat.DAMAGE_TAKEN)))
	return maxf(1.0, stats.get_value(Stat.MAX_HEALTH)) / taken


static func _uses_magic(progression: CharacterProgression) -> bool:
	var weapon := progression.inventory.get_equipped(GearSlot.Slot.WEAPON)
	return weapon != null and weapon.weapon != null and weapon.weapon.is_magic()


## Modificadores del equipo con `candidate` en su ranura (las bonificaciones de conjunto,
## como están ahora: es una aproximación).
static func _modifiers_with(inventory: HeroInventory, candidate: GearItem) -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	var slot := candidate.slot()
	for equipped_slot: int in inventory.equipped:
		if equipped_slot != slot:
			result.append_array((inventory.equipped[equipped_slot] as GearItem).modifiers())
	result.append_array(candidate.modifiers())
	result.append_array(inventory.set_modifiers())
	return result
