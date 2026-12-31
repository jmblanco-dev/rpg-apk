class_name Hud
extends CanvasLayer
## HUD de exploración y combate. Sólo une piezas: cada zona es un componente
## con su propia responsabilidad (ver docs/HUD.md) y los datos llegan de los
## sistemas del juego por señales. El HUD no calcula vida, daño ni experiencia.
##
##   Arriba izq.: HeroPanel (retrato, nombre, nivel, XP) y LootFeed debajo.
##   Arriba centro: EnemyTargetPanel o BossHealthBar, y los avisos (HudBanner).
##   Arriba der.: MiniMap, botón de menú y QuestTracker.
##   Abajo izq.: joystick y VitalsPanel (vida, resistencia, energía).
##   Abajo der.: ataque, rodar, habilidades e InteractionPrompt.
## Todo cuelga de SafeAreaFrame salvo la viñeta y las barras sobre los enemigos.

signal restart_requested

## Hueco entre las zonas superiores y el panel central.
const TOP_GAP := 16.0

@onready var vignette: DamageVignette = $Vignette
@onready var enemy_bars: EnemyBarsOverlay = $EnemyBars
@onready var frame: SafeAreaFrame = $Frame
@onready var hero_panel: HeroPanel = $Frame/HeroPanel
@onready var loot_feed: LootFeed = $Frame/LootFeed
@onready var target_panel: EnemyTargetPanel = $Frame/TargetPanel
@onready var boss_bar: BossHealthBar = $Frame/BossBar
@onready var banner: HudBanner = $Frame/Banner
@onready var minimap: MiniMap = $Frame/MiniMap
@onready var menu_button: HudMenuButton = $Frame/MenuButton
var fps_counter: FpsCounter
## Avisos que entran por el lado (v0.70.0): misiones nuevas, fogatas.
var notice: HudNotice
## v0.73.0: «Equipar» al recoger una pieza mejor que la puesta.
var quick_equip: QuickEquip
## v0.74.0: llaves, mapa y brújula del templo (sólo allí; set_dungeon_pouch la enseña).
var dungeon_pouch: DungeonPouch
@onready var quest_tracker: QuestTracker = $Frame/QuestTracker
@onready var vitals: VitalsPanel = $Frame/Vitals
@onready var joystick: TouchJoystick = $Frame/Joystick
@onready var attack_button: AttackButton = $Frame/AttackButton
@onready var dodge_button: DodgeButton = $Frame/DodgeButton
@onready var skill_button: SkillButton = $Frame/SkillButton
@onready var main_skill_button: SkillButton = $Frame/MainSkillButton
@onready var interaction_prompt: InteractionPrompt = $Frame/InteractionPrompt

## Conversaciones y comentarios de Lumo (encima del resto del HUD).
var dialogue: DialogueBox
## Guías paso a paso (v0.51.0).
var guides: Guides
var _camera: Camera3D
var _arena: ArenaBuilder
var _player: Player
var _perf: PerfMonitor
var _game_over: Control
## Pantalla de derrota: qué se pierde y a dónde se vuelve (main.gd lo decide al morir).
var _death_note: String = ""
var _retry_text: String = "Reintentar"
var _kills: int = 0
var _controls_fade: Tween
var _poll_time: float = 0.0
## Waypoint de la misión seguida (región 1): de dónde sale el punto y la flecha.
var waypoint_source: Callable
var objective_arrow: ObjectiveArrow
## Pociones de vida y de maná (v0.62.0), a la izquierda de la esquiva.
var health_potion_button: PotionButton
var mana_potion_button: PotionButton
## Por ranura: ¿estaba en enfriamiento el frame anterior? (para el destello de "lista").
var _skill_was_cooling: Array[bool] = [false, false]


func _ready() -> void:
	_perf = PerfMonitor.new()
	add_child(_perf)
	notice = HudNotice.new()
	notice.name = "Notice"
	frame.add_child(notice)
	quick_equip = QuickEquip.new()
	quick_equip.name = "QuickEquip"
	if _player:
		quick_equip.progression = _player.progression
	frame.add_child(quick_equip)
	dungeon_pouch = DungeonPouch.new()
	dungeon_pouch.name = "DungeonPouch"
	dungeon_pouch.visible = false
	frame.add_child(dungeon_pouch)
	frame.resized.connect(_layout)
	quest_tracker.resized.connect(_place_notice)
	quest_tracker.visibility_changed.connect(_place_notice)
	_layout()


func bind(player: Player, camera: Camera3D, arena: ArenaBuilder = null) -> void:
	_player = player
	if quick_equip:
		quick_equip.progression = player.progression
	_camera = camera
	_arena = arena
	if fps_counter == null:
		fps_counter = FpsCounter.new()
		fps_counter.name = "FpsCounter"
		frame.add_child(fps_counter)
	vignette.bind(player)
	enemy_bars.camera = camera
	enemy_bars.combat = player.combat
	enemy_bars.boss_bar = boss_bar
	hero_panel.bind(player)
	hero_panel.pressed.connect(open_character_sheet)
	vitals.bind(player)
	minimap.bind(player, camera, arena)
	minimap.long_pressed.connect(_toggle_perf)
	minimap.tapped.connect(open_map)
	menu_button.pressed.connect(open_menu)
	target_panel.bind(player.combat)
	player.combat.target_changed.connect(_on_target_changed)
	boss_bar.visibility_changed.connect(func() -> void: target_panel.suppressed = boss_bar.visible)
	interaction_prompt.bind(player)
	dodge_button.pressed.connect(player.request_dodge)
	player.dodge.dodge_failed.connect(dodge_button.flash_denied)
	dodge_button.anchor = attack_button
	skill_button.anchor = attack_button
	main_skill_button.anchor = attack_button
	attack_button.pressed.connect(player.set_attack_pressed.bind(true))
	attack_button.released.connect(player.set_attack_pressed.bind(false))
	skill_button.pressed.connect(player.request_skill.bind(PlayerSkill.Slot.SECONDARY))
	main_skill_button.pressed.connect(player.request_skill.bind(PlayerSkill.Slot.MAIN))
	player.skills.skill_failed.connect(_on_skill_failed)
	_bind_potions(player)
	player.progression.leveled_up.connect(_on_hero_leveled_up)
	player.progression.mastery_leveled_up.connect(_on_mastery_leveled_up)
	player.died.connect(_on_player_died)
	if objective_arrow == null:
		objective_arrow = ObjectiveArrow.new()
		objective_arrow.name = "ObjectiveArrow"
		add_child(objective_arrow)
		move_child(objective_arrow, 0)
	objective_arrow.camera = camera
	objective_arrow.player = player
	if dialogue == null:
		dialogue = DialogueBox.new()
		dialogue.name = "Dialogue"
		frame.add_child(dialogue)
		dialogue.talk_changed.connect(_on_talk_changed)
	if guides == null:
		guides = Guides.new()
		guides.name = "Guides"
		add_child(guides)
	guides.setup(self, player.progression)
	player.progression.story.milestone_reached.connect(_on_milestone_reached)
	player.progression.story.changed.connect(refresh_features)
	refresh_features()
	_layout()
	# Sin cartel de controles al entrar (se quitó en v0.50.3): tapaba el centro en cada
	# carga y el primer diálogo del prólogo ya los explica.


# --- API para el resto del juego --------------------------------------------------

## Abre la ficha del héroe (pausa el juego). No hace nada si ya hay algo en pausa.
func open_character_sheet(tab: CharacterSheet.Tab = CharacterSheet.Tab.HERO) -> CharacterSheet:
	if _player == null or _player.health.is_dead or _paused():
		return null
	if not CharacterSheet.is_tab_open(_player.progression, tab):
		tab = CharacterSheet.Tab.HERO
	var sheet := CharacterSheet.new()
	add_child(sheet)
	sheet.open(_player.progression, tab)
	return sheet


## Abre la forja de Bram (pausa). null si no se puede abrir ahora.
func open_forge() -> ForgeScreen:
	if not _can_open(StoryFeatures.FORGE):
		return null
	var forge := ForgeScreen.new()
	add_child(forge)
	forge.open(_player.progression)
	guides.on_screen_opened(forge)
	return forge


## Abre la botica de la Plaza (pausa). null si no se puede abrir ahora.
func open_apothecary() -> ApothecaryScreen:
	if not _can_open(StoryFeatures.FORGE):
		return null
	var screen := ApothecaryScreen.new()
	add_child(screen)
	screen.open(_player.progression)
	guides.on_screen_opened(screen)
	return screen


## Abre el Códice (pausa). null si no se puede abrir ahora.
func open_codex(section: CodexScreen.Section = CodexScreen.Section.WEAPONS) -> CodexScreen:
	if not _can_open(StoryFeatures.CODEX):
		return null
	var codex := CodexScreen.new()
	add_child(codex)
	codex.loot_claimed.connect(func(drop: LootRoll.Drop, kept: Array[GearItem]) -> void: show_loot(drop, kept))
	codex.open(_player.progression, section)
	return codex


## Abre la tienda de cofres de gemas (pausa). null si no se puede abrir ahora.
func open_chests() -> ChestScreen:
	if not _can_open(StoryFeatures.SHOP):
		return null
	var screen := ChestScreen.new()
	add_child(screen)
	screen.open(_player.progression)
	return screen


func notify_gems(amount: int) -> void:
	if amount > 0:
		notify_loot("Gemas", amount, &"gem", ChestScreen.GEM_COLOR)


func show_achievement(title: String, gems: int) -> void:
	show_toast("Logro: %s · +%d gemas" % [title, gems], ChestScreen.GEM_COLOR, 2.4)
	notify_gems(gems)


func show_secret(title: String, gems: int) -> void:
	if gems > 0:
		show_toast("¡Secreto! %s · +%d gemas" % [title, gems], ChestScreen.GEM_COLOR, 2.4)
	notify_gems(gems)


## Abre el menú del juego (pausa). Devuelve null si no se puede abrir ahora.
func open_menu() -> GameMenu:
	if _player == null or _player.health.is_dead or _paused():
		return null
	var menu := GameMenu.new()
	menu.story = _player.progression.story
	menu.progression = _player.progression
	add_child(menu)
	menu.section_chosen.connect(_on_menu_section)
	menu.open()
	return menu


## Mapa grande de la zona (pausa el juego). No hace nada si ya hay algo en pausa.
func open_map() -> WorldMap:
	if not _can_open(StoryFeatures.MAP):
		return null
	var map := WorldMap.new()
	add_child(map)
	map.open(_player, _camera, _arena)
	return map


## Misiones activas y completadas (pausa). null si no se puede abrir ahora.
func open_quests() -> QuestLog:
	if not _can_open():
		return null
	var log := QuestLog.new()
	add_child(log)
	log.open(_player.progression.story)
	return log


## Panel de una fogata: descansar o viajar (pausa). null si no se puede abrir ahora.
func open_travel(title: String, options: Array[Dictionary]) -> TravelPanel:
	if not _can_open():
		return null
	var panel := TravelPanel.new()
	add_child(panel)
	panel.open(title, options)
	guides.on_screen_opened(panel)
	return panel


## Mapa del mundo del altar de portales (fase D). `here`: región en la que se está.
func open_world_travel(story: StoryProgress, here: StringName = &"") -> WorldTravelPanel:
	if not _can_open():
		return null
	var panel := WorldTravelPanel.new()
	add_child(panel)
	panel.open(story, here)
	guides.on_screen_opened(panel)
	return panel


## Conversación con retrato (pausa hasta leerla). Devuelve la señal de fin para `await`.
func play_dialogue(lines: Array[DialogueLine]) -> Signal:
	PerfMonitor.mark(&"diálogo")
	if not lines.is_empty():
		dialogue.play(lines)
	return dialogue.finished


## v0.93.0: el objetivo se compacta en combate. Se mira cuatro veces por segundo (buscar
## enemigos cerca cada fotograma no hace falta) y el aviso lateral sigue pegado debajo.
var _tracker_wait := 0.0


func _update_tracker(delta: float) -> void:
	_tracker_wait -= delta
	if _tracker_wait > 0.0:
		return
	var step := 0.25 - _tracker_wait
	_tracker_wait = 0.25
	quest_tracker.update_quiet(_player.is_in_combat(), step)


## El aviso lateral, siempre justo debajo del objetivo (v1.0.1: también cuando el objetivo
## cambia de alto por un texto más largo; antes se montaban).
func _place_notice() -> void:
	if notice:
		var below := quest_tracker.offset_top + (quest_tracker.size.y + 8.0 if quest_tracker.visible else 0.0)
		notice.position = Vector2(frame.size.x - HudNotice.SIZE.x, below)


## v1.0.1: durante una conversación los controles se apartan con un fundido: no responden y
## asomaban alrededor de la caja.
func _on_talk_changed(talking: bool) -> void:
	if _controls_fade:
		_controls_fade.kill()
	_controls_fade = dialogue.create_tween().set_parallel()
	for control: CanvasItem in [joystick, attack_button, dodge_button, skill_button, main_skill_button, interaction_prompt, health_potion_button, mana_potion_button]:
		if control:
			_controls_fade.tween_property(control, "modulate:a", 0.0 if talking else 1.0, 0.15)


## Objetivo del seguimiento: si sólo cambia el progreso, salta el número.
func show_objective(text: String, progress: String = "") -> void:
	if text == quest_tracker.objective and text != "":
		quest_tracker.set_progress(progress)
	else:
		quest_tracker.set_objective(text, progress)


## Muestra u oculta lo que la historia todavía no ha abierto (habilidades).
func refresh_features() -> void:
	if _player == null:
		return
	var story := _player.progression.story
	skill_button.visible = story.is_unlocked(StoryFeatures.SECONDARY_SKILL)
	main_skill_button.visible = story.is_unlocked(StoryFeatures.MAIN_SKILL)


## En pausa por otra cosa que no sea una guía (las guías dejan abrir lo que resaltan).
func _paused() -> bool:
	return get_tree().paused and not (guides != null and guides.holding)


## ¿Hay alguna pantalla del HUD abierta (menú, ficha, forja, mapa…)?
func has_open_screen() -> bool:
	for child in get_children():
		if child.is_queued_for_deletion():
			continue
		if child is GameMenu or child is CharacterSheet or child is ForgeScreen or child is CodexScreen or child is ChestScreen or child is WorldMap or child is QuestLog or child is TravelPanel or child is SettingsScreen:
			return true
	return false


func _can_open(feature: StringName = &"") -> bool:
	if _player == null or _player.health.is_dead or _paused():
		return false
	return feature == &"" or _player.progression.story.is_unlocked(feature)


## Ajustes del juego (pausa). No hace nada si ya hay algo en pausa.
func open_settings() -> SettingsScreen:
	if _player == null or _player.health.is_dead or _paused():
		return null
	var screen := SettingsScreen.new()
	add_child(screen)
	var profile := _player.progression.profile
	screen.open("%s · nivel %d" % [profile.display_name, profile.level])
	return screen


func show_update(info: UpdateChecker.ReleaseInfo) -> void:
	if _player and _player.health.is_dead:
		return
	var dialog := UpdateDialog.new()
	add_child(dialog)
	dialog.open(info)


## Aviso breve en el centro de la parte alta.
func show_toast(text: String, color: Color, duration: float = 1.6) -> void:
	PerfMonitor.mark(&"aviso")
	banner.show_text(text, color, duration)


## Aviso que entra por el lado bajo el objetivo (no tapa el combate).
func show_notice(kicker: String, text: String, color: Color = UiStyle.GOLD, duration: float = 2.6) -> void:
	notice.show_notice(kicker, text, color, duration)


## Objetivo activo (vacío para ocultarlo).
func set_objective(text: String, progress: String = "") -> void:
	quest_tracker.set_objective(text, progress)


## El minimapa se puede quitar donde no aporta (zonas muy pequeñas, cinemáticas).
func set_minimap_enabled(enabled: bool) -> void:
	minimap.visible = enabled
	minimap.set_process(enabled)
	_layout()


func notify_loot(item_name: String, amount: int = 1, icon: StringName = &"burst", color: Color = LootFeed.GOLD) -> void:
	loot_feed.notify(item_name, amount, icon, color)


## Avisos de un botín: oro y materiales primero y las piezas al final, para que
## sean lo último en salir (el aviso muestra pocas filas y descarta las antiguas).
## `announce_rare`: aviso grande para piezas raras o mejores (los cofres de la región
## lo apagan: su pieza ya sube del cofre con su nombre).
func show_loot(drop: LootRoll.Drop, kept: Array[GearItem], announce_rare: bool = true) -> void:
	if drop == null:
		return
	if drop.gold > 0:
		notify_loot("Oro", drop.gold, &"coin", LootFeed.GOLD)
	var catalog := MaterialCatalog.get_default()
	for id: StringName in drop.materials:
		var material := catalog.find(id)
		notify_loot(material.display_name if material else String(id), int(drop.materials[id]), material.icon if material else &"ore", material.color if material else LootFeed.MATERIAL)
	for item in drop.gear:
		# (La mochila no tiene límite: toda pieza entra. Antes aquí se avisaba de una
		# «mochila llena» que en realidad era la venta al recoger, ya quitada.)
		if not kept.has(item):
			continue
		notify_loot(item.display_name(), 1, &"sword" if item.is_weapon() else &"shield", item.color())
		if item.quality >= WeaponQuality.Grade.RARE and announce_rare:
			show_toast("¡%s · %s!" % [item.display_name(), item.quality_name()], item.color())
	if quick_equip and not kept.is_empty():
		quick_equip.offer(kept)


## Lo que da un jefe además de su botín: su arma avanzada la primera vez; el Draco semanal,
## escamas (WeeklyBoss).
func show_boss_reward(reward: BossRewards.Reward) -> void:
	if reward.weapon:
		notify_loot(reward.weapon.display_name(), 1, &"sword", reward.weapon.color())
		show_toast("¡Arma avanzada: %s!" % reward.weapon.display_name(), reward.weapon.color(), 3.2)
	elif reward.essence > 0:
		var material := MaterialCatalog.get_default().find(reward.essence_id)
		notify_loot(material.display_name if material else String(reward.essence_id), reward.essence, material.icon if material else &"gem", material.color if material else LootFeed.GOLD)


## Pieza de un conjunto avanzado que da un jefe o un cofre la primera vez (SetRewards).
## `in_loot`: ya salió con un botín (show_loot): aquí sólo el aviso de cuántas lleva.
func show_set_piece(item: GearItem, in_loot: bool = false) -> void:
	var gear_set := GearSetCatalog.get_default().for_item(item.id)
	if not in_loot:
		notify_loot(item.display_name(), 1, &"shield", item.color())
	# Aviso lateral, no el rótulo central: el Ciervo da a la vez el arma avanzada, y el
	# rótulo sólo enseña un texto.
	if gear_set and _player:
		show_notice("%s · %d/6" % [gear_set.display_name, SetRewards.claimed_count(_player.progression, gear_set.region)], item.display_name(), gear_set.color.lightened(0.2), 3.4)
	if quick_equip and not in_loot:
		quick_equip.offer([item] as Array[GearItem])


func register_kill() -> void:
	_kills += 1


func get_kills() -> int:
	return _kills


# --- Bucle -------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _player == null:
		return
	_update_tracker(delta)
	var weapon := _player.equipment.get_weapon_data()
	if weapon:
		attack_button.style = weapon.style
		attack_button.color = WeaponsTab.STYLE_COLORS.get(weapon.style, attack_button.color)
	dodge_button.cooldown_ratio = _player.dodge.get_cooldown_ratio()
	dodge_button.has_stamina = _player.dodge.can_afford()
	dodge_button.blink = _player.dodge.uses_blink()
	_update_skill_button(skill_button, PlayerSkill.Slot.SECONDARY)
	_update_skill_button(main_skill_button, PlayerSkill.Slot.MAIN)
	for button: PotionButton in [health_potion_button, mana_potion_button]:
		if button:
			button.count = _player.progression.potions.count(button.kind)
			button.cooldown_ratio = _player.potion_wait_ratio(button.kind)
	if objective_arrow:
		objective_arrow.target = waypoint_source.call() if waypoint_source.is_valid() else Vector3.INF
		objective_arrow.quiet = quest_tracker.quiet
	# Lo que no tiene señal se consulta unas pocas veces por segundo.
	_poll_time += delta
	if _poll_time >= 0.1:
		_poll_time = 0.0
		vitals.poll()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(InputSetup.CHARACTER):
		get_viewport().set_input_as_handled()
		open_character_sheet()
	elif event.is_action_pressed(InputSetup.MENU):
		get_viewport().set_input_as_handled()
		open_menu()
	elif event.is_action_pressed(InputSetup.INTERACT):
		if interaction_prompt.activate():
			get_viewport().set_input_as_handled()


func _update_skill_button(button: SkillButton, slot: PlayerSkill.Slot) -> void:
	var skills := _player.skills
	var skill := skills.get_skill(slot)
	button.skill = skill
	if skill == null:
		return
	button.cooldown_ratio = skills.get_cooldown_ratio(slot)
	button.cooldown_left = skills.get_cooldown_left(slot)
	button.energy_cost = skill.get_energy_cost(_player.stats)
	button.can_afford = skills.has_energy_for_skill(slot) and _player.stamina >= skill.stamina_cost
	var cooling := skills.get_cooldown_left(slot) > 0.0
	if _skill_was_cooling[slot] and not cooling:
		button.flash_ready()
	_skill_was_cooling[slot] = cooling


# --- Colocación ----------------------------------------------------------------------

## Coloca las zonas respecto al marco (se repite al cambiar el tamaño).
func _layout() -> void:
	var area := frame.size
	hero_panel.position = Vector2.ZERO
	vitals.position = hero_panel.position
	loot_feed.position = Vector2(0, HeroPanel.PANEL_SIZE.y + 18.0)
	if dungeon_pouch and dungeon_pouch.visible:
		dungeon_pouch.position = Vector2(6, HeroPanel.PANEL_SIZE.y + 8.0)
		loot_feed.position.y += DungeonPouch.SIZE.y + 6.0
	# «Equipar» bajo los avisos de botín (a la izquierda: a la derecha tapaba las habilidades).
	if quick_equip:
		quick_equip.position = Vector2(0, loot_feed.position.y + LootFeed.MAX_ROWS * (LootFeed.ROW_SIZE.y + LootFeed.ROW_GAP) + 4.0)
	# Columna derecha: minimapa en la esquina, menú a su izquierda, objetivo debajo.
	var right_top := 0.0
	if minimap.visible:
		minimap.position = Vector2(area.x - MiniMap.SIZE.x, 0)
		menu_button.position = Vector2(minimap.position.x - menu_button.size.x - 6, 0)
		right_top = MiniMap.SIZE.y + 10.0
	else:
		menu_button.position = Vector2(area.x - menu_button.size.x, 0)
		right_top = menu_button.size.y + 10.0
	quest_tracker.anchor_left = 1.0
	quest_tracker.anchor_right = 1.0
	quest_tracker.offset_right = 0.0
	quest_tracker.offset_top = right_top
	quest_tracker.set_collapsed(quest_tracker.collapsed)
	quest_tracker.offset_left = -quest_tracker.size.x
	quest_tracker.offset_bottom = right_top + quest_tracker.size.y
	# Centro superior: entre el panel del héroe y la columna derecha.
	var left_edge := HeroPanel.PANEL_SIZE.x + TOP_GAP
	var right_edge := (menu_button.position.x if minimap.visible else area.x - QuestTracker.WIDTH) - TOP_GAP
	var center_x := area.x * 0.5
	var half := minf(center_x - left_edge, right_edge - center_x)
	target_panel.position = Vector2(center_x - EnemyTargetPanel.SIZE.x * 0.5, 0)
	var boss_width := clampf(half * 2.0, EnemyTargetPanel.SIZE.x, BossHealthBar.SIZE.x)
	boss_bar.scale = Vector2.ONE * (boss_width / BossHealthBar.SIZE.x)
	boss_bar.position = Vector2(center_x - boss_width * 0.5, 0)
	# Los avisos, entre el botín y el objetivo: con textos largos se montaban.
	var banner_half := minf(center_x - LootFeed.ROW_SIZE.x, area.x - QuestTracker.WIDTH - center_x) - 8.0
	banner.set_room(clampf(banner_half * 2.0, HudBanner.RIBBON_WIDTH, HudBanner.WIDTH))
	banner.position = Vector2(center_x - banner.size.x * 0.5, HeroPanel.PANEL_SIZE.y)
	_place_notice()
	if fps_counter:
		fps_counter.size = Vector2(120, 24)
		fps_counter.position = Vector2(center_x - 60.0, area.y - 26.0)
	# Botón contextual: a la izquierda de la habilidad secundaria.
	if skill_button.anchor:
		var skill_center := skill_button.get_center()
		var reach := skill_button.radius * skill_button.touch_scale
		interaction_prompt.position = Vector2(skill_center.x - reach - 12.0 - InteractionPrompt.SIZE.x, skill_center.y - InteractionPrompt.SIZE.y * 0.5)


# --- Respuestas a eventos ------------------------------------------------------------

func _on_menu_section(section: StringName) -> void:
	match section:
		GameMenu.CHARACTER:
			open_character_sheet(CharacterSheet.Tab.HERO)
		GameMenu.TALENTS:
			open_character_sheet(CharacterSheet.Tab.TALENTS)
		GameMenu.CODEX:
			# v0.76.0: desde el menú se abre en el Diario del bosque (cuánto llevas).
			open_codex(CodexScreen.Section.DIARY)
		GameMenu.INVENTORY:
			open_character_sheet(CharacterSheet.Tab.EQUIPMENT)
		GameMenu.MAP:
			open_map()
		GameMenu.SHOP:
			open_chests()
		GameMenu.QUESTS:
			open_quests()
		GameMenu.SETTINGS:
			open_settings()


func _bind_potions(player: Player) -> void:
	if health_potion_button == null:
		for kind: StringName in PotionBelt.KINDS:
			var button := PotionButton.new()
			button.name = "HealthPotionButton" if kind == PotionBelt.HEALTH else "ManaPotionButton"
			button.kind = kind
			if kind == PotionBelt.MANA:
				button.offset = Vector2(-372.0, 34.0)
			frame.add_child(button)
			if kind == PotionBelt.HEALTH:
				health_potion_button = button
			else:
				mana_potion_button = button
	for button: PotionButton in [health_potion_button, mana_potion_button]:
		button.anchor = attack_button
		button.pressed.connect(func() -> void: player.drink(button.kind))
	player.potion_failed.connect(_on_potion_failed)


## Esconde o enseña los botones de las pociones (el prólogo no los tiene).
func set_potions_visible(shown: bool) -> void:
	for button: PotionButton in [health_potion_button, mana_potion_button]:
		if button:
			button.visible = shown


func _on_potion_failed(kind: StringName, reason: String) -> void:
	var button := health_potion_button if kind == PotionBelt.HEALTH else mana_potion_button
	if button:
		button.flash_denied()
	if reason != "Aún no":
		banner.show_text(reason, PotionButton.HEALTH_COLOR if kind == PotionBelt.HEALTH else PotionButton.MANA_COLOR, 0.7, 28)


func _on_skill_failed(reason: String, slot: PlayerSkill.Slot) -> void:
	(main_skill_button if slot == PlayerSkill.Slot.MAIN else skill_button).flash_denied()
	if reason in ["Sin maná", "Sin objetivo"]:
		banner.show_text(reason, UiStyle.ENERGY, 0.6, 30)


func _on_hero_leveled_up(level: int, rewards: LevelRewards) -> void:
	var gains: PackedStringArray = []
	var progression := _player.progression
	if rewards.attribute_points > 0 and progression.is_feature_unlocked(StoryFeatures.ATTRIBUTES):
		gains.append("+%d atributos" % rewards.attribute_points)
	var talents_open := progression.is_feature_unlocked(StoryFeatures.TALENTS)
	if talents_open and &"talents" in rewards.unlocked:
		gains.append("¡talentos desbloqueados!")
	elif talents_open and rewards.talent_points > 0:
		gains.append("+%d talento%s" % [rewards.talent_points, "" if rewards.talent_points == 1 else "s"])
	banner.show_ribbon("¡NIVEL %d!" % level, "  ·  ".join(gains), UiStyle.GOLD, 2.2)


## La historia abre funciones: el botón o la pestaña aparecen ya, pero lo que Lumo
## cuenta (y su guía) espera a un rato de calma, de uno en uno (Guides, v0.65.1).
func _on_milestone_reached(_milestone: StringName, features: Array[StringName]) -> void:
	if features.is_empty():
		return
	refresh_features()


## Lección de Guides: cinta «¡Nuevo!» y Lumo lo explica (pausa hasta que se lea).
func announce_features(names: PackedStringArray, lines: PackedStringArray) -> void:
	if not lines.is_empty():
		dialogue.play([DialogueLine.make(StorySpeakers.LUMO, " ".join(lines))] as Array[DialogueLine])
	banner.show_ribbon("¡NUEVO!", " · ".join(names), Color(1.0, 0.86, 0.4), 2.6)
	Sfx.play(Sfx.LEVEL_UP)


## Un jefe (EnemyData.Rank.BOSS) seleccionado ocupa la barra grande de arriba.
func _on_target_changed(target: Enemy) -> void:
	if target and target.data.rank == EnemyData.Rank.BOSS and boss_bar.boss != target:
		boss_bar.show_boss(target, target.data.display_name)


func _on_mastery_leveled_up(style: WeaponData.Style, level: int) -> void:
	Sfx.play(Sfx.MASTERY_UP)
	# La maestría mejora, no desbloquea (prompt 5): el subtítulo dice cuánto.
	var subtitle := "Habilidades: %s" % WeaponsTab.mastery_bonus_text(level)
	banner.show_ribbon("¡Maestría %d · %s!" % [level, WeaponsTab.style_name(style)], subtitle, WeaponsTab.STYLE_COLORS.get(style, UiStyle.GOLD), 2.4)


func _toggle_perf() -> void:
	_perf.toggle()
	banner.show_text("Rendimiento: %s" % ("visible" if PerfMonitor.enabled else "oculto"), Color(0.7, 0.9, 1.0), 1.0, 26)


## La Torre de la Marea pone su propia tarjeta en vez de «Has caído» (TidePlay).
var game_over_enabled := true


func _on_player_died() -> void:
	for control: CanvasItem in [joystick, dodge_button, attack_button, skill_button, main_skill_button, interaction_prompt, menu_button, health_potion_button, mana_potion_button]:
		if control:
			control.visible = false
	interaction_prompt.set_process(false)
	await get_tree().create_timer(1.0).timeout
	if game_over_enabled:
		_build_game_over()


func set_death_info(note: String, retry_text: String) -> void:
	_death_note = note
	_retry_text = retry_text


func _build_game_over() -> void:
	_game_over = Control.new()
	_game_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_game_over)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over.add_child(dim)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over.add_child(box)
	var title := UiStyle.make_label("HAS CAÍDO", 72, Color(1.0, 0.42, 0.38), 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var summary := UiStyle.make_label("Nivel %d  ·  %d enemigos derrotados" % [_player.level.level, _kills], 24, Color.WHITE, 9)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(summary)
	if _death_note != "":
		var note := UiStyle.make_label(_death_note, 22, Color(1.0, 0.8, 0.55), 8)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(note)
	var button := UiStyle.make_button(_retry_text, Color(1.0, 0.74, 0.2), Vector2(360, 84), 32)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void: restart_requested.emit())
	box.add_child(button)
	box.modulate.a = 0.0
	var tween := _game_over.create_tween()
	tween.set_parallel(true)
	tween.tween_property(dim, "color:a", 0.65, 0.5)
	tween.tween_property(box, "modulate:a", 1.0, 0.5)


## Bolsa del templo: la enseña con lo que lleva el héroe (TempleBuilder.map_state).
func set_dungeon_pouch(state: Dictionary) -> void:
	var was := dungeon_pouch.visible
	dungeon_pouch.set_state(state)
	if not was:
		_layout()
