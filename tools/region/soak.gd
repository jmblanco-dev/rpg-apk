extends SceneTree
## Sesión larga (v1.0.1): da vueltas por los lugares de la región con el viaje del juego
## (Main.travel), pelea unos segundos en cada campamento y apunta lo que queda en memoria al
## salir. Si algo no se libera, el mismo lugar cuesta más en cada vuelta.
##
##   Godot --headless --fixed-fps 60 --path . -s res://tools/region/soak.gd -- [--laps 6] [--fight 12] [--slot N] [lugar…]
##
## Con --headless mide nodos, objetos y memoria del motor, y corre más deprisa que el reloj.
## Con ventana (tools/godot_bg.sh) mide también la memoria gráfica. Sale con 1 si, de la
## segunda vuelta a la última, algún lugar crece más de lo que se permite en `LIMITS`
## (hacen falta 5 vueltas para juzgarlo).

const SAVE_DIR := "user://tests/soak"
const PLACES := ["plaza", "forest", "cave", "temple", "lair", "grotto"]
## Lo que puede crecer un lugar por vuelta: nodos, huérfanos, recursos, MB del motor, MB gráficos.
const LIMITS := {"nodes": 40.0, "orphans": 0.3, "resources": 15.0, "static_mb": 1.0, "video_mb": 1.5}
## La primera vuelta llena las cachés: no cuenta.
const WARM_LAPS := 1
const CAMPS_PER_VISIT := 5

var _seen := {}
var _played := 0.0
var _kills := 0
## Tamaño de cada caché estática del juego al empezar cada vuelta.
var _laps: Array[Dictionary] = []


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _option(flag: String, fallback: float) -> float:
	var args := OS.get_cmdline_user_args()
	var i := args.find(flag)
	return float(args[i + 1]) if i >= 0 and i + 1 < args.size() else fallback


func _run() -> void:
	var laps := int(_option("--laps", 6))
	var fight := _option("--fight", 12.0)
	var args := OS.get_cmdline_user_args()
	var places := args.duplicate() as Array
	places = places.filter(func(a: String) -> bool: return a in PLACES)
	if places.is_empty():
		places = PLACES
	GameSession.use_storage(SAVE_DIR + "_%d" % int(_option("--slot", 0)))
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	story.start_available()
	story.set_location(places[0])
	GameSession.save_now()
	Guides.enabled = false
	change_scene_to_file("res://scenes/main/main.tscn")
	await _arrive(null)
	print("vuelta | lugar | nodos | huérfanos | objetos | recursos | motor · gráfica (MB)")
	for lap in laps:
		for i in places.size():
			await _play(fight)
			_note(lap, places[i])
			if i == 0:
				_laps.append(_caches())
			var old := current_scene
			if places.size() == 1:
				reload_current_scene()
			else:
				old.travel(places[(i + 1) % places.size()])
			if not await _arrive(old):
				print("FALLO: no se llega a %s" % places[(i + 1) % places.size()])
				quit(1)
				return
	var grown := _verdict()
	if _laps.size() > WARM_LAPS + 1:
		for key: String in _laps[-1]:
			var sizes := _laps.map(func(lap: Dictionary) -> int: return int(lap.get(key, 0)))
			if sizes[-1] > sizes[WARM_LAPS]:
				print("  caché que crece: %s · %s" % [key, str(sizes)])
	for id in Node.get_orphan_node_ids():
		var orphan := instance_from_id(id) as Node
		print("  huérfano: %s «%s» · %s · hijos %d" % [orphan.get_class(), orphan.name, (orphan.get_script() as Script).resource_path if orphan.get_script() else "-", orphan.get_child_count()])
	print("Sesión: %.0f minutos de juego · %d viajes · %d enemigos vencidos" % [_played / 60.0, laps * places.size(), _kills])
	print("Estabilidad: %s" % ("OK" if grown.is_empty() else "CRECE · " + " · ".join(grown)))
	GameSession.delete_hero()
	quit(0 if grown.is_empty() else 1)


## Espera a que el lugar nuevo esté montado (hasta 30 s de juego).
func _arrive(old: Node) -> bool:
	for i in 1800:
		await process_frame
		if current_scene and current_scene != old and current_scene.is_node_ready() and current_scene.get("spawner"):
			for k in 60:
				await process_frame
				current_scene.get_node("HUD").dialogue.skip_all()
			return true
	return false


## Va de campamento en campamento atacando lo que tiene cerca. No puede morir.
func _play(seconds: float) -> void:
	var main := current_scene
	var hero := main.get_node("Player") as Player
	var hud := main.get_node("HUD")
	var spawner := main.get("spawner") as EnemySpawner
	hero.health.min_health = 1
	var spots: Array[Vector3] = []
	for camp: Dictionary in spawner.camps:
		spots.append(camp["at"])
	spots.shuffle()
	if spots.is_empty():
		spots.append(hero.global_position)
	for at in spots.slice(0, CAMPS_PER_VISIT):
		hero.global_position = spawner._free_near(at + Vector3(4, 0, 0)) if not spawner.camps.is_empty() else at
		(main.get_node("Camera") as IsoCamera).snap_to_target()
		for i in int(seconds * Engine.physics_ticks_per_second):
			await physics_frame
			if not is_instance_valid(hero) or current_scene != main:
				return
			_played += 1.0 / Engine.physics_ticks_per_second
			if i % 30 == 0:
				hud.dialogue.skip_all()
				paused = false
				hero.health.heal(hero.health.max_health)
			var foe := _nearest(hero)
			hero.set_attack_pressed(foe != null and hero.combat.is_target_in_reach())
			if foe and i % 20 == 0:
				if not hero.combat.is_target_in_reach():
					hero.global_position = hero.global_position.move_toward(Vector3(foe.global_position.x, hero.global_position.y, foe.global_position.z), 1.2)
				hero.request_skill(PlayerSkill.Slot.MAIN if i % 40 == 0 else PlayerSkill.Slot.SECONDARY)
	hero.set_attack_pressed(false)


func _nearest(hero: Player) -> Enemy:
	var best: Enemy = null
	var best_d := 18.0
	for node in get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy and enemy.is_alive() and enemy.global_position.distance_to(hero.global_position) < best_d:
			best_d = enemy.global_position.distance_to(hero.global_position)
			best = enemy
			if not enemy.has_meta(&"soak"):
				enemy.set_meta(&"soak", true)
				enemy.tree_exiting.connect(func() -> void:
					if not enemy.is_alive():
						_kills += 1)
	return best


func _caches() -> Dictionary:
	var sizes := {}
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		var script: Script = load(entry["path"])
		for property: Dictionary in script.get_property_list():
			var value: Variant = script.get(property["name"])
			if value is Dictionary or value is Array:
				sizes["%s.%s" % [entry["class"], property["name"]]] = value.size()
	return sizes


func _note(lap: int, place: String) -> void:
	var mb := 1024.0 * 1024.0
	var row := {
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"static_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / mb,
		"video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / mb,
	}
	if not _seen.has(place):
		_seen[place] = []
	_seen[place].append(row)
	print("%d | %s | %d | %d | %d | %d | %.1f · %.1f" % [lap + 1, place, row.nodes, row.orphans, row.objects, row.resources, row.static_mb, row.video_mb])


## Lo que crece cada lugar en una vuelta cualquiera (mediana entre vueltas, sin la primera).
## La mediana deja fuera el salto único de cargar por primera vez un enemigo; una fuga sube
## en todas.
func _verdict() -> Array[String]:
	var grown: Array[String] = []
	for place: String in _seen:
		var rows: Array = (_seen[place] as Array).slice(WARM_LAPS)
		if rows.size() < 4:
			continue
		for key: String in LIMITS:
			var steps: Array[float] = []
			for k in rows.size() - 1:
				steps.append(float(rows[k + 1][key]) - float(rows[k][key]))
			steps.sort()
			var middle := (steps[(steps.size() - 1) / 2] + steps[steps.size() / 2]) * 0.5
			if middle > float(LIMITS[key]):
				grown.append("%s: %s +%.1f por vuelta" % [place, key, middle])
	return grown
