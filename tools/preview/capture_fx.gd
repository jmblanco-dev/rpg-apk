extends SceneTree
## Fotos de los efectos de combate (v1.0) en el Bosque, en mitad de su animación: golpe
## de espada, crítico, golpe de mandoble, baja de un enemigo, golpe contra el suelo, caída
## del Draco y pisotón del Ciervo. Cada uno, dos fotos (al empezar y un poco después).
##
##   Godot --path . -s res://tools/preview/capture_fx.gd -- [prefijo]
##
## Escribe .preview/fx_<prefijo>.png: una fila por efecto, recortada alrededor de él. Sin
## --headless (no dibujaría).

const SAVE_DIR := "user://tests/capture_fx"
const OUT := "res://.preview/"
const SPOT := Vector3(70, 0, 45)


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _run() -> void:
	var prefix := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "now"
	GameSession.use_storage(SAVE_DIR)
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	story.set_location(RegionOne.FOREST)
	GameSession.save_now()
	Guides.enabled = false
	change_scene_to_file("res://scenes/main/main.tscn")
	for i in 90:
		await process_frame
	var main := current_scene
	var hud := main.get_node("HUD")
	var hero := main.get_node("Player") as Player
	hero.health.invulnerable = true
	hero.global_position = SPOT
	for i in 40:
		hud.dialogue.skip_all()
		await process_frame
	# El efecto, a 2,5 m del héroe hacia la derecha de la pantalla.
	var camera := root.get_viewport().get_camera_3d()
	var side := Vector3(camera.global_basis.x.x, 0, camera.global_basis.x.z).normalized()
	var at := SPOT + side * 2.5
	var body := Color(0.55, 0.75, 0.4)
	var effects := {
		"hit": func() -> void: CombatFX.weapon_impact(at + Vector3(0, 0.9, 0), &"sword", false, body),
		"crit": func() -> void: CombatFX.weapon_impact(at + Vector3(0, 0.9, 0), &"greatsword", true, body),
		"death": func() -> void: _death(at, body),
		"slam (héroe)": func() -> void: CombatFX.ground_slam(at, 3.0),
		"dragon_land": func() -> void:
			CombatFX.boss_impact(at, 2.8, Color(0.6, 0.62, 0.5))
			CombatFX.burst(at + Vector3(0, 0.3, 0), Color(0.7, 0.85, 0.5), 30, 6.0, 0.16, 0.8, -6.0, 85.0),
		"stomp": func() -> void:
			CombatFX.boss_impact(at, 2.4, Color(0.6, 0.58, 0.56))
			CombatFX.burst(at + Vector3(0, 0.3, 0), Color(1.4, 0.7, 0.3), 20, 5.0, 0.12, 0.6, -6.0, 80.0),
	}
	var sheet := Image.create(800, 300 * effects.size(), false, Image.FORMAT_RGBA8)
	var row := 0
	for name: String in effects:
		hud.dialogue.skip_all()
		(effects[name] as Callable).call()
		var shots := [3, 10]
		var waited := 0
		for n in shots.size():
			while waited < shots[n]:
				await process_frame
				waited += 1
			sheet.blit_rect(_shot(camera, at), Rect2i(0, 0, 400, 300), Vector2i(400 * n, 300 * row))
		row += 1
		for i in 70:
			await process_frame
	var path := ProjectSettings.globalize_path(OUT + "fx_%s.png" % prefix)
	sheet.save_png(path)
	print("OK  %s (filas: %s)" % [path, ", ".join(effects.keys())])
	GameSession.delete_hero()
	quit()


## Lo que hace Enemy al morir un enemigo normal (sin cuerpo que se queda).
func _death(at: Vector3, body: Color) -> void:
	var center := at + Vector3(0, 0.6, 0)
	CombatFX.burst(center, body, 22, 6.0, 0.2, 0.6, -14.0, 70.0)
	CombatFX.burst(center, Color(1.4, 1.4, 1.2), 8, 8.0, 0.08, 0.25, 0.0, 180.0)
	CombatFX.poof(center, body.lerp(Color(0.85, 0.85, 0.8), 0.35), 0.75, 7, 0.45, 0.7, 0.15)
	CombatFX.impact_ring(center, Color(1.0, 0.98, 0.92, 0.7), 1.2, 0.18)
	CombatFX.spirit_release(center, Color(0.85, 0.95, 1.0))
	CombatFX.scorch(at, 0.6)


func _shot(camera: Camera3D, at: Vector3) -> Image:
	var image := root.get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	var center := camera.unproject_position(at + Vector3(0, 0.6, 0))
	var box := Rect2i(int(center.x) - 200, int(center.y) - 170, 400, 300)
	return image.get_region(box.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
