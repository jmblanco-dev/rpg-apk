extends SceneTree
## Coste de procesador de una pelea (v1.0): cuánto tarda el código del juego en cada
## fotograma y qué parte se lleva cada script.
##
## Casos: el bosque en calma, una pelea contra el campamento más grande del bosque y cada
## jefe en la Plaza (sin más enemigos). El héroe no puede caer y ataca sin parar. Para
## repartir el tiempo, apaga un rato el proceso de todos los nodos de un script (o de un
## tipo del motor con proceso interno, como las animaciones) y mira cuánto baja.
##
##   Godot --headless --fixed-fps 60 --path . -s res://tools/balance/measure_cpu.gd -- [caso] [--split]
##
## Sin --split sólo da los totales. Los tiempos son del ordenador donde corre: sirven para
## comparar, no como milisegundos del móvil.

const SAVE_DIR := "user://tests/measure_cpu"
const WARMUP := 60
const FRAMES := 240
const SPLIT_FRAMES := 120
## Tipos del motor cuyo trabajo va en su proceso interno.
const INTERNAL_CLASSES := ["AnimationPlayer", "AnimationTree", "GPUParticles3D", "CPUParticles3D", "Skeleton3D"]
const CASES := ["bosque", "campamento", "plaza", "withered_root", "slime_king", "ash_stag", "sylvaryn"]

var _main: Node
var _hero: Player
var _target_boss: Enemy
## El fotograma más lento de la última medida (ms).
var _worst := 0.0


## Cuándo empezó la física y el proceso de este fotograma (para saber dónde cae un tirón).
var _phys_at := 0
var _proc_at := 0
var _phase := Vector2.ZERO


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	physics_frame.connect(func() -> void:
		_phase.y = (Time.get_ticks_usec() - _proc_at) / 1000.0
		_phys_at = Time.get_ticks_usec())
	process_frame.connect(func() -> void:
		_phase.x = (Time.get_ticks_usec() - _phys_at) / 1000.0
		_proc_at = Time.get_ticks_usec())
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var only := args[0] if args.size() > 0 and not args[0].begins_with("--") else ""
	var split := args.has("--split")
	print("Caso | ms por fotograma (el peor) | enemigos despiertos")
	for case: String in CASES:
		if only != "" and case != only:
			continue
		await _setup(case)
		for i in WARMUP:
			await _bot_frame()
		var frames_at := OS.get_cmdline_user_args().find("--frames")
		var t: float = await _measure(int(OS.get_cmdline_user_args()[frames_at + 1]) if frames_at >= 0 else FRAMES)
		print("%s | %.2f (%.1f) | %d" % [case, t, _worst, get_nodes_in_group(&"enemies").size()])
		if split:
			await _split()
	quit()


func _setup(case: String) -> void:
	GameSession.use_storage(SAVE_DIR)
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	story.start_available()
	story.profile.story["seen"] = {}
	var place := "forest" if case in ["bosque", "campamento"] else "plaza"
	story.set_location(place)
	GameSession.save_now()
	Guides.enabled = false
	change_scene_to_file("res://scenes/main/main.tscn")
	for i in 60:
		await process_frame
	_main = current_scene
	_main.get_node("HUD").dialogue.skip_all()
	_hero = _main.get_node("Player") as Player
	_hero.health.invulnerable = true
	_target_boss = null
	var spawner := _main.get("spawner") as EnemySpawner
	if case == "campamento":
		# El campamento más grande: el héroe, a 3 m de su centro.
		var biggest: Dictionary = {}
		for camp: Dictionary in spawner.camps:
			if biggest.is_empty() or camp["members"].size() > biggest["members"].size():
				biggest = camp
		_hero.global_position = biggest["at"] + Vector3(3, 0, 0)
	elif case != "bosque" and case != "plaza":
		for node in get_nodes_in_group(&"enemies"):
			node.queue_free()
		spawner.set_process(false)
		spawner.set_physics_process(false)
		await physics_frame
		_target_boss = spawner.spawn_special(load("res://scenes/enemies/%s.tscn" % case), 0.0, _hero.global_position + Vector3(0, 0, -6), false)
	(_main.get_node("Camera") as IsoCamera).snap_to_target()
	for i in 10:
		await process_frame
	# Pelea estable para que el reparto no varíe: nadie cae (con --split).
	if OS.get_cmdline_user_args().has("--split"):
		for node in get_nodes_in_group(&"enemies"):
			(node as Enemy).health.invulnerable = true


## Un fotograma del bot: hacia el enemigo más cercano y atacando.
func _bot_frame() -> void:
	await process_frame
	_main.get_node("HUD").dialogue.skip_all()
	var nearest: Node3D = null
	var best := 18.0
	for node in get_nodes_in_group(&"enemies"):
		var d := (node as Node3D).global_position.distance_to(_hero.global_position)
		if d < best:
			best = d
			nearest = node
	var move := Vector3.ZERO
	if nearest and not _hero.combat.is_target_in_reach():
		move = nearest.global_position - _hero.global_position
		move.y = 0.0
		move = move.normalized()
	_steer(move)
	var close := nearest != null and _hero.combat.is_target_in_reach()
	_hero.set_attack_pressed(close)
	if close:
		# Una petición por fotograma: Player se queda con la última. Pidiendo las dos, la
		# secundaria pisaba siempre a la principal y el bot no lanzaba nunca la fuerte (v1.0).
		var main_ready := _hero.skills.check_use(PlayerSkill.Slot.MAIN) == ""
		_hero.request_skill(PlayerSkill.Slot.MAIN if main_ready else PlayerSkill.Slot.SECONDARY)


## Media de reloj de `frames` fotogramas, en ms (sin dibujar: va con --headless). Los
## monitores TIME_PROCESS y TIME_PHYSICS_PROCESS no sirven aquí: suman la espera.
func _measure(frames: int) -> float:
	var start := Time.get_ticks_usec()
	_worst = 0.0
	var last := start
	for i in frames:
		await _bot_frame()
		var now := Time.get_ticks_usec()
		var frame_ms := (now - last) / 1000.0
		_worst = maxf(_worst, frame_ms)
		if frame_ms > 12.0 and OS.get_cmdline_user_args().has("--spikes"):
			print("    tirón de %.1f ms (%s) · física %.1f · proceso y resto %.1f" % [frame_ms, PerfMonitor.recent_mark(int(frame_ms) + 50), _phase.x, _phase.y])
		last = now
	return (now_usec() - start) / 1000.0 / frames


func now_usec() -> int:
	return Time.get_ticks_usec()


## Reparte el tiempo: apaga cada grupo de nodos un rato y mide cuánto baja el total.
func _split() -> void:
	var groups := {}
	for node in _all_nodes(root):
		var key := ""
		var script := node.get_script() as Script
		if script and (node.is_processing() or node.is_physics_processing()):
			key = script.resource_path.get_file()
		elif node.get_class() in INTERNAL_CLASSES and node.is_processing_internal():
			key = node.get_class()
		if key == "":
			continue
		if not groups.has(key):
			groups[key] = []
		groups[key].append(node)
	var rows: Array = []
	for key: String in groups:
		var nodes: Array = groups[key]
		nodes = nodes.filter(func(n: Variant) -> bool: return is_instance_valid(n))
		var states := []
		for node: Node in nodes:
			states.append([node.is_processing(), node.is_physics_processing(), node.is_processing_internal(), node.is_physics_processing_internal()])
		var diffs: Array[float] = []
		for round_ in 5:
			_toggle(nodes, states, key, false)
			var off: float = await _measure(SPLIT_FRAMES)
			_toggle(nodes, states, key, true)
			var on: float = await _measure(SPLIT_FRAMES)
			diffs.append(on - off)
		diffs.sort()
		var base := diffs[2]
		var t := 0.0
		rows.append([base - t, key, nodes.size()])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for row: Array in rows.slice(0, 12):
		print("    %5.2f ms · %3d nodos · %s" % [row[0], row[2], row[1]])


## Apaga el proceso de los nodos o les devuelve el que tenían.
func _toggle(nodes: Array, states: Array, key: String, on: bool) -> void:
	for k in nodes.size():
		if not is_instance_valid(nodes[k]):
			continue
		var node: Node = nodes[k]
		if on:
			node.set_process(states[k][0])
			node.set_physics_process(states[k][1])
			node.set_process_internal(states[k][2])
			node.set_physics_process_internal(states[k][3])
		elif key in INTERNAL_CLASSES:
			node.set_process_internal(false)
			node.set_physics_process_internal(false)
		else:
			node.set_process(false)
			node.set_physics_process(false)


func _all_nodes(node: Node) -> Array[Node]:
	var out: Array[Node] = [node]
	for child in node.get_children():
		out.append_array(_all_nodes(child))
	return out


func _steer(direction: Vector3) -> void:
	var camera := _hero.get_viewport().get_camera_3d()
	var right := Vector3.RIGHT
	var forward := Vector3.FORWARD
	if camera:
		right = Vector3(camera.global_basis.x.x, 0, camera.global_basis.x.z).normalized()
		forward = Vector3(-camera.global_basis.z.x, 0, -camera.global_basis.z.z).normalized()
	var x := direction.dot(right)
	var y := -direction.dot(forward)
	for pair in [[InputSetup.MOVE_RIGHT, x], [InputSetup.MOVE_LEFT, -x], [InputSetup.MOVE_DOWN, y], [InputSetup.MOVE_UP, -y]]:
		if pair[1] > 0.01:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])
