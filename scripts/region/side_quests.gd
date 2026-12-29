class_name SideQuests
extends RefCounted
## Secundarias de la v0.60.0 en el exterior, aparte de RegionDirector y ForestExtras: los
## datos (posiciones) y su lógica. Las piezas las pone SideProps.
##
##   r1_canal (Rama, tras «Semillas perdidas»): el canal del molino. Con el molino de la
##     cascada girando, se abren en orden tres compuertas de un canal viejo, de la rueda
##     del molino a la alberca del escarpe. Una compuerta sin agua no se abre (Lumo avisa).
##     Con la tercera, una rueda pequeña sube la reja de la alberca (paso sd_canal de
##     SapSpots, cerrado entre raíces: el test del trazado lo comprueba) y la poza se llena.
##   r1_lookouts (Sefi, tras su mapa): un mirador escondido en cada una de las seis zonas.
##     Al llegar aparece su cofre y se marcan en el mapa los cofres escondidos de cerca.
##   r1_dusk (Lumo, al acabar la región): la Prueba de la Penumbra, en un círculo de raíces
##     al suroeste del Claro. Cinco oleadas con jefes de grupo combinados, a nivel 10–12;
##     pide nivel 10 para empezar. Da el título «Vencedor de la Penumbra» (logro sin gemas:
##     las de la región están en su tope) y un cofre épico.

const CANAL_GATES: Array[Vector3] = [Vector3(25.0, 0.0, -77.0), Vector3(8.0, 0.0, -70.0), Vector3(-10.0, 0.0, -70.0)]
## Rueda pequeña que sube la reja de la alberca (fuera, junto a ella) y poza de dentro.
const POOL_WHEEL := Vector3(-20.4, 0.0, -74.6)
const POOL_BASIN := Vector3(-28.0, 0.0, -67.0)
const POOL_RECT := Rect2(-33.0, -76.0, 10.0, 12.0)
const LEVER_OFFSET := Vector3(0.6, 0.0, 1.8)

## Miradores: zona → [nombre, posición]. Uno por zona, algo apartado del camino. Su cofre
## (RegionOne.CHESTS c_look_<zona>) está a su lado.
const LOOKOUTS := {
	&"withered": ["Bosque marchito", Vector3(2.0, 0.0, 20.0)],
	&"waterfall": ["Cascada gris", Vector3(36.0, 0.0, -64.0)],
	&"fig_glade": ["Claro de la higuera", Vector3(-56.0, 0.0, 28.0)],
	&"hollow": ["Hondonada húmeda", Vector3(-8.0, 0.0, 82.0)],
	&"ridge": ["Cresta de ceniza", Vector3(76.0, 0.0, -33.0)],
	&"marsh": ["Ciénaga de raíces", Vector3(-50.0, 0.0, -14.0)],
}
const LOOKOUT_RADIUS := 2.6
## Desde un mirador se ven en el mapa los cofres escondidos que haya a esta distancia.
const LOOKOUT_VIEW := 60.0

## El círculo de la Penumbra: centro, entrada (TempleDoor; su Z local sale hacia la senda).
const DUSK_CENTER := Vector3(-88.0, 0.0, 76.0)
const DUSK_RADIUS := 8.5
const DUSK_GATE := Vector3(-80.4, 0.0, 72.2)
const DUSK_GATE_YAW := 2.034
const DUSK_CHALLENGE := &"f_dusk"
const DUSK_LEVEL := 10
## Franja de niveles de sus oleadas (el bosque es 2–9).
const DUSK_LEVELS := Vector2i(10, 12)
## Oleadas: [tipo, jefe de grupo ("" = normal)].
const DUSK_WAVES: Array = [
	[[&"wolf", RegionOne.LEADER_WOLF], [&"wolf", ""], [&"wolf", ""]],
	[[&"shroom", RegionOne.LEADER_SHROOM], [&"shroom", ""], [&"beetle", ""], [&"wraith", ""]],
	[[&"wraith", RegionOne.LEADER_WRAITH], [&"wraith", ""], [&"wolf", RegionOne.LEADER_WOLF], [&"wolf", ""]],
	[[&"beetle", RegionOne.LEADER_BEETLE], [&"beetle", ""], [&"shroom", RegionOne.LEADER_SHROOM], [&"shroom", ""]],
	[[&"wolf", RegionOne.LEADER_WOLF], [&"beetle", RegionOne.LEADER_BEETLE], [&"wraith", RegionOne.LEADER_WRAITH], [&"shroom", ""], [&"wolf", ""]],
]
const WAVE_PAUSE := 1.2

var director: RegionDirector
var built: SideProps.Built
var running := false
var wave := -1
var alive: Array[Enemy] = []
var _wait := 0.0
var _said := {}


func _init(owner: RegionDirector) -> void:
	director = owner


## Recorrido del agua: la rueda del molino, las tres compuertas y la reja de la alberca.
static func canal_course() -> Array[Vector3]:
	var course: Array[Vector3] = [RegionOne.SLUICE_WHEEL]
	course.append_array(CANAL_GATES)
	course.append(SapSpots.SPOTS[&"sd_canal"]["gate"])
	return course


static func canal_lever(index: int) -> Vector3:
	return CANAL_GATES[index] + LEVER_OFFSET


static func lookout_chest(id: StringName) -> StringName:
	return StringName("c_look_%s" % id)


static func in_dusk(point: Vector3) -> bool:
	return Vector2(point.x - DUSK_CENTER.x, point.z - DUSK_CENTER.z).length() < DUSK_RADIUS - 1.0


func _forest() -> ForestBuilder:
	return director.arena as ForestBuilder


func setup() -> void:
	built = _forest().side
	if built == null:
		return
	for i in built.canal_levers.size():
		built.canal_levers[i].interacted.connect(func(_who: Player) -> void: _on_lever(i))
	built.dusk_stone.interacted.connect(func(_who: Player) -> void: _on_dusk_stone())
	_show_canal(false)
	if director.state.challenge_done(DUSK_CHALLENGE):
		built.dusk_glow.visible = false


func _show_canal(animated: bool) -> void:
	SideProps.show_canal(built, director.state.is_solved(&"sluice"), director.state.canal_open(), animated)
	if director.state.is_seed_grown(&"sd_canal"):
		SideProps.fill_pool(built, false)


# --- El canal del molino -----------------------------------------------------------------

func _on_lever(index: int) -> void:
	var state := director.state
	var lumo := func(line: String) -> void: director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, line))
	if not director.story.is_active(&"r1_canal") and not director.story.is_done(&"r1_canal"):
		lumo.call("Una compuerta vieja, sin agua. La Abuela Rama sabrá de dónde venía este canal.")
		return
	if not state.is_solved(&"sluice"):
		lumo.call("El canal está seco: primero hay que hacer girar el molino de la cascada.")
		return
	if index > state.canal_open():
		lumo.call("Aquí no llega el agua todavía. Hay que abrirlas en orden, desde la del molino.")
		return
	if not state.open_canal(index):
		return
	Sfx.play(Sfx.UI_OPEN)
	_show_canal(true)
	director.story.notify(QuestObjective.Type.REACH, StringName("canal_%d" % index))
	if state.canal_open() == RegionState.CANAL_GATES:
		var gate: TempleDoor = _forest().sap_gates.get(&"sd_canal")
		if gate:
			gate.open(true)
		SideProps.fill_pool(built, true)
		director.hud.show_toast("El agua llega a la alberca:\nla rueda sube la reja", Color(0.6, 0.85, 1.0), 2.8)
	else:
		director.hud.show_toast("Compuerta abierta (%d/%d)" % [state.canal_open(), RegionState.CANAL_GATES], Color(0.6, 0.85, 1.0), 2.0)
	GameSession.save_now()


# --- Cada ZONE_POLL ---------------------------------------------------------------------

func poll(at: Vector3) -> void:
	var story := director.story
	# Miradores: cuentan aunque la misión no haya empezado (se avisa al empezarla).
	for id: StringName in LOOKOUTS:
		var spot: Vector3 = LOOKOUTS[id][1]
		if director.state.is_lookout_found(id) or Vector2(at.x - spot.x, at.z - spot.z).length() > LOOKOUT_RADIUS:
			continue
		_find_lookout(id)
	if story.is_active(&"r1_canal") and POOL_RECT.has_point(Vector2(at.x, at.z)):
		story.notify(QuestObjective.Type.REACH, &"canal_pool")
	# La Prueba: Lumo la propone fuera de la aldea, con la región acabada.
	if story.is_done(&"r1_heart") and not RegionOne.in_village(at) and story.can_start(story.catalog.find(&"r1_dusk")):
		story.start(&"r1_dusk")
	if story.is_active(&"r1_dusk") and at.distance_to(DUSK_CENTER) < DUSK_RADIUS + 2.0:
		story.notify(QuestObjective.Type.REACH, &"dusk")


func _find_lookout(id: StringName) -> void:
	if not director.state.find_lookout(id):
		return
	var name: String = LOOKOUTS[id][0]
	Sfx.play(Sfx.UI_TAP)
	director.hud.show_toast("Mirador de Sefi: %s" % name, Color(0.55, 0.8, 1.0), 2.4)
	var view := director.get_viewport().get_camera_3d() as IsoCamera
	if view:
		view.survey()
	var flag: Node3D = built.lookouts.get(id)
	if flag:
		flag.create_tween().tween_property(flag, "rotation:y", flag.rotation.y + TAU, 0.8).set_trans(Tween.TRANS_BACK)
	# Desde lo alto se ven los cofres escondidos de cerca.
	var spot: Vector3 = LOOKOUTS[id][1]
	var seen := 0
	for chest_id: StringName in RegionOne.HIDDEN_CHESTS:
		var chest_at: Vector3 = RegionOne.CHESTS[chest_id][2]
		if chest_at.distance_to(spot) > LOOKOUT_VIEW or director.state.is_chest_open(chest_id) or director.story.flag("r1_hseen_%s" % chest_id, false):
			continue
		director.story.set_flag("r1_hseen_%s" % chest_id, true)
		if director._chests.has(chest_id):
			(director._chests[chest_id] as RegionChest).set_marked(true)
		seen += 1
	if seen > 0 and not _said.has(&"hidden"):
		_said[&"hidden"] = true
		director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "¡Desde aquí se ve un cofre escondido! Lo he apuntado en el mapa."))
	# v0.76.1: el primer mirador que se pisa empieza la misión (antes se encontraban
	# los seis sin saberlo y, al hablar con Sefi, la misión duraba 3 s).
	var story := director.story
	if story.can_start(story.catalog.find(&"r1_lookouts")):
		story.mark_seen("intro:r1_lookouts")
		story.start(&"r1_lookouts")  # on_quest_started cuenta éste y los de antes
		director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "¡Una cinta azul! Es un mirador de Sefi: dejó uno en lo alto de cada zona. ¡Vamos a por los seis!"))
	else:
		story.notify(QuestObjective.Type.REACH, &"lookout")
	director._refresh_chests(true)
	GameSession.save_now()


## Al empezar una misión, lo que ya estaba hecho.
func on_quest_started(quest: QuestData) -> void:
	if quest.id == &"r1_lookouts":
		var found := director.state.lookouts_found()
		if found > 0:
			director.story.notify(QuestObjective.Type.REACH, &"lookout", found)


func on_rama_talk() -> bool:
	# El canal parte del molino ya girando: antes de la compuerta de la cascada, la misión
	# hablaba de un molino que aún estaba quieto.
	if not director.state.is_solved(&"sluice"):
		return false
	return director.story.start(&"r1_canal")


func on_sefi_talk() -> bool:
	return director.story.start(&"r1_lookouts")


## Marcadores de lo que piden las misiones.
func refresh() -> void:
	if built == null:
		return
	for i in built.canal_levers.size():
		director._mark(built.canal_levers[i], director._objective_kind(QuestObjective.Type.REACH, StringName("canal_%d" % i)))
	var dusk := director._objective_kind(QuestObjective.Type.REACH, &"dusk")
	if dusk < 0:
		dusk = director._objective_kind(QuestObjective.Type.REACH, &"dusk_won")
	director._mark(built.dusk_stone, dusk)


## Dónde señalar los objetivos ([lugar, piso, posición]…). null si no es de aquí. Estático:
## también desde la cueva y el templo (allí no hay SideQuests), para la flecha.
static func target_spots_static(director: RegionDirector, target: StringName) -> Variant:
	var forest := func(at: Vector3) -> Array: return [[RegionOne.FOREST, 0, at]]
	match target:
		&"canal_0", &"canal_1", &"canal_2":
			return forest.call(canal_lever(int(String(target).right(1))))
		&"canal_pool":
			return forest.call(SapSpots.SPOTS[&"sd_canal"]["inside"])
		&"dusk", &"dusk_won":
			return forest.call(DUSK_CENTER + Vector3(1.6, 0, 1.6))
		&"lookout":
			# A la zona; dentro de ella, al mirador (están algo escondidos).
			var spots: Array = []
			var here := RegionOne.zone_at(director.player.global_position) if director.player else &""
			for id: StringName in LOOKOUTS:
				if director.state.is_lookout_found(id):
					continue
				var at: Vector3 = LOOKOUTS[id][1] if id == here else RegionOne.ZONES[id][1]
				spots.append([RegionOne.FOREST, 0, at])
			return spots
	return null


# --- La Prueba de la Penumbra ----------------------------------------------------------------

func _on_dusk_stone() -> void:
	if running:
		return
	var lumo := func(line: String) -> void: director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, line))
	if director.state.challenge_done(DUSK_CHALLENGE):
		lumo.call("La piedra ya está fría. Aquí no queda ni una sombra.")
		return
	if not director.story.is_done(&"r1_heart"):
		lumo.call("Esta piedra late con Penumbra… Mejor no tocarla hasta que el bosque recupere su corazón.")
		return
	if director.player.level.level < DUSK_LEVEL:
		lumo.call("Uf, cuánta Penumbra junta… Vuelve con nivel %d por lo menos (tienes %d)." % [DUSK_LEVEL, director.player.level.level])
		return
	_start()


func _start() -> void:
	running = true
	wave = -1
	_wait = WAVE_PAUSE
	built.dusk_door.set_barred(true)
	built.dusk_stone.enabled = false
	Sfx.play(Sfx.BOSS_DIE)
	director.hud.banner.show_ribbon("¡LA PRUEBA DE LA PENUMBRA!", "Cinco oleadas: no se sale hasta acabar", Color(0.8, 0.55, 1.0), 2.4)


func process(delta: float) -> void:
	if built and built.dusk_glow.visible:
		built.dusk_glow.rotation.y += delta * 0.8
	if built and director.state.is_seed_grown(&"sd_canal"):
		built.wheel.rotation.x -= delta * 1.6
	if not running:
		return
	if director.player.health.is_dead:
		_abort()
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
	if wave >= DUSK_WAVES.size():
		_win()
		return
	_spawn_wave(wave)
	_wait = WAVE_PAUSE
	director.hud.show_toast("Oleada %d de %d" % [wave + 1, DUSK_WAVES.size()], Color(0.85, 0.65, 1.0), 1.6)


func _spawn_wave(index: int) -> void:
	var members: Array = DUSK_WAVES[index]
	# Más fuertes que el resto del bosque (nivel 10–12); se vuelve a la franja del bosque.
	var levels := EnemyScaling.zone_levels
	EnemyScaling.zone_levels = DUSK_LEVELS
	for k in members.size():
		var scene: PackedScene = director.spawner.camp_scenes.get(members[k][0])
		if scene == null:
			continue
		var angle := TAU * k / members.size() + index * 0.9
		var at := DUSK_CENTER + Vector3(cos(angle), 0, sin(angle)) * 4.6
		alive.append(director.spawner.spawn_special(scene, 0.0, at, true, members[k][1]))
	EnemyScaling.zone_levels = levels


## Si el héroe cae, la Prueba se deshace: se puede volver a intentar.
func _abort() -> void:
	running = false
	wave = -1
	for enemy in alive:
		if is_instance_valid(enemy):
			enemy.queue_free()
	alive.clear()
	built.dusk_door.set_barred(false, false)
	built.dusk_stone.enabled = true


func _win() -> void:
	running = false
	wave = -1
	built.dusk_door.set_barred(false)
	if not director.state.win_challenge(DUSK_CHALLENGE):
		return
	Sfx.play(Sfx.LEVEL_UP)
	built.dusk_glow.create_tween().tween_property(built.dusk_glow, "scale", Vector3.ZERO, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	CombatFX.burst(DUSK_CENTER + Vector3(0, 2.7, 0), Color(1.2, 0.8, 1.6), 30, 5.0, 0.12, 0.9, -2.0, 180.0)
	director.hud.show_toast("¡Prueba superada!\nLa última sombra se deshace", Color(0.85, 0.7, 1.0), 2.8)
	GemRewards.claim(director.player.progression, &"r1_dusk_trial")
	director.hud.show_toast("Título nuevo: %s" % GemRewards.title_text(&"r1_dusk_trial", director.player.progression), ChestScreen.GEM_COLOR, 2.6)
	director.story.notify(QuestObjective.Type.REACH, &"dusk_won")
	director._refresh_chests(true)
	built.dusk_stone.enabled = true
	GameSession.save_now()
