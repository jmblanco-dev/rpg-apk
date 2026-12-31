class_name Enemy
extends CharacterBody3D
## Base común de todos los enemigos: vida, retroceso, reacción a golpes,
## muerte y efectos. El comportamiento lo aporta el nodo hijo `AI`
## (un EnemyBrain) y el aspecto el nodo `Model`.

signal died(enemy: Enemy)
## Recibió un golpe. `push`: dirección horizontal (unitaria) en la que le empuja.
signal hit_reacted(push: Vector3, critical: bool)

@export var data: EnemyData

@onready var health: HealthComponent = $Health
@onready var model: Node3D = $Model
@onready var brain: EnemyBrain = $AI

## Coraza (v0.56.0): parte del daño que para (0–1). La rompe la savia (`break_armor`).
var armor := 0.0
var _armor_broken := 0.0
var _armor_note := 0.0
var _knockback: Vector3 = Vector3.ZERO
## Lo sólido del decorado contra lo que chocó en el último paso de física: normales en el
## plano, del estorbo hacia el enemigo (v1.0, `EnemyBrain.steer`). El héroe y los demás
## enemigos no cuentan.
var world_contacts: Array[Vector3] = []
var _dead: bool = false
var _pop_tween: Tween
## Bajas recientes (tiempo en ms): para saber si una muerte cierra una pelea de verdad.
static var _recent_kills: Array[int] = []


func _ready() -> void:
	if data == null:
		data = EnemyData.new()
	var hero := get_tree().get_first_node_in_group(&"player") as Player
	if hero:
		data = EnemyScaling.apply(data, hero.level.level)
	add_to_group(&"enemies")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	# v0.85.0: no suben a las lomas (barrera al pie de cada rampa, Ground).
	health.setup(data.max_health)
	health.died.connect(_on_died)
	if model.has_method("apply_data"):
		model.call("apply_data", data)
	brain.setup(self)
	# v0.76.0: los jefes tienen segunda fase (BossPhase).
	if data.rank == EnemyData.Rank.BOSS:
		boss_phase = BossPhase.new()
		boss_phase.setup(self)
		add_child(boss_phase)
	elif data.leader:
		leader_slam = LeaderSlam.new()
		leader_slam.setup(self)
		add_child(leader_slam)
	if data.affix != &"":
		elite = EliteAffix.new()
		elite.setup(self)
		add_child(elite)
	_play_spawn()


var boss_phase: BossPhase
## v1.0: estados de las sendas (Quemadura, Escarcha, Veneno, Brecha). Se crea al ponerle
## el primero (EnemyStatus.of): un enemigo sin estados no tiene nodo.
var status: EnemyStatus
## v0.76.0: el golpe en anillo de los jefes de grupo.
var leader_slam: LeaderSlam
## v0.77.0: el rasgo de un élite (Veloz, Acorazado…).
var elite: EliteAffix


func is_alive() -> bool:
	return not _dead


## Dormido (v0.73.0): en una sala del templo en la que el héroe no está. No se ve, no
## piensa, no se le puede apuntar ni golpear (deja el grupo &"enemies" y su capa).
var dormant := false
## Durante una escena (Cutscene) espera quieto: su IA no corre, su animación sí.
var held := false
var _awake_layer := 0


func set_dormant(on: bool) -> void:
	if on == dormant or _dead:
		return
	if on and not is_in_group(&"enemies"):
		# Bajo tierra (topo, raíz): su IA ya lo ha sacado del grupo; se deja como está.
		return
	dormant = on
	visible = not on
	health.invulnerable = on
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	if on:
		_awake_layer = collision_layer
		collision_layer = 0
		remove_from_group(&"enemies")
	else:
		collision_layer = _awake_layer
		add_to_group(&"enemies")


func get_radius() -> float:
	return data.body_radius


func get_bar_height() -> float:
	return data.bar_height


## Orienta el modelo suavemente hacia `direction`.
func face(direction: Vector3, delta: float, sharpness: float = 10.0) -> void:
	if direction.length_squared() < 0.0001:
		return
	var angle := atan2(direction.x, direction.z)
	model.rotation.y = lerp_angle(model.rotation.y, angle, 1.0 - exp(-sharpness * delta))


## `family`: arma que golpea (elige el sonido). `skill_hit`: golpe de habilidad, con
## un destello blanco más largo y un rebote del cuerpo para que se distinga.
## `number` (CombatFX.Hit): color del número; -1 = normal o crítico según `critical`.
## Devuelve true si el golpe entró (v1.0: false si lo paró el escudo de un élite, si era
## invulnerable o ya estaba muerto; así los efectos al golpear no saltan con golpes parados).
func take_hit(amount: int, source_position: Vector3, knockback_force: float, critical: bool, family: StringName = &"", skill_hit: bool = false, number: int = -1) -> bool:
	if elite and not _dead and not health.invulnerable and elite.blocks_hit():
		if model.has_method("flash"):
			model.call("flash", Color(0.6, 0.85, 1.0, 1.0), 0.15)
		return false
	# v1.0: la Brecha (senda del Coloso) le hace recibir más de cada golpe del héroe.
	if status and not _dead:
		amount = roundi(amount * status.damage_taken_multiplier())
	if armor > 0.0 and _armor_broken <= 0.0 and not _dead:
		amount = maxi(1, roundi(amount * (1.0 - armor)))
		if _armor_note <= 0.0:
			_armor_note = 2.5
			MechanicTips.notify(&"armor")
			CombatFX.floating_text(global_position + Vector3(0, data.bar_height + 0.6, 0), "¡Coraza!", Color(0.8, 0.8, 0.85))
	if not _dead and not health.invulnerable:
		amount = brain.limit_damage(amount)
	if _dead or not health.take_damage(amount, source_position):
		return false
	# v0.76.0: si el golpe mata, cuenta como baja (antes «golpe» tapaba a «muerte»).
	PerfMonitor.mark(&"baja" if health.is_dead else &"golpe")
	var away := global_position - source_position
	away.y = 0.0
	# Jefes y subjefes no retroceden con nada (decisión v0.48.1, bug «empujones»: antes
	# conservaban un 12 % del empuje y la Danza de sombras o el Golpe sísmico los movían).
	if data.rank == EnemyData.Rank.NORMAL and brain.accepts_knockback() and away.length_squared() > 0.0001:
		_knockback += away.normalized() * knockback_force * data.knockback_scale * (1.4 if critical else 1.0)
	var hit_point := global_position + Vector3(0, data.bar_height * 0.55, 0) - away.normalized() * data.body_radius * 0.6
	CombatFX.damage_number(global_position + Vector3(0, data.bar_height + 0.2, 0), amount, critical, Color.WHITE, number, self)
	CombatFX.weapon_impact(hit_point, family, critical, data.body_color, away.normalized())
	Sfx.play_weapon(Sfx.CRIT if critical else Sfx.HIT, family)
	if model.has_method("flash"):
		# v1.0.1: aclara sin borrar los rasgos (con opacidad 1 quedaba una silueta blanca).
		model.call("flash", Color(1.0, 0.98, 0.92, 0.72 if skill_hit else 0.55), 0.2 if skill_hit else 0.11)
	# Crítico fuerte (v0.70.0): la cámara se acerca un pelo.
	if critical and amount >= data.max_health * 0.25:
		CombatFX.camera_punch(0.05, 0.15)
	if skill_hit:
		_skill_pop()
	hit_reacted.emit(away.normalized() if away.length_squared() > 0.0001 else Vector3.ZERO, critical)
	brain.on_hit()
	return true


## Rebote al recibir un golpe de habilidad: se ensancha y aplasta un instante.
func _skill_pop() -> void:
	# Al morir manda la animación de muerte (también escala el modelo).
	if health.is_dead:
		return
	var base := Vector3.ONE * data.model_scale
	if _pop_tween and _pop_tween.is_valid():
		_pop_tween.kill()
	model.scale = base * Vector3(1.22, 0.8, 1.22)
	_pop_tween = create_tween()
	_pop_tween.tween_property(model, "scale", base, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Daño de un estado (Quemadura, Veneno) o de una detonación: entra sin coraza, sin
## empuje y sin interrumpirle; sólo un número pequeño del color del estado. Los jefes lo
## limitan igual que un golpe (BossGuard, suelo de fase). Devuelve el daño que entró.
func take_status_damage(amount: int, color: Color) -> int:
	if _dead or dormant or amount <= 0 or health.invulnerable:
		return 0
	amount = brain.limit_damage(amount)
	if amount <= 0 or not health.take_damage(amount, global_position):
		return 0
	CombatFX.damage_number(global_position + Vector3(0, data.bar_height + 0.05, 0), amount, false, color, -1, self)
	return amount


## La savia ablanda la coraza `duration` segundos.
func break_armor(duration: float) -> void:
	if _dead or armor <= 0.0:
		return
	if _armor_broken <= 0.0:
		CombatFX.floating_text(global_position + Vector3(0, data.bar_height + 1.0, 0), "¡Coraza rota!", Color(0.6, 1.0, 0.6))
	_armor_broken = duration
	if model.has_method("flash"):
		model.call("flash", Color(0.6, 1.0, 0.6, 1.0), 0.35)


func armor_active() -> bool:
	return armor > 0.0 and _armor_broken <= 0.0


## Aturde al enemigo `duration` segundos (si su IA lo admite en ese momento).
## Segundos de aturdimiento que quedan (v1.0: LeaderSlam no golpea aturdido).
var stunned_left := 0.0


func is_stunned() -> bool:
	return stunned_left > 0.0


func stun(duration: float, text: String = "¡Aturdido!") -> void:
	if _dead or not brain.stun(duration):
		return
	stunned_left = maxf(stunned_left, duration)
	CombatFX.floating_text(global_position + Vector3(0, data.bar_height + 0.6, 0), text, Color(1.0, 0.9, 0.35))
	CombatFX.burst(global_position + Vector3(0, data.bar_height, 0), Color(1.4, 1.25, 0.5), 8, 2.0, 0.1, 0.5, 0.0, 30.0)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_armor_broken = maxf(0.0, _armor_broken - delta)
	_armor_note = maxf(0.0, _armor_note - delta)
	stunned_left = maxf(0.0, stunned_left - delta)
	if brain.guard:
		brain.guard.tick(delta, health.max_health)
	var desired: Vector3 = Vector3.ZERO if held else brain.physics_tick(delta)
	# v1.0: la Escarcha le frena (no al empuje que recibe).
	if status:
		desired *= status.speed_multiplier()
	velocity = desired + _knockback
	velocity.y = 0.0
	_knockback *= exp(-9.0 * delta)
	move_and_slide()
	world_contacts.clear()
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_collider() is CharacterBody3D:
			continue
		var normal := hit.get_normal()
		normal.y = 0.0
		if normal.length_squared() > 0.25:
			world_contacts.append(normal.normalized())
	# v0.85.0: el alto del suelo (Ground). Las rampas tienen al pie una barrera para ellos.
	global_position.y = Ground.height_at(global_position)


func _on_died() -> void:
	_dead = true
	PerfMonitor.mark(&"muerte")
	remove_from_group(&"enemies")
	collision_layer = 0
	collision_mask = 0
	brain.on_death()
	died.emit(self)
	var center := global_position + Vector3(0, 0.5, 0)
	# Cada tipo de enemigo puede tener su propia muerte (nodo Animator con play_death()):
	# sus restos los pone su animador; si no tiene, una ráfaga genérica.
	var animator := get_node_or_null(^"Animator")
	if not (animator and animator.has_method("play_death")):
		CombatFX.burst(center, data.body_color, 22, 6.0, 0.2, 0.6, -14.0, 70.0)
	CombatFX.burst(center, Color(1.4, 1.4, 1.2), 8, 8.0, 0.08, 0.25, 0.0, 180.0)
	# v1.0: un «puf» de nubecillas del color del cuerpo y un aro claro: la baja se lee.
	CombatFX.poof(center, data.body_color.lerp(Color(0.85, 0.85, 0.8), 0.35), maxf(data.body_radius, 0.5) * 1.5, 7, 0.45, 0.7, data.body_radius * 0.3)
	CombatFX.impact_ring(center, Color(1.0, 0.98, 0.92, 0.7), maxf(data.body_radius, 0.5) * 2.4, 0.18)
	# v0.95.0: el charco del color del cuerpo sólo en los limos (son líquido). En el resto
	# tapaba la caída: el escarabajo marrón se volteaba sobre un charco marrón enorme.
	var liquid := animator is SlimeAnimator
	if liquid:
		CombatFX.splat(global_position, data.body_color, data.body_radius * 1.5)
	CombatFX.shake(0.3)
	# v0.67.0: la luz que la Penumbra le había quitado vuelve a subir (no en los muñecos).
	if data.id != &"training_dummy":
		CombatFX.spirit_release(center + Vector3(0, data.bar_height * 0.3, 0), Color(1.0, 0.9, 0.55) if data.is_important() else Color(0.85, 0.95, 1.0))
	_finish_cam()
	var tween := create_tween()
	if animator and animator.has_method("play_death"):
		var duration: float = animator.call("play_death")
		tween.tween_interval(duration)
		if liquid:
			tween.tween_property(model, "scale", Vector3(0.01, 0.01, 0.01), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		else:
			_sink(tween)
	else:
		tween.tween_property(model, "scale", Vector3(1.35, 0.6, 1.35) * data.model_scale, 0.07)
		_sink(tween)
	tween.tween_callback(queue_free)


## v0.95.0: el cuerpo ya caído se hunde en la tierra con un poco de polvo y deja una marca
## oscura que se borra (antes encogía a nada de golpe: «desaparecía»).
func _sink(tween: Tween) -> void:
	const SINK_TIME := 0.45
	var depth := maxf(data.bar_height, 0.8) * 0.9
	tween.tween_callback(func() -> void:
		CombatFX.burst(global_position + Vector3(0, 0.15, 0), Color(0.55, 0.5, 0.44), 6, 2.0, 0.16, 0.55, -2.0, 80.0)
		CombatFX.poof(global_position + Vector3(0, 0.1, 0), Color(0.55, 0.5, 0.44), maxf(data.body_radius, 0.5), 5, 0.5, 0.5, data.body_radius * 0.6)
		CombatFX.scorch(global_position, data.body_radius * 1.1))
	tween.tween_property(model, "position:y", model.position.y - depth, SINK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(model, "scale", model.scale * Vector3(0.9, 0.7, 0.9), SINK_TIME)


## Remate (v0.70.0): un jefe que cae, o el último enemigo de una pelea (no queda ninguno
## cerca y hubo varias bajas seguidas), se ven a cámara lenta y un poco más cerca.
func _finish_cam() -> void:
	if data.id == &"training_dummy":
		return
	var now := Time.get_ticks_msec()
	_recent_kills.append(now)
	while not _recent_kills.is_empty() and now - _recent_kills[0] > 12000:
		_recent_kills.pop_front()
	if data.rank == EnemyData.Rank.BOSS:
		CombatFX.slow_motion(1.4, 0.25)
		CombatFX.camera_punch(0.14, 0.8)
		return
	for other: Node in get_tree().get_nodes_in_group(&"enemies"):
		if other != self and (other as Node3D).global_position.distance_to(global_position) < 18.0:
			return
	if _recent_kills.size() >= 3 or data.rank == EnemyData.Rank.ELITE:
		_recent_kills.clear()
		CombatFX.slow_motion(0.7, 0.35)
		CombatFX.camera_punch(0.08, 0.4)


## Sale de la Penumbra (v0.70.0): un charco oscuro se abre en el suelo y el enemigo sube
## de él estirándose; los muñecos de práctica sólo aparecen.
func _play_spawn() -> void:
	var full := Vector3.ONE * data.model_scale
	if data.id == &"training_dummy":
		model.scale = Vector3(0.01, 0.01, 0.01)
		create_tween().tween_property(model, "scale", full, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		return
	CombatFX.penumbra_pool(global_position, data.body_radius * 1.8)
	var depth := -maxf(0.6, data.bar_height * 0.7)
	model.position.y = depth
	model.scale = full * Vector3(0.6, 1.3, 0.6)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(model, "position:y", 0.0, 0.5).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(model, "scale", full, 0.55).set_delay(0.12).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
