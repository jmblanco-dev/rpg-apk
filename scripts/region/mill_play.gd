class_name MillPlay
extends RefCounted
## Reglas del Molino hundido (v1.2, MillBuilder): dos aguas y tres ruedas de compuerta.
##
##   · El agua primera corre por el brazo del SUR o por el del ESTE (rueda a, en la entrada).
##   · El agua segunda corre por el brazo del NORTE, por el del OESTE (rueda b, cámara
##     suroeste) o llena la alberca (rueda c, cámara noreste). Las ruedas b y c sólo la
##     mueven si está en el brazo del norte o en el suyo: si no, giran en vacío.
##
## Con agua, la balsa de un brazo flota y se cruza; sin agua queda varada. Así, la alcoba de
## la esquirla pide el agua segunda al oeste; el cofre de la alberca, en la alberca; y la
## sala de la muela (el reto final), de vuelta en el norte con la primera en el este.
## Nunca se queda nadie encerrado: ninguna cámara sin rueda cambia mientras se está dentro.
##
## En el Bosque pone la puerta (la del molino de la cascada). Lo llama RegionDirector.

const FLAG_EAST := "r1_mill_east"
const FLAG_SECOND := "r1_mill_second"
const FLAG_DONE := "r1_mill_done"
const FLAG_SEEN := "r1_mill_seen"
const NORTH := 0
const WEST := 1
const POND := 2
const ACHIEVEMENT := &"r1_mill"
## La sala de la muela: [tipo, jefe de grupo].
const WAVES: Array = [
	[[&"shroom", ""], [&"shroom", ""], [&"wolf", ""]],
	[[&"wraith", ""], [&"wraith", ""], [&"beetle", ""]],
	[[&"beetle", RegionOne.LEADER_BEETLE], [&"wolf", ""], [&"wolf", ""], [&"wraith", ""]],
]
const WAVE_LEVELS := Vector2i(7, 9)
const HALL_TRIGGER := 3.0
const HALL_LEAVE := 17.0
const COLOR := Color(0.6, 0.88, 1.0)

var director: RegionDirector
var mill: MillBuilder
var door: Interactable
var running := false
var wave := -1
var alive: Array[Enemy] = []
var _wait := 0.0


## ¿Lleva agua el brazo `arm` (&"s", &"e", &"n", &"w")?
static func flooded(arm: StringName, east: bool, second: int) -> bool:
	match arm:
		&"s":
			return not east
		&"e":
			return east
		&"n":
			return second == NORTH
		&"w":
			return second == WEST
	return false


## Girar la rueda `wheel`: [agua primera al este, dónde queda la segunda, ¿se movió?].
static func turn(wheel: StringName, east: bool, second: int) -> Array:
	match wheel:
		&"a":
			return [not east, second, true]
		&"b":
			if second == POND:
				return [east, second, false]
			return [east, WEST if second == NORTH else NORTH, true]
		&"c":
			if second == WEST:
				return [east, second, false]
			return [east, POND if second == NORTH else NORTH, true]
	return [east, second, false]


func _init(owner: RegionDirector) -> void:
	director = owner


func east() -> bool:
	return bool(director.story.flag(FLAG_EAST, false))


func second() -> int:
	return int(director.story.flag(FLAG_SECOND, NORTH))


func done() -> bool:
	return bool(director.story.flag(FLAG_DONE, false))


func setup() -> void:
	if director.place == RegionOne.FOREST:
		_setup_door()
		return
	if director.place != RegionOne.MILL:
		return
	mill = director.arena as MillBuilder
	mill.exit_door.interactable.interacted.connect(func(_who: Player) -> void: director._go(RegionOne.FOREST, "door:mill"))
	for id: StringName in mill.wheels:
		(mill.wheels[id] as Interactable).interacted.connect(func(_who: Player) -> void: _on_wheel(id))
	_show(false)


func process(delta: float) -> void:
	if mill == null:
		return
	# El saludo de Lumo, la primera vez (aquí y no en setup: el HUD aún no existe allí).
	if not director.story.flag(FLAG_SEEN, false) and director.hud and director.hud.dialogue:
		director.story.set_flag(FLAG_SEEN, true)
		director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "La sala de máquinas del molino… Las balsas sólo flotan donde corre el agua. Esas ruedas de compuerta la cambian de brazo."))
	if done():
		return
	var player := director.player
	var hall: Vector3 = RegionOne.MILL_HALL
	var away := Vector2(player.global_position.x - hall.x, player.global_position.z - hall.z).length()
	if not running:
		if away < HALL_TRIGGER and not player.health.is_dead:
			_start()
		return
	if player.health.is_dead or away > HALL_LEAVE:
		_stop()
		return
	var still: Array[Enemy] = []
	for enemy in alive:
		if is_instance_valid(enemy) and enemy.is_alive():
			still.append(enemy)
	alive = still
	if not alive.is_empty():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	wave += 1
	if wave >= WAVES.size():
		_win()
		return
	_spawn_wave(wave)
	_wait = 1.0
	director.hud.show_toast("Oleada %d de %d" % [wave + 1, WAVES.size()], COLOR, 1.4)


## La puerta del molino de la cascada, en el Bosque.
func _setup_door() -> void:
	door = Interactable.new()
	door.name = "MillDoor"
	door.prompt = "Bajar al Molino hundido"
	door.radius = 2.2
	door.glint = true
	director.arena.add_child(door)
	door.global_position = RegionOne.MILL_DOOR
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
	marker.pin_to_edge = false
	door.add_child(marker)
	door.interacted.connect(func(_who: Player) -> void: director._go(RegionOne.MILL, ""))


func _show(animated: bool) -> void:
	for arm: StringName in MillBuilder.ARMS:
		mill.show_arm(arm, flooded(arm, east(), second()), animated)
	mill.show_pond(second() == POND, animated)


func _on_wheel(id: StringName) -> void:
	var result := turn(id, east(), second())
	mill.turn_wheel(id)
	if not result[2]:
		Sfx.play(Sfx.UI_TAP)
		var where := "en la alberca" if second() == POND else "en el brazo del oeste"
		director.hud.show_toast("La rueda gira en vacío: el agua está %s" % where, Color(1.0, 0.7, 0.55), 2.4)
		return
	director.story.set_flag(FLAG_EAST, result[0])
	director.story.set_flag(FLAG_SECOND, result[1])
	Sfx.play(Sfx.BOSS_DIE)
	var text := ""
	match id:
		&"a":
			text = "El agua pasa al brazo del este" if result[0] else "El agua vuelve al brazo del sur"
		&"b":
			text = "El agua pasa al brazo del oeste" if result[1] == WEST else "El agua vuelve al brazo del norte"
		&"c":
			text = "El agua llena la alberca" if result[1] == POND else "El agua vuelve al brazo del norte"
	director.hud.show_toast(text, COLOR, 2.2)
	_show(true)
	GameSession.save_now()


func _start() -> void:
	running = true
	wave = -1
	_wait = 1.2
	alive.clear()
	Sfx.play(Sfx.BOSS_DIE)
	director.hud.banner.show_ribbon("LA SALA DE LA MUELA", "Vence las tres oleadas", COLOR, 2.4)


func _stop() -> void:
	running = false
	wave = -1
	for enemy in alive:
		if is_instance_valid(enemy):
			enemy.queue_free()
	alive.clear()


func _spawn_wave(index: int) -> void:
	var members: Array = WAVES[index]
	var center: Vector3 = RegionOne.MILL_HALL
	var levels := EnemyScaling.zone_levels
	EnemyScaling.zone_levels = WAVE_LEVELS
	for k in members.size():
		var scene: PackedScene = director.spawner.camp_scenes.get(members[k][0])
		if scene == null:
			continue
		var angle := TAU * k / members.size() + index * 0.9
		alive.append(director.spawner.spawn_special(scene, 0.0, center + Vector3(cos(angle), 0, sin(angle)) * 4.6, true, members[k][1]))
	EnemyScaling.zone_levels = levels


func _win() -> void:
	_stop()
	director.story.set_flag(FLAG_DONE, true)
	Sfx.play(Sfx.LEVEL_UP)
	CombatFX.burst(RegionOne.MILL_HALL + Vector3(0, 2.0, 0), COLOR, 26, 4.6, 0.11, 0.8, -2.0, 180.0)
	director.hud.show_toast("¡La muela calla! Un cofre aparece en la sala", COLOR, 3.2)
	director._claim(ACHIEVEMENT)
	director._refresh_chests(true)
	GameSession.save_now()
