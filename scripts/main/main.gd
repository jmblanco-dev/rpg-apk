extends Node3D
## Escena de juego: conecta los sistemas entre sí. Es el único lugar que
## conoce a todos; los sistemas no se buscan unos a otros.
## Si todavía no hay héroe, manda a la pantalla de creación.

const CREATION_SCENE := "res://scenes/ui/character_creation.tscn"
## Jefe de la arena: aparece tras KILLS_PER_BOSS bajas y vuelve a aparecer otras tantas después.
const BOSS_SCENE := preload("res://scenes/enemies/slime_king.tscn")
const KILLS_PER_BOSS := 15
const BOSS_SCENE_ID := &"slime_king"
## Jefes que puede traer una misión (DEFEAT_BOSS con su id).
const BOSS_SCENES := {
	&"slime_king": BOSS_SCENE,
	&"gel_guard": preload("res://scenes/enemies/gel_guard.tscn"),
	&"withered_root": preload("res://scenes/enemies/withered_root.tscn"),
	&"ash_stag": preload("res://scenes/enemies/ash_stag.tscn"),
}
## Prólogo: el claro del portal con enemigos apagados (docs/STORY.md §6.1).
const CLEARING_SCRIPT := preload("res://scripts/world/clearing_builder.gd")
const PROLOGUE_ENEMIES: Array[PackedScene] = [
	preload("res://scenes/enemies/dim_slime.tscn"),
	preload("res://scenes/enemies/dim_spore.tscn"),
]
const PROLOGUE_OBJECTIVE := "Explora el claro"
## Capítulo 1: el Bosque Esmeralda (docs/STORY.md §6.1).
const FOREST_SCRIPT := preload("res://scripts/world/forest_builder.gd")
const FOREST_ENEMIES: Array[PackedScene] = [
	preload("res://scenes/enemies/dim_slime.tscn"),
	preload("res://scenes/enemies/dim_spore.tscn"),
]
## Bestias del bosque (v0.48, prompt de combate): aparecen en sus campamentos.
const BEAST_SCENES := {
	&"wolf": preload("res://scenes/enemies/ash_wolf.tscn"),
	&"beetle": preload("res://scenes/enemies/armored_beetle.tscn"),
	&"shroom": preload("res://scenes/enemies/hop_shroom.tscn"),
	&"wraith": preload("res://scenes/enemies/root_wraith.tscn"),
}
## Con el bosque restaurado, sus criaturas vuelven a tener color.
const RESTORED_FOREST_ENEMIES: Array[PackedScene] = [
	preload("res://scenes/enemies/slime.tscn"),
	preload("res://scenes/enemies/spore_caster.tscn"),
]
const FOREST_OBJECTIVE := "Explora el bosque"
## Guardia de cada hoguera gris: dos limos y un hongo.
const BONFIRE_GUARD := [0, 0, 1]
const BONFIRE_QUEST := &"forest_bonfires"
## Franja de niveles de cada mapa (EnemyScaling). La región 1 lleva al héroe al
## nivel ~10–12 (prompt de combate). La Plaza no escala (sólo muñecos).
const ZONE_LEVELS := {
	StoryProgress.CLEARING: Vector2i(1, 3),
	StoryProgress.FOREST: Vector2i(2, 10),
	StoryProgress.SANCTUARY: Vector2i(6, 12),
}
## Última hoguera encendida o usada para descansar (índice): ahí se reaparece.
const LAST_BONFIRE_FLAG := "last_bonfire"
## Marca de un solo uso: la próxima carga del bosque pone al héroe en esa hoguera.
const RESPAWN_FLAG := "respawn_at_bonfire"
const PIP_QUEST := &"forest_pip"
const SEFI_QUEST := &"forest_sefi"
const DANCE_QUEST := &"forest_dance"
## Santuario del Cristal de Vida (fase C3): tres salas, Rey Limo y Ciervo de Ceniza.
const SANCTUARY_SCRIPT := preload("res://scripts/world/sanctuary_builder.gd")
const SANCTUARY_QUEST := &"forest_sanctuary"
const BLOOM_QUEST := &"forest_bloom"
const SANCTUARY_OBJECTIVE := "Explora el santuario"
## Apagados que guardan el atrio mientras los sellos siguen grises.
const ATRIUM_GUARD := [0, 0, 1]
## Plaza en calma: sólo muñecos.
const PLAZA_OBJECTIVE := "Prueba tus golpes en los muñecos"
const DUMMY_SCENE := preload("res://scenes/enemies/training_dummy.tscn")
## Segundos antes de empezar las misiones (que se vea la escena primero).
const QUEST_DELAY := 1.2

@onready var arena: ArenaBuilder = $Arena
@onready var player: Player = $Player
@onready var camera: IsoCamera = $Camera
@onready var spawner: EnemySpawner = $EnemySpawner
@onready var hud: Hud = $HUD

var _needs_hero: bool = false
var _loot_rng := RandomNumberGenerator.new()
## Bajas que faltan para que aparezca el jefe; el jefe vivo (o null).
var kills_to_boss: int = KILLS_PER_BOSS
var boss: Enemy
var story: StoryProgress
## Héroe nuevo en el claro del portal (hasta cruzarlo de vuelta).
var in_prologue := false
var _leaving := false
## Ya se ha montado el mundo al llegar: lo que cambie a partir de aquí se anima.
var _world_ready := false
## La primera luz está volando al farol y el color volviendo (el portal espera).
var _restoring := false
## Plaza: todo es práctica. Los enemigos no dan experiencia, botín, oro ni maestría.
var practice := false
## Aplica la regla «el arma sólo se cambia fuera de combate». La prueba de humo la (estática: dura entre escenas)
## quita para cambiar de arma entre enemigos.
static var weapon_lock := true
var _last_kill_position := Vector3.ZERO
## Dónde se juega (StoryProgress.CLEARING / PLAZA / FOREST).
var location: String = StoryProgress.PLAZA
## Bosque: guardias vivos de cada hoguera.
var _guards: Array = [[], [], []]


func _enter_tree() -> void:
	# Antes del _ready de los hijos: el jugador ya encuentra el héroe cargado.
	_needs_hero = not GameSession.ensure_loaded()
	if _needs_hero:
		return
	# El lugar se decide antes de que se construya: el claro o la arena (Plaza).
	in_prologue = GameSession.progression.story.in_prologue()
	location = GameSession.progression.story.location()
	EnemyScaling.zone_levels = ZONE_LEVELS.get(StoryProgress.CLEARING if in_prologue else location, Vector2i.ZERO)
	if in_prologue:
		$Arena.set_script(CLEARING_SCRIPT)
		$EnemySpawner.enemy_scenes = PROLOGUE_ENEMIES
		$EnemySpawner.camp_scenes = {&"slime": PROLOGUE_ENEMIES[0], &"spore": PROLOGUE_ENEMIES[1]}
	elif location == StoryProgress.FOREST:
		$Arena.set_script(FOREST_SCRIPT)
		var restored: bool = GameSession.progression.story.is_done(BLOOM_QUEST)
		$EnemySpawner.enemy_scenes = RESTORED_FOREST_ENEMIES if restored else FOREST_ENEMIES
		var kinds: Array[PackedScene] = $EnemySpawner.enemy_scenes
		$EnemySpawner.camp_scenes = {&"slime": kinds[0], &"spore": kinds[1]}
		$EnemySpawner.camp_scenes.merge(BEAST_SCENES)
	elif location == StoryProgress.SANCTUARY:
		$Arena.set_script(SANCTUARY_SCRIPT)
		$EnemySpawner.enemy_scenes = FOREST_ENEMIES


func _ready() -> void:
	if _needs_hero:
		get_tree().change_scene_to_file.call_deferred(CREATION_SCENE)
		return
	Engine.time_scale = 1.0
	GraphicsSettings.apply(get_viewport())
	Sfx.play_music(Sfx.MUSIC_FIELD)
	# Si se arrancó con un parche, ha llegado hasta aquí: se da por bueno.
	UpdateStore.confirm_boot()
	player.global_position = arena.player_start()
	_respawn_at_bonfire()
	camera.target = player
	camera.snap_to_target()
	ZoneAtmosphere.apply($WorldEnvironment.environment, $Sun, StoryProgress.CLEARING if in_prologue else location)
	spawner.setup(player, arena)
	spawner.camps = arena.camp_layout()
	spawner.enemy_killed.connect(_on_enemy_killed)
	if location == StoryProgress.PLAZA:
		# La Plaza está siempre en calma: sólo muñecos, y golpearlos no da nada.
		spawner.paused = true
		set_practice(true)
		_place_dummies()
	story = player.progression.story
	# Sistema de personaje: reiniciar atributos y talentos y cargar sets, sólo en la Plaza.
	player.progression.at_base = location == StoryProgress.PLAZA
	if arena.forge:
		arena.forge.interacted.connect(_on_forge_interacted)
	if arena is ClearingBuilder and (arena as ClearingBuilder).portal:
		(arena as ClearingBuilder).portal.interacted.connect(_on_portal_interacted)
	if arena.forest_portal:
		arena.forest_portal.interactable.interacted.connect(func(_who: Player) -> void: travel(StoryProgress.FOREST))
	if arena is ForestBuilder:
		var forest := arena as ForestBuilder
		forest.exit_portal.interactable.interacted.connect(func(_who: Player) -> void: travel(StoryProgress.PLAZA))
		forest.rama.interacted.connect(_on_rama_talk)
		forest.pip.interacted.connect(func(_who: Player) -> void: _on_neighbour_talk(StorySpeakers.PIP))
		forest.sefi.interacted.connect(func(_who: Player) -> void: _on_neighbour_talk(StorySpeakers.SEFI))
		forest.lookout.interacted.connect(_on_lookout)
		forest.shortcut.interacted.connect(_on_shortcut)
		player.health.damaged.connect(_on_player_hurt)
		forest.sanctuary_gate.interactable.interacted.connect(func(_who: Player) -> void: travel(StoryProgress.SANCTUARY))
		for i in forest.bonfires.size():
			forest.bonfires[i].interacted.connect(_on_bonfire_lit.bind(i))
	if arena is SanctuaryBuilder:
		var sanctuary := arena as SanctuaryBuilder
		sanctuary.exit_portal.interactable.interacted.connect(func(_who: Player) -> void: travel(StoryProgress.FOREST))
		for i in sanctuary.seals.size():
			sanctuary.seals[i].interacted.connect(_on_seal_lit.bind(i))
		sanctuary.crystal.interacted.connect(_on_crystal_taken)
	_place_secrets()
	if arena is ForestBuilder:
		_setup_forest()
	if arena is SanctuaryBuilder:
		_setup_sanctuary()
	if story.is_done(PIP_QUEST):
		_firefly_companions()
	hud.bind(player, camera, arena)
	_connect_story()
	_refresh_objective()
	hud.restart_requested.connect(_restart)
	player.died.connect(_on_player_died)
	# Incursión: empieza al salir de la Plaza y se cierra al volver (RaidLedger).
	if location == StoryProgress.PLAZA:
		RaidLedger.clear(story)
	elif not in_prologue:
		RaidLedger.begin(story, player.progression.wallet)
	# Campamentos fijos (tras _connect_story: el claro ya en calma no los pone).
	if not spawner.paused:
		spawner.spawn_camps()
	# Antes de que aparezca el primer enemigo: compila los shaders del combate.
	var warm: Array[PackedScene] = spawner.enemy_scenes.duplicate()
	if in_prologue:
		warm.append_array([BOSS_SCENES[&"gel_guard"], BOSS_SCENES[&"withered_root"]] as Array[PackedScene])
	if arena is SanctuaryBuilder:
		warm.append_array([BOSS_SCENES[&"slime_king"], BOSS_SCENES[&"ash_stag"]] as Array[PackedScene])
	if arena is ForestBuilder:
		warm.append_array(BEAST_SCENES.values() as Array[PackedScene])
	ShaderPrewarm.run(self, player.global_position, player.model, warm)
	# Actualizaciones: la pantalla de carga ya las busca al arrancar; aquí se
	# enseña lo que llegue tarde y se vuelve a buscar al regresar a la app.
	UpdateService.request(get_tree())
	if OS.get_cmdline_user_args().has("--demo"):
		var driver: Node = load("res://scripts/debug/demo_driver.gd").new()
		driver.set("player", player)
		add_child(driver)


func _process(_delta: float) -> void:
	GameSession.flush_if_due()
	# El arma sólo se cambia fuera de combate (en la Plaza, siempre: sólo hay muñecos).
	player.progression.in_combat = weapon_lock and not practice and player.is_in_combat()
	if arena is ForestBuilder:
		_check_fireflies()
	elif arena is SanctuaryBuilder:
		_check_rooms()
	if UpdateService.pending != null and not get_tree().paused and not player.health.is_dead:
		hud.show_update(UpdateService.take_pending())


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		UpdateService.request(get_tree())
	# Android puede cerrar la app en segundo plano sin avisar: se guarda al salir de primer plano.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE]:
		if GameSession.is_dirty():
			GameSession.save_now()


func _on_enemy_killed(enemy: Enemy) -> void:
	_last_kill_position = enemy.global_position
	if practice:
		# Entrenamiento: sólo cuenta la baja (ni experiencia, ni botín, ni misiones).
		Sfx.play(Sfx.ENEMY_DIE)
		hud.register_kill()
		_refresh_objective()
		return
	if enemy.data.is_important():
		GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	Sfx.play(Sfx.BOSS_DIE if enemy.data.is_important() else Sfx.ENEMY_DIE)
	player.progression.grant_xp(enemy.data.xp_reward, ExperienceSystem.SOURCE_ENEMY)
	hud.register_kill()
	story.reach(&"first_kill")
	story.notify(QuestObjective.Type.KILL, enemy.data.id)
	# Reto de Lumo: bajas seguidas sin recibir daño (se reinicia en _on_player_hurt).
	story.notify(QuestObjective.Type.KILL, &"flawless")
	# Jefes y subjefes.
	if enemy.data.is_important():
		story.notify(QuestObjective.Type.DEFEAT_BOSS, enemy.data.id)
	_give_loot(enemy)
	_on_guard_down(enemy)
	if enemy == boss:
		_on_boss_defeated(enemy)
	_refresh_objective()


## Hace aparecer un jefe (por defecto el de la arena; también lo usan las pruebas).
## En el prólogo, mientras dura, no aparecen más enemigos.
func spawn_boss(boss_id: StringName = BOSS_SCENE_ID) -> Enemy:
	if boss and is_instance_valid(boss):
		return boss
	boss = spawner.spawn_special(BOSS_SCENES.get(boss_id, BOSS_SCENE), 9.0, arena.boss_point(boss_id))
	boss.tree_exiting.connect(_on_boss_left.bind(boss))
	spawner.paused = true
	Sfx.play(Sfx.BOSS_DIE)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	hud.show_toast("¡Cuidado: %s!" % boss.data.display_name, Color(1.0, 0.82, 0.3), 2.6)
	hud.boss_bar.show_boss(boss, boss.data.display_name, PackedFloat32Array([0.5]))
	_refresh_objective()
	return boss


## El jefe sale de la escena sin haber caído (lo retiran las pruebas o algún sistema):
## se olvida y vuelve la cuenta atrás, para que el objetivo no se quede en «Derrota…».
func _on_boss_left(left: Enemy) -> void:
	if boss != left or is_queued_for_deletion() or not is_inside_tree():
		return
	boss = null
	# La cuenta ya había llegado a 0: la siguiente baja lo vuelve a traer.
	kills_to_boss = maxi(kills_to_boss, 1)
	_refresh_objective()


func _on_boss_defeated(enemy: Enemy) -> void:
	boss = null
	kills_to_boss = KILLS_PER_BOSS
	# Tras la Raíz el claro queda en calma.
	spawner.paused = not in_prologue or enemy.data.id == &"withered_root"
	if enemy.data.id == &"withered_root":
		spawner.clear_camps()
	_refresh_objective()
	var reward := BossRewards.claim(player.progression, enemy.data.id)
	if reward:
		hud.show_boss_reward(reward)
	var achievement := GemRewards.boss_achievement(enemy.data.id)
	var gems := GemRewards.claim(player.progression, achievement)
	if gems > 0:
		hud.show_achievement(GemRewards.display_name(achievement), gems)
	_drop_treasure(enemy.global_position)
	GameSession.save_now()


## Cofre del tesoro donde cayó el jefe.
func _drop_treasure(at: Vector3) -> TreasureChest:
	var chest := TreasureChest.new()
	add_child(chest)
	chest.global_position = Vector3(at.x, 0.0, at.z)
	chest.opened.connect(func(drop: LootRoll.Drop) -> void:
		hud.show_loot(drop, [] as Array[GearItem])
		GameSession.save_now())
	return chest


# --- Campo de entrenamiento -------------------------------------------------------

## Muñecos del campo de entrenamiento: no atacan ni caen; dan el daño por segundo.
func _place_dummies() -> void:
	for point in arena.training_dummy_points():
		var dummy := DUMMY_SCENE.instantiate() as Enemy
		add_child(dummy)
		dummy.global_position = point
		dummy.model.rotation.y = atan2(-point.x, -point.z)


## Práctica: sin recompensas de ningún tipo (tampoco maestría al golpear muñecos).
func set_practice(on: bool) -> void:
	practice = on
	player.practice = on


## Secretos de la arena que este personaje aún no ha encontrado.
func _place_secrets() -> void:
	if not arena is ArenaBuilder:
		return
	var spots := arena.secret_spots()
	for id: StringName in spots:
		if GemRewards.has_claimed(player.progression, id):
			continue
		var spot := SecretSpot.new()
		spot.setup(id)
		add_child(spot)
		spot.global_position = spots[id]
		spot.found.connect(func(secret: StringName, gems: int) -> void:
			hud.show_secret(GemRewards.display_name(secret), gems)
			GameSession.save_now())


## Seguimiento: el paso de la misión seguida; sin misión, el jefe o limpiar la arena.
func _refresh_objective() -> void:
	var quest := story.tracked() if story else null
	var objective := story.current_objective(quest) if quest else null
	if objective:
		hud.show_objective(objective.text, story.progress_text(quest))
	elif boss and is_instance_valid(boss):
		hud.show_objective("Derrota: %s" % boss.data.display_name, "")
	elif in_prologue:
		hud.show_objective(PROLOGUE_OBJECTIVE, "")
	elif location == StoryProgress.FOREST:
		hud.show_objective(FOREST_OBJECTIVE, "")
	elif location == StoryProgress.SANCTUARY:
		hud.show_objective(SANCTUARY_OBJECTIVE, "")
	else:
		hud.show_objective(PLAZA_OBJECTIVE, "")


# --- Historia -----------------------------------------------------------------------------

func _connect_story() -> void:
	story.quest_started.connect(_on_quest_started)
	story.quest_step_started.connect(_on_quest_step_started)
	story.quest_progressed.connect(func(_quest: QuestData) -> void: _refresh_objective())
	story.quest_completed.connect(_on_quest_completed)
	story.changed.connect(_refresh_world)
	player.skills.skill_started.connect(func(_skill: WeaponSkill, slot: PlayerSkill.Slot) -> void:
		story.notify(QuestObjective.Type.USE_SKILL, &"main" if slot == PlayerSkill.Slot.MAIN else &"secondary"))
	# Misiones que ya estaban en curso: se rehace lo del mundo sin repetir diálogos.
	for quest in story.active_quests():
		_apply_step(quest, story.step_of(quest), false)
	if in_prologue and story.is_done(&"prologue_root") and arena is ClearingBuilder:
		(arena as ClearingBuilder).restore(ClearingBuilder.LAIR_POSITION, false)
		(arena as ClearingBuilder).light_portal(false)
		spawner.paused = true
	_refresh_world()
	_world_ready = true
	get_tree().create_timer(QUEST_DELAY).timeout.connect(func() -> void:
		if is_inside_tree():
			_play_pending_intros()
			story.start_available()
			# Partidas que ya encendieron hogueras: el reto de Lumo.
			if arena is ForestBuilder and (arena as ForestBuilder).lit_count() > 0:
				story.start(DANCE_QUEST)
			# Llegar a una región cumple los pasos «Ve a…».
			if location == StoryProgress.FOREST:
				story.notify(QuestObjective.Type.REACH, &"forest")
			elif location == StoryProgress.SANCTUARY:
				story.notify(QuestObjective.Type.REACH, &"sanctuary"))


func _on_quest_started(quest: QuestData) -> void:
	# Saliendo hacia otro lugar: la presentación se cuenta al llegar (_play_pending_intros).
	if _leaving:
		return
	hud.show_toast("Nueva misión: %s" % quest.title, UiStyle.GOLD, 2.4)
	_play_intro(quest)
	_refresh_objective()


func _play_intro(quest: QuestData) -> void:
	story.mark_seen("intro:%s" % quest.id)
	hud.play_dialogue(quest.intro)
	var first := quest.objective(0)
	if story.step_of(quest) == 0 and first and not first.intro.is_empty():
		hud.dialogue.play(first.intro)


## Misiones empezadas mientras se cambiaba de lugar: su presentación, ya en el sitio nuevo.
func _play_pending_intros() -> void:
	for quest in story.active_quests():
		if not story.has_seen("intro:%s" % quest.id) and not quest.intro.is_empty():
			hud.show_toast("Nueva misión: %s" % quest.title, UiStyle.GOLD, 2.4)
			_play_intro(quest)


func _on_quest_step_started(quest: QuestData, step: int) -> void:
	var objective := quest.objective(step)
	# (El primer paso se cuenta con la presentación de la misión, en _play_intro.)
	if objective and step > 0 and not _leaving:
		hud.play_dialogue(objective.intro)
	_apply_step(quest, step)
	_refresh_objective()


func _on_quest_completed(quest: QuestData) -> void:
	var rewards: PackedStringArray = []
	if quest.reward_xp > 0:
		rewards.append("+%d XP" % quest.reward_xp)
	if quest.reward_gold > 0:
		rewards.append("+%d oro" % quest.reward_gold)
		hud.notify_loot("Oro", quest.reward_gold, &"coin", LootFeed.GOLD)
	if quest.reward_mastery > 0:
		var weapon := player.equipment.get_weapon_data()
		if weapon:
			player.progression.grant_mastery_xp(weapon.style, quest.reward_mastery)
			rewards.append("+%d maestría" % quest.reward_mastery)
	if quest.id == BLOOM_QUEST and arena is ForestBuilder:
		var forest := arena as ForestBuilder
		forest.restore_forest()
		forest.rama_model.set_vigor(1.0)
	if quest.id == SANCTUARY_QUEST and arena is SanctuaryBuilder:
		(arena as SanctuaryBuilder).restore(SanctuaryBuilder.ALTAR)
	if quest.id == PIP_QUEST:
		_firefly_companions()
		if arena is ForestBuilder:
			(arena as ForestBuilder).bring_fireflies_back()
			(arena as ForestBuilder).pip_model.light_lantern()
	hud.banner.show_ribbon("¡MISIÓN COMPLETADA!", quest.title + ("  ·  " + "  ".join(rewards) if not rewards.is_empty() else ""), UiStyle.GOLD, 2.6)
	Sfx.play(Sfx.LEVEL_UP)
	if quest.id == &"prologue_root" and arena is ClearingBuilder:
		# Lumo habla cuando la luz ya ha llegado al farol y el claro tiene color.
		await _first_light(_last_kill_position)
		if not is_inside_tree():
			return
	hud.play_dialogue(quest.outro)
	_refresh_objective()
	GameSession.save_now()
	if quest.id == StoryProgress.PROLOGUE_END:
		_leave_prologue()
	elif quest.id == SANCTUARY_QUEST and arena is SanctuaryBuilder:
		# Que se vea volver el color; después, de vuelta con Rama.
		await get_tree().create_timer(2.5, false).timeout
		if is_inside_tree():
			travel(StoryProgress.FOREST)


## Lo que un paso cambia en el mundo (que aparezca el jefe, se encienda el portal…).
## `fresh`: el paso acaba de empezar (no es una partida que se retoma).
func _apply_step(quest: QuestData, step: int, fresh: bool = true) -> void:
	var objective := quest.objective(step)
	if objective == null:
		return
	# (En el santuario los jefes despiertan al entrar en su sala: _check_rooms.)
	if objective.type == QuestObjective.Type.DEFEAT_BOSS and BOSS_SCENES.has(objective.target) and not arena is SanctuaryBuilder:
		# Cuando acabe la conversación, para no pelear con el juego en pausa.
		get_tree().create_timer(0.6).timeout.connect(func() -> void:
			if is_inside_tree() and story.current_objective(quest) == objective:
				spawn_boss(objective.target))
	if objective.type == QuestObjective.Type.REACH and objective.target == &"portal" and arena is ClearingBuilder:
		spawner.paused = true
		# Si la primera luz aún vuela, el portal se enciende al final de la secuencia.
		if not _restoring:
			(arena as ClearingBuilder).light_portal(fresh)


## Forja abierta o no, y el marcador del minimapa como objetivo cuando toca hablar con Bram.
func _refresh_world() -> void:
	if arena.forest_portal:
		_refresh_forest_portal()
	if arena is ForestBuilder:
		_refresh_bonfires()
		_refresh_neighbours()
		_refresh_sanctuary_gate()
	if arena is SanctuaryBuilder:
		_refresh_sanctuary()
	if arena.forge == null:
		return
	arena.forge.enabled = story.is_unlocked(StoryFeatures.FORGE)
	var talk := false
	for quest in story.active_quests():
		var objective := story.current_objective(quest)
		if objective and objective.type == QuestObjective.Type.TALK and objective.target == &"forge":
			talk = true
	for child in arena.forge.get_children():
		if child is MinimapMarker:
			child.kind = MinimapMarker.Kind.OBJECTIVE if talk else MinimapMarker.Kind.NPC
			child.pin_to_edge = talk


func _on_forge_interacted(_who: Player) -> void:
	story.notify(QuestObjective.Type.TALK, &"forge")
	if hud.dialogue.is_talking():
		await hud.dialogue.finished
	hud.open_forge()


## Primera luz (docs/STORY.md §6.1): una chispa sale de la Raíz, vuela al farol
## del Viajero y desde allí vuelve el color al claro; al final se enciende el portal.
func _first_light(from: Vector3) -> void:
	_restoring = true
	var clearing := arena as ClearingBuilder
	# Que se vea antes la muerte de la Raíz.
	await get_tree().create_timer(1.3, false).timeout
	var gold := Color(1.0, 0.86, 0.45)
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	sphere.radial_segments = 12
	sphere.rings = 6
	orb.mesh = sphere
	orb.material_override = ToonMaterials.unshaded(Color(1.6, 1.4, 0.8), true, true)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = gold
	light.light_energy = 1.4
	light.omni_range = 3.5
	orb.add_child(light)
	add_child(orb)
	var start := Vector3(from.x, 1.6, from.z)
	orb.global_position = start
	CombatFX.burst(start, Color(1.6, 1.4, 0.7), 18, 3.0, 0.1, 0.6, 0.0, 180.0)
	var flight := create_tween()
	flight.tween_method(func(t: float) -> void:
		var target := player.global_position + Vector3(0, 1.2, 0)
		var peak := (start + target) * 0.5 + Vector3(0, 2.6, 0)
		orb.global_position = start.lerp(peak, t).lerp(peak.lerp(target, t), t)
		orb.scale = Vector3.ONE * (1.0 + sin(t * PI) * 0.4), 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await flight.finished
	orb.queue_free()
	if not is_inside_tree():
		return
	var at := player.global_position
	CombatFX.burst(at + Vector3(0, 1.2, 0), Color(1.6, 1.4, 0.7), 26, 4.0, 0.12, 0.7, 0.0, 180.0)
	CombatFX.shockwave(at, Color(1.0, 0.86, 0.45, 0.9), 3.5, 0.5)
	Sfx.play(Sfx.MASTERY_UP)
	hud.show_toast("¡Primera luz en el farol!", gold, 2.6)
	clearing.restore(at)
	await get_tree().create_timer(ClearingBuilder.RESTORE_TIME * 0.6, false).timeout
	_restoring = false
	if is_inside_tree() and story.is_active(StoryProgress.PROLOGUE_END):
		clearing.light_portal(true)


func _on_portal_interacted(_who: Player) -> void:
	story.notify(QuestObjective.Type.REACH, &"portal")


## Fin del prólogo: fundido y la Plaza del Corazón (la misma escena, ya fuera del claro).
func _leave_prologue() -> void:
	_fade_and_reload(Color(1.0, 0.95, 0.82, 0.0))


# --- Capítulo 1: el Bosque Esmeralda --------------------------------------------------

## Viaja a otro lugar: fundido, se guarda dónde está y se vuelve a construir la escena.
func travel(place: String) -> void:
	if _leaving or in_prologue:
		return
	story.set_location(place)
	_fade_and_reload(Color(0.9, 1.0, 0.85, 0.0) if place == StoryProgress.FOREST else Color(1.0, 0.95, 0.82, 0.0))


## Portal de la Plaza al bosque: se enciende con el capítulo 1; objetivo si toca ir.
func _refresh_forest_portal() -> void:
	var portal: PortalArch = arena.forest_portal
	var open := story.is_active(&"forest_call") or story.is_done(&"forest_call")
	if open and not portal.lit:
		portal.light(true)
	var going := false
	for quest in story.active_quests():
		var objective := story.current_objective(quest)
		if objective and objective.type == QuestObjective.Type.REACH and objective.target == &"forest":
			going = true
	for child in portal.interactable.get_children():
		if child is MinimapMarker:
			child.kind = MinimapMarker.Kind.OBJECTIVE if going else MinimapMarker.Kind.POINT_OF_INTEREST
			child.pin_to_edge = going


## Al llegar: hogueras ya encendidas (sin animar) y guardias en las que siguen grises.
func _setup_forest() -> void:
	var forest := arena as ForestBuilder
	for i in ForestBuilder.BONFIRES.size():
		if story.flag("forest_bonfire_%d" % i, false):
			forest.light_bonfire(i, false)
			continue
		for k in BONFIRE_GUARD.size():
			var angle := TAU * k / BONFIRE_GUARD.size() + i
			var at := ForestBuilder.BONFIRES[i] + Vector3(cos(angle), 0, sin(angle)) * 2.6
			var guard := spawner.spawn_special(FOREST_ENEMIES[BONFIRE_GUARD[k]], 0.0, at, false)
			_guards[i].append(guard)
	forest.rama_model.set_vigor(forest.lit_count() / 3.0, false)
	for firefly in forest.fireflies:
		if story.flag("forest_firefly_%d" % firefly.index, false):
			firefly.queue_free()
	forest.fireflies = forest.fireflies.filter(func(f: ForestFirefly) -> bool: return not f.is_queued_for_deletion())
	if story.is_done(PIP_QUEST):
		forest.bring_fireflies_back()
	if story.flag("forest_shortcut", false):
		forest.open_shortcut(false)
	if story.is_done(BLOOM_QUEST):
		forest.restore_forest(false)
		forest.rama_model.set_vigor(1.0, false)


## Cae un guardia: si era el último de su hoguera, ya se puede encender.
func _on_guard_down(enemy: Enemy) -> void:
	if not arena is ForestBuilder:
		return
	for i in _guards.size():
		if enemy in _guards[i]:
			_guards[i].erase(enemy)
			if _guards[i].is_empty():
				_refresh_bonfires()
				if story.is_active(BONFIRE_QUEST):
					hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "¡La hoguera ya no tiene guardia! Acércate y enciéndela con tu farol."))
			return


## Hogueras que se pueden encender: sin guardia y con la misión de Rama en curso.
func _refresh_bonfires() -> void:
	var forest := arena as ForestBuilder
	var quest_on := story.is_active(BONFIRE_QUEST)
	for i in forest.bonfires.size():
		forest.set_bonfire_ready(i, quest_on and _guards[i].is_empty())
		for child in forest.bonfires[i].get_children():
			if child is MinimapMarker:
				child.kind = MinimapMarker.Kind.OBJECTIVE if quest_on else MinimapMarker.Kind.POINT_OF_INTEREST
				child.pin_to_edge = quest_on


func _on_bonfire_lit(_who: Player, index: int) -> void:
	var forest := arena as ForestBuilder
	if forest.is_lit(index):
		_rest_at_bonfire(index)
		return
	forest.light_bonfire(index)
	story.set_flag(LAST_BONFIRE_FLAG, index)
	Sfx.play(Sfx.MASTERY_UP)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	hud.show_toast("Hoguera encendida (%d/3)" % (forest.lit_count()), Color(1.0, 0.86, 0.45), 2.2)
	forest.rama_model.set_vigor(forest.lit_count() / 3.0)
	story.set_flag("forest_bonfire_%d" % index, true)
	story.notify(QuestObjective.Type.REACH, &"bonfire")
	# Tras la primera hoguera, Lumo propone su reto.
	story.start(DANCE_QUEST)
	GameSession.save_now()


# --- Bosque · Pip, Sefi y el reto de Lumo (C2) ------------------------------------

## El objetivo actual de alguna misión activa es (tipo, destino).
func _objective_is(type: QuestObjective.Type, target: StringName) -> bool:
	for quest in story.active_quests():
		var objective := story.current_objective(quest)
		if objective and objective.type == type and objective.target == target:
			return true
	return false


## «!» sobre quien tiene algo que contar; catalejo, zarzas y luciérnagas según la misión.
func _refresh_neighbours() -> void:
	var forest := arena as ForestBuilder
	forest.pip_model.set_mark(story.can_start(story.catalog.find(PIP_QUEST)) or _objective_is(QuestObjective.Type.TALK, &"pip"))
	forest.sefi_model.set_mark(story.can_start(story.catalog.find(SEFI_QUEST)))
	forest.lookout.enabled = _objective_is(QuestObjective.Type.REACH, &"lookout")
	forest.shortcut.enabled = not forest.shortcut_open and _objective_is(QuestObjective.Type.REACH, &"shortcut")
	_mark_objective(forest.lookout, forest.lookout.enabled, true)
	_mark_objective(forest.shortcut, forest.shortcut.enabled)
	var hunting := _objective_is(QuestObjective.Type.COLLECT, &"firefly")
	for firefly in forest.fireflies:
		if is_instance_valid(firefly):
			firefly.active = hunting


## Marcador del minimapa como objetivo (fijado al borde) o como punto de interés.
## `always`: con on=false sigue visible como punto de interés (si no, se oculta).
func _mark_objective(node: Node, on: bool, always: bool = false) -> void:
	var marker: MinimapMarker = null
	for child in node.get_children():
		if child is MinimapMarker:
			marker = child
	if marker == null:
		marker = MinimapMarker.new()
		node.add_child(marker)
	marker.kind = MinimapMarker.Kind.OBJECTIVE if on else MinimapMarker.Kind.POINT_OF_INTEREST
	marker.pin_to_edge = on
	marker.visible = on or always


## Pip y Sefi: el paso que les toca, su misión si aún no la has aceptado o una frase.
func _on_neighbour_talk(who: StringName) -> void:
	if story.notify(QuestObjective.Type.TALK, who):
		return
	var quest_id := PIP_QUEST if who == StorySpeakers.PIP else SEFI_QUEST
	if story.start(quest_id):
		return
	var line := ""
	if who == StorySpeakers.PIP:
		if story.is_done(PIP_QUEST):
			line = "¿Ves cómo brillan? ¡Gracias, gracias, gracias!"
		elif story.is_active(PIP_QUEST):
			line = "Son lucecitas grises que flotan. ¡Pasa cerca y te seguirán!"
		else:
			line = "Hola… La Abuela Rama está triste. ¿La has saludado?"
	else:
		if story.is_done(SEFI_QUEST):
			line = "Cuando el bosque recupere su color tendré que dibujarlo otra vez. ¡Con gusto!"
		elif story.is_active(SEFI_QUEST):
			line = "El mirador está al oeste, pasada la hoguera del oeste. El catalejo sigue allí."
		else:
			line = "Shh, estoy midiendo… Habla con la Abuela Rama, luego hablamos tú y yo."
	hud.play_dialogue([DialogueLine.make(who, line)] as Array[DialogueLine])


## Al pasar cerca de una luciérnaga apagada (con la misión de Pip en curso), te sigue.
func _check_fireflies() -> void:
	var forest := arena as ForestBuilder
	if forest.fireflies.is_empty() or player.health.is_dead:
		return
	for firefly in forest.fireflies.duplicate():
		if not is_instance_valid(firefly) or not firefly.active:
			continue
		var offset: Vector3 = firefly.global_position - player.global_position
		offset.y = 0.0
		if offset.length() > ForestFirefly.REACH or not firefly.collect(player):
			continue
		forest.fireflies.erase(firefly)
		story.set_flag("forest_firefly_%d" % firefly.index, true)
		Sfx.play(Sfx.UI_TAP)
		story.notify(QuestObjective.Type.COLLECT, &"firefly")
		var quest := story.catalog.find(PIP_QUEST)
		var got := 6 if not story.is_active(PIP_QUEST) or story.step_of(quest) > 0 else story.count_of(quest)
		hud.show_toast("Luciérnaga (%d/6)" % got, Color(1.0, 1.0, 0.55), 1.6)


func _on_lookout(_who: Player) -> void:
	Sfx.play(Sfx.UI_OPEN)
	story.notify(QuestObjective.Type.REACH, &"lookout")
	GameSession.save_now()


func _on_shortcut(_who: Player) -> void:
	var forest := arena as ForestBuilder
	forest.open_shortcut()
	Sfx.play(Sfx.MASTERY_UP)
	story.set_flag("forest_shortcut", true)
	story.notify(QuestObjective.Type.REACH, &"shortcut")
	GameSession.save_now()


## Reto de Lumo: si te tocan, la cuenta de bajas sin daño vuelve a empezar.
func _on_player_hurt(amount: int, _from: Vector3) -> void:
	if amount <= 0 or not _objective_is(QuestObjective.Type.KILL, &"flawless"):
		return
	var quest := story.catalog.find(DANCE_QUEST)
	if story.count_of(quest) > 0:
		story.reset_count(DANCE_QUEST)
		hud.show_toast("¡Te han tocado! Vuelta a empezar", Color(1.0, 0.6, 0.5), 1.6)


## Recompensa de Pip: unas luciérnagas vivas que acompañan al héroe.
func _firefly_companions() -> void:
	if player.get_node_or_null("FireflyCompanions"):
		return
	var swarm := CPUParticles3D.new()
	swarm.name = "FireflyCompanions"
	swarm.amount = 6
	swarm.lifetime = 2.6
	swarm.preprocess = 2.6
	var mesh := SphereMesh.new()
	mesh.radius = 0.045
	mesh.height = 0.09
	mesh.radial_segments = 4
	mesh.rings = 2
	swarm.mesh = mesh
	swarm.material_override = ToonMaterials.unshaded(Color(1.3, 1.45, 0.55), true, true)
	swarm.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	swarm.emission_sphere_radius = 0.8
	swarm.direction = Vector3.UP
	swarm.spread = 180.0
	swarm.gravity = Vector3(0, 0.08, 0)
	swarm.initial_velocity_min = 0.1
	swarm.initial_velocity_max = 0.3
	swarm.position = Vector3(0, 1.3, 0)
	swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.3, 1.0))
	fade.add_point(Vector2(0.7, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	swarm.scale_amount_curve = fade
	player.add_child(swarm)


# --- Santuario del Cristal de Vida (C3) ----------------------------------------------

## El arco del santuario se enciende cuando la misión lo abre (y queda encendido).
func _refresh_sanctuary_gate() -> void:
	var forest := arena as ForestBuilder
	var open := story.is_active(SANCTUARY_QUEST) or story.is_done(SANCTUARY_QUEST)
	if open and not forest.sanctuary_gate.lit:
		forest.sanctuary_gate.light(_world_ready)
	if forest.sanctuary_gate.lit:
		_mark_objective(forest.sanctuary_gate, _objective_is(QuestObjective.Type.REACH, &"sanctuary"), true)


## Paso de la misión del santuario (0–4; 5 = hecha; -1 = sin empezar).
func _sanctuary_step() -> int:
	if story.is_done(SANCTUARY_QUEST):
		return 5
	if not story.is_active(SANCTUARY_QUEST):
		return -1
	return story.step_of(story.catalog.find(SANCTUARY_QUEST))


## Al llegar: sellos ya encendidos, puertas ya abiertas y guardia del atrio.
func _setup_sanctuary() -> void:
	var sanctuary := arena as SanctuaryBuilder
	spawner.paused = true
	for i in sanctuary.seals.size():
		if story.flag("sanctuary_seal_%d" % i, false):
			sanctuary.light_seal(i, false)
	var step := _sanctuary_step()
	if step >= 2:
		sanctuary.open_door(0, false)
	if step >= 3:
		sanctuary.open_door(1, false)
	if step == 4:
		sanctuary.reveal_crystal(false)
	if step <= 1:
		for k in ATRIUM_GUARD.size():
			var angle := TAU * k / ATRIUM_GUARD.size() + 0.6
			var at := SanctuaryBuilder.ATRIUM + Vector3(cos(angle), 0, sin(angle)) * 2.6
			spawner.spawn_special(FOREST_ENEMIES[ATRIUM_GUARD[k]], 0.0, at, false)


## Sellos, puertas y cristal según la misión (las puertas se queman al momento).
func _refresh_sanctuary() -> void:
	var sanctuary := arena as SanctuaryBuilder
	var step := _sanctuary_step()
	for i in sanctuary.seals.size():
		sanctuary.seals[i].enabled = step == 1 and not sanctuary.is_seal_lit(i)
		_mark_objective(sanctuary.seals[i], sanctuary.seals[i].enabled, true)
	if step >= 2:
		sanctuary.open_door(0, _world_ready)
	if step >= 3:
		sanctuary.open_door(1, _world_ready)
	if step == 4:
		sanctuary.reveal_crystal(_world_ready)


## Los jefes del santuario despiertan al entrar en su sala.
func _check_rooms() -> void:
	if boss and is_instance_valid(boss) or player.health.is_dead or _leaving:
		return
	var room := (arena as SanctuaryBuilder).room_at(player.global_position)
	var step := _sanctuary_step()
	if room == 1 and step == 2:
		spawn_boss(&"slime_king")
	elif room == 2 and step == 3:
		spawn_boss(&"ash_stag")


func _on_seal_lit(_who: Player, index: int) -> void:
	var sanctuary := arena as SanctuaryBuilder
	if sanctuary.is_seal_lit(index):
		return
	sanctuary.light_seal(index)
	Sfx.play(Sfx.MASTERY_UP)
	hud.show_toast("Sello encendido (%d/2)" % sanctuary.seals_lit(), Color(1.0, 0.86, 0.45), 1.8)
	story.set_flag("sanctuary_seal_%d" % index, true)
	story.notify(QuestObjective.Type.REACH, &"seal")
	GameSession.save_now()


func _on_crystal_taken(_who: Player) -> void:
	var sanctuary := arena as SanctuaryBuilder
	sanctuary.take_crystal()
	Sfx.play(Sfx.LEVEL_UP)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	story.notify(QuestObjective.Type.REACH, &"crystal")
	GameSession.save_now()


## La Abuela Rama: la misión que la espera o, si no, una frase según cómo va el bosque.
func _on_rama_talk(_who: Player) -> void:
	if story.notify(QuestObjective.Type.TALK, &"rama"):
		return
	var forest := arena as ForestBuilder
	var line := "Las hogueras… cuando ardan, la savia volverá a correr."
	if forest.lit_count() == ForestBuilder.BONFIRES.size():
		line = "Ya corre la savia, pequeño farol. Siento cosquillas en las hojas."
	elif forest.lit_count() > 0:
		line = "Una luz más… y otra. Sigue, que ya noto las raíces."
	hud.play_dialogue([DialogueLine.make(StorySpeakers.RAMA, line)] as Array[DialogueLine])


## Fundido a un color y se vuelve a construir la escena (cambio de lugar).
func _fade_and_reload(color: Color) -> void:
	if _leaving:
		return
	_leaving = true
	if hud.dialogue.is_talking():
		await hud.dialogue.finished
	# El fundido sigue aunque algo pause el juego, y la cortina no se queda con los
	# toques (antes un diálogo que pausaba a la vez dejaba la pantalla congelada).
	var layer := CanvasLayer.new()
	layer.layer = 50
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var curtain := ColorRect.new()
	curtain.color = Color(color.r, color.g, color.b, 0.0)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(curtain)
	add_child(layer)
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_interval(0.4)
	tween.tween_property(curtain, "color:a", 1.0, 0.8)
	await tween.finished
	GameSession.save_now()
	get_tree().paused = false
	get_tree().reload_current_scene()


## Botín al momento (sin recoger del suelo): oro, materiales y, a veces, una pieza.
func _give_loot(enemy: Enemy) -> void:
	var progression := player.progression
	var drop := LootRoll.roll(enemy.data.loot, enemy.data.rank, progression.profile.level, _loot_rng)
	var kept := progression.collect_loot(drop)
	hud.show_loot(drop, kept)


# --- Muerte, hogueras y reaparición (prompt de combate, v0.48) ---------------------

## Hoguera encendida: descansar cura del todo, recupera maná y aguante, hace volver a
## todos los grupos de enemigos y la marca como punto de reaparición.
func _rest_at_bonfire(index: int) -> void:
	player.health.heal(player.get_max_health())
	player.restore_resources()
	spawner.respawn_camps()
	story.set_flag(LAST_BONFIRE_FLAG, index)
	CombatFX.burst(ForestBuilder.BONFIRES[index] + Vector3(0, 1.0, 0), Color(1.6, 1.0, 0.45), 18, 2.5, 0.1, 0.8, 1.5, 180.0)
	Sfx.play(Sfx.MASTERY_UP)
	hud.show_toast("Descansas junto a la hoguera. Los enemigos han vuelto.", Color(1.0, 0.86, 0.45), 2.4)
	GameSession.save_now()


## Hoguera donde reaparecer: la última encendida o usada para descansar (-1 = ninguna).
## (Lee la historia de la sesión: se usa antes de que `story` esté puesta en _ready.)
func _respawn_bonfire() -> int:
	var progress := GameSession.progression.story
	var index := int(progress.flag(LAST_BONFIRE_FLAG, -1))
	if index < 0 or index >= ForestBuilder.BONFIRES.size():
		return -1
	return index if bool(progress.flag("forest_bonfire_%d" % index, false)) else -1


## Tras morir en el bosque o el santuario: aparece junto a la hoguera.
func _respawn_at_bonfire() -> void:
	if not GameSession.progression.story.flag(RESPAWN_FLAG, false) or not arena is ForestBuilder:
		return
	GameSession.progression.story.profile.story["flags"].erase(RESPAWN_FLAG)
	var index := _respawn_bonfire()
	if index >= 0:
		player.global_position = ForestBuilder.BONFIRES[index] + Vector3(1.8, 0, 1.8)


## Al morir: se cobra la penalización de la incursión y se prepara la pantalla.
func _on_player_died() -> void:
	if practice or in_prologue:
		hud.set_death_info("", "Reintentar")
		return
	var lost := RaidLedger.apply_death(story, player.progression.wallet)
	var lost_text := RaidLedger.describe(lost)
	var note := "Pierdes %s de esta incursión." % lost_text if lost_text != "" else "No pierdes nada de esta incursión."
	hud.set_death_info(note, "Volver a la hoguera" if _respawn_bonfire() >= 0 else "Volver a la Plaza")
	GameSession.save_now()


## Reaparecer: el prólogo y la Plaza se recargan; si no, la última hoguera encendida
## o, sin ninguna, la Plaza (lo que cierra la incursión).
func _restart() -> void:
	Engine.time_scale = 1.0
	if not practice and not in_prologue:
		if _respawn_bonfire() >= 0:
			story.set_location(StoryProgress.FOREST)
			story.set_flag(RESPAWN_FLAG, true)
		else:
			story.set_location(StoryProgress.PLAZA)
		GameSession.save_now()
	get_tree().reload_current_scene()
