extends SceneTree
## Fotos del combate de Sylvaryn (v1.0) en la Hondonada, con el héroe delante del nido y
## cada ataque forzado: en guardia, raíces que persiguen, franja del picado y Pulso de
## Penumbra (con la Marea gris encima); y en la Penumbra, las raíces y el coletazo.
##
##   Godot --path . -s res://tools/preview/capture_dragon.gd
##
## Escribe .preview/dragon_<paso>.png. Sin --headless (no dibujaría).

const SAVE_DIR := "user://tests/capture_dragon"
const OUT := "res://.preview/"


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _run() -> void:
	GameSession.use_storage(SAVE_DIR)
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	for quest_id in StoryProgress.REGION_ONE_STORY:
		story.profile.story["done"][quest_id] = true
	for milestone: StringName in StoryFeatures.MILESTONES:
		story.reach(milestone)
	GameSession.progression.profile.boss_kills["ash_stag"] = 1
	story.profile.story["done"]["r1_dragon"] = true
	story.profile.story["seen"] = {}
	story.set_location(RegionOne.LAIR)
	GameSession.save_now()
	Guides.enabled = false
	change_scene_to_file("res://scenes/main/main.tscn")
	for i in 60:
		await process_frame
	var main := current_scene
	var hud := main.get_node("HUD")
	var hero := main.get_node("Player") as Player
	hero.health.invulnerable = true
	var nest := RegionOne.LAIR_NEST
	hero.global_position = nest + Vector3(0, 0, 6.5)
	var dragon: Enemy = null
	for i in 240:
		hud.dialogue.skip_all()
		dragon = main.get("boss")
		if dragon:
			break
		await process_frame
	if dragon == null:
		push_error("no aparece el Draco")
		quit(1)
		return
	var ai := dragon.brain as SylvarynAI
	# Quieto delante del héroe, mirándolo.
	for i in 150:
		hud.dialogue.skip_all()
		await process_frame
	hero.global_position = dragon.global_position + Vector3(0, 0, 6.0)
	ai._cooldown = 99.0
	await _hold(hud, 30)
	await _shot("dragon_guard")
	# Raíces: el héroe lejos; se ven los círculos que persiguen y los pinchos.
	hero.global_position = dragon.global_position + Vector3(1.5, 0, 8.5)
	ai._begin_roots()
	# Espera a una raíz a punto de brotar (las puntas ya asoman).
	for i in 240:
		hud.dialogue.skip_all()
		if not ai._seeds.is_empty() and float(ai._seeds[0]["time"]) >= ai.windup(ai.root_fuse) * 0.75:
			break
		await process_frame
	await _shot("dragon_roots_warn")
	await _hold(hud, 30)
	await _shot("dragon_roots")
	# Picado: en el aire, al final del planeo; la franja ya fijada.
	for i in 200:
		if ai.state == SylvarynAI.State.CHASE or ai.state == SylvarynAI.State.RECOVER:
			break
		await process_frame
	ai.phase = 2
	ai._begin_takeoff()
	for i in 300:
		hud.dialogue.skip_all()
		if ai.state == SylvarynAI.State.GLIDE:
			break
		await process_frame
	await _hold(hud, 10)
	ai.state_time = ai.glide_time - 0.02
	await _hold(hud, 4)
	hero.global_position = Vector3(dragon.global_position.x, 0, dragon.global_position.z) + Vector3(0, 0, 6.0)
	for i in 200:
		hud.dialogue.skip_all()
		if ai.state == SylvarynAI.State.LAND_WINDUP and ai.state_time >= ai.windup(ai.land_windup) * 0.8:
			break
		await process_frame
	await _shot("dragon_dive")
	# Pulso de Penumbra con la Marea gris encima.
	for i in 400:
		if ai.state == SylvarynAI.State.CHASE or ai.state == SylvarynAI.State.RECOVER:
			break
		await process_frame
	ai.phase = 3
	(dragon.model as SylvarynModel).set_penumbra(true)
	# En el centro del nido: si se ha ido al borde, las rocas tapan al héroe.
	dragon.global_position = Vector3(nest.x, dragon.global_position.y, nest.z)
	hero.global_position = dragon.global_position + Vector3(0, 0, 6.0)
	ai._begin_pulse()
	await _hold(hud, roundi(ai.windup(ai.pulse_windup) * 30.0))
	await _shot("dragon_pulse_windup")
	await _hold(hud, roundi(ai.windup(ai.pulse_windup) * 30.0) + 24)
	await _shot("dragon_pulse")
	await _hold(hud, 30)
	await _shot("dragon_pulse_third")
	# Penumbra (v1.0): raíces más amplias y seguidas, y el coletazo con su alcance mayor.
	for i in 400:
		if ai.state == SylvarynAI.State.CHASE or ai.state == SylvarynAI.State.RECOVER:
			break
		await process_frame
	ai._pulse_timer = 99.0
	hero.global_position = dragon.global_position + Vector3(1.5, 0, 8.5)
	ai._begin_roots()
	for i in 300:
		hud.dialogue.skip_all()
		hero.global_position += Vector3(0.05, 0, 0)
		if ai._seeds.size() >= 3:
			break
		await process_frame
	await _shot("dragon_roots_penumbra")
	for i in 400:
		if ai.state == SylvarynAI.State.CHASE or ai.state == SylvarynAI.State.RECOVER:
			break
		await process_frame
	dragon.global_position = Vector3(nest.x, dragon.global_position.y, nest.z)
	hero.global_position = dragon.global_position + Vector3(0, 0, 5.0)
	# La cámara tarda en llegar tras mover al héroe de golpe.
	ai._cooldown = 99.0
	await _hold(hud, 45)
	ai._begin_tail()
	await _hold(hud, roundi(ai.windup(ai.tail_windup) * 30.0 * 0.7))
	await _shot("dragon_tail_penumbra")
	GameSession.delete_hero()
	quit()


func _hold(hud: Node, frames: int) -> void:
	for i in frames:
		hud.dialogue.skip_all()
		await process_frame


func _shot(label: String) -> void:
	await process_frame
	var image := root.get_viewport().get_texture().get_image()
	var prefix := ""
	for arg in OS.get_cmdline_user_args():
		prefix = arg + "_"
	var path := ProjectSettings.globalize_path(OUT + "%s%s.png" % [prefix, label])
	image.save_png(path)
	print("OK  %s" % path)
