extends SceneTree
## Cuánto dibuja el héroe (v1.0): sólo él, con la cámara del juego (ortográfica, 12 m de
## alto, −48°), con y sin silueta. Sin --headless (no dibujaría).
##
##   Godot --path . -s res://tools/preview/measure_hero.gd


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _run() -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 12.0
	camera.rotation_degrees = Vector3(-48, 45, 0)
	root.add_child(camera)
	camera.global_position = Vector3(0, 0.9, 0) + camera.global_basis.z * 30.0
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	root.add_child(sun)
	var hero := HeroModel.new()
	root.add_child(hero)
	# El de una partida nueva de pícara (capucha, piernas y pies rehechos por Wardrobe).
	hero.apply_appearance(HeroAppearance.for_profile(CharacterProfile.create("Lia", CharacterProfile.Sex.FEMALE, "rogue")))
	for i in 10:
		await process_frame
	var empty := await _cost(hero, false, false)
	var body := await _cost(hero, true, false)
	var full := await _cost(hero, true, true)
	# Con un nombre de archivo, guarda el héroe del juego a tamaño real, ampliado ×4.
	if OS.get_cmdline_user_args().size() > 0:
		hero.visible = true
		hero.silhouette = true
		for i in 4:
			await process_frame
		var image := root.get_viewport().get_texture().get_image()
		var size := image.get_size()
		var crop := image.get_region(Rect2i(size.x / 2 - 75, size.y / 2 - 95, 150, 160))
		crop.resize(600, 640, Image.INTERPOLATE_NEAREST)
		crop.save_png(ProjectSettings.globalize_path("res://.preview/" + OS.get_cmdline_user_args()[0]))
	print("Héroe del juego (silueta, HeroModel.GAME_LOD_BIAS): %d triángulos · %d llamadas" % [full.x - empty.x, full.y - empty.y])
	print("  vista previa (sin silueta, detalle completo): %d triángulos · %d llamadas" % [body.x - empty.x, body.y - empty.y])
	quit()


func _cost(hero: HeroModel, shown: bool, silhouette: bool) -> Vector2i:
	hero.visible = shown
	hero.silhouette = silhouette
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
