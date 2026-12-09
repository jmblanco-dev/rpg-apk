extends SceneTree
## Test de humo del flujo de juego (headless), con un guardado aislado:
##   sin héroe → pantalla de creación → crear heroína → escena de juego →
##   enemigos, esquiva, experiencia por bajas, ficha y talentos →
##   guardado y recarga → derrota y reinicio conservando el progreso.
## Uso: godot --headless --path . -s res://tests/smoke_main.gd

const SAVE_DIR := "user://tests/smoke_save"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	print(("  ✓ " if condition else "  ✗ ") + message)
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


## Espera (hasta `limit` frames) a que la escena actual sea del tipo pedido.
func _wait_scene(check: Callable, limit: int = 120) -> Node:
	for i in limit:
		if current_scene != null and check.call(current_scene):
			return current_scene
		await physics_frame
	return null


func _abort(message: String) -> void:
	_check(false, message)
	print("\nSmoke: abortado")
	quit(1)


## Pone un enemigo delante del jugador (o null si no hay).
func _enemy_in_front(player: Player, distance: float) -> Enemy:
	var enemies := get_nodes_in_group(&"enemies")
	if enemies.is_empty():
		return null
	var enemy: Enemy = null
	# Un slime que no esté saltando (en el aire no se le puede aturdir; el hongo huye).
	for node in enemies:
		var slime := (node as Enemy).brain as SlimeAI
		if slime and (enemy == null or slime.state in [SlimeAI.State.IDLE, SlimeAI.State.CHASE, SlimeAI.State.RECOVER]):
			enemy = node as Enemy
			if slime.state != SlimeAI.State.LEAP:
				break
	if enemy == null:
		return null
	# En el centro de la arena no hay obstáculos entre ambos.
	player.global_position = Vector3(0, player.global_position.y, -2.0)
	player.facing = Vector3(0, 0, 1)
	enemy.global_position = player.global_position + Vector3(0, 0, distance)
	enemy.health.invulnerable = false
	return enemy


func _try_weapon(player: Player, weapon_id: StringName) -> void:
	player.progression.equip_weapon(weapon_id)
	await _frames(2)
	var data := player.equipment.get_weapon_data()
	_check(data.variant_id == weapon_id, "%s: equipada" % data.display_name)
	# Los enemigos siguen atacando durante la prueba: que no muera a mitad.
	_check(not player.health.is_dead, "%s: el jugador sigue vivo (%d PV)" % [data.display_name, player.health.current])
	player.health.heal(99999)
	# Ataque básico.
	var attacks_before := player.combat.attack_count
	var enemy := _enemy_in_front(player, minf(1.6, data.attack_range - 0.2))
	# Sin pulsar el botón no ataca aunque tenga un enemigo delante.
	for i in 30:
		if enemy and is_instance_valid(enemy):
			enemy.global_position = player.global_position + Vector3(0, 0, minf(1.6, data.attack_range - 0.2))
		await physics_frame
	_check(player.combat.attack_count == attacks_before, "%s: no ataca sin pulsar" % data.display_name)
	player.set_attack_pressed(true)
	for i in 90:
		if player.combat.attack_count > attacks_before:
			break
		if enemy and is_instance_valid(enemy):
			enemy.global_position = player.global_position + Vector3(0, 0, minf(1.6, data.attack_range - 0.2))
		await physics_frame
	var animating := player.animator.is_playing_action()
	player.set_attack_pressed(false)
	_check(player.combat.attack_count > attacks_before, "%s: ataca con el botón" % data.display_name)
	_check(animating, "%s: el golpe se anima (AnimationTree)" % data.display_name)
	await _frames(30)
	# Habilidad.
	enemy = _enemy_in_front(player, 2.0)
	if enemy == null:
		await _frames(120)
		enemy = _enemy_in_front(player, 2.0)
	await _use_skill(player, data, enemy, PlayerSkill.Slot.SECONDARY)
	await _frames(20)
	enemy = _enemy_in_front(player, 2.0)
	if enemy == null:
		await _frames(120)
		enemy = _enemy_in_front(player, 2.0)
	await _use_skill(player, data, enemy, PlayerSkill.Slot.MAIN)
	player.skills.reset()


func _use_skill(player: Player, data: WeaponData, enemy: Enemy, slot: PlayerSkill.Slot) -> void:
	var skill := data.get_skill(slot)
	var health_before := enemy.health.current if enemy else 0
	player.energy = player.get_max_energy()
	player.stamina = player.get_max_stamina()
	var energy_before := player.energy
	player.combat.target = enemy
	player.request_skill(slot)
	await _frames(2)
	_check(player.skills.get_cooldown_left(slot) > 0.0, "%s: se usa %s" % [data.display_name, skill.display_name])
	if skill.energy_cost > 0.0:
		_check(player.energy < energy_before - skill.energy_cost + 1.0, "%s: %s gasta energía" % [data.display_name, skill.display_name])
	if skill is ShieldBashSkill:
		await _frames(8)
		var stunned := enemy == null or not is_instance_valid(enemy) or not enemy.is_alive() or (enemy.brain as SlimeAI).state in [SlimeAI.State.STUNNED, SlimeAI.State.LEAP]
		_check(stunned, "Embestida aturde")
	await _frames(160)
	var hurt := enemy == null or not is_instance_valid(enemy) or not enemy.is_alive() or enemy.health.current < health_before
	_check(hurt, "%s: %s hace daño" % [data.display_name, skill.display_name])
	_check(not player.skills.is_active(), "%s: %s termina" % [data.display_name, skill.display_name])


func _check_ranged(main: Node, player: Player) -> void:
	(main.get_node("EnemySpawner") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	for node in get_nodes_in_group(&"enemies"):
		node.queue_free()
	await _frames(2)
	var caster := (load("res://scenes/enemies/spore_caster.tscn") as PackedScene).instantiate() as Enemy
	main.add_child(caster)
	caster.process_mode = Node.PROCESS_MODE_DISABLED
	_check(caster.brain is SporeCasterAI and caster.model is MushroomModel, "el hongo lanzaesporas se crea")
	var staff := player.equipment.get_weapon_data()
	# Columna en (-6, 3): hongo detrás, jugador delante.
	player.health.invulnerable = false
	player.health.heal(99999)
	player.global_position = Vector3(-6, player.global_position.y, 0.0)
	caster.global_position = Vector3(-6, caster.global_position.y, 6.0)
	await _frames(2)
	_check(not WorldQuery.has_line_of_sight(player, player.global_position, caster.global_position), "la columna corta la línea de visión")
	var life := player.health.current
	EnemyProjectile.fire(caster, caster.global_position, Vector3(0, 0, -1))
	var caster_life := caster.health.current
	MagicProjectile.launch(player.combat, staff.projectile, player.global_position + Vector3(0, 0, 0.6), Vector3(0, 0, 1), 1.0, 0.0, CharacterStats.DamageKind.MAGIC)
	await _frames(120)
	_check(player.health.current == life, "la espora enemiga no atraviesa la columna")
	_check(caster.health.current == caster_life, "el disparo del bastón no atraviesa la columna")
	# Sin obstáculos sí impactan.
	player.global_position = Vector3(0, player.global_position.y, -2.0)
	caster.global_position = Vector3(0, caster.global_position.y, 4.0)
	await _frames(2)
	EnemyProjectile.fire(caster, caster.global_position, Vector3(0, 0, -1))
	MagicProjectile.launch(player.combat, staff.projectile, player.global_position + Vector3(0, 0, 0.6), Vector3(0, 0, 1), 1.0, 0.0, CharacterStats.DamageKind.MAGIC)
	await _frames(90)
	_check(player.health.current < life, "la espora impacta con vía libre")
	_check(caster.health.current < caster_life, "el bastón impacta con vía libre")
	# Con la IA activa, apunta y dispara por sí solo.
	player.health.heal(99999)
	var shots := [0]
	(caster.brain as SporeCasterAI).fired.connect(func() -> void: shots[0] += 1)
	caster.process_mode = Node.PROCESS_MODE_INHERIT
	for i in 400:
		if shots[0] > 0:
			break
		player.global_position = Vector3(0, player.global_position.y, -2.0)
		await physics_frame
	_check(shots[0] > 0, "el hongo apunta y dispara al jugador")
	player.health.heal(99999)
	caster.queue_free()
	(main.get_node("EnemySpawner") as Node).process_mode = Node.PROCESS_MODE_INHERIT


func _run() -> void:
	GameSession.use_storage(SAVE_DIR)
	GameSession.get_storage().delete_all()

	# 1. Sin héroe, el juego manda a la creación.
	change_scene_to_file("res://scenes/main/main.tscn")
	var creation := await _wait_scene(func(node: Node) -> bool: return node is CharacterCreation) as CharacterCreation
	if creation == null:
		_abort("sin héroe guardado se abre la creación de personaje")
		return
	_check(true, "sin héroe guardado se abre la creación de personaje")
	creation.select_look("ranger")
	_check(creation.get_look() == "ranger", "se elige personaje en la creación")
	creation.set_hero_name("   ")
	_check(creation.confirm() == ERR_INVALID_PARAMETER, "un nombre vacío no se acepta")
	creation.set_hero_name("  Lyra  ")
	_check(creation.confirm() == OK, "se crea la heroína")

	# 2. Escena de juego con el héroe creado.
	var main := await _wait_scene(func(node: Node) -> bool: return node.name == "Main")
	if main == null:
		_abort("tras crear el héroe se entra en el juego")
		return
	await _frames(5)
	_check(true, "tras crear el héroe se entra en el juego")
	var player := main.get_node("Player") as Player
	_check(player.progression.profile.display_name == "Lyra", "el jugador es el héroe creado")
	_check(player.progression.profile.look == "ranger" and player.progression.profile.sex == HeroAppearance.by_id("ranger").sex, "el perfil guarda el personaje elegido")
	_check(player.model.character.find_child("Ranger_Body", true, false) != null, "se usa el modelo del personaje elegido")
	_check(player.progression.profile.level == 1, "empieza en el nivel 1")
	_check(GameSession.get_storage().has_save(), "el perfil se guarda al crearlo")
	_check(player.health.current == player.health.max_health and player.health.max_health == 120, "vida completa calculada por CharacterStats (120)")
	await _frames(180)
	_check(get_nodes_in_group(&"enemies").size() > 0, "aparecen enemigos")
	var stamina_before := player.stamina
	var cost := player.dodge.get_stamina_cost()
	player.request_dodge()
	await _frames(2)
	_check(player.dodge.is_active or player.stamina < stamina_before, "la esquiva se activa y consume resistencia")
	_check(player.animator.current_action(&"full") == HeroClips.DODGE, "la esquiva reproduce su animación")
	_check(cost < player.dodge.stamina_cost and player.stamina <= stamina_before - cost + 1.0, "la Agilidad abarata la esquiva (%.2f)" % cost)
	await _frames(6)
	_check(player.model.spin.rotation.x > 0.3, "la esquiva es una voltereta (el cuerpo gira)")
	await _frames(60)
	_check(is_zero_approx(player.model.spin.rotation.x), "tras la voltereta el cuerpo queda derecho")
	_check(main.get_node_or_null("ShaderPrewarm") == null, "el precalentamiento de shaders se retira solo")
	# Imágenes residuales: unas pocas copias reutilizadas, no una por imagen.
	for i in 20:
		CombatFX.afterimage(player.model)
	var ghosts: Array = player.model.get_meta(&"ghost_pool", [])
	_check(ghosts.size() == CombatFX.GHOST_POOL, "las imágenes residuales reutilizan %d copias" % ghosts.size())

	# 3. Experiencia derrotando enemigos.
	var enemy := get_nodes_in_group(&"enemies")[0] as Enemy
	var xp_reward := enemy.data.xp_reward
	enemy.take_hit(99999, enemy.global_position + Vector3(1, 0, 0), 0.0, false)
	await _frames(5)
	_check(player.progression.profile.xp == xp_reward, "derrotar un enemigo da %d XP" % xp_reward)
	player.progression.grant_xp(550)
	_check(player.level.level == 4, "puede subir varios niveles de golpe")
	_check(player.health.max_health == player.stats.get_int(Stat.MAX_HEALTH) and player.health.max_health == 165, "la vida máxima sube con el nivel")

	# 4. Ficha y talentos.
	var hud := main.get_node("HUD") as Hud
	# Botones de acción: las zonas táctiles no se solapan entre sí.
	var zones := []
	for button: Control in [hud.attack_button, hud.dodge_button, hud.skill_button, hud.main_skill_button]:
		zones.append([button.get_center(), button.radius * button.touch_scale, button.name])
	var overlap := ""
	for i in zones.size():
		for j in range(i + 1, zones.size()):
			if (zones[i][0] as Vector2).distance_to(zones[j][0]) < float(zones[i][1]) + float(zones[j][1]):
				overlap += " %s/%s" % [zones[i][2], zones[j][2]]
	_check(overlap == "", "las zonas táctiles de los botones no se solapan%s" % overlap)
	var sheet := hud.open_character_sheet(CharacterSheet.Tab.HERO)
	await process_frame
	_check(sheet != null and paused, "la ficha se abre y pausa el juego")
	var speed_before := player.stats.get_value(Stat.ATTACK_SPEED)
	for i in 4:
		sheet.hero_tab.add_pending(Stat.AGILITY)
	await process_frame
	_check(player.stats.get_value(Stat.ATTACK_SPEED) == speed_before, "el reparto pendiente no se aplica hasta confirmar")
	_check(sheet.hero_tab.apply_pending() == "", "se aplican 4 puntos de Agilidad")
	await process_frame
	_check(player.stats.get_int(Stat.AGILITY) == 9 and player.stats.get_value(Stat.ATTACK_SPEED) > speed_before, "la Agilidad sube y acelera el ataque")
	sheet.show_tab(CharacterSheet.Tab.TALENTS)
	sheet.talents_tab.open_path(TalentData.Path.DEFENSIVE)
	await process_frame
	await process_frame
	_check(sheet.talents_tab.is_in_branch() and sheet.talents_tab.find_child("*", true, false) != null, "se abre el árbol de la rama defensiva")
	var max_before := player.health.max_health
	_check(player.progression.invest_talent(&"def_vigor") == "", "se invierte un punto en Vigor")
	await process_frame
	await process_frame
	_check(player.health.max_health > max_before, "el talento aumenta la vida máxima del jugador")
	sheet.talents_tab.show_overview()
	sheet.show_tab(CharacterSheet.Tab.WEAPONS)
	await process_frame
	_check(sheet.weapons_tab.visible and sheet.weapons_tab.find_children("Weapon_*", "", true, false).size() == 4, "la pestaña Armas muestra las 4 armas")
	_check(sheet.weapons_tab.equip(&"twin_daggers"), "se equipan las dagas desde la ficha")
	await process_frame
	_check(player.equipment.get_weapon_data().variant_id == &"twin_daggers" and player.model.style == WeaponData.Style.DAGGERS, "el jugador lleva las dagas (modelo incluido)")
	sheet.show_tab(CharacterSheet.Tab.HERO)
	await process_frame
	sheet.close()
	await process_frame
	_check(not paused, "al cerrar la ficha se reanuda el juego")

	_check(not GameSession.is_dirty(), "atributos, talentos y arma se guardan al momento")

	# 4b. Cada arma: ataque básico y habilidad sobre un enemigo delante.
	for weapon_id: StringName in [&"knight_sword", &"greatsword", &"twin_daggers", &"arcane_staff"]:
		await _try_weapon(player, weapon_id)

	# 4c. Hongo lanzaesporas y disparos frenados por obstáculos.
	await _check_ranged(main, player)

	# 5. Guardado y recarga ("cerrar y abrir").
	GameSession.save_now()
	var reloaded := SaveSystem.new(SAVE_DIR).load_profile()
	_check(reloaded.has_profile() and reloaded.profile.equipped_weapon == "arcane_staff", "el arma equipada se guarda")
	_check(reloaded.has_profile() and reloaded.profile.level == 4 and int(reloaded.profile.talents.get("def_vigor", 0)) == 1 and int(reloaded.profile.attributes.get("agility", 0)) == 4, "el progreso se recupera del disco")

	# 6. Derrota y reinicio sin perder el progreso.
	# Puede estar en i-frames por un golpe reciente: se reintenta hasta que caiga.
	player.health.invulnerable = false
	for i in 90:
		if player.health.is_dead:
			break
		player.health.take_damage(99999, player.global_position)
		await physics_frame
	_check(player.health.is_dead, "el jugador puede morir")
	await _frames(120)
	var found_retry := false
	for button in hud.find_children("*", "Button", true, false):
		found_retry = found_retry or (button as Button).text.strip_edges() == "Reintentar"
	_check(found_retry, "aparece la pantalla de derrota con 'Reintentar'")
	hud.restart_requested.emit()
	await _frames(10)
	var new_player := current_scene.get_node("Player") as Player
	_check(new_player != null and not new_player.health.is_dead, "el reinicio crea un jugador vivo")
	_check(new_player.level.level == 4 and new_player.progression.talents.rank(&"def_vigor") == 1, "el reinicio conserva nivel y talentos")
	_check(new_player.equipment.get_weapon_data().variant_id == &"arcane_staff", "el reinicio conserva el arma")

	GameSession.get_storage().delete_all()
	print("\nSmoke: %s" % ("OK" if _failures.is_empty() else "%d fallos" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)
