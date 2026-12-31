extends SceneTree
## Captura de un lugar del juego tal como lo ve el jugador (fase D): crea un héroe en un
## guardado aparte, lo pone en un lugar con el capítulo 1 terminado y guarda una imagen.
##
##   Godot --path . -s res://tools/preview/capture_place.gd -- <lugar> [x,z] [nombre]
##
## <lugar>: plaza, dunes, forest… (StoryProgress.location()). [x,z]: dónde poner al héroe
## (por defecto, donde aparece). Con `--world` abre además el mapa del mundo; con
## `--fresh`, sólo el prólogo está hecho (la primera vez en el Bosque); con `--prologue`,
## una partida nueva sin nada hecho.
## Conjuntos (v1.0): `--set ID` viste ese conjunto entero (Épico, con su arma avanzada);
## `--bag equipment --slot N` abre la ficha con la pieza de esa ranura elegida;
## `--codex SETS --scroll PX` baja la lista; `--hud open_forge --craft ID|armas` abre «Fabricar».
## Fusión rápida (v1.0): `--loot N` mete N piezas de botín en la mochila (con una en un Set
## guardado, otra con candado y otra afinada); `--hud open_forge --fuse RANURA` deja la forja
## en «Fusionar» con una pieza de esa ranura, y con `--quick` abre la fusión rápida o con
## `--raise` «subir de un toque». `--bag equipment --pick-bag RANURA [--lock]` elige en la ficha
## una pieza de la mochila (y le pone el candado); `--bag equipment --quick-sell` abre la venta rápida.
## Sendas (v1.0): `--senda ID` pone el arma de esa senda con su habilidad, su regla y su forma,
## dos muñecos delante con el estado de la senda y la forma recién lanzada (con `--still`,
## sin lanzarla: sólo los estados y las cargas de la regla en el HUD).
## Final del capítulo (v1.0): `--idle` deja la partida sin misión en curso y con la llegada a
## las Dunas hecha: se ve el objetivo «en calma» de la Plaza, el Bosque y las Dunas.
## `--scene gate|fig|stag|sentinel [--at S]` (v1.3): lanza esa escena y hace la foto S segundos
## después (la del Centinela: `barrow 3,-12 --flag r1_barrow_lit=31 --scene sentinel`).
## `--tide N [--tide-result] [--tide-choice] [--tide-bless] [--tide-week N] [--tide-board]` (v1.4): en la torre, una subida
## en el piso N; su tarjeta de resultado; la elección de bendición; con bendiciones ya tomadas; semana fija.
## `--flame` (v1.2): en el Túmulo de ceniza, con la llama en la mano.
## `--sluices` (v1.0.1): sube las compuertas y gira las palancas, y dice si su malla las sigue.
## `--census` (v1.0.1): qué hay dentro de la cámara y en cuántas pasadas, por rama y material.
## `--motion` (v1.0.1): seis fotos sin interfaz cada 0,25 s y cuánto cambia la imagen.
## Con `--level-up`, empezando en el destello de subir de nivel.
## Interfaz (v1.0.1): `--talk ID` abre un diálogo con ese personaje; `--notice`, un aviso lateral.
## Sale en .preview/place_<nombre>.png. Sin --headless (no dibujaría).

const SAVE_DIR := "user://tests/capture_save"
const OUT := "res://.preview/"
## Opciones que llevan valor detrás (ese valor no es el nombre de la captura).
const VALUE_OPTIONS := ["--tide", "--tide-week", "--scene", "--at", "--talk", "--loot", "--fuse", "--pick-bag", "--quality", "--size", "--level", "--bag", "--codex", "--hud", "--flag", "--floor", "--boss", "--hide", "--pin", "--set", "--craft", "--slot", "--scroll", "--branch", "--talent", "--invest", "--senda"]
## Arma avanzada del Bosque de cada estilo (--set la pone con el conjunto).
const SET_WEAPONS := {WeaponData.Style.SWORD_SHIELD: &"antler_aegis", WeaponData.Style.GREATSWORD: &"ember_cleaver", WeaponData.Style.DAGGERS: &"bark_fangs", WeaponData.Style.STAFF: &"sap_staff", WeaponData.Style.BOW: &"ivy_bow"}


## Arma básica de cada rama, para --senda.
const SENDA_WEAPONS := {"sw": &"knight_sword", "gs": &"greatsword", "dg": &"twin_daggers", "st": &"arcane_staff", "bw": &"hunter_bow"}


## --senda: el héroe con esa senda en combate contra dos muñecos de práctica.
func _stage_senda(main: Node, senda_id: StringName, still: bool) -> void:
	var hero := main.get_node("Player") as Player
	var progression := hero.progression
	var senda := progression.catalog.senda(senda_id)
	var prefix := String(senda_id).get_slice("_", 0)
	var weapon: StringName = SENDA_WEAPONS[prefix]
	if progression.inventory.find_in_bag(weapon) == null and progression.profile.equipped_weapon != String(weapon):
		progression.inventory.add(GearItem.create(weapon))
	progression.equip_weapon(weapon)
	var skill_node: TalentData = null
	for talent in progression.catalog.talents:
		if talent.is_skill_node() and talent.path == senda.path and talent.required_path_points == 3:
			skill_node = talent
	progression.profile.talents.clear()
	for id: StringName in [skill_node.id, StringName("%s_rule" % senda_id), StringName("%s_form1" % senda_id)]:
		progression.profile.talents[String(id)] = 1
	progression.talents.changed.emit()
	progression.select_skill(senda.path, 0, skill_node.unlocks_skill)
	for node in get_nodes_in_group(&"enemies"):
		node.queue_free()
	main.get("spawner").set_process(false)
	main.get("spawner").set_physics_process(false)
	hero.facing = Vector3(0.7, 0, 0.7).normalized()
	var front := hero.global_position + hero.facing * 3.0
	var dummies: Array[Enemy] = []
	for offset: Vector3 in [Vector3.ZERO, Vector3(1.6, 0, -1.4)]:
		var dummy := (load("res://scenes/enemies/training_dummy.tscn") as PackedScene).instantiate() as Enemy
		main.add_child(dummy)
		dummy.global_position = front + offset
		dummies.append(dummy)
	for i in 10:
		await physics_frame
	hero.combat.target = dummies[0]
	# Sin el cartel de «¡Nivel N!» de --level tapando la escena.
	(main.get_node("HUD").get("banner") as CanvasItem).visible = false
	# El estado de la senda y las cargas de su regla, como en mitad de una pelea.
	var rules := hero.sendas
	match senda_id:
		SendaRules.JUICIO:
			rules.on_block(dummies[0].global_position)
		SendaRules.SOMBRA:
			rules.on_dodge()
		SendaRules.HALCON:
			for i in 3:
				hero.combat.deal_damage(dummies[0], 1.0, 0.0, hero.global_position)
		SendaRules.ZARZA, SendaRules.COLOSO, SendaRules.ASCUA:
			for i in 2:
				hero.combat.deal_damage(dummies[0], 1.0, 0.0, hero.global_position)
			hero.combat.deal_damage(dummies[1], 1.0, 0.0, hero.global_position)
		SendaRules.VENENO:
			for i in 4:
				hero.combat.deal_damage(dummies[0], 1.0, 0.0, hero.global_position)
				for k in 12:
					await physics_frame
			hero.combat.deal_damage(dummies[1], 1.0, 0.0, hero.global_position)
		SendaRules.ESCARCHA:
			hero.combat.apply_status(dummies[0], EnemyStatus.Kind.CHILL, 3)
			hero.combat.apply_status(dummies[1], EnemyStatus.Kind.CHILL, 2)
		SendaRules.FURIA:
			hero.health.take_damage(roundi(hero.health.max_health * 0.55))
			if still:
				for i in 50:
					await physics_frame
				hero.combat.deal_damage(dummies[0], 1.0, 0.0, hero.global_position)
		SendaRules.BALUARTE:
			if still:
				rules.on_block(dummies[0].global_position)
	if not still:
		hero.energy = hero.get_max_energy()
		hero.request_skill(PlayerSkill.Slot.SECONDARY)
		# La foto, con el efecto de la forma en pantalla.
		for i in 34:
			await physics_frame
	else:
		for i in 2 if senda_id in [SendaRules.BALUARTE, SendaRules.FURIA] else 20:
			await physics_frame
	for i in 3:
		await process_frame
		RenderingServer.force_draw(false, 0.0)


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	# --wide: pantalla de móvil alargada (unos 19,5:9) en vez de 16:9.
	# --size AxB: otra pantalla (p. ej. 1600x720 para 20:9 o 960x720 para una tableta 4:3).
	var size_at := args.find("--size")
	var window_size := Vector2i(1540, 720) if args.has("--wide") else Vector2i.ZERO
	if size_at >= 0 and size_at + 1 < args.size():
		var dims := args[size_at + 1].split("x")
		window_size = Vector2i(int(dims[0]), int(dims[1]))
	if window_size != Vector2i.ZERO:
		DisplayServer.window_set_size(window_size)
		for i in 3:
			await process_frame
	var place := args[0] if args.size() > 0 else "plaza"
	var at := Vector3.INF
	if args.size() > 1 and args[1].contains(","):
		var parts := args[1].split(",")
		at = Vector3(float(parts[0]), 0.0, float(parts[1]))
	var label := place
	# El nombre es el último argumento suelto: no cuentan los valores de las opciones.
	for k in range(1, args.size()):
		var arg := args[k]
		var is_value := args[k - 1].begins_with("--") and args[k - 1] in VALUE_OPTIONS
		if not arg.contains(",") and not arg.begins_with("--") and not arg.begins_with("r1_") and not is_value:
			label = arg
	var world := args.has("--world")
	# --quality low|medium|high: la calidad gráfica de Ajustes (se aplica al montar la escena).
	var quality_at := args.find("--quality")
	if quality_at >= 0 and quality_at + 1 < args.size():
		GameSettings.ensure_loaded()
		GameSettings.quality = {"low": GameSettings.Quality.LOW, "medium": GameSettings.Quality.MEDIUM, "high": GameSettings.Quality.HIGH}[args[quality_at + 1]]
	GameSession.use_storage(SAVE_DIR)
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	# --prologue: partida recién creada, sin nada hecho (el claro del prólogo).
	var prologue := args.has("--prologue")
	if not prologue:
		for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
			story.profile.story["done"][String(quest_id)] = true
	# --fresh: sólo el prólogo hecho (la primera vez en el Bosque).
	if not args.has("--fresh") and not prologue:
		for quest_id in StoryProgress.REGION_ONE_STORY:
			story.profile.story["done"][quest_id] = true
		for milestone: StringName in StoryFeatures.MILESTONES:
			story.reach(milestone)
	# --dragon (v0.82.0): el Ciervo vencido y «El latido bajo el templo» hecha (la
	# Hondonada abierta y el Draco semanal disponible).
	if args.has("--dragon"):
		GameSession.progression.profile.boss_kills["ash_stag"] = 1
		story.profile.story["done"]["r1_dragon"] = true
	# --flag NOMBRE (repetible): pone esa bandera de la historia (r1_puzzle_sluice…).
	# Con NOMBRE=valor, ese valor (entero, o texto si no lo es): r1_sap=1, r1_live_root=sp_store.
	for k in args.size() - 1:
		if args[k] == "--flag":
			var pair := args[k + 1].split("=")
			if pair.size() == 2:
				story.set_flag(pair[0], int(pair[1]) if pair[1].is_valid_int() else pair[1])
			else:
				story.set_flag(args[k + 1], true)
	# --floor N: piso del templo en el que se aparece.
	var floor_at := args.find("--floor")
	if floor_at >= 0 and floor_at + 1 < args.size():
		story.set_flag("r1_floor", int(args[floor_at + 1]))
	if not prologue:
		story.start_available()
		# --idle (v1.0): ninguna misión en curso y la llegada a las Dunas ya hecha, para ver
		# el objetivo de pantalla «en calma» de cada lugar con el capítulo acabado.
		if args.has("--idle"):
			story.profile.story["active"].clear()
			story.profile.story["done"]["r2_arrival"] = true
		for key: String in ["seen"]:
			story.profile.story[key] = {}
		story.set_location(place)
	GameSession.save_now()
	change_scene_to_file("res://scenes/main/main.tscn")
	for i in 90:
		await process_frame
	var main := current_scene
	# --quiet: salta los diálogos también con --seq.
	var skip := not args.has("--seq") or args.has("--quiet")
	if skip and main.has_node("HUD"):
		main.get_node("HUD").dialogue.skip_all()
	if at.is_finite():
		var player := main.get_node("Player") as Player
		player.global_position = at
		(main.get_node("Camera") as IsoCamera).snap_to_target()
	# --far: la cámara más alta (ver un edificio entero).
	if args.has("--far"):
		var iso := main.get_node("Camera") as IsoCamera
		iso.view_height *= 1.8
		iso.size = iso.view_height
		iso.snap_to_target()
	for i in 40:
		await process_frame
		if skip and main.has_node("HUD"):
			main.get_node("HUD").dialogue.skip_all()
	# --walk: el héroe recorre unos metros en zigzag antes de la foto (huellas, hierba).
	if args.has("--walk"):
		var player := main.get_node("Player") as Player
		var start := player.global_position
		for i in 70:
			player.global_position = start + Vector3(i * 0.06, 0, sin(i * 0.08) * 0.8)
			await physics_frame
			await process_frame
	# --pin X,Z (v0.78.0): tu marca ahí, y unos cofres y miradores ya hechos.
	var pin_at := args.find("--pin")
	if pin_at >= 0 and pin_at + 1 < args.size():
		var pin_xz := args[pin_at + 1].split(",")
		var pin_story := (main.get_node("Player") as Player).progression.story
		MapPin.toggle(main.get_node("Arena"), pin_story, MapPin.key_here(main), Vector3(float(pin_xz[0]), 0, float(pin_xz[1])))
		var pin_region := main.get("region") as RegionDirector
		if pin_region:
			for chest_id: StringName in RegionOne.here(RegionOne.CHESTS, pin_region.place, pin_region.floor_here).slice(0, 12):
				pin_region.state.open_chest(chest_id)
			for lookout_id: StringName in SideQuests.LOOKOUTS.keys().slice(0, 3):
				pin_region.state.find_lookout(lookout_id)
	# --map: abre el mapa grande.
	if args.has("--map"):
		main.get_node("HUD").open_map()
		for i in 10:
			await process_frame
	# --offer: recoge un arma épica de su tipo y sale la oferta de «Equipar».
	if args.has("--offer"):
		var hero := main.get_node("Player") as Player
		var current := hero.progression.inventory.get_weapon()
		var item := GearItem.create(current.id, WeaponQuality.Grade.EPIC)
		hero.progression.inventory.add(item)
		var kept: Array[GearItem] = [item]
		main.get_node("HUD").quick_equip.offer(kept)
		for i in 30:
			await process_frame
	# --level N: sube al héroe hasta ese nivel antes de abrir menús (talentos, atributos).
	var level_at := args.find("--level")
	if level_at >= 0 and level_at + 1 < args.size():
		var hero := main.get_node("Player") as Player
		for i in 200:
			if hero.progression.profile.level >= int(args[level_at + 1]):
				break
			hero.progression.grant_xp(500)
		for i in 30:
			await process_frame
			if main.has_node("HUD"):
				main.get_node("HUD").dialogue.skip_all()
	# --set ID (v1.0): el héroe lleva ese conjunto entero, Épico, con el arma avanzada de su
	# estilo si es un conjunto avanzado (para ver su efecto, sus adornos y su aura).
	var set_at := args.find("--set")
	if set_at >= 0 and set_at + 1 < args.size():
		var wearer := main.get_node("Player") as Player
		var gear_set := GearSetCatalog.get_default().find(StringName(args[set_at + 1]))
		# Copia: Array(x) devuelve el mismo arreglo, y añadirle el arma cambiaría el conjunto.
		var ids: Array = gear_set.pieces.duplicate()
		if gear_set.advanced:
			ids.append(SET_WEAPONS[gear_set.style])
		for id: StringName in ids:
			var item := GearItem.create(id, WeaponQuality.Grade.EPIC, "", wearer.progression.profile.level)
			wearer.progression.inventory.add(item)
			wearer.progression.equip_item(item)
		for i in 10:
			await process_frame
	# --loot N: botín de N enemigos con pieza (mismas probabilidades que el juego), y lo que
	# la forja no debe tocar: una pieza de un Set guardado, una con candado y una afinada.
	var loot_at := args.find("--loot")
	if loot_at >= 0 and loot_at + 1 < args.size():
		var looter := (main.get_node("Player") as Player).progression
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261228
		var ids := LootRoll.all_gear_ids()
		for i in int(args[loot_at + 1]):
			var roll := rng.randf() * 100.0
			var grade := 0 if roll < 70.0 else (1 if roll < 94.0 else (2 if roll < 99.0 else 3))
			looter.inventory.add(GearItem.create(ids[rng.randi_range(0, ids.size() - 1)], grade, "", rng.randi_range(6, looter.profile.level)))
		var plain: Array[GearItem] = []
		for item in looter.inventory.bag:
			if item.quality == WeaponQuality.Grade.UNCOMMON and not GearSpares.is_named(item):
				plain.append(item)
		if plain.size() >= 3:
			var worn := looter.inventory.get_equipped(plain[0].slot())
			looter.inventory.equip(plain[0])
			looter.sets.save(-1, "Tanque")
			if worn:
				looter.inventory.equip(worn)
			else:
				looter.inventory.unequip(plain[0].slot())
			looter.inventory.set_locked(plain[1], true)
			plain[2].set_tuning(0, GearTuning.allowed_for(plain[2])[0])
			looter.inventory.item_changed(plain[2])
	# --bag [pestaña]: mochila con un arma de cada calidad, y la ficha abierta en esa
	# pestaña (por defecto la de equipo), para ver iconos y marcos.
	var bag_at := args.find("--bag")
	if bag_at >= 0:
		var player := main.get_node("Player") as Player
		var ids := [&"knight_sword", &"greatsword", &"twin_daggers", &"arcane_staff", &"hunter_bow", &"bark_fangs"]
		for grade in WeaponQuality.Grade.size():
			player.progression.inventory.add(GearItem.create(ids[grade % ids.size()], grade))
		var tab_name := args[bag_at + 1].to_upper() if bag_at + 1 < args.size() and not args[bag_at + 1].begins_with("-") else "EQUIPMENT"
		if tab_name == "SETS":
			# Un set guardado para ver una tarjeta llena junto a las vacías.
			player.progression.sets.save(-1, "Pícara veloz")
		if args.find("--hud") < 0:
			var sheet: CharacterSheet = main.get_node("HUD").call("open_character_sheet", CharacterSheet.Tab.get(tab_name, 0))
			# --slot N (v1.0): con la ficha en Equipo, elige la pieza puesta en esa ranura.
			var slot_at := args.find("--slot")
			if sheet and slot_at >= 0 and slot_at + 1 < args.size():
				sheet.equipment_tab.select_slot(int(args[slot_at + 1]))
			# --pick-bag N (v1.0): elige la mejor pieza de la mochila de esa ranura; con --lock
			# le pone el candado (se ve su marca y el botón encendido).
			var pick_at := args.find("--pick-bag")
			if sheet and pick_at >= 0 and pick_at + 1 < args.size():
				var picked: GearItem = null
				for item in player.progression.inventory.bag:
					if item.slot() == int(args[pick_at + 1]) and (picked == null or item.quality > picked.quality):
						picked = item
				if picked:
					sheet.equipment_tab.select_bag_item(picked)
					if args.has("--lock"):
						sheet.equipment_tab.toggle_lock()
			# --quick-sell (v1.0): abre la venta rápida sobre la mochila.
			if sheet and args.has("--quick-sell"):
				sheet.equipment_tab.open_quick_sell().choose(WeaponQuality.Grade.UNCOMMON)
			# --branch N [--talent ID] (v1.0): con la ficha en Talentos, abre la rama de ese
			# estilo de arma (0 espada … 4 arco) y, si se da, elige un talento.
			var branch_at := args.find("--branch")
			if sheet and branch_at >= 0 and branch_at + 1 < args.size():
				sheet.talents_tab.open_path(int(args[branch_at + 1]))
				# --invest id,id… aprende antes esos talentos (con puntos de sobra).
				var invest_at := args.find("--invest")
				if invest_at >= 0 and invest_at + 1 < args.size():
					player.progression.profile.bonus_talent_points += 40
					for id in args[invest_at + 1].split(","):
						var problem: String = player.progression.invest_talent(StringName(id))
						if problem != "":
							print("--invest %s: %s" % [id, problem])
				var talent_at := args.find("--talent")
				if talent_at >= 0 and talent_at + 1 < args.size():
					sheet.talents_tab.select_talent(StringName(args[talent_at + 1]))
				if args.has("--sendas"):
					sheet.talents_tab.open_senda_choice(int(args[branch_at + 1]))
			await create_timer(0.8, true, false, true).timeout
			# macOS puede no haber dibujado la ventana mientras tanto: se fuerza.
			for i in 4:
				await process_frame
				RenderingServer.force_draw(false, 0.0)
	# --codex SECCIÓN (v0.76.0): abre el Códice en esa sección (DIARY, ENEMIES…).
	var codex_at := args.find("--codex")
	if codex_at >= 0 and codex_at + 1 < args.size():
		var codex: Node = main.get_node("HUD").call("open_codex", CodexScreen.Section.get(args[codex_at + 1].to_upper(), 0))
		await create_timer(0.8, true, false, true).timeout
		# --scroll PX (v1.0): baja la lista del Códice esos píxeles (para ver el final).
		var scroll_at := args.find("--scroll")
		if codex and scroll_at >= 0 and scroll_at + 1 < args.size():
			for node in codex.find_children("*", "ScrollContainer", true, false):
				(node as ScrollContainer).scroll_vertical = int(args[scroll_at + 1])
		for i in 4:
			await process_frame
			RenderingServer.force_draw(false, 0.0)
	# --chapter (v0.76.0): la pantalla «Capítulo 1 completado» con un resumen de ejemplo.
	if args.has("--chapter"):
		var chapter_story := main.get("story") as StoryProgress
		chapter_story.set_flag(ChapterFinale.TIME, 7420.0)
		for i in 214:
			ChapterFinale.count(chapter_story, ChapterFinale.KILLS)
		var chapter := ChapterScreen.new()
		main.get_node("HUD").add_child(chapter)
		chapter.open(1, "El bosque sin color", ChapterFinale.summary(chapter_story, RegionState.new(chapter_story), (main.get_node("Player") as Player).progression))
		await create_timer(0.8, true, false, true).timeout
		for i in 4:
			await process_frame
			RenderingServer.force_draw(false, 0.0)
	# --boss ID (v0.76.0): ese jefe delante, a media vida y en su segunda fase.
	var senda_at := args.find("--senda")
	if senda_at >= 0 and senda_at + 1 < args.size():
		await _stage_senda(main, StringName(args[senda_at + 1]), args.has("--still"))
	var boss_at := args.find("--boss")
	if boss_at >= 0 and boss_at + 1 < args.size():
		var hero := main.get_node("Player") as Player
		var boss: Enemy = main.get("spawner").spawn_special(load("res://scenes/enemies/%s.tscn" % args[boss_at + 1]), 0.0, hero.global_position + Vector3(4, 0, -3), false)
		await create_timer(0.3, true, false, true).timeout
		main.get_node("HUD").boss_bar.show_boss(boss)
		boss.take_hit(roundi(boss.health.max_health * 0.55), hero.global_position, 0.0, false)
		boss.boss_phase.rain(hero.global_position)
		await create_timer(0.6, true, false, true).timeout
	# --elite (v0.77.0): un élite de cada rasgo en fila delante del héroe.
	if args.has("--elite"):
		var elite_hero := main.get_node("Player") as Player
		var elite_spawner := main.get("spawner") as EnemySpawner
		var kinds := [&"wolf", &"slime", &"wraith", &"wolf", &"slime"]
		var affixes := EliteAffix.AFFIXES.keys()
		for k in affixes.size():
			var elite_scene: PackedScene = elite_spawner.camp_scenes.get(kinds[k])
			if elite_scene == null:
				continue
			var elite_enemy := elite_scene.instantiate() as Enemy
			elite_enemy.data = EliteAffix.make_data(elite_enemy.data, affixes[k])
			elite_spawner.add_extra(elite_enemy, elite_hero.global_position + Vector3(-5.0 + k * 2.6, 0, -2.5))
		await create_timer(1.2, true, false, true).timeout
		for node in main.get_tree().get_nodes_in_group(&"enemies"):
			var elite_node := (node as Enemy).elite
			if elite_node and elite_node.id == EliteAffix.VENOM:
				elite_node.drop_pool(elite_node.enemy.global_position + Vector3(0, 0, 1.4))
		await create_timer(0.3, true, false, true).timeout
	# --rich: oro, gemas y 40 de cada material (forja, botica, cofres).
	if args.has("--rich"):
		var wallet := (main.get_node("Player") as Player).progression.wallet
		wallet.add_gold(25000)
		wallet.add_gems(1200)
		for material in MaterialCatalog.get_default().materials:
			wallet.add_material(material.id, 40)
	# --hud <método>: abre esa pantalla del HUD (open_settings, open_menu…) antes de la foto.
	var hud_at := args.find("--hud")
	if hud_at >= 0 and hud_at + 1 < args.size():
		var opened = main.get_node("HUD").call(args[hud_at + 1])
		# Sin guías encima de la pantalla (la primera vez que se abre, la forja guía).
		await process_frame
		var hud_guides = main.get_node("HUD").get("guides")
		if hud_guides and hud_guides.current != &"":
			hud_guides.skip()
		# --craft [conjunto] (v1.0): la forja en «Fabricar», en las armas ("armas") o en las
		# piezas de ese conjunto avanzado.
		var craft_at := args.find("--craft")
		if craft_at >= 0 and craft_at + 1 < args.size() and opened is ForgeScreen:
			opened.set_mode(ForgeScreen.Mode.CRAFT)
			opened.choose_craft_group(&"" if args[craft_at + 1] == "armas" else StringName(args[craft_at + 1]))
		# --fuse RANURA (v1.0): la forja en «Fusionar» con una pieza de la mochila de esa
		# ranura (si hay, una Común de conjunto). --quick abre la fusión rápida; --raise,
		# «subir de un toque» para esa pieza.
		var fuse_at := args.find("--fuse")
		if fuse_at >= 0 and fuse_at + 1 < args.size() and opened is ForgeScreen:
			var forge_hero := (main.get_node("Player") as Player).progression
			var base: GearItem = null
			for item in forge_hero.inventory.bag:
				if item.slot() != int(args[fuse_at + 1]) or item.quality > WeaponQuality.Grade.UNCOMMON:
					continue
				if base == null or (GearSetCatalog.get_default().for_item(item.id) != null and GearSetCatalog.get_default().for_item(base.id) == null):
					base = item
			opened.set_mode(ForgeScreen.Mode.FUSION)
			if base:
				opened.select(base)
			if args.has("--quick"):
				opened.open_quick_fusion()
			elif args.has("--raise"):
				opened.open_quick_fusion(opened.selected)
		# --confirm: pulsa la acción principal de la pantalla (forja: subir nivel) y
		# saca la foto en mitad de su efecto.
		# En la tienda abre el cofre mágico y saca la foto cuando aparece la pieza.
		if args.has("--confirm") and opened and opened.has_method("open_chest"):
			await create_timer(0.5, true, false, true).timeout
			opened.call("open_chest", &"magic")
			await create_timer(1.6, true, false, true).timeout
			Engine.time_scale = 0.05
		elif args.has("--confirm") and opened and opened.has_method("confirm"):
			await create_timer(0.8, true, false, true).timeout
			Engine.time_scale = 0.08  # el efecto dura menos que lo que tarda la foto
			opened.call("confirm")
			await create_timer(0.15, true, false, true).timeout
			for i in 2:
				await process_frame
				RenderingServer.force_draw(false, 0.0)
		await create_timer(0.8, true, false, true).timeout
		# macOS puede no haber dibujado la ventana mientras tanto: se fuerza.
		for i in 4:
			await process_frame
			RenderingServer.force_draw(false, 0.0)
	if world:
		main.call("open_world_travel")
		for i in 10:
			await process_frame
	# --talk ID: ese personaje habla (StorySpeakers) y la foto sale con la frase entera.
	# --notice: un aviso lateral recién llegado, con el objetivo en dos líneas.
	var talk_at := args.find("--talk")
	if talk_at >= 0 and talk_at + 1 < args.size():
		skip = false
		var box: DialogueBox = main.get_node("HUD").dialogue
		box.skip_all()
		box.play([DialogueLine.make(StringName(args[talk_at + 1]), "El bosque guarda memoria de cada paso. Escúchalo antes de seguir: siempre avisa a quien sabe pararse.")] as Array[DialogueLine])
		box.advance()
		await create_timer(0.4, true, false, true).timeout
	if args.has("--notice"):
		var notice_hud: Hud = main.get_node("HUD")
		notice_hud.set_objective("Ve al círculo de la Penumbra (suroeste del Claro)")
		notice_hud.show_notice("Nueva misión", "El latido bajo el templo")
		await create_timer(0.6, true, false, true).timeout
	# --hide <nombre>: oculta ese nodo (y los que se llamen igual) antes de medir.
	var hide_at := args.find("--hide")
	if hide_at >= 0 and hide_at + 1 < args.size():
		for node in main.find_children(args[hide_at + 1], "Node3D", true, false):
			(node as Node3D).visible = false
		for i in 3:
			await process_frame
	# --restore: vuelve el color (el bosque entero desde Rama, o el claro del prólogo desde
	# el héroe) y espera un poco antes de la foto. Con --fresh o --prologue, para que haya
	# Penumbra que quitar; con --seq se ve la onda avanzar.
	if args.has("--restore"):
		var arena: Node = main.get("arena")
		if arena.has_method("restore_forest"):
			arena.call("restore_forest", true)
		elif arena.has_method("restore"):
			arena.call("restore", (main.get_node("Player") as Node3D).global_position, true)
		else:
			RestoreWave.play((main.get_node("Player") as Node3D).global_position, 24.0, 3.0, 1.0)
		await create_timer(1.2, true, false, true).timeout
	# --breakdown: cuánto pesa cada parte de la escena (la oculta y mide la diferencia).
	if args.has("--census"):
		_census(main)
	if args.has("--breakdown"):
		await _breakdown(main)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# --seq: además, una captura cada segundo durante 8 s (para efectos que pasan).
	# --flame (v1.2): en el Túmulo de ceniza, con la llama en la mano.
	if args.has("--flame") and main.get("region") and main.region.barrow_play and main.region.barrow_play.barrow:
		main.region.barrow_play._on_brazier(0)
		await create_timer(0.5).timeout
	# --tide N (v1.4): en la Torre de la Marea, una subida ya en el piso N; con --tide-result,
	# la tarjeta de resultado tras caer en ese piso.
	if args.has("--tide-board") and main.get("region") and main.region.tide_play.tide:
		var tale: StoryProgress = main.story
		TideTower.record_week(tale, 12, 734.0)
		for rival: Array in [["Ana", 17, 1100.0], ["Bruno el Largo", 12, 690.0], ["Kai", 9, 500.0], ["Marta", 4, 210.0]]:
			TideTower.add_rival(tale, TideTower.make_code(rival[0], TideTower.week(), rival[1], rival[2]))
		main.region.tide_play.open_board()
		await create_timer(0.5).timeout
	var tide_at := args.find("--tide")
	if tide_at >= 0 and main.get("region") and main.region.tide_play.tide:
		var climb: TidePlay = main.region.tide_play
		if args.has("--tide-week"):
			TideTower.week_override = int(args[args.find("--tide-week") + 1])
		climb.start()
		if args.has("--tide-bless"):
			climb.blessings.assign([&"edge", &"edge", &"shell"])
		climb.floor = int(args[tide_at + 1]) - 1
		climb.cleared = climb.floor
		climb.cleared_time = 61.0 * climb.floor
		climb.time = climb.cleared_time
		climb._next_floor(0.1)
		await create_timer(2.4).timeout
		if args.has("--tide-choice"):
			climb._offer_blessing()
			await create_timer(0.6).timeout
		if args.has("--tide-result"):
			climb.finish(false)
			await create_timer(0.8).timeout
	# --scene NOMBRE [--at S] (v1.3): lanza esa escena y hace la foto S segundos después.
	var scene_at := args.find("--scene")
	if scene_at >= 0 and scene_at + 1 < args.size():
		var stage := main.region as RegionDirector
		var actor := main.get_node("Player") as Player
		match args[scene_at + 1]:
			"gate":
				RegionScenes.barrow_gate(stage, func() -> void: (stage.arena as BarrowBuilder).show_gate(true, true))
			"fig":
				var grove := stage.arena as ForestBuilder
				RegionScenes.fig_bloom(stage, RegionOne.FIGS[0], func() -> void:
					grove.restore_fig(0)
					stage._celebrate_color(false))
			"sentinel":
				actor.global_position = RegionOne.BARROW_CRYPT + Vector3(2.0, 0, 1.0)
			"stag":
				var stag: Enemy = main.get("spawner").spawn_special(load("res://scenes/enemies/ash_stag.tscn"), 0.0, actor.global_position + Vector3(-6, 0, -6), false)
				main.get_node("HUD").boss_bar.show_boss(stag)
				RegionScenes.boss_intro(stage, stag, RegionScenes.STAG, "CIERVO DE CENIZA", "Guardián del Cristal de Vida", Color(1.0, 0.55, 0.25))
		var at_at := args.find("--at")
		await create_timer(float(args[at_at + 1]) if at_at >= 0 else 2.0).timeout
	# --sluices (v1.0.1): las compuertas subidas y las palancas a medio girar, y si su malla las sigue.
	if args.has("--sluices"):
		var canal := main.find_child("Arena", true, false).get_node("RigDriver") as ModelMerger.RigDriver
		for pivot in canal.pivots:
			pivot.position.y += 0.6
			pivot.rotation.z -= 0.5
		await process_frame
		await process_frame
		var off := 0
		for k in canal.pivots.size():
			off += int(not canal.skeleton.get_bone_pose(k).is_equal_approx(ModelMerger.relative(canal.pivots[k], canal.model)))
		print("Compuertas y palancas: %d piezas, %d fuera de sitio" % [canal.pivots.size(), off])
	# --motion (v1.0.1): sin interfaz, una captura cada 0,25 s (agua, viento, fuego), y cuánto
	# cambia la imagen de una a otra.
	if args.has("--motion"):
		main.get_node("HUD").dialogue.skip_all()
		(main.get_node("HUD") as CanvasLayer).visible = false
		if args.has("--level-up"):
			CombatFX.level_up((main.get_node("Player") as Node3D).global_position)
		var last: Image = null
		for shot in 6:
			await create_timer(0.25, true, false, true).timeout
			await process_frame
			RenderingServer.force_draw(false, 0.0)
			var still := root.get_viewport().get_texture().get_image()
			still.save_png(ProjectSettings.globalize_path(OUT + "place_%s_%d.png" % [label, shot]))
			var small := still.duplicate() as Image
			small.resize(320, 180, Image.INTERPOLATE_BILINEAR)
			if last:
				var changed := 0
				for y in 180:
					for x in 320:
						var a := small.get_pixel(x, y)
						var b := last.get_pixel(x, y)
						if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.06:
							changed += 1
				print("Movimiento %d: %.1f %% de la imagen" % [shot, changed / 576.0])
			last = small
		GameSession.delete_hero()
		quit()
		return
	var shots := 9 if args.has("--seq") else 1
	for shot in shots:
		if shot > 0:
			await create_timer(1.0, true, false, true).timeout
			if skip and main.has_node("HUD"):
				main.get_node("HUD").dialogue.skip_all()
		# Coste de dibujo (presupuesto en docs/ASSETS.md): mediana de 15 fotogramas, porque
		# las sombras no se dibujan todas en cada uno y un solo fotograma engaña.
		var vp := root.get_viewport().get_viewport_rid()
		var triangles: Array[int] = []
		var calls: Array[int] = []
		var shadow_calls: Array[int] = []
		for i in (1 if args.has("--confirm") else 15):  # --confirm: la foto, sin esperar
			await process_frame
			shadow_calls.append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
			triangles.append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
			calls.append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		triangles.sort()
		calls.sort()
		shadow_calls.sort()
		print("Sombras: %d llamadas de dibujo más (pasada de sombras, mediana)" % shadow_calls[shadow_calls.size() / 2])
		print("Coste: %d triángulos · %d llamadas de dibujo (mediana; %d–%d triángulos)" % [triangles[triangles.size() / 2], calls[calls.size() / 2], triangles[0], triangles[-1]])
		var image := root.get_viewport().get_texture().get_image()
		var name_ := label if shots == 1 else "%s_%d" % [label, shot]
		var path := ProjectSettings.globalize_path(OUT + "place_%s.png" % name_)
		image.save_png(path)
		print("OK  %s" % path)
	GameSession.delete_hero()
	quit()



func _median_cost() -> Vector2i:
	var vp := root.get_viewport().get_viewport_rid()
	var triangles: Array[int] = []
	var calls: Array[int] = []
	for i in 9:
		await process_frame
		triangles.append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
		calls.append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
	triangles.sort()
	calls.sort()
	return Vector2i(triangles[4], calls[4])


## Oculta cada hijo de la escena (y de su constructor de mapa) y apunta lo que baja el
## coste. También las sombras de las luces direccionales.
## --census (v1.0.1): lo que hay dentro de la cámara, sin esconder nada: pasadas (superficies ×
## material, contorno y capa) por malla y material, y a qué rama pertenecen. No depende de que la
## escena se esté quieta, como --breakdown. Es un techo: el motor junta algunas repetidas.
func _census(main: Node) -> void:
	var camera := root.get_viewport().get_camera_3d()
	var planes := camera.get_frustum()
	var arena: Variant = main.get("arena")
	var groups := {}
	var branches := {}
	var total := 0
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var item := node as GeometryInstance3D
		if not item.is_visible_in_tree() or item.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		if item is CPUParticles3D and not (item as CPUParticles3D).emitting:
			continue
		var box := item.global_transform * item.get_aabb()
		if planes.any(func(plane: Plane) -> bool: return plane.is_point_over(box.get_support(-plane.normal))):
			continue
		var mesh: Mesh = null
		if item is MeshInstance3D:
			mesh = (item as MeshInstance3D).mesh
		elif item is MultiMeshInstance3D and (item as MultiMeshInstance3D).multimesh:
			mesh = (item as MultiMeshInstance3D).multimesh.mesh
		elif item is CPUParticles3D:
			mesh = (item as CPUParticles3D).mesh
		var passes := 0
		var materials: PackedStringArray = []
		for surface in (mesh.get_surface_count() if mesh else 1):
			var material: Material = item.material_override
			if material == null and item is MeshInstance3D:
				material = (item as MeshInstance3D).get_active_material(surface)
			elif material == null and mesh:
				material = mesh.surface_get_material(surface)
			while material:
				passes += 1
				materials.append(_material_name(material))
				material = material.next_pass
			if item.material_overlay:
				passes += 1
				materials.append(_material_name(item.material_overlay))
		passes = maxi(passes, 1)
		total += passes
		var branch: Node = item
		while branch.get_parent() and branch.get_parent() != main and branch.get_parent() != arena and branch.get_parent() != root:
			branch = branch.get_parent()
		var branch_key := String(branch.name) if not String(branch.name).begins_with("@") else "(%s suelto)" % branch.get_class()
		branches[branch_key] = int(branches.get(branch_key, 0)) + passes
		var key := "%s · %s · %s" % [branch_key, item.get_class(), " + ".join(materials)]
		var row: Array = groups.get(key, [0, 0, 0])
		var pieces := (item as MultiMeshInstance3D).multimesh.instance_count if item is MultiMeshInstance3D else 1
		groups[key] = [row[0] + passes, row[1] + 1, row[2] + (_mesh_triangles(mesh) * pieces * passes if mesh else 0)]
	print("Censo · %d pasadas dentro de la cámara (techo de llamadas visibles)" % total)
	var names := branches.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return branches[a] > branches[b])
	for name_: String in names.slice(0, 14):
		print("  %3d · %s" % [branches[name_], name_])
	print("Sueltos dentro de la cámara (nodo · dónde · pasadas · sombra):")
	for node in (arena as Node).get_children() if arena is Node else []:
		if not String(node.name).begins_with("@") or node is MultiMeshInstance3D or not (node is Node3D):
			continue
		var inside: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
		if node is MeshInstance3D:
			inside.append(node)
		var seen := 0
		var shadows := 0
		for piece: MeshInstance3D in inside:
			var piece_box := piece.global_transform * piece.get_aabb()
			if piece.mesh == null or not piece.is_visible_in_tree() or planes.any(func(plane: Plane) -> bool: return plane.is_point_over(piece_box.get_support(-plane.normal))):
				continue
			var first := piece.material_override if piece.material_override else piece.get_active_material(0)
			seen += 2 if first and first.next_pass else 1
			shadows += int(piece.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if seen > 0:
			var script_: Script = node.get_script()
			print("  %s · %s · %d pasadas · %d con sombra · %s" % [node.name, (node as Node3D).global_position.snapped(Vector3.ONE * 0.1), seen, shadows, script_.resource_path.get_file() if script_ else node.get_class()])
	print("Proyectan sombra a menos de 26 m del centro de la cámara (rama · nodo · material · tamaño):")
	var middle := (main.get_node("Player") as Node3D).global_position
	for node in main.find_children("*", "GeometryInstance3D", true, false):
		var caster := node as GeometryInstance3D
		if caster.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not caster.is_visible_in_tree() or caster is Label3D:
			continue
		var cast_box := caster.global_transform * caster.get_aabb()
		if cast_box.size.length() < 0.01 or not cast_box.grow(26.0).has_point(middle):
			continue
		print("  %s/%s · %s · %s" % [String(caster.get_parent().get_parent().name).left(18), String(caster.get_parent().name).left(22) + "/" + String(caster.name).left(26), caster.get_class(), cast_box.size.snapped(Vector3.ONE * 0.1)])
	print("Lotes con viento dentro de la cámara (malla · piezas · triángulos · contorno):")
	for node in main.find_children("*", "MultiMeshInstance3D", true, false):
		var lot := node as MultiMeshInstance3D
		var toon := lot.material_override as ShaderMaterial
		var lot_box := lot.global_transform * lot.get_aabb()
		if toon == null or not lot.is_visible_in_tree() or planes.any(func(plane: Plane) -> bool: return plane.is_point_over(lot_box.get_support(-plane.normal))):
			continue
		var sway: Variant = toon.get_shader_parameter(&"sway")
		if sway != null and float(sway) > 0.0:
			var tris := _mesh_triangles(lot.multimesh.mesh)
			print("  malla %d · %3d piezas · %5d triángulos%s · material #%d · %s" % [lot.multimesh.mesh.get_instance_id() % 997, lot.multimesh.instance_count, tris * lot.multimesh.instance_count, " +contorno" if toon.next_pass else "", toon.get_instance_id() % 997, String(lot.get_parent().name).left(20)])
	print("Por malla y material (triángulos sin contar los niveles de detalle):")
	var keys := groups.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return groups[a][0] > groups[b][0])
	for key: String in keys.slice(0, 26):
		print("  %3d pasadas · %3d nodos · %6d triángulos · %s" % [groups[key][0], groups[key][1], groups[key][2], key.left(150)])


func _material_name(material: Material) -> String:
	if material is ShaderMaterial and (material as ShaderMaterial).shader:
		var path := (material as ShaderMaterial).shader.resource_path
		return (path.get_file().trim_suffix(".gdshader") if path != "" else "shader") + "#%d" % (material.get_instance_id() % 997)
	return material.get_class() + "#%d" % (material.get_instance_id() % 997)


func _breakdown(main: Node) -> void:
	var total: Vector2i = await _median_cost()
	print("Desglose · total %d triángulos · %d llamadas" % [total.x, total.y])
	var parts: Array[Node] = []
	for child in main.get_children():
		parts.append(child)
	var arena: Variant = main.get("arena")
	if arena is Node and arena != main:
		for child in (arena as Node).get_children():
			parts.append(child)
	var rows: Array = []
	for part in parts:
		if not is_instance_valid(part) or not (part is Node3D) or not (part as Node3D).visible:
			continue
		(part as Node3D).visible = false
		var cost: Vector2i = await _median_cost()
		if not is_instance_valid(part):
			continue  # se liberó mientras se medía (un enemigo, un efecto).
		(part as Node3D).visible = true
		var saved := total - cost
		if saved.x > 500 or saved.y > 1:
			rows.append([saved.x, saved.y, String(part.get_path()).trim_prefix(String(main.get_path()) + "/") + _describe(part)])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	# Totales por tipo de malla en los lotes del mapa (piezas × triángulos × pasadas).
	var kinds := {}
	for node in main.find_children("*", "MultiMeshInstance3D", true, false):
		var instance := node as MultiMeshInstance3D
		if not instance.is_visible_in_tree():
			continue
		var mesh := instance.multimesh.mesh
		var passes := 2 if instance.material_override and instance.material_override.next_pass else 1
		var triangles := _mesh_triangles(mesh)
		var key := "%d tri%s" % [triangles, " +contorno" if passes == 2 else ""]
		if not kinds.has(key):
			kinds[key] = [0, 0]
		kinds[key][0] += triangles * instance.multimesh.instance_count * passes
		kinds[key][1] += instance.multimesh.instance_count
	var kind_rows := []
	for key: String in kinds:
		kind_rows.append([kinds[key][0], kinds[key][1], key])
	kind_rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("Por malla (todas las piezas, también fuera de cámara):")
	for row: Array in kind_rows.slice(0, 12):
		print("  %7d triángulos · %4d piezas · %s" % row)
	for row: Array in rows:
		print("  %7d triángulos · %3d llamadas · %s" % row)
	for light in main.find_children("*", "DirectionalLight3D", true, false):
		var directional := light as DirectionalLight3D
		if not directional.shadow_enabled:
			continue
		directional.shadow_enabled = false
		var cost: Vector2i = await _median_cost()
		directional.shadow_enabled = true
		print("  %7d triángulos · %3d llamadas · sombras de %s (%d cortes, %.0f m)" % [total.x - cost.x, total.y - cost.y, directional.name, directional.directional_shadow_mode, directional.directional_shadow_max_distance])


## Qué hay en un lote: malla, triángulos por pieza, piezas y si da sombra.
func _describe(node: Node) -> String:
	if not (node is MultiMeshInstance3D):
		return ""
	var instance := node as MultiMeshInstance3D
	var mesh := instance.multimesh.mesh
	var triangles := _mesh_triangles(mesh)
	var aabb := instance.get_aabb()
	return "  [%s · %d tri × %d · sombra %s · caja %.0fx%.0f m]" % [mesh.resource_name if mesh.resource_name != "" else mesh.get_class(), triangles, instance.multimesh.instance_count, instance.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, aabb.size.x, aabb.size.z]


func _mesh_triangles(mesh: Mesh) -> int:
	var triangles := 0
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		triangles += (indices as PackedInt32Array).size() / 3 if indices != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return triangles
