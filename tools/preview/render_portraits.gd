extends "res://tools/preview/render_preview.gd"
## Retratos de los personajes que hablan (v1.0.1), sacados de sus modelos: la cara en un
## círculo del color de quien habla (StorySpeakers), en `assets/icons/portraits/<id>.png`
## (160 px). Los usa DialogueBox. Y los enemigos del códice, de cuerpo entero
## (`enemy_<id>.png`).
##
##   tools/godot_bg.sh --path . -s res://tools/preview/render_portraits.gd [-- <id>]
##
## Sin --headless (no dibujaría). Después, `Godot --headless --path . --import`. Hay que
## repetirlo si cambia el modelo de un personaje.

const PORTRAITS := "res://assets/icons/portraits"
const RENDER := 640
const SIZE := 160
## Encuadre [centro, alto] en fracciones del alto del modelo; los demás, FACE.
const FRAMES := {"rama": [0.3, 0.52], "pip": [0.6, 0.62]}
const FACE := [0.71, 0.62]
## Enemigos: el cuerpo entero.
const WHOLE := [0.5, 1.0]


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_shoot_all.call_deferred()


func _shoot_all() -> void:
	_cell = RENDER
	_build_studio()
	_ground.visible = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PORTRAITS))
	var only := OS.get_cmdline_user_args()
	for id: String in NPCS:
		if not only.is_empty() and not only.has(id):
			continue
		await _portrait(id, _make_npc(id), FRAMES.get(id, FACE), StorySpeakers.color(StringName(id)).darkened(0.35))
	for path: String in CodexScreen.ENEMIES:
		var data := load(path) as EnemyData
		var id := "enemy_%s" % data.id
		if only.is_empty() or only.has(id):
			await _portrait(id, _make_enemy(path.get_file().get_basename(), data), WHOLE, Color(0.3, 0.42, 0.4) if data.rank != EnemyData.Rank.BOSS else Color(0.5, 0.28, 0.2))
	quit()


func _make_enemy(scene: String, data: EnemyData) -> Node3D:
	var body := (load("res://scenes/enemies/%s.tscn" % scene) as PackedScene).instantiate()
	var model := body.get_node("Model") as Node3D
	body.remove_child(model)
	body.free()
	model.set_meta(&"data", data)
	return model


func _portrait(id: String, model: Node3D, frame: Array, tint: Color) -> void:
	_stage.add_child(model)
	if model.has_meta(&"data") and model.has_method(&"apply_data"):
		model.call(&"apply_data", model.get_meta(&"data"))
	model.rotation.y = 0.3
	for i in 4:
		await process_frame
		RenderingServer.force_draw(false, 0.0)
	var box := _bounds(_meshes_of(model))
	var tall := box.size.y * float(frame[1])
	if frame == WHOLE:
		tall = maxf(box.size.y, box.size.x) * 1.25
	var center := Vector3(0, box.position.y + box.size.y * float(frame[0]), 0)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = tall
	_camera.position = center + Vector3(0, 0.6, 9.0)
	_camera.look_at(center, Vector3.UP)
	for i in 6:
		await process_frame
		RenderingServer.force_draw(false, 0.0)
	var shot := _viewport.get_texture().get_image()
	shot.convert(Image.FORMAT_RGBA8)
	# El fondo del estudio se cambia por el color de quien habla y se recorta en círculo.
	var back := shot.get_pixel(2, 2)
	for y in RENDER:
		for x in RENDER:
			var pixel := shot.get_pixel(x, y)
			if absf(pixel.r - back.r) + absf(pixel.g - back.g) + absf(pixel.b - back.b) < 0.03:
				pixel = tint.lightened(0.18 * (1.0 - float(y) / RENDER))
			var edge := RENDER * 0.5 - Vector2(x - RENDER * 0.5 + 0.5, y - RENDER * 0.5 + 0.5).length()
			pixel.a = clampf(edge / 3.0, 0.0, 1.0)
			shot.set_pixel(x, y, pixel)
	shot.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	shot.save_png(ProjectSettings.globalize_path("%s/%s.png" % [PORTRAITS, id]))
	print("OK  %s" % id)
	model.queue_free()
	await process_frame
