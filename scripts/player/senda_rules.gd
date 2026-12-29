class_name SendaRules
extends RefCounted
## Las reglas de las sendas (docs/TALENTS.md): lo que cambia en el golpe básico y en el
## combate del héroe al aprender el primer nodo de una senda (SendaData.rule_talent).
## Cada senda tiene UNA regla, y están todas aquí, una al lado de otra, para poder
## compararlas y equilibrarlas de un vistazo. Los números son constantes de esta clase.
##
## PlayerCombat.deal_damage pregunta aquí por el multiplicador y el crítico extra de cada
## golpe y avisa de los que entran; Player avisa de bloqueos, golpes recibidos, esquivas
## y habilidades. La senda activa es la del arma equipada: con otra arma, ninguna.

const ASCUA := &"st_ascua"
const ESCARCHA := &"st_escarcha"
const BALUARTE := &"sw_baluarte"
const JUICIO := &"sw_juicio"
const FURIA := &"gs_furia"
const COLOSO := &"gs_coloso"
const VENENO := &"dg_veneno"
const SOMBRA := &"dg_sombra"
const HALCON := &"bw_halcon"
const ZARZA := &"bw_zarza"

# --- Bastón ---
## Escarcha: daño extra a un enemigo enfriado (con alguna carga) y a uno congelado, y
## segundos mínimos entre dos cargas al mismo enemigo (un rayo de doce golpes no congela en
## medio segundo). El extra a enfriados es lo que la senda da contra un jefe, que casi no
## se congela: sin él no aportaba nada en esas peleas (bot, AUDIT_V1 §44).
const CHILLED_BONUS := 0.10
const FROZEN_BONUS := 0.30
const CHILL_INTERVAL := 0.5
# --- Espada y escudo ---
## Baluarte: bloqueo extra, vida que cura cada bloqueo y golpe que devuelve (× arma).
const BALUARTE_BLOCK := 0.10
const BALUARTE_HEAL := 0.04
const BALUARTE_REFLECT := 1.0
## Baluarte, forma del muro: golpe que devuelve cada golpe recibido mientras dura.
const THORNS_REFLECT := 0.8
const REFLECT_RANGE := 3.5
## Juicio: daño extra del golpe cargado, segundos que dura la carga y daño extra a un
## enemigo aturdido.
const SENTENCE_BONUS := 1.0
const SENTENCE_TIME := 5.0
const STUNNED_BONUS := 0.25
# --- Mandoble ---
## Furia: daño extra por vida que falta (tope) y robo de vida de los básicos bajo la mitad.
const FURY_PER_MISSING := 0.6
const FURY_MAX := 0.30
const FURY_LIFESTEAL := 0.05
const FURY_LIFESTEAL_BELOW := 0.5
const RAGE_BEAT := 0.9
## Coloso: segundos mínimos entre dos Brechas al mismo enemigo.
const BREACH_INTERVAL := 0.4
# --- Dagas ---
## Veneno: daño de la detonación por carga (× arma) y segundos mínimos entre dos
## detonaciones al mismo enemigo. Sin ese mínimo, una habilidad de varios golpes que además
## envenena (el Abanico ponzoñoso: cinco cuchillas) detonaba con cada cuchilla las cargas
## que acababa de dejar la anterior.
const DETONATION_PER_STACK := 0.4
const DETONATION_INTERVAL := 1.0
## Sombra: segundos que dura la ventana tras rodar y daño extra del golpe (crítico seguro).
const SHADOW_TIME := 3.0
const SHADOW_BONUS := 0.5
# --- Arco ---
## Halcón: daño extra por flecha seguida al mismo enemigo, tope y segundos sin disparar
## que lo apagan.
const FOCUS_PER_STACK := 0.08
const FOCUS_MAX := 5
const FOCUS_TIME := 4.0
## Zarza: cada cuántas flechas estalla una, radio, daño (× arma) y segundos de raíz.
const THORN_EVERY := 4
const THORN_RADIUS := 2.4
const THORN_DAMAGE := 0.6
const THORN_ROOT := 0.8

var _player: Player
var _senda: SendaData
var _dirty := true
## El golpe en curso lo da la propia regla (devolver daño, estallido de zarza): no vuelve
## a disparar reglas.
var _busy := false

var _sentence_left := 0.0
var _shadow_left := 0.0
var _thorns_left := 0.0
## Furia: bajo la mitad de vida (la regla cura) y segundos hasta el próximo latido del arma.
var _raging := false
var _rage_beat := 0.0
var _focus_id := 0
var _focus_stacks := 0
var _focus_left := 0.0
var _arrows := 0
## Reloj de juego de las reglas y cuándo se detonó a cada enemigo (id de instancia).
var _clock := 0.0
var _detonated: Dictionary = {}


func setup(player: Player) -> void:
	_player = player
	if player.progression:
		player.progression.talents_changed.connect(refresh)
		player.progression.weapon_changed.connect(func(_id: StringName) -> void: refresh())
		player.progression.equipment_changed.connect(refresh)


## Hay que volver a mirar la senda (talentos o arma han cambiado).
func refresh() -> void:
	_dirty = true


## La senda activa con el arma equipada (o null).
func current() -> SendaData:
	if _dirty:
		_dirty = false
		var data := _player.equipment.get_weapon_data() if _player and _player.equipment else null
		var next: SendaData = null
		if data and _player.progression:
			next = _player.progression.talents.active_senda(data.style)
		if next != _senda:
			_reset()
		_senda = next
	return _senda


func current_id() -> StringName:
	var senda := current()
	return senda.id if senda else &""


func _reset() -> void:
	_raging = false
	_sentence_left = 0.0
	_shadow_left = 0.0
	_thorns_left = 0.0
	_focus_id = 0
	_focus_stacks = 0
	_focus_left = 0.0
	_arrows = 0
	_detonated.clear()


# --- Estado de la regla (interfaz y tests) ------------------------------------------

func sentence_ready() -> bool:
	return _sentence_left > 0.0


func shadow_ready() -> bool:
	return _shadow_left > 0.0


func thorns_active() -> bool:
	return _thorns_left > 0.0


func focus_stacks() -> int:
	return _focus_stacks


## Cargas de la regla para el indicador del héroe (HeroPanel): [actuales, máximo]. Sin
## nada que enseñar, [0, 0].
func charge() -> Vector2i:
	match current_id():
		JUICIO:
			return Vector2i(1 if sentence_ready() else 0, 1)
		SOMBRA:
			return Vector2i(1 if shadow_ready() else 0, 1)
		HALCON:
			return Vector2i(_focus_stacks, FOCUS_MAX)
		ZARZA:
			return Vector2i(_arrows, THORN_EVERY - 1)
	return Vector2i.ZERO


# --- Preguntas de PlayerCombat.deal_damage ------------------------------------------

## Multiplicador del daño de este golpe.
func damage_multiplier(enemy: Enemy, from_skill: bool) -> float:
	match current_id():
		ESCARCHA:
			var status := EnemyStatus.peek(enemy)
			if status == null:
				return 1.0
			if status.is_frozen():
				return 1.0 + FROZEN_BONUS
			return 1.0 + CHILLED_BONUS if status.has(EnemyStatus.Kind.CHILL) else 1.0
		JUICIO:
			var scale := 1.0 + STUNNED_BONUS if enemy.is_stunned() else 1.0
			if not from_skill and _sentence_left > 0.0:
				scale *= 1.0 + SENTENCE_BONUS
			return scale
		FURIA:
			return 1.0 + fury_bonus(_player.health.get_ratio())
		SOMBRA:
			return 1.0 + SHADOW_BONUS if not from_skill and _shadow_left > 0.0 else 1.0
		HALCON:
			return 1.0 + FOCUS_PER_STACK * _focus_stacks if enemy.get_instance_id() == _focus_id else 1.0
	return 1.0


## Daño extra de la Furia con esa fracción de vida (0–1).
static func fury_bonus(health_ratio: float) -> float:
	return minf(FURY_MAX, FURY_PER_MISSING * (1.0 - clampf(health_ratio, 0.0, 1.0)))


## Probabilidad de crítico que se suma en este golpe (1 = seguro).
func crit_bonus(_enemy: Enemy, from_skill: bool) -> float:
	if current_id() == SOMBRA and not from_skill and _shadow_left > 0.0:
		return 1.0
	return 0.0


## Un golpe del héroe ha entrado (`damage` ya aplicado; el enemigo puede haber muerto).
func on_hit(enemy: Enemy, damage: int, from_skill: bool) -> void:
	if _busy:
		return
	var combat := _player.combat
	match current_id():
		ASCUA:
			combat.apply_status(enemy, EnemyStatus.Kind.BURN)
		ESCARCHA:
			var status := EnemyStatus.of(enemy)
			if status and status.since(EnemyStatus.Kind.CHILL) >= CHILL_INTERVAL:
				combat.apply_status(enemy, EnemyStatus.Kind.CHILL)
		JUICIO:
			if not from_skill and _sentence_left > 0.0:
				_sentence_left = 0.0
				_spark(enemy, "¡Sentencia!")
		FURIA:
			if not from_skill and _player.health.get_ratio() < FURY_LIFESTEAL_BELOW:
				_player.health.heal(maxi(1, roundi(damage * FURY_LIFESTEAL)))
				# v1.0.1: la vida que vuelve se ve.
				CombatFX.burst(_player.global_position + Vector3(0, 1.0, 0), _color() * 1.3, 6, 2.2, 0.1, 0.4, 3.0, 180.0)
		COLOSO:
			var status := EnemyStatus.of(enemy)
			if not from_skill and status and status.since(EnemyStatus.Kind.BREACH) >= BREACH_INTERVAL:
				combat.apply_status(enemy, EnemyStatus.Kind.BREACH)
		VENENO:
			if from_skill:
				_detonate(enemy)
			else:
				combat.apply_status(enemy, EnemyStatus.Kind.POISON)
		SOMBRA:
			if not from_skill and _shadow_left > 0.0:
				_shadow_left = 0.0
				_spark(enemy, "")
		HALCON:
			if not from_skill:
				_focus(enemy)
		ZARZA:
			if not from_skill:
				_arrows += 1
				if _arrows >= THORN_EVERY:
					_arrows = 0
					_thorn_burst(enemy)


# --- Avisos de Player ---------------------------------------------------------------

## Probabilidad de bloqueo que se suma a la de la Guardia.
func block_bonus() -> float:
	return BALUARTE_BLOCK if current_id() == BALUARTE else 0.0


func on_block(source_position: Vector3) -> void:
	match current_id():
		BALUARTE:
			_player.health.heal(maxi(1, roundi(_player.health.max_health * BALUARTE_HEAL)))
			_reflect(source_position, BALUARTE_REFLECT)
		JUICIO:
			_charge_sentence()


## El héroe ha recibido un golpe que no bloqueó.
func on_damaged(source_position: Vector3) -> void:
	if current_id() == BALUARTE and _thorns_left > 0.0:
		_reflect(source_position, THORNS_REFLECT)


func on_dodge() -> void:
	if current_id() == SOMBRA:
		_charge_shadow()


## Una habilidad empieza: las que cargan la regla (WeaponSkill.rule_charge) lo hacen aquí.
func on_skill_started(skill: WeaponSkill) -> void:
	if skill == null or not skill.rule_charge:
		return
	match current_id():
		BALUARTE:
			_thorns_left = maxf(float(skill.get(&"buff_duration")) if &"buff_duration" in skill else 0.0, 4.0)
		JUICIO:
			_charge_sentence()
		SOMBRA:
			_charge_shadow()
		HALCON:
			if _player.combat.has_valid_target():
				_focus_id = _player.combat.target.get_instance_id()
				_focus_stacks = FOCUS_MAX
				_focus_left = FOCUS_TIME + 2.0


func tick(delta: float) -> void:
	_clock += delta
	_sentence_left = maxf(0.0, _sentence_left - delta)
	_shadow_left = maxf(0.0, _shadow_left - delta)
	_thorns_left = maxf(0.0, _thorns_left - delta)
	_tick_rage(delta)
	if _focus_left > 0.0:
		_focus_left -= delta
		if _focus_left <= 0.0:
			_focus_id = 0
			_focus_stacks = 0


## v1.0.1: Furia bajo la mitad de vida: se anuncia una vez y el mandoble late en rojo.
func _tick_rage(delta: float) -> void:
	var health := _player.health
	var raging := current_id() == FURIA and not health.is_dead and health.get_ratio() < FURY_LIFESTEAL_BELOW
	if raging and not _raging:
		_rage_beat = 0.0
		CombatFX.floating_text(_player.global_position + Vector3(0, 2.4, 0), "¡Furia!", _color())
		CombatFX.shockwave(Vector3(_player.global_position.x, 0.0, _player.global_position.z), Color(_color(), 0.8), 1.6, 0.3)
	_raging = raging
	if not raging:
		return
	_rage_beat -= delta
	if _rage_beat <= 0.0:
		_rage_beat = RAGE_BEAT
		_player.model.glow_weapon(_color(), RAGE_BEAT * 0.55)


# --- Piezas -------------------------------------------------------------------------

func _color() -> Color:
	return _senda.color if _senda else Color.WHITE


func _charge_sentence() -> void:
	if _sentence_left <= 0.0:
		CombatFX.floating_text(_player.global_position + Vector3(0, 2.4, 0), "Sentencia lista", _color())
	_sentence_left = SENTENCE_TIME
	_player.model.glow_weapon(_color(), 0.6)


func _charge_shadow() -> void:
	_shadow_left = SHADOW_TIME
	_player.model.glow_weapon(_color(), 0.6)


## Chispas del color de la senda en el enemigo (golpe cargado que se gasta).
func _spark(enemy: Enemy, text: String) -> void:
	if not is_instance_valid(enemy):
		return
	var at := enemy.global_position + Vector3(0, enemy.get_bar_height() * 0.6, 0)
	CombatFX.burst(at, _color() * 1.4, 12, 5.0, 0.12, 0.4, -6.0, 140.0)
	CombatFX.impact_ring(at, Color(_color(), 0.85), 1.1, 0.16)
	if text != "":
		CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.get_bar_height() + 0.9, 0), text, _color())


## Halcón: cada flecha seguida al mismo enemigo sube el daño; otro enemigo, vuelta a empezar.
func _focus(enemy: Enemy) -> void:
	var id := enemy.get_instance_id()
	if id == _focus_id:
		if _focus_stacks < FOCUS_MAX:
			_focus_stacks += 1
			if _focus_stacks == FOCUS_MAX:
				CombatFX.floating_text(_player.global_position + Vector3(0, 2.4, 0), "¡Ojo de halcón!", _color())
	else:
		_focus_id = id
		_focus_stacks = 1
	_focus_left = FOCUS_TIME


## Veneno: una habilidad gasta las cargas del enemigo en un golpe de daño.
func _detonate(enemy: Enemy) -> void:
	var status := EnemyStatus.peek(enemy)
	if status == null or not enemy.is_alive():
		return
	var id := enemy.get_instance_id()
	if _clock - float(_detonated.get(id, -INF)) < DETONATION_INTERVAL:
		return
	var stacks := status.consume(EnemyStatus.Kind.POISON)
	var weapon := _player.equipment.weapon
	if stacks <= 0 or weapon == null:
		return
	if _detonated.size() > 64:
		_detonated.clear()
	_detonated[id] = _clock
	var amount := _player.stats.outgoing_damage(weapon.get_damage() * DETONATION_PER_STACK * stacks, false, CharacterStats.DamageKind.PHYSICAL)
	if enemy.take_status_damage(amount, _color()) > 0:
		_spark(enemy, "¡Detonación!" if stacks >= 3 else "")


## Zarza: la flecha estalla en espinas: daña alrededor y enraíza al que alcanzó.
func _thorn_burst(enemy: Enemy) -> void:
	if not is_instance_valid(enemy):
		return
	var center := enemy.global_position
	_busy = true
	for other in _player.combat.enemies_in_radius(center, THORN_RADIUS):
		if other != enemy:
			_player.combat.deal_damage(other, THORN_DAMAGE, 1.0, center, -1, true)
	if enemy.is_alive():
		_player.combat.deal_damage(enemy, THORN_DAMAGE, 0.0, center, -1, true)
	_busy = false
	if enemy.is_alive():
		enemy.stun(THORN_ROOT * _player.stats.get_value(Stat.IMPACT), "¡Enraizado!")
	CombatFX.shockwave(Vector3(center.x, 0.0, center.z), Color(_color(), 0.85), THORN_RADIUS, 0.25)
	CombatFX.streaks(center + Vector3(0, 0.3, 0), _color() * 1.2, 10, 7.0, 0.5, 0.22, 85.0)


## Devuelve un golpe al enemigo más cercano al punto del que vino (cuerpo a cuerpo: un
## proyectil lanzado de lejos no devuelve nada).
func _reflect(source_position: Vector3, multiplier: float) -> void:
	if _busy:
		return
	var best: Enemy = null
	var best_distance := REFLECT_RANGE
	for enemy in _player.combat.enemies_in_radius(_player.global_position, REFLECT_RANGE):
		var distance := TargetFinder.flat_distance(enemy.global_position, source_position)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	if best == null:
		return
	# v1.0.1: el golpe devuelto sale del escudo hacia el que pegó.
	var toward := best.global_position - _player.global_position
	toward.y = 0.0
	if toward.length_squared() > 0.01:
		CombatFX.slash(_player.global_position + Vector3(0, 0.7, 0), toward.normalized(), clampf(toward.length(), 1.4, 2.6), 100.0, _color())
	_busy = true
	_player.combat.deal_damage(best, multiplier, 3.0, _player.global_position, -1, true)
	_busy = false
	_spark(best, "")
