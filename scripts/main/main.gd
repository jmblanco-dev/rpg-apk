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
	# v0.82.0: el Draco semanal del Bosque (WeeklyBoss).
	&"sylvaryn": preload("res://scenes/enemies/sylvaryn.tscn"),
}
## Marcas de fase en la barra de jefe (por defecto, la mitad).
const BOSS_PHASE_MARKS := {
	&"sylvaryn": [0.6, 0.25],
}
## Prólogo: el claro del portal con enemigos apagados (docs/STORY.md §6.1).
const CLEARING_SCRIPT := preload("res://scripts/world/clearing_builder.gd")
const PROLOGUE_ENEMIES: Array[PackedScene] = [
	preload("res://scenes/enemies/dim_slime.tscn"),
	preload("res://scenes/enemies/dim_spore.tscn"),
]
const PROLOGUE_OBJECTIVE := "Explora el claro"
## Región 1 · Bosque sin color (prompt 4, docs/REGION1.md): exterior, cueva y templo.
## Cada lugar es una carga del mismo nodo Arena con su guion; RegionDirector lleva su lógica.
const REGION_SCRIPTS := {
	RegionOne.FOREST: preload("res://scripts/world/forest_builder.gd"),
	RegionOne.CAVE: preload("res://scripts/region/cave_builder.gd"),
	RegionOne.TEMPLE: preload("res://scripts/region/temple_builder.gd"),
	RegionOne.LAIR: preload("res://scripts/region/lair_builder.gd"),
	RegionOne.GROTTO: preload("res://scripts/region/grotto_builder.gd"),
	RegionOne.DAWN: preload("res://scripts/region/dawn_builder.gd"),
	RegionOne.MILL: preload("res://scripts/region/mill_builder.gd"),
	RegionOne.BARROW: preload("res://scripts/region/barrow_builder.gd"),
	RegionOne.TIDE: preload("res://scripts/region/tide_builder.gd"),
}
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
## Región 2 · Dunas Doradas (fase D): de momento sólo la llegada (DunesBuilder).
const DUNES_SCRIPT := preload("res://scripts/world/dunes_builder.gd")
## Niveles del prólogo (EnemyScaling); los de la región, en RegionOne.LEVELS; los de las
## regiones nuevas, en WorldRegions. Todos suben con el nivel de mundo. La Plaza no escala.
const PROLOGUE_LEVELS := Vector2i(1, 3)
## Objetivo sin misión, por lugar.
const REGION_OBJECTIVES := {
	RegionOne.FOREST: "Explora el bosque",
	RegionOne.CAVE: "Explora la cueva de raíces",
	RegionOne.TEMPLE: "Explora el templo",
	RegionOne.TIDE: "Sube la Torre de la Marea",
	WorldRegions.DUNES_LOCATION: "Explora las Dunas Doradas",
}
## Plaza en calma: sólo muñecos.
const PLAZA_OBJECTIVE := "Prueba tus golpes en los muñecos"
## v1.0, con el capítulo 1 acabado y sin misión que seguir: en la Plaza, el altar; y en una
## región de la que sólo está la llegada (WorldRegions.is_preview), la vuelta.
const ALTAR_OBJECTIVE := "Elige destino en el altar de portales"
const PREVIEW_OBJECTIVE := "Vuelve a la Plaza por el portal"
const DUMMY_SCENE := preload("res://scenes/enemies/training_dummy.tscn")
## Segundos antes de empezar las misiones (que se vea la escena primero).
const QUEST_DELAY := 1.2
## Tras la bienvenida del prólogo, segundos para probar a moverse antes de los apagados.
const WELCOME_CALM := 2.0
## Tras la presentación de un jefe, segundos antes de que aparezca.
const BOSS_DELAY := 1.5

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
## v0.84.0: golpes y bajas en esta escena (para enseñar el truco del arma a su tiempo).
const SKILL_LESSON_HITS := 6
## Tope de la espera de _after_lessons (segundos de juego).
const LESSON_WAIT_MAX := 20.0
var _hits_landed := 0
var _kills_here := 0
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
## Región 1 (exterior, cueva o templo): su lógica. null en la Plaza y el prólogo.
var region: RegionDirector


func _enter_tree() -> void:
	# Antes de que entren los hijos: los emisores apagados no dibujan basura (AUDIT §52).
	ParticleGuard.install(get_tree())
	# Antes del _ready de los hijos: el jugador ya encuentra el héroe cargado.
	_needs_hero = not GameSession.ensure_loaded()
	if _needs_hero:
		return
	# v0.85.0: las lomas (Ground) las pone el constructor de este lugar.
	Ground.reset()
	# El lugar se decide antes de que se construya: el claro o la arena (Plaza).
	in_prologue = GameSession.progression.story.in_prologue()
	location = GameSession.progression.story.location()
	var region_floor := 0 if in_prologue or not RegionOne.is_location(location) else RegionState.new(GameSession.progression.story).floor_in(location)
	EnemyScaling.zone_levels = zone_levels_for(GameSession.progression.story, location, region_floor, in_prologue)
	if in_prologue:
		$Arena.set_script(CLEARING_SCRIPT)
		$EnemySpawner.enemy_scenes = PROLOGUE_ENEMIES
		$EnemySpawner.camp_scenes = {&"slime": PROLOGUE_ENEMIES[0], &"spore": PROLOGUE_ENEMIES[1]}
	elif RegionOne.is_location(location):
		$Arena.set_script(REGION_SCRIPTS[location])
		if location == RegionOne.TEMPLE:
			$Arena.set("temple_floor", region_floor)
		elif location == RegionOne.CAVE:
			$Arena.set("cave_floor", region_floor)
		# Sin aparición constante (restricción del prompt): sólo campamentos fijos.
		$EnemySpawner.enemy_scenes = FOREST_ENEMIES
		$EnemySpawner.camp_scenes = {&"slime": FOREST_ENEMIES[0], &"spore": FOREST_ENEMIES[1]}
		$EnemySpawner.camp_scenes.merge(BEAST_SCENES)
	elif location == WorldRegions.DUNES_LOCATION:
		$Arena.set_script(DUNES_SCRIPT)
		$EnemySpawner.enemy_scenes = FOREST_ENEMIES
		$EnemySpawner.camp_scenes = {&"slime": FOREST_ENEMIES[0], &"spore": FOREST_ENEMIES[1]}
		$EnemySpawner.camp_scenes.merge(BEAST_SCENES)


## Franja de niveles de los enemigos de un lugar, subida al mínimo del nivel de mundo
## (WorldRegions). El prólogo no la sube: es el tutorial y no hay cristales aún.
static func zone_levels_for(progress: StoryProgress, place: String, floor_: int, prologue: bool) -> Vector2i:
	if prologue:
		return PROLOGUE_LEVELS
	var levels := RegionOne.levels_for(place, floor_)
	var region_id := WorldRegions.region_of(place)
	if region_id != WorldRegions.FOREST and region_id != &"":
		levels = WorldRegions.DATA[region_id]["levels"]
	return WorldRegions.with_floor(levels, WorldRegions.world_level(progress))


func _ready() -> void:
	if _needs_hero:
		get_tree().change_scene_to_file.call_deferred(CREATION_SCENE)
		return
	Engine.time_scale = 1.0
	# v0.76.0: en partida, los guardados escriben en otro hilo (sin tirones).
	GameSession.background = true
	GraphicsSettings.apply(get_viewport())
	Sfx.play_music(Sfx.MUSIC_FIELD)
	# Si se arrancó con un parche, ha llegado hasta aquí: se da por bueno.
	UpdateStore.confirm_boot()
	player.global_position = arena.player_start()
	camera.target = player
	camera.snap_to_target()
	var zone := StoryProgress.CLEARING if in_prologue else location
	# v0.83.0: un ambiente propio por escena. El de main.tscn es un subrecurso compartido
	# por todas las escenas cargadas: lo que un efecto le dejaba a medias (la onda de color,
	# el brillo) pasaba a la siguiente escena hasta cerrar el juego.
	$WorldEnvironment.environment = $WorldEnvironment.environment.duplicate()
	ZoneAtmosphere.apply($WorldEnvironment.environment, $Sun, zone)
	# Sombras de nubes (v0.70.0): al aire libre y no en calidad baja.
	GraphicsSettings.apply_scene(self)
	if ZoneAtmosphere.clouds_for(zone) > 0.0 and GraphicsSettings.clouds():
		add_child(CloudShadows.create(player, ZoneAtmosphere.clouds_for(zone)))
	# Rayos de luz entre los árboles del bosque (v0.70.0).
	if zone == StoryProgress.FOREST and GraphicsSettings.light_shafts():
		add_child(LightShafts.create(player))
	# Luz que cambia con el sitio y el momento: parajes del Bosque (v0.91.0), Penumbra,
	# pelea de jefe y victoria (v0.92.0).
	var zone_light := ZoneLight.create(player, $WorldEnvironment.environment, $Sun,
		ZoneAtmosphere.ZONES.get(zone, ZoneAtmosphere.ZONES[StoryProgress.PLAZA]), zone == StoryProgress.FOREST)
	zone_light.arena = arena
	zone_light.boss_bar = hud.boss_bar
	add_child(zone_light)
	spawner.setup(player, arena)
	spawner.camps = arena.camp_layout()
	# v0.84.0: en el prólogo los grupos salen de uno en uno.
	spawner.staged = in_prologue
	spawner.enemy_killed.connect(_on_enemy_killed)
	# La Hondonada del Draco (v0.82.0) es sólo la sala del jefe: nada más aparece.
	if location == RegionOne.LAIR:
		spawner.paused = true
	# La gruta de la cascada (v1.0): un rincón tranquilo, sin enemigos.
	if location == RegionOne.GROTTO or location == RegionOne.DAWN:
		spawner.paused = true
	# La Torre de la Marea (v1.4): sólo sale lo que pone TidePlay.
	if location == RegionOne.TIDE:
		spawner.paused = true
	if location == StoryProgress.PLAZA:
		# La Plaza está siempre en calma: sólo muñecos, y golpearlos no da nada.
		spawner.paused = true
		set_practice(true)
		_place_dummies()
	story = player.progression.story
	if location == StoryProgress.PLAZA:
		_setup_tide_gate()
	_restore_vitals()
	# Sistema de personaje: reiniciar atributos y talentos y cargar sets, sólo en la Plaza.
	player.progression.at_base = location == StoryProgress.PLAZA
	if arena.forge:
		arena.forge.interacted.connect(_on_forge_interacted)
	if arena.apothecary:
		arena.apothecary.interacted.connect(func(_who: Player) -> void: hud.open_apothecary())
	_setup_shopkeepers()
	if arena is ClearingBuilder and (arena as ClearingBuilder).portal:
		(arena as ClearingBuilder).portal.interacted.connect(_on_portal_interacted)
	if arena.portal_altar:
		arena.portal_altar.interacted.connect(func(_who: Player) -> void: open_world_travel())
	if arena is DunesBuilder:
		_setup_dunes(arena as DunesBuilder)
	_place_secrets()
	if RegionOne.is_location(location) and not in_prologue:
		region = RegionDirector.new()
		region.name = "Region"
		add_child(region)
		region.setup(self)
		player.global_position = region.arrival_point()
		camera.snap_to_target()
	# Mapa por trozos (bosque de la región 1): carga ya lo de alrededor del héroe.
	if arena.has_method(&"stream_around"):
		arena.call(&"stream_around", player)
	hud.bind(player, camera, arena)
	hud.set_potions_visible(not in_prologue)
	hud.waypoint_source = region.objective_point if region else Callable()
	# Prólogo: cada consejo pausa hasta tocarlo (se está aprendiendo a jugar).
	hud.dialogue.hints_pause = in_prologue
	# Prólogo: la habilidad principal se abre al llegar a nivel 2 (v0.51.0; antes la abría
	# el primer jefe, a la vez que otras funciones).
	player.progression.leveled_up.connect(func(level: int, _rewards: LevelRewards) -> void:
		PerfMonitor.mark(&"nivel")
		if level >= 2:
			story.reach(&"prologue_subboss")
			story.reach(&"first_level"))
	# v0.84.0: el truco del arma se enseña tras unos cuantos golpes.
	player.combat.hit_dealt.connect(func(_enemy: Enemy, _critical: bool, _killed: bool) -> void:
		_hits_landed += 1
		if _hits_landed >= SKILL_LESSON_HITS:
			story.reach(&"first_hits"))
	# v1.0.1: en el prólogo, el grupo siguiente espera a que se cuente lo que haya pendiente.
	if in_prologue and hud.guides:
		spawner.stage_hold = hud.guides.wants_calm
	# v1.0.1: rodar se enseña la primera vez que te pegan, que es cuando hace falta.
	if in_prologue and hud.guides and not hud.guides.has_seen(Guides.DODGE):
		player.health.damaged.connect(func(_amount: int, _from: Vector3) -> void:
			if not player.health.is_dead:
				hud.guides.teach_now(Guides.DODGE))
	_connect_story()
	_refresh_objective()
	hud.restart_requested.connect(_restart)
	player.died.connect(_on_player_died)
	# Registro de partida (sólo en el móvil; Ajustes → Registro de partida).
	if not practice:
		var log := PlaytestLog.new()
		add_child(log)
		log.setup(player, _zone_label())
	# Incursión: empieza al salir de la Plaza y se cierra al volver (RaidLedger).
	if location == StoryProgress.PLAZA:
		RaidLedger.clear(story)
	elif not in_prologue:
		RaidLedger.begin(story, player.progression.wallet)
	# Campamentos fijos (tras _connect_story: el claro ya en calma no los pone).
	if not spawner.paused:
		if in_prologue and not story.has_seen("intro:prologue_arrival"):
			_spawn_camps_after_welcome()
		else:
			spawner.spawn_camps()
	# Antes de que aparezca el primer enemigo: compila los shaders del combate.
	var warm: Array[PackedScene] = spawner.enemy_scenes.duplicate()
	if in_prologue:
		warm.append_array([BOSS_SCENES[&"gel_guard"]] as Array[PackedScene])
	if location == RegionOne.FOREST and not in_prologue:
		warm.append(BOSS_SCENES[&"withered_root"])
	if arena is TempleBuilder:
		warm.append_array([BOSS_SCENES[&"slime_king"], BOSS_SCENES[&"ash_stag"]] as Array[PackedScene])
	if arena is LairBuilder:
		warm.append(BOSS_SCENES[&"sylvaryn"])
	if arena is TideBuilder:
		for boss_id: StringName in TideTower.BOSSES:
			warm.append(load("res://scenes/enemies/%s.tscn" % boss_id) as PackedScene)
	if region or arena is DunesBuilder:
		warm.append_array(BEAST_SCENES.values() as Array[PackedScene])
	ShaderPrewarm.run(self, player.global_position, player.model, warm)
	# v0.76.0: música por lugar (aldea, templo y cueva) y la de jefe mientras hay uno.
	hud.boss_bar.visibility_changed.connect(refresh_music, CONNECT_DEFERRED)
	refresh_music()
	# v0.78.0: tu marca del mapa en este lugar, si la habías puesto.
	if story and not practice and not in_prologue:
		MapPin.restore($Arena, story, MapPin.key_here(self))
	# La escena ya está montada: fuera la cortina de carga, si la hay (v0.64.0).
	SceneTransition.reveal(get_tree())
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
	if UpdateService.pending != null and not get_tree().paused and not player.health.is_dead:
		hud.show_update(UpdateService.take_pending())


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		UpdateService.request(get_tree())
	# Android puede cerrar la app en segundo plano sin avisar: se guarda al salir de primer plano.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE]:
		_store_vitals()
		# Al salir, en este hilo: Android puede matar la app justo después.
		if GameSession.is_dirty() or GameSession.busy():
			GameSession.save_blocking()


## Pone la música que toca aquí (v0.76.0, Sfx.play_music no corta si ya suena esa).
func refresh_music() -> void:
	if not is_inside_tree() or hud == null:
		return
	Sfx.play_music(music_here())


func music_here() -> StringName:
	var bar := hud.boss_bar
	if bar.visible and bar.boss and is_instance_valid(bar.boss) and bar.boss.is_alive():
		return Sfx.MUSIC_BOSS
	if region:
		return region.music_here()
	return Sfx.MUSIC_FIELD


func _on_enemy_killed(enemy: Enemy) -> void:
	PerfMonitor.mark(&"baja")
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
	if location == RegionOne.TIDE:
		# Torre de la Marea (v1.4): modo de reto. Ni experiencia, ni botín, ni misiones.
		hud.register_kill()
		return
	# v1.0: la experiencia de los dracos guardianes va con su premio semanal (DragonLair):
	# repetir la práctica daba 600 XP cada vez y rompía la curva de la región.
	if not WeeklyBoss.is_dragon(enemy.data.id):
		player.progression.grant_xp(enemy.data.xp_reward, ExperienceSystem.SOURCE_ENEMY)
	hud.register_kill()
	_kills_here += 1
	# Por si se gana a golpes de habilidad o de un solo tajo: a la tercera baja, seguro.
	if _kills_here >= 3:
		story.reach(&"first_hits")
	story.notify(QuestObjective.Type.KILL, enemy.data.id)
	if enemy.data.leader:
		story.notify(QuestObjective.Type.KILL, &"leader")
	# Jefes y subjefes.
	if enemy.data.is_important():
		story.notify(QuestObjective.Type.DEFEAT_BOSS, enemy.data.id)
	_give_loot(enemy)
	if enemy == boss:
		_on_boss_defeated(enemy)
	if region:
		region.on_enemy_killed(enemy)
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
	hud.boss_bar.show_boss(boss, boss.data.display_name, PackedFloat32Array(BOSS_PHASE_MARKS.get(boss_id, [0.5])))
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
	# Tras el Guardián el claro queda en calma; en la región siguen los campamentos.
	var prologue_done := in_prologue and enemy.data.id == &"gel_guard"
	spawner.paused = (not in_prologue and region == null) or prologue_done or location == RegionOne.LAIR or location == RegionOne.GROTTO or location == RegionOne.DAWN
	if prologue_done:
		spawner.clear_camps()
	_refresh_objective()
	var reward := BossRewards.claim(player.progression, enemy.data.id)
	if reward:
		hud.show_boss_reward(reward)
	# Su pieza del conjunto avanzado de la región, la primera vez (SetRewards).
	var set_piece := SetRewards.claim(player.progression, enemy.data.id)
	if set_piece:
		hud.show_set_piece(set_piece)
	var achievement := GemRewards.boss_achievement(enemy.data.id)
	var gems := GemRewards.claim(player.progression, achievement)
	if gems > 0:
		hud.show_achievement(GemRewards.display_name(achievement), gems)
	# El Draco semanal no deja cofre: su premio es el de la semana (WeeklyBoss, RegionDirector).
	if not WeeklyBoss.is_dragon(enemy.data.id):
		_drop_treasure(enemy.global_position)
	GameSession.save_now()


## Cofre del tesoro donde cayó el jefe.
func _drop_treasure(at: Vector3) -> TreasureChest:
	var chest := TreasureChest.new()
	add_child(chest)
	chest.global_position = Ground.on(at, 0.0)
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
	_shows_diary = false
	var quest := story.tracked() if story else null
	var objective := story.current_objective(quest) if quest else null
	if objective:
		hud.show_objective(objective.text, story.progress_text(quest))
	elif boss and is_instance_valid(boss):
		hud.show_objective("Derrota: %s" % boss.data.display_name, "")
	elif in_prologue:
		hud.show_objective(PROLOGUE_OBJECTIVE, "")
	else:
		hud.show_objective(idle_objective(), "")
		_shows_diary = _diary_is_objective()


## El objetivo cuando no se sigue ninguna misión. Con el capítulo 1 acabado (v1.0) dice
## algo que hacer en vez de «explora»: en el Bosque, el Diario con su cifra y la meta que
## viene; en la Plaza, el altar; y en las Dunas, mientras sólo esté la llegada, la vuelta.
func idle_objective() -> String:
	if location == WorldRegions.DUNES_LOCATION and WorldRegions.is_preview(WorldRegions.DUNES) and not WorldRegions.is_restored(story, WorldRegions.DUNES):
		return PREVIEW_OBJECTIVE
	if _diary_is_objective():
		var percent := RegionCompletion.percent_now(story, player.progression, region.state if region else null)
		return RegionCompletion.objective_text(percent, RegionCompletion.claimable(player.progression, percent).size())
	if REGION_OBJECTIVES.has(location):
		return REGION_OBJECTIVES[location]
	return ALTAR_OBJECTIVE if WorldRegions.is_restored(story, WorldRegions.FOREST) else PLAZA_OBJECTIVE


func _diary_is_objective() -> bool:
	return location == RegionOne.FOREST and WorldRegions.is_restored(story, WorldRegions.FOREST)


## El Diario cambia con cofres, esquirlas y fogatas, que no son pasos de misión. Mientras
## es lo que se enseña, el objetivo se rehace al cambiar la historia: una vez por fotograma
## como mucho, y nunca en una escena que se está cerrando.
var _shows_diary := false
var _objective_queued := false


func _queue_objective_refresh() -> void:
	if not _shows_diary or _objective_queued or not is_inside_tree():
		return
	_objective_queued = true
	_flush_objective.call_deferred()


func _flush_objective() -> void:
	_objective_queued = false
	if is_inside_tree() and _world_ready:
		_refresh_objective()


# --- Historia -----------------------------------------------------------------------------

func _connect_story() -> void:
	story.quest_started.connect(_on_quest_started)
	story.quest_step_started.connect(_on_quest_step_started)
	story.quest_progressed.connect(func(_quest: QuestData) -> void: _refresh_objective())
	story.quest_completed.connect(_on_quest_completed)
	story.changed.connect(_refresh_world)
	story.changed.connect(_queue_objective_refresh)
	player.skills.skill_started.connect(func(_skill: WeaponSkill, slot: PlayerSkill.Slot) -> void:
		story.notify(QuestObjective.Type.USE_SKILL, &"main" if slot == PlayerSkill.Slot.MAIN else &"secondary"))
	# Misiones que ya estaban en curso: se rehace lo del mundo sin repetir diálogos.
	for quest in story.active_quests():
		_apply_step(quest, story.step_of(quest), false)
	if in_prologue and story.is_done(&"prologue_gel_guard") and arena is ClearingBuilder:
		(arena as ClearingBuilder).restore(ClearingBuilder.LAIR_POSITION, false)
		(arena as ClearingBuilder).light_portal(false)
		spawner.paused = true
	_refresh_world()
	_world_ready = true
	get_tree().create_timer(QUEST_DELAY).timeout.connect(func() -> void:
		if is_inside_tree():
			_play_pending_intros()
			story.start_available()
			# Llegar a la región cumple los pasos «Ve a…» (y lo ya hecho en el templo).
			if region:
				region.on_arrived()
			elif arena is DunesBuilder:
				story.notify(QuestObjective.Type.REACH, &"dunes"))


## Primera vez en el prólogo (v0.65.1): los apagados salen cuando Lumo ya ha dado la
## bienvenida y ha explicado los controles, no antes (te pegaban antes del primer cartel).
func _spawn_camps_after_welcome() -> void:
	await get_tree().create_timer(QUEST_DELAY + 0.3, false).timeout
	while is_inside_tree() and hud.dialogue.is_busy():
		await get_tree().create_timer(0.2, true).timeout
	if not is_inside_tree():
		return
	await get_tree().create_timer(WELCOME_CALM, false).timeout
	if is_inside_tree() and not spawner.paused:
		spawner.spawn_camps()


func _on_quest_started(quest: QuestData) -> void:
	# Saliendo hacia otro lugar: la presentación se cuenta al llegar (_play_pending_intros).
	if _leaving:
		return
	await _after_lessons()
	if not is_inside_tree() or _leaving:
		return
	hud.show_notice("Nueva misión", quest.title, UiStyle.GOLD, 2.8)
	# Quien la empieza ya la ha presentado a su manera (p. ej. un mirador, SideQuests).
	if not story.has_seen("intro:%s" % quest.id):
		_play_intro(quest)
	_refresh_objective()


## Prólogo: espera (jugando) a que Lumo cuente las lecciones de menú que haya pendientes,
## para que lo siguiente (otra misión, el jefe) no las deje para más tarde. Fuera del
## prólogo, o sin nada pendiente, vuelve en el acto.
func _after_lessons() -> void:
	var waited := 0.0
	while is_inside_tree() and in_prologue and hud.guides and hud.guides.wants_calm() and waited < LESSON_WAIT_MAX:
		await get_tree().create_timer(0.25, false).timeout
		waited += 0.25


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
			hud.show_notice("Nueva misión", quest.title, UiStyle.GOLD, 2.8)
			_play_intro(quest)


func _on_quest_step_started(quest: QuestData, step: int) -> void:
	var objective := quest.objective(step)
	# (El primer paso se cuenta con la presentación de la misión, en _play_intro.)
	if objective and step > 0 and not _leaving:
		hud.play_dialogue(objective.intro)
	_apply_step(quest, step)
	_refresh_objective()


func _on_quest_completed(quest: QuestData) -> void:
	PerfMonitor.mark(&"misión")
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
	if region:
		region.on_quest_completed(quest)
	hud.banner.show_ribbon("¡MISIÓN COMPLETADA!", quest.title + ("  ·  " + "  ".join(rewards) if not rewards.is_empty() else ""), UiStyle.GOLD, 2.6)
	Sfx.play(Sfx.LEVEL_UP)
	if quest.id == &"prologue_gel_guard" and arena is ClearingBuilder:
		# Lumo habla cuando la luz ya ha llegado al farol y el claro tiene color.
		# Las lecciones esperan a que acabe la secuencia y Lumo diga lo suyo (v1.0.1).
		if hud.guides:
			hud.guides.suspended = true
		await _first_light(_last_kill_position)
		if not is_inside_tree():
			return
		if hud.guides:
			hud.guides.suspended = false
	hud.play_dialogue(outro_of(quest))
	_refresh_objective()
	GameSession.save_now()
	if quest.id == StoryProgress.PROLOGUE_END:
		_leave_prologue()
	elif region:
		region.after_quest_completed(quest)


## Las frases de cierre de una misión. La llegada a las Dunas es donde se acaba la historia
## de momento: ahí Lumo añade lo que queda por hacer en el Bosque (v1.0).
func outro_of(quest: QuestData) -> Array[DialogueLine]:
	if quest.id != ChapterFinale.LAST_QUEST:
		return quest.outro
	var lines: Array[DialogueLine] = quest.outro.duplicate()
	var reminder := ChapterFinale.forest_reminder(story, player.progression)
	if reminder != "":
		lines.append(DialogueLine.make(StorySpeakers.LUMO, reminder))
	return lines


## Lo que un paso cambia en el mundo (que aparezca el jefe, se encienda el portal…).
## `fresh`: el paso acaba de empezar (no es una partida que se retoma).
func _apply_step(quest: QuestData, step: int, fresh: bool = true) -> void:
	var objective := quest.objective(step)
	if objective == null:
		return
	# (En la región los jefes despiertan al entrar en su sala: RegionDirector.)
	if objective.type == QuestObjective.Type.DEFEAT_BOSS and BOSS_SCENES.has(objective.target) and region == null and not RegionOne.is_location(location):
		# Cuando acabe la conversación, para no pelear con el juego en pausa.
		get_tree().create_timer(BOSS_DELAY).timeout.connect(func() -> void:
			# Prólogo (v1.0.1): antes se cuenta lo que haya pendiente (la primera pieza, el
			# primer nivel); si no, quedaba para después del jefe.
			await _after_lessons()
			if is_inside_tree() and story.current_objective(quest) == objective:
				spawn_boss(objective.target))
	if objective.type == QuestObjective.Type.REACH and objective.target == &"portal" and arena is ClearingBuilder:
		spawner.paused = true
		# Si la primera luz aún vuela, el portal se enciende al final de la secuencia.
		if not _restoring:
			(arena as ClearingBuilder).light_portal(fresh)


## Forja abierta o no, y el marcador del minimapa como objetivo cuando toca hablar con Bram.
func _refresh_world() -> void:
	if arena.portal_altar:
		_refresh_portal_altar()
	if arena.forge == null:
		return
	arena.forge.enabled = story.is_unlocked(StoryFeatures.FORGE)
	var talk := false
	for quest in story.active_quests():
		var objective := story.current_objective(quest)
		if objective and objective.type == QuestObjective.Type.TALK and objective.target == &"forge":
			talk = true
	if arena.bram_model:
		arena.bram_model.set_mark(talk)
	for child in arena.forge.get_children():
		if child is MinimapMarker:
			child.kind = MinimapMarker.Kind.OBJECTIVE if talk else MinimapMarker.Kind.NPC
			child.pin_to_edge = talk


## v0.80.0: Bram y Malva te dicen algo al acercarte y avisan con un «+» si puedes mejorar.
func _setup_shopkeepers() -> void:
	var keepers := [
		[arena.bram_model, func(p: CharacterProgression) -> String: return NpcBark.bram_line(p, story), func(p: CharacterProgression) -> bool: return story.is_unlocked(StoryFeatures.FORGE) and NpcBark.forge_ready(p)],
		[arena.apothecary_model, func(p: CharacterProgression) -> String: return NpcBark.malva_line(p, story), func(p: CharacterProgression) -> bool: return NpcBark.apothecary_ready(p)],
	]
	for keeper: Array in keepers:
		if keeper[0] == null:
			continue
		var bark := NpcBark.new()
		bark.name = "Bark"
		bark.model = keeper[0]
		bark.player = player
		bark.line_for = keeper[1]
		bark.hint_for = keeper[2]
		arena.add_child(bark)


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
	# Que se vea antes la muerte del Guardián.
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
	var start := Ground.on(from, 1.6)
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
	_fade_and_reload("Llegando a la Plaza del Corazón")


# --- Capítulo 1: el Bosque Esmeralda --------------------------------------------------

## Viaja a otro lugar: fundido, se guarda dónde está y se vuelve a construir la escena.
## `title`: lo que dice la cortina de carga (por defecto, según adónde se va).
func travel(place: String, title: String = "") -> void:
	if _leaving or in_prologue:
		return
	var from := location
	story.set_location(place)
	_fade_and_reload(title if title != "" else travel_title(from, place))


## Lo que dice la cortina de carga al ir de `from` a `place` (v0.64.0).
static func travel_title(from: String, place: String) -> String:
	match place:
		StoryProgress.PLAZA:
			return "Volviendo a la Plaza del Corazón"
		RegionOne.FOREST:
			if from == RegionOne.CAVE:
				return "Saliendo de la cueva"
			if from == RegionOne.TEMPLE:
				return "Saliendo del templo"
			if from == RegionOne.LAIR:
				return "Saliendo de la Hondonada"
			if from == RegionOne.GROTTO:
				return "Saliendo de la gruta"
			if from == RegionOne.DAWN:
				return "Subiendo a la aldea"
			if from == RegionOne.MILL:
				return "Subiendo al molino"
			if from == RegionOne.BARROW:
				return "Saliendo a la Cresta"
			return "Entrando en el Bosque Esmeralda"
		RegionOne.CAVE:
			return "Recorriendo la cueva" if from == RegionOne.CAVE else "Entrando en la cueva"
		RegionOne.TEMPLE:
			return "Recorriendo el templo" if from == RegionOne.TEMPLE else "Entrando en el templo"
		RegionOne.LAIR:
			return "Bajando a la Hondonada del Draco"
		RegionOne.GROTTO:
			return "Cruzando la cascada"
		RegionOne.DAWN:
			return "Bajando a la Cámara del Alba"
		RegionOne.MILL:
			return "Bajando al Molino hundido"
		RegionOne.BARROW:
			return "Bajando al Túmulo de ceniza"
		RegionOne.TIDE:
			return "Entrando en la Torre de la Marea"
		WorldRegions.DUNES_LOCATION:
			return "Cruzando a las Dunas Doradas"
	return "Viajando"


# --- Viaje entre regiones (fase D) -------------------------------------------------------

## Altar de portales de la Plaza: cada pilar con el cristal de su región; el arco se
## enciende en cuanto hay una región abierta. Objetivo del minimapa si toca cruzar.
func _refresh_portal_altar() -> void:
	var altar: PortalAltar = arena.portal_altar
	altar.refresh(story, _world_ready)
	var going := false
	for quest in story.active_quests():
		var objective := story.current_objective(quest)
		if objective and objective.type == QuestObjective.Type.REACH and WorldRegions.DATA.has(objective.target):
			going = true
	altar.set_objective(going)


## Mapa del mundo para elegir región (altar de la Plaza y altar de la aldea).
func open_world_travel() -> void:
	var here := WorldRegions.region_of(location)
	var panel := hud.open_world_travel(story, here)
	if panel == null:
		return
	var choice: StringName = await panel.chosen
	if not is_inside_tree() or choice == &"":
		return
	travel_to_region(choice)


## Cruza a una región abierta y construida (a su llegada).
func travel_to_region(id: StringName) -> bool:
	if not WorldRegions.can_travel(story, id):
		return false
	var place := WorldRegions.arrival(id)
	if place == "" or place == location:
		return false
	travel(place)
	return true


# --- Dunas Doradas: la llegada (fase D) ---------------------------------------------------

## Lo poco que hay en las Dunas de momento: el portal de vuelta y la caravanera.
func _setup_dunes(dunes: DunesBuilder) -> void:
	# Huellas del héroe en la arena (v0.68.0).
	add_child(Footprints.follow(player))
	dunes.exit_portal.interactable.interacted.connect(func(_who: Player) -> void: travel(StoryProgress.PLAZA))
	dunes.exit_portal.light(false)
	dunes.caravan.interacted.connect(func(_who: Player) -> void:
		if not story.notify(QuestObjective.Type.TALK, DunesBuilder.CARAVAN_NPC) and story.is_done(&"r2_arrival"):
			hud.play_dialogue([DialogueLine.make(StorySpeakers.TAMSA, DunesBuilder.WAITING_LINE)] as Array[DialogueLine]))
	story.changed.connect(func() -> void: dunes.set_npc_mark(_talk_pending(DunesBuilder.CARAVAN_NPC)))
	dunes.set_npc_mark(_talk_pending(DunesBuilder.CARAVAN_NPC))


## Alguna misión pide ahora hablar con `npc`.
func _talk_pending(npc: StringName) -> bool:
	for quest in story.active_quests():
		var objective := story.current_objective(quest)
		if objective and objective.type == QuestObjective.Type.TALK and objective.target == npc:
			return true
	return false


## Cortina de carga con `title` y se vuelve a construir la escena (cambio de lugar).
## Antes fundía a un color liso y se quedaba así mientras cargaba (v0.64.0).
func _fade_and_reload(title: String) -> void:
	if _leaving:
		return
	_leaving = true
	if hud.dialogue.is_talking():
		await hud.dialogue.finished
	# La cortina sigue aunque algo pause el juego (antes un diálogo que pausaba a la vez
	# dejaba la pantalla congelada) y sobrevive a la recarga: la quita la escena nueva.
	await get_tree().create_timer(0.25, true, false, true).timeout
	await SceneTransition.cover(get_tree(), title)
	_store_vitals()
	GameSession.save_now()
	get_tree().paused = false
	get_tree().reload_current_scene()


## Botín al momento (sin recoger del suelo): oro, materiales y, a veces, una pieza.
func _give_loot(enemy: Enemy) -> void:
	# Los dracos guardianes (v0.82.0) sólo dan su recompensa semanal (DragonLair).
	if WeeklyBoss.is_dragon(enemy.data.id):
		return
	var progression := player.progression
	var drop := LootRoll.roll(enemy.data.loot, enemy.data.rank, progression.profile.level, _loot_rng, WorldRegions.world_level(story))
	var kept := progression.collect_loot(drop)
	if drop and not drop.gear.is_empty():
		PerfMonitor.mark(&"botín")
	hud.show_loot(drop, kept)
	# v0.67.0: el oro salta del enemigo y vuela al héroe.
	if drop and drop.gold > 0:
		CombatFX.coin_burst(enemy.global_position, player, clampi(drop.gold / 2, 3, 8))


## Nombre del lugar para el registro de partida: «Bosque», «Templo · piso 2»…
func _zone_label() -> String:
	if in_prologue:
		return "Prólogo (claro)"
	match location:
		StoryProgress.PLAZA: return "Plaza"
		RegionOne.FOREST: return "Bosque"
		RegionOne.CAVE: return "Cueva · Raíces hondas" if int($Arena.get("cave_floor")) == 1 else "Cueva"
		RegionOne.TEMPLE: return "Templo · piso %d" % int($Arena.get("temple_floor"))
		RegionOne.LAIR: return "Hondonada del Draco"
		RegionOne.GROTTO: return "Gruta de la cascada"
		RegionOne.DAWN: return "Cámara del Alba"
		RegionOne.MILL: return "Molino hundido"
		RegionOne.BARROW: return "Túmulo de ceniza"
		RegionOne.TIDE: return "Torre de la Marea"
		WorldRegions.DUNES_LOCATION: return "Dunas"
	return location


# --- Vida y maná entre escenas (v0.62.0) --------------------------------------------

## Vida y maná (fracciones) al cambiar de lugar o cerrar la app. Antes cada escena
## empezaba con todo lleno, y bastaba con cruzar una puerta para curarse. Se llenan al
## descansar en una hoguera, al volver a la Plaza (la base), al subir de nivel y al
## reaparecer tras morir.
const VITALS_FLAG := "hero_vitals"


func _store_vitals() -> void:
	if story == null or practice or in_prologue or player == null or not is_instance_valid(player) or player.health.is_dead:
		return
	if location == StoryProgress.PLAZA:
		story.set_flag(VITALS_FLAG, null)
		return
	story.set_flag(VITALS_FLAG, [player.health.current / float(player.health.max_health), player.energy / player.get_max_energy()])


func _restore_vitals() -> void:
	var saved: Variant = story.flag(VITALS_FLAG)
	if location == StoryProgress.PLAZA or in_prologue or not saved is Array or (saved as Array).size() < 2:
		story.set_flag(VITALS_FLAG, null)
		return
	var hp := clampf(float(saved[0]), 0.0, 1.0)
	player.health.current = maxi(1, ceili(player.health.max_health * hp))
	player.health.health_changed.emit(player.health.current, player.health.max_health)
	player.energy = player.get_max_energy() * clampf(float(saved[1]), 0.0, 1.0)
	player.energy_changed.emit(player.energy, player.get_max_energy())


## Al morir: se cobra la penalización de la incursión y se prepara la pantalla.
func _on_player_died() -> void:
	if region and location != RegionOne.TIDE:
		ChapterFinale.count(story, ChapterFinale.DEATHS)
	if story:
		story.set_flag(VITALS_FLAG, null)
	if practice or in_prologue:
		hud.set_death_info("", "Reintentar")
		return
	if location == RegionOne.TIDE:
		# En la torre caer no cuesta nada: la tarjeta de resultado la pone TidePlay.
		return
	var lost := RaidLedger.apply_death(story, player.progression.wallet)
	var lost_text := RaidLedger.describe(lost)
	var note := "Pierdes %s de esta incursión." % lost_text if lost_text != "" else "No pierdes nada de esta incursión."
	var back := "Volver a la Plaza"
	if WorldRegions.is_location(location):
		back = "Volver a la entrada"
	elif RegionDirector.respawn_waypoint(story) != &"":
		back = "Volver a la fogata"
	hud.set_death_info(note, back)
	GameSession.save_now()


## Salir de la Torre de la Marea (v1.4) tras una subida: a la Plaza o, con `again`, otra vez
## al pie de la torre. Con la vida y el maná llenos, también si se había caído.
func leave_tide(again: bool) -> void:
	if _leaving:
		return
	_leaving = true
	Engine.time_scale = 1.0
	story.set_flag(VITALS_FLAG, null)
	if not again:
		story.set_location(StoryProgress.PLAZA)
	GameSession.save_now()
	await SceneTransition.cover(get_tree(), "Volviendo al pie de la torre" if again else "Volviendo a la Plaza del Corazón")
	get_tree().paused = false
	get_tree().reload_current_scene()


## Portal de la Torre de la Marea en la Plaza: encendido al terminar el capítulo del Bosque.
const TIDE_GATE := Vector3(-8.6, 0.0, 6.2)
var tide_gate: PortalArch


func _setup_tide_gate() -> void:
	tide_gate = PortalArch.new()
	tide_gate.name = "TideGate"
	arena.add_child(tide_gate)
	tide_gate.global_position = TIDE_GATE
	tide_gate.rotation.y = PI * 0.25
	tide_gate.setup("Entrar en la torre", TidePlay.COLOR)
	arena._sign(TIDE_GATE + Vector3(0, 4.0, 0), "Torre de la Marea", TidePlay.COLOR)
	arena.obstacles.append({"position": TIDE_GATE, "radius": 1.2})
	var open := TideTower.unlocked(story)
	if open:
		tide_gate.light(false)
		var best := TideTower.best_floor(story)
		if best > 0:
			tide_gate.interactable.prompt = "Entrar (%s)" % TideTower.describe(best, TideTower.best_time(story))
	else:
		tide_gate.interactable.prompt = "Portal dormido"
	tide_gate.interactable.interacted.connect(func(_who: Player) -> void:
		if TideTower.unlocked(story):
			travel(RegionOne.TIDE)
		else:
			hud.show_toast("La Marea duerme: devuelve antes el color al Bosque", TidePlay.COLOR, 2.6))


## Reaparecer: el prólogo y la Plaza se recargan; si no, la última fogata de la región
## (usada o descubierta) o, sin ninguna, la Plaza (lo que cierra la incursión).
func _restart() -> void:
	# La cortina tarda un momento: un segundo toque no reinicia dos veces.
	if _leaving:
		return
	_leaving = true
	Engine.time_scale = 1.0
	# Se reaparece con la vida y el maná llenos.
	if story:
		story.set_flag(VITALS_FLAG, null)
	if not practice and not in_prologue and WorldRegions.is_location(location):
		# Regiones nuevas sin fogatas todavía: se reaparece en su entrada.
		GameSession.save_now()
	elif not practice and not in_prologue:
		var waypoint := RegionDirector.respawn_waypoint(story)
		if waypoint != &"":
			story.set_location(RegionDirector.prepare_waypoint(story, waypoint))
		else:
			story.set_location(StoryProgress.PLAZA)
		GameSession.save_now()
	var title := "Volviendo a la fogata"
	if WorldRegions.is_location(location):
		title = "Volviendo a la entrada"
	if in_prologue or practice:
		title = "Reapareciendo"
	elif story and story.location() == StoryProgress.PLAZA:
		title = "Volviendo a la Plaza del Corazón"
	await SceneTransition.cover(get_tree(), title)
	get_tree().reload_current_scene()
