class_name CaveDepths
extends RefCounted
## Las Raíces hondas (v0.59.0, piso 1 de la cueva), aparte de RegionDirector: la sala de
## las raíces es una sala de reto (se cierra con barrotes en el puente hasta acabar con
## sus oleadas, como las del templo), el corazón de raíz tiene su destello escondido y
## Lumo comenta lo que ve. Se baja por la sima de la cámara honda (SapSpots.sd_sink).

const CHALLENGE := &"c_depths"
## Oleadas del reto: la primera de cada oleada con jefe de grupo lleva su título.
const WAVES: Array = [
	[&"wolf", &"wolf", &"shroom"],
	[&"beetle", &"wraith", &"wraith"],
	[&"wolf", &"wolf", &"beetle", &"wraith"],
]
const LEADERS := {1: RegionOne.LEADER_BEETLE, 2: RegionOne.LEADER_WOLF}
const WAVE_PAUSE := 0.8
## Centro de la sala de las raíces (las oleadas salen a su alrededor).
const HALL := Vector3(-10.0, 0.0, 2.0)

var director: RegionDirector
var running := false
var wave := -1
var alive: Array[Enemy] = []
var _wait := 0.0
var _said := {}


func _init(owner: RegionDirector) -> void:
	director = owner


func _cave() -> CaveBuilder:
	return director.arena as CaveBuilder


func setup() -> void:
	if not GemRewards.has_claimed(director.player.progression, RegionOne.ROOT_HEART_SECRET):
		var spot := SecretSpot.new()
		spot.setup(RegionOne.ROOT_HEART_SECRET)
		director.arena.add_child(spot)
		spot.global_position = RegionOne.ROOT_HEART_SPOT
		spot.found.connect(func(secret: StringName, gems: int) -> void:
			director.hud.show_secret(GemRewards.display_name(secret), gems)
			GameSession.save_now())


## ¿Bien dentro de la sala de las raíces? (lejos del puente: los barrotes no atrapan al
## héroe en él)
static func in_hall(point: Vector3) -> bool:
	return RegionOne.CAVE_DEPTHS_B.grow(-1.0).has_point(Vector2(point.x, point.z)) and point.x < -5.0


func process(delta: float) -> void:
	var at := director.player.global_position
	if not running and not director.state.challenge_done(CHALLENGE) and in_hall(at):
		_start()
	if running:
		_run(delta)
	var flat := Vector2(at.x, at.z)
	if not _said.has(&"heart") and RegionOne.CAVE_DEPTHS_C.grow(-2.0).has_point(flat):
		_said[&"heart"] = true
		var lines: Array[DialogueLine] = [
			DialogueLine.make(StorySpeakers.LUMO, "El corazón de raíz… Rama me lo contaba de pequeño: aquí abajo late la savia de todo el bosque."),
			DialogueLine.make(StorySpeakers.LUMO, "Si la Penumbra hubiera llegado hasta aquí, no quedaría ni una hoja. Lo has protegido sin saberlo."),
		]
		director.hud.dialogue.play(lines)
	elif not _said.has(&"grate") and not director.state.is_seed_grown(&"sd_deep_root") and at.distance_to(SapSpots.SPOTS[&"sd_deep_root"]["gate"]) < 4.0:
		_said[&"grate"] = true
		director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "Detrás de la reja late algo verde… Esta reja no tiene cerradura. Quizá una raíz pueda levantarla desde dentro de la pared."))


func _start() -> void:
	running = true
	wave = -1
	_wait = WAVE_PAUSE
	_bar(true)
	Sfx.play(Sfx.BOSS_DIE)
	director.hud.banner.show_ribbon("¡SALA DE RETO!", "Las raíces cierran el puente: acaba con todos", Color(1.0, 0.6, 0.35), 2.2)


func _bar(on: bool) -> void:
	var door: TempleDoor = _cave().sap_gates.get(&"sd_deep_pit")
	if door:
		door.set_barred(on)


func _run(delta: float) -> void:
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
	var members: Array = WAVES[wave]
	for k in members.size():
		var scene: PackedScene = director.spawner.camp_scenes.get(members[k])
		if scene == null:
			continue
		var angle := TAU * k / members.size() + wave * 0.7
		var at := HALL + Vector3(cos(angle), 0, sin(angle)) * 4.5
		var leader: String = LEADERS.get(wave, "") if k == 0 else ""
		alive.append(director.spawner.spawn_special(scene, 0.0, at, true, leader))
	_wait = WAVE_PAUSE
	if wave > 0:
		director.hud.show_toast("Oleada %d de %d" % [wave + 1, WAVES.size()], Color(1.0, 0.75, 0.45), 1.6)


func _win() -> void:
	running = false
	wave = -1
	_bar(false)
	if director.state.win_challenge(CHALLENGE):
		Sfx.play(Sfx.LEVEL_UP)
		director.hud.show_toast("¡Reto superado! Algo aparece en la sala", Color(0.7, 1.0, 0.6), 2.4)
		director._refresh_chests(true)
		GameSession.save_now()
		if not director.state.is_seed_grown(&"sd_deep_root"):
			director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "Ese semillero junto a la pared… su raíz iría hacia la entrada, por dentro de la roca."))
