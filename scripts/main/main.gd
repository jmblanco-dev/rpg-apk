extends Node3D
## Escena de juego: conecta los sistemas entre sí. Es el único lugar que
## conoce a todos; los sistemas no se buscan unos a otros.
## Si todavía no hay héroe, manda a la pantalla de creación.

const CREATION_SCENE := "res://scenes/ui/character_creation.tscn"
## Jefe de la arena: aparece tras KILLS_PER_BOSS bajas y vuelve a aparecer otras tantas después.
const BOSS_SCENE := preload("res://scenes/enemies/slime_king.tscn")
const KILLS_PER_BOSS := 15
const BOSS_SCENE_ID := &"slime_king"
const ARENA_OBJECTIVE := "Limpia la arena"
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


func _enter_tree() -> void:
	# Antes del _ready de los hijos: el jugador ya encuentra el héroe cargado.
	_needs_hero = not GameSession.ensure_loaded()


func _ready() -> void:
	if _needs_hero:
		get_tree().change_scene_to_file.call_deferred(CREATION_SCENE)
		return
	Engine.time_scale = 1.0
	GraphicsSettings.apply(get_viewport())
	Sfx.play_music(Sfx.MUSIC_FIELD)
	# Si se arrancó con un parche, ha llegado hasta aquí: se da por bueno.
	UpdateStore.confirm_boot()
	camera.target = player
	camera.snap_to_target()
	spawner.setup(player, arena)
	spawner.enemy_killed.connect(_on_enemy_killed)
	story = player.progression.story
	if arena.forge:
		arena.forge.interacted.connect(_on_forge_interacted)
	_place_secrets()
	hud.bind(player, camera, arena)
	_connect_story()
	_refresh_objective()
	hud.restart_requested.connect(_restart)
	# Antes de que aparezca el primer enemigo: compila los shaders del combate.
	ShaderPrewarm.run(self, player.global_position, player.model, spawner.enemy_scenes)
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
	if enemy.data.is_important():
		GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	Sfx.play(Sfx.BOSS_DIE if enemy.data.is_important() else Sfx.ENEMY_DIE)
	player.progression.grant_xp(enemy.data.xp_reward, ExperienceSystem.SOURCE_ENEMY)
	hud.register_kill()
	story.reach(&"first_kill")
	story.notify(QuestObjective.Type.KILL, enemy.data.id)
	if enemy.data.rank == EnemyData.Rank.BOSS:
		story.notify(QuestObjective.Type.DEFEAT_BOSS, enemy.data.id)
	_give_loot(enemy)
	if enemy == boss:
		_on_boss_defeated(enemy)
	elif boss == null:
		kills_to_boss -= 1
		if kills_to_boss <= 0:
			spawn_boss()
	_refresh_objective()


## Hace aparecer al jefe (también lo usan las pruebas).
func spawn_boss() -> Enemy:
	if boss and is_instance_valid(boss):
		return boss
	boss = spawner.spawn_special(BOSS_SCENE)
	boss.tree_exiting.connect(_on_boss_left.bind(boss))
	Sfx.play(Sfx.BOSS_DIE)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	hud.show_toast("¡Ha llegado el %s!" % boss.data.display_name, Color(1.0, 0.82, 0.3), 2.6)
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


## Secretos de la arena que este personaje aún no ha encontrado.
func _place_secrets() -> void:
	if not arena is ArenaBuilder:
		return
	for id: StringName in ArenaBuilder.SECRET_SPOTS:
		if GemRewards.has_claimed(player.progression, id):
			continue
		var spot := SecretSpot.new()
		spot.setup(id)
		add_child(spot)
		spot.global_position = ArenaBuilder.SECRET_SPOTS[id]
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
		hud.show_objective("Derrota al %s" % boss.data.display_name, "")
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
		_apply_step(quest, story.step_of(quest))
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
	hud.play_dialogue(quest.outro)
	_refresh_objective()
	GameSession.save_now()


## Lo que un paso cambia en el mundo (que aparezca el jefe, marcar a quién hablar).
func _apply_step(quest: QuestData, step: int) -> void:
	var objective := quest.objective(step)
	if objective == null:
		return
	if objective.type == QuestObjective.Type.DEFEAT_BOSS and objective.target == BOSS_SCENE_ID:
		# Cuando acabe la conversación, para no pelear con el juego en pausa.
		get_tree().create_timer(0.6).timeout.connect(func() -> void:
			if is_inside_tree() and story.current_objective(quest) == objective:
				spawn_boss())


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


## Botín al momento (sin recoger del suelo): oro, materiales y, a veces, una pieza.
func _give_loot(enemy: Enemy) -> void:
	var progression := player.progression
	var drop := LootRoll.roll(enemy.data.loot, enemy.data.rank, progression.profile.level, _loot_rng)
	var kept := progression.collect_loot(drop)
	hud.show_loot(drop, kept)


func _restart() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
