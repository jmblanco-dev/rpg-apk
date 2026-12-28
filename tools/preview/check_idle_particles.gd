extends SceneTree
## Emisores de partículas apagados: ¿los dibuja el motor?, ¿con qué datos? (AUDIT §52)
##
## Un CPUParticles3D que nace apagado tiene su búfer de instancias sin escribir y todas las
## instancias visibles; en Vulkan ese búfer trae restos de memoria liberada y se dibuja como
## láminas de luz enormes. ParticleGuard lo evita; esto lo comprueba con el renderizador de
## verdad (sin ventana no hay búferes que leer), entrando y saliendo de la cueva para que la
## memoria se reutilice.
##
##   tools/godot_bg.sh --rendering-driver vulkan --rendering-method mobile --path . \
##       -s res://tools/preview/check_idle_particles.gd [-- --shots]
##
## Con Vulkan (el driver de Android; en Mac va sobre MoltenVK) es donde aparece la basura:
## con Metal la memoria nueva llega a cero y nunca se ve. Con `--shots` guarda además una
## captura de cada sitio en .preview/idle_<ronda>_<sitio>.png y dice cuánta pantalla quedó
## casi blanca. Sale con 1 si algún emisor apagado se dibuja o si una captura sale quemada.

const SAVE_DIR := "user://tests/idle_particles"
const OUT := "res://.preview/"
const ROUNDS := 3
## Sitios del Bosque donde mirar: la salida de la cueva y tres fogatas.
const SPOTS := [["aldea", Vector3.INF], ["cueva", Vector3(-104.7, 0, -16.0)], ["cienaga", Vector3(-25.0, 0, -11.0)],
	["marchito", Vector3(31.0, 0, 40.0)], ["templo", Vector3(-76.0, 0, -84.0)]]
## Más pantalla que esto casi blanca = franja (lo normal es menos del 1 %).
const WASHED := 0.08

var _failed := false


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	DisplayServer.window_set_size(Vector2i(1560, 720))
	_run.call_deferred()


## Emisores apagados que el motor dibujaría y, de ellos, los que tienen datos sin escribir.
func _idle_report(tag: String) -> void:
	var idle := 0
	var drawn := 0
	var dirty := 0
	for node in current_scene.find_children("*", "CPUParticles3D", true, false):
		var particles := node as CPUParticles3D
		if particles.emitting or particles.is_processing_internal():
			continue
		idle += 1
		var multimesh := particles.get_base()
		var visible := RenderingServer.multimesh_get_visible_instances(multimesh)
		var garbage := 0
		for value in RenderingServer.multimesh_get_buffer(multimesh):
			if value != 0.0:
				garbage += 1
		if visible != 0:
			drawn += 1
		if garbage > 0:
			dirty += 1
		if visible != 0 or garbage > 0:
			print("  ✗ %s · visibles %d · %d datos sin escribir" % [current_scene.get_path_to(particles), visible, garbage])
	if drawn > 0 or dirty > 0:
		_failed = true
	print("%s %s: %d emisores apagados, %d se dibujan, %d con datos sin escribir" % ["✗" if drawn > 0 or dirty > 0 else "✓", tag, idle, drawn, dirty])


## Deja pasar fotogramas sin que un diálogo de la historia pare el juego (en pausa la
## cámara no sigue al héroe y la captura saldría de otro sitio).
func _frames(count: int) -> void:
	for i in count:
		var hud := current_scene.get_node_or_null("HUD") if current_scene else null
		if hud and hud.get("dialogue"):
			hud.dialogue.skip_all()
		paused = false
		await process_frame


func _load(location: String) -> void:
	GameSession.progression.story.set_location(location)
	GameSession.save_now()
	change_scene_to_file("res://scenes/main/main.tscn")
	await process_frame
	await _frames(120)
	# Sin enemigos: el héroe se queda quieto en cada sitio y no debe caer por el camino.
	for node in get_nodes_in_group(&"enemies"):
		node.queue_free()
	var spawner := current_scene.get("spawner") as Node
	if spawner:
		spawner.set_process(false)
		spawner.set_physics_process(false)
	await _frames(1)


func _shot(name: String) -> void:
	await _frames(3)
	RenderingServer.force_draw(false, 0.0)
	var image := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	image.save_png(ProjectSettings.globalize_path(OUT + "idle_%s.png" % name))
	var bright := 0
	var total := 0
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			var color := image.get_pixel(x, y)
			total += 1
			if color.r > 0.9 and color.g > 0.9 and color.b > 0.6:
				bright += 1
	var share := float(bright) / total
	if share > WASHED:
		_failed = true
	var hero := current_scene.get_node("Player") as Node3D
	var camera := root.get_viewport().get_camera_3d()
	var framed := camera != null and Vector2(camera.global_position.x - hero.global_position.x, camera.global_position.z - hero.global_position.z).length() < 25.0
	if not framed:
		_failed = true
	print("%s captura %s: %.1f %% de la pantalla casi blanca%s" % ["✗" if share > WASHED or not framed else "✓", name, share * 100.0, "" if framed else " (la cámara no está con el héroe: no vale)"])


func _go(spot: Vector3) -> void:
	var hero := current_scene.get_node("Player") as Player
	hero.global_position = spot
	var arena := current_scene.get_node("Arena")
	if arena.has_method(&"stream_around"):
		arena.call(&"stream_around", hero)
	await _frames(90)


func _run() -> void:
	var shots := "--shots" in OS.get_cmdline_user_args()
	Guides.enabled = false
	GameSession.use_storage(SAVE_DIR)
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	story.start_available()
	print("Driver %s · %s" % [RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_current_rendering_method()])
	for round in ROUNDS:
		await _load(StoryProgress.FOREST)
		_idle_report("ronda %d · bosque" % (round + 1))
		if shots:
			for spot: Array in SPOTS:
				if spot[1] != Vector3.INF:
					await _go(spot[1])
				await _shot("%d_%s" % [round + 1, spot[0]])
		await _load(RegionOne.CAVE)
		_idle_report("ronda %d · cueva" % (round + 1))
	print("Resultado: %s" % ("hay emisores apagados dibujándose" if _failed else "ningún emisor apagado se dibuja"))
	quit(1 if _failed else 0)
