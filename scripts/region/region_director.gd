class_name RegionDirector
extends Node
## Lógica de la región 1 en juego (docs/REGION1.md). main.gd lo crea en el exterior, la
## cueva y el templo y le pasa la escena; aquí se conecta lo que construyen
## ForestBuilder / CaveBuilder / TempleBuilder con la historia, los puzzles, el botín y
## el HUD. Todo lo que se guarda va por RegionState (banderas de la historia).
##
## Decisiones (prompt 4):
## - Fogatas: se descubren solas al pasar a menos de RegionOne.DISCOVER_RADIUS; usarlas
##   abre el panel de viaje (descansar o ir a otra descubierta; el altar de la aldea
##   también lleva a la Plaza). Traslado sólo entre puntos descubiertos.
## - Sin aparición constante de enemigos: campamentos fijos que vuelven al descansar.
##   Los únicos extra son los de la historia (alimañas del nido, apagados de los focos
##   de Penumbra) y los dos jefes, que despiertan al entrar en su sala.
## - Puzzles sin objetos concretos: farol (antorchas), empujar o rodar (bloques), girar
##   (discos, palancas). Su estado parcial no se guarda: al volver se empieza de nuevo.
## - Waypoint en pantalla sólo en el exterior (en interiores se oculta, decisión del prompt).

const VERMIN_MEMBERS: Array[StringName] = [&"beetle", &"wolf", &"beetle"]
const THORN_DAMAGE := 6
const THORN_PUSH := 7.0
const PUSH_HOLD := 0.35
const ZONE_POLL := 0.25
const ACHIEVEMENT_COLOR := Color(1.0, 0.86, 0.45)
const WAYPOINT_HIDE := 4.0

## Veces que se ha hablado con Rama sin misión (alterna sus frases tras el capítulo).
var _rama_idle := 0
var main: Node
var arena: ArenaBuilder
var player: Player
var hud: Hud
var spawner: EnemySpawner
var story: StoryProgress
var state: RegionState
var place: String = RegionOne.FOREST
var temple_floor := 0
## Piso de este lugar (el del templo, o el de la cueva: 1 = las Raíces hondas).
var floor_here := 0
## Niebla del mapa de este lugar (v0.80.0; null fuera del bosque, la cueva y el templo).
var fog: MapFog
var _fog_poll := 0.0

var torch_puzzle := RegionPuzzles.TorchPuzzle.new()
var block_puzzle := RegionPuzzles.BlockPuzzle.new()
var beam_puzzle := RegionPuzzles.BeamPuzzle.new()
var sluice_puzzle := RegionPuzzles.SluicePuzzle.new()

var _shards: Dictionary = {}
var _seeds: Dictionary = {}
var _chests: Dictionary = {}
var _corruption: Dictionary = {}
var _vermin: Array[Enemy] = []
var _vermin_placed := false
var _thorn_cooldown := 0.0
var _push_time := 0.0
var _push_key := Vector3i(-1, 0, 0)
var _push_cooldown := 0.0
var _heavy_hint := false
var _zone_poll := 0.0
var _climbing := false
var _at_base := false
## Atajos, destellos, setas de luz y las secundarias de la v0.54.0.
var extras: ForestExtras
## Llaves, puertas, salas de reto y mapa del templo (v0.55.0).
var temple_rooms: TempleRooms
## v1.1: la savia del templo (TempleSapPlay).
var sap_play: TempleSapPlay
## El Cántaro de savia (v0.56.0): su botón, regar semilleros y atar enemigos.
var sap_jug: SapJug
## Las Raíces hondas (v0.59.0): sala de reto y corazón de raíz (sólo en ese piso).
var depths: CaveDepths
## Secundarias de la v0.60.0 en el exterior (canal, miradores y Prueba de la Penumbra).
var side_quests: SideQuests
var shard_trials: ShardTrials
var shrines: Shrines
var mill_play: MillPlay
var tide_play: TidePlay
var barrow_play: BarrowPlay
## v0.82.0: el Draco semanal (la boca de la Hondonada, la misión y el combate).
var dragon_lair: DragonLair


func _exit_tree() -> void:
	if MechanicTips.story == story:
		MechanicTips.story = null
		MechanicTips.hud = null


## Lo llama main.gd en _ready, con la historia ya puesta y antes de conectarla.
func setup(main_node: Node) -> void:
	main = main_node
	arena = main.arena
	player = main.player
	hud = main.hud
	spawner = main.spawner
	story = main.story
	state = RegionState.new(story)
	MechanicTips.story = story
	MechanicTips.hud = hud
	place = main.location
	temple_floor = state.temple_floor() if place == RegionOne.TEMPLE else 0
	floor_here = state.floor_in(place)
	extras = ForestExtras.new(self)
	dragon_lair = DragonLair.new(self)
	_restore_puzzles()
	match place:
		RegionOne.FOREST:
			_setup_forest()
			dragon_lair.setup_forest()
		RegionOne.CAVE:
			_setup_cave()
		RegionOne.TEMPLE:
			_setup_temple()
		RegionOne.LAIR:
			dragon_lair.setup_lair()
		RegionOne.GROTTO:
			_setup_grotto()
		RegionOne.DAWN:
			_setup_dawn()
	sap_jug = SapJug.new(self)
	sap_jug.setup()
	mill_play = MillPlay.new(self)
	mill_play.setup()
	tide_play = TidePlay.new(self)
	tide_play.setup()
	barrow_play = BarrowPlay.new(self)
	barrow_play.setup()
	if place == RegionOne.TEMPLE:
		var temple := arena as TempleBuilder
		for id: StringName in temple.doors:
			var door: TempleDoor = temple.doors[id]
			if door.kind in TempleLayout.SAP_KINDS and state.is_temple_door_open(id):
				door.open(false)
				if door.climb:
					door.climb.interacted.connect(func(_who: Player) -> void: climb_root(door))
	_connect_campfires()
	_start_ambience()
	_place_shards()
	shard_trials = ShardTrials.new(self)
	shard_trials.setup()
	shrines = Shrines.new(self)
	shrines.setup()
	_refresh_chests(false)
	story.quest_started.connect(_on_quest_started)
	story.changed.connect(refresh)
	_setup_fog()
	refresh()
	if place == RegionOne.FOREST and story.is_done(&"r1_heart") and not ChapterFinale.seen(story):
		_resume_finale.call_deferred()


## El cierre del capítulo quedó a medias (se cerró el juego durante la celebración):
## se repite al volver al bosque, cuando ya ha terminado de cargar.
func _resume_finale() -> void:
	await get_tree().create_timer(1.5, false).timeout
	if is_inside_tree():
		ChapterFinale.run(self)


## Dónde aparece el héroe en esta carga (fogata, puerta, escalera o el inicio).
func arrival_point() -> Vector3:
	var spot := state.take_arrival()
	if RegionOne.WAYPOINTS.has(StringName(spot)) and RegionOne.waypoint_location(StringName(spot)) == place:
		return RegionOne.waypoint_position(StringName(spot)) + Vector3(1.6, 0, 1.6)
	match spot:
		"door:cave":
			return RegionOne.CAVE_DOOR + Vector3(2.6, 0, 0.8)
		"door:temple":
			return RegionOne.TEMPLE_DOOR + Vector3(0.8, 0, 1.6)
		"door:lair":
			return RegionOne.LAIR_DOOR + Vector3(0.6, 0, 3.2)
		"door:grotto":
			return RegionOne.GROTTO_DOOR + Vector3(0.0, 0, 1.2)
		"door:dawn":
			return RegionOne.DAWN_DOOR + Vector3(1.4, 0, 2.2)
		"door:barrow":
			return RegionOne.BARROW_DOOR + Vector3(0.4, 0, 2.6)
		"door:mill":
			return RegionOne.MILL_DOOR + Vector3(0.3, 0, 1.8)
		"stairs":
			return RegionOne.TEMPLE_STAIRS + Vector3(2.4, 0, 2.4)
		"sima":
			if floor_here == 1:
				return RegionOne.CAVE_DEPTHS_UP + Vector3(-1.8, 0, -1.8)
			return SapSpots.SPOTS[&"sd_sink"]["gate"] + Vector3(2.4, 0, 2.2)
	return arena.player_start()


## Fogata donde reaparecer tras morir (la última usada o descubierta; &"" = ninguna).
static func respawn_waypoint(progress: StoryProgress) -> StringName:
	var id := StringName(str(progress.flag("r1_last_wp", "")))
	return id if RegionOne.WAYPOINTS.has(id) and RegionState.new(progress).is_discovered(id) else &""


## Prepara la próxima carga en una fogata (viaje o reaparición). Devuelve el lugar.
static func prepare_waypoint(progress: StoryProgress, id: StringName) -> String:
	var region := RegionState.new(progress)
	region.set_arrival(String(id))
	var where := RegionOne.waypoint_location(id)
	if where == RegionOne.TEMPLE:
		region.set_temple_floor(RegionOne.waypoint_floor(id))
	elif where == RegionOne.CAVE:
		region.set_cave_floor(0)
	return where


# --- Montaje ------------------------------------------------------------------------

func _restore_puzzles() -> void:
	if state.is_solved(&"torches"):
		torch_puzzle.solved = true
	if state.is_solved(&"blocks"):
		for i in block_puzzle.blocks.size():
			block_puzzle.blocks[i] = RegionPuzzles.BlockPuzzle.PLATES[i]
	if state.is_solved(&"beam"):
		beam_puzzle.turns = RegionPuzzles.BeamPuzzle.SOLUTION.duplicate()
	if state.is_solved(&"sluice"):
		for i in sluice_puzzle.open.size():
			sluice_puzzle.open[i] = true


func _setup_forest() -> void:
	var forest := arena as ForestBuilder
	forest.exit_portal.interactable.interacted.connect(func(_who: Player) -> void: main.travel(StoryProgress.PLAZA))
	forest.rama.interacted.connect(_on_rama_talk)
	forest.sefi.interacted.connect(_on_sefi_talk)
	for id: StringName in forest.villagers:
		(forest.villagers[id] as Interactable).interacted.connect(_on_villager_talk.bind(id))
	forest.set_stone.interacted.connect(func(_who: Player) -> void: hud.open_character_sheet(CharacterSheet.Tab.SETS))
	forest.cave_door.interactable.interacted.connect(func(_who: Player) -> void:
		state.set_cave_floor(0)
		_go(RegionOne.CAVE, ""))
	forest.grotto_door.interactable.interacted.connect(func(_who: Player) -> void: _go(RegionOne.GROTTO, ""))
	_setup_mirror()
	forest.temple_door.interactable.interacted.connect(func(_who: Player) -> void:
		state.set_temple_floor(1)
		_go(RegionOne.TEMPLE, ""))
	forest.seal_interactable.interacted.connect(_on_temple_seal)
	for i in forest.figs.size():
		if state.is_fig_restored(i):
			forest.restore_fig(i, false)
		forest.figs[i].interactable.interacted.connect(_on_fig.bind(i))
	forest.rama_model.set_vigor(_rama_vigor(), false)
	if _temple_open():
		forest.open_temple(false)
	forest.show_sluice(sluice_puzzle, false)
	if sluice_puzzle.is_solved():
		forest.open_hollow(false)
	for i in forest.levers.size():
		forest.levers[i].interacted.connect(_on_lever.bind(i))
	for i in RegionOne.CORRUPTION.size():
		if state.is_corruption_cleansed(i):
			continue
		var node := CorruptionNode.new()
		node.index = i
		arena.add_child(node)
		node.global_position = RegionOne.CORRUPTION[i]
		node.cleansed.connect(_on_cleansed)
		_corruption[i] = node
	if story.is_done(&"r1_heart"):
		forest.restore_forest(false)
	extras.setup()
	side_quests = SideQuests.new(self)
	side_quests.setup()


## La gruta de la cascada (v1.0): salir al bosque y la estela de Ondra (opcional).
# --- El Espejo del Alba (v1.2, DawnMirror) -----------------------------------------------

var mirror_frame: MirrorFrame
var dawn_hatch: Node3D


func _setup_mirror() -> void:
	mirror_frame = MirrorFrame.new()
	arena.add_child(mirror_frame)
	mirror_frame.global_position = RegionOne.MIRROR_FRAME
	mirror_frame.rotation.y = RegionOne.MIRROR_FRAME_YAW
	mirror_frame.show_count(state.mirror_placed())
	mirror_frame.interactable.interacted.connect(func(_who: Player) -> void: _on_mirror_frame())
	dawn_hatch = MirrorFrame.make_hatch()
	arena.add_child(dawn_hatch)
	dawn_hatch.global_position = RegionOne.DAWN_DOOR
	dawn_hatch.rotation.y = RegionOne.MIRROR_FRAME_YAW
	(dawn_hatch.get_node("Enter") as Interactable).interacted.connect(func(_who: Player) -> void: _go(RegionOne.DAWN, ""))
	_show_hatch(state.mirror_whole())


func _show_hatch(on: bool) -> void:
	dawn_hatch.visible = on
	(dawn_hatch.get_node("Enter") as Interactable).enabled = on


## Encaja las esquirlas que se llevan encima y da los premios de 4, 8 y 12.
func _on_mirror_frame() -> void:
	var before := state.mirror_placed()
	var added := state.place_shards()
	var lumo := func(line: String) -> void: hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, line))
	if added == 0:
		if before == 0:
			lumo.call(DawnMirror.FRAME_EMPTY)
		elif state.mirror_whole():
			lumo.call(DawnMirror.FRAME_WHOLE)
		else:
			lumo.call(DawnMirror.FRAME_WAIT % before)
		return
	var now := state.mirror_placed()
	mirror_frame.show_count(now, true)
	hud.show_toast("Encajas %d %s: %d / %d" % [added, "esquirla" if added == 1 else "esquirlas", now, RegionOne.SHARDS.size()], RegionPickup.SHARD_COLOR, 2.4)
	for tier in DawnMirror.tiers_reached(before, now):
		_claim(DawnMirror.TIERS[tier])
		match tier:
			4:
				hud.show_toast("Cuatro esquirlas: +5 % de vida máxima", ACHIEVEMENT_COLOR, 3.0)
			8:
				hud.show_toast("Ocho esquirlas: +5 % de vida máxima.\nUn cofre épico aparece junto al marco.", ACHIEVEMENT_COLOR, 3.4)
			12:
				_show_hatch(true)
				hud.banner.show_ribbon("EL ESPEJO DEL ALBA", "Algo se abre junto al marco", Color(1.0, 0.85, 0.6), 2.8)
				lumo.call("¡Está entero! Y mira… el suelo se ha abierto ahí al lado. Hay peldaños que bajan.")
	player.progression.refresh_region_bonus()
	_refresh_chests(true)
	GameSession.save_now()


func _setup_dawn() -> void:
	var chamber := arena as DawnBuilder
	chamber.exit_door.interactable.interacted.connect(func(_who: Player) -> void: _go(RegionOne.FOREST, "door:dawn"))
	chamber.mirror.interacted.connect(func(_who: Player) -> void:
		var lines: Array[DialogueLine] = []
		if story.flag("r1_dawn_scene", false):
			lines.append(DialogueLine.make(StorySpeakers.LUMO, "El bosque al amanecer… Podría quedarme mirándolo todo el día."))
		else:
			story.set_flag("r1_dawn_scene", true)
			for entry: Array in DawnMirror.CHAMBER_SCENE:
				lines.append(DialogueLine.make(entry[0], entry[1]))
			GameSession.save_now()
		hud.dialogue.play(lines))


func _setup_grotto() -> void:
	var grotto := arena as GrottoBuilder
	grotto.exit_door.interactable.interacted.connect(func(_who: Player) -> void: _go(RegionOne.FOREST, "door:grotto"))
	grotto.inscription.interacted.connect(func(_who: Player) -> void:
		var lines: Array[DialogueLine] = [
			DialogueLine.make(StorySpeakers.LUMO, "Olas talladas alrededor de una gota… Es la marca de Ondra, la guardiana del agua."),
			DialogueLine.make(StorySpeakers.LUMO, "Dicen que escuchaba la cascada para saber si el bosque estaba bien."),
		]
		hud.dialogue.play(lines))


func _setup_cave() -> void:
	var cave := arena as CaveBuilder
	if floor_here == 1:
		cave.climb_up.interacted.connect(func(_who: Player) -> void: ascend_depths())
		depths = CaveDepths.new(self)
		depths.setup()
		return
	cave.exit_door.interactable.interacted.connect(func(_who: Player) -> void: _go(RegionOne.FOREST, "door:cave"))
	cave.climb_up.interacted.connect(func(_who: Player) -> void: _climb(true, "Trepas por las raíces hasta la galería alta"))
	cave.climb_down.interacted.connect(func(_who: Player) -> void: _climb(false, "Bajas por las raíces"))
	_place_cave_secret()


## El gran secreto (v0.51.0): un destello al fondo de la grieta de la cámara honda. Sin
## marca en el minimapa ni flecha; al examinarlo da sus gemas y aparece el cofre legendario.
func _place_cave_secret() -> void:
	if GemRewards.has_claimed(player.progression, RegionOne.CAVE_SECRET):
		return
	var spot := SecretSpot.new()
	spot.setup(RegionOne.CAVE_SECRET)
	arena.add_child(spot)
	spot.global_position = RegionOne.CHESTS[&"l_secret"][2] + Vector3(0.0, 0.0, -0.6)
	spot.found.connect(func(secret: StringName, gems: int) -> void:
		hud.show_secret(GemRewards.display_name(secret), gems)
		_refresh_chests(true)
		GameSession.save_now())


func _setup_temple() -> void:
	var temple := arena as TempleBuilder
	if temple_floor == 1:
		temple.exit_door.interactable.interacted.connect(func(_who: Player) -> void: _go(RegionOne.FOREST, "door:temple"))
	else:
		temple.exit_door.interactable.interacted.connect(func(_who: Player) -> void:
			state.set_temple_floor(temple_floor - 1)
			_go(RegionOne.TEMPLE, "stairs"))
	if temple.stairs_up:
		temple.stairs_up.interacted.connect(func(_who: Player) -> void:
			state.set_temple_floor(temple_floor + 1)
			_go(RegionOne.TEMPLE, ""))
	match temple_floor:
		1:
			for i in temple.torches.size():
				temple.torches[i].interacted.connect(_on_torch.bind(i))
			temple.show_torches(torch_puzzle)
			if torch_puzzle.solved:
				temple.open_seal(false)
				temple.light_stairs(false)
			temple.set_drained(state.is_drained())
		2:
			temple.reset_lever.interacted.connect(_on_block_reset)
			temple.show_blocks(block_puzzle, false)
			if block_puzzle.is_solved():
				temple.open_seal(false)
			if state.has_key():
				temple.light_stairs(false)
			temple.set_drained(state.is_drained())
			temple.drain_plug.interacted.connect(func(_who: Player) -> void: _pull_drain())
		3:
			for i in temple.discs.size():
				temple.discs[i].interacted.connect(_on_disc.bind(i))
			temple.show_beam(beam_puzzle)
			temple.set_skylight(state.skylight_open())
			temple.skylight_crank.interacted.connect(func(_who: Player) -> void: _turn_crank())
			if beam_puzzle.is_solved():
				temple.open_seal(false)
			temple.crystal.interacted.connect(_on_crystal)
			if story.is_done(&"r1_temple"):
				temple.take_crystal()
	temple_rooms = TempleRooms.new(self)
	temple_rooms.setup()
	sap_play = TempleSapPlay.new(self)
	sap_play.setup()


func _connect_campfires() -> void:
	var fires: Dictionary = arena.get("campfires") if arena.get("campfires") != null else {}
	for id: StringName in fires:
		var fire: RegionCampfire = fires[id]
		if state.is_discovered(id):
			fire.light(false)
		fire.interactable.interacted.connect(_use_campfire.bind(id))


# --- Cada fotograma -----------------------------------------------------------------

func _process(delta: float) -> void:
	ChapterFinale.tick_time(story, delta)
	if side_quests and player:
		side_quests.process(delta)
	if shard_trials:
		shard_trials.process(delta)
	if shrines:
		shrines.process(delta)
	if mill_play:
		mill_play.process(delta)
	if tide_play:
		tide_play.process(delta)
	if barrow_play:
		barrow_play.process(delta)
	if player == null or player.health.is_dead or _climbing:
		return
	_discover_campfires()
	_poll_fog(delta)
	_check_thorns(delta)
	if place == RegionOne.FOREST:
		_check_root()
		_check_encounters(delta)
	sap_jug.process(delta)
	if depths:
		depths.process(delta)
	if place == RegionOne.LAIR:
		dragon_lair.process_lair(delta)
	if place == RegionOne.TEMPLE:
		temple_rooms.process(delta)
		sap_play.process(delta)
		_check_boss_rooms()
		if temple_floor == 2:
			_check_blocks(delta)
	_zone_poll -= delta
	if _zone_poll <= 0.0:
		_zone_poll = ZONE_POLL
		if main and main.has_method(&"refresh_music"):
			main.refresh_music()
		if place == RegionOne.FOREST:
			var at := player.global_position
			if RegionOne.zone_at(at) == &"fig_glade":
				story.notify(QuestObjective.Type.REACH, &"fig_glade")
			extras.poll(at)
			side_quests.poll(at)
			dragon_lair.poll_forest(at)
			var in_village := RegionOne.in_village(at)
			if in_village != _at_base:
				_at_base = in_village
				# Cambio de sets y reinicio de talentos: en la aldea, como en la Plaza.
				player.progression.at_base = in_village


## Niebla: lo pisado y lo que alumbran las fogatas ya encendidas de este lugar.
func _setup_fog() -> void:
	fog = MapFog.of(arena, story, place, floor_here)
	if fog == null:
		return
	var fires: Dictionary = arena.get("campfires") if arena.get("campfires") != null else {}
	for id: StringName in fires:
		if state.is_discovered(id):
			fog.reveal((fires[id] as Node3D).global_position, MapFog.CAMP_REVEAL, story)


func _poll_fog(delta: float) -> void:
	if fog == null:
		return
	_fog_poll -= delta
	if _fog_poll > 0.0:
		return
	_fog_poll = 0.35
	if place == RegionOne.TEMPLE:
		var temple := arena as TempleBuilder
		var state: Dictionary = temple.map_state if temple else {}
		fog.refresh("%d|%s" % [(state.get("seen", {}) as Dictionary).size(), state.get("map", false)])
		return
	fog.reveal(player.global_position, MapFog.REVEAL if place == RegionOne.FOREST else MapFog.INTERIOR_REVEAL, story)


func _discover_campfires() -> void:
	var fires: Dictionary = arena.get("campfires") if arena.get("campfires") != null else {}
	for id: StringName in fires:
		if state.is_discovered(id):
			continue
		var fire: RegionCampfire = fires[id]
		var offset := fire.global_position - player.global_position
		if Vector2(offset.x, offset.z).length() > RegionOne.DISCOVER_RADIUS:
			continue
		state.discover(id)
		story.set_flag("r1_last_wp", String(id))
		fire.light(true)
		if fog:
			fog.reveal(fire.global_position, MapFog.CAMP_REVEAL, story)
		Sfx.play(Sfx.MASTERY_UP)
		hud.show_notice("Fogata descubierta", RegionOne.waypoint_name(id), Color(1.0, 0.7, 0.35), 2.6)
		story.notify(QuestObjective.Type.REACH, &"waypoint")
		if state.discovered().size() == RegionOne.WAYPOINTS.size():
			_claim(&"r1_explorer")
		GameSession.save_now()


## Espinas de Penumbra (zona de habilidad): andando hacen daño y empujan fuera; rodando
## (o con una habilidad de desplazamiento) se cruzan sin tocarlas.
func _check_thorns(delta: float) -> void:
	_thorn_cooldown -= delta
	if _thorn_cooldown > 0.0:
		return
	var zones: Array = arena.get("thorn_zones") if arena.get("thorn_zones") != null else []
	for zone: Dictionary in zones:
		var center: Vector3 = zone["center"]
		var offset := player.global_position - center
		if Vector2(offset.x, offset.z).length() > float(zone["radius"]):
			continue
		if player.dodge.is_active or player.is_phasing():
			return
		var back := center - Vector3(player.velocity.x, 0, player.velocity.z).normalized() * 2.0
		player.receive_hit(THORN_DAMAGE, back, THORN_PUSH)
		_thorn_cooldown = 0.6
		if not story.has_seen("r1_thorns"):
			story.mark_seen("r1_thorns")
			hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "¡Ay, pinchan! Andando no pasamos… pero si cruzas rodando, ni nos rozan."))
		return


# --- Fogatas y viaje -------------------------------------------------------------------

## El altar de la aldea lleva también a la Plaza y, con alguna otra región abierta, al
## mapa del mundo (fase D: altar de portales entre regiones, WorldRegions).
func _use_campfire(_who: Player, id: StringName) -> void:
	var options: Array[Dictionary] = [{"id": &"rest", "text": "Descansar", "detail": "Cura del todo. Los enemigos vuelven."}]
	# Todas las fogatas van al mapa del panel (en su sitio del exterior; las de la cueva y
	# el templo, en su entrada). Las no descubiertas salen como «?» y no se eligen.
	for other: StringName in RegionOne.WAYPOINTS:
		var where := RegionOne.waypoint_location(other)
		var detail := "Exterior del bosque" if where == RegionOne.FOREST else ("Dentro de la cueva" if where == RegionOne.CAVE else "Templo · piso %d" % RegionOne.waypoint_floor(other))
		options.append({"id": other, "text": RegionOne.waypoint_name(other), "detail": detail, "at": waypoint_map_point(other),
			"here": other == id, "locked": other != id and not state.can_travel(id, other)})
	if id == RegionOne.VILLAGE_WAYPOINT:
		options.append({"id": &"plaza", "text": "Plaza del Corazón", "detail": "Volver a la base por el portal", "at": RegionOne.PLAZA_PORTAL})
		if _other_region_open():
			options.append({"id": &"world", "text": "Otras regiones", "detail": "El mapa del mundo", "button": true})
	var title := ("Altar de portales" if id == RegionOne.VILLAGE_WAYPOINT else "Fogata") + " · " + RegionOne.waypoint_name(id)
	var panel := hud.open_travel(title, options)
	if panel == null:
		return
	var choice: StringName = await panel.chosen
	if not is_inside_tree():
		return
	match choice:
		&"":
			return
		&"rest":
			_rest(id)
		&"plaza":
			main.travel(StoryProgress.PLAZA)
		&"world":
			main.open_world_travel()
		_:
			story.set_flag("r1_last_wp", String(choice))
			var where := prepare_waypoint(story, choice)
			main.travel(where, "Viajando a la fogata")


## Hay otra región a la que ya se puede cruzar desde el altar de la aldea.
func _other_region_open() -> bool:
	for id in WorldRegions.ORDER:
		if id != WorldRegions.FOREST and WorldRegions.can_travel(story, id):
			return true
	return false


## Dónde sale una fogata en el mapa de viaje (coordenadas del exterior): las de dentro
## de la cueva y del templo, en su puerta.
static func waypoint_map_point(id: StringName) -> Vector3:
	match RegionOne.waypoint_location(id):
		RegionOne.CAVE:
			return RegionOne.CAVE_DOOR
		RegionOne.TEMPLE:
			return RegionOne.TEMPLE_DOOR
	return RegionOne.waypoint_position(id)


func _rest(id: StringName) -> void:
	player.health.heal(player.get_max_health())
	player.restore_resources()
	spawner.respawn_camps()
	story.set_flag("r1_last_wp", String(id))
	CombatFX.burst(RegionOne.waypoint_position(id) + Vector3(0, 1.0, 0), Color(1.6, 1.0, 0.45), 18, 2.5, 0.1, 0.8, 1.5, 180.0)
	Sfx.play(Sfx.MASTERY_UP)
	hud.show_toast("Descansas junto a la fogata. Los enemigos han vuelto.", ACHIEVEMENT_COLOR, 2.4)
	GameSession.save_now()


## Cambio de lugar dentro de la región (puertas y escaleras).
func _go(where: String, arrival: String) -> void:
	state.set_arrival(arrival)
	main.travel(where)


## Trepar por las raíces (v0.50.4: antes era un fundido a negro). El héroe sigue la
## curva de la raíz central (CaveBuilder.vine_point): sube andando por ella, con un
## balanceo a cada paso, y salta al otro lado. Mientras, no se controla ni choca.
const CLIMB_SPEED := 2.4
const CLIMB_STEP := 0.55


func _climb(up: bool, text: String) -> void:
	if _climbing or player.health.is_dead:
		return
	var ends := CaveBuilder.climb_vine_ends()
	var path: Array[Vector3] = [player.global_position * Vector3(1, 0, 1)]
	var vine: Array[Vector3] = []
	for i in 13:
		vine.append(CaveBuilder.vine_point(ends[0], ends[1], i / 12.0, 1))
	if not up:
		vine.reverse()
	path.append_array(vine)
	path.append(RegionOne.CAVE_CLIMB_HIGH + Vector3(-1.6, 0, 0) if up else RegionOne.CAVE_CLIMB_LOW + Vector3(1.6, 0, 0))
	_climb_along(path, text)


## Bajar por la raíz de la sima de la cámara honda a las Raíces hondas (v0.59.0).
func descend_shaft() -> void:
	if _climbing or player.health.is_dead:
		return
	var hole: Vector3 = SapSpots.SPOTS[&"sd_sink"]["gate"]
	var path: Array[Vector3] = [player.global_position * Vector3(1, 0, 1), hole + Vector3(0.9, 0, 0.9), hole]
	await _climb_along(path, "Bajas por la raíz hacia la oscuridad")
	if player.health.is_dead:
		return
	state.set_cave_floor(1)
	_go(RegionOne.CAVE, "sima")


## Subir por la raíz de las Raíces hondas a la cámara honda.
func ascend_depths() -> void:
	if _climbing or player.health.is_dead or (depths and depths.running):
		return
	state.set_cave_floor(0)
	hud.show_toast("Trepas por la raíz hasta la cámara honda", Color(0.7, 1.0, 0.65), 1.6)
	_go(RegionOne.CAVE, "sima")


## Un semillero de fuera del templo acaba de crecer (SapJug): el mapa y los cofres.
func on_sap_grown(_id: StringName) -> void:
	_refresh_chests(true)


## Trepar por la raíz de un muro derrumbado del templo (Cántaro de savia).
func climb_root(door: TempleDoor) -> void:
	if _climbing or player.health.is_dead:
		return
	var path: Array[Vector3] = [player.global_position * Vector3(1, 0, 1)]
	path.append_array(door.climb_path(player.global_position))
	_climb_along(path, "Trepas por la raíz y saltas al otro lado")


## Recorre `path` (el primero, donde está el héroe) andando por la raíz.
func _climb_along(path: Array[Vector3], text: String) -> void:
	_climbing = true
	var lengths: Array[float] = [0.0]
	for i in range(1, path.size()):
		lengths.append(lengths[i - 1] + path[i - 1].distance_to(path[i]))
	var total: float = lengths[-1]
	player.scripted = true
	player.set_phasing(&"climb", true)
	Sfx.play(Sfx.LEAVES)
	CombatFX.burst(player.global_position + Vector3(0, 1.0, 0), Color(0.5, 0.85, 0.45), 12, 2.4, 0.07, 0.7, -2.5, 160.0)
	var previous := player.global_position
	var walked := 0.0
	var rustle := 0.0
	while walked < total and is_instance_valid(player) and not player.health.is_dead:
		if get_tree().paused:
			await get_tree().process_frame
			continue
		var delta := get_process_delta_time()
		walked = minf(walked + CLIMB_SPEED * delta, total)
		var at := _along(path, lengths, walked)
		# Sobre la raíz (no dentro): el pie va por encima del tronco, y un balanceo por paso.
		var on_vine := clampf(minf(walked - lengths[1], lengths[-2] - walked) / 0.4, 0.0, 1.0)
		at.y += on_vine * (0.22 + absf(sin(walked / CLIMB_STEP * PI)) * 0.07)
		var move := (at - previous) / maxf(delta, 0.001)
		player.global_position = at
		player.velocity = Vector3(move.x, 0, move.z)
		if Vector2(move.x, move.z).length() > 0.1:
			player.facing = Vector3(move.x, 0, move.z).normalized()
		previous = at
		rustle += CLIMB_SPEED * delta
		if rustle > 1.6 and on_vine > 0.5:
			rustle = 0.0
			Sfx.play(Sfx.LEAVES, -6.0)
			CombatFX.burst(at + Vector3(0, 0.3, 0), Color(0.5, 0.85, 0.45), 5, 1.4, 0.06, 0.6, -2.5, 160.0)
		await get_tree().process_frame
	if is_instance_valid(player):
		player.global_position.y = Ground.height_at(player.global_position)
		player.velocity = Vector3.ZERO
		player.scripted = false
		player.set_phasing(&"climb", false)
		CombatFX.burst(player.global_position + Vector3(0, 0.6, 0), Color(0.5, 0.85, 0.45), 8, 2.0, 0.07, 0.6, -2.5, 160.0)
	_climbing = false
	hud.show_toast(text, Color(0.75, 0.9, 0.7), 1.6)


## Sonido ambiente del lugar (Ambience): el bosque suena más vivo según despierta.
var ambience: Ambience


func _start_ambience() -> void:
	ambience = Ambience.new()
	ambience.life_source = func() -> Vector2:
		var alive := place == RegionOne.FOREST and (arena as ForestBuilder).restored
		return Vector2(_rama_vigor(), 1.0 if alive else 0.0)
	add_child(ambience)
	ambience.setup(place, player, RegionOne.WATERFALL if place == RegionOne.FOREST else Vector3.INF)


## El punto a `distance` metros a lo largo de la polilínea.
static func _along(path: Array[Vector3], lengths: Array[float], distance: float) -> Vector3:
	for i in range(1, path.size()):
		if distance <= lengths[i]:
			var span := lengths[i] - lengths[i - 1]
			return path[i - 1].lerp(path[i], (distance - lengths[i - 1]) / span if span > 0.0 else 1.0)
	return path[-1]


func is_climbing() -> bool:
	return _climbing


# --- Historia ------------------------------------------------------------------------

## Lo que depende del estado de la historia (se llama cada vez que cambia).
func refresh() -> void:
	# Al cerrarse la escena, main guarda la vida del héroe en la historia (_store_vitals) y
	# eso avisa de un cambio. Aquí ya no queda nada que refrescar: los cofres están fuera de
	# escena y preguntar dónde estaban daba un error por cofre en cada viaje.
	if not is_inside_tree():
		return
	if sap_jug:
		sap_jug.refresh()
	if place == RegionOne.FOREST:
		var forest := arena as ForestBuilder
		forest.sefi_model.set_mark(story.can_start(story.catalog.find(&"r1_sefi")) or _objective_is(QuestObjective.Type.TALK, &"sefi"))
		for i in forest.figs.size():
			var target := StringName("fig_%d" % i)
			var on := _objective_is(QuestObjective.Type.REACH, target)
			forest.figs[i].interactable.enabled = on
			forest.figs[i].interactable.prompt = "Despertar la higuera" if _fig_quest_waits(i) else "Tocar la higuera"
			_mark(forest.figs[i], _objective_kind(QuestObjective.Type.REACH, target), true)
		var cleansing := _objective_is(QuestObjective.Type.REACH, &"corruption")
		for i: int in _corruption:
			var node: CorruptionNode = _corruption[i]
			if is_instance_valid(node):
				node.interactable.enabled = cleansing
				_mark(node, _objective_kind(QuestObjective.Type.REACH, &"corruption"))
		_mark(forest.rama, _objective_kind(QuestObjective.Type.TALK, &"rama"), true, MinimapMarker.Kind.NPC)
		_mark(forest.sefi, _objective_kind(QuestObjective.Type.TALK, &"sefi"), true, MinimapMarker.Kind.NPC)
		if _temple_open() and not forest.temple_door.lit:
			forest.open_temple(true)
		_mark(forest.temple_door, _objective_kind(QuestObjective.Type.REACH, &"temple"), true, MinimapMarker.Kind.POINT_OF_INTEREST)
		_mark(forest.cave_door, MinimapMarker.Kind.POINT_OF_INTEREST, true)
		# v0.82.0: la Hondonada del Draco, con su estado semanal bajo el icono.
		dragon_lair.refresh_door()
		var lair_open := DragonLair.is_open(story)
		_mark(forest.lair_door, _objective_kind(QuestObjective.Type.REACH, &"dragon_lair") if lair_open else -1, lair_open, MinimapMarker.Kind.DRAGON)
		var lair_marker := _marker_of(forest.lair_door)
		if lair_marker and lair_marker.caption_source.is_null():
			lair_marker.caption_source = func() -> String: return WeeklyBoss.status_text(player.progression, story, WorldRegions.FOREST) if lair_marker.kind == MinimapMarker.Kind.DRAGON else ""
		if _objective_is(QuestObjective.Type.KILL, &"vermin") and not _vermin_placed:
			_place_vermin()
		extras.refresh()
		if side_quests:
			side_quests.refresh()
	_place_seeds()
	_refresh_flames()
	_refresh_chests(true)
	if temple_rooms:
		temple_rooms.refresh_map()


func _on_quest_started(quest: QuestData) -> void:
	if quest.id == &"r1_sefi":
		# Las fogatas descubiertas antes de aceptar también cuentan.
		var found := state.discovered().size()
		if found > 0:
			story.notify(QuestObjective.Type.REACH, &"waypoint", found)
	extras.on_quest_started(quest)
	if side_quests:
		side_quests.on_quest_started(quest)
	dragon_lair.on_quest_started(quest)
	_catch_up()


## Lo ya hecho antes de que la misión pidiera hacerlo (se avisa en orden).
func _catch_up() -> void:
	if story.is_active(&"r1_temple"):
		if place == RegionOne.TEMPLE:
			story.notify(QuestObjective.Type.REACH, &"temple")
		if state.is_solved(&"torches"):
			story.notify(QuestObjective.Type.REACH, &"puzzle_torches")
		if state.is_solved(&"blocks"):
			story.notify(QuestObjective.Type.REACH, &"puzzle_blocks")
		if state.has_key():
			story.notify(QuestObjective.Type.DEFEAT_BOSS, &"slime_king")
		if state.is_solved(&"beam"):
			story.notify(QuestObjective.Type.REACH, &"puzzle_beam")
		if story.flag("r1_stag_down", false):
			story.notify(QuestObjective.Type.DEFEAT_BOSS, &"ash_stag")
	if story.is_active(&"r1_corruption") and story.flag("r1_root_down", false):
		story.notify(QuestObjective.Type.DEFEAT_BOSS, &"withered_root")


## Llegar: «Ve a…» y lo ya hecho. (main.gd lo llama tras la pausa del principio.)
func on_arrived() -> void:
	if place == RegionOne.FOREST:
		story.notify(QuestObjective.Type.REACH, &"forest")
	_catch_up()


func on_quest_completed(quest: QuestData) -> void:
	match quest.id:
		&"r1_seeds":
			_wake_fig(0)
		&"r1_vermin":
			_wake_fig(1)
		&"r1_corruption":
			_wake_fig(2)
		&"r1_seal":
			Sfx.play(Sfx.SEAL_OPEN)
			if place == RegionOne.FOREST:
				(arena as ForestBuilder).open_temple(true)
		&"r1_heart":
			if place == RegionOne.FOREST:
				var forest := arena as ForestBuilder
				forest.restore_forest()
				forest.rama_model.set_vigor(1.0)
				_celebrate_color(true)


## Tras el diálogo de cierre (main.gd): el templo devuelve al héroe a la aldea.
func after_quest_completed(quest: QuestData) -> void:
	if quest.id == &"r1_heart" and place == RegionOne.FOREST:
		ChapterFinale.run(self)
		return
	if quest.id == &"r1_temple" and place == RegionOne.TEMPLE:
		await get_tree().create_timer(2.0, false).timeout
		if is_inside_tree():
			state.discover(RegionOne.VILLAGE_WAYPOINT)
			main.travel(prepare_waypoint(story, RegionOne.VILLAGE_WAYPOINT))


func _wake_fig(index: int) -> void:
	if not state.restore_fig(index):
		return
	if place == RegionOne.FOREST:
		var forest := arena as ForestBuilder
		await RegionScenes.fig_bloom(self, RegionOne.FIGS[index], func() -> void:
			forest.restore_fig(index)
			forest.rama_model.set_vigor(_rama_vigor())
			_celebrate_color(false))
		if not is_inside_tree():
			return
	else:
		Sfx.play(Sfx.LEVEL_UP)
	hud.show_toast("La higuera despierta (%d/3)" % state.figs_restored(), Color(0.6, 1.0, 0.55), 2.8)
	if state.figs_restored() == RegionOne.FIGS.size():
		_claim(&"r1_figs")
	GameSession.save_now()


func _on_fig(_who: Player, index: int) -> void:
	story.notify(QuestObjective.Type.REACH, StringName("fig_%d" % index))
	GameSession.save_now()


## Lo que dice Lumo cuando vuelve el color (por higueras despiertas; la última, el bosque).
const BLOOM_LINES := [
	"¡Mira, mira! El color corre por el suelo como agua.",
	"¡Otra! ¿Lo oyes? Vuelven los pájaros.",
	"¡Las tres despiertas! La Abuela Rama ya respira mejor.",
	"¡Todo el bosque! Nunca lo había visto tan… vivo.",
]


## La vuelta del color, para que se sienta (v0.50.6): un instante a cámara lenta, la
## música baja y suena su acorde, la cámara tiembla un poco, Lumo lo celebra y los
## pájaros se animan. La onda dorada y los pétalos los pone ForestBuilder.
func _celebrate_color(whole_forest: bool) -> void:
	Sfx.play(Sfx.BLOOM_FOREST if whole_forest else Sfx.BLOOM_FIG)
	Sfx.duck_music(-10.0, 3.5 if whole_forest else 2.0)
	CombatFX.hitstop(0.7 if whole_forest else 0.45, 0.35)
	CombatFX.shake(0.3 if whole_forest else 0.2)
	GameSettings.vibrate(GameSettings.Haptic.LEVEL_UP)
	var line: String = BLOOM_LINES[3] if whole_forest else BLOOM_LINES[clampi(state.figs_restored() - 1, 0, 2)]
	hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, line))
	if ambience:
		for i in (4 if whole_forest else 2):
			get_tree().create_timer(1.2 + i * 0.7).timeout.connect(func() -> void:
				if is_instance_valid(ambience):
					ambience.play_accent(&"bird"))


## ¿Está la misión de esa higuera en su último paso («Despierta…»)?
func _fig_quest_waits(index: int) -> bool:
	var quest_id: StringName = [&"r1_seeds", &"r1_vermin", &"r1_corruption"][index]
	return story.is_active(quest_id) and _objective_is(QuestObjective.Type.REACH, StringName("fig_%d" % index))


func _rama_vigor() -> float:
	return 1.0 if story.is_done(&"r1_heart") else state.figs_restored() / 4.0


## El templo se abre con «El sello de raíces» (v0.73.0; antes bastaba con las higueras):
## pide también el mapa de Sefi y encender las tres llamas, repartidas por la región.
func _temple_open() -> bool:
	return story.is_done(&"r1_seal")


func _on_rama_talk(_who: Player) -> void:
	if story.notify(QuestObjective.Type.TALK, &"rama"):
		return
	if extras.on_rama_talk() or side_quests.on_rama_talk():
		return
	var lines := rama_idle_lines(story, state.figs_restored(), state.flames_lit(), _rama_idle)
	_rama_idle += 1
	var said: Array[DialogueLine] = []
	for text: String in lines:
		said.append(DialogueLine.make(StorySpeakers.RAMA, text))
	hud.play_dialogue(said)


## Lo que dice Rama cuando se le habla sin misión que avisar (v1.0: con más de ella misma).
## `turn` cuenta las veces que se le ha hablado, para alternar frases tras el capítulo.
static func rama_idle_lines(story: StoryProgress, figs: int, flames: int, turn: int) -> Array[String]:
	var line := "Tres higueras sagradas sostienen este bosque. Mientras duerman, el gris seguirá avanzando."
	if story.is_done(&"r1_heart"):
		var pool: Array[String] = [
			"Mira cómo brilla todo, pequeño farol. Este bosque te debe la vida.",
			"Los higos de este año saldrán dulces. Guárdame uno cuando vuelvas.",
		]
		if story.is_done(&"r1_dragon"):
			pool.append("¿Sylvaryn sueña gris otra vez? Pobre criatura… sueña por todos nosotros.")
		line = pool[turn % pool.size()]
	elif story.is_done(&"r1_temple"):
		line = "¿Lo has traído? Acércate, que lo sienta entre las raíces."
	elif story.is_done(&"r1_seal"):
		return [
			"¿Te han hablado Ondra, Cendal y Raíz Vieja? Yo era un brote cuando se fueron. Siempre creí que se habían ido contentos.",
			"Fuego, piedra y luz: así se abren las puertas del templo. Lee lo que dejaron en sus muros.",
		]
	elif story.is_active(&"r1_seal"):
		line = "Llevas %d de las tres llamas. Tras el agua, en lo alto de la ceniza y bajo la tierra: ahí duermen." % flames
	elif story.is_done(&"r1_clues") and not story.is_done(&"r1_sefi"):
		line = "Antes del templo, busca a Sefi. Sin su mapa no darías con las llamas de los guardianes."
	elif figs == 1:
		line = "Una despierta… y me he acordado de mi nombre entero. Hacía años que se me escapaba."
	elif figs == 2:
		line = "Dos. Ya oigo a los pájaros del sur. Falta la de la ciénaga, la más vieja. Es mi hermana: tráemela de vuelta."
	elif figs >= 3:
		line = "Ya noto la savia en las tres higueras. Sigue, que el templo escucha."
	return [line]


func _on_sefi_talk(_who: Player) -> void:
	if story.notify(QuestObjective.Type.TALK, &"sefi"):
		return
	if story.start(&"r1_sefi"):
		return
	if extras.on_sefi_talk() or side_quests.on_sefi_talk():
		return
	var line := "Shh, estoy midiendo… Habla con la Abuela Rama, luego hablamos tú y yo."
	if story.is_done(&"r1_sefi"):
		line = _shard_hint()
	elif story.is_active(&"r1_sefi"):
		line = "Cada fogata que enciendas es un punto más en mi mapa. ¡Llevas %d!" % state.discovered().size()
	hud.play_dialogue([DialogueLine.make(StorySpeakers.SEFI, line)] as Array[DialogueLine])


## La sombra de Noctra junto a una llama: una niebla violeta que se levanta y se va.
func _noctra_shadow(at: Vector3) -> void:
	var mist := CPUParticles3D.new()
	mist.name = "NoctraShadow"
	mist.amount = 26
	mist.lifetime = 2.4
	mist.one_shot = true
	mist.explosiveness = 0.35
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	mist.emission_sphere_radius = 0.9
	mist.direction = Vector3.UP
	mist.spread = 25.0
	mist.gravity = Vector3(0, 0.6, 0)
	mist.initial_velocity_min = 0.3
	mist.initial_velocity_max = 0.9
	mist.scale_amount_min = 2.5
	mist.scale_amount_max = 4.5
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	mist.mesh = quad
	var material := ToonMaterials.unshaded(Color(0.35, 0.22, 0.6, 0.55), true).duplicate() as StandardMaterial3D
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	mist.material_override = material
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.25, Color(1, 1, 1, 1.0))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	mist.color_ramp = fade
	arena.add_child(mist)
	mist.global_position = at + Vector3(0.8, 0.6, 0.8)
	mist.emitting = true
	get_tree().create_timer(4.0).timeout.connect(mist.queue_free)


## Vecinos de la aldea (v0.75.0): la siguiente frase de su etapa (RegionVillagers).
var _villager_talks := {}


func _on_villager_talk(_who: Player, id: StringName) -> void:
	var count: int = _villager_talks.get(id, 0)
	_villager_talks[id] = count + 1
	var text := RegionVillagers.line(id, RegionVillagers.stage(story, state), count)
	hud.play_dialogue([DialogueLine.make(id, text)] as Array[DialogueLine])


## Sefi, con el mapa terminado, da pistas de esquirlas que faltan (sin decir dónde exacto).
func _shard_hint() -> String:
	var missing: Array[StringName] = []
	for id: StringName in RegionOne.SHARDS:
		if not state.has_shard(id):
			missing.append(id)
	if missing.is_empty():
		return "¡Las doce esquirlas! Mi mapa ya no tiene secretos… ¿o sí?"
	# v1.2 (DawnMirror): Sefi ya no marca el sitio; lo describe con un acertijo.
	var id := missing[randi() % missing.size()]
	return "Tengo una copla para una de las que te faltan (%d): %s" % [missing.size(), DawnMirror.riddle(id)]


# --- Semillas, alimañas y corrupción ------------------------------------------------

# --- Llamas de los guardianes (v0.73.0) ----------------------------------------------

var _flames: Dictionary = {}


func _refresh_flames() -> void:
	var seeking := _objective_is(QuestObjective.Type.REACH, &"guardian_flame")
	for id: StringName in RegionOne.here(RegionOne.GUARDIAN_FLAMES, place, floor_here):
		var flame: GuardianFlame = _flames.get(id)
		if flame == null:
			flame = GuardianFlame.new()
			flame.name = "GuardianFlame_%s" % id
			flame.setup(id)
			arena.add_child(flame)
			flame.global_position = RegionOne.GUARDIAN_FLAMES[id][2]
			flame.global_position.y = Ground.height_at(flame.global_position)  # v0.85.0: lomas
			flame.interactable.interacted.connect(_on_flame.bind(id))
			_flames[id] = flame
			if state.is_flame_lit(id):
				flame.light(false)
		# v0.85.0: las llamas están desde el principio. Antes de la misión se pueden mirar
		# (Lumo cuenta que están frías y que algo las enciende); con ella, se encienden.
		flame.interactable.enabled = not flame.lit
		flame.interactable.prompt = "Encender la llama" if seeking else "Examinar"
		_mark(flame, -1 if flame.lit else _objective_kind(QuestObjective.Type.REACH, &"guardian_flame"), flame.lit)
	if place == RegionOne.FOREST:
		var forest := arena as ForestBuilder
		forest.seal_interactable.enabled = _objective_is(QuestObjective.Type.REACH, &"temple_seal")


## Lo que dice Lumo de una llama fría antes de saber para qué es (v0.85.0).
const COLD_FLAME_LINES: Array[String] = [
	"Un pebetero de piedra, frío del todo. Tiene grabada una hoja como la del templo.",
	"No prende con nada de lo que llevamos. Alguien de la aldea sabrá qué fuego lo despierta.",
]


func _on_flame(_who: Player, id: StringName) -> void:
	var flame: GuardianFlame = _flames.get(id)
	if flame and not flame.lit and not _objective_is(QuestObjective.Type.REACH, &"guardian_flame"):
		var cold: Array[DialogueLine] = []
		for text in COLD_FLAME_LINES:
			cold.append(DialogueLine.make(StorySpeakers.LUMO, text))
		hud.play_dialogue(cold)
		return
	if flame == null or not state.light_flame(id):
		return
	flame.light(true)
	Sfx.play(Sfx.FLAME_LIGHT)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	hud.show_notice("Llama de los guardianes", "%s · %d / 3" % [RegionOne.GUARDIAN_FLAMES[id][3], state.flames_lit()], Color(0.6, 1.0, 0.65), 3.0)
	var lines: Array[DialogueLine] = [DialogueLine.make(StorySpeakers.LUMO, "¡Hay algo escrito en la piedra… y la llama lo está leyendo en voz alta!")]
	for text: String in RegionOne.FLAME_ECHOES.get(id, []):
		lines.append(DialogueLine.make(StorySpeakers.LUMENARI, text))
	if state.flames_lit() == RegionOne.GUARDIAN_FLAMES.size():
		lines.append(DialogueLine.make(StorySpeakers.LUMO, "¿Algo que no quisieron entender…? Rama los llamaba Lumenari: los que guardaban los cristales. Creo que no nos lo contaron todo."))
		# v0.75.0: Noctra asoma por primera vez (STORY.md §4): no amenaza, observa.
		lines.append(DialogueLine.make(StorySpeakers.NOCTRA, "Tres llamas… Hacía mucho que nadie las despertaba."))
		lines.append(DialogueLine.make(StorySpeakers.NOCTRA, "Entra en su templo, pequeña luz. Lee lo que callaron. Después, hablaremos."))
		lines.append(DialogueLine.make(StorySpeakers.LUMO, "Esa voz otra vez… y ahora venía de la sombra de la llama. ¡No me gusta nada!"))
		_noctra_shadow(flame.global_position)
	hud.play_dialogue(lines)
	story.notify(QuestObjective.Type.REACH, &"guardian_flame")
	GameSession.save_now()


func _on_temple_seal(_who: Player) -> void:
	if story.notify(QuestObjective.Type.REACH, &"temple_seal"):
		GameSession.save_now()


func _place_seeds() -> void:
	var collecting := _objective_is(QuestObjective.Type.COLLECT, &"seed")
	for id: StringName in RegionOne.here(RegionOne.SEEDS, place, floor_here):
		if _seeds.has(id) or state.has_seed(id) or not collecting:
			continue
		var seed := RegionPickup.new()
		seed.setup(id, RegionPickup.Kind.SEED, true)
		arena.add_child(seed)
		seed.global_position = RegionOne.SEEDS[id][2]
		seed.global_position.y = Ground.height_at(seed.global_position)  # v0.85.0: lomas
		seed.collected.connect(_on_seed)
		_seeds[id] = seed


func _on_seed(pickup: RegionPickup) -> void:
	_seeds.erase(pickup.id)
	if not state.take_seed(pickup.id):
		return
	Sfx.play(Sfx.UI_TAP)
	story.notify(QuestObjective.Type.COLLECT, &"seed")
	GameSession.save_now()


func _place_vermin() -> void:
	_vermin_placed = true
	var quest := story.catalog.find(&"r1_vermin")
	var left := RegionOne.VERMIN_COUNT - story.count_of(quest)
	for k in left:
		var angle := TAU * k / maxf(1.0, left)
		var at := RegionOne.VERMIN_NEST + Vector3(cos(angle), 0, sin(angle)) * 2.4
		var scene: PackedScene = spawner.camp_scenes.get(VERMIN_MEMBERS[k % VERMIN_MEMBERS.size()])
		if scene:
			_vermin.append(spawner.spawn_special(scene, 0.0, at, false))


## Lo llama main.gd con cada baja (después de la historia y el botín).
func on_enemy_killed(enemy: Enemy) -> void:
	ChapterFinale.count(story, ChapterFinale.KILLS)
	if enemy in _vermin:
		_vermin.erase(enemy)
		story.notify(QuestObjective.Type.KILL, &"vermin")
	if place == RegionOne.TEMPLE and temple_rooms and enemy.data.id in [&"slime_king", &"ash_stag"]:
		temple_rooms.on_boss_down()
	match enemy.data.id:
		&"slime_king":
			if place == RegionOne.TEMPLE and not state.has_key():
				state.take_key()
				(arena as TempleBuilder).light_stairs(true)
				hud.show_toast("El Rey Limo suelta una llave de raíz: abre la escalera", ACHIEVEMENT_COLOR, 3.0)
				_refresh_chests(true)
		&"withered_root":
			story.set_flag("r1_root_down", true)
		&"ash_stag":
			if place == RegionOne.TEMPLE:
				story.set_flag("r1_stag_down", true)
				(arena as TempleBuilder).crystal.enabled = not story.is_done(&"r1_temple")
				_refresh_chests(true)
	dragon_lair.on_enemy_killed(enemy)
	GameSession.save_now()


func _on_cleansed(node: CorruptionNode) -> void:
	_corruption.erase(node.index)
	if not state.cleanse(node.index):
		return
	Sfx.play(Sfx.MASTERY_UP)
	story.notify(QuestObjective.Type.REACH, &"corruption")
	# Dentro dormían dos apagados.
	var scene: PackedScene = spawner.camp_scenes.get(&"wraith")
	if scene:
		for k in 2:
			var angle := TAU * k / 2.0 + node.index
			spawner.spawn_special(scene, 0.0, node.global_position + Vector3(cos(angle), 0, sin(angle)) * 2.2, true)
	GameSession.save_now()


# --- Esquirlas y cofres --------------------------------------------------------------

func _place_shards() -> void:
	for id: StringName in RegionOne.here(RegionOne.SHARDS, place, floor_here):
		if state.has_shard(id):
			continue
		var shard := RegionPickup.new()
		shard.setup(id, RegionPickup.Kind.SHARD, state.is_shard_seen(id))
		arena.add_child(shard)
		shard.global_position = RegionOne.SHARDS[id][2]
		if place != RegionOne.TEMPLE:
			shard.global_position.y = Ground.height_at(shard.global_position)  # v0.85.0: lomas
		shard.revealed.connect(func(pickup: RegionPickup) -> void:
			state.see_shard(pickup.id)
			hud.show_notice("Esquirla", "Brilla una cerca", RegionPickup.SHARD_COLOR, 1.6))
		shard.collected.connect(_on_shard)
		_shards[id] = shard
		if place == RegionOne.TEMPLE and DawnMirror.SAP_SHARDS.has(id):
			shard.set_present(state.sap_floods(floor_here) == bool(DawnMirror.SAP_SHARDS[id]))


func _on_shard(pickup: RegionPickup) -> void:
	_shards.erase(pickup.id)
	if not state.take_shard(pickup.id):
		return
	var gems := GemRewards.claim(player.progression, pickup.id)
	hud.show_achievement(GemRewards.display_name(pickup.id), gems)
	hud.show_toast("Esquirla %d / %d\nLlévala al marco del Espejo, en la aldea" % [state.shard_count(), RegionOne.SHARDS.size()], RegionPickup.SHARD_COLOR, 2.6)
	# v1.2: cada esquirla guarda un eco (DawnMirror.ECHOES): la voz de quien la escondió.
	if DawnMirror.echo(pickup.id) != "":
		hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMENARI, DawnMirror.echo(pickup.id)))
	GameSession.save_now()


## Pone los cofres que ya tocan y aún no se han abierto (los de condición, al cumplirse).
## v0.79.0: los ya abiertos también, vacíos y con la tapa atrás (se ve que ya se cogió).
func _refresh_chests(animated: bool) -> void:
	for id: StringName in RegionOne.here(RegionOne.CHESTS, place, floor_here):
		if _chests.has(id):
			continue
		var was_open := state.is_chest_open(id)
		if not was_open and not state.chest_available(id):
			continue
		var chest := RegionChest.new()
		chest.setup(id, was_open)
		arena.add_child(chest)
		chest.global_position = RegionOne.CHESTS[id][2]
		chest.global_position.y = Ground.height_at(chest.global_position)  # v0.85.0: lomas
		chest.rotation.y = PI * 0.25
		chest.opened.connect(_on_chest)
		_chests[id] = chest
		if was_open:
			continue
		# Cofres escondidos que ya se vieron desde un mirador de Sefi (v0.60.0).
		if story.flag("r1_hseen_%s" % id, false):
			chest.set_marked(true)
		if animated and _ready_for_fx():
			CombatFX.spawn_puff(chest.global_position)
			CombatFX.shockwave(chest.global_position, RegionOne.CHEST_COLORS[chest.tier], 3.0, 0.5)


func _ready_for_fx() -> bool:
	return main.get("_world_ready") == true


func _on_chest(chest: RegionChest, drop: LootRoll.Drop) -> void:
	if not state.open_chest(chest.id):
		return
	if temple_rooms and temple_rooms.take_chest_item(chest.id):
		GameSession.save_now()
		return
	var kept := player.progression.collect_loot(drop)
	# Si del cofre sube el nombre de una pieza (RegionChest._reveal), ese es el aviso.
	var revealed := chest.tier >= RegionOne.Chest.RARE and RegionChest.best_item(drop) != null
	hud.show_loot(drop, kept, not revealed)
	if not revealed:
		hud.show_toast(RegionOne.CHEST_NAMES[chest.tier], RegionOne.CHEST_COLORS[chest.tier], 1.8)
	# Pieza de conjunto avanzado (SetRewards la metió en el botín): cuántas lleva.
	for item in kept:
		if GearForge.advanced_set(item) != null:
			hud.show_set_piece(item, true)
	GameSession.save_now()


# --- Puzzles -----------------------------------------------------------------------

var hints: RegionPuzzles.Hints


## Un intento que no resuelve el puzzle: si toca, Lumo da la siguiente pista.
func _puzzle_miss(puzzle: StringName) -> void:
	if hints == null:
		hints = RegionPuzzles.Hints.new(story)
	var level := hints.fail(puzzle)
	if level < 0:
		return
	var text: String = RegionPuzzles.Hints.TEXT[puzzle][level]
	if puzzle == &"sluice" and level == 2:
		var names := ["la primera", "la segunda", "la tercera"]
		var pulls: Array[String] = []
		for lever in sluice_puzzle.levers_to_solve():
			pulls.append(names[lever])
		text = "Desde como está ahora, tira una vez de %s palanca (contando desde la cascada)." % " y de ".join(pulls)
	if puzzle == &"beam" and level == 2:
		var turn := beam_puzzle.discs_to_solve()
		(arena as TempleBuilder).flash_discs(turn)
		text = "Mira los discos que brillan: gira cada uno una sola vez. %s" % ("Es sólo uno." if turn.size() == 1 else "Son %d." % turn.size())
	hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, text))
	PlaytestLog.note("pista", "%s · %d" % [puzzle, level + 1])


func _on_lever(_who: Player, index: int) -> void:
	var forest := arena as ForestBuilder
	sluice_puzzle.pull(index)
	Sfx.play(Sfx.UI_TAP)
	forest.show_sluice(sluice_puzzle)
	if not sluice_puzzle.is_solved():
		_puzzle_miss(&"sluice")
	if sluice_puzzle.is_solved() and state.solve(&"sluice"):
		forest.open_hollow(true)
		Sfx.play(Sfx.LEVEL_UP)
		hud.show_toast("El molino vuelve a moler: la poza baja y se llega a la cortina", Color(0.6, 0.85, 1.0), 2.6)
		_claim(&"r1_sluice")
		_refresh_chests(true)
		GameSession.save_now()


func _on_torch(_who: Player, index: int) -> void:
	var temple := arena as TempleBuilder
	var result := torch_puzzle.light(index)
	temple.show_torches(torch_puzzle, result == &"reset")
	match result:
		&"lit":
			Sfx.play(Sfx.UI_TAP)
		&"reset":
			Sfx.play(Sfx.SKILL_FAIL)
			PlaytestLog.note("puzzle antorchas", "orden equivocado")
			_puzzle_miss(&"torches")
			hud.show_toast("Las llamas se apagan de golpe…", Color(0.75, 0.75, 0.85), 1.8)
		&"solved":
			_solve_temple(&"torches", &"puzzle_torches")
			temple.light_stairs(true)


## v0.76.1: la palanca deshace el último empujón (antes lo devolvía todo a su sitio:
## en tu partida se tiró tres veces seguidas y se perdía lo hecho).
var _plates_shown := 0


func _on_block_reset(_who: Player) -> void:
	if not block_puzzle.undo():
		return
	PlaytestLog.note("puzzle bloques", "palanca (deshacer)")
	_plates_shown = block_puzzle.plates_pressed()
	(arena as TempleBuilder).show_blocks(block_puzzle)
	Sfx.play(Sfx.BLOCK, -6.0)


## Empujar bloques: andando contra uno ligero un momento lo mueve una celda; rodando
## contra él (o con una habilidad de desplazamiento) se mueve también el pesado.
func _check_blocks(delta: float) -> void:
	_push_cooldown -= delta
	if block_puzzle.is_solved() or _push_cooldown > 0.0:
		return
	# v0.76.0: la primera vez junto a los bloques, cómo se empujan.
	if not MechanicTips.seen(&"blocks"):
		for cell in block_puzzle.blocks:
			if TargetFinder.flat_distance(TempleBuilder.block_cell_center(cell), player.global_position) < 4.0:
				MechanicTips.notify(&"blocks")
				break
	var velocity := Vector2(player.velocity.x, player.velocity.z)
	if velocity.length() < 0.6:
		_push_time = 0.0
		return
	var direction := Vector2i(signi(roundi(velocity.x)), 0) if absf(velocity.x) > absf(velocity.y) else Vector2i(0, signi(roundi(velocity.y)))
	if direction == Vector2i.ZERO:
		return
	var at := Vector2(player.global_position.x, player.global_position.z)
	var rolling := player.dodge.is_active or player.is_phasing()
	for i in block_puzzle.blocks.size():
		var center := TempleBuilder.block_cell_center(block_puzzle.blocks[i])
		var offset := Vector2(center.x, center.z) - at
		var along := offset.dot(Vector2(direction))
		var across := absf(offset.dot(Vector2(direction.y, direction.x)))
		if along <= 0.0 or along > 1.8 or across > 0.9:
			continue
		var key := Vector3i(i, direction.x, direction.y)
		if key != _push_key:
			_push_key = key
			_push_time = 0.0
		_push_time += delta
		if not rolling and _push_time < PUSH_HOLD:
			return
		_push_time = 0.0
		_push_cooldown = 0.35
		if block_puzzle.push(i, direction, rolling):
			_after_push()
		elif block_puzzle.heavy[i] and not rolling and not _heavy_hint:
			_heavy_hint = true
			hud.show_toast("No se mueve andando… quizá con más impulso", Color(0.85, 0.8, 0.7), 2.2)
		return
	_push_time = 0.0


func _after_push() -> void:
	var temple := arena as TempleBuilder
	var pressed_before := _plates_shown
	_plates_shown = block_puzzle.plates_pressed()
	temple.show_blocks(block_puzzle)
	# Cada placa que se pisa, se cuenta (se ve el avance sin adivinar).
	if _plates_shown > pressed_before and not block_puzzle.is_solved():
		Sfx.play(Sfx.UI_TAP)
		hud.show_toast("Placa %d/%d" % [_plates_shown, RegionPuzzles.BlockPuzzle.PLATES.size()], Color(0.55, 1.0, 0.6), 1.6)
	Sfx.play(Sfx.BLOCK)
	CombatFX.shake(0.15)
	if block_puzzle.is_solved():
		_solve_temple(&"blocks", &"puzzle_blocks")
	elif block_puzzle.is_stuck():
		PlaytestLog.note("puzzle bloques", "bloque atascado")
		_puzzle_miss(&"blocks")
		hud.show_toast("Un bloque se ha atascado. La palanca deshace el último empujón.", Color(0.85, 0.8, 0.7), 2.4)


func _on_disc(_who: Player, index: int) -> void:
	beam_puzzle.rotate(index)
	(arena as TempleBuilder).show_beam(beam_puzzle)
	Sfx.play(Sfx.UI_TAP)
	# v0.57.0: sin el tragaluz abierto no hay luz que llevar (la manivela está en el mirador).
	if not state.skylight_open():
		if not _dark_hint:
			_dark_hint = true
			hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "Los espejos giran… pero aquí no entra luz. El tragaluz está cerrado: tiene que haber una manivela en alguna sala."))
		return
	_check_beam()


var _dark_hint := false


func _check_beam() -> void:
	if beam_puzzle.is_solved():
		_solve_temple(&"beam", &"puzzle_beam")
	else:
		_puzzle_miss(&"beam")


## Manivela del mirador (piso 3): abre el tragaluz y la luz cae sobre los espejos.
func _turn_crank() -> void:
	if not state.open_skylight():
		return
	var temple := arena as TempleBuilder
	temple.set_skylight(true, true)
	temple.show_beam(beam_puzzle)
	Sfx.play(Sfx.UI_OPEN)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	hud.show_toast("Chirría una cadena:\nel tragaluz se abre", Color(1.0, 0.92, 0.6), 2.6)
	if beam_puzzle.is_solved():
		_check_beam()
	GameSession.save_now()


## Sumidero del tesoro (piso 2): la savia baja y vacía la poza del piso 1.
func _pull_drain() -> void:
	if not state.drain():
		return
	(arena as TempleBuilder).set_drained(true, true)
	Sfx.play(Sfx.LEAVES)
	CombatFX.burst(RegionOne.DRAIN + Vector3(0, 0.4, 0), Color(0.6, 1.4, 0.65), 16, 3.0, 0.1, 0.6, -6.0, 120.0)
	hud.show_toast("La savia se va por el desagüe…\nhacia el piso de abajo", Color(0.6, 1.0, 0.6), 2.6)
	GameSession.save_now()


func _solve_temple(puzzle: StringName, target: StringName) -> void:
	if not state.solve(puzzle):
		return
	(arena as TempleBuilder).open_seal(true)
	Sfx.play(Sfx.LEVEL_UP)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	hud.show_toast("¡Enigma resuelto! Las raíces se retiran.", Color(0.6, 1.0, 0.6), 2.4)
	story.notify(QuestObjective.Type.REACH, target)
	if state.temple_puzzles_solved() == RegionState.TEMPLE_PUZZLES.size():
		_claim(&"r1_temple_puzzles")
	_refresh_chests(true)
	GameSession.save_now()


## La Raíz Apagada (subjefe del bosque): brota al acercarse a su guarida cuando la misión
## la pide, tras quemar los focos. Quien ya había acabado «Savia corrupta» antes de la
## v0.51.0 la encuentra igualmente, una sola vez, como combate opcional.
## Música del sitio (v0.76.0): la aldea tiene su tema; templo y cueva, el del templo.
const VILLAGE_MUSIC_RADIUS := 17.0


func music_here() -> StringName:
	match place:
		RegionOne.TEMPLE, RegionOne.CAVE, RegionOne.LAIR, RegionOne.GROTTO, RegionOne.DAWN, RegionOne.MILL, RegionOne.BARROW, RegionOne.TIDE:
			return Sfx.MUSIC_TEMPLE
		RegionOne.FOREST:
			if player and Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(RegionOne.ZONES[&"village"][1].x, RegionOne.ZONES[&"village"][1].z)) < VILLAGE_MUSIC_RADIUS:
				return Sfx.MUSIC_VILLAGE
	return Sfx.MUSIC_FIELD


## Encuentros hechos a mano (v0.75.0, RegionEncounters): se miran cuatro veces por segundo.
var _encounter_poll := 0.0


func _check_encounters(delta: float) -> void:
	_encounter_poll -= delta
	if _encounter_poll > 0.0:
		return
	_encounter_poll = 0.25
	var at := player.global_position
	for id: StringName in RegionEncounters.LIST:
		if RegionEncounters.due(id, at, story, state):
			_start_encounter(id)
			return


func _start_encounter(id: StringName) -> void:
	var entry: Dictionary = RegionEncounters.LIST[id]
	story.set_flag(RegionEncounters.flag_key(id), true)
	var points := RegionEncounters.spawn_points(id, player.global_position)
	var members: Array = entry["members"]
	for k in mini(points.size(), members.size()):
		var scene: PackedScene = spawner.camp_scenes.get(members[k][0])
		if scene:
			spawner.spawn_special(scene, 0.0, points[k], true, members[k][1])
	# Un susto: hojas que se agitan y un temblor corto.
	Sfx.play(Sfx.LEAVES, 2.0)
	CombatFX.shake(0.35)
	hud.show_toast(entry["toast"], entry["color"], 2.4)
	GameSession.save_now()


func _check_root() -> void:
	if main.boss and is_instance_valid(main.boss) or story.flag("r1_root_down", false):
		return
	var wanted := _objective_is(QuestObjective.Type.DEFEAT_BOSS, &"withered_root") or story.is_done(&"r1_corruption")
	if not wanted:
		return
	var at := player.global_position
	if Vector2(at.x - RegionOne.ROOT_LAIR.x, at.z - RegionOne.ROOT_LAIR.z).length() > RegionOne.ROOT_WAKE:
		return
	var root: Enemy = main.spawn_boss(&"withered_root")
	if root == null:
		return
	# Entrada: la tierra tiembla, brotan raíces y su nombre ocupa la pantalla.
	CombatFX.shake(0.7)
	CombatFX.burst(RegionOne.ROOT_LAIR + Vector3(0, 0.4, 0), Color(0.68, 0.42, 1.0), 26, 5.0, 0.14, 0.9, 0.0, 180.0)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	hud.banner.show_ribbon("RAÍZ APAGADA", "Subjefe de la Ciénaga de raíces", Color(0.78, 0.55, 1.0), 2.8)


## Los jefes despiertan al entrar en su sala (tras resolver el puzzle del piso).
func _check_boss_rooms() -> void:
	if main.boss and is_instance_valid(main.boss):
		return
	var cell := TempleBuilder.room_of(player.global_position)
	if not TempleRooms.inside(cell, player.global_position):
		return
	var spawned: Enemy = null
	match TempleLayout.boss_in(temple_floor, cell):
		&"slime_king":
			if not state.has_key():
				spawned = main.spawn_boss(&"slime_king")
		&"ash_stag":
			if not story.flag("r1_stag_down", false):
				spawned = main.spawn_boss(&"ash_stag")
	if spawned:
		temple_rooms.on_boss_spawned()
		var brain := spawned.brain as StagAI
		if brain and not brain.guard_raised.is_connected(_on_stag_guard):
			brain.guard_raised.connect(_on_stag_guard)
		if brain:
			RegionScenes.boss_intro(self, spawned, RegionScenes.STAG, "CIERVO DE CENIZA", "Guardián del Cristal de Vida", Color(1.0, 0.55, 0.25))


var _guard_hint := false


## La primera vez que el Ciervo se cubre de brasas, Lumo dice qué hacer.
func _on_stag_guard() -> void:
	if _guard_hint:
		return
	_guard_hint = true
	var line := "¡Se ha cubierto de brasas! Así no le haces nada… ¡Échale savia con el cántaro!" if state.has_jug() else "¡Se ha cubierto de brasas! Así no le haces nada…"
	hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, line))


func _on_crystal(_who: Player) -> void:
	(arena as TempleBuilder).take_crystal()
	Sfx.play(Sfx.LEVEL_UP)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	story.notify(QuestObjective.Type.REACH, &"crystal")
	GameSession.save_now()


# --- Waypoint en pantalla -------------------------------------------------------------

## Punto al que apunta la flecha del HUD (Vector3.INF = ninguno). v0.50.7: funciona
## también dentro de la cueva y del templo, y lleva a cada semilla por separado.
##  - Misión seguida: su objetivo. Si está en otro lugar, la ruta: la puerta de la cueva
##    o del templo desde fuera; dentro, la salida o la escalera; en la cueva, si hay que
##    subir a la galería alta, primero las raíces.
##  - Sin objetivo que señalar: la esquirla de la que habló Sefi, o una que ya se ha
##    visto brillar y no se ha cogido.
## Se oculta al llegar (a menos de WAYPOINT_HIDE).
func objective_point() -> Vector3:
	if player == null:
		return Vector3.INF
	# v0.73.0: dentro del templo no hay flecha; es una mazmorra de enigmas y se recorre con
	# su mapa y su brújula (los cofres del templo los dan).
	if place == RegionOne.TEMPLE:
		return Vector3.INF
	var point := Vector3.INF
	var objective := story.current_objective(story.tracked())
	if objective != null:
		point = _nearest(_target_spots(objective).map(_route))
	if point == Vector3.INF:
		point = _nearest(_shard_spots().map(_route))
	if point == Vector3.INF:
		return point
	var offset := point - player.global_position
	return Vector3.INF if Vector2(offset.x, offset.z).length() < WAYPOINT_HIDE else point


## Dónde está lo que pide el objetivo: lista de [lugar, piso (0 = da igual), posición].
func _target_spots(objective: QuestObjective) -> Array:
	var target := objective.target
	var extra: Variant = extras.target_spots(target)
	if extra != null:
		return extra
	extra = SideQuests.target_spots_static(self, target)
	if extra != null:
		return extra
	var forest := func(at: Vector3) -> Array: return [[RegionOne.FOREST, 0, at]]
	match target:
		&"rama":
			return forest.call(RegionOne.RAMA)
		&"sefi":
			return forest.call(RegionOne.SEFI)
		&"fig_glade":
			return forest.call(RegionOne.ZONES[&"fig_glade"][1])
		&"fig_0", &"fig_1", &"fig_2":
			return forest.call(RegionOne.FIGS[int(String(target).right(1))])
		&"vermin":
			return forest.call(RegionOne.VERMIN_NEST)
		&"corruption":
			var spots: Array = []
			for i in RegionOne.CORRUPTION.size():
				if not state.is_corruption_cleansed(i):
					spots.append([RegionOne.FOREST, 0, RegionOne.CORRUPTION[i]])
			return spots
		&"seed":
			var spots: Array = []
			for id: StringName in RegionOne.SEEDS:
				if not state.has_seed(id):
					spots.append(RegionOne.SEEDS[id])
			return spots
		&"waypoint":
			var spots: Array = []
			for id: StringName in RegionOne.WAYPOINTS:
				if not state.is_discovered(id):
					spots.append([RegionOne.waypoint_location(id), int(RegionOne.WAYPOINTS[id][3]), RegionOne.waypoint_position(id)])
			return spots
		&"temple":
			return [[RegionOne.TEMPLE, 1, RegionOne.TEMPLE_ARRIVAL]]
		&"guardian_flame":
			var spots: Array = []
			for id: StringName in RegionOne.GUARDIAN_FLAMES:
				if not state.is_flame_lit(id):
					spots.append(RegionOne.GUARDIAN_FLAMES[id].slice(0, 3))
			return spots
		&"temple_seal":
			return [[RegionOne.FOREST, 0, RegionOne.TEMPLE_DOOR + Vector3(0, 0, 2.6)]]
		&"puzzle_torches":
			# v0.86.0: el objetivo marca las antorchas; el friso hay que recordarlo.
			return [[RegionOne.TEMPLE, 1, Vector3(-1.0, 0.0, -1.0)]]
		&"puzzle_blocks":
			return [[RegionOne.TEMPLE, 2, RegionOne.BLOCK_ORIGIN]]
		&"withered_root":
			return [[RegionOne.FOREST, 0, RegionOne.ROOT_LAIR]]
		&"slime_king":
			return [[RegionOne.TEMPLE, 2, RegionOne.KING_HALL]]
		&"puzzle_beam":
			return [[RegionOne.TEMPLE, 3, RegionOne.BEAM_ORIGIN]]
		&"ash_stag":
			return [[RegionOne.TEMPLE, 3, RegionOne.HEART_ROOM]]
		&"crystal":
			return [[RegionOne.TEMPLE, 3, RegionOne.ALTAR]]
		&"dragon_lair", &"sylvaryn":
			return [[RegionOne.LAIR, 0, RegionOne.LAIR_NEST]]
	return []


## Esquirlas a señalar cuando no hay objetivo: la de la pista de Sefi y las ya vistas.
func _shard_spots() -> Array:
	var spots: Array = []
	for id: StringName in RegionOne.SHARDS:
		if state.has_shard(id):
			continue
		if state.is_shard_seen(id):
			spots.append(RegionOne.SHARDS[id])
	return spots


## Hacia dónde ir ahora para llegar a `spot` ([lugar, piso, posición]) desde aquí.
func _route(spot: Array) -> Vector3:
	var where: String = spot[0]
	var floor_: int = int(spot[1])
	var at: Vector3 = spot[2]
	match place:
		RegionOne.FOREST:
			return at if where == RegionOne.FOREST else _door_of(where)
		RegionOne.CAVE:
			# Raíces hondas: todo lo de fuera de este piso, por la raíz de subir.
			if floor_here == 1:
				return at if where == RegionOne.CAVE and floor_ == 1 else RegionOne.CAVE_DEPTHS_UP
			var exit := (arena as InteriorBuilder).exit_door.global_position
			var goal := at if where == RegionOne.CAVE else exit
			if where == RegionOne.CAVE and floor_ == 1:
				goal = SapSpots.SPOTS[&"sd_sink"]["gate"]
			# La galería alta sólo se alcanza por las raíces.
			if CaveBuilder.is_upper(goal) != CaveBuilder.is_upper(player.global_position):
				return RegionOne.CAVE_CLIMB_LOW if CaveBuilder.is_upper(goal) else RegionOne.CAVE_CLIMB_HIGH
			return goal
		RegionOne.TEMPLE:
			var goal := (arena as InteriorBuilder).exit_door.global_position
			if where == RegionOne.TEMPLE and (floor_ <= 0 or floor_ == temple_floor):
				goal = at
			elif where == RegionOne.TEMPLE and floor_ > temple_floor:
				goal = RegionOne.TEMPLE_STAIRS
			return TempleLayout.next_step(temple_floor, player.global_position, goal)
		RegionOne.LAIR:
			return at if where == RegionOne.LAIR else (arena as InteriorBuilder).exit_door.global_position
		RegionOne.GROTTO:
			return at if where == RegionOne.GROTTO else (arena as InteriorBuilder).exit_door.global_position
		RegionOne.DAWN:
			return at if where == RegionOne.DAWN else (arena as InteriorBuilder).exit_door.global_position
		RegionOne.MILL:
			return at if where == RegionOne.MILL else (arena as InteriorBuilder).exit_door.global_position
		RegionOne.BARROW:
			return at if where == RegionOne.BARROW else (arena as InteriorBuilder).exit_door.global_position
	return Vector3.INF


func _door_of(where: String) -> Vector3:
	match where:
		RegionOne.CAVE:
			return RegionOne.CAVE_DOOR
		RegionOne.LAIR:
			return RegionOne.LAIR_DOOR
		RegionOne.GROTTO:
			return RegionOne.GROTTO_DOOR
		RegionOne.DAWN:
			return RegionOne.DAWN_DOOR
		RegionOne.MILL:
			return RegionOne.MILL_DOOR
		RegionOne.BARROW:
			return RegionOne.BARROW_DOOR
	return RegionOne.TEMPLE_DOOR


func _nearest(points: Array) -> Vector3:
	var best := Vector3.INF
	var best_distance := INF
	for point: Vector3 in points:
		var distance := point.distance_squared_to(player.global_position)
		if distance < best_distance:
			best = point
			best_distance = distance
	return best


# --- Utilidades ------------------------------------------------------------------------

func _objective_is(type: QuestObjective.Type, target: StringName) -> bool:
	for quest in story.active_quests():
		var objective := story.current_objective(quest)
		if objective and objective.type == type and objective.target == target:
			return true
	return false


## Tipo de marcador para un objetivo: el de la misión seguida (principal o secundaria) u
## otra activa; -1 si ninguna lo pide.
func _objective_kind(type: QuestObjective.Type, target: StringName) -> int:
	var tracked := story.tracked()
	var found := -1
	for quest in story.active_quests():
		var objective := story.current_objective(quest)
		if objective == null or objective.type != type or objective.target != target:
			continue
		if quest == tracked:
			return MinimapMarker.Kind.OBJECTIVE if quest.kind == QuestData.Kind.MAIN else MinimapMarker.Kind.SIDE_OBJECTIVE
		found = MinimapMarker.Kind.SIDE_OBJECTIVE
	return found


func _marker_of(node: Node) -> MinimapMarker:
	for child in node.get_children():
		if child is MinimapMarker:
			return child
	return null


## Pone el marcador de un nodo según `kind` (-1: el de reposo o se oculta).
func _mark(node: Node, kind: int, always: bool = false, rest: MinimapMarker.Kind = MinimapMarker.Kind.POINT_OF_INTEREST) -> void:
	var marker: MinimapMarker = null
	for child in node.get_children():
		if child is MinimapMarker:
			marker = child
	if marker == null:
		marker = MinimapMarker.new()
		node.add_child(marker)
	var on := kind >= 0
	marker.kind = kind as MinimapMarker.Kind if on else rest
	marker.pin_to_edge = on and kind == MinimapMarker.Kind.OBJECTIVE
	marker.visible = on or always


func _claim(id: StringName) -> void:
	var gems := GemRewards.claim(player.progression, id)
	if gems > 0:
		hud.show_achievement(GemRewards.display_name(id), gems)
