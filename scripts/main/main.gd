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
}
## Prólogo: el claro del portal con enemigos apagados (docs/STORY.md §6.1).
const CLEARING_SCRIPT := preload("res://scripts/world/clearing_builder.gd")
const PROLOGUE_ENEMIES: Array[PackedScene] = [
	preload("res://scenes/enemies/dim_slime.tscn"),
	preload("res://scenes/enemies/dim_spore.tscn"),
]
const PROLOGUE_OBJECTIVE := "Explora el claro"
const ARENA_OBJECTIVE := "Entrenamiento"
## Plaza en calma: el combate empieza en la piedra del desafío.
const PLAZA_OBJECTIVE := "Entrena en la piedra del desafío"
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
## La primera luz está volando al farol y el color volviendo (el portal espera).
var _restoring := false
## Plaza: el entrenamiento (oleadas y Rey Limo) está en marcha.
var training := false
var _last_kill_position := Vector3.ZERO


func _enter_tree() -> void:
	# Antes del _ready de los hijos: el jugador ya encuentra el héroe cargado.
	_needs_hero = not GameSession.ensure_loaded()
	if _needs_hero:
		return
	# El lugar se decide antes de que se construya: el claro o la arena (Plaza).
	in_prologue = GameSession.progression.story.in_prologue()
	if in_prologue:
		$Arena.set_script(CLEARING_SCRIPT)
		$EnemySpawner.enemy_scenes = PROLOGUE_ENEMIES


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
	camera.target = player
	camera.snap_to_target()
	spawner.setup(player, arena)
	spawner.enemy_killed.connect(_on_enemy_killed)
	if not in_prologue:
		# La Plaza está en calma hasta que se pide entrenar.
		spawner.paused = true
		_place_dummies()
	story = player.progression.story
	if arena.forge:
		arena.forge.interacted.connect(_on_forge_interacted)
	if arena is ClearingBuilder:
		(arena as ClearingBuilder).portal.interacted.connect(_on_portal_interacted)
	if arena.challenge:
		arena.challenge.interacted.connect(func(_who: Player) -> void: set_training(not training))
	_place_secrets()
	hud.bind(player, camera, arena)
	_connect_story()
	_refresh_objective()
	hud.restart_requested.connect(_restart)
	# Antes de que aparezca el primer enemigo: compila los shaders del combate.
	var warm: Array[PackedScene] = spawner.enemy_scenes.duplicate()
	if in_prologue:
		warm.append_array([BOSS_SCENES[&"gel_guard"], BOSS_SCENES[&"withered_root"]] as Array[PackedScene])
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
	if enemy.data.is_important():
		GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	Sfx.play(Sfx.BOSS_DIE if enemy.data.is_important() else Sfx.ENEMY_DIE)
	player.progression.grant_xp(enemy.data.xp_reward, ExperienceSystem.SOURCE_ENEMY)
	hud.register_kill()
	story.reach(&"first_kill")
	story.notify(QuestObjective.Type.KILL, enemy.data.id)
	# Jefes y subjefes.
	if enemy.data.is_important():
		story.notify(QuestObjective.Type.DEFEAT_BOSS, enemy.data.id)
	_give_loot(enemy)
	if enemy == boss:
		_on_boss_defeated(enemy)
	elif boss == null and training:
		kills_to_boss -= 1
		if kills_to_boss <= 0:
			spawn_boss()
	_refresh_objective()


## Hace aparecer un jefe (por defecto el de la arena; también lo usan las pruebas).
## En el prólogo, mientras dura, no aparecen más enemigos.
func spawn_boss(boss_id: StringName = BOSS_SCENE_ID) -> Enemy:
	if boss and is_instance_valid(boss):
		return boss
	boss = spawner.spawn_special(BOSS_SCENES.get(boss_id, BOSS_SCENE), 9.0, arena.boss_point(boss_id))
	boss.tree_exiting.connect(_on_boss_left.bind(boss))
	spawner.paused = in_prologue or not training
	_refresh_challenge()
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
	_refresh_challenge()
	_refresh_objective()


func _on_boss_defeated(enemy: Enemy) -> void:
	boss = null
	kills_to_boss = KILLS_PER_BOSS
	# Tras la Raíz el claro queda en calma.
	spawner.paused = (in_prologue and enemy.data.id == &"withered_root") or (not in_prologue and not training)
	_refresh_challenge()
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


## Empieza o termina el entrenamiento: oleadas de enemigos y, tras 15 bajas, el Rey Limo.
func set_training(on: bool) -> void:
	if in_prologue or on == training or (boss and is_instance_valid(boss)):
		return
	training = on
	spawner.paused = not on
	if on:
		kills_to_boss = KILLS_PER_BOSS
		hud.show_toast("¡Empieza el entrenamiento!", Color(1.0, 0.6, 0.35), 2.0)
	else:
		spawner.despawn_regular()
		hud.show_toast("Entrenamiento terminado", UiStyle.GOLD, 1.8)
	Sfx.play(Sfx.UI_OPEN if on else Sfx.UI_CLOSE)
	_refresh_challenge()
	_refresh_objective()


## Texto de la piedra; con un jefe en pie no se puede parar.
func _refresh_challenge() -> void:
	if arena.challenge == null:
		return
	arena.challenge.prompt = "Terminar entrenamiento" if training else "Empezar entrenamiento"
	arena.challenge.enabled = not (boss and is_instance_valid(boss))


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
	elif not training:
		hud.show_objective(PLAZA_OBJECTIVE, "")
	else:
		hud.show_objective("%s · jefe en %d" % [ARENA_OBJECTIVE, kills_to_boss], str(hud.get_kills()))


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
	get_tree().create_timer(QUEST_DELAY).timeout.connect(func() -> void:
		if is_inside_tree():
			story.start_available())


func _on_quest_started(quest: QuestData) -> void:
	hud.show_toast("Nueva misión: %s" % quest.title, UiStyle.GOLD, 2.4)
	hud.play_dialogue(quest.intro)
	_refresh_objective()


func _on_quest_step_started(quest: QuestData, step: int) -> void:
	var objective := quest.objective(step)
	if objective and step > 0:
		hud.play_dialogue(objective.intro)
	elif objective and not objective.intro.is_empty():
		# Primer paso: después de la presentación de la misión.
		hud.dialogue.play(objective.intro)
	_apply_step(quest, step)
	_refresh_objective()


func _on_quest_completed(quest: QuestData) -> void:
	var rewards: PackedStringArray = []
	if quest.reward_xp > 0:
		rewards.append("+%d XP" % quest.reward_xp)
	if quest.reward_gold > 0:
		rewards.append("+%d oro" % quest.reward_gold)
		hud.notify_loot("Oro", quest.reward_gold, &"coin", LootFeed.GOLD)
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


## Lo que un paso cambia en el mundo (que aparezca el jefe, se encienda el portal…).
## `fresh`: el paso acaba de empezar (no es una partida que se retoma).
func _apply_step(quest: QuestData, step: int, fresh: bool = true) -> void:
	var objective := quest.objective(step)
	if objective == null:
		return
	if objective.type == QuestObjective.Type.DEFEAT_BOSS and BOSS_SCENES.has(objective.target):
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
	if _leaving:
		return
	_leaving = true
	if hud.dialogue.is_talking():
		await hud.dialogue.finished
	var layer := CanvasLayer.new()
	layer.layer = 50
	var curtain := ColorRect.new()
	curtain.color = Color(1.0, 0.95, 0.82, 0.0)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(curtain)
	add_child(layer)
	var tween := create_tween()
	tween.tween_interval(0.8)
	tween.tween_property(curtain, "color:a", 1.0, 0.9)
	await tween.finished
	GameSession.save_now()
	get_tree().reload_current_scene()


## Botín al momento (sin recoger del suelo): oro, materiales y, a veces, una pieza.
func _give_loot(enemy: Enemy) -> void:
	var progression := player.progression
	var drop := LootRoll.roll(enemy.data.loot, enemy.data.rank, progression.profile.level, _loot_rng)
	var kept := progression.collect_loot(drop)
	hud.show_loot(drop, kept)


func _restart() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
