class_name Player
extends CharacterBody3D
## Orquestador del personaje jugable.
## Lee la entrada, decide el orden de actualización de los componentes y
## gestiona lo que comparten (resistencia, orientación, recibir golpes).
## Cada responsabilidad concreta vive en su propio nodo hijo.

signal stamina_changed(current: float, maximum: float)
signal energy_changed(current: float, maximum: float)
signal died

## Arma si el perfil no tiene una válida (escena suelta, tests).
@export var starting_weapon: WeaponData
@export var turn_sharpness: float = 16.0
@export var hurt_invulnerability: float = 0.6
@export var knockback_damping: float = 9.0

@onready var model: HeroModel = $Model
@onready var health: HealthComponent = $Health
@onready var level: LevelComponent = $Level
@onready var equipment: Equipment = $Equipment
@onready var movement: PlayerMovement = $Movement
@onready var dodge: PlayerDodge = $Dodge
@onready var combat: PlayerCombat = $Combat
@onready var skills: PlayerSkill = $Skill
@onready var animator: PlayerAnimator = $Animator

## Progresión del héroe (perfil, nivel, talentos, estadísticas). La aporta
## GameSession; si no hay héroe (escena suelta, tests) se usa uno temporal.
var progression: CharacterProgression
## Pasivas del equipo puesto (Arma, Guantes, Collar, Anillo).
var passives := GearPassiveRunner.new()
## v1.0: la regla de la senda de talentos que sigue con el arma puesta (docs/TALENTS.md).
var sendas := SendaRules.new()
var stats: CharacterStats
var stamina: float = 0.0
## Energía: la gastan las habilidades mágicas. Máximo por Espíritu.
var energy: float = 0.0
## Dirección de movimiento deseada en el mundo (longitud 0..1).
var move_input: Vector3 = Vector3.ZERO
## Dirección hacia la que mira el personaje.
var facing: Vector3 = Vector3(0, 0, 1)

var _move_velocity: Vector3 = Vector3.ZERO
var _knockback: Vector3 = Vector3.ZERO
var _stamina_regen_wait: float = 0.0
## Segundos sin recibir daño que faltan para regenerar vida (Stat.HEALTH_REGEN).
## Segundos desde el último golpe recibido que aún cuentan como «en combate».
var _hurt_wait: float = 0.0
## Efectos temporales de habilidades: id → [modificadores, segundos que quedan].
var _buffs: Dictionary = {}
var _health_regen_carry: float = 0.0
var _dodge_requested: bool = false
## Ranura de habilidad pedida (PlayerSkill.Slot) o -1.
var _skill_requested: int = -1
## El botón táctil de ataque está pulsado.
var _touch_attack_held: bool = false
## Hasta cuándo no da experiencia de maestría otro golpe (ver _on_enemy_hit).
var _next_mastery_hit_msec: int = 0
## Campo de entrenamiento: los golpes no dan maestría (sólo se prueban combos y daño).
var practice: bool = false
## Movido por guion (trepar raíces): sin control, sin física y sin pegarse al suelo.
## Quien lo mueve pone posición, `velocity` (para la animación) y `facing`.
var scripted: bool = false


func _ready() -> void:
	InputSetup.ensure_actions()
	add_to_group(&"player")
	progression = GameSession.progression
	if progression == null:
		progression = CharacterProgression.create(CharacterProfile.create("Héroe", CharacterProfile.Sex.MALE))
	stats = progression.stats
	level.bind(progression.experience)
	# Silueta cuando algo lo tapa (v1.0): sustituye al agujero tramado de v0.96.0.
	model.silhouette = true
	model.apply_appearance(HeroAppearance.for_profile(progression.profile))
	_equip_profile_weapon()
	_apply_gear_look()
	health.set_max_health(get_max_health(), true)
	stamina = get_max_stamina()
	energy = get_max_energy()
	passives.setup(stats, _passive_heal, _passive_energy, health.get_ratio)
	passives.rebuild(progression.inventory)
	passives.triggered.connect(_on_passive_triggered)
	sendas.setup(self)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	progression.leveled_up.connect(_on_leveled_up)
	progression.talents_changed.connect(_on_stats_changed)
	progression.attributes_changed.connect(_on_stats_changed)
	progression.equipment_changed.connect(_on_equipment_changed)
	equipment.weapon_changed.connect(_on_weapon_changed)
	progression.weapon_changed.connect(_on_profile_weapon_changed)
	model.set_weapon_visual(equipment.weapon)
	dodge.setup(self)
	combat.setup(self)
	skills.setup(self)
	animator.setup(self)
	combat.enemy_hit.connect(_on_enemy_hit)
	combat.hit_dealt.connect(_on_hit_dealt)
	dodge.dodge_started.connect(func(_direction: Vector3) -> void:
		passives.notify(GearPassive.Trigger.DODGE)
		sendas.on_dodge())
	skills.skill_started.connect(func(skill: WeaponSkill, _slot: PlayerSkill.Slot) -> void:
		passives.notify(GearPassive.Trigger.SKILL)
		sendas.on_skill_started(skill))
	combat.attack_started.connect(func(_target: Enemy, _duration: float, finisher: bool, _combo: int) -> void:
		Sfx.play_weapon(Sfx.SWING, weapon_family(), 2.0 if finisher else 0.0))
	skills.skill_started.connect(func(skill: WeaponSkill, slot: PlayerSkill.Slot) -> void:
		# Sonido por arma (skill_<familia> / ulti_<familia>); la ulti sacude un poco la cámara.
		if slot == PlayerSkill.Slot.MAIN:
			Sfx.play_weapon(Sfx.ULTI, weapon_family())
			CombatFX.shake(0.3)
		else:
			Sfx.play_weapon(Sfx.SKILL, weapon_family())
		model.glow_weapon(skill.color, 0.4))
	skills.skill_failed.connect(func(_reason: String, _slot: PlayerSkill.Slot) -> void: Sfx.play(Sfx.SKILL_FAIL))


## Familia del arma equipada (&"sword", &"staff"…): elige sus sonidos.
func weapon_family() -> StringName:
	var weapon := equipment.weapon
	return weapon.data.family_id if weapon and weapon.data else &""


# --- Estadísticas (todas calculadas por CharacterStats) ------------------------

func get_max_health() -> int:
	return stats.get_int(Stat.MAX_HEALTH)


func get_max_stamina() -> float:
	return stats.get_value(Stat.MAX_STAMINA)


func get_move_speed() -> float:
	return stats.get_value(Stat.MOVE_SPEED)


func get_max_energy() -> float:
	return maxf(1.0, stats.get_value(Stat.MAX_ENERGY))


# --- Arma ------------------------------------------------------------------------

## Equipa el arma puesta en el inventario, con su calidad (o `starting_weapon` si no hay).
func _equip_profile_weapon() -> void:
	var item := progression.inventory.get_weapon() if progression.inventory else null
	var data := item.weapon if item else WeaponCatalog.get_default().find(StringName(progression.profile.equipped_weapon))
	var grade := item.quality if item else WeaponQuality.Grade.COMMON
	var weapon_level := item.level if item else 1
	if data == null:
		data = starting_weapon
	if data == null:
		data = WeaponCatalog.get_default().get_fallback()
	if data and (equipment.weapon == null or equipment.weapon.data != data or equipment.weapon.quality != grade or equipment.weapon.level != weapon_level):
		equipment.equip(WeaponInstance.create(data, grade, weapon_level))


# --- Maestría de arma ---------------------------------------------------------------

## Experiencia de maestría al golpear: como mucho una vez por cadencia del arma,
## así un golpe en área o un orbe que daña varias veces no da más que atacar.
func _on_enemy_hit(_enemy: Enemy, killed: bool) -> void:
	var data := equipment.get_weapon_data()
	if data == null or progression == null or practice:
		return
	var mastery := progression.mastery
	var amount := 0.0
	var now := Time.get_ticks_msec()
	if now >= _next_mastery_hit_msec:
		_next_mastery_hit_msec = now + roundi(1000.0 / maxf(0.1, data.attacks_per_second)) - 20
		amount += mastery.xp_for_hit(data.attacks_per_second)
	if killed:
		amount += mastery.config.xp_per_kill
	if amount > 0.0:
		progression.grant_mastery_xp(data.style, amount)


func _on_profile_weapon_changed(_weapon_id: StringName) -> void:
	_equip_profile_weapon()


func _on_weapon_changed(weapon: WeaponInstance) -> void:
	model.set_weapon_visual(weapon)
	if is_node_ready():
		combat.reset_weapon_state()
		# v1.0: cancel(), no reset(): los enfriamientos siguen. Antes cambiar de arma (o de
		# prenda, que vuelve a equipar el arma) los ponía a cero y se podía repetir la ulti
		# cambiando dos veces de arma.
		skills.cancel()
		animator.on_weapon_changed()


## Equipo cambiado: estadísticas (las suma CharacterProgression), arma y prendas visibles.
func _on_equipment_changed() -> void:
	passives.rebuild(progression.inventory)
	_equip_profile_weapon()
	_apply_gear_look()
	_on_stats_changed()


func _apply_gear_look() -> void:
	model.apply_outfit(Wardrobe.outfit(progression.inventory))


## Talentos o equipo cambiados: se ajustan los máximos conservando el porcentaje.
func _on_stats_changed() -> void:
	if health.is_dead:
		return
	if health.max_health != get_max_health():
		health.set_max_health(get_max_health(), false)
	stamina = minf(stamina, get_max_stamina())
	stamina_changed.emit(stamina, get_max_stamina())
	energy = minf(energy, get_max_energy())
	energy_changed.emit(energy, get_max_energy())


# --- Bucle principal -------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.ATTACK) and not event.is_echo():
		combat.request_attack()
	elif event.is_action_pressed(InputSetup.DODGE) and not event.is_echo():
		request_dodge()
	elif event.is_action_pressed(InputSetup.SKILL) and not event.is_echo():
		request_skill(PlayerSkill.Slot.SECONDARY)
	elif event.is_action_pressed(InputSetup.ULTIMATE) and not event.is_echo():
		request_skill(PlayerSkill.Slot.MAIN)


## Punto de entrada común para teclado, mando y botón táctil.
func request_dodge() -> void:
	_dodge_requested = true


## Botón táctil de ataque: pulsado (true) o soltado (false).
func set_attack_pressed(pressed: bool) -> void:
	_touch_attack_held = pressed
	if pressed:
		combat.request_attack()


func request_skill(slot: PlayerSkill.Slot = PlayerSkill.Slot.SECONDARY) -> void:
	# La historia abre las habilidades poco a poco (StoryFeatures).
	if progression and not progression.story.is_unlocked(StoryFeatures.MAIN_SKILL if slot == PlayerSkill.Slot.MAIN else StoryFeatures.SECONDARY_SKILL):
		return
	_skill_requested = slot


## Impulso externo (estocadas, golpes): se amortigua como el retroceso.
func push(impulse: Vector3) -> void:
	_knockback += Vector3(impulse.x, 0.0, impulse.z)


# --- Atravesar enemigos ----------------------------------------------------------
## BUG «empujones» (v0.48.1). Causa: al rodar y en las habilidades que atraviesan
## (Danza de sombras, Ejecución, acometidas, Salto del Juicio) el héroe dejaba de
## chocar con los enemigos (máscara, capa 3), pero los enemigos SEGUÍAN chocando con
## él (su máscara incluye la capa 2 del héroe). Al quedar uno dentro del otro, el
## move_and_slide() del ENEMIGO lo sacaba del solape: lo desplazaba el héroe. Con un
## jefe grande y la Danza de sombras se notaba mucho.
## Solución: mientras atraviesa, el héroe sale también de su capa (los enemigos no lo
## ven) y no vuelve a ella hasta que no solapa a ninguno. La máscara sí vuelve al
## momento: si acaba dentro de un enemigo, el que se aparta es el héroe. Los golpes
## de los enemigos no usan la física (miden distancias), así que no cambian.
const PLAYER_LAYER := 2
const ENEMY_LAYER := 3

## v0.85.0: el héroe pisa el alto del suelo (Ground): sube las escaleras peldaño a peldaño
## (se ve el pequeño salto de cada uno) y baja los toboganes pegado a la rampa.
const CLIMB_SPEED := 5.0
## Bajando por un tobogán (Ground.slide_at).
var sliding := false
var _slide_dust := 0.0


func _follow_ground(delta: float) -> void:
	# En una escala (Ladder) la altura la lleva ella.
	if _phasing.has(&"ladder"):
		return
	var ground := Ground.height_at(global_position)
	var y := global_position.y
	if sliding or absf(ground - y) > 1.6:
		y = ground
	else:
		y = move_toward(y, ground, CLIMB_SPEED * delta)
	global_position.y = y


## Quién pide atravesar (esquiva, habilidad…): se puede pedir desde varios sitios a la vez.
var _phasing: Dictionary = {}
var _solid_pending: bool = false


## `source` identifica a quien lo pide; atraviesa mientras alguno lo pida.
func set_phasing(source: StringName, on: bool) -> void:
	if on:
		_phasing[source] = true
	else:
		_phasing.erase(source)
	var phasing := not _phasing.is_empty()
	set_collision_mask_value(ENEMY_LAYER, not phasing)
	if phasing:
		set_collision_layer_value(PLAYER_LAYER, false)
		_solid_pending = false
	elif not get_collision_layer_value(PLAYER_LAYER):
		_solid_pending = true
		_try_become_solid()


func is_phasing() -> bool:
	return not _phasing.is_empty() or _solid_pending


## Vuelve a la capa del héroe en cuanto no solapa a ningún enemigo.
func _try_become_solid() -> void:
	if not _solid_pending or not is_inside_tree():
		return
	var shape_node := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node and shape_node.shape:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape_node.shape
		query.transform = shape_node.global_transform
		query.collision_mask = 1 << (ENEMY_LAYER - 1)
		query.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return
	_solid_pending = false
	set_collision_layer_value(PLAYER_LAYER, true)


func _physics_process(delta: float) -> void:
	# La hierba de alrededor se aparta al pasar (v0.68.0).
	ToonMaterials.set_push(global_position)
	if health.is_dead:
		_move_velocity = _move_velocity.move_toward(Vector3.ZERO, 30.0 * delta)
		velocity = _move_velocity
		move_and_slide()
		return
	if scripted:
		move_input = Vector3.ZERO
		_move_velocity = Vector3.ZERO
		_knockback = Vector3.ZERO
		_dodge_requested = false
		_skill_requested = -1
		_update_facing(delta)
		return
	passives.tick(delta)
	sendas.tick(delta)
	move_input = _read_move_input()
	if _skill_requested >= 0:
		var slot := _skill_requested as PlayerSkill.Slot
		_skill_requested = -1
		skills.try_use(slot)
	if _dodge_requested:
		_dodge_requested = false
		if not skills.is_active() and dodge.try_dodge(move_input):
			combat.on_dodge()
			GameSettings.vibrate(GameSettings.Haptic.DODGE)
			Sfx.play(Sfx.DODGE)
	var dodging := dodge.is_active
	dodge.tick(delta)
	if dodging and not dodge.is_active and dodge.blinking:
		# El parpadeo acaba en seco: no se arrastra la velocidad del salto (v0.64.0).
		_move_velocity = _move_velocity.limit_length(get_move_speed())
	skills.tick(delta)
	if dodge.is_active:
		_move_velocity = dodge.get_velocity()
	elif skills.locks_movement():
		_move_velocity = skills.get_velocity()
	else:
		var speed := get_move_speed() * combat.get_move_multiplier() * skills.get_move_multiplier()
		_move_velocity = movement.compute_velocity(_move_velocity, move_input, speed, delta)
	# v0.85.0: tobogán de tierra. Se baja solo, deprisa; el joystick sólo lo ladea.
	var slide := Ground.slide_at(global_position)
	sliding = slide != Vector3.ZERO
	if sliding:
		var steer := move_input - slide * move_input.dot(slide)
		_move_velocity = slide * Ground.SLIDE_SPEED + steer * Ground.SLIDE_STEER
		_slide_dust -= delta
		if _slide_dust <= 0.0:
			_slide_dust = 0.09
			CombatFX.burst(global_position + Vector3(0, 0.1, 0), Color(0.78, 0.66, 0.5), 3, 1.4, 0.08, 0.35, -3.0, 70.0)
	velocity = _move_velocity + _knockback
	velocity.y = 0.0
	_knockback *= exp(-knockback_damping * delta)
	move_and_slide()
	_follow_ground(delta)
	_try_become_solid()
	combat.attack_held = _touch_attack_held or Input.is_action_pressed(InputSetup.ATTACK)
	combat.tick(delta)
	_update_facing(delta)
	_regen_stamina(delta)
	_regen_energy(delta)
	_regen_health(delta)
	_tick_potions(delta)
	_tick_buffs(delta)


func _read_move_input() -> Vector3:
	var input := Input.get_vector(InputSetup.MOVE_LEFT, InputSetup.MOVE_RIGHT, InputSetup.MOVE_UP, InputSetup.MOVE_DOWN)
	if input == Vector2.ZERO:
		return Vector3.ZERO
	# Relativo a la cámara: "arriba" en pantalla es "al fondo" en el mundo.
	var right := Vector3.RIGHT
	var forward := Vector3.FORWARD
	var camera := get_viewport().get_camera_3d()
	if camera:
		right = Vector3(camera.global_basis.x.x, 0, camera.global_basis.x.z).normalized()
		forward = Vector3(-camera.global_basis.z.x, 0, -camera.global_basis.z.z).normalized()
	return (right * input.x - forward * input.y).limit_length(1.0)


## Gira el modelo al instante hacia `direction` (habilidades que salen disparadas).
func face_now(direction: Vector3) -> void:
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	facing = direction.normalized()
	model.rotation.y = atan2(facing.x, facing.z)


func _update_facing(delta: float) -> void:
	var desired := facing
	var aim := combat.get_aim_direction()
	if dodge.is_active:
		desired = dodge.direction
	elif skills.is_active():
		desired = facing
	elif aim != Vector3.ZERO:
		desired = aim
	elif move_input.length_squared() > 0.01:
		desired = move_input.normalized()
	facing = desired
	var target_angle := atan2(desired.x, desired.z)
	model.rotation.y = lerp_angle(model.rotation.y, target_angle, 1.0 - exp(-turn_sharpness * delta))


# --- Resistencia -------------------------------------------------------------------

func consume_stamina(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina -= amount
	_stamina_regen_wait = stats.base.stamina_regen_delay
	stamina_changed.emit(stamina, get_max_stamina())
	return true


# --- Efectos temporales --------------------------------------------------------------

## Radio en el que un enemigo vivo cuenta como «en combate».
const COMBAT_RADIUS := 14.0


## En combate: daño recibido hace poco o algún enemigo vivo cerca. Lo usa la
## progresión para no dejar cambiar de arma en mitad de una pelea.
func is_in_combat() -> bool:
	if health.is_dead:
		return false
	if _hurt_wait > 0.0:
		return true
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		# v0.73.0: sólo cuenta el que de verdad te atacaría (dentro de su radio de aviso).
		# Antes cualquier campamento a 14 m, aunque ni te hubiera visto, impedía cambiarse
		# el arma recién sacada de un cofre.
		if enemy and enemy.is_alive() and TargetFinder.flat_distance(global_position, enemy.global_position) <= minf(COMBAT_RADIUS, enemy.data.aggro_range + 1.0):
			return true
	return false


## Fuente de modificadores de CharacterStats para los efectos de habilidades.
const SOURCE_BUFFS := &"buffs"


## Aplica (o renueva) un efecto temporal de habilidad: p. ej. +25 % daño 6 s.
func add_buff(id: StringName, modifiers: Array, duration: float) -> void:
	if modifiers.is_empty() or duration <= 0.0:
		return
	_buffs[id] = [modifiers.duplicate(), duration]
	_refresh_buffs()


func has_buff(id: StringName) -> bool:
	return _buffs.has(id)


func clear_buffs() -> void:
	if _buffs.is_empty():
		return
	_buffs.clear()
	_refresh_buffs()


func _tick_buffs(delta: float) -> void:
	if _buffs.is_empty():
		return
	var expired := false
	for id: StringName in _buffs.keys():
		_buffs[id][1] -= delta
		if _buffs[id][1] <= 0.0:
			_buffs.erase(id)
			expired = true
	if expired:
		_refresh_buffs()


func _refresh_buffs() -> void:
	if stats == null:
		return
	var all: Array = []
	for entry: Array in _buffs.values():
		all.append_array(entry[0])
	if all.is_empty():
		stats.clear_source(SOURCE_BUFFS)
	else:
		stats.set_source(SOURCE_BUFFS, all)


## Tras un golpe, cuánto sigue contando como «en combate» (is_in_combat).
const HURT_COMBAT_TIME := 5.0


## Regeneración de vida (v0.62.0): siempre al mismo ritmo, también en combate. Para
## recuperar más deprisa: pociones u hoguera.
func _regen_health(delta: float) -> void:
	_hurt_wait = maxf(0.0, _hurt_wait - delta)
	var rate := stats.get_value(Stat.HEALTH_REGEN)
	if rate <= 0.0 or health.current >= health.max_health:
		_health_regen_carry = 0.0
		return
	_health_regen_carry += rate * delta
	if _health_regen_carry >= 1.0:
		var amount := floori(_health_regen_carry)
		_health_regen_carry -= amount
		health.heal(amount)


func _regen_stamina(delta: float) -> void:
	if _stamina_regen_wait > 0.0:
		_stamina_regen_wait -= delta
		return
	if stamina < get_max_stamina():
		stamina = minf(get_max_stamina(), stamina + stats.get_value(Stat.STAMINA_REGEN) * delta)
		stamina_changed.emit(stamina, get_max_stamina())


# --- Pasivas del equipo -------------------------------------------------------------

func _on_hit_dealt(_enemy: Enemy, critical: bool, killed: bool) -> void:
	passives.notify(GearPassive.Trigger.HIT)
	if critical:
		passives.notify(GearPassive.Trigger.CRIT)
	if killed:
		passives.notify(GearPassive.Trigger.KILL)


func _passive_heal(fraction: float) -> void:
	health.heal(maxi(1, roundi(health.max_health * fraction)))


func _passive_energy(amount: float) -> void:
	energy = minf(get_max_energy(), energy + amount)
	energy_changed.emit(energy, get_max_energy())


func _on_passive_triggered(passive: GearPassive) -> void:
	CombatFX.floating_text(global_position + Vector3(0, 2.3, 0), passive.display_name, passive.color)


# --- Energía -----------------------------------------------------------------------

func consume_energy(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if energy < amount:
		return false
	energy -= amount
	energy_changed.emit(energy, get_max_energy())
	return true


func _regen_energy(delta: float) -> void:
	if energy < get_max_energy():
		energy = minf(get_max_energy(), energy + stats.get_value(Stat.MANA_REGEN) * delta)
		energy_changed.emit(energy, get_max_energy())


# --- Recibir daño ------------------------------------------------------------------

## Llamado por los ataques enemigos. Devuelve true si el golpe se aplicó.
const MAX_HIT_FRACTION := 0.4


## `tick` (v1.0): daño continuo (nubes de veneno, charcos, aliento del Draco, espinas):
## no da los segundos de invulnerabilidad del golpe ni el respingo, la sacudida y la
## vibración de un golpe. Antes cada tic daba 0,6 s de invulnerabilidad: plantarse en una
## nube de 4 de daño volvía inmune a los golpes de un jefe el 60 % del tiempo, y el aliento
## del Draco hacía 3 de sus 8 tics.
func receive_hit(amount: int, source_position: Vector3, knockback_force: float, tick: bool = false) -> bool:
	if health.is_dead:
		return false
	# v1.0.2: lo que viene de otro nivel no llega (Ground.same_level). Los tics (veneno,
	# charcos) nacen donde está el héroe y pasan igual.
	if not Ground.same_level(global_position, source_position):
		return false
	if not health.can_be_damaged():
		if dodge.is_active:
			CombatFX.floating_text(global_position + Vector3(0, 1.8, 0), "¡Esquivado!", Color(0.55, 0.95, 1.0))
		return false
	var passive := equipment.get_weapon_data().passive if equipment.get_weapon_data() else null
	# v1.0: el Baluarte suma bloqueo, pero sólo donde la Guardia ya cubre (de frente).
	var block_chance := passive.block_chance_against(self, source_position) if passive and not tick else 0.0
	if block_chance > 0.0 and randf() < block_chance + sendas.block_bonus():
		_show_block(source_position)
		health.grant_iframes(0.15)
		passives.notify(GearPassive.Trigger.BLOCK)
		sendas.on_block(source_position)
		return false
	# Sin golpes de una sola vez (prompt de combate): un golpe no quita más de
	# MAX_HIT_FRACTION de la vida máxima, ni el de un jefe.
	var final_damage := mini(stats.incoming_damage(amount), ceili(get_max_health() * MAX_HIT_FRACTION))
	_ticking = tick
	var applied := health.take_damage(final_damage, source_position)
	_ticking = false
	if not applied:
		return false
	var away := global_position - source_position
	away.y = 0.0
	if away.length_squared() > 0.0001:
		_knockback = away.normalized() * knockback_force
	if not tick:
		health.grant_iframes(hurt_invulnerability)
	return true


## El daño que se está aplicando es un tic (receive_hit con `tick`).
var _ticking := false


## Feedback de Guardia (bloqueo completo): chispas doradas en el escudo.
func _show_block(source_position: Vector3) -> void:
	var toward := source_position - global_position
	toward.y = 0.0
	var at := global_position + Vector3(0, 0.9, 0) + toward.normalized() * 0.5
	CombatFX.hit_sparks(at, Color(1.0, 0.85, 0.4), false)
	CombatFX.floating_text(global_position + Vector3(0, 2.1, 0), "¡Bloqueado!", Color(0.75, 0.88, 1.0))
	Sfx.play(Sfx.BLOCK)


func _on_damaged(amount: int, source_position: Vector3) -> void:
	_hurt_wait = HURT_COMBAT_TIME
	# v0.67.0: chispas rojas en el lado por el que llega el golpe.
	var toward := source_position - global_position
	toward.y = 0.0
	var contact := global_position + Vector3(0, 0.9, 0) + (toward.normalized() * 0.45 if toward.length_squared() > 0.0001 else Vector3.ZERO)
	CombatFX.burst(contact, Color(1.6, 0.4, 0.3), 9, 4.5, 0.08, 0.28, -6.0, 80.0)
	CombatFX.impact_flash(contact, 0.6)
	passives.notify(GearPassive.Trigger.DAMAGED)
	CombatFX.damage_number(global_position + Vector3(0, 1.7, 0), amount, false, Color(1.0, 0.35, 0.3))
	if _ticking:
		return
	sendas.on_damaged(source_position)
	CombatFX.shake(0.55)
	GameSettings.vibrate(GameSettings.Haptic.HURT)
	Sfx.play(Sfx.HURT)
	animator.play_hurt()


func _on_died() -> void:
	clear_buffs()
	passives.reset()
	combat.cancel_attack()
	skills.cancel()
	animator.play_death()
	Sfx.play(Sfx.PLAYER_DIE)
	died.emit()


# --- Pociones (v0.62.0) ---------------------------------------------------------------

signal potion_used(kind: StringName)
signal potion_failed(kind: StringName, reason: String)

## Segundos que faltan para poder beber otra de cada tipo.
var _potion_wait := {}
## Lo que aún devuelve cada poción bebida: tipo → [cantidad que queda, espera, resto
## sin entregar de la vida]. La barra sube durante POTION_FLOW segundos.
var _potion_flow := {}
## Desde que se pulsa hasta el primer sorbo, y cuánto tarda en entregarse todo.
const POTION_DELAY := 0.4
const POTION_FLOW := 0.9


## Bebe una poción de `kind` (PotionBelt.HEALTH o MANA). Devuelve "" si se bebió, o el
## motivo si no (sin pociones, en espera, ya lleno).
func drink(kind: StringName) -> String:
	var belt := progression.potions
	var reason := ""
	if health.is_dead:
		reason = "Sin fuerzas"
	elif belt.count(kind) <= 0:
		reason = "No te quedan pociones"
	elif potion_wait(kind) > 0.0:
		reason = "Aún no"
	elif kind == PotionBelt.HEALTH and health.current >= health.max_health:
		reason = "Tienes la vida llena"
	elif kind == PotionBelt.MANA and energy >= get_max_energy():
		reason = "Tienes el maná lleno"
	if reason != "":
		potion_failed.emit(kind, reason)
		return reason
	belt.consume(kind)
	_potion_wait[kind] = belt.cooldown()
	# v0.62.1: se bebe (gesto con el frasco) y la barra sube poco a poco desde el sorbo.
	var maximum := float(health.max_health) if kind == PotionBelt.HEALTH else get_max_energy()
	_potion_flow[kind] = [maximum * belt.potency(kind), POTION_DELAY, 0.0]
	var tint := Color(1.0, 0.4, 0.45) if kind == PotionBelt.HEALTH else Color(0.45, 0.65, 1.0)
	animator.play_drink(tint)
	potion_used.emit(kind)
	return ""


func potion_wait(kind: StringName) -> float:
	return float(_potion_wait.get(kind, 0.0))


## 0 (lista) … 1 (recién bebida).
func potion_wait_ratio(kind: StringName) -> float:
	return clampf(potion_wait(kind) / maxf(0.1, progression.potions.cooldown()), 0.0, 1.0)


func _tick_potions(delta: float) -> void:
	for kind: StringName in _potion_wait:
		_potion_wait[kind] = maxf(0.0, float(_potion_wait[kind]) - delta)
	for kind: StringName in _potion_flow.keys():
		var flow: Array = _potion_flow[kind]
		if health.is_dead:
			_potion_flow.erase(kind)
			continue
		if flow[1] > 0.0:
			flow[1] -= delta
			if flow[1] <= 0.0:
				var tint := Color(1.6, 0.6, 0.65) if kind == PotionBelt.HEALTH else Color(0.6, 0.9, 1.6)
				CombatFX.burst(global_position + Vector3(0, 1.0, 0), tint, 12, 1.6, 0.08, 0.6, 2.5, 180.0)
			continue
		var total := float(health.max_health) * progression.potions.potency(kind) if kind == PotionBelt.HEALTH else get_max_energy() * progression.potions.potency(kind)
		var step := minf(float(flow[0]), total * delta / POTION_FLOW)
		flow[0] -= step
		if kind == PotionBelt.HEALTH:
			flow[2] += step
			var whole := floori(flow[2])
			if whole > 0:
				flow[2] -= whole
				health.heal(whole)
		else:
			energy = minf(get_max_energy(), energy + step)
			energy_changed.emit(energy, get_max_energy())
		if flow[0] <= 0.001:
			if kind == PotionBelt.HEALTH and flow[2] > 0.0:
				health.heal(ceili(flow[2]))
			_potion_flow.erase(kind)


## ¿Sigue entregando una poción de `kind`? (Para no beber dos a la vez.)
func is_drinking(kind: StringName) -> bool:
	return _potion_flow.has(kind)


## Aguante y maná al máximo (descansar en una hoguera).
func restore_resources() -> void:
	stamina = get_max_stamina()
	stamina_changed.emit(stamina, get_max_stamina())
	energy = get_max_energy()
	energy_changed.emit(energy, get_max_energy())


func _on_leveled_up(_new_level: int, _rewards: LevelRewards) -> void:
	if health.is_dead:
		return
	GameSettings.vibrate(GameSettings.Haptic.LEVEL_UP)
	Sfx.play(Sfx.LEVEL_UP)
	health.set_max_health(get_max_health(), true)
	stamina = get_max_stamina()
	stamina_changed.emit(stamina, get_max_stamina())
	energy = get_max_energy()
	energy_changed.emit(energy, get_max_energy())
	CombatFX.level_up(global_position)
