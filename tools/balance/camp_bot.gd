extends SceneTree
## Un bot contra cada campamento de la región 1 (v1.0): ¿sube la dificultad de forma suave
## o hay algún campamento que es un muro, o uno que no hace nada? Y los élites: ¿se notan
## respecto al enemigo normal?
##
## El héroe lleva el nivel de la zona, equipo poco común de su nivel (común con --common) y los atributos
## repartidos (como en boss_duel.gd). No esquiva: va al enemigo más cercano, ataca, lanza
## sus habilidades y bebe una poción por debajo del 45 %. No puede morir: si su vida llega
## a 1, cuenta una «caída» y se cura del todo (así se ve cuántas veces habría muerto).
## Antes de cada campamento se cura y rellena las pociones.
##
##   Godot --headless --fixed-fps 60 --path . -s res://tools/balance/camp_bot.gd -- [lugar] [--build dagas|espada] [--camp N] [--common] [--elites] [--sendas [--horde]]
##
## Sin --elites sólo los campamentos; con --elites sólo los élites (en el bosque).
##
## Con --sendas (v1.0, docs/TALENTS.md): cada clase, con su arma básica y su conjunto
## estándar Poco común, tres veces: sin senda y con cada una de sus dos sendas. A nivel 10
## (cinco puntos de talento: tres pasivos y la habilidad del árbol, más un pasivo o la regla
## de la senda). Aquí los estados valen enteros: contra los jefes, la mitad (boss_duel.gd).
## Los campamentos del templo caen en uno o dos segundos y no separan nada: con --horde, en
## vez de campamentos, un grupo de ocho enemigos del nivel del héroe (12: con la forma de
## la habilidad), uno de ellos jefe de grupo, tres veces por equipo.

const SAVE_DIR := "user://tests/camp_bot"
const LIMIT_SECONDS := 90.0
## [lugar, nivel del héroe]: el del medio de la franja de cada zona (RegionOne.LEVELS).
const PLACES := [["forest", 5], ["grotto", 5], ["cave", 7], ["temple", 9]]
const BUILDS := {
	"dagas": {"weapon": &"twin_daggers", "armor": [&"rogue_hood", &"rogue_jerkin", &"rogue_gloves", &"rogue_breeches", &"rogue_boots"], "split": {&"agility": 0.6, &"vitality": 0.4}},
	"espada": {"weapon": &"knight_sword", "armor": [&"squire_helm", &"squire_plate", &"squire_gauntlets", &"squire_greaves", &"squire_sabatons"], "split": {&"strength": 0.5, &"vitality": 0.5}},
}
## Sendas (--sendas): [prefijo de la rama, arma, conjunto, reparto de atributos, senda o ""].
const SENDA_LEVEL := 10
const SENDA_BUILDS := {
	"caballero": ["sw", &"knight_sword", &"stone_guardian", {&"strength": 0.5, &"vitality": 0.5}, &""],
	"baluarte": ["sw", &"knight_sword", &"stone_guardian", {&"strength": 0.5, &"vitality": 0.5}, &"sw_baluarte"],
	"juicio": ["sw", &"knight_sword", &"stone_guardian", {&"strength": 0.5, &"vitality": 0.5}, &"sw_juicio"],
	"bárbaro": ["gs", &"greatsword", &"berserker_fury", {&"strength": 0.6, &"vitality": 0.4}, &""],
	"furia": ["gs", &"greatsword", &"berserker_fury", {&"strength": 0.6, &"vitality": 0.4}, &"gs_furia"],
	"coloso": ["gs", &"greatsword", &"berserker_fury", {&"strength": 0.6, &"vitality": 0.4}, &"gs_coloso"],
	"pícaro": ["dg", &"twin_daggers", &"duelist_edge", {&"agility": 0.6, &"vitality": 0.4}, &""],
	"veneno": ["dg", &"twin_daggers", &"duelist_edge", {&"agility": 0.6, &"vitality": 0.4}, &"dg_veneno"],
	"sombra": ["dg", &"twin_daggers", &"duelist_edge", {&"agility": 0.6, &"vitality": 0.4}, &"dg_sombra"],
	"mago": ["st", &"arcane_staff", &"ether_mantle", {&"intellect": 0.6, &"vitality": 0.4}, &""],
	"ascua": ["st", &"arcane_staff", &"ether_mantle", {&"intellect": 0.6, &"vitality": 0.4}, &"st_ascua"],
	"escarcha": ["st", &"arcane_staff", &"ether_mantle", {&"intellect": 0.6, &"vitality": 0.4}, &"st_escarcha"],
	"arquero": ["bw", &"hunter_bow", &"strider_step", {&"agility": 0.6, &"vitality": 0.4}, &""],
	"halcón": ["bw", &"hunter_bow", &"strider_step", {&"agility": 0.6, &"vitality": 0.4}, &"bw_halcon"],
	"zarza": ["bw", &"hunter_bow", &"strider_step", {&"agility": 0.6, &"vitality": 0.4}, &"bw_zarza"],
}
## Horda (--sendas --horde): quiénes salen (el primero, de jefe de grupo) y a qué nivel.
const HORDE := [&"beetle", &"wolf", &"wolf", &"wolf", &"beetle", &"wraith", &"wolf", &"wraith"]
const HORDE_LEVEL := 12
const HORDE_RUNS := 3
## Variantes de un mismo enemigo para comparar élites: "" normal, "leader" jefe de grupo.
const ELITE_KINDS := [&"", &"leader", EliteAffix.SWIFT, EliteAffix.ARMORED, EliteAffix.VENOM, EliteAffix.SPLITTER, EliteAffix.VAMPIRIC]

var _main: Node
var _hero: Player
var _spawner: EnemySpawner


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var only := args[0] if args.size() > 0 and not args[0].begins_with("--") else ""
	var builds: Array = SENDA_BUILDS.keys() if args.has("--sendas") else BUILDS.keys()
	if args.has("--build"):
		builds = [args[args.find("--build") + 1]]
	# Campamentos siempre iguales: los élites al azar se miden aparte.
	EliteAffix.chance = 0.0
	if args.has("--elites"):
		await _elites(builds)
		quit()
		return
	if args.has("--horde"):
		await _horde(builds)
		quit()
		return
	print("Lugar | nivel | equipo | campamento | miembros | resultado | tiempo | vida perdida (golpe más fuerte) | pociones | caídas")
	for entry: Array in PLACES:
		if only != "" and entry[0] != only:
			continue
		for build: String in builds:
			if SENDA_BUILDS.has(build):
				entry = [entry[0], SENDA_LEVEL]
			await _load(entry[0], entry[1], build)
			for i in _spawner.camps.size():
				if args.has("--camp") and i != int(args[args.find("--camp") + 1]):
					continue
				var camp: Dictionary = _spawner.camps[i]
				var r: Dictionary = await _fight_camp(i)
				print("%s | %d | %s | %d %s | %s | %s | %.0f s | %d %% (%d %%) | %d | %d" % [entry[0], entry[1], build, i, _camp_spot(camp), _members(camp), r.result, r.time, r.lost, r.biggest, r.potions, r.falls])
	quit()


## Un equipo de SENDA_BUILDS con la forma de los de BUILDS.
func _senda_build(build_name: String) -> Dictionary:
	var entry: Array = SENDA_BUILDS[build_name]
	return {"weapon": entry[1], "armor": Array(GearSetCatalog.get_default().find(entry[2]).pieces), "split": entry[3]}


## Los puntos de talento del nivel en la rama del arma: tres pasivos, la primera habilidad
## (puesta en su ranura) y, con lo que quede, la regla de la senda o un pasivo más.
func _learn_senda(progression: CharacterProgression, prefix: String, senda: StringName) -> void:
	var passive := StringName("%s_p1" % prefix)
	var skill_node: TalentData = null
	for talent in progression.catalog.talents:
		if talent.is_skill_node() and String(talent.id).begins_with(prefix + "_") and talent.required_path_points == 3:
			skill_node = talent
	var ids: Array[StringName] = [passive, passive, passive, skill_node.id]
	ids.append_array([passive, passive] if senda == &"" else [StringName("%s_rule" % senda), StringName("%s_form1" % senda)])
	for id in ids:
		if progression.talents.points_available() <= 0:
			break
		var problem := progression.invest_talent(id)
		if problem != "":
			push_error("camp_bot --sendas: %s → %s" % [id, problem])
	progression.select_skill(skill_node.path, 0, skill_node.unlocks_skill)


func _load(place: String, level: int, build_name: String) -> void:
	var build: Dictionary = BUILDS[build_name] if BUILDS.has(build_name) else _senda_build(build_name)
	GameSession.use_storage(SAVE_DIR)
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	story.start_available()
	story.profile.story["seen"] = {}
	story.set_location(place)
	GameSession.save_now()
	Guides.enabled = false
	change_scene_to_file("res://scenes/main/main.tscn")
	for i in 60:
		await process_frame
	_main = current_scene
	_main.get_node("HUD").dialogue.skip_all()
	_hero = _main.get_node("Player") as Player
	_spawner = _main.get("spawner") as EnemySpawner
	var progression := _hero.progression
	while progression.profile.level < level:
		progression.grant_xp(200)
	var inventory := progression.inventory
	for id: StringName in [build.weapon] + build.armor:
		var grade := WeaponQuality.Grade.COMMON if OS.get_cmdline_user_args().has("--common") else WeaponQuality.Grade.UNCOMMON
		var item := GearItem.create(id, grade, "", level)
		inventory.add(item)
		inventory.equip(item)
	var points := progression.attributes.points_available()
	var changes := {}
	var left := points
	for attribute: StringName in build.split:
		changes[attribute] = int(points * build.split[attribute])
		left -= changes[attribute]
	changes[build.split.keys()[0]] += left
	progression.attributes.apply(changes)
	if SENDA_BUILDS.has(build_name):
		_learn_senda(progression, SENDA_BUILDS[build_name][0], SENDA_BUILDS[build_name][4])
	_hero.health.min_health = 1
	_spawner.set_process(false)
	_spawner.set_physics_process(false)
	for i in 20:
		await process_frame
		_main.get_node("HUD").dialogue.skip_all()


## Saca sólo el campamento `i`, pone al héroe a 6 m y pelea hasta acabarlo.
func _fight_camp(i: int) -> Dictionary:
	await _clear_enemies()
	_spawner._camp_alive.clear()
	for k in _spawner.camps.size():
		_spawner._camp_alive.append([] as Array[Enemy])
	var camp: Dictionary = _spawner.camps[i]
	_hero.global_position = _spawner._free_near(camp["at"] + Vector3(6, 0, 0))
	(_main.get_node("Camera") as IsoCamera).snap_to_target()
	for k in 10:
		await physics_frame
	_spawner._spawn_camp(i, false)
	var center: Vector3 = camp["at"]
	return await _fight(func() -> bool: return _spawner.camp_alive_count() == 0 and _alive_near(center, 25.0) == 0)


## Pelea hasta que `done` diga que sí, el tiempo se acabe o el héroe caiga muchas veces.
func _fight(done: Callable) -> Dictionary:
	_refill()
	var max_hp := float(_hero.health.max_health)
	var tally := {"lost": 0.0, "biggest": 0.0}
	var on_damage := func(amount: int, _from: Vector3) -> void:
		tally.lost += amount
		tally.biggest = maxf(tally.biggest, amount)
	_hero.health.damaged.connect(on_damage)
	var time := 0.0
	var potions := 0
	var falls := 0
	var result := "tiempo"
	while time < LIMIT_SECONDS:
		await physics_frame
		time += 1.0 / Engine.physics_ticks_per_second
		_main.get_node("HUD").dialogue.skip_all()
		if done.call():
			result = "limpio"
			break
		if _hero.health.current <= 1:
			falls += 1
			_hero.health.heal(_hero.health.max_health)
			if falls >= 5:
				result = "muro"
				break
		var hp := float(_hero.health.current)
		if hp < max_hp * 0.45 and _hero.progression.potions.count(PotionBelt.HEALTH) > 0:
			if _hero.drink(PotionBelt.HEALTH) == "":
				potions += 1
		var nearest := _nearest()
		var move := Vector3.ZERO
		if nearest and not _hero.combat.is_target_in_reach():
			move = nearest.global_position - _hero.global_position
			move.y = 0.0
			move = move.normalized()
			# Algo fino en medio (un poste, un tronco): como haría una persona, rodearlo
			# de lado en vez de empujar contra él.
			if not WorldQuery.has_line_of_sight(_hero, _hero.global_position + Vector3.UP, nearest.global_position + Vector3.UP):
				move = (move + move.cross(Vector3.UP) * 1.5).normalized()
		_steer(move)
		var close := nearest != null and _hero.combat.is_target_in_reach()
		_hero.set_attack_pressed(close)
		if close:
			# Una petición por fotograma: Player se queda con la última. Pidiendo las dos, la
			# secundaria pisaba siempre a la principal y el bot no lanzaba nunca la fuerte (v1.0).
			var main_ready := _hero.skills.check_use(PlayerSkill.Slot.MAIN) == ""
			_hero.request_skill(PlayerSkill.Slot.MAIN if main_ready else PlayerSkill.Slot.SECONDARY)
	if result == "tiempo":
		for node in get_nodes_in_group(&"enemies"):
			var enemy := node as Enemy
			if enemy and enemy.is_alive() and enemy.global_position.distance_to(_hero.global_position) < 40.0:
				var space := _hero.get_world_3d().direct_space_state
				var query := PhysicsRayQueryParameters3D.create(Vector3(_hero.global_position.x, 1.0, _hero.global_position.z), Vector3(enemy.global_position.x, 1.0, enemy.global_position.z), 1)
				var hit := space.intersect_ray(query)
				if hit:
					print("    entre medias: %s en (%.1f, %.1f)" % [(hit.collider as Node).get_path(), hit.position.x, hit.position.z])
					var body := hit.collider as CollisionObject3D
					var owner_id := body.shape_find_owner(hit.shape)
					var owner_node := body.shape_owner_get_owner(owner_id) as Node3D
					var shape := body.shape_owner_get_shape(owner_id, 0)
					print("      pieza: %s · %s · centro (%.1f, %.1f, %.1f) · %s" % [owner_node.name, shape.get_class(), owner_node.global_position.x, owner_node.global_position.y, owner_node.global_position.z, (shape as BoxShape3D).size if shape is BoxShape3D else (str((shape as CylinderShape3D).radius) if shape is CylinderShape3D else "")])
				print("    héroe en (%.1f, %.1f), enemigo en (%.1f, %.1f) a %.2f m de alto" % [_hero.global_position.x, _hero.global_position.z, enemy.global_position.x, enemy.global_position.z, enemy.global_position.y])
				print("    sigue vivo: %s a %.1f m (%d/%d de vida, %s)" % [enemy.data.id, enemy.global_position.distance_to(_hero.global_position), enemy.health.current, enemy.health.max_health, "a la vista" if WorldQuery.has_line_of_sight(_hero, _hero.global_position + Vector3.UP, enemy.global_position + Vector3.UP) else "tras algo sólido"])
	_hero.health.damaged.disconnect(on_damage)
	_steer(Vector3.ZERO)
	_hero.set_attack_pressed(false)
	return {"result": result, "time": time, "lost": int(100.0 * tally.lost / max_hp), "biggest": int(100.0 * tally.biggest / max_hp), "potions": potions, "falls": falls}


## Élites: el mismo enemigo normal, de jefe de grupo y con cada rasgo, uno a uno.
func _elites(builds: Array) -> void:
	print("Equipo | enemigo | variante | tiempo para acabarlo | vida perdida (golpe más fuerte) | pociones | caídas")
	for build: String in builds:
		await _load("forest", 5, build)
		for id: StringName in [&"wolf", &"wraith", &"beetle"]:
			var scene: PackedScene = _spawner.camp_scenes.get(id)
			if scene == null:
				continue
			for kind: StringName in ELITE_KINDS:
				var rows: Array[Dictionary] = []
				for run in 3:
					rows.append(await _fight_one(scene, kind))
				var avg := func(key: String) -> float:
					var total := 0.0
					for row in rows:
						total += float(row[key])
					return total / rows.size()
				print("%s | %s | %s | %.1f s | %.0f %% (%.0f %%) | %.1f | %.1f" % [build, id, kind if kind != &"" else "normal", avg.call("time"), avg.call("lost"), avg.call("biggest"), avg.call("potions"), avg.call("falls")])


## Horda: cada equipo contra el mismo grupo grande, HORDE_RUNS veces.
func _horde(builds: Array) -> void:
	print("Equipo | resultado | tiempo | vida perdida | pociones | caídas   (cada pelea)")
	for build: String in builds:
		await _load("forest", HORDE_LEVEL, build)
		EnemyScaling.zone_levels = Vector2i(HORDE_LEVEL, HORDE_LEVEL)
		var rows: Array[Dictionary] = []
		for run in HORDE_RUNS:
			rows.append(await _fight_horde())
		var column := func(key: String, format: String) -> String:
			var parts: PackedStringArray = []
			for row in rows:
				parts.append(format % row[key])
			return " · ".join(parts)
		print("%s | %s | %s s | %s %% | %s | %s" % [build, column.call("result", "%s"), column.call("time", "%.0f"), column.call("lost", "%d"), column.call("potions", "%d"), column.call("falls", "%d")])


func _fight_horde() -> Dictionary:
	await _clear_enemies()
	var center := _spawner._free_near(Vector3(_hero.global_position.x + 7.0, 0, _hero.global_position.z))
	for k in HORDE.size():
		var scene: PackedScene = _spawner.camp_scenes.get(HORDE[k])
		var enemy := scene.instantiate() as Enemy
		if k == 0:
			enemy.data = enemy.data.as_leader("Jefe de prueba")
		var angle := TAU * k / HORDE.size()
		_spawner.add_extra(enemy, center + Vector3(cos(angle), 0, sin(angle)) * 2.6)
	return await _fight(func() -> bool: return _alive_near(center, 40.0) == 0)


func _fight_one(scene: PackedScene, kind: StringName) -> Dictionary:
	await _clear_enemies()
	var spot := _spawner._free_near(Vector3(_hero.global_position.x + 6.0, 0, _hero.global_position.z))
	var enemy := scene.instantiate() as Enemy
	if kind == &"leader":
		enemy.data = enemy.data.as_leader("Jefe de prueba")
	elif kind != &"":
		enemy.data = EliteAffix.make_data(enemy.data, kind)
	_spawner.add_extra(enemy, spot)
	var center := spot
	return await _fight(func() -> bool: return _alive_near(center, 30.0) == 0)


func _clear_enemies() -> void:
	_spawner.clear_camps(false)
	for node in get_nodes_in_group(&"enemies"):
		node.queue_free()
	await process_frame
	await process_frame


func _refill() -> void:
	_hero.health.heal(_hero.health.max_health)
	var belt := _hero.progression.potions
	belt._counts[PotionBelt.HEALTH] = belt.capacity()


func _nearest() -> Node3D:
	var best: Node3D = null
	var best_d := 40.0
	for node in get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		var d := enemy.global_position.distance_to(_hero.global_position)
		if d < best_d:
			best_d = d
			best = enemy
	return best


func _alive_near(center: Vector3, radius: float) -> int:
	var count := 0
	for node in get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy and enemy.is_alive() and enemy.global_position.distance_to(center) < radius:
			count += 1
	return count


func _members(camp: Dictionary) -> String:
	var names := []
	for member: Variant in camp["members"]:
		names.append(str(member))
	return ("%s (jefe)" % ", ".join(names)) if camp.has("leader") else ", ".join(names)


func _camp_spot(camp: Dictionary) -> String:
	var at: Vector3 = camp["at"]
	return "(%.0f, %.0f)" % [at.x, at.z]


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
