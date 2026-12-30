extends SceneTree
## Línea de tiempo del prólogo (v1.0.1): un bot juega el claro desde una partida nueva y
## apunta, con el segundo de juego, cada cosa que pasa (golpes, bajas, botín, nivel, hitos,
## pasos de misión) y cada cosa que se enseña (lo que dice Lumo, los carteles y las guías).
## Sirve para ver si un tutorial sale cuando ocurre lo que explica o mucho después.
##
##   Godot --headless --fixed-fps 60 --path . -s res://tools/story/prologue_timeline.gd -- [--seconds N] [--class rogue|knight|mage|hunter]
##
## El bot se acerca al enemigo más cercano y ataca; lee cada frase 1 s y la pasa; en una
## guía hace lo que pide el paso (pulsa lo resaltado o toca para seguir). Acaba 15 s de
## juego después de caer el jefe, al salir del claro o a los N segundos (por defecto 240).

const SAVE_DIR := "user://tests/prologue_timeline"
const READ_SECONDS := 1.0

var _main: Node
var _player: Player
var _hud: Hud
var _story: StoryProgress
var _play := 0.0
var _wall := 0.0
var _limit := 240.0
var _hits := 0
var _kills := 0
var _line := ""
var _line_since := 0.0
var _guide: StringName = &""
var _guide_step := -1
var _step_since := 0.0
var _objective := ""
var _banner := ""
var _bag := 0
var _skill_asked := -9.0
var _screen_since := -1.0
var _boss_down := -1.0
var _done := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--seconds")
	if at >= 0 and at + 1 < args.size():
		_limit = float(args[at + 1])
	var hero_class := "rogue"
	at = args.find("--class")
	if at >= 0 and at + 1 < args.size():
		hero_class = args[at + 1]
	GameSession.use_storage(SAVE_DIR)
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, hero_class)
	GameSession.save_now()
	Guides.enabled = true
	change_scene_to_file("res://scenes/main/main.tscn")
	_wait_scene.call_deferred()


func _wait_scene() -> void:
	while current_scene == null or not current_scene.has_method(&"zone_levels_for") or current_scene.get(&"player") == null:
		await process_frame
	_main = current_scene
	_player = _main.get(&"player")
	_hud = _main.get(&"hud")
	_story = _player.progression.story
	_story.milestone_reached.connect(func(milestone: StringName, features: Array[StringName]) -> void:
		_log("HITO", "%s → %s" % [milestone, ", ".join(features.map(func(f: StringName) -> String: return StoryFeatures.display_name(f)))]))
	_story.quest_started.connect(func(quest: QuestData) -> void: _log("MISIÓN", "empieza «%s»" % quest.title))
	_story.quest_step_started.connect(func(quest: QuestData, step: int) -> void: _log("MISIÓN", "«%s», paso %d: %s" % [quest.title, step + 1, quest.objective(step).text]))
	_story.quest_completed.connect(func(quest: QuestData) -> void: _log("MISIÓN", "completada «%s»" % quest.title))
	_player.progression.leveled_up.connect(func(level: int, rewards: LevelRewards) -> void:
		_log("PASA", "nivel %d (+%d atributos, +%d talentos)" % [level, rewards.attribute_points, rewards.talent_points]))
	_player.combat.hit_dealt.connect(func(_enemy: Enemy, _critical: bool, killed: bool) -> void:
		_hits += 1
		if _hits == 1 or _hits == _main.get(&"SKILL_LESSON_HITS"):
			_log("PASA", "golpe n.º %d" % _hits)
		if killed:
			_kills += 1
			_log("PASA", "baja n.º %d" % _kills))
	_main.get(&"spawner").enemy_killed.connect(func(enemy: Enemy) -> void:
		if enemy.data.is_important():
			_log("PASA", "cae %s" % enemy.data.display_name))
	print("\nseg. | tipo | qué")
	process_frame.connect(_tick)


func _log(kind: String, text: String) -> void:
	print("%5.1f | %s | %s" % [_play, kind, text])


func _tick() -> void:
	if _done or not is_instance_valid(_main) or current_scene != _main:
		if not _done:
			_log("FIN", "se sale del claro")
			_finish()
		return
	var delta := 1.0 / 60.0
	_wall += delta
	if not paused:
		_play += delta
	_watch()
	if _story.is_done(&"prologue_gel_guard") and _boss_down < 0.0:
		_boss_down = _play
	if _boss_down >= 0.0 and _play - _boss_down > 15.0:
		_log("FIN", "15 s después del jefe")
		_finish()
		return
	if _play >= _limit or _wall >= _limit * 3.0:
		_log("FIN", "tiempo agotado")
		_finish()
		return
	# Guía: hace lo que pide el paso.
	var guides := _hud.guides
	if guides.current != &"":
		_release()
		if _guide != guides.current:
			_guide = guides.current
			_guide_step = -1
			_log("GUÍA", "empieza «%s»" % _guide)
		if guides.step_index() != _guide_step and guides.step_index() >= 0:
			_guide_step = guides.step_index()
			_step_since = _wall
			_log("GUÍA", "  paso %d: %s" % [_guide_step + 1, guides._steps[_guide_step]["text"]])
		elif _guide_step == guides.step_index() and _wall - _step_since > READ_SECONDS:
			_step_since = _wall
			_do_step(guides)
		return
	if _guide != &"":
		_log("GUÍA", "acaba «%s»" % _guide)
		_guide = &""
	# Diálogo: lo lee y lo pasa.
	var dialogue := _hud.dialogue
	if dialogue.is_busy():
		if dialogue.current_text() != _line:
			_line = dialogue.current_text()
			_line_since = _wall
			_log("LUMO" if dialogue.is_talking() else "lumo", _line)
		elif _wall - _line_since > READ_SECONDS:
			_line_since = _wall
			dialogue.advance()
		if paused:
			_release()
			return
	else:
		_line = ""
	# Una pantalla abierta (la deja la guía): el jugador la cierra tras mirarla.
	if _hud.has_open_screen():
		_release()
		if _screen_since < 0.0:
			_screen_since = _wall
		elif _wall - _screen_since > READ_SECONDS:
			_screen_since = -1.0
			for child in _hud.get_children():
				if not child.is_queued_for_deletion() and child.has_method(&"close") and (child is GameMenu or child is CharacterSheet or child is WorldMap):
					child.call(&"close")
		return
	_screen_since = -1.0
	if paused:
		_release()
		return
	_play_bot()


func _watch() -> void:
	var objective: String = _hud.quest_tracker.objective
	if objective != _objective:
		_objective = objective
		_log("OBJETIVO", objective)
	var bag := _player.progression.inventory.bag.size()
	if bag > _bag:
		_log("PASA", "pieza n.º %d en la mochila: %s" % [bag, _player.progression.inventory.bag.back().display_name()])
	_bag = bag
	var banner := _banner_text()
	if banner != _banner:
		_banner = banner
		if banner != "":
			_log("CARTEL", banner)


func _banner_text() -> String:
	for node: Node in [_hud.banner, _hud.notice]:
		if node == null or not (node as CanvasItem).visible:
			continue
		var title: Variant = node.get(&"_title") if node.get(&"_title") != null else node.get(&"_kicker")
		var age: Variant = node.get(&"_age")
		var duration: Variant = node.get(&"_duration")
		if title is String and title != "" and age is float and duration is float and age < duration:
			return "%s · %s" % [title, node.get(&"_subtitle") if node.get(&"_subtitle") != null else node.get(&"_text")]
	return ""


func _do_step(guides: Guides) -> void:
	var step: Dictionary = guides._steps[guides.step_index()]
	if step.get("tap", false):
		guides._tapped = true
		return
	var hole := guides.hole()
	if not hole.has_area():
		return
	# Un botón del HUD: se pulsa de verdad (también hace lo suyo en el juego).
	if step.has("node"):
		var node: Node = (step["node"] as Callable).call()
		if node and node.has_signal(&"pressed"):
			node.emit_signal(&"pressed")
			return
		if node and node.has_signal(&"tapped"):
			node.emit_signal(&"tapped")
			return
	# Pulsa lo resaltado: un clic de verdad en su centro.
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = hole.get_center()
		click.global_position = click.position
		root.push_input(click, true)


func _play_bot() -> void:
	var target := TargetFinder.find_nearest(_player.global_position, get_nodes_in_group(&"enemies"), 60.0)
	var goal := Vector3.INF
	if target:
		goal = target.global_position
	elif _story.is_active(StoryProgress.PROLOGUE_END):
		goal = ClearingBuilder.PORTAL_POSITION
	var close := false
	if goal.is_finite():
		var to := goal - _player.global_position
		to.y = 0.0
		close = to.length() < 2.2
		_set_move(_world_to_input(to.normalized()) if to.length() > (1.6 if target else 0.2) else Vector2.ZERO)
	else:
		_set_move(Vector2.ZERO)
	_player.set_attack_pressed(target != null and close)
	# El paso «usa el truco de tu arma»: lo pulsa en cuanto se lo piden y tiene a quién.
	var quest := _story.tracked()
	var objective := _story.current_objective(quest) if quest else null
	if objective and objective.type == QuestObjective.Type.USE_SKILL and _hud.skill_button.visible and target and close and _play - _skill_asked > 1.5:
		_skill_asked = _play
		_log("PASA", "el jugador usa la habilidad secundaria")
		_player.request_skill(PlayerSkill.Slot.SECONDARY)


func _world_to_input(direction: Vector3) -> Vector2:
	var camera := root.get_camera_3d()
	var right := Vector3(camera.global_basis.x.x, 0, camera.global_basis.x.z).normalized()
	var forward := Vector3(-camera.global_basis.z.x, 0, -camera.global_basis.z.z).normalized()
	return Vector2(direction.dot(right), -direction.dot(forward)).limit_length(1.0)


func _set_move(input: Vector2) -> void:
	for pair: Array in [[InputSetup.MOVE_LEFT, -input.x], [InputSetup.MOVE_RIGHT, input.x], [InputSetup.MOVE_UP, -input.y], [InputSetup.MOVE_DOWN, input.y]]:
		if pair[1] > 0.05:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


func _release() -> void:
	_set_move(Vector2.ZERO)
	if is_instance_valid(_player):
		_player.set_attack_pressed(false)


func _finish() -> void:
	_done = true
	_release()
	print("\nGolpes: %d · bajas: %d · nivel: %d · segundos de juego: %.0f" % [_hits, _kills, _player.progression.profile.level if is_instance_valid(_player) else 0, _play])
	quit()
