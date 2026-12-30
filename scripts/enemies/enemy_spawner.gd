class_name EnemySpawner
extends Node3D
## Enemigos de un mapa.
##
## Campamentos fijos (prompt de combate, v0.48): cada grupo tiene su sitio en el mapa
## (ArenaBuilder.camp_layout) y no reaparece al caer. Vuelven todos al descansar en una
## hoguera (respawn_camps), al morir o al entrar desde la Plaza (la escena se recarga
## y spawn_camps los pone de nuevo). Con campamentos no hay aparición continua.
##
## Sin campamentos queda el modo antiguo: mantener la arena poblada, con más enemigos
## según el nivel. Ningún mapa jugable lo usa ya; se conserva para pruebas.

signal enemy_killed(enemy: Enemy)

@export var enemy_scenes: Array[PackedScene] = []
## Peso de aparición de cada escena (mismo orden). Vacío = todas igual.
@export var spawn_weights: Array[float] = []
@export var base_alive: int = 3
@export var max_alive: int = 7
@export var respawn_delay: float = 1.6
@export var first_spawn_delay: float = 1.2
@export var min_distance_to_player: float = 7.0
@export var spawn_seed: int = 0

var _player: Player
var _arena: ArenaBuilder
var _rng := RandomNumberGenerator.new()
var _alive: int = 0
var _timer: float = 0.0
var _running: bool = false
## Sin apariciones nuevas (p. ej. durante un jefe del prólogo).
var paused: bool = false
## Población normal viva (sin los especiales).
var _regular: Array[Enemy] = []
## id de enemigo de los campamentos → escena (lo da main.gd según el mapa).
var camp_scenes: Dictionary = {}
## Daño de los enemigos de campamento, sobre el de sus datos y su escalado. Fue 1,3
## mientras caían en 1–2 s sin llegar a pegar; con la vida por nivel de los comunes
## (EnemyScaling, v1.0) viven lo bastante y vuelve a 1,0 (docs/AUDIT_V1.md §48–49).
const CAMP_DAMAGE := 1.0
## Campamentos del mapa: [{"at": Vector3, "members": [id, …], "leader": nombre?}]
## (ArenaBuilder.camp_layout). Con "leader", el primer miembro es jefe de grupo.
var camps: Array = []
## Enemigos vivos de cada campamento (mismo orden que `camps`).
var _camp_alive: Array = []
## Separación de los miembros de un grupo alrededor de su centro.
const CAMP_SPREAD := 1.7
## v0.84.0: campamentos por turnos (el prólogo). Sale el primero; el siguiente aparece cuando
## de los que hay queda STAGE_LEFT o menos vivos, STAGE_DELAY segundos después. Antes salían
## los cinco a la vez (doce enemigos) mientras aún se aprendía a moverse.
var staged := false
const STAGE_LEFT := 1
const STAGE_DELAY := 1.4
## Mientras devuelva true, el siguiente campamento espera (v1.0.1): el prólogo lo usa para
## que una lección de menú (la primera pieza, el primer nivel) tenga su rato de calma en
## cuanto cae el grupo en curso, en vez de quedar para después del jefe.
var stage_hold := Callable()
## Tope de la espera: si la lección no llega a salir, el claro no se queda vacío.
const STAGE_HOLD_MAX := 12.0
var _next_camp := 0
var _stage_waiting := false


func setup(player: Player, arena: ArenaBuilder) -> void:
	_player = player
	_arena = arena
	if spawn_seed != 0:
		_rng.seed = spawn_seed
	else:
		_rng.randomize()
	_timer = first_spawn_delay
	_running = true


func get_target_alive() -> int:
	return mini(max_alive, base_alive + int((_player.level.level - 1) / 2.0))


func _process(delta: float) -> void:
	if not camps.is_empty():
		return
	if not _running or paused or enemy_scenes.is_empty() or _player.health.is_dead:
		return
	if _alive >= get_target_alive():
		return
	_timer -= delta
	if _timer <= 0.0:
		_spawn()
		_timer = respawn_delay if _alive >= base_alive else 0.35


func _spawn() -> void:
	var scene := enemy_scenes[_pick_index()]
	PerfMonitor.mark(&"aparición")
	var enemy := scene.instantiate() as Enemy
	var point := _arena.random_spawn_point(_rng, _player.global_position, min_distance_to_player)
	add_child(enemy)
	enemy.global_position = point
	enemy.died.connect(_on_enemy_died)
	_alive += 1
	_regular.append(enemy)
	CombatFX.spawn_puff(point)


## Hace aparecer un enemigo especial (un jefe) lejos del jugador, o en `at` si se
## da. No cuenta para la población normal; al morir también avisa con enemy_killed.
## `fanfare` falso: sin onda de aviso (guardias que ya estaban ahí al llegar).
## `leader`: título si sale como jefe de grupo (salas de reto del templo).
## `summon`: lo invoca un jefe en mitad de su pelea; sale sin la vida por nivel de los
## enemigos comunes (EnemyData.level_health), que está medida para campamentos y no para
## acompañar a un jefe.
func spawn_special(scene: PackedScene, min_distance: float = 9.0, at: Vector3 = Vector3.INF, fanfare: bool = true, leader: String = "", summon: bool = false) -> Enemy:
	var enemy := scene.instantiate() as Enemy
	if leader != "" and enemy.data:
		enemy.data = enemy.data.as_leader(leader)
	if summon and enemy.data and enemy.data.level_health > 0.0:
		enemy.data = enemy.data.duplicate() as EnemyData
		enemy.data.level_health = 0.0
	var point := at if at != Vector3.INF else _arena.random_spawn_point(_rng, _player.global_position, min_distance)
	add_child(enemy)
	enemy.global_position = point
	enemy.died.connect(func(dead: Enemy) -> void: enemy_killed.emit(dead))
	if fanfare:
		CombatFX.spawn_puff(point)
		CombatFX.shockwave(point, Color(1.0, 0.85, 0.3), 4.0, 0.6)
	return enemy


## Añade un enemigo ya preparado en `at` (los pequeños de un Divisor). Al caer avisa con
## enemy_killed, como los especiales; no cuenta para su campamento.
func add_extra(enemy: Enemy, at: Vector3) -> void:
	add_child(enemy)
	enemy.global_position = _free_near(at)
	enemy.died.connect(func(dead: Enemy) -> void: enemy_killed.emit(dead))


# --- Campamentos -----------------------------------------------------------------

## Pone todos los campamentos (los que sigan vivos se quitan antes, sin contar bajas).
func spawn_camps() -> void:
	clear_camps(false)
	_camp_alive.clear()
	for i in camps.size():
		_camp_alive.append([] as Array[Enemy])
	_stage_waiting = false
	_next_camp = 1 if staged else camps.size()
	for i in (mini(1, camps.size()) if staged else camps.size()):
		_spawn_camp(i, false)


## ¿Quedan campamentos por salir (modo por turnos)?
func camps_waiting() -> int:
	return maxi(0, camps.size() - _next_camp)


func _spawn_camp(i: int, puff: bool) -> void:
	var camp: Dictionary = camps[i]
	var members: Array = camp["members"]
	var alive: Array[Enemy] = []
	for k in members.size():
		var scene: PackedScene = camp_scenes.get(members[k])
		if scene == null:
			continue
		var angle := TAU * k / maxf(1.0, members.size()) + i * 1.3
		var at := _free_near(camp["at"] + Vector3(cos(angle), 0, sin(angle)) * (CAMP_SPREAD if members.size() > 1 else 0.0))
		var enemy := scene.instantiate() as Enemy
		# Jefe de grupo (v0.54.0): el primero del campamento, si el campamento lo nombra.
		if k == 0 and camp.has("leader") and enemy.data:
			enemy.data = enemy.data.as_leader(String(camp["leader"]))
		else:
			# v0.77.0: a veces, un élite con rasgo (EliteAffix).
			var affix := EliteAffix.roll(_rng, enemy.data)
			if affix != &"":
				enemy.data = EliteAffix.make_data(enemy.data, affix)
		# El daño de campamento va sobre los datos (CAMP_DAMAGE); el escalado, en _ready.
		if enemy.data:
			enemy.data = enemy.data.duplicate() as EnemyData
			enemy.data.attack_damage = roundi(enemy.data.attack_damage * CAMP_DAMAGE)
		add_child(enemy)
		enemy.global_position = at
		enemy.died.connect(_on_camp_enemy_died.bind(i))
		alive.append(enemy)
		if puff:
			CombatFX.spawn_puff(at)
	_camp_alive[i] = alive


## Modo por turnos: saca el siguiente campamento si los de ahora casi han caído.
func _advance_stage() -> void:
	if not staged or _stage_waiting or _next_camp >= camps.size() or camp_alive_count() > STAGE_LEFT:
		return
	_stage_waiting = true
	await get_tree().create_timer(STAGE_DELAY, false).timeout
	var held := 0.0
	while is_inside_tree() and stage_hold.is_valid() and stage_hold.call() and held < STAGE_HOLD_MAX:
		await get_tree().create_timer(0.25, false).timeout
		held += 0.25
	_stage_waiting = false
	if not is_inside_tree() or paused or _next_camp >= camps.size() or _camp_alive.size() != camps.size():
		return
	PerfMonitor.mark(&"aparición")
	_spawn_camp(_next_camp, true)
	_next_camp += 1


## Descansar en una hoguera: todos los grupos vuelven a su sitio.
func respawn_camps() -> void:
	spawn_camps()
	for list: Array in _camp_alive:
		for enemy: Enemy in list:
			CombatFX.spawn_puff(enemy.global_position)


## Quita los enemigos de los campamentos (sin contar como bajas).
func clear_camps(puff: bool = true) -> void:
	for list: Array in _camp_alive:
		for enemy: Enemy in list:
			if is_instance_valid(enemy) and enemy.is_alive():
				if puff:
					CombatFX.spawn_puff(enemy.global_position)
				enemy.queue_free()
	_camp_alive.clear()


## Cuántos enemigos de campamento siguen vivos.
func camp_alive_count() -> int:
	var count := 0
	for list: Array in _camp_alive:
		for enemy: Enemy in list:
			if is_instance_valid(enemy) and enemy.is_alive():
				count += 1
	return count


func _on_camp_enemy_died(enemy: Enemy, camp_index: int) -> void:
	if camp_index < _camp_alive.size():
		(_camp_alive[camp_index] as Array).erase(enemy)
	enemy_killed.emit(enemy)
	_advance_stage()


## El punto libre más cercano a `point` (en espiral), dentro del mapa.
func _free_near(point: Vector3) -> Vector3:
	var limit := _arena.extents() - Vector2(1.5, 1.5)
	for step in 12:
		var radius := step * 0.6
		for k in (1 if step == 0 else 8):
			var angle := TAU * k / 8.0
			var candidate := point + Vector3(cos(angle), 0, sin(angle)) * radius
			candidate.x = clampf(candidate.x, -limit.x, limit.x)
			candidate.z = clampf(candidate.z, -limit.y, limit.y)
			if _arena.is_free(candidate, 0.8):
				return candidate
	return point


func _pick_index() -> int:
	if spawn_weights.size() != enemy_scenes.size():
		return _rng.randi() % enemy_scenes.size()
	var total := 0.0
	for weight in spawn_weights:
		total += maxf(0.0, weight)
	var roll := _rng.randf() * total
	for i in spawn_weights.size():
		roll -= maxf(0.0, spawn_weights[i])
		if roll <= 0.0:
			return i
	return enemy_scenes.size() - 1


## Retira la población normal sin que cuente como bajas (fin del entrenamiento).
func despawn_regular() -> void:
	for enemy in _regular:
		if is_instance_valid(enemy) and enemy.is_alive():
			CombatFX.spawn_puff(enemy.global_position)
			enemy.queue_free()
	_regular.clear()
	_alive = 0
	_timer = first_spawn_delay


func _on_enemy_died(enemy: Enemy) -> void:
	_regular.erase(enemy)
	_alive -= 1
	enemy_killed.emit(enemy)
