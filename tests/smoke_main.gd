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
	creation.select_sex(CharacterProfile.Sex.FEMALE)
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
	_check(player.progression.profile.sex == CharacterProfile.Sex.FEMALE and player.model.hair == HeroAppearance.Hair.PONYTAIL, "se usa el aspecto femenino")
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
	_check(cost < player.dodge.stamina_cost and player.stamina <= stamina_before - cost + 1.0, "la Agilidad abarata la esquiva (%.2f)" % cost)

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
	sheet.show_tab(CharacterSheet.Tab.HERO)
	await process_frame
	sheet.close()
	await process_frame
	_check(not paused, "al cerrar la ficha se reanuda el juego")

	# 5. Guardado y recarga ("cerrar y abrir").
	await _frames(2)
	_check(not GameSession.is_dirty(), "atributos y talentos se guardan al momento")
	var reloaded := SaveSystem.new(SAVE_DIR).load_profile()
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

	GameSession.get_storage().delete_all()
	print("\nSmoke: %s" % ("OK" if _failures.is_empty() else "%d fallos" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)
