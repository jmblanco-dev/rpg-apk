class_name GearPassiveRunner
extends RefCounted
## Hace funcionar las pasivas del equipo puesto (Arma, Guantes, Collar, Anillo) y el
## efecto de 6 piezas de los conjuntos avanzados (HeroInventory.set_effects).
## El jugador le avisa de lo que pasa (golpe, crítico, derrota, daño, esquiva,
## habilidad, bloqueo); cada pasiva con ese disparador, fuera de enfriamiento, tira su
## probabilidad y aplica su efecto. Las subidas temporales van a CharacterStats
## como la fuente SOURCE (se quitan al acabar). Sin nodos: se prueba sin escena.

const SOURCE := &"gear_passives"
const SLOTS := [GearSlot.Slot.WEAPON, GearSlot.Slot.HANDS, GearSlot.Slot.NECK, GearSlot.Slot.RING]

## Se activó una pasiva (para avisos y efectos).
signal triggered(passive: GearPassive)

var rng := RandomNumberGenerator.new()

var _stats: CharacterStats
## Recibe la fracción de vida máxima a curar.
var _heal: Callable
## Recibe los puntos de energía a recuperar.
var _energy: Callable
## Devuelve la fracción de vida que queda (para las pasivas con `below_health`).
var _health_fraction: Callable
## Activas: [{passive, tier}]
var _active: Array[Dictionary] = []
## id → segundos de enfriamiento restantes
var _cooldowns: Dictionary = {}
## id → {stat, value, left}
var _buffs: Dictionary = {}


func setup(stats: CharacterStats, heal: Callable = Callable(), energy: Callable = Callable(), health_fraction: Callable = Callable()) -> void:
	_stats = stats
	_heal = heal
	_energy = energy
	_health_fraction = health_fraction
	rng.randomize()


## Vuelve a mirar el equipo puesto. Los enfriamientos se conservan (quitar y
## poner no sirve para saltárselos); las subidas de piezas que ya no están, se van.
func rebuild(inventory: HeroInventory) -> void:
	_active.clear()
	var ids: Array[StringName] = []
	for slot: int in SLOTS:
		var item := inventory.get_equipped(slot) if inventory else null
		var passive := GearPassiveCatalog.active_for(item)
		if passive:
			_active.append({"passive": passive, "tier": GearPassive.tier(item.quality)})
			ids.append(passive.id)
	if inventory:
		for entry: Dictionary in inventory.set_effects():
			_active.append(entry)
			ids.append((entry["passive"] as GearPassive).id)
	for id: StringName in _buffs.keys():
		if not ids.has(id):
			_buffs.erase(id)
	_apply_buffs()


func active_passives() -> Array[GearPassive]:
	var list: Array[GearPassive] = []
	for entry in _active:
		list.append(entry["passive"])
	return list


func is_buff_active(id: StringName) -> bool:
	return _buffs.has(id)


func cooldown_left(id: StringName) -> float:
	return float(_cooldowns.get(id, 0.0))


## Avisa de algo que ha pasado. Devuelve cuántas pasivas se activaron.
func notify(trigger: GearPassive.Trigger) -> int:
	var count := 0
	for entry in _active:
		var passive: GearPassive = entry["passive"]
		var t: int = entry["tier"]
		if passive.trigger != trigger or cooldown_left(passive.id) > 0.0:
			continue
		if passive.below_health > 0.0 and _health_fraction.is_valid() and float(_health_fraction.call()) >= passive.below_health:
			continue
		if rng.randf() >= passive.chance(t):
			continue
		_cooldowns[passive.id] = passive.cooldown(t)
		_fire(passive, t)
		count += 1
	return count


func tick(delta: float) -> void:
	for id: StringName in _cooldowns.keys():
		var left := float(_cooldowns[id]) - delta
		if left > 0.0:
			_cooldowns[id] = left
		else:
			_cooldowns.erase(id)
	var expired := false
	for id: StringName in _buffs.keys():
		_buffs[id]["left"] = float(_buffs[id]["left"]) - delta
		if float(_buffs[id]["left"]) <= 0.0:
			_buffs.erase(id)
			expired = true
	if expired:
		_apply_buffs()


## Al morir o reiniciar: sin subidas ni enfriamientos.
func reset() -> void:
	_cooldowns.clear()
	_buffs.clear()
	_apply_buffs()


func _fire(passive: GearPassive, t: int) -> void:
	match passive.effect:
		GearPassive.Effect.BUFF:
			_buffs[passive.id] = {"stat": passive.stat, "value": passive.value(t), "left": passive.duration(t)}
			_apply_buffs()
		GearPassive.Effect.HEAL:
			if _heal.is_valid():
				_heal.call(passive.value(t))
		GearPassive.Effect.ENERGY:
			if _energy.is_valid():
				_energy.call(passive.value(t))
	triggered.emit(passive)


func _apply_buffs() -> void:
	if _stats == null:
		return
	if _buffs.is_empty():
		_stats.clear_source(SOURCE)
		return
	var modifiers: Array[StatModifier] = []
	for id: StringName in _buffs:
		modifiers.append(StatModifier.make(_buffs[id]["stat"], float(_buffs[id]["value"])))
	_stats.set_source(SOURCE, modifiers)
