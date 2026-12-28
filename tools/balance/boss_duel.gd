extends SceneTree
## Duelo de un bot contra los jefes de la región 1 (v1.0). Sirve para ver, antes de jugarlo,
## si el ajuste ×1,4 deja a algún jefe demasiado fácil o injusto.
##
## El bot se acerca, ataca sin parar, lanza sus habilidades y bebe una poción de vida por
## debajo del 45 %. Con «esquiva», además, rueda en cuanto pisa un aviso del jefe (las
## marcas y franjas del suelo); sin ella, aguanta todo lo que le caiga. Un jugador de verdad
## queda entre los dos. El héroe lleva el nivel de su zona, equipo poco común de ese nivel y
## los atributos repartidos; sin talentos (cota prudente).
##
##   Godot --headless --fixed-fps 60 --path . -s res://tools/balance/boss_duel.gd -- [jefe] [--runs N] [--build B] [--reaction S] [--sets | --sendas [--first]] [--stand] [--sap] [--basic] [--plain [--kit]] [--trace] [--window S] [--level N] [--set S]
##
## Con --sets, en vez de los dos equipos de referencia, el héroe lleva cada conjunto entero
## (Épica, con el arma avanzada de su clase): compara el conjunto estándar y el avanzado de
## cada clase con la misma arma, para ver cuánto cambia la pelea el uno respecto al otro.
##
## Con --sendas (v1.0, docs/TALENTS.md), cada clase pelea tres veces con el mismo equipo
## (su conjunto estándar Épico y su arma avanzada) y los mismos seis puntos de talento del
## nivel 12: sin senda (tres pasivos, la primera habilidad y dos pasivos más) y con cada
## una de sus dos sendas (tres pasivos, la habilidad, la regla y la forma). La habilidad
## del árbol va puesta en los tres casos: la diferencia es sólo de la senda. Con --first,
## el conjunto es Poco común y el arma, la básica (la primera vez ante el jefe). Con menos
## nivel hay menos puntos y se aprende hasta donde llegan (en el 10, sin la forma).
##
## Con --reaction, el bot que esquiva tarda S segundos en reaccionar a cada aviso (una
## persona atenta, unos 0,3–0,5 s); sin ella, reacciona en el mismo fotograma.
##
## Con --sap, el bot usa el Cántaro de savia como un jugador: cuando el jefe levanta una
## coraza (la de brasas del Ciervo) y lo tiene a tiro, tarda SAP_REACTION s en verter la
## savia, con el enfriamiento del cántaro (el que pelea de lejos se acerca a verterla). Sin
## --sap el bot no la apaga nunca y pelea
## contra el 85 % de coraza desde el segundo 7: las clases que no matan antes parecen
## mucho más lentas de lo que son.
##
## Con --basic, el bot no lanza habilidades (sólo golpes básicos): la diferencia con la
## pelea normal es lo que aportan las habilidades. Con --window S, la pelea se corta a los
## S segundos y cuenta el daño hecho. Con «training_dummy» como jefe, el héroe (de nivel
## --level N, 10 si no se dice) pega a un muñeco que no se mueve ni se defiende: el daño
## por segundo limpio de cada clase.
## Con --set S (con --sets o --sendas), el héroe lleva el conjunto S en vez del suyo
## (cualquiera puede llevar cualquiera): lo que cuesta o da un conjunto a otra clase.
## Con --plain (junto a --sendas), sólo las cinco clases sin senda; con --kit, además, sin
## talentos y con las dos habilidades con las que viene el arma. Con --trace, una línea
## por ataque y por golpe que entra (para ver cuánto hace cada habilidad, o qué falla), cada
## segundo qué hace el jefe y si el héroe lo tiene a tiro y, antes, la vida, la defensa y la
## mitigación del héroe.

const SAVE_DIR := "user://tests/duel_save"
const LIMIT_SECONDS := 240.0
## Lo que tarda el bot en verter la savia desde que ve la coraza (--sap).
const SAP_REACTION := 0.6
## Hasta aquí se cuenta el «daño de apertura»: lo que tarda el Ciervo en cubrirse de brasas.
const OPENING_SECONDS := 7.0
## [jefe, nivel del héroe en esa pelea (docs/REGION1.md y xp_budget)].
const FIGHTS := [[&"withered_root", 7], [&"slime_king", 9], [&"ash_stag", 10], [&"sylvaryn", 12]]
const BUILDS := {
	"dagas": {"weapon": &"twin_daggers", "armor": [&"rogue_hood", &"rogue_jerkin", &"rogue_gloves", &"rogue_breeches", &"rogue_boots"], "split": {&"agility": 0.6, &"vitality": 0.4}},
	"espada": {"weapon": &"knight_sword", "armor": [&"squire_helm", &"squire_plate", &"squire_gauntlets", &"squire_greaves", &"squire_sabatons"], "split": {&"strength": 0.5, &"vitality": 0.5}},
}
## Conjuntos enteros (--sets): [arma, conjunto, reparto de atributos]. Mismo arma para los
## dos conjuntos de una clase, así la diferencia es sólo del conjunto.
const SET_BUILDS := {
	"piedra": [&"antler_aegis", &"stone_guardian", {&"strength": 0.5, &"vitality": 0.5}],
	"asta": [&"antler_aegis", &"antler_guard", {&"strength": 0.5, &"vitality": 0.5}],
	"berserker": [&"ember_cleaver", &"berserker_fury", {&"strength": 0.6, &"vitality": 0.4}],
	"ceniza": [&"ember_cleaver", &"living_cinder", {&"strength": 0.6, &"vitality": 0.4}],
	"duelista": [&"bark_fangs", &"duelist_edge", {&"agility": 0.6, &"vitality": 0.4}],
	"corteza": [&"bark_fangs", &"bark_stalker", {&"agility": 0.6, &"vitality": 0.4}],
	"eterista": [&"sap_staff", &"ether_mantle", {&"intellect": 0.6, &"vitality": 0.4}],
	"savia": [&"sap_staff", &"sap_mantle", {&"intellect": 0.6, &"vitality": 0.4}],
	"montaraz": [&"ivy_bow", &"strider_step", {&"agility": 0.6, &"vitality": 0.4}],
	"musgo": [&"ivy_bow", &"moss_trail", {&"agility": 0.6, &"vitality": 0.4}],
}


## Sendas (--sendas): [equipo de SET_BUILDS, prefijo de su rama, senda o "" sin senda].
const SENDA_BUILDS := {
	"caballero": ["piedra", "sw", &""], "baluarte": ["piedra", "sw", &"sw_baluarte"], "juicio": ["piedra", "sw", &"sw_juicio"],
	"bárbaro": ["berserker", "gs", &""], "furia": ["berserker", "gs", &"gs_furia"], "coloso": ["berserker", "gs", &"gs_coloso"],
	"pícaro": ["duelista", "dg", &""], "veneno": ["duelista", "dg", &"dg_veneno"], "sombra": ["duelista", "dg", &"dg_sombra"],
	"mago": ["eterista", "st", &""], "ascua": ["eterista", "st", &"st_ascua"], "escarcha": ["eterista", "st", &"st_escarcha"],
	"arquero": ["montaraz", "bw", &""], "halcón": ["montaraz", "bw", &"bw_halcon"], "zarza": ["montaraz", "bw", &"bw_zarza"],
}


## Arma básica de cada rama (--sendas --first).
const FIRST_WEAPONS := {"sw": &"knight_sword", "gs": &"greatsword", "dg": &"twin_daggers", "st": &"arcane_staff", "bw": &"hunter_bow"}


func _initialize() -> void:
	_run.call_deferred()


## Los seis puntos del nivel 12 en la rama del arma, con o sin senda, y su primera
## habilidad puesta en la ranura.
func _learn_senda(progression: CharacterProgression, prefix: String, senda: StringName) -> void:
	var passive := StringName("%s_p1" % prefix)
	var skill_node: TalentData = null
	for talent in progression.catalog.talents:
		if talent.is_skill_node() and String(talent.id).begins_with(prefix + "_") and talent.required_path_points == 3:
			skill_node = talent
	var ids: Array[StringName] = [passive, passive, passive, skill_node.id]
	if senda == &"":
		ids.append_array([passive, passive])
	else:
		ids.append_array([StringName("%s_rule" % senda), StringName("%s_form1" % senda)])
	# Por debajo del nivel 12 no hay seis puntos: se aprende hasta donde llegan (en el
	# nivel 10, la habilidad y la regla, sin la forma).
	for id in ids:
		if progression.talents.points_available() <= 0:
			break
		var problem := progression.invest_talent(id)
		if problem != "":
			push_error("boss_duel --sendas: %s → %s" % [id, problem])
	progression.select_skill(skill_node.path, 0, skill_node.unlocks_skill)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := 2
	var runs_at := args.find("--runs")
	if runs_at >= 0 and runs_at + 1 < args.size():
		runs = int(args[runs_at + 1])
	var only := args[0] if args.size() > 0 and not args[0].begins_with("--") else ""
	var fights: Array = FIGHTS.duplicate()
	if only == "training_dummy":
		var level_at := args.find("--level")
		fights = [[&"training_dummy", int(args[level_at + 1]) if level_at >= 0 and level_at + 1 < args.size() else 10]]
	print("Jefe | nivel | equipo | esquiva | resultado | tiempo | vida perdida (máx. de un golpe) | pociones | vida del jefe | esquivas · avisos | ataques · golpes al jefe | golpeado por | daño (por segundo) | daño en %d s | savia" % int(OPENING_SECONDS))
	for fight: Array in fights:
		if only != "" and String(fight[0]) != only:
			continue
		for build: String in (SENDA_BUILDS if args.has("--sendas") else SET_BUILDS if args.has("--sets") else BUILDS):
			if args.has("--build") and args[args.find("--build") + 1] != build:
				continue
			# --plain: de las de --sendas, sólo las cinco clases sin senda.
			if args.has("--plain") and SENDA_BUILDS.has(build) and SENDA_BUILDS[build][2] != &"":
				continue
			# --stand: sólo el bot que no esquiva (la mitad de duelos; contra el Ciervo el que
			# esquiva se pasa la pelea rodando y dice poco del equipo).
			for dodging in ([false] if args.has("--stand") else [true, false]):
				for run in runs:
					var r: Dictionary = await _duel(fight[0], fight[1], build, dodging)
					print("%s | %d | %s | %s | %s | %.0f s | %d %% (%d %%) | %d | %d %% | %d · %d | %d · %d | %s | %d (%.0f/s) | %d | %d" % [fight[0], fight[1], build, "sí" if dodging else "no",
						r.result, r.time, r.lost, r.biggest, r.potions, r.boss_left, r.dodges, r.warned, r.swings, r.landed, r.sources, r.dealt, r.dealt / maxf(r.time, 0.1), r.opening, r.sap])
	quit()


func _duel(boss_id: StringName, level: int, build_name: String, dodging: bool) -> Dictionary:
	var senda_build: Array = SENDA_BUILDS.get(build_name, [])
	var build: Dictionary = BUILDS[build_name] if BUILDS.has(build_name) else _set_build(senda_build[0] if not senda_build.is_empty() else build_name)
	# --first: como la primera vez que se llega al jefe. El mismo conjunto en Poco común y
	# el arma básica de la clase, en vez del equipo del final de la región.
	if OS.get_cmdline_user_args().has("--first") and not senda_build.is_empty():
		build["quality"] = WeaponQuality.Grade.UNCOMMON
		build["weapon"] = FIRST_WEAPONS[senda_build[1]]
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
	story.set_location("plaza")
	GameSession.save_now()
	change_scene_to_file("res://scenes/main/main.tscn")
	for i in 60:
		await process_frame
	var main := current_scene
	var hud := main.get_node("HUD")
	hud.dialogue.skip_all()
	var hero := main.get_node("Player") as Player
	var progression := hero.progression
	while progression.profile.level < level:
		progression.grant_xp(200)
	# Equipo poco común de su nivel y atributos repartidos.
	var inventory := progression.inventory
	for id: StringName in [build.weapon] + build.armor:
		var item := GearItem.create(id, build.get("quality", WeaponQuality.Grade.UNCOMMON), "", level)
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
	# --kit: sin talentos, con las dos habilidades con las que viene el arma.
	if not senda_build.is_empty() and not OS.get_cmdline_user_args().has("--kit"):
		_learn_senda(progression, senda_build[1], senda_build[2])
	for i in 20:
		await process_frame
		hud.dialogue.skip_all()
	hero.health.heal(hero.health.max_health)
	if OS.get_cmdline_user_args().has("--trace"):
		print("  héroe: vida %d · defensa %.1f · mitigación %.0f %% · daño recibido ×%.2f" % [
				hero.health.max_health, hero.stats.get_value(Stat.DEFENSE),
				100.0 * hero.stats.get_mitigation(), hero.stats.get_value(Stat.DAMAGE_TAKEN)])
	# Ningún otro enemigo: sólo el jefe, a 7 m.
	for node in get_nodes_in_group(&"enemies"):
		node.queue_free()
	main.get("spawner").set_process(false)
	main.get("spawner").set_physics_process(false)
	# Un claro: un sitio sin nada sólido a 9 m a la redonda (en la plaza hay muros y el altar).
	# Sylvaryn necesita el suyo entero: planea a 8 m del centro y su picado llega a 12 m.
	var arena := RegionOne.LAIR_RADIUS if boss_id == &"sylvaryn" else 9.0
	var spot := _clearing(hero, arena)
	hero.global_position = spot
	(main.get_node("Camera") as IsoCamera).snap_to_target()
	await physics_frame
	# El escalado de su zona (en la Plaza no hay): el jefe crece con el nivel del héroe.
	EnemyScaling.zone_levels = Vector2i(level, level)
	var boss: Enemy = main.get("spawner").spawn_special(load("res://scenes/enemies/%s.tscn" % boss_id), 0.0, spot + Vector3(0, 0, -6), false)
	# Sylvaryn da por hecho que su claro está en el origen (la Hondonada). Aquí el claro es
	# otro: sin esto volaba sobre el centro de la Plaza, entre muros, y el picado dejaba al
	# héroe detrás de algo sólido, sin verla (AUDIT §50).
	if boss.brain is SylvarynAI:
		(boss.brain as SylvarynAI)._center = spot
	var max_hp := float(hero.health.max_health)
	var hp_before := float(hero.health.current)
	var lost := 0.0
	var biggest := 0.0
	var potions := 0
	var time := 0.0
	var result := "tiempo"
	var dodge_wait := 0.0
	var reaction := 0.0
	var reaction_at := OS.get_cmdline_user_args().find("--reaction")
	if reaction_at >= 0:
		reaction = float(OS.get_cmdline_user_args()[reaction_at + 1])
	var seen_for := 0.0
	var dodges := 0
	var warned := 0
	var boss_left := 100
	# Quién pega: el jefe o su séquito.
	var sources := {}
	var tally := {"swings": 0, "landed": 0, "dealt": 0, "opening": 0, "time": 0.0, "sap": 0}
	var user_args := OS.get_cmdline_user_args()
	var trace := user_args.has("--trace")
	var use_sap := user_args.has("--sap")
	var basic_only := user_args.has("--basic")
	var limit := LIMIT_SECONDS
	var window_at := user_args.find("--window")
	if window_at >= 0 and window_at + 1 < user_args.size():
		limit = float(user_args[window_at + 1])
	var sap_cooldown := 0.0
	var armor_seen := 0.0
	boss.health.damaged.connect(func(amount: int, _from: Vector3) -> void:
		tally.dealt += amount
		if trace:
			print("  %.2f s · daño %d" % [tally.time, amount])
		if tally.time <= OPENING_SECONDS:
			tally.opening += amount)
	hero.combat.attack_started.connect(func(_t, _d, finisher: bool, combo: int) -> void:
		tally.swings += 1
		if trace:
			print("  %.2f s · ataque %d%s · a %.1f m" % [tally.time, combo, " (remate)" if finisher else "", TargetFinder.flat_distance(hero.global_position, boss.global_position) if is_instance_valid(boss) else -1.0]))
	hero.combat.hit_dealt.connect(func(enemy: Enemy, _c, _k) -> void:
		if enemy == boss:
			tally.landed += 1)
	hero.health.damaged.connect(func(amount: int, from: Vector3) -> void:
		var key := "jefe" if is_instance_valid(boss) and from.distance_to(boss.global_position) < 4.0 else "otros"
		sources[key] = sources.get(key, 0) + amount)
	while time < limit:
		await physics_frame
		var delta := 1.0 / Engine.physics_ticks_per_second
		time += delta
		tally.time = time
		hud.dialogue.skip_all()
		var hp := float(hero.health.current)
		if hp < hp_before:
			lost += hp_before - hp
			biggest = maxf(biggest, hp_before - hp)
		hp_before = hp
		if hero.health.is_dead:
			result = "muere"
			break
		if not is_instance_valid(boss) or boss.health.is_dead:
			result = "gana"
			boss_left = 0
			break
		boss_left = int(100.0 * boss.health.current / boss.health.max_health)
		# --trace: cada segundo, qué hace el jefe y si el héroe lo tiene a tiro.
		if trace and int(time) != int(time - delta):
			var brain := boss.brain
			var doing := str(brain.get("state"))
			if brain is SylvarynAI:
				doing = SylvarynAI.State.keys()[(brain as SylvarynAI).state]
			print("  %.0f s · jefe %s%s · vida %d %% · a %.1f m · %s · objetivo %s · héroe en %s" % [time, doing, " (invulnerable)" if boss.health.invulnerable else "", boss_left, TargetFinder.flat_distance(hero.global_position, boss.global_position), "a tiro" if hero.combat.is_target_in_reach() else "fuera de alcance", "el jefe" if hero.combat.target == boss else str(hero.combat.target), "(%.1f, %.1f)" % [hero.global_position.x, hero.global_position.z]])
		if hp < max_hp * 0.45 and progression.potions.count(PotionBelt.HEALTH) > 0:
			if hero.drink(PotionBelt.HEALTH) == "":
				potions += 1
		dodge_wait -= delta
		# --sap: la savia apaga la coraza (lo mismo que hace SapJug.bind con un jefe).
		sap_cooldown -= delta
		armor_seen = armor_seen + delta if boss.armor_active() else 0.0
		if use_sap and armor_seen >= SAP_REACTION and sap_cooldown <= 0.0 \
				and TargetFinder.flat_distance(hero.global_position, boss.global_position) <= SapJug.CONE_REACH + boss.get_radius():
			boss.break_armor(SapJug.ARMOR_BREAK)
			sap_cooldown = SapJug.COOLDOWN
			tally.sap += 1
		var danger := _danger_at(boss, hero.global_position) if dodging else Vector3.INF
		# Reflejos de persona (--reaction S): no ve el aviso hasta S segundos después de pisarlo.
		if danger.is_finite():
			seen_for += delta
			if seen_for < reaction:
				danger = Vector3.INF
		else:
			seen_for = 0.0
		var to_boss := boss.global_position - hero.global_position
		to_boss.y = 0.0
		var move := Vector3.ZERO
		if danger.is_finite():
			warned += 1
		if danger.is_finite() and dodge_wait <= 0.0:
			dodges += 1
			var away := hero.global_position - danger
			away.y = 0.0
			if away.length() < 0.2:
				away = to_boss.cross(Vector3.UP)
			move = away.normalized()
			_steer(hero, move)
			hero.request_dodge()
			dodge_wait = 0.5
			hero.set_attack_pressed(false)
			continue
		if danger.is_finite():
			var away := hero.global_position - danger
			away.y = 0.0
			move = away.normalized() if away.length() > 0.2 else to_boss.cross(Vector3.UP).normalized()
		elif not hero.combat.is_target_in_reach():
			move = to_boss.normalized()
		elif use_sap and armor_seen >= SAP_REACTION and to_boss.length() > SapJug.CONE_REACH + boss.get_radius():
			# Con la coraza puesta, el que pelea de lejos (bastón, arco) se acerca a verter la
			# savia, como haría un jugador: si no, pelea contra el 85 % hasta que el jefe venga.
			move = to_boss.normalized()
		_steer(hero, move)
		var close := hero.combat.is_target_in_reach()
		hero.set_attack_pressed(close and not danger.is_finite())
		if close and not danger.is_finite() and not basic_only:
			# Una petición por fotograma: Player se queda con la última. Pidiendo las dos, la
			# secundaria pisaba siempre a la principal y el bot no lanzaba nunca la fuerte (v1.0).
			var main_ready := hero.skills.check_use(PlayerSkill.Slot.MAIN) == ""
			hero.request_skill(PlayerSkill.Slot.MAIN if main_ready else PlayerSkill.Slot.SECONDARY)
	_steer(hero, Vector3.ZERO)
	hero.set_attack_pressed(false)
	return {"result": result, "time": time, "lost": int(100.0 * lost / max_hp), "biggest": int(100.0 * biggest / max_hp), "potions": potions, "boss_left": boss_left, "dodges": dodges, "warned": warned, "sources": str(sources), "swings": tally.swings, "landed": tally.landed, "dealt": tally.dealt, "opening": tally.opening, "sap": tally.sap}


## Un equipo de SET_BUILDS con la forma de los de BUILDS: las seis piezas del conjunto, Épicas.
func _set_build(build_name: String) -> Dictionary:
	var entry: Array = SET_BUILDS[build_name]
	var args := OS.get_cmdline_user_args()
	var set_at := args.find("--set")
	var set_id: StringName = StringName(args[set_at + 1]) if set_at >= 0 and set_at + 1 < args.size() else entry[1]
	var gear_set := GearSetCatalog.get_default().find(set_id)
	return {"weapon": entry[0], "armor": Array(gear_set.pieces), "split": entry[2], "quality": WeaponQuality.Grade.EPIC}


## El centro del aviso del jefe que pisa el héroe (INF si ninguno). Los avisos son planos
## en el suelo (marcas, franjas) que el jefe coloca por su cuenta (`top_level`).
func _danger_at(boss: Enemy, at: Vector3) -> Vector3:
	if not is_instance_valid(boss):
		return Vector3.INF
	for node in boss.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.name == &"BlobShadow" or not mesh.is_visible_in_tree() or not (mesh.mesh is PlaneMesh or mesh.mesh is QuadMesh):
			continue
		var local := mesh.global_transform.affine_inverse() * at
		var box := mesh.mesh.get_aabb().grow(0.5)
		if absf(local.x) <= maxf(absf(box.position.x), absf(box.end.x)) and absf(local.z) <= maxf(absf(box.position.z), absf(box.end.z)) and absf(local.y) < 2.0:
			return mesh.global_position
	return Vector3.INF


## El punto más cercano al héroe sin decorado sólido en 9 m (rayos en 16 direcciones).
func _clearing(hero: Player, radius: float = 9.0) -> Vector3:
	var origin := hero.global_position
	# Más rayos cuanto más grande el claro: que no quede un hueco de más de ~2 m en el borde.
	var rays := maxi(16, ceili(TAU * radius / 2.0))
	for ring in range(0, 90, 3):
		for k in maxi(1, ring * 2):
			var angle := TAU * k / maxi(1, ring * 2)
			var c := origin + Vector3(cos(angle), 0, sin(angle)) * ring
			var clear := true
			for d in rays:
				var dir := Vector3(cos(TAU * d / rays), 0, sin(TAU * d / rays))
				if not WorldQuery.has_line_of_sight(hero, c, c + dir * radius):
					clear = false
					break
			if clear:
				return c
	# No hay un claro así de grande: el mayor que haya.
	if radius > 9.0:
		print("  (sin un claro de %.0f m: se busca uno de %.0f m)" % [radius, radius - 2.0])
		return _clearing(hero, radius - 2.0)
	return origin


## Mueve el héroe como el joystick: las acciones de movimiento con su fuerza.
func _steer(hero: Player, direction: Vector3) -> void:
	var camera := hero.get_viewport().get_camera_3d()
	var right := Vector3.RIGHT
	var forward := Vector3.FORWARD
	if camera:
		right = Vector3(camera.global_basis.x.x, 0, camera.global_basis.x.z).normalized()
		forward = Vector3(-camera.global_basis.z.x, 0, -camera.global_basis.z.z).normalized()
	var x := direction.dot(right)
	var y := -direction.dot(forward)
	_press(InputSetup.MOVE_RIGHT, maxf(x, 0.0))
	_press(InputSetup.MOVE_LEFT, maxf(-x, 0.0))
	_press(InputSetup.MOVE_DOWN, maxf(y, 0.0))
	_press(InputSetup.MOVE_UP, maxf(-y, 0.0))


func _press(action: StringName, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)
