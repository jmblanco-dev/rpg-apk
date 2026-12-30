class_name TempleRooms
extends RefCounted
## El templo como mazmorra (v0.55.0), aparte de RegionDirector: puertas con candado y del
## jefe, llaves, mapa y brújula del templo, salas pisadas (para el mapa) y salas de reto que
## se cierran con barrotes hasta acabar con sus oleadas. Las salas de jefe también se
## cierran mientras dura la pelea.

const WAVE_PAUSE := 0.8
const ITEM_COLOR := Color(1.0, 0.85, 0.4)

var director: RegionDirector
var room := Vector2i(-1, -1)
## Reto en marcha (&"" = ninguno), oleada y enemigos vivos de la oleada.
var challenge: StringName = &""
var wave := -1
var alive: Array[Enemy] = []
var _wave_wait := 0.0
var _boss_room := false
var _pool_hint := false
## v0.73.0, salas a oscuras: la sala en la que está el héroe, las que se ven (esa y la de
## al lado al cruzar una puerta abierta) y los enemigos dormidos de las demás.
var sight := Vector2i(-1, -1)
var shown := {}
var _sleepers: Array[Enemy] = []
## A qué distancia de una puerta abierta se empieza a ver la sala del otro lado.
const PEEK := 2.4
## v0.74.0, pistas de Lumo si llevas un rato sin avanzar (TempleHints).
var stuck_time := 0.0
var _progress := ""
var _progress_check := 0.0
const ROOM_COLOR := Color(0.75, 0.85, 1.0)


func _init(owner: RegionDirector) -> void:
	director = owner


func _temple() -> TempleBuilder:
	return director.arena as TempleBuilder


func _floor() -> int:
	return director.temple_floor


func setup() -> void:
	var temple := _temple()
	for id: StringName in temple.doors:
		var door: TempleDoor = temple.doors[id]
		if door.kind in [&"lock", &"boss"]:
			if director.state.is_temple_door_open(id):
				door.open(false)
			door.interactable.interacted.connect(func(_who: Player) -> void: _try_door(id))
	refresh_map()
	_update_sight(false)
	_rescue_key()


## v0.83.0: si gastaste las llaves de forma que un candado ya no se puede abrir, las raíces
## dejan una llave nueva (RegionState.temple_key_stranded). Nunca hay callejón sin salida.
func _rescue_key() -> void:
	if not director.state.rescue_temple_key():
		return
	Sfx.play(Sfx.ITEM_GET)
	director.hud.banner.show_ribbon("LLAVE PEQUEÑA", "Las raíces del templo sueltan una llave (llaves: %d)" % director.state.small_keys(), ITEM_COLOR, 2.6)
	director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "¡Mira! Las raíces han soltado una llave. El templo no quiere dejarte ninguna puerta cerrada para siempre."))
	refresh_map()
	GameSession.save_now()


## Cada fotograma (RegionDirector._process en el templo).
func process(delta: float) -> void:
	_update_sight(true)
	var cell := TempleBuilder.room_of(director.player.global_position)
	if cell != room and inside(cell, director.player.global_position):
		room = cell
		_enter_room(cell)
	if _floor() == 1 and not _pool_hint and not director.state.is_drained() and director.player.global_position.distance_to(RegionOne.SAP_POOL) < 3.6:
		_pool_hint = true
		director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "Una poza de savia espesa… y algo brilla en el fondo. Por aquí no se vacía; quizá desde el piso de arriba."))
	_watch_progress(delta)
	if challenge != &"":
		_run_challenge(delta)
	elif _boss_room and not _boss_alive():
		_boss_room = false
		_temple().bar_room(room, false)


# --- Pistas de Lumo --------------------------------------------------------------------

## Cuenta el tiempo sin avanzar (sólo explorando: no en combate, retos, jefes ni diálogos).
## Al llegar a TempleHints.STUCK_TIME, Lumo da la pista que toque y el reloj vuelve a cero.
func _watch_progress(delta: float) -> void:
	_progress_check -= delta
	if _progress_check <= 0.0:
		_progress_check = 1.0
		var mark := TempleHints.progress_mark(_floor(), director.state)
		if mark != _progress:
			_progress = mark
			stuck_time = 0.0
	if challenge != &"" or _boss_room or director.hud.dialogue.is_busy() or director.player.is_in_combat():
		return
	stuck_time += delta
	if stuck_time >= TempleHints.STUCK_TIME:
		stuck_time = 0.0
		give_hint()


func give_hint() -> void:
	director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, TempleHints.next_hint(_floor(), director.state)))
	PlaytestLog.note("pista", "templo · piso %d" % _floor())


# --- Salas a oscuras -------------------------------------------------------------------

func _update_sight(animated: bool) -> void:
	var temple := _temple()
	if sight == Vector2i(-1, -1):
		animated = false
	var at := director.player.global_position
	var cell := TempleBuilder.room_of(at)
	var now := {cell: true}
	for id in TempleLayout.doors_of_room(_floor(), cell):
		var door: TempleDoor = temple.doors.get(id)
		if door == null or not door.is_open or door.barred:
			continue
		var point := TempleLayout.door_point(id)
		if Vector2(at.x - point.x, at.z - point.z).length() < PEEK:
			var data: Array = TempleLayout.DOORS[id]
			now[data[2] if data[1] == cell else data[1]] = true
	if cell != sight:
		sight = cell
		temple.shape_veils(cell, _lean())
	if now != shown or not animated:
		shown = now
		for c in TempleLayout.GRID:
			for r in TempleLayout.GRID:
				var room_cell := Vector2i(c, r)
				temple.set_veil(room_cell, not shown.has(room_cell), animated)
	_sleep_unseen()


## Desplazamiento en XZ hacia la cámara por metro de alto (los rayos de vista).
func _lean() -> Vector2:
	var camera := director.get_viewport().get_camera_3d()
	if camera == null:
		return Vector2(0.65, 0.65)
	var view := -camera.global_transform.basis.z
	if view.y > -0.05:
		return Vector2.ZERO
	return Vector2(-view.x, -view.z) / -view.y


## Los enemigos de las salas que no se ven se duermen; al verse la sala, despiertan.
func _sleep_unseen() -> void:
	for node in director.get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy and enemy.is_alive() and not shown.has(TempleBuilder.room_of(enemy.global_position)):
			enemy.set_dormant(true)
			_sleepers.append(enemy)
	var still: Array[Enemy] = []
	for enemy in _sleepers:
		if not is_instance_valid(enemy) or not enemy.is_alive():
			continue
		if shown.has(TempleBuilder.room_of(enemy.global_position)):
			enemy.set_dormant(false)
		else:
			still.append(enemy)
	_sleepers = still


## ¿Bien dentro de la sala? (lejos de sus puertas: los barrotes no atrapan al héroe en el
## hueco)
static func inside(cell: Vector2i, point: Vector3, margin: float = 2.5) -> bool:
	var offset := point - TempleLayout.center(cell)
	var reach := TempleLayout.ROOM * 0.5 - margin
	return absf(offset.x) < reach and absf(offset.z) < reach


func _boss_alive() -> bool:
	var boss: Enemy = director.main.boss
	return boss != null and is_instance_valid(boss) and boss.is_alive()


func _enter_room(cell: Vector2i) -> void:
	if director.state.see_room(_floor(), cell):
		refresh_map()
		# v0.74.0: al pisar una sala por primera vez, su nombre (para orientarse sin flecha).
		var title := TempleLayout.room_name(_floor(), cell)
		if title != "":
			director.hud.show_notice("Templo · piso %d" % _floor(), title, ROOM_COLOR, 2.0)
	var id := TempleLayout.challenge_in(_floor(), cell)
	if id != &"" and not director.state.challenge_done(id) and challenge == &"":
		_start_challenge(id)


# --- Puertas y objetos ----------------------------------------------------------------

func _try_door(id: StringName) -> void:
	var door: TempleDoor = _temple().doors[id]
	var reason := director.state.open_temple_door(id)
	if reason != "":
		Sfx.play(Sfx.SKILL_FAIL)
		director.hud.show_toast(reason, Color(0.9, 0.85, 0.75), 2.0)
		return
	door.open(true)
	Sfx.play(Sfx.LOCK_OPEN)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	if door.kind == &"boss":
		director.hud.show_toast("La llave grande gira… la puerta del corazón se abre", ITEM_COLOR, 2.6)
	else:
		director.hud.show_toast("Abres el candado (llaves: %d)" % director.state.small_keys(), ITEM_COLOR, 2.0)
	refresh_map()
	GameSession.save_now()
	_rescue_key()


## Un cofre del templo con objeto: lo da en vez del botín. true si lo era.
func take_chest_item(chest_id: StringName) -> bool:
	var item: StringName = TempleLayout.CHEST_ITEMS.get(chest_id, &"")
	if item == &"":
		return false
	director.state.take_temple_item(item)
	Sfx.play(Sfx.ITEM_GET)
	var text: String = TempleLayout.ITEM_NAMES[item]
	match item:
		&"small_key":
			text = "¡Llave pequeña! (llaves: %d)" % director.state.small_keys()
		&"big_key":
			text = "¡La llave grande! Abre la puerta del corazón del templo"
		&"map":
			text = "¡Mapa del templo! Ya ves todas las salas"
		&"compass":
			text = "¡Brújula del templo! Marca los cofres y el jefe"
	director.hud.banner.show_ribbon(String(TempleLayout.ITEM_NAMES[item]).to_upper(), text, ITEM_COLOR, 2.4)
	refresh_map()
	return true


## Lo que pinta el mapa: salas pisadas, mapa, brújula y llaves; y qué cofres se marcan.
func refresh_map() -> void:
	var temple := _temple()
	var state := director.state
	var seen := {}
	for cell: Vector2i in TempleLayout.ROOMS.get(_floor(), {}):
		if state.is_room_seen(_floor(), cell):
			seen[cell] = true
	temple.map_state = {"seen": seen, "map": state.has_temple_map(), "compass": state.has_compass(), "keys": state.small_keys(), "big": state.has_big_key(), "sap": state.sap_level()}
	director.hud.set_dungeon_pouch(temple.map_state)
	for id: StringName in director._chests:
		var chest: RegionChest = director._chests[id]
		if is_instance_valid(chest):
			chest.set_marked(state.has_compass() or seen.has(TempleBuilder.room_of(chest.global_position)))


# --- Salas de reto -------------------------------------------------------------------------

func _start_challenge(id: StringName) -> void:
	challenge = id
	wave = -1
	_wave_wait = WAVE_PAUSE
	_temple().bar_room(room, true)
	Sfx.play(Sfx.BOSS_DIE)
	director.hud.banner.show_ribbon("¡SALA DE RETO!", "Las puertas se cierran: acaba con todos", Color(1.0, 0.6, 0.35), 2.2)


func _run_challenge(delta: float) -> void:
	var still: Array[Enemy] = []
	for enemy in alive:
		if is_instance_valid(enemy) and enemy.is_alive():
			still.append(enemy)
	alive = still
	if not alive.is_empty():
		return
	_wave_wait -= delta
	if _wave_wait > 0.0:
		return
	var waves: Array = TempleLayout.CHALLENGES[challenge][2]
	wave += 1
	if wave >= waves.size():
		_win_challenge()
		return
	var members: Array = waves[wave]
	var data: Array = TempleLayout.CHALLENGES[challenge]
	var leaders: Dictionary = data[3] if data.size() > 3 else {}
	var center := TempleLayout.center(data[1])
	for k in members.size():
		var scene: PackedScene = director.spawner.camp_scenes.get(members[k])
		if scene == null:
			continue
		var angle := TAU * k / members.size() + wave * 0.7
		var at := center + Vector3(cos(angle), 0, sin(angle)) * 4.5
		var leader: String = leaders.get(wave, "") if k == 0 else ""
		alive.append(director.spawner.spawn_special(scene, 0.0, at, true, leader))
	_wave_wait = WAVE_PAUSE
	if wave > 0:
		director.hud.show_toast("Oleada %d de %d" % [wave + 1, waves.size()], Color(1.0, 0.75, 0.45), 1.6)


func _win_challenge() -> void:
	var id := challenge
	challenge = &""
	wave = -1
	_temple().bar_room(TempleLayout.CHALLENGES[id][1], false)
	if director.state.win_challenge(id):
		Sfx.play(Sfx.LEVEL_UP)
		director.hud.show_toast("¡Reto superado! Algo aparece en la sala", Color(0.7, 1.0, 0.6), 2.4)
		director._refresh_chests(true)
		refresh_map()
		GameSession.save_now()


## Al despertar un jefe en su sala: se cierra hasta que caiga.
func on_boss_spawned() -> void:
	_boss_room = true
	_temple().bar_room(room, true)


## El jefe cae: los barrotes bajan ya (sin esperar al siguiente fotograma de juego).
func on_boss_down() -> void:
	if _boss_room:
		_boss_room = false
		_temple().bar_room(room, false)
