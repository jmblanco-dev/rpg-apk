extends SceneTree
## Recorrido fotográfico del Bosque para la auditoría visual (docs/visual-baseline).
## Sólo mira: usa el juego real (scenes/main/main.tscn) con un guardado aparte y no cambia
## nada del proyecto. Carga el Bosque una vez y fotografía muchos puntos seguidos.
##
##   tools/godot_bg.sh --path . -s res://docs/visual-baseline/herramientas/recorrido.gd -- <lista> <carpeta> [--fresh] [--hud] [--enemies]
##
## <lista>: archivo con una foto por línea: nombre x,z [zoom] (zoom 1 = cámara del juego;
## 1.8 = como `--far` de capture_place). <carpeta>: ruta absoluta donde guardar.
## --fresh: el Bosque todavía gris. --dry: sin resolver el agua del molino. --hud: con el HUD.
## --enemies: con los campamentos (por defecto se quitan para ver sólo el escenario).

const SAVE_BASE := "user://tests/recorrido_"


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var list := FileAccess.open(args[0], FileAccess.READ).get_as_text().split("\n", false)
	var out := args[1]
	DirAccess.make_dir_recursive_absolute(out)
	seed(20261229)
	GameSession.use_storage(SAVE_BASE + str(OS.get_process_id()))
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	if not args.has("--fresh"):
		for quest_id in StoryProgress.REGION_ONE_STORY:
			story.profile.story["done"][quest_id] = true
		for milestone: StringName in StoryFeatures.MILESTONES:
			story.reach(milestone)
		story.set_flag(ChapterFinale.FLAG, true)
		# El bosque acabado: higueras vivas, fogatas encendidas y el agua del molino en marcha.
		var state := RegionState.new(story)
		for i in RegionOne.FIGS.size():
			for k in RegionOne.CORRUPTION.size():
				state.cleanse(k)
			state.restore_fig(i)
		for id: StringName in RegionOne.WAYPOINTS:
			state.discover(id)
		if not args.has("--dry"):
			state.solve(&"sluice")
			for i in SideQuests.CANAL_GATES.size():
				state.open_canal(i)
	story.start_available()
	story.profile.story["seen"] = {}
	story.set_location(RegionOne.FOREST)
	GameSession.save_now()
	Guides.enabled = false
	change_scene_to_file("res://scenes/main/main.tscn")
	for i in 60:
		await process_frame
	var main := current_scene
	var hud := main.get_node("HUD") as CanvasLayer
	var hero := main.get_node("Player") as Player
	var iso := main.get_node("Camera") as IsoCamera
	hero.health.invulnerable = true
	hud.visible = args.has("--hud")
	if not args.has("--enemies"):
		main.get("spawner").call("clear_camps", false)
		main.get("spawner").process_mode = Node.PROCESS_MODE_DISABLED
		for node in get_nodes_in_group(&"enemies"):
			node.queue_free()
	var base := iso.view_height
	for line in list:
		var parts := line.split(" ", false)
		var xz := parts[1].split(",")
		var at := Vector3(float(xz[0]), 0.0, float(xz[1]))
		at.y = Ground.height_at(at)
		var zoom := float(parts[2]) if parts.size() > 2 else 1.0
		hero.global_position = at
		iso.view_height = base * zoom
		iso.size = iso.view_height
		iso.snap_to_target()
		for i in 75:
			hud.get("dialogue").skip_all()
			await process_frame
		var vp := root.get_viewport().get_viewport_rid()
		var info := func(type: int, what: int) -> int: return RenderingServer.viewport_get_render_info(vp, type, what)
		print("FOTO %s | (%.1f, %.1f, %.1f) zoom %.1f | %d triángulos | %d llamadas + %d de sombras" % [parts[0], hero.global_position.x, hero.global_position.y, hero.global_position.z, zoom,
			info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		root.get_viewport().get_texture().get_image().save_png(out.path_join(parts[0] + ".png"))
	GameSession.delete_hero()
	quit()
