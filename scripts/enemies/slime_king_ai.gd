class_name SlimeKingAI
extends SlimeAI
## IA propia del Rey Limo (v1.0). Antes era un limo grande: un salto y un empujón, y caía
## sin enseñar nada suyo. Conserva el salto en plancha y el topetazo del limo, y añade:
##
##   · Salto triple: cada CHAIN_EVERY ataques (cada 2 enfurecido, BossPhase.RATIO) encadena
##     tres saltos marcados; el 2.º y el 3.º se preparan más deprisa (CHAIN_WINDUP). Tras
##     el último se queda aplastado CHAIN_END_RECOVER s: la gran ventana para pegarle.
##   · Ola de lodo: si el héroe se queda lejos FAR_TIME s (arco, bastón), se infla y suelta
##     un anillo que crece hasta WAVE_RADIUS. Se esquiva rodando a través de él o
##     acercándose antes. Castiga quedarse a distancia sin moverse; no persigue al melé.
##   · Un aturdimiento corta el salto triple y la ola.

const CHAIN_EVERY := 3
const CHAIN_EVERY_ENRAGED := 2
const CHAIN_LEAPS := 3
const CHAIN_WINDUP := 0.7
const CHAIN_RECOVER := 0.2
const CHAIN_END_RECOVER := 1.8
const FAR_TIME := 2.0
const WAVE_WINDUP := 1.0
const WAVE_TIME := 1.3
const WAVE_RADIUS := 9.0
const WAVE_WIDTH := 0.8
const WAVE_DAMAGE := 0.7
const WAVE_COOLDOWN := 9.0
const WAVE_COOLDOWN_ENRAGED := 6.0
const WAVE_COLOR := Color(0.75, 1.0, 0.6, 0.9)

## Saltos que quedan del salto triple en curso (0 = ninguno).
var chain_left := 0
## La preparación en curso es la de la ola (no un salto).
var wave_charging := false
var _attacks := 0
var _far := 0.0
var _wave_cooldown := 4.0
## Tiempo desde que salió la ola (-1 = no hay ola).
var _wave_time := -1.0
var _wave_hit := false
var _wave_center := Vector3.ZERO


func enraged() -> bool:
	return enemy.health.get_ratio() <= BossPhase.RATIO


func physics_tick(delta: float) -> Vector3:
	_wave_cooldown -= delta
	_tick_wave(delta)
	if state == State.CHASE:
		var player := find_player()
		if player:
			_far = _far + delta if _distance_to(player) > enemy.data.attack_trigger_range + 1.0 else 0.0
			if _far >= FAR_TIME and _wave_cooldown <= 0.0 and chain_left == 0:
				_begin_wave()
				return Vector3.ZERO
	return super.physics_tick(delta)


func stun(duration: float) -> bool:
	if not super.stun(duration):
		return false
	chain_left = 0
	wave_charging = false
	return true


# --- Salto triple ---------------------------------------------------------------------------

func _begin_windup(player: Player) -> void:
	wave_charging = false
	if chain_left == 0:
		_attacks += 1
		if _attacks % (CHAIN_EVERY_ENRAGED if enraged() else CHAIN_EVERY) == 0:
			chain_left = CHAIN_LEAPS
	elif chain_left < CHAIN_LEAPS:
		windup_time = CHAIN_WINDUP
		_custom_windup = true
	super._begin_windup(player)


func _impact() -> void:
	super._impact()
	if chain_left <= 0:
		return
	chain_left -= 1
	if chain_left > 0:
		# El siguiente salto sale en cuanto el héroe esté a tiro.
		recover_duration = CHAIN_RECOVER
		_cooldown = 0.0
	else:
		recover_duration = CHAIN_END_RECOVER


# --- Ola de lodo ----------------------------------------------------------------------------

func _begin_wave() -> void:
	_far = 0.0
	wave_charging = true
	windup_time = WAVE_WINDUP
	# Mira al frente mientras se infla (WINDUP gira hacia _leap_to).
	_leap_to = enemy.global_position + enemy.model.global_basis.z * 0.5
	_telegraph.global_position = enemy.global_position + Vector3(0, 0.05, 0)
	_telegraph.set_instance_shader_parameter(&"fill", 0.02)
	_telegraph.visible = true
	CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.6, 0), "¡Ola de lodo!", WAVE_COLOR)
	_set_state(State.WINDUP)


func _windup_done() -> void:
	if wave_charging:
		_release_wave()
	else:
		super._windup_done()


func _release_wave() -> void:
	wave_charging = false
	_telegraph.visible = false
	_wave_center = _flat(enemy.global_position)
	_wave_time = 0.0
	_wave_hit = false
	_wave_cooldown = WAVE_COOLDOWN_ENRAGED if enraged() else WAVE_COOLDOWN
	CombatFX.shockwave(enemy.global_position, WAVE_COLOR, WAVE_RADIUS, WAVE_TIME)
	CombatFX.shake(0.25)
	recover_duration = 0.9
	_cooldown = 1.0
	_set_state(State.RECOVER)


## Radio de la ola ahora mismo: sigue la misma curva que el anillo que se ve
## (CombatFX.shockwave: salida cúbica).
func wave_radius() -> float:
	if _wave_time < 0.0:
		return -1.0
	var t := clampf(_wave_time / WAVE_TIME, 0.0, 1.0)
	return WAVE_RADIUS * (1.0 - pow(1.0 - t, 3.0))


func _tick_wave(delta: float) -> void:
	if _wave_time < 0.0:
		return
	_wave_time += delta
	var player := find_player()
	if player and not _wave_hit:
		var distance := TargetFinder.flat_distance(_wave_center, player.global_position)
		if absf(distance - wave_radius()) <= WAVE_WIDTH:
			_wave_hit = true
			player.receive_hit(maxi(1, roundi(enemy.data.attack_damage * WAVE_DAMAGE)), _wave_center, enemy.data.attack_knockback * 0.5)
	if _wave_time >= WAVE_TIME:
		_wave_time = -1.0
