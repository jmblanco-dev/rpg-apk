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
## Sale en .preview/place_<nombre>.png. Sin --headless (no dibujaría).

const SAVE_DIR := "user://tests/capture_save"
const OUT := "res://.preview/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var place := args[0] if args.size() > 0 else "plaza"
	var at := Vector3.INF
	if args.size() > 1 and args[1].contains(","):
		var parts := args[1].split(",")
		at = Vector3(float(parts[0]), 0.0, float(parts[1]))
	var label := place
	for arg in args.slice(1):
		if not arg.contains(",") and not arg.begins_with("--"):
			label = arg
	var world := args.has("--world")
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
	if not prologue:
		story.start_available()
		for key: String in ["seen"]:
			story.profile.story[key] = {}
		story.set_location(place)
	GameSession.save_now()
	change_scene_to_file("res://scenes/main/main.tscn")
	for i in 90:
		await process_frame
	var main := current_scene
	var skip := not args.has("--seq")
	if skip and main.has_node("HUD"):
		main.get_node("HUD").dialogue.skip_all()
	if at.is_finite():
		var player := main.get_node("Player") as Player
		player.global_position = at
		(main.get_node("Camera") as IsoCamera).snap_to_target()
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
	if world:
		main.call("open_world_travel")
		for i in 10:
			await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# --seq: además, una captura cada segundo durante 8 s (para efectos que pasan).
	var shots := 9 if args.has("--seq") else 1
	for shot in shots:
		if shot > 0:
			await create_timer(1.0, true, false, true).timeout
		# Coste de dibujo (presupuesto en docs/ASSETS.md): mediana de 15 fotogramas, porque
		# las sombras no se dibujan todas en cada uno y un solo fotograma engaña.
		var vp := root.get_viewport().get_viewport_rid()
		var triangles: Array[int] = []
		var calls: Array[int] = []
		for i in 15:
			await process_frame
			triangles.append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
			calls.append(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		triangles.sort()
		calls.sort()
		print("Coste: %d triángulos · %d llamadas de dibujo (mediana; %d–%d triángulos)" % [triangles[7], calls[7], triangles[0], triangles[14]])
		var image := root.get_viewport().get_texture().get_image()
		var name_ := label if shots == 1 else "%s_%d" % [label, shot]
		var path := ProjectSettings.globalize_path(OUT + "place_%s.png" % name_)
		image.save_png(path)
		print("OK  %s" % path)
	GameSession.delete_hero()
	quit()
