class_name PlayerSkill
extends Node
## Habilidades del arma equipada: secundaria (enfriamiento corto) y principal
## (la fuerte, enfriamiento largo). Comprueba enfriamiento, energía y
## resistencia, crea el SkillAction de la habilidad y lo avanza.
## Sólo una habilidad a la vez; mientras dura, el ataque automático y la
## esquiva esperan.

enum Slot { SECONDARY, MAIN }

signal skill_started(skill: WeaponSkill, slot: Slot)
signal skill_ended
## No se pudo usar (enfriamiento, energía…): feedback en el HUD.
signal skill_failed(reason: String, slot: Slot)

var action: SkillAction

var _player: Player
var _cooldown_left: Array[float] = [0.0, 0.0]
var _cooldown_total: Array[float] = [1.0, 1.0]


func setup(player: Player) -> void:
	_player = player


## La habilidad de esa ranura, ya con la variante elegida si la hay (la abre su talento).
func get_skill(slot: Slot = Slot.SECONDARY) -> WeaponSkill:
	var data := _player.equipment.get_weapon_data()
	if data == null:
		return null
	if _player.progression == null:
		return data.get_skill(slot)
	# La elegida en esa ranura para este arma (SkillLoadout). Las variantes sólo
	# existen para las iniciales del arma.
	var chosen := _player.progression.loadout.resolve(data, slot)
	if chosen == data.get_skill(slot):
		chosen = _player.progression.mastery.resolve_skill(data.style, slot, chosen)
	if chosen == null:
		return null
	# v1.0: la forma de su senda (docs/TALENTS.md), si el nodo que la da está activo. No se
	# elige: mientras sigas la senda, la habilidad se lanza transformada.
	var form := _player.progression.talents.active_form(data.style, chosen.id, slot)
	return form.apply(chosen) if form else chosen


func is_active() -> bool:
	return action != null and not action.finished


func locks_movement() -> bool:
	return is_active() and action.locks_movement


func get_velocity() -> Vector3:
	return action.velocity if is_active() else Vector3.ZERO


## Multiplicador de la velocidad del joystick durante una habilidad que deja moverse.
func get_move_multiplier() -> float:
	return action.move_multiplier if is_active() else 1.0


func get_cooldown_ratio(slot: Slot = Slot.SECONDARY) -> float:
	return clampf(_cooldown_left[slot] / _cooldown_total[slot], 0.0, 1.0) if _cooldown_left[slot] > 0.0 else 0.0


func get_cooldown_left(slot: Slot = Slot.SECONDARY) -> float:
	return _cooldown_left[slot]


func has_energy_for_skill(slot: Slot = Slot.SECONDARY) -> bool:
	var skill := get_skill(slot)
	return skill != null and _player.energy >= skill.get_energy_cost(_player.stats)


## "" si se puede usar ya; si no, el motivo (para tests y feedback).
func check_use(slot: Slot = Slot.SECONDARY) -> String:
	var skill := get_skill(slot)
	if skill == null:
		return "Este arma no tiene habilidad"
	if _player.health.is_dead:
		return "Sin vida"
	if is_active() or _player.dodge.is_active:
		return "Ocupado"
	if _cooldown_left[slot] > 0.0:
		return "En enfriamiento"
	if _player.energy < skill.get_energy_cost(_player.stats):
		return "Sin maná"
	if _player.stamina < skill.stamina_cost:
		return "Sin resistencia"
	return skill.can_start(_player)


func try_use(slot: Slot = Slot.SECONDARY) -> bool:
	var problem := check_use(slot)
	if not problem.is_empty():
		skill_failed.emit(problem, slot)
		return false
	var skill := get_skill(slot)
	_player.consume_energy(skill.get_energy_cost(_player.stats))
	if skill.stamina_cost > 0.0:
		_player.consume_stamina(skill.stamina_cost)
	# Intelecto acorta los enfriamientos (Stat.COOLDOWN) y la maestría del arma también
	# (CharacterProgression.skill_cooldown, prompt 5).
	var mastery_factor := _player.progression.skill_cooldown(_player.equipment.get_weapon_data().style) if _player.progression else 1.0
	_cooldown_total[slot] = maxf(0.01, skill.cooldown * _player.stats.get_value(Stat.COOLDOWN) * mastery_factor)
	_cooldown_left[slot] = _cooldown_total[slot]
	_player.combat.cancel_attack()
	action = skill.start(_player)
	PerfMonitor.mark(&"habilidad")
	skill_started.emit(skill, slot)
	return true


func tick(delta: float) -> void:
	for slot in _cooldown_left.size():
		_cooldown_left[slot] = maxf(0.0, _cooldown_left[slot] - delta)
	if action == null:
		return
	action.tick(delta)
	if action.finished:
		action = null
		skill_ended.emit()


## Interrumpe la habilidad en curso (muerte, cambio de arma).
func cancel() -> void:
	if action != null:
		action.cancel()
		action = null
		skill_ended.emit()


## Sin habilidad en curso ni enfriamientos pendientes (pruebas y reaparición). Al cambiar
## de arma sólo se cancela la habilidad: los enfriamientos se conservan (v1.0).
func reset() -> void:
	cancel()
	for slot in _cooldown_left.size():
		_cooldown_left[slot] = 0.0
