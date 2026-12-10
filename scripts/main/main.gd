extends Node3D
## Escena de juego: conecta los sistemas entre sí. Es el único lugar que
## conoce a todos; los sistemas no se buscan unos a otros.
## Si todavía no hay héroe, manda a la pantalla de creación.

const CREATION_SCENE := "res://scenes/ui/character_creation.tscn"
## Jefe de la arena: aparece tras KILLS_PER_BOSS bajas y vuelve a aparecer otras tantas después.
const BOSS_SCENE := preload("res://scenes/enemies/slime_king.tscn")
const KILLS_PER_BOSS := 15
const ARENA_OBJECTIVE := "Limpia la arena"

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
	if arena.forge:
		arena.forge.interacted.connect(func(_who: Player) -> void: hud.open_forge())
	_place_secrets()
	hud.bind(player, camera, arena)
	# Arena de pruebas: el objetivo es seguir derrotando enemigos.
	_show_arena_objective()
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
	_give_loot(enemy)
	if enemy == boss:
		_on_boss_defeated(enemy)
	elif boss == null:
		kills_to_boss -= 1
		if kills_to_boss <= 0:
			spawn_boss()
		else:
			_show_arena_objective()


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
	hud.set_objective("Derrota al %s" % boss.data.display_name, "")
	return boss


## El jefe sale de la escena sin haber caído (lo retiran las pruebas o algún sistema):
## se olvida y vuelve la cuenta atrás, para que el objetivo no se quede en «Derrota…».
func _on_boss_left(left: Enemy) -> void:
	if boss != left or is_queued_for_deletion() or not is_inside_tree():
		return
	boss = null
	# La cuenta ya había llegado a 0: la siguiente baja lo vuelve a traer.
	kills_to_boss = maxi(kills_to_boss, 1)
	_show_arena_objective()


func _on_boss_defeated(enemy: Enemy) -> void:
	boss = null
	kills_to_boss = KILLS_PER_BOSS
	_show_arena_objective()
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


func _show_arena_objective() -> void:
	hud.set_objective("%s · jefe en %d" % [ARENA_OBJECTIVE, kills_to_boss], str(hud.get_kills()))


## Botín al momento (sin recoger del suelo): oro, materiales y, a veces, una pieza.
func _give_loot(enemy: Enemy) -> void:
	var progression := player.progression
	var drop := LootRoll.roll(enemy.data.loot, enemy.data.rank, progression.profile.level, _loot_rng)
	var kept := progression.collect_loot(drop)
	hud.show_loot(drop, kept)


func _restart() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
