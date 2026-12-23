extends SceneTree
## Hoja de fotogramas de un combate, para revisar golpes y efectos como los ve el jugador:
## el héroe junto a un muñeco de la Plaza con el arma pedida, atacando sin parar.
##
##   Godot --path . -s res://tools/preview/capture_combat.gd -- <arma> [skill|main] [--every N] [--frames N]
##
## <arma>: id de resources/weapons (knight_sword, greatsword, twin_daggers, arcane_staff,
## hunter_bow…). Con `skill` o `main` usa esa habilidad en vez del ataque básico.
## Sale en .preview/combat_<arma>[_<habilidad>].png: un recorte alrededor del héroe cada
## N fotogramas de física (por defecto 3), en una rejilla (`--wide`: recorte el doble de
## grande). Sin --headless.

const SAVE_DIR := "user://tests/capture_combat"
const OUT := "res://.preview/"
const CELL := Vector2i(420, 300)
const COLUMNS := 6


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var weapon_id := StringName(args[0]) if args.size() > 0 else &"knight_sword"
	var mode := ""
	for arg in args.slice(1):
		if arg in ["skill", "main"]:
			mode = arg
	var every := _int_arg(args, "--every", 3)
	var count := _int_arg(args, "--frames", 24)
	GameSession.use_storage(SAVE_DIR)
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	for milestone: StringName in StoryFeatures.MILESTONES:
		story.reach(milestone)
	story.profile.story["seen"] = {}
	story.set_location(StoryProgress.PLAZA)
	GameSession.save_now()
	Guides.enabled = false
	change_scene_to_file("res://scenes/main/main.tscn")
	for i in 60:
		await process_frame
	var main := current_scene
	var hud := main.get_node("HUD") as Hud
	hud.dialogue.skip_all()
	var player := main.get_node("Player") as Player
	if player.progression.inventory.find_in_bag(weapon_id) == null and player.progression.profile.equipped_weapon != String(weapon_id):
		player.progression.inventory.add(GearItem.create(weapon_id))
	player.progression.equip_weapon(weapon_id)
	# Junto al primer muñeco, mirándolo.
	var dummy_at: Vector3 = (main.get("arena") as ArenaBuilder).training_dummy_points()[1]
	var data := player.equipment.get_weapon_data()
	var gap := clampf(data.attack_range - 0.4, 1.2, 4.5)
	player.global_position = dummy_at + Vector3(gap * 0.7, 0, gap * 0.7)
	# --enemy <id>: un enemigo de verdad (scenes/enemies/<id>.tscn) entre el héroe y el
	# muñeco, para ver golpes recibidos y muertes. --hurt: el héroe no ataca (le pegan).
	# --loot: fuera del modo entrenamiento, para ver el botín de las bajas.
	if args.has("--loot"):
		main.set("practice", false)
	var enemy_index := args.find("--enemy")
	if enemy_index >= 0 and enemy_index + 1 < args.size():
		var scene := load("res://scenes/enemies/%s.tscn" % args[enemy_index + 1]) as PackedScene
		var foe := scene.instantiate() as Enemy
		main.add_child(foe)
		foe.global_position = player.global_position + (dummy_at - player.global_position).normalized() * minf(gap, 1.6)
		# Con --loot muere al primer golpe (para ver la muerte y el botín sin depender del daño).
		if args.has("--loot"):
			foe.health.current = 1
			# Lo que hace el generador con sus enemigos: avisar a la escena de la baja.
			foe.died.connect(Callable(main, "_on_enemy_killed"))
	(main.get_node("Camera") as IsoCamera).snap_to_target()
	# --spawn: empieza a fotografiar en cuanto aparece el enemigo (para ver cómo sale).
	for i in (2 if args.has("--spawn") else 30):
		await process_frame
		hud.dialogue.skip_all()
	var frames: Array[Image] = []
	if mode == "" and not args.has("--hurt"):
		player.set_attack_pressed(true)
	elif mode == "skill":
		hud.skill_button.pressed.emit()
	else:
		hud.main_skill_button.pressed.emit()
	for shot in count:
		for i in every:
			await physics_frame
			# Un diálogo de historia (primera muerte…) pausaría la captura.
			if hud.dialogue.visible:
				hud.dialogue.skip_all()
		await process_frame
		frames.append(_crop(root.get_viewport().get_texture().get_image(), main, player, args.has("--wide")))
	player.set_attack_pressed(false)
	var rows := ceili(float(frames.size()) / COLUMNS)
	var sheet := Image.create(CELL.x * COLUMNS, CELL.y * rows, false, Image.FORMAT_RGBA8)
	for i in frames.size():
		sheet.blit_rect(frames[i], Rect2i(Vector2i.ZERO, CELL), Vector2i((i % COLUMNS) * CELL.x, (i / COLUMNS) * CELL.y))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var label := String(weapon_id) + ("_" + mode if mode != "" else "") + ("_" + args[enemy_index + 1] if enemy_index >= 0 else "") + ("_hurt" if args.has("--hurt") else "")
	var path := ProjectSettings.globalize_path(OUT + "combat_%s.png" % label)
	sheet.save_png(path)
	print("OK  %s" % path)
	GameSession.delete_hero()
	quit()


## Recorte de CELL alrededor del héroe (en píxeles de la ventana).
func _crop(image: Image, main: Node, player: Player, wide: bool = false) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var cell := CELL * (2 if wide else 1)
	var camera := main.get_node("Camera") as Camera3D
	var at := camera.unproject_position(player.global_position + Vector3(0, 0.8, 0))
	var scale := Vector2(image.get_size()) / root.get_viewport().get_visible_rect().size
	var center := Vector2i(at * scale)
	var origin := (center - cell / 2).clamp(Vector2i.ZERO, image.get_size() - cell)
	var region := image.get_region(Rect2i(origin, cell))
	if wide:
		region.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
	return region


func _int_arg(args: PackedStringArray, name: String, fallback: int) -> int:
	var index := args.find(name)
	return int(args[index + 1]) if index >= 0 and index + 1 < args.size() else fallback
