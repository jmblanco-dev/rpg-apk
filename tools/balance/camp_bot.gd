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
##   Godot --headless --fixed-fps 60 --path . -s res://tools/balance/camp_bot.gd -- [lugar] [--build dagas|espada] [--camp N] [--common] [--elites] [--sendas [--horde]] [--classes] [--rare | --epic] [--floors] [--waves] [--no-rule] [--level N] [--slot N] [--health X | --rule A B] [--leader X] [--damage X] [--extra N]
##
## Sin --elites sólo los campamentos; con --elites sólo los élites (en el bosque).
##
## Con --classes, las cinco clases como la primera vez que pasan por la zona: arma básica,
## su conjunto estándar Poco común (común con --common), el nivel de la zona y sin talentos
## (las dos habilidades con las que viene el arma). Al acabar cada clase, una línea
## «RESUMEN» con la mediana y los extremos.
##
## Con --floors, además de los cuatro lugares, los pisos 2 y 3 del templo y las Raíces
## hondas (segundo piso de la cueva), que es donde están sus jefes de grupo.
##
## Con --level N, el héroe lleva ese nivel en vez del del medio de la zona (los enemigos
## toman el suyo dentro de la franja del lugar, como en el juego).
##
## Con --waves, en vez de campamentos, las peleas por oleadas tal como las lanza el juego:
## las seis salas de reto del templo, el reto de las Raíces hondas, las seis alimañas de la
## misión de la higuera (a nivel 4 y 6) y la Prueba del ocaso (a nivel 10 y 12). Sin descanso entre oleadas; hasta 300 s. Con --only a,b sólo esos retos
## (t1_guard, t1_map, t2_jars, t2_roots, t3_trial, t3_guard, c_depths, vermin, dusk). Con --no-rule, los enemigos
## comunes salen sin su vida por nivel (EnemyData.level_health): cómo era antes de v1.0.
##
## Con --rare o --epic, el mismo equipo en esa calidad (sin ellas, Poco común; con --common,
## Común): la cota de un héroe que ya ha mejorado su equipo.
##
## Con --trace, una línea por segundo de cada pelea: dónde está el héroe, a quién apunta y
## qué enemigo tiene más cerca (y si algo sólido lo tapa).
##
## Con --slot N, la partida de prueba va en su propia carpeta: se pueden lanzar varias
## medidas a la vez (una por --slot distinto).
##
## Para probar un ajuste sin tocar el juego (se aplica a los enemigos ya puestos, encima
## de lo que el juego ya les da: desde v1.0, su vida × 0,75 × su nivel):
## --health X multiplica la vida de los enemigos del campamento (--rule A B, por A + B × el
## nivel del enemigo, que es el del héroe dentro de la franja de la zona), --leader X la del jefe de
## grupo además de lo anterior, --damage X su daño (sobre el que ya tienen) y --extra N
## añade N miembros normales más (repitiendo los del campamento).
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
## [lugar, nivel del héroe, piso]: el nivel del medio de la franja de cada zona
## (RegionOne.LEVELS). Con --floors, también los pisos 2 y 3 del templo y las Raíces hondas.
const PLACES := [["forest", 5, 0], ["grotto", 5, 0], ["cave", 7, 0], ["temple", 9, 1]]
const FLOORS := [["temple", 9, 2], ["temple", 10, 3], ["cave", 11, 1]]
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
## Peleas por oleadas (--waves): [nombre, lugar, piso, nivel del héroe, reto].
const WAVE_FIGHTS := [
	["Templo 1 · guardia", "temple", 1, 9, &"t1_guard"],
	["Templo 1 · mapa", "temple", 1, 9, &"t1_map"],
	["Templo 2 · tinajas", "temple", 2, 9, &"t2_jars"],
	["Templo 2 · raíces", "temple", 2, 9, &"t2_roots"],
	["Templo 3 · prueba", "temple", 3, 10, &"t3_trial"],
	["Templo 3 · guardia", "temple", 3, 10, &"t3_guard"],
	["Raíces hondas", "cave", 1, 11, &"c_depths"],
	["Alimañas de la higuera", "forest", 0, 4, &"vermin"],
	["Alimañas de la higuera", "forest", 0, 6, &"vermin"],
	["Prueba del ocaso", "forest", 0, 10, &"dusk"],
	["Prueba del ocaso", "forest", 0, 12, &"dusk"],
]
const WAVES_LIMIT := 300.0
## Los cuatro enemigos comunes (para --no-rule).
const COMMONS := ["ash_wolf", "hop_shroom", "root_wraith", "armored_beetle"]
## --classes: las cinco clases sin senda ni talentos, al nivel de la zona.
const CLASS_BUILDS := ["caballero", "bárbaro", "pícaro", "mago", "arquero"]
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
	if args.has("--classes"):
		builds = CLASS_BUILDS
	if args.has("--build"):
		builds = [args[args.find("--build") + 1]]
	# Campamentos siempre iguales: los élites al azar se miden aparte.
	EliteAffix.chance = 0.0
	# --no-rule: las fichas se comparten, así que basta con quitarles la vida por nivel aquí.
	var kept: Array[EnemyData] = []
	if args.has("--no-rule"):
		for id: String in COMMONS:
			var data := load("res://resources/enemies/%s.tres" % id) as EnemyData
			data.level_health = 0.0
			kept.append(data)
	if args.has("--waves"):
		await _waves(builds)
		quit()
		return
	if args.has("--elites"):
		await _elites(builds)
		quit()
		return
	if args.has("--horde"):
		await _horde(builds)
		quit()
		return
	print("Lugar | nivel | equipo | campamento | miembros | resultado | tiempo | vida perdida (golpe más fuerte) | pociones | caídas")
	for entry: Array in PLACES + (FLOORS if args.has("--floors") else []):
		if only != "" and entry[0] != only:
			continue
		for build: String in builds:
			if SENDA_BUILDS.has(build) and not args.has("--classes"):
				entry = [entry[0], SENDA_LEVEL, entry[2]]
			if args.has("--level"):
				entry = [entry[0], int(args[args.find("--level") + 1]), entry[2]]
			await _load(entry[0], entry[1], build, entry[2])
			var floor_tag := "p%d · " % entry[2] if entry[2] > 0 and (entry[0] == "cave" or entry[2] > 1) else ""
			var rows: Array[Dictionary] = []
			for i in _spawner.camps.size():
				if args.has("--camp") and i != int(args[args.find("--camp") + 1]):
					continue
				var camp: Dictionary = _spawner.camps[i]
				var r: Dictionary = await _fight_camp(i)
				r["leader"] = camp.has("leader")
				r["size"] = (camp["members"] as Array).size()
				rows.append(r)
				print("%s | %d | %s | %s%d %s | %s | %s | %.1f s | %d %% (%d %%) | %d | %d" % [entry[0], entry[1], build, floor_tag, i, _camp_spot(camp), _members(camp), r.result, r.time, r.lost, r.biggest, r.potions, r.falls])
			if args.has("--classes") and not rows.is_empty():
				_summary(entry[0], entry[1], build, rows)
	quit()


## Una línea por clase y lugar: mediana y extremos del tiempo y de la vida perdida, también
## sólo de los campamentos con jefe de grupo y sólo de los de tres miembros.
func _summary(place: String, level: int, build: String, rows: Array[Dictionary]) -> void:
	var stats := func(list: Array, key: String) -> String:
		if list.is_empty():
			return "—"
		var values: Array = list.map(func(row: Dictionary) -> float: return float(row[key]))
		values.sort()
		return "%.1f–%.1f (mediana %.1f)" % [values[0], values[-1], values[values.size() / 2]]
	var total := func(key: String) -> int:
		var sum := 0
		for row in rows:
			sum += int(row[key])
		return sum
	var leaders := rows.filter(func(row: Dictionary) -> bool: return row.leader)
	var plain := rows.filter(func(row: Dictionary) -> bool: return not row.leader)
	var unclean := rows.filter(func(row: Dictionary) -> bool: return row.result != "limpio").size()
	print("RESUMEN | %s | %d | %s | %d campamentos | tiempo %s s | vida %s %% | sin jefe: tiempo %s · vida %s | con jefe: tiempo %s · vida %s | pociones %d | caídas %d | no limpios %d" % [
		place, level, build, rows.size(), stats.call(rows, "time"), stats.call(rows, "lost"),
		stats.call(plain, "time"), stats.call(plain, "lost"), stats.call(leaders, "time"), stats.call(leaders, "lost"),
		total.call("potions"), total.call("falls"), unclean])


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


func _load(place: String, level: int, build_name: String, floor_: int = 0) -> void:
	var build: Dictionary = BUILDS[build_name] if BUILDS.has(build_name) else _senda_build(build_name)
	var args := OS.get_cmdline_user_args()
	GameSession.use_storage(SAVE_DIR + ("_%s" % args[args.find("--slot") + 1] if args.has("--slot") else ""))
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	story.start_available()
	story.profile.story["seen"] = {}
	story.set_location(place)
	# El piso lo guarda la historia (RegionState): el templo, 1–3; la cueva, 0–1.
	if place == "temple":
		story.set_flag("r1_floor", floor_)
	elif place == "cave":
		story.set_flag("r1_cave_floor", floor_)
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
		var grade := WeaponQuality.Grade.UNCOMMON
		if args.has("--common"):
			grade = WeaponQuality.Grade.COMMON
		elif args.has("--rare"):
			grade = WeaponQuality.Grade.RARE
		elif args.has("--epic"):
			grade = WeaponQuality.Grade.EPIC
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
	if SENDA_BUILDS.has(build_name) and not OS.get_cmdline_user_args().has("--classes"):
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
	_tweak_camp(i)
	return await _fight(func() -> bool: return _spawner.camp_alive_count() == 0 and _alive_near(center, 25.0) == 0)


## Un número de la línea de órdenes (--health 2.5), o `fallback` si no está.
func _option(flag: String, fallback: float) -> float:
	var args := OS.get_cmdline_user_args()
	return float(args[args.find(flag) + 1]) if args.has(flag) else fallback


## Ajustes de prueba sobre el campamento `i` recién puesto (--extra, --health, --leader,
## --damage): no tocan el juego, sólo a estos enemigos.
func _tweak_camp(i: int) -> void:
	var camp: Dictionary = _spawner.camps[i]
	var members: Array = camp["members"]
	var first := 1 if camp.has("leader") and members.size() > 1 else 0
	var pool: Array = members.slice(first)
	var enemies: Array = (_spawner._camp_alive[i] as Array).duplicate()
	for k in int(_option("--extra", 0.0)):
		var scene: PackedScene = _spawner.camp_scenes.get(pool[k % pool.size()])
		if scene == null:
			continue
		var enemy := scene.instantiate() as Enemy
		enemy.data = enemy.data.duplicate() as EnemyData
		enemy.data.attack_damage = roundi(enemy.data.attack_damage * EnemySpawner.CAMP_DAMAGE)
		var angle := TAU * k / 3.0 + 0.9 + i * 1.3
		_spawner.add_extra(enemy, (camp["at"] as Vector3) + Vector3(cos(angle), 0, sin(angle)) * (EnemySpawner.CAMP_SPREAD + 1.2))
		enemies.append(enemy)
	var health := _option("--health", 1.0)
	# --rule A B: la vida crece con el nivel del enemigo (A + B × nivel), en vez de un
	# número fijo: el héroe gana daño más deprisa que los enemigos vida.
	var args := OS.get_cmdline_user_args()
	if args.has("--rule"):
		var at := args.find("--rule")
		health = float(args[at + 1]) + float(args[at + 2]) * EnemyScaling.effective_level(_hero.level.level)
	var leader := _option("--leader", 1.0)
	var damage := _option("--damage", 1.0)
	for enemy: Enemy in enemies:
		var factor := health * (leader if enemy.data.leader else 1.0)
		if not is_equal_approx(factor, 1.0):
			enemy.data.max_health = maxi(1, roundi(enemy.data.max_health * factor))
			enemy.health.set_max_health(enemy.data.max_health, true)
		if not is_equal_approx(damage, 1.0):
			enemy.data.attack_damage = maxi(1, roundi(enemy.data.attack_damage * damage))


## Pelea hasta que `done` diga que sí, el tiempo se acabe o el héroe caiga muchas veces.
func _fight(done: Callable, limit: float = LIMIT_SECONDS) -> Dictionary:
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
	var trace := OS.get_cmdline_user_args().has("--trace")
	# Para rodear lo que no deja avanzar: dónde estaba la última vez que avanzó, cuánto
	# lleva sin moverse de ahí, cuánto le queda de rodeo y por qué lado.
	var anchor := _hero.global_position
	var still_for := 0.0
	var round_for := 0.0
	var round_side := 1.0
	while time < limit:
		await physics_frame
		var step := 1.0 / Engine.physics_ticks_per_second
		time += step
		_main.get_node("HUD").dialogue.skip_all()
		# --trace: cada segundo, dónde está el héroe, a quién apunta y qué tiene más cerca.
		if trace and int(time) != int(time - step):
			var near := _nearest()
			print("    %.0f s · héroe en (%.1f, %.1f) con %d/%d · objetivo %s · más cerca: %s · vivos %d%s" % [time, _hero.global_position.x, _hero.global_position.z,
				_hero.health.current, _hero.health.max_health, ((_hero.combat.target as Enemy).data.id if _hero.combat.target else &"ninguno"),
				("%s en (%.1f, %.1f) a %.1f m, %s" % [(near as Enemy).data.id, near.global_position.x, near.global_position.z, near.global_position.distance_to(_hero.global_position),
					"a la vista" if WorldQuery.has_line_of_sight(_hero, _hero.global_position + Vector3.UP, near.global_position + Vector3.UP) else "TAPADO"]) if near else "nada",
				get_nodes_in_group(&"enemies").size(), " · a tiro" if _hero.combat.is_target_in_reach() else ""])
			# Y qué le deja o no moverse y atacar.
			print("      mando %s · velocidad %.1f (tope %.1f × %.2f × %.2f)%s%s%s%s%s" % [str(_hero.move_input.snapped(Vector3.ONE * 0.1)), _hero.velocity.length(), _hero.get_move_speed(),
				_hero.combat.get_move_multiplier(), _hero.skills.get_move_multiplier(), " · guionizado" if _hero.scripted else "", " · habilidad en curso" if _hero.skills.is_active() else "",
				" · la habilidad fija el movimiento" if _hero.skills.locks_movement() else "", " · esquivando" if _hero.dodge.is_active else "", " · atacando" if _hero.combat.is_attacking else ""])
			# Contra qué choca (lo que no es suelo).
			for i in _hero.get_slide_collision_count():
				var bump := _hero.get_slide_collision(i)
				if bump.get_normal().y > 0.7:
					continue
				var body := bump.get_collider() as Node
				var piece := ""
				var body_3d := body as CollisionObject3D
				if body_3d:
					var owner_node := body_3d.shape_owner_get_owner(body_3d.shape_find_owner(bump.get_collider_shape_index())) as Node3D
					if owner_node:
						var shape := (owner_node as CollisionShape3D).shape if owner_node is CollisionShape3D else null
						piece = " · pieza %s (%s) en (%.1f, %.1f, alto %.2f)%s" % [owner_node.name, shape.get_class() if shape else "?", owner_node.global_position.x, owner_node.global_position.z, owner_node.global_position.y,
							(" tamaño %s" % str((shape as BoxShape3D).size)) if shape is BoxShape3D else (" radio %.2f alto %.2f" % [(shape as CylinderShape3D).radius, (shape as CylinderShape3D).height]) if shape is CylinderShape3D else ""]
				print("      choca con %s en (%.2f, %.2f, alto %.2f)%s" % [body.get_path() if body else "?", bump.get_position().x, bump.get_position().z, bump.get_position().y, piece])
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
		if nearest == null:
			# Un espectro emboscado bajo tierra no es objetivo hasta que el héroe se acerca
			# (BeastAI: a menos de 0,6 de su alcance de aviso). Como haría una persona, ir
			# hacia su montículo. Sin esto, el que pelea de lejos (o mata al resto sin
			# acercarse) se quedaba quieto 90 s y el campamento salía como «tiempo» (v1.0).
			var hidden := _nearest_hidden()
			if hidden:
				move = hidden.global_position - _hero.global_position
				move.y = 0.0
				move = move.normalized() if move.length() > 0.6 else Vector3.ZERO
		# Algo fino en medio (un poste, un tronco): como haría una persona, rodearlo de lado
		# en vez de empujar contra él. También con el enemigo a tiro por distancia (v1.0):
		# el héroe pegaba al tronco y el enemigo, que tampoco lo rodea, no llegaba a él; los
		# dos se quedaban así los 90 s.
		var blocked := nearest != null and not WorldQuery.has_line_of_sight(_hero, _hero.global_position + Vector3.UP, nearest.global_position + Vector3.UP)
		if nearest and (blocked or not _hero.combat.is_target_in_reach()):
			move = nearest.global_position - _hero.global_position
			move.y = 0.0
			move = move.normalized()
			if blocked:
				move = (move + move.cross(Vector3.UP) * 1.5).normalized()
		# Algo bajo que no tapa la vista (una columna caída): el héroe empuja contra ello sin
		# avanzar. Como haría una persona, si lleva medio segundo queriendo andar sin moverse
		# del sitio, lo rodea un rato, cada vez por un lado. Vale igual camino de un enemigo a
		# la vista que de un espectro enterrado (v1.0: el pícaro de la senda Sombra se quedaba
		# así cuatro minutos en la Sala de la prueba; AUDIT §50).
		var pushing := move.length() > 0.1 and not _hero.skills.is_active() and not _hero.combat.is_attacking and not _hero.dodge.is_active
		if pushing and _hero.global_position.distance_to(anchor) < 0.4:
			still_for += step
			if still_for >= 0.5:
				still_for = 0.0
				round_for = 0.8
				round_side = -round_side
		elif pushing or move.length() <= 0.1:
			still_for = 0.0
			anchor = _hero.global_position
		if round_for > 0.0 and move.length() > 0.1:
			round_for -= step
			move = (move + move.cross(Vector3.UP) * 1.5 * round_side).normalized()
		_steer(move)
		var close := nearest != null and _hero.combat.is_target_in_reach()
		_hero.set_attack_pressed(close)
		if close:
			# Una petición por fotograma: Player se queda con la última. Pidiendo las dos, la
			# secundaria pisaba siempre a la principal y el bot no lanzaba nunca la fuerte (v1.0).
			var main_ready := _hero.skills.check_use(PlayerSkill.Slot.MAIN) == ""
			_hero.request_skill(PlayerSkill.Slot.MAIN if main_ready else PlayerSkill.Slot.SECONDARY)
	if result == "tiempo" or result == "muro":
		# Todo lo que sigue vivo, también lo que no es objetivo (bajo tierra): dónde está,
		# en qué estado y desde cuándo.
		for node in _spawner.get_children():
			var left := node as Enemy
			if left and left.is_alive():
				var brain := left.brain
				print("    vivo: %s en (%.1f, %.1f, alto %.2f) a %.1f m · %d/%d de vida · %s · estado %s desde hace %.1f s · invulnerable %s" % [
					left.data.id, left.global_position.x, left.global_position.z, left.global_position.y, left.global_position.distance_to(_hero.global_position),
					left.health.current, left.health.max_health, "objetivo" if left.is_in_group(&"enemies") else "NO es objetivo",
					str(brain.get(&"state")), float(brain.get(&"state_time")), str(left.health.invulnerable)])
		print("    héroe en (%.1f, %.1f) · objetivo del héroe: %s · a tiro: %s" % [_hero.global_position.x, _hero.global_position.z, str(_hero.combat.target), str(_hero.combat.is_target_in_reach())])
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


## Oleadas (--waves): cada pelea la lanza el propio juego (el héroe entra en la sala de
## reto, o toca la piedra de la Prueba) y el bot pelea hasta que el juego la da por ganada.
func _waves(builds: Array) -> void:
	var args := OS.get_cmdline_user_args()
	print("OLEADAS | pelea | nivel | equipo | resultado | tiempo | vida perdida (golpe más fuerte) | pociones | caídas")
	for entry: Array in WAVE_FIGHTS:
		if args.has("--only") and not String(entry[4]) in args[args.find("--only") + 1].split(","):
			continue
		for build: String in builds:
			await _load(entry[1], entry[3], build, entry[2])
			await _clear_enemies()
			var region: RegionDirector = _main.get("region")
			var id: StringName = entry[4]
			var done: Callable
			if id == &"dusk":
				_hero.global_position = SideQuests.DUSK_CENTER
				region.side_quests._start()
				done = func() -> bool: return not region.side_quests.running
			elif id == &"vermin":
				# La misión de las alimañas: seis a la vez alrededor del nido.
				_hero.global_position = RegionOne.VERMIN_NEST + Vector3(6.0, 0, 0)
				region._place_vermin()
				done = func() -> bool:
					for enemy: Enemy in region._vermin:
						if is_instance_valid(enemy) and enemy.is_alive():
							return false
					return true
			elif id == CaveDepths.CHALLENGE:
				_hero.global_position = CaveDepths.HALL
				done = func() -> bool: return region.state.challenge_done(id)
			else:
				_hero.global_position = TempleLayout.center(TempleLayout.CHALLENGES[id][1])
				done = func() -> bool: return region.state.challenge_done(id)
			(_main.get_node("Camera") as IsoCamera).snap_to_target()
			var r: Dictionary = await _fight(done, WAVES_LIMIT)
			print("OLEADAS | %s | %d | %s | %s | %.1f s | %d %% (%d %%) | %d | %d" % [entry[0], entry[3], build, r.result, r.time, r.lost, r.biggest, r.potions, r.falls])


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


## Llega descansado, como quien viene andando del campamento anterior: vida y pociones
## enteras y, desde v1.0, también las habilidades listas y la energía y la resistencia
## llenas (antes cada pelea empezaba con las habilidades aún en enfriamiento de la
## anterior, medio segundo antes, y los campamentos parecían durar casi el doble).
func _refill() -> void:
	_hero.health.heal(_hero.health.max_health)
	var belt := _hero.progression.potions
	belt._counts[PotionBelt.HEALTH] = belt.capacity()
	_hero.skills.reset()
	_hero.energy = _hero.get_max_energy()
	_hero.stamina = _hero.get_max_stamina()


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


## El enemigo vivo más cercano que no es objetivo ahora mismo (bajo tierra).
func _nearest_hidden() -> Node3D:
	var best: Node3D = null
	var best_d := 40.0
	for node in _spawner.get_children():
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive() or enemy.is_in_group(&"enemies"):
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
