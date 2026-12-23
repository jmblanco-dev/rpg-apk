extends SceneTree
## Tiempos de carga de cada lugar (v1.0): cuánto tarda en montarse la escena de juego y
## cuántos tirones hay en sus primeros 3 s (sombreadores y trozos que se cargan al llegar).
## Cada lugar dos veces: la primera, en frío (como al abrir el juego); la segunda, con lo
## ya cargado en memoria.
##
##   tools/godot_bg.sh --path . -s res://tools/region/load_times.gd [-- lugar…]

const SAVE_DIR := "user://tests/load_save"
const PLACES := ["plaza", "forest", "cave", "temple", "lair", "grotto"]
## Un fotograma más lento que esto es un tirón (como PerfMonitor).
const HITCH_MS := 40.0


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _run() -> void:
	var places: Array = OS.get_cmdline_user_args() if not OS.get_cmdline_user_args().is_empty() else PLACES
	print("Lugar | pasada | montar la escena | primer fotograma | tirones en 3 s (peor)")
	for place: String in places:
		for pass_ in ["en frío", "otra vez"]:
			var r := await _measure(place)
			print("%s | %s | %d ms | %d ms | %d (%d ms)" % [place, pass_, r.build, r.first, r.hitches, r.worst])
	GameSession.delete_hero()
	quit()


func _measure(place: String) -> Dictionary:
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
	story.start_available()
	story.set_location(place)
	GameSession.save_now()
	# Escena vacía entre medias: la anterior se libera antes de medir.
	change_scene_to_packed(PackedScene.new())
	for i in 5:
		await process_frame
	var start := Time.get_ticks_usec()
	change_scene_to_file("res://scenes/main/main.tscn")
	while current_scene == null or not current_scene.is_node_ready() or current_scene.scene_file_path != "res://scenes/main/main.tscn":
		await process_frame
	var built := Time.get_ticks_usec()
	await process_frame
	var first := Time.get_ticks_usec()
	var hitches := 0
	var worst := 0.0
	var last := first
	while Time.get_ticks_usec() - first < 3_000_000:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		worst = maxf(worst, ms)
		if ms > HITCH_MS:
			hitches += 1
	return {"build": (built - start) / 1000, "first": (first - built) / 1000, "hitches": hitches, "worst": int(worst)}
