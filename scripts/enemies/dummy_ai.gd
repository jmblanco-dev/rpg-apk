class_name DummyAI
extends EnemyBrain
## Muñeco de entrenamiento: no ataca, no se mueve y no cae. Recupera la vida
## al dejar de recibir golpes y enseña el daño por segundo para comparar armas,
## habilidades y equipo sin riesgo (campo de entrenamiento de la Plaza).

## Segundos sin golpes antes de recuperarse y de dar el resumen.
const IDLE_RESET := 2.2
## Ventana de la medida de daño por segundo.
const WINDOW := 3.0

## Daño por segundo de la última tanda de golpes (0 si no hay).
var dps: float = 0.0
## Daño recibido en la tanda actual.
var burst_damage: int = 0

var _since_hit: float = 99.0
var _first_hit: float = 0.0
var _last_hit: float = 0.0
var _hits: Array = []  # [tiempo, daño]
var _time: float = 0.0
var _lean := SquashSpring.new(120.0, 6.0)


func setup(owner_enemy: Enemy) -> void:
	super.setup(owner_enemy)
	enemy.health.min_health = 1
	enemy.health.damaged.connect(_on_damaged)


func physics_tick(delta: float) -> Vector3:
	_time += delta
	_since_hit += delta
	# Nunca llega a caer: si baja mucho, se rellena.
	if enemy.health.get_ratio() < 0.5:
		enemy.health.heal(enemy.health.max_health)
	if _since_hit >= IDLE_RESET and burst_damage > 0:
		_report()
	var lean := _lean.tick(delta)
	var model := enemy.model as DummyModel
	if model and model.rig:
		model.rig.rotation = Vector3(lean.x, 0.0, lean.z)
	return Vector3.ZERO


func accepts_knockback() -> bool:
	return false


func stun(_duration: float) -> bool:
	return true


func _on_damaged(amount: int, from: Vector3) -> void:
	_since_hit = 0.0
	if burst_damage == 0:
		_first_hit = _time
	_last_hit = _time
	burst_damage += amount
	_hits.append([_time, amount])
	while not _hits.is_empty() and _time - float(_hits[0][0]) > WINDOW:
		_hits.pop_front()
	var total := 0
	for hit: Array in _hits:
		total += int(hit[1])
	dps = total / WINDOW
	var push := enemy.global_position - from
	push.y = 0.0
	if push.length_squared() > 0.001:
		var local := enemy.model.global_basis.inverse() * push.normalized()
		_lean.impulse(Vector3(local.z, 0, -local.x) * 2.5)


## Fin de la tanda: daño total y por segundo sobre el muñeco; vuelve a la vida entera.
func _report() -> void:
	# Del primer al último golpe (al menos 1 s, para que un golpe suelto no dispare la cifra).
	var seconds := maxf(_last_hit - _first_hit, 1.0)
	var per_second := burst_damage / seconds
	var top := enemy.global_position + Vector3(0, enemy.data.bar_height + 0.5, 0)
	CombatFX.floating_text(top, "%d daño · %d/s" % [burst_damage, roundi(per_second)], Color(1.0, 0.88, 0.45))
	burst_damage = 0
	_hits.clear()
	dps = 0.0
	enemy.health.heal(enemy.health.max_health)
