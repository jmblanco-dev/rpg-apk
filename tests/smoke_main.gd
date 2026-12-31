extends SceneTree
## Test de humo del flujo de juego (headless), con un guardado aislado:
##   sin héroe → pantalla de creación → crear heroína → escena de juego →
##   enemigos, esquiva, experiencia por bajas, ficha y talentos →
##   guardado y recarga → derrota y reinicio conservando el progreso.
## Uso: godot --headless --path . -s res://tests/smoke_main.gd

const SAVE_DIR := "user://tests/smoke_save"

var _failures: Array[String] = []


func _initialize() -> void:
	# Campamentos siempre iguales: los élites con rasgo se prueban aparte.
	EliteAffix.chance = 0.0
	# Sin escenas (v1.3): se prueban aparte, en el Túmulo.
	Cutscene.enabled = false
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	print(("  ✓ " if condition else "  ✗ ") + message)
	if not condition:
		_failures.append(message)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


## Quita la invulnerabilidad de un golpe anterior donde lo que se prueba es otra cosa (el
## panel, la espora, el anillo, una habilidad): así no depende de cuándo cayó ese golpe.
func _clear_iframes(who: Node) -> void:
	if who and is_instance_valid(who) and who.get("health"):
		(who.get("health") as Object).set("_iframes_left", 0.0)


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
	# Campamentos fijos (v0.48): si ya no queda ningún limo, vuelven como al descansar.
	var has_slime := get_nodes_in_group(&"enemies").any(func(node: Node) -> bool: return (node as Enemy).brain is SlimeAI)
	if not has_slime and current_scene and current_scene.get("spawner") is EnemySpawner and not (current_scene.spawner as EnemySpawner).camps.is_empty():
		(current_scene.spawner as EnemySpawner).respawn_camps()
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
		# Sin limos (recién vueltos a su campamento aún no están): vale cualquier enemigo despierto.
		# Ni enterrado (el hongo se mete bajo tierra y no se le puede dar: v1.0, con más vida
		# vive lo bastante para hacerlo a mitad de la prueba).
		for node in enemies:
			var beast := (node as Enemy).brain as BeastAI
			if (node as Enemy).is_alive() and not (node as Enemy).dormant and not (beast and beast.state in [BeastAI.State.BURROWED, BeastAI.State.SINKING]):
				enemy = node as Enemy
				break
	if enemy == null:
		return null
	# En el centro de la arena no hay obstáculos entre ambos.
	player.global_position = Vector3(0, player.global_position.y, -2.0)
	player.facing = Vector3(0, 0, 1)
	enemy.global_position = player.global_position + Vector3(0, 0, distance)
	enemy.health.invulnerable = false
	return enemy


func _gear_bonus(player: Player, stat: StringName) -> int:
	var total := 0.0
	for modifier in player.progression.inventory.build_modifiers():
		if modifier.stat == stat:
			total += modifier.value
	return roundi(total)


func _bag_tile(gear: EquipmentTab, item_id: StringName) -> ItemTile:
	for tile in gear.get_bag_tiles():
		if is_instance_valid(tile) and not tile.is_queued_for_deletion() and tile.item and tile.item.id == item_id:
			return tile
	return null


func _try_weapon(player: Player, weapon_id: StringName) -> void:
	if player.progression.profile.equipped_weapon != String(weapon_id) and player.progression.inventory.find_in_bag(weapon_id) == null:
		player.progression.inventory.add(GearItem.create(weapon_id))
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
	await _try_combo(player, data)
	if data.style == WeaponData.Style.STAFF:
		await _try_blink(player, data)
	# Habilidad.
	enemy = _enemy_in_front(player, 2.0)
	if enemy == null:
		await _frames(120)
		enemy = _enemy_in_front(player, 2.0)
	player.progression.select_skill_variant(data.style, PlayerSkill.Slot.SECONDARY, &"")
	await _use_skill(player, data, enemy, PlayerSkill.Slot.SECONDARY)
	await _frames(20)
	enemy = _enemy_in_front(player, 2.0)
	if enemy == null:
		await _frames(120)
		enemy = _enemy_in_front(player, 2.0)
	await _use_skill(player, data, enemy, PlayerSkill.Slot.MAIN)
	await _try_mastery(player, data)
	await _try_unlocked_skills(player, data)


## Serie de golpes (v0.64.0): golpes seguidos hasta el remate, cada uno con su clip.
func _try_combo(player: Player, data: WeaponData) -> void:
	if data.combo_length <= 0:
		return
	var clips: Array[StringName] = []
	var finishers := [0]
	var shots := [0]
	var on_attack := func(_target: Enemy, _duration: float, finisher: bool, _combo: int) -> void:
		if finisher:
			finishers[0] += 1
	var on_landed := func(_hits: int) -> void:
		if player.combat.combo_index % data.combo_length == 0 and data.is_ranged():
			shots[0] = _projectiles()
	player.combat.attack_started.connect(on_attack)
	player.combat.attack_landed.connect(on_landed)
	player.combat.combo_index = 0
	var start := player.combat.attack_count
	# Un golpe enemigo en medio cortaría la serie con su reacción (Hit_A): aquí se prueba
	# la serie, no los golpes recibidos.
	player.health.invulnerable = true
	player.set_attack_pressed(true)
	for i in 600:
		if player.combat.attack_count >= start + data.combo_length:
			break
		var enemy := _enemy_in_front(player, minf(1.6, data.attack_range - 0.2))
		if enemy and is_instance_valid(enemy):
			enemy.global_position = player.global_position + Vector3(0, 0, minf(1.6, data.attack_range - 0.2))
		var action := player.animator.current_action(&"full")
		if action == &"":
			action = player.animator.current_action(&"upper")
		if action != &"" and (clips.is_empty() or clips[-1] != action):
			clips.append(action)
		await physics_frame
	player.set_attack_pressed(false)
	player.health.invulnerable = false
	player.combat.attack_started.disconnect(on_attack)
	player.combat.attack_landed.disconnect(on_landed)
	_check(player.combat.attack_count >= start + data.combo_length and finishers[0] >= 1, "%s: la serie de %d golpes acaba en remate (%s)" % [data.display_name, data.combo_length, data.finisher.display_name])
	var expected: Array[StringName] = HeroClips.attacks(data.style).duplicate()
	expected.append(HeroClips.finisher(data.style))
	var seen := expected.filter(func(clip: StringName) -> bool: return clip in clips)
	_check(seen.size() >= mini(3, _unique(expected).size()), "%s: cada golpe de la serie tiene su animación %s" % [data.display_name, clips])
	if data.style == WeaponData.Style.STAFF:
		_check(shots[0] >= 3, "%s: el tercer golpe lanza tres disparos (%d)" % [data.display_name, shots[0]])
	await _frames(30)


func _projectiles() -> int:
	return current_scene.get_children().filter(func(n: Node) -> bool: return n is MagicProjectile).size()


func _unique(clips: Array[StringName]) -> Array:
	var out := []
	for clip in clips:
		if clip not in out:
			out.append(clip)
	return out


## El mago no rueda: parpadea (v0.64.0). Gasta maná, no resistencia, y el cuerpo
## desaparece mientras salta.
func _try_blink(player: Player, data: WeaponData) -> void:
	await _frames(100)
	player.energy = player.get_max_energy()
	# v0.74.0: la Plaza tiene faroles en el cruce; el parpadeo se para en ellos (bien), así
	# que se salta desde un sitio con el tramo libre.
	var arena := player.get_parent().get("arena") as ArenaBuilder
	if arena:
		for start: Vector3 in [player.global_position, Vector3(-8, 0, 4), Vector3(-6, 0, 8), Vector3(4, 0, 8)]:
			var clear := true
			for k in 9:
				clear = clear and arena.is_free(start + Vector3(k * 0.75, 0, 0), 0.7)
			if clear:
				player.global_position = start
				break
		await _frames(2)
	var stamina := player.stamina
	var energy := player.energy
	var from := player.global_position
	player.move_input = Vector3(1, 0, 0)
	player.request_dodge()
	var hidden := false
	for i in 12:
		await process_frame
		hidden = hidden or not player.model.visible
		if player.dodge.is_active:
			player.move_input = Vector3.ZERO
	_check(player.dodge.blinking and player.dodge.uses_blink(), "%s: la esquiva es un parpadeo" % data.display_name)
	_check(hidden, "%s: el cuerpo desaparece durante el parpadeo" % data.display_name)
	_check(is_equal_approx(player.stamina, stamina) or player.stamina >= stamina, "%s: el parpadeo no gasta resistencia" % data.display_name)
	_check(player.energy <= energy - player.dodge.get_energy_cost() + 0.5, "%s: el parpadeo gasta maná (%.0f → %.0f)" % [data.display_name, energy, player.energy])
	await _frames(20)
	player.move_input = Vector3.ZERO
	_check(player.model.visible, "%s: reaparece al acabar el salto" % data.display_name)
	var travelled := player.global_position.distance_to(from)
	_check(travelled > 1.5 and travelled < player.dodge.blink_distance + 1.5, "%s: el parpadeo salta y se detiene en seco (%.1f m)" % [data.display_name, travelled])
	_check(player.dodge.get_cooldown_ratio() > 0.3, "%s: el parpadeo tarda más en volver que la voltereta" % data.display_name)
	await _frames(100)


## Habilidades de la rama de talentos: se desbloquean, se eligen y se usan una a una.
func _try_unlocked_skills(player: Player, data: WeaponData) -> void:
	var progression := player.progression
	var saved_talents := progression.profile.talents.duplicate()
	progression.profile.bonus_talent_points += 100
	for talent in progression.catalog.in_path(data.style):
		if talent.is_skill_node():
			progression.profile.talents[String(talent.id)] = 1
	progression.talents.changed.emit()
	for skill in SkillCatalog.get_default().skills:
		if skill.style != data.style:
			continue
		_check(progression.select_skill(data.style, skill.slot, skill.id) == "", "%s: se elige %s" % [data.display_name, skill.display_name])
		_check(player.skills.get_skill(skill.slot) == skill, "%s: el botón usa %s" % [data.display_name, skill.display_name])
		player.skills.reset()
		await _frames(20)
		var enemy := _enemy_in_front(player, 2.0)
		if enemy == null:
			await _frames(120)
			enemy = _enemy_in_front(player, 2.0)
		await _use_skill(player, data, enemy, skill.slot as PlayerSkill.Slot)
		player.skills.reset()
	for slot in 2:
		progression.select_skill(data.style, slot, SkillLoadout.INITIAL)
	progression.profile.talents = saved_talents
	progression.profile.bonus_talent_points -= 100
	progression.talents.changed.emit()
	player.clear_buffs()


## Maestría: golpear da experiencia y la maestría no abre la variante (prompt 5); con
## su nodo de talento se elige y se usa.
func _try_mastery(player: Player, data: WeaponData) -> void:
	var mastery := player.progression.mastery
	# Un golpe directo (sin esperar a que la cadencia lo permita) da experiencia.
	var target: Enemy = null
	for i in 240:
		var enemies := get_nodes_in_group(&"enemies").filter(func(node: Node) -> bool: return (node as Enemy).is_alive())
		if not enemies.is_empty():
			target = enemies[0]
			break
		await physics_frame
	var progress_before := mastery.level(data.style) * 100000 + mastery.xp(data.style)
	# Con armas rápidas un golpe da menos de 1 punto: tres golpes seguro que suman.
	for i in 3:
		player.set("_next_mastery_hit_msec", 0)
		if target and target.is_alive():
			player.combat.deal_damage(target, 0.02, 0.0, player.global_position)
	_check(mastery.level(data.style) * 100000 + mastery.xp(data.style) > progress_before, "%s: golpear da experiencia de maestría (%d)" % [data.display_name, mastery.xp(data.style)])
	while mastery.level(data.style) < 3:
		player.progression.grant_mastery_xp(data.style, float(mastery.xp_to_next(data.style)))
	var variant: SkillVariant = mastery.variants_for(data.style, PlayerSkill.Slot.SECONDARY)[0]
	# (Las dagas ya aprendieron su nodo en la prueba del Códice.)
	if not player.progression.talents.has_variant(variant.id):
		_check(player.progression.select_skill_variant(data.style, PlayerSkill.Slot.SECONDARY, variant.id) != "", "%s: la maestría no abre la variante" % data.display_name)
	_learn_variant(player, data.style)
	_check(player.progression.select_skill_variant(data.style, PlayerSkill.Slot.SECONDARY, variant.id) == "", "%s: se elige %s" % [data.display_name, variant.display_name])
	var skill := player.skills.get_skill(PlayerSkill.Slot.SECONDARY)
	_check(skill.is_variant() and skill.display_name == variant.display_name, "%s: el botón usa la variante" % data.display_name)
	_check(not data.skill.is_variant(), "%s: la habilidad original no cambia" % data.display_name)
	player.skills.reset()
	await _frames(20)
	var enemy := _enemy_in_front(player, 2.0)
	if enemy == null:
		await _frames(120)
		enemy = _enemy_in_front(player, 2.0)
	await _use_skill(player, data, enemy, PlayerSkill.Slot.SECONDARY)
	player.progression.select_skill_variant(data.style, PlayerSkill.Slot.SECONDARY, &"")
	player.skills.reset()


## Nodo de talento que abre la variante de cada tipo de arma.
const VARIANT_TALENTS := {"sword_shield": "sw_variant", "greatsword": "gs_variant", "daggers": "dg_variant", "staff": "st_variant", "bow": "bw_variant"}


## Aprende el nodo de talento que abre la variante de ese arma (con su punto de regalo).
func _learn_variant(player: Player, style: WeaponData.Style) -> void:
	var talent: String = VARIANT_TALENTS[WeaponMastery.style_key(style)]
	if player.progression.talents.rank(StringName(talent)) > 0:
		return
	player.progression.profile.bonus_talent_points += 1
	player.progression.profile.talents[talent] = 1
	player.progression.talents.changed.emit()


## Joystick pegado (v0.48.1): al soltar vuelve a reposo en todas las direcciones, y
## también si el «levantar dedo» se pierde por una pausa, por ocultarse o por un toque
## nuevo que reutiliza el índice.
func _check_joystick(player: Player, hud: Hud) -> void:
	var stick := hud.joystick
	var start := Vector2(stick.radius + 60.0, stick.size.y - stick.radius - 60.0)
	var moving := func() -> bool:
		for action in [InputSetup.MOVE_LEFT, InputSetup.MOVE_RIGHT, InputSetup.MOVE_UP, InputSetup.MOVE_DOWN]:
			if Input.is_action_pressed(action):
				return true
		return false
	var touch := func(at: Vector2, pressed: bool) -> void:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = stick.get_global_transform_with_canvas() * at
		event.pressed = pressed
		stick._input(event)
	var drag := func(at: Vector2) -> void:
		var event := InputEventScreenDrag.new()
		event.index = 0
		event.position = stick.get_global_transform_with_canvas() * at
		stick._input(event)
	for direction: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2(1, 1).normalized(), Vector2(-1, -1).normalized()]:
		touch.call(start, true)
		drag.call(start + direction * 80.0)
		_check(moving.call(), "joystick: se mueve hacia %s" % direction)
		touch.call(start + direction * 80.0, false)
		_check(not moving.call() and stick.get_output() == Vector2.ZERO, "joystick: al soltar hacia %s se para" % direction)
	touch.call(start, true)
	drag.call(start + Vector2.DOWN * 80.0)
	paused = true
	_check(not moving.call(), "joystick: al pausar (diálogo, cofre, menú) se suelta")
	paused = false
	touch.call(start, true)
	drag.call(start + Vector2.DOWN * 80.0)
	touch.call(start + Vector2(30, 0), true)
	_check(not Input.is_action_pressed(InputSetup.MOVE_DOWN) and stick.is_active(), "joystick: un toque nuevo con el mismo índice no lo deja pegado")
	touch.call(start, false)
	touch.call(start, true)
	drag.call(start + Vector2.DOWN * 80.0)
	stick.hide()
	_check(not moving.call(), "joystick: al ocultarse se suelta")
	stick.show()
	# Fallaba a veces: miraba la velocidad completa (con la Y de la gravedad o un aterrizaje)
	# tras 3 fotogramas de dibujo, que en headless pueden no traer ningún paso de física.
	# Ahora: sólo la velocidad horizontal y hasta medio segundo de física para frenar.
	var horizontal := func() -> float: return Vector2(player.velocity.x, player.velocity.z).length()
	for i in 30:
		await physics_frame
		if horizontal.call() < 0.5:
			break
	_check(not moving.call() and horizontal.call() < 0.5, "joystick: el héroe se queda quieto al soltar (%.2f)" % horizontal.call())


## Empujones (v0.48.1): rodar a través de un enemigo no lo desplaza.
func _check_no_push(player: Player) -> void:
	var dummy: Enemy = null
	for node in get_nodes_in_group(&"enemies"):
		if node is Enemy and (node as Enemy).brain is DummyAI:
			dummy = node
			break
	if dummy == null:
		_check(false, "empujones: hay un muñeco de práctica en la Plaza")
		return
	var before := dummy.global_position
	var direction := Vector3(1, 0, 0)
	player.global_position = before - direction * 1.6
	player.dodge._cooldown_left = 0.0
	player.stamina = player.get_max_stamina()
	await _frames(2)
	_check(player.dodge.try_dodge(direction), "empujones: el héroe rueda")
	await _frames(40)
	_check(dummy.global_position.distance_to(before) < 0.05, "empujones: rodar no mueve al enemigo (%.2f m)" % dummy.global_position.distance_to(before))
	await _frames(30)
	_check(player.get_collision_layer_value(Player.PLAYER_LAYER) and player.get_collision_mask_value(Player.ENEMY_LAYER), "empujones: tras rodar, el héroe vuelve a chocar con los enemigos")


## v0.83.0: un muro entre el héroe y un enemigo lo deja fuera de golpes y habilidades.
func _check_walls_block(player: Player) -> void:
	var dummy: Enemy = null
	for node in get_nodes_in_group(&"enemies"):
		if node is Enemy and (node as Enemy).brain is DummyAI:
			dummy = node
			break
	if dummy == null:
		return
	var from := dummy.global_position + Vector3(4.0, 0, 0)
	_check(dummy in player.combat.enemies_in_radius(from, 5.0), "muros: sin muro, el muñeco está al alcance")
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 4.0, 4.0)
	shape.shape = box
	body.add_child(shape)
	current_scene.add_child(body)
	body.global_position = dummy.global_position + Vector3(2.0, 1.0, 0)
	await physics_frame
	await physics_frame
	_check(not dummy in player.combat.enemies_in_radius(from, 5.0), "muros: ninguna habilidad alcanza a un enemigo tras un muro")
	body.queue_free()
	await physics_frame


## Lomas (v0.85.0): se suben andando por la escalera (peldaño a peldaño), no se sale por
## el borde, se baja por el tobogán y el tobogán no se sube desde abajo.
func _check_terrace(main: Node, player: Player) -> void:
	var home := player.global_position
	var origin := home + Vector3(30.0, 0, 30.0)
	origin.y = 0.0
	var terrace := Terrace.make(Rect2(origin.x, origin.z, 4.0, 4.0), 1.3) \
		.add_stairs(Terrace.Side.SOUTH, 0.0, 2.2, 2.6) \
		.add_slide(Terrace.Side.EAST, 0.0, 1.8, 3.4)
	var node := TerraceBuilder.build(main.get_node("Arena"), terrace)
	await physics_frame
	var foot := origin + Vector3(2.0, 0, 7.6)
	player.global_position = foot
	await _frames(4)
	# Se anda hacia arriba (sin esperar: corre a la vez) y se mira la altura cada cuadro.
	var heights: Dictionary = {}
	var walk := {"done": false}
	var climb := func() -> void:
		await _walk_to(main, player, origin + Vector3(2.0, 0, 2.0), 4.0)
		walk["done"] = true
	climb.call()
	while not walk["done"]:
		heights[snappedf(player.global_position.y, 0.05)] = true
		await physics_frame
	_check(player.global_position.y > 1.2, "lomas: se sube la escalera andando (y %.2f)" % player.global_position.y)
	_check(heights.size() >= 4, "lomas: se ve subir peldaño a peldaño (%d alturas)" % heights.size())
	# Por el borde norte no se cae: el muro lo para.
	await _walk_to(main, player, origin + Vector3(2.0, 0, -3.0), 1.2)
	_check(player.global_position.z > origin.z - 0.3 and player.global_position.y > 1.2, "lomas: el borde no deja caer")
	# Tobogán: se baja solo y deprisa hasta el pie.
	await _walk_to(main, player, origin + Vector3(4.6, 0, 2.0), 1.5)
	await _frames(40)
	_check(player.global_position.x > origin.x + 6.5 and player.global_position.y < 0.2, "lomas: el tobogán te baja al pie (x %.1f, y %.2f)" % [player.global_position.x - origin.x, player.global_position.y])
	# Y no se sube desde abajo.
	player.global_position = origin + Vector3(9.0, 0, 2.0)
	await _frames(4)
	await _walk_to(main, player, origin + Vector3(2.0, 0, 2.0), 1.5)
	_check(player.global_position.x > origin.x + 7.0 and player.global_position.y < 0.1, "lomas: el tobogán no se sube")
	Ground.reset()
	node.queue_free()
	player.global_position = home
	await _frames(6)


## HUD de exploración y combate: zonas dentro de pantalla, datos reales, menú,
## objetivo, botín, enemigo seleccionado, jefe e interacción.
func _check_hud(main: Node, player: Player, hud: Hud) -> void:
	var screen := Rect2(Vector2.ZERO, hud.frame.get_viewport().get_visible_rect().size)
	var outside := ""
	for control: Control in [hud.hero_panel, hud.minimap, hud.menu_button, hud.quest_tracker, hud.vitals, hud.target_panel, hud.boss_bar]:
		if not screen.encloses(control.get_global_rect().grow(-1.0)):
			outside += " " + control.name
	_check(outside == "", "las zonas del HUD caben en pantalla%s" % outside)
	# Las zonas fijas no se pisan entre sí.
	var fixed: Array[Control] = [hud.hero_panel, hud.minimap, hud.menu_button, hud.quest_tracker, hud.target_panel]
	var overlap := ""
	for i in fixed.size():
		for j in range(i + 1, fixed.size()):
			if fixed[i].get_global_rect().intersects(fixed[j].get_global_rect()):
				overlap += " %s/%s" % [fixed[i].name, fixed[j].name]
	_check(overlap == "", "las zonas del HUD no se solapan%s" % overlap)
	_check(hud.hero_panel.get_global_rect().encloses(hud.vitals.get_global_rect()), "vida y energía van junto al retrato, arriba")
	_check(hud.quest_tracker.visible and hud.quest_tracker.objective != "", "se muestra el objetivo de la arena")
	# v1.0: con el capítulo 1 acabado (esta partida lo tiene), la Plaza en calma manda al
	# altar de portales; antes, invita a probar los muñecos.
	var plaza_story: StoryProgress = main.story
	_check(WorldRegions.is_restored(plaza_story, WorldRegions.FOREST) and hud.quest_tracker.objective == main.ALTAR_OBJECTIVE and hud.quest_tracker.progress == "", "en calma y con el capítulo acabado, el objetivo manda al altar de portales (%s)" % hud.quest_tracker.objective)
	var plaza_done: Dictionary = plaza_story.profile.story["done"]
	var plaza_marks: Dictionary = plaza_story.profile.story.get("milestones", {})
	var had_heart := plaza_done.has("r1_heart")
	var had_mark := plaza_marks.has("chapter1_done")
	var heart_value: Variant = plaza_done.get("r1_heart")
	var mark_value: Variant = plaza_marks.get("chapter1_done")
	plaza_done.erase("r1_heart")
	plaza_marks.erase("chapter1_done")
	_check(main.idle_objective() == main.PLAZA_OBJECTIVE, "antes de acabar el capítulo, invita a probar los muñecos (%s)" % main.idle_objective())
	if had_heart:
		plaza_done["r1_heart"] = heart_value
	if had_mark:
		plaza_marks["chapter1_done"] = mark_value
	_check(main.idle_objective() == main.ALTAR_OBJECTIVE, "y vuelve al altar al devolver el capítulo")
	# Un comentario largo de Lumo cabe en su recuadro (el recuadro crece).
	hud.dialogue.skip_all()
	hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "Al subir de nivel ganas puntos: repártelos en tu ficha de héroe. Y con los puntos de talento puedes cambiar cómo luchas, sin prisa, cuando quieras."))
	hud.dialogue.advance()
	await process_frame
	await process_frame
	var say_text := hud.dialogue._text
	var needed := say_text.get_line_count() * say_text.get_line_height()
	_check(say_text.position.y + needed <= hud.dialogue._panel.size.y - 4.0, "el texto de Lumo no se sale de su recuadro (%d líneas)" % say_text.get_line_count())
	# v1.0.1: el oscurecido llega a los bordes aunque la caja viva dentro de la zona segura.
	hud.dialogue._cover_screen()
	var dimmed := hud.dialogue._dim.get_global_transform() * Rect2(Vector2.ZERO, hud.dialogue._dim.size)
	_check(dimmed.grow(0.5).encloses(screen), "el oscurecido de los diálogos cubre la pantalla (%s)" % dimmed)
	hud.dialogue.skip_all()
	# v1.0.1: el aviso lateral va debajo del objetivo, también si éste aparece después.
	var goal := hud.quest_tracker.objective
	hud.quest_tracker.set_objective("")
	var alone := hud.notice.position.y
	hud.quest_tracker.set_objective("Explora el templo")
	_check(hud.notice.position.y >= hud.quest_tracker.offset_top + hud.quest_tracker.size.y and alone < hud.notice.position.y, "el aviso lateral no pisa el objetivo (%d)" % int(hud.notice.position.y))
	hud.quest_tracker.set_objective(goal)
	# v1.0.1: una conversación aparta los controles y al acabar vuelven; un comentario, no.
	var heard: Array[bool] = []
	var listen := func(talking: bool) -> void: heard.append(talking)
	hud.dialogue.talk_changed.connect(listen)
	var hinting := hud.dialogue.hints_pause
	hud.dialogue.hints_pause = false
	hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "Hola"))
	hud.dialogue.skip_all()
	_check(heard.is_empty(), "un comentario no aparta los controles")
	hud.dialogue.play([DialogueLine.make(StorySpeakers.RAMA, "Uno"), DialogueLine.make(StorySpeakers.RAMA, "Dos")] as Array[DialogueLine])
	await create_timer(0.4, true, false, true).timeout
	_check(hud.attack_button.modulate.a < 0.05, "los controles se apartan al conversar")
	hud.dialogue.skip_all()
	await create_timer(0.4, true, false, true).timeout
	_check(heard == ([true, false] as Array[bool]) and hud.attack_button.modulate.a > 0.95, "y vuelven al acabar")
	hud.dialogue.hints_pause = true
	hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "Usa la palanca"))
	_check(heard.size() == 2, "las pistas del prólogo dejan los controles a la vista")
	hud.dialogue.skip_all()
	hud.dialogue.hints_pause = hinting
	hud.dialogue.talk_changed.disconnect(listen)
	# Vida real del jugador en el panel.
	player.health.heal(99999)
	var before := player.health.current
	player.health.invulnerable = false
	# Si un enemigo acaba de golpearle, espera a que pasen los fotogramas de invulnerabilidad.
	for i in 90:
		if player.health.can_be_damaged():
			break
		await process_frame
	_clear_iframes(player)
	before = player.health.current
	player.health.take_damage(10, player.global_position)
	await _frames(3)
	_check(player.health.current < before and hud.vitals.is_processing(), "el panel de vida reacciona al daño")
	player.health.heal(99999)
	_check(not hud.vitals.uses_energy() or player.equipment.get_weapon_data().ultimate.energy_cost > 0.0, "la energía sólo se muestra si el arma la usa")
	# Enemigo seleccionado.
	var enemy := _enemy_in_front(player, 2.0)
	if enemy:
		player.combat.target = null
		await _frames(4)
		_check(not hud.target_panel.visible, "un enemigo normal no aparece arriba (sólo su barra encima)")
		# Subjefe: sí aparece arriba (datos duplicados para no tocar el recurso compartido).
		var normal_data := enemy.data
		enemy.data = normal_data.duplicate() as EnemyData
		enemy.data.rank = EnemyData.Rank.ELITE
		hud.target_panel.set_enemy(enemy)
		await _frames(4)
		_check(hud.target_panel.enemy == enemy and hud.target_panel.visible, "un subjefe seleccionado aparece arriba")
		enemy.data = normal_data
		# Barra de jefe: oculta la del enemigo normal mientras está activa.
		hud.boss_bar.show_boss(enemy, "Jefe de prueba", PackedFloat32Array([0.5]))
		await process_frame
		_check(hud.boss_bar.visible and not hud.target_panel.visible, "la barra de jefe sustituye a la del enemigo")
		enemy.health.invulnerable = false
		enemy.health.take_damage(int(enemy.health.max_health * 0.6), player.global_position)
		_check(hud.boss_bar.phase == 1, "la barra de jefe cambia de fase")
		hud.boss_bar.hide_boss()
		await process_frame
		_check(not hud.boss_bar.visible, "la barra de jefe se oculta")
	# Botín (antes se vacía: los enemigos derrotados ya pueden haber soltado algo).
	hud.loot_feed.clear()
	hud.notify_loot("Oro", 25)
	_check(hud.loot_feed.rows.size() == 1, "aparece el aviso de botín")
	# Interacción: sólo con algo cerca.
	await _frames(12)
	_check(not hud.interaction_prompt.visible, "sin nada cerca no hay botón de interacción")
	var chest := Interactable.new()
	chest.prompt = "Abrir cofre"
	chest.kind = Interactable.Kind.CHEST
	main.add_child(chest)
	chest.global_position = player.global_position + Vector3(1, 0, 0)
	var opened := [false]
	chest.interacted.connect(func(_p: Player) -> void: opened[0] = true)
	await _frames(12)
	_check(hud.interaction_prompt.visible and hud.interaction_prompt.target == chest, "cerca de un cofre aparece «Abrir cofre»")
	_check(hud.interaction_prompt.activate() and opened[0], "el botón de interacción abre el cofre")
	chest.queue_free()
	await _frames(12)
	_check(not hud.interaction_prompt.visible, "el botón desaparece al irse el cofre")
	# Menú: pausa, secciones próximamente y acceso a la ficha.
	# Un toque en Android llega dos veces (dedo + clic emulado): el menú debe seguir abierto.
	var finger := InputEventScreenTouch.new()
	finger.pressed = true
	finger.position = hud.menu_button.size * 0.5
	hud.menu_button._gui_input(finger)
	await process_frame
	var opened_menus := hud.get_children().filter(func(node: Node) -> bool: return node is GameMenu)
	_check(opened_menus.size() == 1 and paused, "tocar el botón de menú lo abre")
	var echo := InputEventMouseButton.new()
	echo.pressed = true
	echo.button_index = MOUSE_BUTTON_LEFT
	echo.device = InputEvent.DEVICE_ID_EMULATION
	if not opened_menus.is_empty():
		var dim := (opened_menus[0] as Node).get_child(0) as Control
		dim.gui_input.emit(echo)
	await process_frame
	_check(opened_menus.size() == 1 and is_instance_valid(opened_menus[0]) and paused, "el clic emulado del mismo toque no lo cierra")
	for node in opened_menus:
		if is_instance_valid(node):
			(node as GameMenu).close()
	await process_frame
	# Mapa grande: al tocar el minimapa.
	hud.minimap.tapped.emit()
	await process_frame
	var maps := hud.get_children().filter(func(node: Node) -> bool: return node is WorldMap)
	_check(maps.size() == 1 and paused, "tocar el minimapa abre el mapa grande y pausa")
	for node in maps:
		(node as WorldMap).close()
	await process_frame
	_check(not paused, "al cerrar el mapa se reanuda el juego")
	var menu := hud.open_menu()
	await process_frame
	_check(menu != null and paused, "el menú se abre y pausa el juego")
	_check(menu.get_button(GameMenu.INVENTORY) != null and menu.get_button(GameMenu.QUESTS) != null and menu.get_button(GameMenu.CHARACTER) != null, "Inventario, Misiones y Personaje en el menú")
	menu.choose(GameMenu.QUESTS)
	await process_frame
	var logs := hud.get_children().filter(func(node: Node) -> bool: return node is QuestLog)
	_check(logs.size() == 1 and paused and logs[0].find_child("List", true, false).get_child_count() > 0, "desde el menú se abren las misiones")
	for node in logs:
		(node as QuestLog).close()
	await process_frame
	menu = hud.open_menu()
	await process_frame
	menu.choose(GameMenu.TALENTS)
	await process_frame
	var opened_sheet := hud.get_children().filter(func(node: Node) -> bool: return node is CharacterSheet)
	_check(opened_sheet.size() == 1 and paused, "desde el menú se abre la ficha en Talentos")
	for node in opened_sheet:
		(node as CharacterSheet).close()
	await process_frame
	_check(not paused, "al cerrar se reanuda el juego")


func _use_skill(player: Player, data: WeaponData, enemy: Enemy, slot: PlayerSkill.Slot) -> void:
	var skill := player.skills.get_skill(slot)
	# Los enemigos siguen atacando durante la prueba: que no muera a mitad.
	player.health.heal(99999)
	var health_before := enemy.health.current if enemy else 0
	player.energy = player.get_max_energy()
	player.stamina = player.get_max_stamina()
	var energy_before := player.energy
	player.combat.target = enemy
	var failure := [""]
	var on_fail := func(reason: String, _slot: PlayerSkill.Slot) -> void: failure[0] = reason
	# Las habilidades que buscan al más cercano (Danza de sombras…) pueden cortar a otro
	# limo antes que a `enemy`: vale cualquier golpe de la habilidad.
	var struck := [0]
	var on_hit := func(_enemy: Enemy, _critical: bool, _killed: bool) -> void: struck[0] += 1
	player.combat.hit_dealt.connect(on_hit)
	player.skills.skill_failed.connect(on_fail)
	# El Salto del Juicio golpea donde cae: si el limo salta justo entonces (su propio salto)
	# queda fuera del área y la prueba fallaba a veces. Se queda quieto hasta el impacto.
	# La Tormenta arcana igual: un limo que cargaba el salto salía del área antes del primer golpe.
	# Y los estallidos (Muro de escudo…): golpean un círculo delante al cuarto de segundo, y un
	# limo que saltaba justo entonces quedaba fuera (falló 1 de 3 pasadas, a 3,25 m).
	var held := (skill is JudgmentLeapSkill or skill is ArcaneStormSkill or skill is BurstSkill) and enemy != null and is_instance_valid(enemy)
	if held:
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	_clear_iframes(enemy)
	player.request_skill(slot)
	await _frames(2)
	player.skills.skill_failed.disconnect(on_fail)
	if player.skills.get_cooldown_left(slot) <= 0.0:
		print("    [debug] %s: %s · enemigo %s · vivos %d · dist %.2f" % [skill.display_name, failure[0], enemy, get_nodes_in_group(&"enemies").size(), TargetFinder.flat_distance(player.global_position, enemy.global_position) if enemy and is_instance_valid(enemy) else -1.0])
	_check(player.skills.get_cooldown_left(slot) > 0.0, "%s: se usa %s" % [data.display_name, skill.display_name])
	if skill.energy_cost > 0.0:
		_check(player.energy < energy_before - skill.get_energy_cost(player.stats) + 1.0, "%s: %s gasta maná" % [data.display_name, skill.display_name])
	if skill is ShieldBashSkill:
		await _frames(8)
		var stunned := enemy == null or not is_instance_valid(enemy) or not enemy.is_alive() or not enemy.brain is SlimeAI or (enemy.brain as SlimeAI).state in [SlimeAI.State.STUNNED, SlimeAI.State.LEAP]
		_check(stunned, "Embestida aturde")
	# Lo que distingue a cada variante, observado mientras dura.
	var seen := {"charges": 0, "dashes": 0, "fields": 0, "orbs": 0, "whirl": 0, "boost": 1.0, "fissure": 0, "seal": 0, "marker": 0, "bash": 0, "dance": 0, "cuts": 0, "ether": 0, "storm": 0, "comets": 0}
	for i in 160:
		var action := player.skills.action
		if action is ShieldBashSkill.Action:
			seen["charges"] = maxi(seen["charges"], action.get("_charge"))
		elif action is ShadowDanceSkill.Action:
			seen["dashes"] = maxi(seen["dashes"], int(action.get("_dash_index")) + 1)
		var scene_nodes := current_scene.get_children()
		seen["fields"] = maxi(seen["fields"], scene_nodes.filter(func(node: Node) -> bool: return node is LingeringField).size())
		seen["orbs"] = maxi(seen["orbs"], scene_nodes.filter(func(node: Node) -> bool: return node is MagicProjectile).size())
		seen["whirl"] = maxi(seen["whirl"], scene_nodes.filter(func(node: Node) -> bool: return node is WhirlwindFX).size())
		seen["storm"] = maxi(seen["storm"], scene_nodes.filter(func(node: Node) -> bool: return node.name == &"StormCircle").size())
		seen["comets"] = maxi(seen["comets"], scene_nodes.filter(func(node: Node) -> bool: return node is DelayedBlast and node.find_child("Comet", false, false) != null).size())
		seen["ether"] = maxi(seen["ether"], scene_nodes.filter(func(node: Node) -> bool: return node is EtherOrbFX).size())
		seen["cuts"] = maxi(seen["cuts"], scene_nodes.filter(func(node: Node) -> bool: return node.name.begins_with("ShadowCut")).size())
		seen["dance"] = maxi(seen["dance"], scene_nodes.filter(func(node: Node) -> bool: return node is ShadowDanceFX).size())
		seen["bash"] = maxi(seen["bash"], scene_nodes.filter(func(node: Node) -> bool: return node is ShieldBashFX).size())
		seen["seal"] = maxi(seen["seal"], scene_nodes.filter(func(node: Node) -> bool: return node is JudgmentSealFX).size())
		seen["marker"] = maxi(seen["marker"], scene_nodes.filter(func(node: Node) -> bool: return node.name == &"LeapMarker").size())
		seen["fissure"] = maxi(seen["fissure"], scene_nodes.filter(func(node: Node) -> bool: return node is GroundFissureFX).size())
		for trail: WeaponTrail in player.animator.find_children("*", "WeaponTrail", true, false):
			seen["boost"] = maxf(seen["boost"], trail.boost)
		await physics_frame
	# Las habilidades largas (Bastión, Tormenta de cuchillas) duran más que la observación.
	for i in 300:
		if not player.skills.is_active():
			break
		await physics_frame
	if skill is ArcaneStormSkill:
		_check(seen["storm"] == 1 and seen["comets"] >= 1, "Tormenta arcana: círculo de runas y cometas (%d, %d)" % [seen["storm"], seen["comets"]])
		_check(current_scene.get_children().filter(func(node: Node) -> bool: return node.name == &"StormCircle" or node is DelayedBlast).is_empty(), "Tormenta arcana: el círculo y los meteoros se quitan")
	if skill is EtherOrbSkill:
		_check(seen["ether"] >= 1, "Esfera de Éter: orbe con anillos y brillitos")
		# Con «Éter fragmentado» los fragmentos salen al acabar el orbe y vuelan un rato más.
		var waited := 0
		while waited < 300 and current_scene.get_children().any(func(node: Node) -> bool: return node is EtherOrbFX or node is MagicProjectile):
			await physics_frame
			waited += 1
		var left := current_scene.get_children().filter(func(node: Node) -> bool: return node is EtherOrbFX).size()
		_check(left == 0, "Esfera de Éter: el efecto se quita (%d, %d frames)" % [left, waited])
	if skill is ExecutionSkill:
		_check(seen["cuts"] >= 1, "Ejecución: tajos sobre el objetivo")
		_check(current_scene.get_children().filter(func(node: Node) -> bool: return node is ShadowDanceFX or node.name.begins_with("ShadowCut")).is_empty(), "Ejecución: los tajos y el rastro se quitan")
	if skill is ShotSkill:
		# v0.89.0: la franja de carga y la estela del disparo se quitan solas.
		_check(current_scene.get_children().filter(func(node: Node) -> bool: return node.name.begins_with("AimStrip") or node.name.begins_with("Tracer")).is_empty(), "%s: la carga y la estela se quitan" % skill.display_name)
	if skill is ShadowDanceSkill:
		_check(seen["dance"] == 1, "Danza de sombras: recorrido dibujado")
		_check(current_scene.get_children().filter(func(node: Node) -> bool: return node is ShadowDanceFX or node.name.begins_with("ShadowCut")).is_empty(), "Danza de sombras: el recorrido y los cortes se quitan")
	if skill is ShieldBashSkill:
		_check(seen["bash"] >= 1, "Embestida: frente de energía al cargar")
		# Sólo el brillo de la Embestida: el destello rojo al recibir daño también tiñe el escudo.
		var glow := ToonMaterials.flash(Color((skill as ShieldBashSkill).fx_color, 0.85))
		var shield_lit := player.model.offhand.find_children("*", "MeshInstance3D", true, false).any(func(mesh: MeshInstance3D) -> bool: return mesh.material_overlay == glow)
		var left := current_scene.get_children().filter(func(node: Node) -> bool: return node is ShieldBashFX).size()
		_check(left == 0 and not shield_lit, "Embestida: el efecto y el brillo del escudo se quitan (%d, %s)" % [left, shield_lit])
	if held and is_instance_valid(enemy):
		enemy.process_mode = Node.PROCESS_MODE_INHERIT
	if skill is JudgmentLeapSkill:
		_check(seen["marker"] == 1 and seen["seal"] == 1, "Salto del Juicio: marca de caída y sello (%d, %d)" % [seen["marker"], seen["seal"]])
		# Se espera a que se vayan (hasta 4 s de física) en vez de 40 fotogramas fijos, que en
		# headless a veces no llegaban a cubrir la vida del sello.
		var leap_left := func() -> int: return current_scene.get_children().filter(func(node: Node) -> bool: return node.name == &"LeapMarker" or node is JudgmentSealFX).size()
		for i in 240:
			if leap_left.call() == 0:
				break
			await physics_frame
		_check(leap_left.call() == 0, "Salto del Juicio: marca y sello desaparecen (%d)" % leap_left.call())
	if skill is SeismicSlamSkill:
		_check(seen["fissure"] == 1, "Golpe sísmico: grietas en el suelo")
		if (skill as SeismicSlamSkill).aftershock_duration > 0.0:
			await _frames(150)
		_check(current_scene.get_children().filter(func(node: Node) -> bool: return node is GroundFissureFX).is_empty(), "Golpe sísmico: las grietas desaparecen")
	if skill is SteelStormSkill:
		_check(seen["whirl"] == 1 and seen["boost"] > 1.0, "Tormenta de acero: remolino y estela larga (%d, %.1f)" % [seen["whirl"], seen["boost"]])
		await _frames(70)
		_check(current_scene.get_children().filter(func(node: Node) -> bool: return node is WhirlwindFX).is_empty(), "Tormenta de acero: el remolino se deshace al acabar")
	if skill.is_variant():
		match skill.variant_id:
			&"bash_double":
				_check(seen["charges"] == 2, "Doble embestida: carga dos veces")
			&"slam_aftershock":
				_check(seen["fields"] > 0, "Tierra quebrada: el suelo sigue dañando")
			&"dance_extra":
				_check(seen["dashes"] == 4, "Danza eterna: cuatro acometidas (%d)" % seen["dashes"])
			&"orb_split":
				_check(seen["orbs"] >= 3, "Éter fragmentado: el orbe se divide (%d)" % seen["orbs"])
	player.combat.hit_dealt.disconnect(on_hit)
	var hurt: bool = enemy == null or not is_instance_valid(enemy) or not enemy.is_alive() or enemy.health.current < health_before or struck[0] > 0
	var detail := "" if hurt else " [vida %d→%d · dist %.2f · estado %s · invulnerable %s]" % [health_before, enemy.health.current, TargetFinder.flat_distance(player.global_position, enemy.global_position), enemy.brain.get("state"), enemy.health.invulnerable]
	_check(hurt, "%s: %s hace daño%s" % [data.display_name, skill.display_name, detail])
	_check(not player.skills.is_active(), "%s: %s termina" % [data.display_name, skill.display_name])


## Región 1 · Bosque sin color (prompt 4): exterior, fogatas, semillas, espinas,
## cascada, esquirlas, viaje, cueva y la puerta del templo.
## AUDIT §52: los emisores de partículas que nacen apagados pasan por ParticleGuard (su búfer
## sin escribir se dibujaba en Vulkan como una franja de luz enorme). Recién cargado el
## sitio, apagado = nacido apagado.
func _check_idle_particles(main: Node, place: String) -> void:
	var idle := 0
	var unseen: Array[String] = []
	var unguarded: Array[String] = []
	for node in main.find_children("*", "CPUParticles3D", true, false):
		var particles := node as CPUParticles3D
		if not particles.has_meta(ParticleGuard.META):
			unseen.append(str(main.get_path_to(particles)))
		if particles.emitting or particles.is_processing_internal():
			continue
		idle += 1
		if particles.get_meta(ParticleGuard.META, false) != true:
			unguarded.append(str(main.get_path_to(particles)))
	_check(unseen.is_empty(), "ParticleGuard mira todos los emisores de %s (sin mirar: %s)" % [place, ", ".join(unseen)])
	_check(idle > 0 and unguarded.is_empty(), "ningún emisor apagado de %s se dibuja con el búfer sin escribir (%d apagados; sin guardar: %s)" % [place, idle, ", ".join(unguarded)])
	# El que entra emitiendo y se apaga después sigue procesando: no se toca.
	var fading := CPUParticles3D.new()
	main.add_child(fading)
	fading.emitting = false
	_check(fading.is_processing_internal() and not ParticleGuard.quiet(fading), "un emisor que se está apagando no se toca")
	fading.queue_free()


func _check_forest() -> void:
	var main := current_scene
	var story: StoryProgress = main.story
	# La región desde el principio de la historia secundaria (la prueba cerró todo).
	for quest_id in StoryProgress.REGION_ONE_STORY + ["r1_sefi"]:
		story.profile.story["done"].erase(quest_id)
		story.profile.story["active"].erase(quest_id)
	story.profile.story["done"]["forest_call"] = true
	for key: String in story.profile.story["flags"].keys():
		if key.begins_with("r1_"):
			story.profile.story["flags"].erase(key)
	var old_id := main.get_instance_id()
	main.travel(RegionOne.FOREST)
	for i in 10:
		# Con la cortina de carga (v0.64.0) la escena se cambia antes.
		if is_instance_valid(main):
			main.hud.dialogue.skip_all()
		await _frames(5)
	var forest_main := await _wait_scene(func(node: Node) -> bool: return node.name == "Main" and node.get_instance_id() != old_id, 400)
	_check(forest_main != null and forest_main.get("arena") is ForestBuilder and forest_main.get("region") != null, "el portal lleva al Bosque sin color")
	if forest_main == null or not forest_main.get("arena") is ForestBuilder:
		return
	_check_idle_particles(forest_main, "el Bosque")
	await _frames(100)
	forest_main.hud.dialogue.skip_all()
	# La vuelta del color: onda dorada, pétalos, su acorde y la música baja.
	forest_main.arena._bloom_moment(forest_main.player.global_position, 8.0, 0.5, 1.0)
	(forest_main.region as RegionDirector)._celebrate_color(false)
	await _frames(2)
	_check(forest_main.arena.find_child("BloomWave", false, false) != null and forest_main.arena.find_child("Petals", false, false) != null, "al volver el color hay onda dorada y pétalos")
	_check(int(Sfx.played.get(Sfx.BLOOM_FIG, 0)) > 0 or Sfx.bank == null, "la vuelta del color tiene su sonido")
	forest_main.hud.dialogue.skip_all()
	await create_timer(0.6, true, false, true).timeout
	var forest_ambience := (forest_main.region as RegionDirector).ambience
	_check(forest_ambience != null and forest_ambience.get_node_or_null(^"Bed_forest_grey") != null and forest_ambience.get_node_or_null(^"Water") != null, "el bosque suena: viento gris y la cascada")
	var playtest := PlaytestLog.current
	_check(playtest != null and playtest.data["zones"].has("Bosque") and playtest.play_seconds() > 0.5, "el registro de partida mide el Bosque")
	if playtest:
		playtest.save()
		_check(FileAccess.file_exists(PlaytestLog.path()) and PlaytestLog.summary(PlaytestLog.load_data()).contains("· Bosque"), "el registro se guarda en el móvil y se resume")
	var forest := forest_main.arena as ForestBuilder
	var region := forest_main.region as RegionDirector
	var player := forest_main.get_node("Player") as Player
	var hud := forest_main.hud as Hud
	_check(forest.exit_portal.lit and forest.campfires.size() == 7 and forest.figs.size() == 3, "exterior: portal, siete fogatas y tres higueras")
	_check(forest.streamer.loaded_count() >= 9 and forest.extents() == RegionOne.HALF_EXTENTS, "exterior grande, cargado por trozos alrededor del héroe")
	# v1.0: ningún campamento cae dentro de una casa o un muro (el del molino salía dentro y
	# pegaba a través de la pared sin que se le pudiera golpear).
	var buried: Array = []
	for camp: Dictionary in RegionOne.CAMPS["forest"]:
		if forest._in_solid_box(camp["at"], 1.0):
			buried.append(camp["at"])
	_check(buried.is_empty() and not forest.is_free(RegionOne.MILL_HOUSE, 0.5), "ningún campamento dentro de algo sólido y la casa del molino cuenta como obstáculo %s" % [buried])
	# v1.0: los enemigos de campamento pegan CAMP_DAMAGE veces lo de sus datos (escalados).
	var camp_spawner := forest_main.spawner as EnemySpawner
	var camp_before: Variant = camp_spawner._camp_alive[0] if camp_spawner._camp_alive.size() > 0 else null
	if camp_before == null:
		camp_spawner._camp_alive.resize(camp_spawner.camps.size())
	camp_spawner._spawn_camp(0, false)
	var camp_enemy: Enemy = camp_spawner._camp_alive[0][0]
	var plain := load(camp_enemy.scene_file_path).instantiate() as Enemy
	# (El ×CAMP_DAMAGE va sobre los datos; el escalado por nivel, después, en Enemy._ready.)
	var camp_data := plain.data.duplicate() as EnemyData
	camp_data.attack_damage = roundi(plain.data.attack_damage * EnemySpawner.CAMP_DAMAGE)
	var expected_damage := EnemyScaling.apply(camp_data, player.level.level).attack_damage
	# v1.0: los comunes multiplican su vida por 0,75 × su nivel; lo que invoca un jefe, no.
	var camp_level := EnemyScaling.effective_level(player.level.level)
	var camp_enemy_data := plain.data
	var expected_health := EnemyScaling.health_at(plain.data, camp_level)
	var plain_health := roundi(plain.data.max_health * EnemyScaling.health_factor(plain.data.base_level, camp_level))
	var camp_health := camp_enemy.health.max_health
	var summoned := camp_spawner.spawn_special(load(camp_enemy.scene_file_path) as PackedScene, 0.0, camp_enemy.global_position + Vector3(2.0, 0, 0), false, "", true)
	var summon_health := summoned.health.max_health
	summoned.free()
	plain.free()
	var camp_damage := camp_enemy.data.attack_damage
	for extra: Enemy in camp_spawner._camp_alive[0]:
		extra.free()
	if camp_before != null:
		camp_spawner._camp_alive[0] = camp_before
	else:
		camp_spawner._camp_alive.clear()
	_check(camp_damage == expected_damage, "los enemigos de campamento pegan ×%.1f (%d, esperado %d)" % [EnemySpawner.CAMP_DAMAGE, camp_damage, expected_damage])
	_check(camp_health == expected_health and camp_health > plain_health, "un enemigo común de nivel %d tiene su vida ×%.2f (%d; sin la regla, %d)" % [camp_level, EnemyScaling.level_health_factor(camp_enemy_data, camp_level), camp_health, plain_health])
	_check(summon_health == plain_health, "el mismo enemigo invocado por un jefe sale sin la vida por nivel (%d, esperado %d)" % [summon_health, plain_health])
	_check(story.is_active(&"r1_figs_call"), "empieza la historia de las higueras")
	_check(not forest.temple_door.lit, "el templo sigue sellado")
	await _check_river_crossings(forest_main, forest, player)
	# Fogata: se descubre al pasar y se enciende.
	player.global_position = RegionOne.waypoint_position(&"village") + Vector3(2.0, 0, 2.0)
	await _frames(3)
	# v0.80.0: niebla del mapa: se despeja donde pasa el héroe y se guarda en la historia.
	var fog := MapFog.cached(forest)
	await create_timer(0.5, true, false, true).timeout
	_check(fog != null and fog.is_revealed(player.global_position) and not fog.is_revealed(Vector3(RegionOne.HALF_EXTENTS.x - 6.0, 0, RegionOne.HALF_EXTENTS.y - 6.0)) and str(story.flag(fog.key, "")) != "", "la niebla del mapa se despeja alrededor del héroe y se guarda")
	hud.dialogue.skip_all()
	_check(region.state.is_discovered(&"village") and (forest.campfires[&"village"] as RegionCampfire).lit, "la fogata de la aldea se descubre al pasar")
	_check(player.progression.at_base, "en la aldea se cambian los sets")
	# Waypoint: apunta al claro de la higuera.
	var target := region.objective_point()
	_check(target.distance_to(RegionOne.ZONES[&"fig_glade"][1]) < 0.1 and hud.objective_arrow.target == target, "el waypoint apunta al objetivo seguido")
	# Panel de la fogata: descansar.
	player.health.take_damage(10, player.global_position)
	player.global_position = RegionOne.waypoint_position(&"village") + Vector3(1.6, 0, 1.6)
	for i in 5:
		if is_instance_valid(hud):
			hud.dialogue.skip_all()
		await _frames(2)
	(forest.campfires[&"village"] as RegionCampfire).interactable.interact(player)
	await _frames(2)
	var panels := hud.get_children().filter(func(node: Node) -> bool: return node is TravelPanel)
	_check(panels.size() == 1 and paused, "la fogata abre el panel de viaje")
	if panels.size() == 1:
		var travel := panels[0] as TravelPanel
		var spots := travel.destinations()
		_check(travel.get_node_or_null(^"*/*/Map") != null or travel.find_child("Map", true, false) != null, "el viaje rápido se elige en un mapa")
		_check(not travel.select(&"village") and travel.selected_id() == &"", "la fogata donde estás no se elige")
		_check(&"plaza" in spots and travel.select(&"plaza") and travel.selected_id() == &"plaza", "desde el altar, la Plaza se elige en el mapa (%s)" % [spots])
		travel.choose(&"rest")
	await _frames(2)
	_check(player.health.current == player.get_max_health(), "descansar cura del todo")
	# Semillas (misión de las higueras, paso 1).
	story.notify(QuestObjective.Type.REACH, &"fig_glade")
	story.notify(QuestObjective.Type.REACH, &"fig_0")
	await _frames(2)
	hud.dialogue.skip_all()
	_check(story.is_active(&"r1_seeds") and region._seeds.size() == 2, "las semillas del exterior aparecen con su misión")
	for id: StringName in region._seeds.keys():
		player.global_position = RegionOne.SEEDS[id][2] + Vector3(0.8, 0, 0.8)
		await _frames(2)
		(region._seeds[id] as RegionPickup).interactable.interact(player)
		await _frames(2)
	hud.dialogue.skip_all()
	_check(story.count_of(story.catalog.find(&"r1_seeds")) == 2, "se recogen y cuentan")
	# Espinas: andando hacen daño.
	var zone: Dictionary = forest.thorn_zones[0]
	var before := player.health.current
	player.global_position = zone["center"]
	await _frames(3)
	_check(player.health.current < before, "las espinas pinchan al andar")
	hud.dialogue.skip_all()
	# Cascada: palancas enlazadas.
	player.global_position = RegionOne.SLUICE_GATES[0] + Vector3(1.6, 0, 2.2)
	forest.levers[0].interacted.emit(player)
	forest.levers[1].interacted.emit(player)
	await _frames(2)
	# v1.0.1: losas y palancas van en una malla con un hueso por pieza: cada hueso, con su nodo.
	var canal := forest.get_node_or_null("RigDriver") as ModelMerger.RigDriver
	var astray := 0
	if canal:
		canal._process(0.0)
		for k in canal.pivots.size():
			astray += int(not canal.skeleton.get_bone_pose(k).is_equal_approx(ModelMerger.relative(canal.pivots[k], forest)))
	var gates := RegionOne.SLUICE_GATES.size() + SideQuests.CANAL_GATES.size()
	_check(canal != null and canal.pivots.size() == gates * 2 and astray == 0, "compuertas y palancas siguen a sus nodos (%d atrasadas)" % astray)
	# v1.0: el cofre épico del canal espera dentro de la gruta (se abre al volver de la cueva).
	_check(region.state.is_solved(&"sluice") and forest.grotto_door.interactable.enabled and not region._chests.has(&"e_fall"), "las compuertas hacen girar el molino y abren la gruta de la cascada")
	# Esquirla (v1.2, DawnMirror): se revela de cerca, está presa hasta vencer el corro, y al
	# cogerla da gemas y su eco; los premios grandes son del marco del Espejo.
	var gems := player.progression.wallet.gems()
	player.global_position = RegionOne.SHARDS[&"shard_stumps"][2] + Vector3(3.0, 0, 3.0)
	await _frames(3)
	var shard := region._shards.get(&"shard_stumps") as RegionPickup
	_check(shard != null and shard.is_revealed and region.state.is_shard_seen(&"shard_stumps"), "la esquirla se revela al acercarse")
	var trials := region.shard_trials
	_check(shard != null and shard.caged and not shard.interactable.enabled, "la esquirla del corro está presa en su jaula de espinas")
	if shard:
		player.global_position = (trials.starts[&"shard_stumps"] as Interactable).global_position + Vector3(0.9, 0, 0.9)
		await _frames(2)
		(trials.starts[&"shard_stumps"] as Interactable).interact(player)
		var fight_waves: Array = DawnMirror.TRIALS[&"shard_stumps"]["waves"]
		for wave in fight_waves.size():
			for _i in 240:
				await _frames(1)
				if trials.wave == wave and not trials.alive.is_empty():
					break
			_check(trials.running == &"shard_stumps" and trials.alive.size() == (fight_waves[wave] as Array).size(), "el corro saca su oleada %d" % (wave + 1))
			await _frames(20)
			for enemy in trials.alive:
				if is_instance_valid(enemy):
					enemy.health.take_damage(99999)
			await _frames(20)
			# Los que aguantan el golpe (un espectro a medio desvanecerse) se retiran a mano.
			for enemy in trials.alive:
				if is_instance_valid(enemy) and enemy.is_alive():
					enemy.queue_free()
		for _i in 240:
			await _frames(1)
			if trials.running == &"":
				break
		_check(region.state.trial_done(&"shard_stumps") and not shard.caged and shard.interactable.enabled, "vencido el corro, la jaula se deshace [corre «%s» · ola %d · vivos %d · hecha %s · presa %s]" % [trials.running, trials.wave, trials.alive.size(), region.state.trial_done(&"shard_stumps"), shard.caged])
		player.global_position = RegionOne.SHARDS[&"shard_stumps"][2] + Vector3(0.8, 0, 0.8)
		await _frames(2)
		shard.interactable.interact(player)
		await _frames(2)
	_check(region.state.has_shard(&"shard_stumps") and player.progression.wallet.gems() == gems + RegionOne.SHARD_GEMS, "recogerla da gemas (logro)")
	# El marco del Espejo: encaja la que se lleva; con cuatro, +5 % de vida y 20 gemas.
	var frame_health := player.stats.get_value(Stat.MAX_HEALTH)
	region._on_mirror_frame()
	_check(region.state.mirror_placed() == 1 and not GemRewards.has_claimed(player.progression, &"r1_mirror_4"), "el marco recibe la esquirla (1 / 12)")
	for id: StringName in [&"shard_village", &"shard_pool", &"shard_fig"]:
		region.state.take_shard(id)
	gems = player.progression.wallet.gems()
	region._on_mirror_frame()
	await _frames(2)
	_check(region.state.mirror_placed() == 4 and player.progression.wallet.gems() == gems + 20 and absf(player.stats.get_value(Stat.MAX_HEALTH) - frame_health * 1.05) < 1.0, "cuatro esquirlas en el marco: 20 gemas y +5 %% de vida")
	_check(region.mirror_frame != null and not region.dawn_hatch.visible, "la bajada a la Cámara del Alba sigue cerrada")
	# v1.2 · Santuarios de reto: la senda (siete luces), el temple (se falla al cuarto golpe)
	# y el tiempo (tres oleadas).
	var shrines := region.shrines
	var path_altar := shrines.altars[&"path"] as Interactable
	gems = player.progression.wallet.gems()
	player.global_position = path_altar.global_position + Vector3(0.6, 0, 0.6)
	await _frames(2)
	path_altar.interact(player)
	await _frames(2)
	_check(shrines.running == &"path" and region.hud.notice.is_showing(), "el Santuario de la senda arranca y enseña su reloj")
	for mark: Vector3 in Shrines.SHRINES[&"path"]["marks"]:
		player.global_position = mark + Vector3(0.3, 0, 0.3)
		await _frames(3)
	_check(shrines.running == &"" and region.state.shrine_done(&"path") and shrines.best(&"path") > 0.0, "tocadas las siete luces se supera y guarda la marca [%.1f s]" % shrines.best(&"path"))
	_check(player.progression.wallet.gems() == gems + 5 and region._chests.has(&"r_shrine_path"), "da 5 gemas y su cofre raro")
	var poise_altar := shrines.altars[&"poise"] as Interactable
	player.global_position = poise_altar.global_position + Vector3(0.6, 0, 0.6)
	await _frames(2)
	poise_altar.interact(player)
	await _frames(2)
	for _hit in 4:
		player.health.heal(player.health.max_health)
		player.health.take_damage(1, player.global_position)
		await _frames(1)
	_check(shrines.running == &"" and not region.state.shrine_done(&"poise") and poise_altar.enabled, "en el Santuario del temple el cuarto golpe deshace el reto")
	player.health.heal(player.health.max_health)
	var time_altar := shrines.altars[&"time"] as Interactable
	player.global_position = time_altar.global_position + Vector3(0.6, 0, 0.6)
	await _frames(2)
	time_altar.interact(player)
	var time_waves: Array = Shrines.SHRINES[&"time"]["waves"]
	for wave in time_waves.size():
		for _i in 240:
			await _frames(1)
			if shrines.wave == wave and not shrines.alive.is_empty():
				break
		for enemy in shrines.alive:
			if is_instance_valid(enemy):
				enemy.queue_free()
	for _i in 240:
		await _frames(1)
		if shrines.running == &"":
			break
	_check(region.state.shrine_done(&"time") and region._chests.has(&"r_shrine_time") and get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return e in shrines.alive).is_empty(), "el Santuario del tiempo se supera venciendo sus tres oleadas")
	region.hud.dialogue.skip_all()
	# Cueva: puerta, fogata, raíces y vuelta.
	player.global_position = RegionOne.CAVE_DOOR + Vector3(1.4, 0, 0.6)
	var forest_id := forest_main.get_instance_id()
	forest.cave_door.interactable.interact(player)
	for i in 10:
		if is_instance_valid(hud):
			hud.dialogue.skip_all()
		await _frames(5)
	var cave_main := await _wait_scene(func(node: Node) -> bool: return node.name == "Main" and node.get_instance_id() != forest_id, 400)
	_check(cave_main != null and cave_main.get("arena") is CaveBuilder, "la puerta lleva a la cueva de raíces")
	if cave_main == null or not cave_main.get("arena") is CaveBuilder:
		return
	await _frames(10)
	cave_main.hud.dialogue.skip_all()
	var cave := cave_main.arena as CaveBuilder
	var caver := cave_main.get_node("Player") as Player
	_check(cave_main.region.state.is_discovered(&"cave"), "la fogata de la cueva se descubre al entrar")
	var cave_target: Vector3 = cave_main.region.objective_point()
	if cave_main.region._objective_is(QuestObjective.Type.COLLECT, &"seed") and not cave_main.region.state.has_seed(&"seed_cave"):
		_check(cave_target.distance_to(RegionOne.CAVE_CLIMB_LOW) < 0.1, "en la cueva la flecha lleva a la semilla: primero a las raíces")
	else:
		_check(cave_target != Vector3.INF, "en la cueva la flecha sigue señalando (%s)" % cave_target)
	caver.global_position = RegionOne.CAVE_CLIMB_LOW + Vector3(0.5, 0, 0)
	cave.climb_up.interact(caver)
	await _frames(5)
	var region_cave := cave_main.region as RegionDirector
	_check(region_cave.is_climbing() and caver.scripted and caver.global_position.y > 0.05, "el héroe trepa por las raíces (sin fundido)")
	for i in 600:
		if not region_cave.is_climbing():
			break
		await process_frame
	_check(CaveBuilder.is_upper(caver.global_position) and not caver.scripted and is_zero_approx(caver.global_position.y), "trepando raíces se sube a la galería alta")
	var cave_ambience := region_cave.ambience
	_check(cave_ambience != null and cave_ambience.place == RegionOne.CAVE and cave_ambience.bed_volume(&"cave") > Ambience.SILENT_DB, "la cueva tiene su sonido ambiente")
	if cave_ambience:
		cave_ambience.play_accent(&"drip")
		_check(int(cave_ambience.played.get(&"drip", 0)) > 0, "en la cueva caen gotas")
	_check(cave_main.region._seeds.has(&"seed_cave"), "la semilla de la cueva está arriba")
	var cave_id := cave_main.get_instance_id()
	caver.global_position = cave.exit_door.global_position + Vector3(1.2, 0, 1.2)
	cave.exit_door.interactable.interact(caver)
	for i in 10:
		# Con la cortina de carga (v0.64.0) la escena se cambia antes.
		if is_instance_valid(cave_main):
			cave_main.hud.dialogue.skip_all()
		await _frames(5)
	var back := await _wait_scene(func(node: Node) -> bool: return node.name == "Main" and node.get_instance_id() != cave_id, 400)
	_check(back != null and back.get("arena") is ForestBuilder and (back.get_node("Player") as Player).global_position.distance_to(RegionOne.CAVE_DOOR) < 4.0, "al salir se aparece junto a la puerta de la cueva")
	await _frames(5)
	if back != null and back.get("arena") is ForestBuilder:
		await _check_grotto(back)


## v1.0: la gruta de la cascada es un interior propio. Dentro: el cofre épico del canal, la
## llama de Ondra, una esquirla y la estela; al salir se vuelve tras la cortina.
func _check_grotto(forest_main: Node) -> void:
	var forest := forest_main.arena as ForestBuilder
	var hero := forest_main.get_node("Player") as Player
	hero.global_position = RegionOne.GROTTO_DOOR + Vector3(0, 0, 1.2)
	var grotto_main := await _travel_region(forest_main, func() -> void: forest.grotto_door.interactable.interact(hero), GrottoBuilder)
	if grotto_main == null:
		return
	var region := grotto_main.region as RegionDirector
	var diver := grotto_main.get_node("Player") as Player
	var hud := grotto_main.hud as Hud
	_check(grotto_main.get_tree().get_nodes_in_group(&"enemies").is_empty(), "en la gruta no hay enemigos")
	_check(region.ambience != null and region.ambience.place == RegionOne.GROTTO and region.ambience.bed_volume(&"cave") > Ambience.SILENT_DB, "la gruta tiene su sonido ambiente")
	var flame := grotto_main.arena.get_node_or_null("GuardianFlame_flame_falls") as GuardianFlame
	_check(flame != null, "la llama de Ondra está en la gruta")
	var epic_chest := region._chests.get(&"e_fall") as RegionChest
	_check(epic_chest != null, "el cofre épico del canal está en la gruta")
	if epic_chest:
		diver.global_position = epic_chest.global_position + Vector3(1.4, 0, 1.4)
		epic_chest.interactable.interacted.emit(diver)
		await _frames(2)
		_check(epic_chest.is_opening and not region.state.is_chest_open(&"e_fall"), "el cofre épico tiembla antes de abrirse")
		await create_timer(0.9).timeout
		_check(region.state.is_chest_open(&"e_fall") and int(Sfx.played.get(Sfx.FANFARE_EPIC, 0)) + int(Sfx.bank == null) > 0, "al abrirse suena su fanfarria y da su botín")
		hud.dialogue.skip_all()
		# v0.79.0: el cofre se queda abierto en su sitio (antes se encogía y desaparecía).
		_check(is_instance_valid(epic_chest) and epic_chest.is_inside_tree() and epic_chest.spent and region._chests.has(&"e_fall"), "el cofre abierto se queda en su sitio, abierto")
	var grotto := grotto_main.arena as GrottoBuilder
	diver.global_position = grotto.inscription.global_position + Vector3(0.5, 0, 0.5)
	grotto.inscription.interact(diver)
	await _frames(2)
	_check(hud.dialogue.is_talking(), "la estela de Ondra se examina")
	hud.dialogue.skip_all()
	diver.global_position = grotto.exit_door.global_position + Vector3(-1.2, 0, -1.2)
	var out := await _travel_region(grotto_main, func() -> void: grotto.exit_door.interactable.interact(diver), ForestBuilder)
	_check(out != null and (out.get_node("Player") as Player).global_position.distance_to(RegionOne.GROTTO_DOOR) < 3.0, "al salir de la gruta se aparece tras la cortina")
	if out == null:
		return
	# v1.2 · El Espejo del Alba entero: se abre la bajada, y abajo esperan la escena y el collar.
	var back := out.region as RegionDirector
	var walker := out.get_node("Player") as Player
	for id: StringName in RegionOne.SHARDS:
		back.state.take_shard(id)
	var dawn_gems := walker.progression.wallet.gems()
	back._on_mirror_frame()
	await _frames(2)
	(out.hud as Hud).dialogue.skip_all()
	_check(back.state.mirror_whole() and back.dawn_hatch.visible and walker.progression.wallet.gems() == dawn_gems + 30 + 60, "con las doce el espejo se recompone: 30 + 60 gemas y se abre la bajada")
	_check("Quien recompuso el alba" in GemRewards.earned_titles(walker.progression) and back._chests.has(&"l_shards"), "da su título y el cofre épico de las ocho")
	walker.global_position = RegionOne.DAWN_DOOR + Vector3(1.2, 0, 1.2)
	var dawn_main := await _travel_region(out, func() -> void: (back.dawn_hatch.get_node("Enter") as Interactable).interact(walker), DawnBuilder)
	if dawn_main == null:
		return
	var below := dawn_main.region as RegionDirector
	var chamber := dawn_main.arena as DawnBuilder
	var seeker := dawn_main.get_node("Player") as Player
	_check(dawn_main.get_tree().get_nodes_in_group(&"enemies").is_empty() and below._chests.has(&"l_dawn"), "en la Cámara del Alba no hay enemigos y espera su cofre legendario")
	(dawn_main.hud as Hud).dialogue.skip_all()
	seeker.global_position = chamber.mirror.global_position + Vector3(0.5, 0, 0.5)
	await _frames(2)
	chamber.mirror.interact(seeker)
	await _frames(2)
	_check((dawn_main.hud as Hud).dialogue.is_talking() and bool(below.story.flag("r1_dawn_scene", false)), "mirar el espejo cuenta su escena")
	(dawn_main.hud as Hud).dialogue.skip_all()
	seeker.global_position = chamber.exit_door.global_position + Vector3(-1.2, 0, -1.2)
	var up := await _travel_region(dawn_main, func() -> void: chamber.exit_door.interactable.interact(seeker), ForestBuilder)
	_check(up != null and (up.get_node("Player") as Player).global_position.distance_to(RegionOne.DAWN_DOOR) < 4.0, "al subir se aparece junto a la bajada")
	if up != null:
		await _check_mill(up)


## v1.2 · El Molino hundido: la puerta del molino, las tres ruedas de compuerta, las balsas,
## la alberca y la sala de la muela.
func _check_mill(forest_main: Node) -> void:
	var outside := forest_main.region as RegionDirector
	var hero := forest_main.get_node("Player") as Player
	_check(outside.mill_play.door != null, "el molino de la cascada tiene su bajada")
	hero.global_position = RegionOne.MILL_DOOR + Vector3(0.3, 0, 1.0)
	await _frames(2)
	var mill_main := await _travel_region(forest_main, func() -> void: outside.mill_play.door.interact(hero), MillBuilder)
	if mill_main == null:
		return
	var region := mill_main.region as RegionDirector
	var mill := mill_main.arena as MillBuilder
	var play := region.mill_play
	var miller := mill_main.get_node("Player") as Player
	var hud := mill_main.hud as Hud
	await _frames(4)
	_check(bool(region.story.flag(MillPlay.FLAG_SEEN, false)), "Lumo explica las balsas al entrar")
	hud.dialogue.skip_all()
	var open := func(arm: StringName) -> bool: return (mill._blockers[arm] as CollisionShape3D).disabled
	_check(open.call(&"s") and open.call(&"n") and not open.call(&"e") and not open.call(&"w"), "al llegar flotan las balsas del sur y del norte")
	var spin := func(id: StringName) -> void:
		miller.global_position = (mill.wheels[id] as Interactable).global_position + Vector3(0.3, 0, 0.3)
		await _frames(2)
		(mill.wheels[id] as Interactable).interact(miller)
		await _frames(3)
	await spin.call(&"b")
	_check(play.second() == MillPlay.WEST and open.call(&"w") and not open.call(&"n"), "la rueda b lleva el agua al brazo del oeste: se cruza a la alcoba")
	await spin.call(&"c")
	_check(play.second() == MillPlay.WEST, "con el agua al oeste, la rueda c gira en vacío")
	await spin.call(&"b")
	await spin.call(&"a")
	_check(play.east() and open.call(&"e") and not open.call(&"s"), "la rueda a pasa el agua del sur al este")
	await spin.call(&"c")
	_check(play.second() == MillPlay.POND and mill._pond_blocker.disabled and region._chests.has(&"r_mill_pond"), "la rueda c llena la alberca y el tablón llega al cofre")
	await spin.call(&"c")
	_check(open.call(&"n") and open.call(&"e"), "y de vuelta al norte se cruza a la sala de la muela")
	_check(not region._chests.has(&"e_mill"), "el cofre épico espera al reto")
	miller.global_position = RegionOne.MILL_HALL + Vector3(1.0, 0, 1.0)
	await _frames(3)
	_check(play.running, "pisar la muela empieza el reto")
	for wave in MillPlay.WAVES.size():
		for _i in 240:
			await _frames(1)
			if play.wave == wave and not play.alive.is_empty():
				break
		for enemy in play.alive:
			if is_instance_valid(enemy):
				enemy.queue_free()
		miller.health.heal(miller.health.max_health)
	for _i in 240:
		await _frames(1)
		if play.done():
			break
	_check(play.done() and region._chests.has(&"e_mill") and region.story.profile.gem_awards.has(String(MillPlay.ACHIEVEMENT)), "vencidas las tres oleadas aparece el cofre épico y se gana el título")
	hud.dialogue.skip_all()
	miller.global_position = mill.exit_door.global_position + Vector3(-1.2, 0, -1.2)
	var out := await _travel_region(mill_main, func() -> void: mill.exit_door.interactable.interact(miller), ForestBuilder)
	_check(out != null and (out.get_node("Player") as Player).global_position.distance_to(RegionOne.MILL_DOOR) < 4.0, "al subir se aparece ante la puerta del molino")
	if out != null:
		out = await _check_barrow(out)
	# Las comprobaciones que siguen cuentan con el héroe en el llano de la aldea, no al pie
	# de la cascada ni en la meseta (alturas distintas a un paso).
	if out != null:
		(out.get_node("Player") as Player).global_position = RegionOne.DAWN_DOOR + Vector3(1.4, 0, 2.2)
		await _frames(2)


## v1.2 · El Túmulo de ceniza: el dolmen de la Cresta, la llama en la mano (rodar la apaga),
## los cuatro pebeteros, una emboscada, la reja y el Centinela.
## v1.4: la Torre de la Marea. Desde donde esté el héroe: viaja a la torre, sube un piso
## con los enemigos retirados a mano, comprueba un piso de jefe y la tarjeta al retirarse.
func _check_tide(from_main: Node) -> Node:
	# Semana fija: la de la Marea brava (un élite por oleada).
	TideTower.week_override = 0
	var tide_main := await _travel_region(from_main, func() -> void: from_main.travel(RegionOne.TIDE), TideBuilder)
	if tide_main == null:
		_check(false, "se entra en la Torre de la Marea")
		return null
	# Caer: sale la tarjeta de la torre (no «Has caído»), no se pierde nada y se puede volver a subir.
	var fall := (tide_main.region as RegionDirector).tide_play
	var faller := tide_main.get_node("Player") as Player
	var gold := faller.progression.wallet.gold()
	await _frames(4)
	fall.start()
	await _frames(10)
	_clear_iframes(faller)
	faller.health.take_damage(faller.health.max_health * 3)
	await create_timer(1.6).timeout
	_check(faller.health.is_dead and fall.result != null and tide_main.hud._game_over == null and "LA MAREA TE ALCANZA" in fall.result.lines() and faller.progression.wallet.gold() == gold, "al caer sale la tarjeta de la torre y no se pierde oro")
	if fall.result == null:
		return tide_main
	tide_main = await _travel_region(tide_main, func() -> void: fall.result.chosen.emit(true), TideBuilder)
	if tide_main == null:
		return null
	var revived := tide_main.get_node("Player") as Player
	_check(not revived.health.is_dead and revived.health.current == revived.health.max_health and tide_main.location == RegionOne.TIDE, "«Subir otra vez» devuelve al pie de la torre con la vida llena")
	var region := tide_main.region as RegionDirector
	var play := region.tide_play
	var tide := tide_main.arena as TideBuilder
	var hero := tide_main.get_node("Player") as Player
	var hud := tide_main.hud as Hud
	await _frames(4)
	hud.dialogue.skip_all()
	_check(play.tide != null and not play.running and tide.altar.enabled, "la torre espera con el pedestal encendido")
	# El tablón de marcas: se abre, pausa, apunta un código pegado y se cierra.
	hero.global_position = tide.board.global_position
	await _frames(2)
	tide.board.interact(hero)
	await _frames(3)
	var board: TideBoard = null
	for node in hud.get_children():
		if node is TideBoard:
			board = node
	_check(board != null and paused, "el tablón de marcas se abre y pausa el juego")
	if board:
		board.paste_code("no es un código")
		var refused := board.status()
		board.paste_code(TideTower.make_code("Ana", TideTower.week(), 17, 1100.0))
		_check(refused == "Ese código no vale" and board.status() == "Marca de Ana apuntada" and TideTower.board(region.story).size() == 1, "pegar un código apunta la marca; uno malo se rechaza")
		board.close_board()
		await _frames(3)
		_check(not paused and not is_instance_valid(board), "al cerrar el tablón sigue el juego")
	hero.global_position = tide.altar.global_position
	await _frames(2)
	tide.altar.interact(hero)
	var clear := func() -> void:
		for node in region.spawner.get_children():
			if node is Enemy:
				node.queue_free()
	var until := func(test: Callable, frames: int) -> void:
		for _i in frames:
			await _frames(1)
			if test.call():
				break
	await until.call(func() -> bool: return play.living() > 0, 240)
	var first := region.spawner.get_child(region.spawner.get_child_count() - 1) as Enemy
	var xp_before := hero.level.xp
	_check(play.running and play.floor == 1 and play.living() == TideTower.waves_of(1)[0].size() and not tide.altar.enabled, "al tocar el pedestal empieza el piso 1 con su primera oleada")
	var plain := load(first.scene_file_path).instantiate() as Enemy
	_check(first.health.max_health == EnemyScaling.health_at(plain.data, TideTower.level_of(1)), "los enemigos llevan la vida del nivel del piso (%d)" % TideTower.level_of(1))
	plain.free()
	var elites := 0
	for node in region.spawner.get_children():
		elites += int(node is Enemy and node.data.rank == EnemyData.Rank.ELITE and node.data.affix != &"")
	_check(play.rule == TideTower.RULE_ELITE and elites == 1, "Marea brava: la oleada trae un enemigo de élite")
	var kills := hud.get_kills()
	if first:
		_clear_iframes(first)
		first.take_hit(first.health.max_health * 3, hero.global_position, 0.0, false)
	await _frames(4)
	_check(hud.get_kills() == kills + 1 and hero.level.xp == xp_before, "una baja en la torre cuenta, pero no da experiencia")
	for _w in 4:
		clear.call()
		await until.call(func() -> bool: return play.floor >= 2 or play.living() > 0, 200)
		if play.floor >= 2:
			break
	_check(play.floor == 2 and play.cleared == 1 and play.cleared_time > 0.0, "vaciado el piso sube el siguiente y se apunta el superado")
	# Un piso de jefe.
	clear.call()
	await _frames(3)
	play.floor = TideTower.BLOCK - 1
	play.cleared = play.floor
	play._next_floor(0.05)
	await until.call(func() -> bool: return play.living() > 0, 120)
	_check(play.floor == TideTower.BLOCK and play.living() == 1 and hud.boss_bar.is_active(), "el quinto piso es de un jefe, con su barra")
	hero.health.take_damage(hero.health.current / 2)
	var hurt := hero.health.current
	clear.call()
	await until.call(func() -> bool: return play.choice != null, 120)
	_check(play.cleared == TideTower.BLOCK and hero.health.current > hurt, "vencer al jefe devuelve algo de vida")
	_check(play.choice != null and play.choice.options.size() == 3 and play.floor == TideTower.BLOCK, "tras el jefe se elige una de tres bendiciones y la subida espera")
	var clock := play.time
	await _frames(30)
	_check(play.time == clock and play.floor == TideTower.BLOCK, "mientras se elige, el reloj no corre")
	if play.choice:
		var speed := hero.get_move_speed()
		play.take_blessing(&"breeze")
		await _frames(2)
		_check(play.blessings == [&"breeze"] and hero.has_buff(TidePlay.BUFF) and hero.get_move_speed() > speed and play.floor == TideTower.BLOCK + 1, "la bendición elegida se nota y sube el piso siguiente")
	# Retirarse: tarjeta y marca.
	clear.call()
	hero.global_position = tide.exit_door.global_position + Vector3(-1.2, 0, -1.2)
	await _frames(2)
	var wallet := hero.progression.wallet
	var purse := Vector2i(wallet.gold(), wallet.gems())
	tide.exit_door.interactable.interact(hero)
	await _frames(4)
	var story := region.story
	var prize: Array = TideTower.REWARDS[0]
	_check(Vector2i(wallet.gold(), wallet.gems()) == purse + Vector2i(prize[0], prize[1]) and TideTower.week_floor(story) == TideTower.BLOCK and TideTower.rewards_left(story) == TideTower.REWARDS.size() - 1, "el primer jefe de la semana da su premio (oro y gemas)")
	_check(play.result != null and "\n".join(play.result.lines()).contains("Premio de la semana") and "\n".join(play.result.lines()).contains("Marea brava") and "\n".join(play.result.lines()).contains("Brisa"), "la tarjeta dice la regla, la bendición y el premio")
	_check(play.result != null and not play.running and TideTower.best_floor(story) == TideTower.BLOCK, "al retirarse sale la tarjeta y queda la marca (%s)" % TideTower.describe(TideTower.best_floor(story), TideTower.best_time(story)))
	_check(play.result != null and "¡Nueva mejor marca!" in play.result.lines() and "pisos superados" in play.result.lines(), "la tarjeta dice los pisos y que es la mejor marca")
	if play.result == null:
		return tide_main
	var plaza := await _travel_region(tide_main, func() -> void: play.result.chosen.emit(false), ArenaBuilder)
	_check(plaza != null and plaza.location == StoryProgress.PLAZA and plaza.tide_gate != null, "de la torre se vuelve a la Plaza, donde está su portal")
	TideTower.week_override = -1
	return plaza


func _check_barrow(forest_main: Node) -> Node:
	var outside := forest_main.region as RegionDirector
	var hero := forest_main.get_node("Player") as Player
	_check(outside.barrow_play.door != null, "en la Cresta está el dolmen del Túmulo")
	hero.global_position = outside.barrow_play.door.global_position + Vector3(0.4, 0, 1.6)
	await _frames(2)
	var barrow_main := await _travel_region(forest_main, func() -> void: outside.barrow_play.door.interactable.interact(hero), BarrowBuilder)
	if barrow_main == null:
		return null
	var region := barrow_main.region as RegionDirector
	var barrow := barrow_main.arena as BarrowBuilder
	var play := region.barrow_play
	var bearer := barrow_main.get_node("Player") as Player
	var hud := barrow_main.hud as Hud
	await _frames(4)
	hud.dialogue.skip_all()
	_check(not play.carrying and is_equal_approx(play.hand_light.omni_range, BarrowPlay.GLOW_RANGE) and play.is_lit(0) and not play.is_lit(1), "se entra a oscuras: sólo arde el pebetero de la antesala")
	var touch := func(index: int) -> void:
		bearer.global_position = barrow.braziers[index].global_position + Vector3(0.3, 0, 0.3)
		await _frames(2)
		barrow.braziers[index].interact(bearer)
		await _frames(3)
	await touch.call(1)
	_check(not play.is_lit(1), "sin llama, un pebetero frío no prende")
	await touch.call(0)
	await create_timer(0.4).timeout
	_check(play.carrying and play.hand_light.omni_range > BarrowPlay.GLOW_RANGE + 2.0, "la llama se toma del pebetero encendido y alumbra lejos")
	var rolled := bearer.dodge.try_dodge(Vector3(-1, 0, 0))
	await _frames(4)
	_check(rolled and not play.carrying, "rodar apaga la llama")
	await create_timer(0.8).timeout
	await touch.call(0)
	await touch.call(1)
	_check(play.is_lit(1) and play.carrying and barrow._lights[1].visible and not barrow._gate_shape.disabled, "con la llama se enciende un pebetero, que queda alumbrando")
	await touch.call(2)
	_check(play.alive.size() == BarrowPlay.AMBUSHES[2].size(), "encender el tercero despierta una emboscada")
	for enemy in play.alive:
		enemy.queue_free()
	await touch.call(3)
	# v1.3: escenas. La reja se alza con la cámara en ella; se puede saltar.
	Cutscene.enabled = true
	var eye := barrow_main.get_viewport().get_camera_3d() as IsoCamera
	await touch.call(4)
	var gate_scene := Cutscene.current
	_check(gate_scene != null and bearer.scripted and bearer.health.invulnerable and eye.scene_point != Vector3.INF and play.all_lit(), "al encender el último pebetero empieza una escena: el héroe espera y la cámara va a la reja")
	await create_timer(0.5).timeout
	_check(hud.joystick.modulate.a < 0.05 and hud.hero_panel.modulate.a < 0.05 and hud.dialogue.modulate.a > 0.9 and barrow._gate.visible, "durante la escena el HUD se aparta y la reja aún no se ha ido")
	if gate_scene:
		gate_scene.skip()
	for _i in 90:
		await _frames(1)
		if Cutscene.current == null:
			break
	_check(Cutscene.current == null and not bearer.scripted and not bearer.health.invulnerable and eye.scene_point == Vector3.INF and hud.joystick.modulate.a > 0.95 and region.story.has_seen("scene:r1_barrow_gate"), "saltada la escena, vuelven el control, la cámara y el HUD")
	for enemy in play.alive:
		if is_instance_valid(enemy):
			enemy.queue_free()
	await _frames(6)
	_check(play.all_lit() and barrow._gate_shape.disabled and not region._chests.has(&"e_barrow"), "con los cuatro fuegos se alza la reja de la cripta")
	bearer.global_position = RegionOne.BARROW_CRYPT + Vector3(2.0, 0, 1.0)
	for _i in 30:
		await _frames(1)
		if play.fighting:
			break
	_check(play.fighting and play.alive.size() == 3, "en la cripta despierta el Centinela con su escolta")
	var intro := Cutscene.current
	var guard := play.alive[0] as Enemy
	await create_timer(1.7).timeout
	_check(intro != null and guard.model.visible and guard.held and (play.alive[1] as Enemy).held and bearer.scripted, "el Centinela se presenta: sale de su tumba y todos esperan mientras dura la escena")
	if intro:
		intro.skip()
	for _i in 90:
		await _frames(1)
		if Cutscene.current == null:
			break
	_check(Cutscene.current == null and not guard.held and not bearer.scripted and region.story.has_seen("scene:r1_sentinel"), "acabada la presentación empieza la pelea")
	Cutscene.enabled = false
	# v1.2: repertorio propio del Centinela, el soplo que apaga la llama y la furia.
	var sentinel := play.alive[0] as Enemy
	var mind := sentinel.brain as BeastAI
	_check(mind != null and mind.kit == BeastAI.Kit.SENTINEL and mind._attacks.size() == 4, "el Centinela pelea con su propio repertorio")
	bearer.global_position = barrow.crypt_brazier.global_position + Vector3(0.3, 0, 0.3)
	await _frames(2)
	play.carrying = false
	barrow.crypt_brazier.interact(bearer)
	_check(play.carrying, "en la cripta hay un pebetero encendido donde tomar la llama")
	if mind:
		_clear_iframes(bearer)
		mind.attack = mind._attacks[3]
		mind._from = bearer.global_position + Vector3(-2.0, 0, 0)
		mind._aim = Vector3(1, 0, 0)
		for _try in 8:
			_clear_iframes(bearer)
			mind._snuff()
			if not play.carrying:
				break
		_check(not play.carrying, "el Soplo de ceniza apaga la llama que llevas")
		mind.attack = {}
		sentinel.health.current = int(sentinel.health.max_health * 0.4)
		await _frames(4)
		_check(mind.enraged and sentinel.model.head.has_node(^"Fury"), "a media vida el Centinela se enfurece y su llama crece")
	for enemy in play.alive:
		if is_instance_valid(enemy):
			enemy.queue_free()
	for _i in 60:
		await _frames(1)
		if play.done():
			break
	_check(play.done() and region._chests.has(&"e_barrow") and region.story.profile.gem_awards.has(String(BarrowPlay.ACHIEVEMENT)), "vencido el Centinela aparece el cofre épico y se gana el logro")
	hud.dialogue.skip_all()
	bearer.global_position = barrow.exit_door.global_position + Vector3(-1.2, 0, -1.2)
	var out := await _travel_region(barrow_main, func() -> void: barrow.exit_door.interactable.interact(bearer), ForestBuilder)
	_check(out != null and (out.get_node("Player") as Player).global_position.distance_to(Vector3(RegionOne.BARROW_DOOR.x, (out.get_node("Player") as Player).global_position.y, RegionOne.BARROW_DOOR.z)) < 4.5, "al salir se aparece ante el dolmen, en la meseta")
	return out


## v0.76.0: segunda fase de un jefe (aviso, séquito, círculos que estallan, música de jefe
## y sobrenombre en la barra) y el golpe en anillo de un jefe de grupo.
func _check_boss_phase(main: Node, hero: Player) -> void:
	var before := get_nodes_in_group("enemies").size()
	var spot := hero.global_position + Vector3(6, 0, 0)
	var boss: Enemy = main.spawner.spawn_special(load("res://scenes/enemies/slime_king.tscn"), 0.0, spot, false)
	await _frames(3)
	main.hud.boss_bar.show_boss(boss)
	await _frames(2)
	_check(main.hud.boss_bar.epithet != "" and main.music_here() == Sfx.MUSIC_BOSS, "la barra del jefe lleva su sobrenombre y suena la música de jefe")
	var guard := boss.brain.guard
	boss.brain.guard = null
	boss.take_hit(roundi(boss.health.max_health * 0.55), hero.global_position, 0.0, false)
	boss.brain.guard = guard
	await _frames(4)
	_check(boss.boss_phase.phase == 2 and get_nodes_in_group("enemies").size() >= before + 3, "a media vida el Rey Limo se enfurece y llama a dos limos")
	hero.health.heal(hero.health.max_health)
	var health_before := hero.health.current
	boss.boss_phase.rain(hero.global_position)
	for i in 300:
		if boss.boss_phase.strikes_pending() == 0:
			break
		await process_frame
	_check(boss.boss_phase.strikes_pending() == 0 and hero.health.current < health_before, "el círculo bajo el héroe estalla y hace daño (%d → %d)" % [health_before, hero.health.current])
	# Pulido v1: el Rey Limo no se tambalea al recibir golpes y su empujón
	# alcanza desde el borde de su cuerpo, no desde el centro.
	var king := boss.brain as SlimeAI
	king.state = SlimeAI.State.CHASE
	boss.take_hit(5, hero.global_position, 0.0, false)
	_check(king.state != SlimeAI.State.STAGGER, "pegar al Rey Limo no lo tambalea")
	# v1.0: IA propia. Salto triple (enfurecido, cada 2 ataques) y ola de lodo a distancia.
	var royal := boss.brain as SlimeKingAI
	_check(royal != null, "el Rey Limo tiene IA propia")
	if royal:
		royal._attacks = SlimeKingAI.CHAIN_EVERY_ENRAGED - 1
		royal._begin_windup(hero)
		_check(royal.chain_left == SlimeKingAI.CHAIN_LEAPS, "enfurecido, encadena un salto triple")
		royal.chain_left = 0
		royal.state = SlimeAI.State.CHASE
		royal._telegraph.visible = false
		hero.health.heal(hero.health.max_health)
		_clear_iframes(hero)
		var away := (hero.global_position - boss.global_position)
		away.y = 0.0
		hero.global_position = boss.global_position + away.normalized() * 8.0
		var wave_before := hero.health.current
		royal._far = SlimeKingAI.FAR_TIME
		royal._wave_cooldown = 0.0
		var waved := false
		for i in 240:
			await physics_frame
			waved = waved or royal.wave_radius() >= 0.0
			if waved and royal.wave_radius() < 0.0:
				break
		_check(waved and hero.health.current < wave_before, "de lejos, la ola de lodo alcanza al héroe (%d → %d)" % [wave_before, hero.health.current])
	# Un tic de daño (aliento, charco) no da invulnerabilidad al héroe.
	hero.health.heal(hero.health.max_health)
	_clear_iframes(hero)
	hero.receive_hit(3, hero.global_position + Vector3(1, 0, 0), 0.0, true)
	_check(hero.health.can_be_damaged(), "un tic de daño no da tiempo invulnerable")
	var tick_before := hero.health.current
	hero.receive_hit(3, hero.global_position + Vector3(1, 0, 0), 0.0, true)
	_check(hero.health.current < tick_before, "el siguiente tic también entra")
	_clear_iframes(hero)
	var wolf_scene: PackedScene = main.spawner.camp_scenes.get(&"wolf")
	var wolf: Enemy = main.spawner.spawn_special(wolf_scene, 0.0, hero.global_position + Vector3(1.5, 0, 0), false, RegionOne.LEADER_WOLF)
	await _frames(3)
	_check(wolf.leader_slam != null and boss.leader_slam == null, "los jefes de grupo tienen su golpe en anillo")
	hero.health.heal(hero.health.max_health)
	health_before = hero.health.current
	_clear_iframes(hero)
	wolf.leader_slam.start()
	for i in 300:
		if not wolf.leader_slam.is_winding_up():
			break
		await process_frame
	_check(hero.health.current < health_before, "el anillo del jefe de grupo golpea si no te apartas")
	# v1.0: aturdido, el jefe de grupo no golpea: el aviso se corta.
	hero.health.heal(hero.health.max_health)
	health_before = hero.health.current
	_clear_iframes(hero)
	wolf.leader_slam.start()
	wolf.stun(2.0)
	await _frames(3)
	var cut := not wolf.leader_slam.is_winding_up()
	await _frames(60)
	_check(cut and wolf.is_stunned() and not wolf.leader_slam.is_winding_up(), "aturdir al jefe de grupo corta su anillo y no vuelve a empezar aturdido")
	# v1.0: cambiar de arma no reinicia los enfriamientos (ni la ulti).
	hero.skills._cooldown_left[PlayerSkill.Slot.MAIN] = 10.0
	hero._on_weapon_changed(hero.equipment.weapon)
	_check(hero.skills.get_cooldown_left(PlayerSkill.Slot.MAIN) > 9.0, "cambiar de arma conserva el enfriamiento de la ulti")
	hero.skills.reset()
	# La savia del cántaro ata poco a un jefe de grupo y no se puede encadenar.
	var jug := main.region.sap_jug as SapJug
	if jug:
		wolf.set_meta(&"sap_free_at", 0)
		jug.bind(wolf)
		var free_at := int(wolf.get_meta(&"sap_free_at", 0))
		_check(free_at > Time.get_ticks_msec() + 5000, "tras atarlo, el lobo queda un rato inmune a la savia")
		jug.bind(wolf)
		_check(int(wolf.get_meta(&"sap_free_at", 0)) == free_at, "atarlo otra vez enseguida no alarga la atadura")
	for enemy in get_nodes_in_group("enemies"):
		if (enemy as Node3D).global_position.distance_to(hero.global_position) < 14.0:
			enemy.queue_free()
	boss.queue_free()
	await _frames(3)
	main.hud.boss_bar.hide_boss()
	hero.health.heal(hero.health.max_health)
	main.hud.dialogue.skip_all()
	await _frames(2)
	_check(main.music_here() != Sfx.MUSIC_BOSS, "sin jefe, vuelve la música del sitio")
	await _check_elites(main, hero)
	await _check_map_pin(main, hero)


## v0.78.0: tu marca en el mapa: se pone, se guarda, se quita tocándola y al llegar.
func _check_map_pin(main: Node, hero: Player) -> void:
	var story := hero.progression.story
	var key := MapPin.key_here(main)
	var map: WorldMap = main.hud.open_map()
	await process_frame
	var spot := hero.global_position + Vector3(20, 0, 0)
	var pin := map.place_pin(spot) if map else null
	_check(pin != null and story.flag(key, null) is Array and MapPin.current(self) == pin, "tocar el mapa pone tu marca y se guarda (%s)" % key)
	var back := map.map_to_world(map.world_to_map(spot))
	_check(back.distance_to(spot) < 0.05, "el toque en el mapa cae en su sitio del mundo")
	_check(map.place_pin(spot + Vector3(1, 0, 0)) == null and story.flag(key, null) == null, "tocarla otra vez la quita")
	map.place_pin(spot)
	map.close()
	await _frames(2)
	_check(MapPin.current(self) != null and MapPin.current(self).is_visible_in_tree(), "la marca se ve en el minimapa")
	hero.global_position = spot + Vector3(0.5, 0, 0)
	await _frames(3)
	await process_frame
	_check(MapPin.current(self) == null and story.flag(key, null) == null, "al llegar, la marca se quita sola")


## v0.77.0: élites con rasgo.
func _check_elites(main: Node, hero: Player) -> void:
	var spawner := main.spawner as EnemySpawner
	var made := {}
	for affix: StringName in EliteAffix.AFFIXES:
		var scene: PackedScene = spawner.camp_scenes.get(&"slime")
		var elite_enemy := scene.instantiate() as Enemy
		elite_enemy.data = EliteAffix.make_data(elite_enemy.data, affix)
		spawner.add_extra(elite_enemy, hero.global_position + Vector3(4.0 + made.size() * 2.0, 0, 6.0))
		made[affix] = elite_enemy
	await _frames(3)
	var armored := made[EliteAffix.ARMORED] as Enemy
	_check(armored.elite != null and armored.elite.shield_up and armored.data.rank == EnemyData.Rank.ELITE, "un élite lleva su rasgo y es subjefe")
	var before := armored.health.current
	armored.take_hit(10, hero.global_position, 0.0, false)
	_check(armored.health.current == before and not armored.elite.shield_up, "el escudo del Acorazado se come un golpe entero")
	armored.take_hit(10, hero.global_position, 0.0, false)
	_check(armored.health.current < before, "y el siguiente ya entra")
	hero.health.heal(hero.health.max_health)
	var venom := made[EliteAffix.VENOM] as Enemy
	_clear_iframes(hero)
	venom.elite.drop_pool(hero.global_position)
	var hero_before := hero.health.current
	for i in 60:
		if hero.health.current < hero_before:
			break
		await process_frame
	_check(hero.health.current < hero_before, "pisar el charco del Venenoso hace daño")
	var vampire := made[EliteAffix.VAMPIRIC] as Enemy
	vampire.take_hit(30, hero.global_position, 0.0, false)
	var hurt := vampire.health.current
	# El arma del héroe puede bloquear el golpe al azar: se repite hasta que uno entra.
	for _try in 8:
		_clear_iframes(hero)
		if hero.receive_hit(20, vampire.global_position, 0.0):
			break
	_check(vampire.health.current > hurt, "el Vampírico se cura al pegarte (%d → %d)" % [hurt, vampire.health.current])
	var splitter := made[EliteAffix.SPLITTER] as Enemy
	var count_before := get_nodes_in_group("enemies").size()
	splitter.take_hit(999999, hero.global_position, 0.0, false)
	await _frames(3)
	_check(get_nodes_in_group("enemies").size() == count_before + 1, "el Divisor se parte en dos al caer")
	for enemy in get_nodes_in_group("enemies"):
		if (enemy as Node3D).global_position.distance_to(hero.global_position) < 20.0:
			enemy.queue_free()
	await _frames(3)
	hero.health.heal(hero.health.max_health)
	main.hud.dialogue.skip_all()


## v0.62.1: el héroe cruza andando el puente, los dos vados y el tronco (en la v0.61.0
## la colisión del río tapaba el puente y el tronco). Al acabar vuelve donde estaba.
func _check_river_crossings(main: Node, forest: ForestBuilder, player: Player) -> void:
	var home := player.global_position
	# v0.75.0: aquí se prueba andar; la emboscada del puente (RegionEncounters) se da por
	# vista para que los lobos no corten el paso (el mecanismo se prueba con el sello).
	(main.region as RegionDirector).story.set_flag(RegionEncounters.flag_key(&"bridge_ambush"), true)
	var spots := {"el puente": ForestLayout.BRIDGES[0], "el vado del centro": ForestLayout.FORDS[0], "el vado de la cascada": ForestLayout.FORDS[1]}
	var log_gate: ShortcutGate = forest.shortcuts[&"sc_log"]
	var log_was_open := log_gate.is_open
	var log_basis: Basis = log_gate._visual.basis
	log_gate.open(false)
	spots["el tronco"] = ForestLayout.SHORTCUTS[&"sc_log"]["cross"]
	for label: String in spots:
		var spot: Vector2 = spots[label]
		var across := ForestLayout.river_direction(spot).orthogonal()
		var start := spot - across * 6.5
		var goal := spot + across * 6.5
		player.global_position = Vector3(start.x, 0.0, start.y)
		player.velocity = Vector3.ZERO
		await _frames(20)
		var reached := await _walk_to(main, player, Vector3(goal.x, 0.0, goal.y), 6.0)
		if label.begins_with("el vado"):
			# v1.0: por las piedras del vado se va en seco (antes salpicaba como si se pisara
			# el agua); al bajarse de ellas, al agua, sí hay ondas.
			_check(WaterFX.live_ripples() == 0, "al cruzar %s por las piedras no se pisa agua" % label)
			var beside := spot + ForestLayout.river_direction(spot) * (ForestLayout.FORD_STONES_HALF + 0.3)
			player.global_position = Vector3(beside.x, 0.0, beside.y)
			await _frames(3)
			_check(WaterFX.live_ripples() > 0, "junto a las piedras de %s el agua hace ondas" % label)
			player.global_position = Vector3(goal.x, 0.0, goal.y)
			await _frames(2)
		_check(reached, "se cruza el río por %s (llega a %.1f m)" % [label, Vector2(player.global_position.x, player.global_position.z).distance_to(goal)])
	if not log_was_open:
		# Se deja como estaba: el tronco en pie y cerrando el paso.
		log_gate.is_open = false
		log_gate.interactable.enabled = true
		log_gate.interactable.visible = true
		log_gate._collision.set_deferred(&"disabled", false)
		log_gate._visual.basis = log_basis
	player.global_position = home
	await _frames(10)


## Empuja el joystick hacia `goal` hasta llegar (≤ 0,8 m) o agotar `seconds`.
func _walk_to(main: Node, player: Player, goal: Vector3, seconds: float) -> bool:
	var camera := main.get_viewport().get_camera_3d()
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0 / maxf(Engine.time_scale, 0.01))
	var reached := false
	while Time.get_ticks_msec() < deadline:
		main.hud.dialogue.skip_all()
		var to := goal - player.global_position
		to.y = 0.0
		if to.length() < 0.8:
			reached = true
			break
		var dir := to.normalized()
		var right := Vector3(camera.global_basis.x.x, 0, camera.global_basis.x.z).normalized()
		var forward := Vector3(-camera.global_basis.z.x, 0, -camera.global_basis.z.z).normalized()
		var x := dir.dot(right)
		var y := -dir.dot(forward)
		Input.action_press(InputSetup.MOVE_RIGHT, maxf(x, 0.0))
		Input.action_press(InputSetup.MOVE_LEFT, maxf(-x, 0.0))
		Input.action_press(InputSetup.MOVE_DOWN, maxf(y, 0.0))
		Input.action_press(InputSetup.MOVE_UP, maxf(-y, 0.0))
		await physics_frame
	for action: StringName in [InputSetup.MOVE_RIGHT, InputSetup.MOVE_LEFT, InputSetup.MOVE_DOWN, InputSetup.MOVE_UP]:
		Input.action_release(action)
	return reached


## Un enemigo vivo que no sea un muñeco (o null).
func _real_enemy() -> Enemy:
	for node in get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy and enemy.is_alive() and enemy.data.id != &"training_dummy" and not enemy.is_queued_for_deletion():
			return enemy
	return null


## Región 1: la historia secundaria abre el templo; tres pisos con sus puzzles, el Rey
## Limo (llave), el Ciervo de Ceniza y el Cristal de Vida, que vuelve a Rama.
func _check_temple() -> void:
	var main := current_scene
	var story: StoryProgress = main.story
	var region := main.region as RegionDirector
	if region == null:
		_check(false, "se vuelve de la cueva al bosque")
		return
	# Subjefe del bosque (v0.51.0): con los focos quemados, la Raíz brota en su guarida.
	for quest_id in ["r1_figs_call", "r1_seeds", "r1_vermin"]:
		story.profile.story["active"].erase(quest_id)
		story.profile.story["done"][quest_id] = true
	story.profile.story["active"]["r1_corruption"] = {"step": 1, "count": 0}
	var walker := main.get_node("Player") as Player
	walker.global_position = RegionOne.ROOT_LAIR + Vector3(6.0, 0, 4.0)
	await _frames(4)
	var root_boss := main.get("boss") as Enemy
	_check(root_boss != null and root_boss.data.id == &"withered_root" and root_boss.global_position.distance_to(RegionOne.ROOT_LAIR) < 1.5, "la Raíz Apagada brota en su guarida del bosque")
	_check(main.hud.boss_bar.visible, "la Raíz ocupa la barra de jefe")
	if root_boss:
		root_boss.health.invulnerable = false
		root_boss.health.take_damage(99999)
	await _frames(30)
	main.hud.dialogue.skip_all()
	_check(story.flag("r1_root_down", false) and story.step_of(story.catalog.find(&"r1_corruption")) == 2, "vencerla deja la tercera higuera lista para despertar")
	for quest_id in ["r1_figs_call", "r1_seeds", "r1_vermin", "r1_corruption"]:
		story.profile.story["active"].erase(quest_id)
		story.profile.story["done"][quest_id] = true
	story.start_available()
	story.notify(QuestObjective.Type.TALK, &"rama")
	main.hud.dialogue.skip_all()
	await _frames(2)
	main.hud.dialogue.skip_all()
	# v0.73.0: las pistas ya no abren el templo; falta el sello de raíces (mapa de Sefi y
	# tres llamas de los guardianes).
	var seal_forest := main.arena as ForestBuilder
	_check(story.is_done(&"r1_clues") and not story.is_active(&"r1_temple") and not seal_forest.temple_door.lit, "las pistas solas no abren el templo")
	story.profile.story["active"].erase("r1_sefi")
	story.profile.story["done"]["r1_sefi"] = true
	story.start_available()
	main.hud.dialogue.skip_all()
	var seal_region := main.region as RegionDirector
	seal_region.refresh()
	await _frames(2)
	_check(story.is_active(&"r1_seal"), "con el mapa de Sefi empieza «El sello de raíces»")
	var seal_hero := main.get_node("Player") as Player
	# v0.75.0: vecinos de la aldea con frases según el avance, y encuentros hechos a mano.
	_check(seal_forest.villagers.size() == 3, "en la aldea viven tres vecinos más")
	var tilo_spot := seal_forest.villagers[&"tilo"] as Interactable
	seal_hero.global_position = tilo_spot.global_position + Vector3(0.6, 0, 0.6)
	tilo_spot.interact(seal_hero)
	await _frames(2)
	_check(main.hud.dialogue.is_busy() and main.hud.dialogue.current_text().length() > 10, "Tilo habla al acercarse")
	main.hud.dialogue.skip_all()
	var before_shadows := get_nodes_in_group("enemies").size()
	seal_hero.global_position = RegionEncounters.LIST[&"seal_shadows"]["at"]
	# El director mira los encuentros cada cierto tiempo: se espera a que salte (hasta 2 s).
	for i in 120:
		await process_frame
		if story.flag(RegionEncounters.flag_key(&"seal_shadows"), false):
			break
	await _frames(10)
	# Los que hay alrededor (no la cuenta total: otros enemigos entran y salen a la vez).
	var shadows := get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return (e as Node3D).global_position.distance_to(seal_hero.global_position) < 9.0).size()
	_check(story.flag(RegionEncounters.flag_key(&"seal_shadows"), false) and shadows >= 3, "con el sello en marcha, la penumbra sale delante del templo (%d cerca · %d antes en todo el bosque)" % [shadows, before_shadows])
	for enemy in get_nodes_in_group("enemies"):
		if (enemy as Node3D).global_position.distance_to(RegionEncounters.LIST[&"seal_shadows"]["at"]) < 12.0:
			enemy.queue_free()
	await _frames(2)
	# v1.0: la de la cascada está dentro de la gruta (se prueba al entrar en ella).
	seal_region.state.light_flame(&"flame_falls")
	story.notify(QuestObjective.Type.REACH, &"guardian_flame")
	main.hud.dialogue.skip_all()
	for flame_id: StringName in [&"flame_ridge"]:
		var flame := seal_forest.get_node_or_null("GuardianFlame_%s" % flame_id) as GuardianFlame
		_check(flame != null and flame.interactable.enabled, "la llama %s está en el bosque y se puede encender" % flame_id)
		if flame:
			seal_hero.global_position = flame.interactable.global_position + Vector3(0.5, 0, 0.5)
			flame.interactable.interact(seal_hero)
		await _frames(2)
		main.hud.dialogue.skip_all()
	_check(seal_region.state.flames_lit() == 2, "dos llamas encendidas (la del bosque y la de la gruta)")
	seal_region.state.light_flame(&"flame_cave")
	story.notify(QuestObjective.Type.REACH, &"guardian_flame")
	main.hud.dialogue.skip_all()
	seal_region.refresh()
	await _frames(2)
	_check(seal_forest.seal_interactable.enabled, "con las tres llamas, el sello de la puerta se puede abrir")
	seal_hero.global_position = seal_forest.seal_interactable.global_position + Vector3(0.5, 0, 0.5)
	seal_forest.seal_interactable.interact(seal_hero)
	await _frames(4)
	main.hud.dialogue.skip_all()
	await _frames(2)
	main.hud.dialogue.skip_all()
	_check(story.is_done(&"r1_seal") and story.is_active(&"r1_temple") and seal_forest.temple_door.lit, "el sello de raíces abre el templo")
	var door := (main.arena as ForestBuilder).temple_door
	(main.get_node("Player") as Player).global_position = door.global_position + Vector3(1.0, 0, 1.0)
	var temple := await _travel_temple(main, func() -> void: door.interactable.interact(main.get_node("Player")))
	if temple == null:
		return
	var quest := story.catalog.find(&"r1_temple")
	_check(story.step_of(quest) == 1, "entrar en el templo cuenta para la misión")
	# v0.74.0: templo tipo Zelda: bolsa de llaves en pantalla, minimapa del templo y pista de
	# Lumo si te atascas.
	_check(temple.hud.dungeon_pouch.visible and not temple.hud.dungeon_pouch.has_item(&"map"), "en el templo sale la bolsa (llaves, mapa y brújula), aún vacía")
	var hint_rooms := (temple.region as RegionDirector).temple_rooms
	hint_rooms.stuck_time = TempleHints.STUCK_TIME - 0.05
	await _frames(10)
	_check(temple.hud.dialogue.is_busy() and temple.hud.dialogue.current_text().length() > 10, "tras un rato sin avanzar, Lumo da una pista")
	temple.hud.dialogue.skip_all()
	# Piso 1: antorchas.
	var builder := temple.arena as TempleBuilder
	var player := temple.get_node("Player") as Player
	# v0.55.0, mazmorra: candado, sala de reto, cofre de llave.
	var rooms := temple.region.temple_rooms as TempleRooms
	var lock := builder.doors[&"t1_g_t"] as TempleDoor
	_check(builder.doors.size() == TempleLayout.doors_of(1).size() and rooms.room == Vector2i(2, 2), "piso 1: nueve salas con sus puertas; se llega al vestíbulo")
	player.global_position = lock.global_position + Vector3(1.2, 0, 0)
	lock.interactable.interact(player)
	_check(not lock.is_open, "sin llave el candado no se abre")
	player.global_position = TempleLayout.center(Vector2i(1, 2)) + Vector3(2.0, 0, 2.0)
	await _frames(8)
	_check(rooms.challenge == &"t1_guard" and lock.barred, "la sala de los guardianes se cierra con barrotes al entrar")
	for k in 60:
		for enemy: Enemy in rooms.alive:
			if is_instance_valid(enemy) and enemy.is_alive():
				_unguard(enemy)
				enemy.take_hit(999999, enemy.global_position + Vector3(1, 0, 0), 0.0, false)
		await _frames(4)
		if rooms.challenge == &"":
			break
	_check(temple.region.state.challenge_done(&"t1_guard") and not lock.barred and temple.region._chests.has(&"t_key1a"), "vencidas las oleadas se abren los barrotes y aparece el cofre de la llave")
	if temple.region._chests.has(&"t_key1a"):
		temple.region._on_chest(temple.region._chests[&"t_key1a"], LootRoll.Drop.new())
	player.global_position = lock.global_position + Vector3(0, 0, 1.2)
	lock.interactable.interact(player)
	await _frames(2)
	_check(lock.is_open and temple.region.state.small_keys() == 0 and story.flag("r1_tdoor_t1_g_t", false), "con la llave pequeña el candado se abre y se guarda")
	_check(temple.region.state.is_room_seen(1, Vector2i(1, 2)) and builder.map_state["seen"].has(Vector2i(1, 2)), "el mapa apunta las salas pisadas")
	player.global_position = RegionOne.TORCHES[0] + Vector3(1.0, 0, 1.0)
	builder.torches[0].interacted.emit(player)
	_check(not temple.region.torch_puzzle.is_lit(0), "el orden equivocado apaga las antorchas")
	builder.torches[0].interacted.emit(player)
	var hint_events: Array = PlaytestLog.current.data["events"].filter(func(entry: Dictionary) -> bool: return entry["kind"] == "pista") if PlaytestLog.current else []
	_check(temple.region.hints.tries(&"torches") == 2 and not hint_events.is_empty(), "al segundo fallo de antorchas, Lumo da una pista")
	temple.hud.dialogue.skip_all()
	for i in RegionPuzzles.TorchPuzzle.new().ORDER:
		builder.torches[i].interacted.emit(player)
	await _frames(2)
	temple.hud.dialogue.skip_all()
	_check(builder.seal_open and story.step_of(quest) == 2 and builder.stairs_up.enabled, "el orden del mural abre la sala y la escalera")
	# Piso 2: bloques, Rey Limo y llave.
	temple = await _travel_temple(temple, func() -> void: builder.stairs_up.interact(temple.get_node("Player")), func() -> void: temple.get_node("Player").global_position = RegionOne.TEMPLE_STAIRS + Vector3(1.6, 0, 1.6))
	if temple == null:
		return
	builder = temple.arena as TempleBuilder
	player = temple.get_node("Player") as Player
	_check(builder.temple_floor == 2 and not builder.stairs_up.enabled, "piso 2: la escalera espera la llave")
	_check_fight_rooms_clear(builder)
	_check_door_jambs(builder)
	var blocks := temple.region.block_puzzle as RegionPuzzles.BlockPuzzle
	_check(not blocks.push(2, Vector2i.UP, false), "el bloque pesado no se mueve andando")
	# v0.76.1: la palanca deshace el último empujón; sin empujones no hace nada.
	_check(not builder.reset_lever.enabled, "sin empujones, la palanca no se puede usar")
	blocks.push(0, Vector2i.UP, false)
	temple.region._after_push()
	_check(builder.reset_lever.enabled, "tras un empujón, la palanca se puede usar")
	temple.region._on_block_reset(player)
	_check(blocks.blocks[0] == Vector2i(1, 3) and not builder.reset_lever.enabled, "la palanca deshace el último empujón")
	for move: Array in RegionPuzzles.BlockPuzzle.SOLUTION:
		blocks.push(move[0], move[1], blocks.heavy[move[0]])
		temple.region._after_push()
	await _frames(20)
	temple.hud.dialogue.skip_all()
	_check(temple.region._plates_shown == 4, "cada placa pisada se cuenta (%d/4)" % temple.region._plates_shown)
	_check(builder.seal_open and story.step_of(quest) == 3, "cuatro bloques en las placas abren la sala del Rey")
	player.global_position = RegionOne.KING_HALL + Vector3(2.0, 0, 2.0)
	await _frames(5)
	_check(temple.boss != null and temple.boss.data.id == &"slime_king", "el Rey Limo despierta al entrar en su sala")
	_check((builder.doors[&"t2_a_k"] as TempleDoor).barred, "la sala del Rey se cierra mientras dura la pelea")
	if temple.boss:
		_unguard(temple.boss)
		temple.boss.take_hit(999999, temple.boss.global_position + Vector3(1, 0, 0), 0.0, false)
	await _frames(10)
	temple.hud.dialogue.skip_all()
	_check(temple.region.state.has_key() and builder.stairs_up.enabled and temple.region._chests.has(&"e_king"), "el Rey suelta la llave: escalera abierta y cofre épico")
	_check(not (builder.doors[&"t2_a_k"] as TempleDoor).barred, "vencido el Rey, los barrotes bajan")
	# v0.56.0: el Cántaro de savia.
	var jug := temple.region.sap_jug as SapJug
	_check(builder.jug_stand.visible and builder.jug_pickup.enabled and not jug.button.visible, "el Rey deja el Cántaro de savia en su pedestal")
	player.global_position = TempleBuilder.JUG_STAND + Vector3(1.4, 0, 0.6)
	builder.jug_pickup.interact(player)
	await _frames(3)
	temple.hud.dialogue.skip_all()
	_check(temple.region.state.has_jug() and jug.button.visible and not builder.jug_stand.visible, "se coge el cántaro: aparece su botón")
	var echoes_bed := builder.seedbeds[&"sd_echoes"] as Seedbed
	player.global_position = echoes_bed.global_position + Vector3(1.2, 0, 0)
	player.facing = Vector3(-1, 0, 0)
	jug.use()
	await _frames(70)
	var ledge := builder.doors[&"t2_b_e"] as TempleDoor
	_check(echoes_bed.grown and ledge.is_open and ledge.climb != null and story.flag("r1_sd_echoes", false), "la savia riega el semillero y crece la raíz del muro")
	temple.region.climb_root(ledge)
	for i in 240:
		await _frames(1)
		if not temple.region.is_climbing():
			break
	_check(TempleLayout.cell_at(player.global_position) == Vector2i(0, 2), "por la raíz se trepa a la sala de los ecos")
	# v0.57.0: el sumidero del tesoro vacía la poza del piso 1.
	player.global_position = builder.drain_plug.global_position
	builder.drain_plug.interact(player)
	await _frames(3)
	_check(temple.region.state.is_drained() and not builder.drain_plug.enabled, "se quita el tapón del sumidero")
	# Piso 3: luz, Ciervo y cristal.
	temple = await _travel_temple(temple, func() -> void: builder.stairs_up.interact(temple.get_node("Player")), func() -> void: temple.get_node("Player").global_position = RegionOne.TEMPLE_STAIRS + Vector3(1.6, 0, 1.6))
	if temple == null:
		return
	builder = temple.arena as TempleBuilder
	player = temple.get_node("Player") as Player
	jug = temple.region.sap_jug as SapJug
	_check_fight_rooms_clear(builder)
	_check_door_jambs(builder)
	var boulder := builder.doors[&"t3_c_l"] as TempleDoor
	_check(not boulder.is_open and not temple.region.state.is_temple_door_open(&"t3_c_l"), "piso 3: una roca tapa el camino")
	# v0.73.0: los de salas aún sin ver duermen fuera del grupo «enemies»: se buscan todos.
	var armored: Enemy = null
	for node in temple.find_children("*", "CharacterBody3D", true, false):
		if node is Enemy and (node as Enemy).data.id == &"armored_beetle":
			armored = node
	_check(armored != null and armored.armor_active(), "los escarabajos del piso 3 llevan coraza")
	_check(armored != null and armored.dormant and not armored.visible, "y duermen mientras su sala no se ve")
	if armored:
		player.global_position = armored.global_position + Vector3(2.0, 0, 0)
		player.facing = Vector3(-1, 0, 0)
		# Al entrar en su sala se ve y despierta (v0.73.0).
		await _frames(3)
		_check(not armored.dormant and armored.visible, "al entrar en su sala, el escarabajo despierta")
		jug._cooldown = 0.0
		jug.use()
		await _frames(3)
		_check(not armored.armor_active() and armored.find_children("*", "RootBind", false, false).size() == 1, "la savia ata al escarabajo y le rompe la coraza")
	var boulder_bed := builder.seedbeds[&"sd_boulder"] as Seedbed
	player.global_position = boulder_bed.global_position + Vector3(0, 0, 1.0)
	player.facing = Vector3(0, 0, -1)
	jug._cooldown = 0.0
	jug.use()
	await _frames(90)
	_check(boulder.is_open and temple.region.state.is_temple_door_open(&"t3_c_l"), "la raíz aparta la roca")
	# v0.57.0: sin el tragaluz, los espejos no llevan luz.
	for i in builder.discs.size():
		builder.discs[i].interacted.emit(player)
	await _frames(2)
	temple.hud.dialogue.skip_all()
	_check(temple.region.beam_puzzle.is_solved() and not builder.seal_open and not builder.skylight_open, "con el tragaluz cerrado la luz no llega")
	player.global_position = builder.skylight_crank.global_position
	builder.skylight_crank.interact(player)
	await _frames(3)
	temple.hud.dialogue.skip_all()
	_check(temple.region.beam_puzzle.is_solved() and builder.seal_open and story.step_of(quest) == 5, "la luz llega al receptor y abre la sala del corazón")
	_check(story.flag("r1_puzzle_beam", false) and GemRewards.has_claimed(player.progression, &"r1_temple_puzzles"), "tres enigmas: logro")
	player.global_position = RegionOne.HEART_ROOM + Vector3(3.0, 0, 3.0)
	await _frames(5)
	var stag: Enemy = temple.boss
	_check(stag != null and stag.data.id == &"ash_stag", "el Ciervo de Ceniza despierta en el corazón")
	if stag:
		var stag_brain := stag.brain as StagAI
		await _frames(int(stag_brain.awaken_time * 60) + 10)
		stag_brain.state = StagAI.State.CHASE
		stag_brain._raise_guard()
		temple.hud.dialogue.skip_all()
		_check(stag.armor_active() and stag_brain.ember_guard, "el Ciervo se cubre de brasas")
		player.global_position = stag.global_position + Vector3(2.5, 0, 0)
		player.facing = Vector3(-1, 0, 0)
		jug._cooldown = 0.0
		jug.use()
		await _frames(4)
		_check(not stag.armor_active() and not stag_brain.ember_guard and stag_brain.state == StagAI.State.STUNNED, "la savia apaga las brasas y lo deja aturdido")
	if stag:
		_unguard(stag)
		stag.take_hit(999999, stag.global_position + Vector3(1, 0, 0), 0.0, false)
	await _frames(10)
	temple.hud.dialogue.skip_all()
	_check(builder.crystal.enabled and temple.region._chests.has(&"l_stag"), "vencido el Ciervo: el cristal y el cofre legendario")
	var stag_weapon := false
	for item in player.progression.inventory.bag:
		stag_weapon = stag_weapon or (item.weapon != null and item.weapon.advanced and item.weapon.region == WorldRegions.FOREST)
	_check(stag_weapon and BossRewards.wins(player.progression, &"ash_stag") == 1, "el Ciervo da el arma avanzada del Bosque")
	var stag_helm := player.progression.inventory.bag.filter(func(item: GearItem) -> bool: return GearForge.advanced_set(item) != null and item.slot() == GearSlot.Slot.HEAD)
	_check(stag_helm.size() == 1 and SetRewards.has_claimed(player.progression, &"ash_stag"), "y el casco de su conjunto avanzado (%s)" % (stag_helm[0].display_name() if not stag_helm.is_empty() else "ninguno"))
	_check(WeeklyBoss.is_unlocked(player.progression, WorldRegions.FOREST), "vencido el Ciervo se abre el Draco semanal")
	player.global_position = RegionOne.ALTAR + Vector3(1.8, 0, 1.8)
	var temple_id := temple.get_instance_id()
	builder.crystal.interact(player)
	temple.hud.dialogue.skip_all()
	_check(story.is_done(&"r1_temple") and story.is_active(&"r1_heart"), "tomar el cristal completa el templo")
	var forest_main := await _wait_scene(func(node: Node) -> bool: return node.name == "Main" and node.get_instance_id() != temple_id, 600)
	_check(forest_main != null and forest_main.get("arena") is ForestBuilder, "con el cristal se vuelve a la aldea")
	if forest_main == null or not forest_main.get("arena") is ForestBuilder:
		return
	await _frames(100)
	forest_main.hud.dialogue.skip_all()
	var forest := forest_main.arena as ForestBuilder
	var hero := forest_main.get_node("Player") as Player
	_check(RegionOne.in_village(hero.global_position), "se aparece en la aldea")
	hero.global_position = RegionOne.RAMA + Vector3(0.6, 0, 1.8)
	await _frames(2)
	forest.rama.interact(hero)
	await _frames(2)
	forest_main.hud.dialogue.skip_all()
	_check(story.is_done(&"r1_heart") and forest.restored and story.is_unlocked(StoryFeatures.PORTALS), "Rama recibe el cristal: el bosque florece y se abren los portales")
	# v0.76.0: el cierre del capítulo: los vecinos se juntan con Rama, Noctra habla y sale
	# «Capítulo 1 completado» con el resumen.
	var chapter_screen: ChapterScreen = null
	for i in 900:
		forest_main.hud.dialogue.skip_all()
		for child in forest_main.hud.get_children():
			if child is ChapterScreen:
				chapter_screen = child
		if chapter_screen:
			break
		await process_frame
	_check(chapter_screen != null and ChapterFinale.seen(story), "al acabar el capítulo sale «Capítulo 1 completado»")
	if chapter_screen:
		var rows_grid := chapter_screen.find_child("Rows", true, false)
		_check(rows_grid != null and rows_grid.get_child_count() >= 8 and paused, "el resumen trae tiempo, nivel, bajas, cofres… y pausa el juego")
		chapter_screen.close()
		await _frames(2)
		_check(not paused, "«Continuar» vuelve al juego")
		# Van andando 2,5 s (la pantalla los pausa si se salta el diálogo de golpe).
		await create_timer(3.2).timeout
		var tilo_model := forest.villager_models[&"tilo"] as Node3D
		_check(Vector2(tilo_model.global_position.x, tilo_model.global_position.z).distance_to(Vector2(RegionOne.RAMA.x, RegionOne.RAMA.z)) < 6.0, "los vecinos se juntan con Rama")
	_check(forest_main.music_here() == Sfx.MUSIC_VILLAGE, "en la aldea suena su tema")
	await _check_diary_objective(forest_main, hero)
	await _check_boss_phase(forest_main, hero)
	# v0.59.0: el cántaro fuera del templo. El puente de raíces del recodo del río.
	var bend_bed: Seedbed = forest.sap_beds[&"sd_bend"]
	var bend_gate: TempleDoor = forest.sap_gates[&"sd_bend"]
	_check(not bend_gate.is_open and not forest.is_free(SapSpots.SPOTS[&"sd_bend"]["gate"], 0.3), "el recodo del río, cerrado sin raíz")
	hero.global_position = bend_bed.global_position + Vector3(-1.4, 0, 0)
	hero.facing = Vector3(1, 0, 0)
	var forest_jug := forest_main.region.sap_jug as SapJug
	forest_jug._cooldown = 0.0
	forest_jug.use()
	await _frames(3)
	forest_main.hud.dialogue.skip_all()
	_check(bend_gate.is_open and story.flag("r1_sd_bend", false) and forest.is_free(SapSpots.SPOTS[&"sd_bend"]["gate"] + Vector3(0, 0, 0.6), 0.3), "el cántaro tiende un puente de raíces sobre el río")
	# v1.0: lo alto de la cascada. El semillero tumba el árbol seco del borde y su tronco
	# cruza el barranco hasta la Peña del Alba; se pasa andando por encima.
	var falls_bed: Seedbed = forest.sap_beds[&"sd_falls"]
	var falls_tree: TempleDoor = forest.sap_gates[&"sd_falls"]
	var gap := Vector3((ForestLayout.FALLS_TOP.end.x + ForestLayout.DAWN_ROCK.position.x) * 0.5, 0, ForestLayout.DAWN_BRIDGE_Z)
	_check(not falls_tree.is_open and Ground.height_at(gap) == 0.0 and absf(falls_bed.global_position.y - ForestLayout.FALLS_TOP_HEIGHT) < 0.05, "lo alto de la cascada: el semillero arriba y el árbol seco de pie, sin puente")
	hero.global_position = falls_bed.global_position + Vector3(-1.4, 0, 0)
	hero.facing = Vector3(1, 0, 0)
	forest_jug._cooldown = 0.0
	forest_jug.use()
	for i in 300:
		if Ground.height_at(gap) > 0.0:
			break
		await process_frame
	forest_main.hud.dialogue.skip_all()
	_check(falls_tree.is_open and story.flag("r1_sd_falls", false) and is_equal_approx(Ground.height_at(gap), ForestLayout.FALLS_TOP_HEIGHT), "el cántaro tumba el árbol seco: su tronco cruza el barranco hasta la Peña del Alba")
	hero.global_position = Vector3(ForestLayout.FALLS_TOP.end.x - 1.2, ForestLayout.FALLS_TOP_HEIGHT, ForestLayout.DAWN_BRIDGE_Z)
	await _frames(2)
	var peak := Vector3(ForestLayout.DAWN_ROCK.position.x + 1.6, 0, ForestLayout.DAWN_BRIDGE_Z)
	var crossed := await _walk_to(forest_main, hero, peak, 6.0)
	_check(crossed and hero.global_position.y > ForestLayout.FALLS_TOP_HEIGHT - 0.2, "por el tronco se llega andando a la Peña (y %.2f)" % hero.global_position.y)
	# v0.60.0: el canal del molino, un mirador de Sefi y la Prueba de la Penumbra.
	var side := forest_main.region.side_quests as SideQuests
	var region_state := forest_main.region.state as RegionState
	# (Antes, la prueba de la Plaza dio todas las misiones por hechas: éstas se reabren.)
	for quest_id in ["r1_canal", "r1_lookouts", "r1_dusk"]:
		story.profile.story["done"].erase(quest_id)
	story.start(&"r1_canal")
	_check(story.is_active(&"r1_canal") and region_state.is_solved(&"sluice"), "Rama ofrece el canal del molino (con el molino girando) [activa %s · hecha %s · molino %s · puede %s]" % [story.is_active(&"r1_canal"), story.is_done(&"r1_canal"), region_state.is_solved(&"sluice"), story.can_start(story.catalog.find(&"r1_canal"))])
	side._on_lever(1)
	_check(region_state.canal_open() == 0, "sin agua arriba, la compuerta no se abre")
	for i in RegionState.CANAL_GATES:
		side._on_lever(i)
		await _frames(2)
		forest_main.hud.dialogue.skip_all()
	var pool_gate: TempleDoor = forest.sap_gates[&"sd_canal"]
	_check(pool_gate.is_open and forest.is_free(SapSpots.SPOTS[&"sd_canal"]["gate"], 0.3) and forest_main.region._chests.has(&"e_canal"), "en orden, el agua sube la reja de la alberca")
	hero.global_position = SideQuests.LOOKOUTS[&"withered"][1] + Vector3(0.5, 0, 0.5)
	for i in 300:
		if region_state.is_lookout_found(&"withered"):
			break
		await process_frame
	await _frames(3)
	forest_main.hud.dialogue.skip_all()
	var lookouts := story.catalog.find(&"r1_lookouts")
	_check(story.is_active(&"r1_lookouts") and story.step_of(lookouts) == 0 and story.count_of(lookouts) >= 1, "el primer mirador empieza la misión de Sefi y cuenta (%s)" % story.count_of(lookouts) if story.is_active(&"r1_lookouts") else "el primer mirador empieza la misión de Sefi (no empezó)")
	_check(region_state.is_lookout_found(&"withered") and forest_main.region._chests.has(&"c_look_withered"), "al llegar a un mirador aparece su cofre [hallado %s · cofre %s · héroe %s · escena %s]" % [region_state.is_lookout_found(&"withered"), forest_main.region._chests.has(&"c_look_withered"), hero.global_position, forest_main.get_tree().current_scene == forest_main])
	hero.global_position = SideQuests.DUSK_CENTER + Vector3(2.4, 0, 2.4)
	for i in 300:
		if story.is_active(&"r1_dusk") and story.step_of(story.catalog.find(&"r1_dusk")) == 1:
			break
		await process_frame
		forest_main.hud.dialogue.skip_all()
	forest_main.hud.dialogue.skip_all()
	_check(story.is_active(&"r1_dusk") and story.step_of(story.catalog.find(&"r1_dusk")) == 1, "Lumo propone la Prueba de la Penumbra al acabar la región, y se llega al círculo")
	hero.progression.profile.level = 9
	side._on_dusk_stone()
	await _frames(2)
	forest_main.hud.dialogue.skip_all()
	_check(not side.running, "con nivel 9 la piedra no deja empezar")
	hero.progression.profile.level = 11
	side._on_dusk_stone()
	await _frames(int(SideQuests.WAVE_PAUSE * 60) + 10)
	forest_main.hud.dialogue.skip_all()
	_check(side.running and side.built.dusk_door.barred and side.alive.size() == (SideQuests.DUSK_WAVES[0] as Array).size(), "la Prueba cierra el círculo y saca su primera oleada [corre %s · barrotes %s · vivos %d · ola %d · muerto %s]" % [side.running, side.built.dusk_door.barred, side.alive.size(), side.wave, hero.health.is_dead])
	_check(not side.alive.is_empty() and side.alive[0].data.rank == EnemyData.Rank.ELITE, "con su jefe de grupo")
	for enemy in side.alive:
		enemy.queue_free()
	side.alive.clear()
	side.wave = SideQuests.DUSK_WAVES.size() - 1
	await _frames(int(SideQuests.WAVE_PAUSE * 60) + 10)
	forest_main.hud.dialogue.skip_all()
	_check(not side.running and region_state.challenge_done(SideQuests.DUSK_CHALLENGE) and not side.built.dusk_door.barred, "superadas las oleadas, se abren los barrotes")
	_check(GemRewards.has_claimed(hero.progression, &"r1_dusk_trial") and forest_main.region._chests.has(&"e_dusk") and story.is_done(&"r1_dusk"), "la Prueba da su título y su cofre épico, y acaba la misión")
	# v0.82.0: la Hondonada del Draco y el jefe semanal.
	var lair_back := await _check_lair(forest_main, story)
	if lair_back == null:
		return
	forest_main = lair_back
	forest = forest_main.arena as ForestBuilder
	hero = forest_main.get_node("Player") as Player
	# La sima de la cámara honda baja a las Raíces hondas.
	var cave_main := await _travel_region(forest_main, func() -> void: forest.cave_door.interactable.interacted.emit(hero), CaveBuilder)
	if cave_main == null:
		return
	var cave := cave_main.arena as CaveBuilder
	var caver := cave_main.get_node("Player") as Player
	_check(cave.cave_floor == 0 and cave.sap_gates.has(&"sd_sink"), "la cueva tiene su sima con semillero")
	cave_main.region.sap_jug.water(cave.sap_beds[&"sd_sink"])
	await _frames(3)
	cave_main.hud.dialogue.skip_all()
	var shaft: TempleDoor = cave.sap_gates[&"sd_sink"]
	_check(shaft.is_open and shaft.climb != null, "regada, una raíz baja por la sima")
	caver.global_position = shaft.global_position + Vector3(1.5, 0, 1.5)
	var depths_main := await _travel_region(cave_main, func() -> void: shaft.climb.interacted.emit(caver), CaveBuilder)
	if depths_main == null:
		return
	var depths := depths_main.arena as CaveBuilder
	var delver := depths_main.get_node("Player") as Player
	_check(depths.cave_floor == 1 and depths_main.region.depths != null, "se baja a las Raíces hondas")
	_check(RegionOne.CAVE_DEPTHS_A.has_point(Vector2(delver.global_position.x, delver.global_position.z)), "se llega junto a la raíz para subir")
	depths_main.region.sap_jug.water(depths.sap_beds[&"sd_deep_pit"])
	await _frames(3)
	depths_main.hud.dialogue.skip_all()
	_check((depths.sap_gates[&"sd_deep_pit"] as TempleDoor).is_open, "el primer semillero tiende el puente sobre la sima")
	delver.global_position = CaveDepths.HALL + Vector3(2.0, 0, 3.0)
	await _frames(20)
	depths_main.hud.dialogue.skip_all()
	_check(depths_main.region.depths.running and (depths.sap_gates[&"sd_deep_pit"] as TempleDoor).barred, "la sala de las raíces es una sala de reto: barrotes en el puente")
	for node in depths_main.get_tree().get_nodes_in_group(&"enemies"):
		(node as Enemy).queue_free()
	depths_main.region.depths._win()
	await _frames(3)
	depths_main.hud.dialogue.skip_all()
	_check(depths_main.region._chests.has(&"r_depths") and not (depths.sap_gates[&"sd_deep_pit"] as TempleDoor).barred, "reto ganado: cofre y barrotes abajo")
	depths_main.region.sap_jug.water(depths.sap_beds[&"sd_deep_root"])
	await _frames(3)
	depths_main.hud.dialogue.skip_all()
	_check((depths.sap_gates[&"sd_deep_root"] as TempleDoor).is_open, "el segundo semillero levanta la reja del corazón (dos pasos)")
	var bloom_id := depths_main.get_instance_id()
	depths_main.travel(StoryProgress.PLAZA)
	await _wait_scene(func(node: Node) -> bool: return node.name == "Main" and node.get_instance_id() != bloom_id, 400)
	await _frames(5)


## v0.82.0: la boca de la Hondonada se abre con «El latido bajo el templo»; dentro, al
## acercarse al nido despierta Sylvaryn. Calmarlo da el premio de la semana una sola vez.
## Devuelve la escena del bosque al volver (o null).
func _check_lair(forest_main: Node, story: StoryProgress) -> Node:
	var forest := forest_main.arena as ForestBuilder
	var hero := forest_main.get_node("Player") as Player
	# (La prueba de la Plaza la dio por hecha: se reabre, como las de Sefi y Rama.)
	story.profile.story["done"].erase("r1_dragon")
	if not story.is_active(&"r1_dragon"):
		hero.global_position = RegionOne.RAMA + Vector3(0.6, 0, 1.8)
		await _frames(10)
		forest_main.hud.dialogue.skip_all()
	_check(story.is_active(&"r1_dragon"), "con el bosque en flor, Lumo propone «El latido bajo el templo»")
	if not story.is_active(&"r1_dragon"):
		story.start(&"r1_dragon")
	await _frames(5)
	forest_main.hud.dialogue.skip_all()
	for who: StringName in [&"rama", &"sefi"]:
		story.notify(QuestObjective.Type.TALK, who)
		await _frames(3)
		forest_main.hud.dialogue.skip_all()
	await _frames(60)
	_check(forest.lair_is_open(), "Sefi marca la Hondonada: las raíces se apartan")
	var marker: MinimapMarker = null
	for child in forest.lair_door.get_children():
		if child is MinimapMarker:
			marker = child
	_check(marker != null and marker.visible, "la boca de la Hondonada sale en el mapa")
	hero.global_position = RegionOne.LAIR_DOOR + Vector3(0.6, 0, 2.6)
	var lair_main := await _travel_region(forest_main, func() -> void: forest.lair_door.interactable.interacted.emit(hero), LairBuilder)
	if lair_main == null:
		return null
	var diver := lair_main.get_node("Player") as Player
	_check(lair_main.boss == null and lair_main.get_tree().get_nodes_in_group(&"enemies").is_empty(), "en la Hondonada no hay nadie hasta acercarse al nido")
	diver.global_position = RegionOne.LAIR_NEST + Vector3(3.0, 0, 4.0)
	await _frames(20)
	lair_main.hud.dialogue.skip_all()
	var dragon: Enemy = lair_main.boss
	_check(dragon != null and dragon.data.id == &"sylvaryn" and dragon.brain is SylvarynAI, "al acercarse al nido despierta Sylvaryn")
	if dragon == null:
		return null
	var scales_before := diver.progression.wallet.material(&"sylvaryn_scale")
	# v1.0: seis meteoros de la Tormenta arcana no se saltan su vuelo (BossGuard).
	for i in 6:
		dragon.take_hit(roundi(dragon.health.max_health * 0.08), dragon.global_position + Vector3(1, 0, 0), 0.0, false)
		await _frames(8)
	_check(dragon.health.get_ratio() >= SylvarynAI.FLY_RATIO and dragon.is_alive(), "una ulti no se salta el vuelo del Draco (%.0f %%)" % (dragon.health.get_ratio() * 100.0))
	await _check_dragon_moves(lair_main, dragon, diver)
	_unguard(dragon)
	dragon.take_hit(999999, dragon.global_position + Vector3(1, 0, 0), 0.0, false)
	await _frames(150)
	lair_main.hud.dialogue.skip_all()
	_check(WeeklyBoss.wins(story, WorldRegions.FOREST) == 1 and diver.progression.wallet.material(&"sylvaryn_scale") == scales_before + WeeklyBoss.ESSENCE_PER_WEEK, "calmar a Sylvaryn da sus escamas (%d)" % diver.progression.wallet.material(&"sylvaryn_scale"))
	_check(not WeeklyBoss.reward_ready(diver.progression, story, WorldRegions.FOREST) and story.is_done(&"r1_dragon"), "el premio no vuelve hasta el lunes y la misión acaba")
	_check(GemRewards.has_claimed(diver.progression, &"boss_sylvaryn"), "primera vez: el título «Domador de musgo»")
	_check((lair_main.arena as LairBuilder).calm, "calmado, el musgo de la Hondonada se enciende")
	var lair := lair_main.arena as LairBuilder
	diver.global_position = RegionOne.LAIR_ENTRY + Vector3(-1.0, 0, -1.0)
	var back := await _travel_region(lair_main, func() -> void: lair.exit_door.interactable.interacted.emit(diver), ForestBuilder)
	if back:
		_check(back.get_node("Player").global_position.distance_to(RegionOne.LAIR_DOOR) < 6.0, "al salir se vuelve a la boca de la Hondonada")
	return back


## v1.0: los ataques nuevos del Draco. Raíces si el héroe se queda lejos, picado por una
## franja al acabar de planear (y aturdido al tocar tierra) y el Pulso de Penumbra.
func _check_dragon_moves(main: Node, dragon: Enemy, diver: Player) -> void:
	var ai := dragon.brain as SylvarynAI
	diver.health.invulnerable = true
	var nest := RegionOne.LAIR_NEST
	# Raíces: el héroe se queda en el borde, lejos del Draco.
	var far_spot := nest + Vector3(9.0, 0, 7.0)
	var rooted := false
	var root_near := false
	for i in 900:
		main.hud.dialogue.skip_all()
		if ai.state in [SylvarynAI.State.CHASE, SylvarynAI.State.RECOVER, SylvarynAI.State.ROOTS_WINDUP, SylvarynAI.State.ROOTS, SylvarynAI.State.BREATH_WINDUP, SylvarynAI.State.BREATH]:
			diver.global_position = far_spot
		if ai.state == SylvarynAI.State.ROOTS:
			rooted = true
			for seed: Dictionary in ai._seeds:
				if seed["root"] and Vector2(seed["at"].x - far_spot.x, seed["at"].z - far_spot.z).length() < 1.0:
					root_near = true
		if root_near:
			break
		await process_frame
	_check(rooted and root_near, "lejos del Draco brotan raíces bajo los pies del héroe")
	# Picado: despega, planea, marca la franja, baja por ella y se queda aturdido.
	for i in 600:
		if ai.state == SylvarynAI.State.CHASE:
			break
		await process_frame
	if ai.phase < 2:
		ai.phase = 2
	ai._flight_timer = 0.0
	diver.global_position = nest + Vector3(4.0, 0, 3.0)
	var lane_seen := false
	var land_seen := false
	var dove := false
	var stunned := false
	for i in 1500:
		main.hud.dialogue.skip_all()
		if ai.state == SylvarynAI.State.LAND_WINDUP and ai._lane.visible:
			lane_seen = true
			land_seen = land_seen or ai._land_marker.visible
		if ai.state == SylvarynAI.State.DIVE:
			dove = true
		if dove and ai.state == SylvarynAI.State.STUNNED:
			stunned = not dragon.health.invulnerable and ai.flight < 0.05
			break
		await process_frame
	_check(lane_seen and dove and stunned, "el Draco marca una franja, baja en picado por ella y se queda aturdido [franja %s · picado %s · aturdido %s]" % [lane_seen, dove, stunned])
	_check(land_seen and not ai._land_marker.visible, "al final de la franja se marca dónde cae y el círculo se quita al aterrizar")
	# Pulso de Penumbra: tres anillos; el héroe quieto a 5 m se lleva el golpe del primero.
	for i in 600:
		if ai.state == SylvarynAI.State.CHASE:
			break
		await process_frame
	ai.phase = 3
	ai._pulse_timer = 0.0
	ai._cooldown = 0.0
	ai._flight_timer = 999.0
	var rings := 0
	var ring_hit := false
	var reach_seen := false
	var drawn := 0
	var drawn_ids := {}
	for i in 400:
		main.hud.dialogue.skip_all()
		diver.global_position = Vector3(dragon.global_position.x + 5.0, 0, dragon.global_position.z)
		reach_seen = reach_seen or (ai.state == SylvarynAI.State.PULSE_WINDUP and ai._reach_marker.visible)
		rings = maxi(rings, ai._pulses.size())
		# Cada anillo distinto que llega a dibujarse (con tres, el primero ya se ha ido
		# cuando sale el último).
		for ring: Dictionary in ai._pulses:
			if ring["ring"] != null and is_instance_valid(ring["ring"]):
				drawn_ids[ring["ring"].get_instance_id()] = true
		drawn = drawn_ids.size()
		for ring: Dictionary in ai._pulses:
			ring_hit = ring_hit or ring["hit"]
		if ring_hit and ai._pulses.is_empty():
			break
		await process_frame
	_check(rings == SylvarynAI.PULSE_RINGS and ring_hit, "el Pulso de Penumbra suelta %d anillos y alcanza a quien se queda quieto" % rings)
	_check(reach_seen and drawn == SylvarynAI.PULSE_RINGS, "al cargar el pulso se ve hasta dónde llega y cada anillo se dibuja en el suelo (%d)" % drawn)
	await _frames(2)
	_check(ai.find_children("*", "MeshInstance3D", false, false).filter(func(n: Node) -> bool: return n.visible and n != ai._marker and n != ai._lane and n != ai._land_marker and n != ai._reach_marker and n != ai._cone).is_empty(), "los anillos del pulso se borran al terminar")
	ai.phase = 2
	diver.health.invulnerable = false


## Lo que sale en el seguimiento sin ninguna misión en curso (se apartan un momento).
func _idle_tracker(main: Node) -> String:
	var active: Dictionary = main.story.profile.story["active"]
	var kept := active.duplicate(true)
	active.clear()
	main._refresh_objective()
	var text: String = main.hud.quest_tracker.objective
	active.merge(kept)
	main._refresh_objective()
	return text


## v1.0: con el capítulo acabado y sin misión que seguir, el objetivo del Bosque es el
## Diario con su cifra, y se pone al día al cambiar lo que cuenta (aquí, el mapa).
func _check_diary_objective(forest_main: Node, hero: Player) -> void:
	var story: StoryProgress = forest_main.story
	var tracker: QuestTracker = forest_main.hud.quest_tracker
	var state: RegionState = forest_main.region.state
	var percent := RegionCompletion.percent_now(story, hero.progression, state)
	var expected := RegionCompletion.objective_text(percent, RegionCompletion.claimable(hero.progression, percent).size())
	_check(forest_main.idle_objective() == expected and expected.begins_with("Diario del Bosque: "), "sin misión, el objetivo del Bosque es el Diario [%s]" % forest_main.idle_objective())
	# Sin misiones en curso un momento: es lo que sale en pantalla.
	var active: Dictionary = story.profile.story["active"]
	var kept := active.duplicate(true)
	var flags: Dictionary = story.profile.story["flags"]
	var seen := {}
	for key: String in MapFog.DIARY_KEYS:
		seen[key] = flags.get(key + MapFog.SEEN_SUFFIX)
	active.clear()
	forest_main._refresh_objective()
	_check(tracker.objective == expected, "el Diario sale en el seguimiento [%s]" % tracker.objective)
	for key: String in MapFog.DIARY_KEYS:
		story.set_flag(key + MapFog.SEEN_SUFFIX, MapFog.FULL_AT)
	await _frames(3)
	var grown := RegionCompletion.percent_now(story, hero.progression, state)
	_check(grown > percent and tracker.objective == RegionCompletion.objective_text(grown, RegionCompletion.claimable(hero.progression, grown).size()), "y se pone al día con lo que se descubre [%d → %d · %s]" % [percent, grown, tracker.objective])
	for key: String in MapFog.DIARY_KEYS:
		if seen[key] == null:
			flags.erase(key + MapFog.SEEN_SUFFIX)
		else:
			flags[key + MapFog.SEEN_SUFFIX] = seen[key]
	# Con una misión en curso manda su paso, y el Diario deja de rehacerse.
	var arrival := story.catalog.find(&"r2_arrival")
	active["r2_arrival"] = {"step": 0, "count": 0}
	forest_main._refresh_objective()
	_check(tracker.objective == arrival.objective(0).text and not forest_main._shows_diary, "con una misión en curso manda su paso [%s]" % tracker.objective)
	active.clear()
	active.merge(kept)
	forest_main._refresh_objective()
	await _frames(2)


## Fase D: el altar de portales de la Plaza, el mapa del mundo y la llegada a las Dunas.
## Se llega desde la Plaza (al final de _check_temple) con el Cristal de Vida recuperado.
func _check_world_travel() -> void:
	var plaza := current_scene
	var story: StoryProgress = plaza.story
	var altar: PortalAltar = plaza.arena.portal_altar
	_check(altar != null and altar.arch.lit, "la Plaza tiene el altar de portales encendido")
	if altar == null:
		return
	_check(altar.state_of(WorldRegions.FOREST) == WorldRegions.State.RESTORED and altar.state_of(WorldRegions.DUNES) == WorldRegions.State.OPEN, "el cristal del bosque brilla y el de las Dunas despierta [bosque %d · dunas %d]" % [altar.state_of(WorldRegions.FOREST), altar.state_of(WorldRegions.DUNES)])
	story.profile.story["done"].erase("r2_arrival")
	story.profile.story["active"].erase("r2_arrival")
	story.start_available()
	await _frames(3)
	plaza.hud.dialogue.skip_all()
	_check(story.is_active(&"r2_arrival"), "con el Cristal de Vida empieza la llegada a las Dunas")
	var hero := plaza.get_node("Player") as Player
	hero.global_position = plaza.arena.ALTAR_POSITION + Vector3(1.4, 0, 1.4)
	await _frames(2)
	altar.arch.interactable.interact(hero)
	await _frames(2)
	var panels: Array = plaza.hud.get_children().filter(func(node: Node) -> bool: return node is WorldTravelPanel)
	_check(panels.size() == 1 and paused, "el altar abre el mapa del mundo")
	if panels.size() != 1:
		return
	var world := panels[0] as WorldTravelPanel
	var spots := world.destinations()
	_check(WorldRegions.DUNES in spots and WorldRegions.FOREST in spots and not WorldRegions.PEAKS in spots, "se puede ir al Bosque y a las Dunas, aún no a los Picos (%s)" % [spots])
	_check(world.select(WorldRegions.PEAKS) and not world.can_pick(WorldRegions.PEAKS), "los Picos se leen pero no se eligen")
	world.select(WorldRegions.DUNES)
	var dunes_main := await _travel_region(plaza, func() -> void: (world.find_child("Travel", true, false) as Button).pressed.emit(), DunesBuilder)
	if dunes_main == null:
		return
	var dunes := dunes_main.arena as DunesBuilder
	var walker := dunes_main.get_node("Player") as Player
	_check(walker.global_position.distance_to(dunes.player_start()) < 2.0, "se llega a las Dunas junto al portal")
	_check(EnemyScaling.zone_levels == Vector2i(12, 22), "los apagados de las Dunas van de nivel 12 a 22 (%s)" % EnemyScaling.zone_levels)
	_check(dunes_main.spawner.camps.size() == dunes.camp_layout().size() and dunes_main.get_tree().get_nodes_in_group(&"enemies").size() >= 8, "las Dunas tienen sus campamentos")
	_check(story.is_active(&"r2_arrival") and story.step_of(story.catalog.find(&"r2_arrival")) == 1, "llegar cumple «Cruza a las Dunas»")
	_check(dunes.npc_model.is_marked(), "Tamsa tiene la «!»")
	walker.global_position = DunesBuilder.NPC_POSITION + Vector3(1.2, 0, 1.2)
	await _frames(2)
	# v1.0: aquí se acaba la historia de momento. Lumo recuerda lo que queda en el Bosque.
	var arrival := story.catalog.find(&"r2_arrival")
	var reminder := ChapterFinale.forest_reminder(story, walker.progression)
	var closing: Array[DialogueLine] = dunes_main.outro_of(arrival)
	_check(reminder != "" and closing.size() == arrival.outro.size() + 1 and closing[-1].text == reminder and closing[-1].speaker == StorySpeakers.LUMO, "al cerrar la llegada, Lumo añade lo que queda en el Bosque [%s]" % reminder)
	dunes.caravan.interact(walker)
	await _frames(3)
	var said := false
	for entry: Array in dunes_main.hud.dialogue._queue:
		said = said or (entry[0] as DialogueLine).text == reminder
	_check(said, "la frase de Lumo va en la conversación con Tamsa")
	dunes_main.hud.dialogue.skip_all()
	_check(story.is_done(&"r2_arrival") and not dunes.npc_model.is_marked(), "Tamsa cuenta lo de la tormenta gris")
	var dunes_idle := _idle_tracker(dunes_main)
	_check(dunes_idle == dunes_main.PREVIEW_OBJECTIVE and dunes_main.idle_objective() == dunes_idle, "con la llegada hecha y sin misión, el objetivo de las Dunas es volver a la Plaza [%s]" % dunes_idle)
	walker.global_position = DunesBuilder.PORTAL_POSITION + Vector3(1.4, 0, 1.4)
	await _frames(2)
	var back := await _travel_region(dunes_main, func() -> void: dunes.exit_portal.interactable.interact(walker), ArenaBuilder)
	_check(back != null and story.location() == StoryProgress.PLAZA, "el portal de las Dunas vuelve a la Plaza")
	if back:
		await _frames(3)
		var plaza_idle := _idle_tracker(back)
		_check(plaza_idle == back.ALTAR_OBJECTIVE and back.idle_objective() == plaza_idle, "con el capítulo acabado y sin misión, la Plaza manda al altar de portales [%s]" % plaza_idle)


## Cambia de lugar dentro de la región (puerta, sima…) y espera la escena nueva del tipo
## de escenario `kind` (o null).
func _travel_region(from: Node, cross: Callable, kind: Variant) -> Node:
	var old_id := from.get_instance_id()
	cross.call()
	for i in 20:
		if not is_instance_valid(from):
			break
		from.hud.dialogue.skip_all()
		await _frames(5)
	var next := await _wait_scene(func(node: Node) -> bool: return node.name == "Main" and node.get_instance_id() != old_id, 600)
	_check(next != null and is_instance_of(next.get("arena"), kind), "se llega al nuevo lugar")
	if next == null or not is_instance_of(next.get("arena"), kind):
		return null
	await _frames(100)
	next.hud.dialogue.skip_all()
	return next


## v1.0: en la zona de pelea de las salas de reto y de jefe no hay estorbos bajos (una
## columna caída: sólida, pero no tapa la vista ni la rodea quien persigue en línea recta).
## Se mira en las formas de colisión, no en lo que apunta el constructor.
func _check_fight_rooms_clear(builder: TempleBuilder) -> void:
	var low := 0
	var inside: Array = []
	for child in builder.get_node("Collision").get_children():
		var piece := child as CollisionShape3D
		var cylinder := (piece.shape as CylinderShape3D) if piece else null
		if cylinder == null or cylinder.height > 0.9:
			continue
		low += 1
		if TempleLayout.in_fight_zone(builder.temple_floor, piece.global_position):
			inside.append(piece.global_position)
	_check(low >= 4 and low == builder.fallen_columns.size() and inside.is_empty(), "piso %d: %d columnas caídas, ninguna en la zona de pelea de una sala de reto o de jefe %s" % [builder.temple_floor, low, inside])


## v1.0 (AUDIT §50): los pilares de las puertas son macizos. Entre el portón o los barrotes
## y el muro quedaba una ranura de medio metro donde el héroe, empujado, se quedaba encajado.
func _check_door_jambs(builder: TempleBuilder) -> void:
	var space := builder.get_world_3d().direct_space_state
	var doors := 0
	var gaps: PackedStringArray = []
	for id: StringName in builder.doors:
		var door := builder.doors[id] as TempleDoor
		if door.outdoor:
			continue
		doors += 1
		for side: float in [-1.0, 1.0]:
			var query := PhysicsPointQueryParameters3D.new()
			query.position = door.to_global(Vector3(side * (TempleDoor.WIDTH + TempleDoor.JAMB) * 0.5, 1.0, 0))
			query.collision_mask = WorldQuery.WORLD_LAYER_MASK
			if space.intersect_point(query, 1).is_empty():
				gaps.append(String(id))
	_check(doors >= 3 and gaps.is_empty(), "piso %d: %d puertas, sin ranura entre el hueco y el muro %s" % [builder.temple_floor, doors, gaps])


## Cruza una puerta o escalera del templo y espera la escena nueva (o null).
func _travel_temple(from: Node, cross: Callable, before: Callable = Callable()) -> Node:
	if before.is_valid():
		before.call()
	var old_id := from.get_instance_id()
	cross.call()
	for i in 10:
		# Con la cortina de carga (v0.64.0) la escena se cambia antes.
		if is_instance_valid(from):
			from.hud.dialogue.skip_all()
		await _frames(5)
	var temple := await _wait_scene(func(node: Node) -> bool: return node.name == "Main" and node.get_instance_id() != old_id, 400)
	_check(temple != null and temple.get("arena") is TempleBuilder, "se llega al templo (piso %d)" % (int(temple.arena.temple_floor) if temple and temple.get("arena") is TempleBuilder else 0))
	if temple == null or not temple.get("arena") is TempleBuilder:
		return null
	await _frames(100)
	temple.hud.dialogue.skip_all()
	return temple


func _check_boss(main: Node, player: Player) -> void:
	var hud := main.get_node("HUD") as Hud
	# (Si en la prueba ya cayeron 15 enemigos, el jefe puede estar en la arena.)
	var boss: Enemy = main.spawn_boss()
	await _frames(5)
	_check(boss != null and boss.data.rank == EnemyData.Rank.BOSS, "aparece el Rey Limo")
	_check(hud.boss_bar.visible and hud.boss_bar.boss == boss, "con la barra de jefe")
	var wins := BossRewards.wins(player.progression, &"slime_king")
	boss.health.invulnerable = false
	boss.health.take_damage(boss.health.current, player.global_position)
	await _frames(5)
	_check(main.boss == null and main.kills_to_boss == main.KILLS_PER_BOSS, "al vencerlo vuelve la cuenta")
	# v0.82.0: el Rey Limo del campo de entrenamiento ya no da el arma (la da el Ciervo).
	_check(BossRewards.wins(player.progression, &"slime_king") == wins, "el Rey Limo no cuenta como jefe de región")
	await _frames(40)


## Seta y espectro bajo tierra (v0.87.0): se hunden a la vista, viajan como un montículo
## con la salida marcada y brotan del suelo (no aparecen ni desaparecen de golpe).
func _check_burrow(main: Node, player: Player) -> void:
	for id in ["hop_shroom", "root_wraith"]:
		var beast: Enemy = load("res://scenes/enemies/%s.tscn" % id).instantiate()
		main.spawner.add_child(beast)
		beast.global_position = player.global_position + Vector3(2.5, 0, 0)
		await _frames(3)
		var ai := beast.brain as BeastAI
		var rig := (beast.model as BeastModel).rig
		if ai.state == BeastAI.State.BURROWED:
			ai._emerge()
			ai._set_state(BeastAI.State.CHASE)
			await _frames(30)
		ai._gap = 99.0
		if id == "hop_shroom":
			for k in ai._attacks.size():
				if ai._attacks[k]["kind"] == BeastAI.Kind.BURROW:
					ai._begin(k, player)
		else:
			ai._burrow_toward(player)
		var sank := false
		var mound := false
		var marked := false
		var rose := false
		var was_hidden := false
		for i in 300:
			await physics_frame
			await process_frame
			if beast.model.visible and not was_hidden and rig.position.y < -0.4:
				sank = true
			if not beast.model.visible:
				was_hidden = true
				mound = mound or ai.mound.visible
				marked = marked or ai._exit.visible
			elif was_hidden:
				rose = rose or (rig.position.y < -0.2 and not ai.mound.visible)
				if rig.position.y > -0.05 and rose:
					break
		_check(sank and mound and marked and rose and beast.model.visible and not ai._exit.visible,
			"%s: se hunde, viaja como montículo con la salida marcada y brota (%s %s %s %s)" % [id, sank, mound, marked, rose])
		beast.queue_free()
		await _frames(2)


## La Raíz Apagada: despierta, golpea marcando el suelo, se entierra (sin que se la
## pueda golpear ni apuntar), sale bajo el jugador, se enfurece y cae.
func _check_root_boss(main: Node, player: Player) -> void:
	# Sin pasar por el spawner: su experiencia no debe cambiar el nivel que se comprueba luego.
	var boss: Enemy = load("res://scenes/enemies/withered_root.tscn").instantiate()
	main.spawner.add_child(boss)
	boss.global_position = player.global_position + Vector3(0, 0, -6.0)
	var ai := boss.brain as RootAI
	var model := boss.model as RootModel
	await _frames(3)
	_check(ai.state == RootAI.State.AWAKEN and model.arms.size() == 2 and model.get_meshes().size() <= 16, "la Raíz Apagada sale del suelo (%d mallas)" % model.get_meshes().size())
	var saved := [player.health.invulnerable, player.health.max_health, player.health.current]
	player.health.invulnerable = false
	player.health.set_max_health(5000, true)
	var hp := player.health.current
	# Cerca: golpe de brazos.
	var hit := false
	for i in 400:
		player.global_position = boss.global_position + boss.model.global_basis.z * 1.6
		await physics_frame
		if player.health.current < hp:
			hit = true
			break
	_check(hit, "su golpe hace daño si no esquivas")
	# Lejos y le toca enterrarse.
	player.global_position = boss.global_position + Vector3(6.0, 0, 0)
	ai.attacks = ai.burrow_every - 1
	var hidden := false
	var emerged := false
	for i in 600:
		await physics_frame
		if ai.state == RootAI.State.TRAVEL:
			hidden = hidden or (boss.health.invulnerable and not boss.is_in_group(&"enemies"))
		if ai.state == RootAI.State.EMERGE:
			emerged = true
			break
	_check(hidden, "bajo tierra no se la puede golpear ni apuntar")
	_check(emerged and boss.is_in_group(&"enemies") and not boss.health.invulnerable and TargetFinder.flat_distance(boss.global_position, player.global_position) < 2.5, "sale junto al jugador")
	boss.health.take_damage(int(boss.health.current * 0.6), player.global_position)
	_check(ai.is_enraged, "con media vida se enfurece")
	var died := [false]
	boss.died.connect(func(_e: Enemy) -> void: died[0] = true)
	boss.health.take_damage(boss.health.current, player.global_position)
	await _frames(10)
	_check(died[0], "la Raíz Apagada cae")
	player.health.invulnerable = saved[0]
	player.health.set_max_health(saved[1], false)
	player.health.heal(saved[2])
	await _frames(100)


func _check_forge(main: Node, player: Player) -> void:
	var arena := main.get_node("Arena") as ArenaBuilder
	var hud := main.get_node("HUD") as Hud
	_check(arena.forge != null, "la arena tiene la forja de Bram")
	# Los cofres que dejaron los jefes de las pruebas anteriores caen donde murieron: si uno
	# queda junto al yunque, gana él como lo más cercano y esta prueba fallaba a veces.
	for child in main.get_children():
		if child is TreasureChest:
			child.queue_free()
	await _frames(2)
	var back := player.global_position
	player.global_position = arena.forge.global_position + Vector3(0.5, 0, 1.6)
	var nearest := Interactable.find_nearest(player, self)
	_check(nearest == arena.forge, "junto al yunque se puede usar la forja [%s]" % (str(nearest.get_path()) if nearest else "nada"))
	_check(arena.bram_model != null and arena.bram_model.is_visible_in_tree() and arena.bram_model.global_position.distance_to(arena.forge.global_position) < 2.0, "Bram está en su forja, junto al yunque")
	_check(arena.forge.prompt.contains("Bram"), "la forja se usa hablando con Bram («%s»)" % arena.forge.prompt)
	var barks := arena.get_children().filter(func(node: Node) -> bool: return node is NpcBark)
	_check(barks.size() == 2 and arena.bram_model.find_child("AnvilSparks", false, false) != null, "Bram y Malva hablan al acercarte y Bram saca chispas del yunque")
	arena.forge.interact(player)
	await process_frame
	var forge: ForgeScreen = null
	for child in hud.get_children():
		if child is ForgeScreen:
			forge = child
	_check(forge != null and paused, "la forja se abre y pausa el juego")
	if forge:
		var progression := player.progression
		progression.wallet.add_gold(500)
		progression.wallet.add_material(GearForge.ORE, 10)
		var weapon := progression.inventory.get_weapon()
		# El arma puesta puede venir ya al nivel del héroe (según el botín de las pruebas
		# anteriores): la forja no la sube y esta prueba fallaba a veces. Se le deja margen.
		var cap := GearForge.level_cap(weapon, progression.profile.level)
		if weapon.level >= cap:
			weapon.level = maxi(1, cap - 1)
			progression.inventory.item_changed(weapon)
			await process_frame
		var level := weapon.level
		forge.select(weapon)
		forge.set_mode(ForgeScreen.Mode.LEVEL)
		var held_level := player.equipment.weapon.level
		var error := forge.confirm()
		_check(error == "" and weapon.level == level + 1, "la forja sube de nivel el arma puesta [%s · nivel %d→%d]" % [error, level, weapon.level])
		await process_frame
		_check(player.equipment.weapon.level == held_level + 1, "el arma en mano sube con ella")
		forge.set_mode(ForgeScreen.Mode.TUNING)
		_check(forge.confirm() != "", "una pieza común no se afina")
		await _check_quick_fusion(forge, progression)
		forge.close()
		await process_frame
		_check(not paused, "al cerrar la forja sigue el juego")
	# Pasivas: un anillo Épico de ascuas salta con un crítico.
	var ring := GearItem.create(&"ember_ring", WeaponQuality.Grade.EPIC)
	player.progression.inventory.add(ring)
	player.progression.equip_item(ring)
	await process_frame
	player.combat.hit_dealt.emit(null, true, false)
	_check(player.passives.is_buff_active(&"ember"), "la pasiva del anillo se activa con un crítico")
	player.global_position = back
	await _check_potions(main, player)


## Música (v1.0): dos cambios pedidos en el mismo instante (pasa al llegar a un sitio).
## Arranca sólo la última; la primera se retira sin sonar. Antes la primera arrancaba «la
## actual», que aún no estaba en escena, y el motor daba un error.
func _check_music_swap() -> void:
	var before := Sfx.current_music()
	Sfx.play_music(Sfx.MUSIC_TEMPLE)
	var first := Sfx._music
	Sfx.play_music(Sfx.MUSIC_BOSS)
	var second := Sfx._music
	await _frames(3)
	var first_silent := not is_instance_valid(first) or not first.playing
	_check(first != second and is_instance_valid(second) and second.is_inside_tree() and second.playing and first_silent and Sfx.current_music() == Sfx.MUSIC_BOSS, "con dos músicas pedidas a la vez sólo arranca la última")
	Sfx.play_music(before)
	await _frames(2)


## Fusión rápida (v1.0): funde lo que sobra sin tocar lo guardado y sube una pieza de un
## toque. Lo que ya había en la mochila se aparta con el candado y al final queda como
## estaba: las pruebas siguientes cuentan con ella.
func _check_quick_fusion(forge: ForgeScreen, progression: CharacterProgression) -> void:
	var inventory := progression.inventory
	var before: Array[GearItem] = inventory.bag.duplicate()
	for item in before:
		item.locked = true
	progression.wallet.add_gold(5000)
	for i in 9:
		inventory.add(GearItem.create(&"iron_helm"))
	var in_set := GearItem.create(&"iron_helm")
	inventory.add(in_set)
	progression.profile.sets.append({"name": "Prueba", "gear": {str(GearSlot.Slot.HEAD): in_set.uid}})
	await process_frame
	var button := forge.find_child("QuickFusion", true, false) as Button
	_check(forge.is_mode_open(ForgeScreen.Mode.FUSION) and button != null and button.is_visible_in_tree() and button.text.contains("4"), "con piezas repetidas se abre la fusión y la forja ofrece la fusión rápida [%s]" % (button.text if button else "sin botón"))
	# La guía de fusión nombra la pestaña como se llama y enseña el botón nuevo.
	forge.set_mode(ForgeScreen.Mode.FUSION)
	await process_frame
	var steps: Array[Dictionary] = (forge.get_parent() as Hud).guides._fusion_steps()
	var holes := 0
	for step in steps:
		if ((step["target"] as Callable).call() as Rect2).has_area():
			holes += 1
	_check(steps.size() == 4 and holes == 4 and str(steps[0]["text"]).contains("«Fusionar»") and str(steps[3]["text"]).contains("Fusión rápida"), "la guía de fusión señala la pestaña «Fusionar» y el botón de fusión rápida [%d de %d con hueco]" % [holes, steps.size()])
	var size_before := inventory.bag.size()
	var panel := forge.open_quick_fusion()
	await process_frame
	var planned := panel.plan.steps.size() if panel else 0
	var spent := panel.plan.consumed.size() if panel else 0
	var kept_text := (panel.find_child("Kept", true, false) as Label).text if panel else ""
	_check(panel != null and planned == 4 and spent == 8 and panel.get_spent_tiles().size() == spent and not panel.plan.consumed.has(in_set) and kept_text.contains("sets guardados") and kept_text.contains("candado"), "la fusión rápida enseña lo que gasta y lo que no toca [%d fusiones, %d piezas · %s]" % [planned, spent, kept_text])
	var outcome := panel.confirm() if panel else null
	await process_frame
	var rare := 0
	for item in inventory.bag:
		if item.id == &"iron_helm" and item.quality == WeaponQuality.Grade.RARE:
			rare += 1
	_check(outcome != null and outcome.problem == "" and outcome.done == 4 and inventory.bag.size() == size_before - 8 and rare == 1 and inventory.owns(in_set) and in_set.quality == WeaponQuality.Grade.COMMON, "al confirmar funde las nueve en una Rara y la del set guardado sigue ahí [%d → %d piezas]" % [size_before, inventory.bag.size()])
	_check(forge.find_child("QuickFusionPanel", true, false) == null or forge.find_child("QuickFusionPanel", true, false).is_queued_for_deletion(), "y el panel se cierra")
	# Subir una pieza de conjunto de un toque: con ocho Comunes llega a Rara.
	var target := GearItem.create(&"stone_helm")
	inventory.add(target)
	for i in 8:
		inventory.add(GearItem.create(&"iron_helm", WeaponQuality.Grade.COMMON, "", 3))
	forge.set_mode(ForgeScreen.Mode.FUSION)
	forge.select(target)
	await process_frame
	var raise_button := forge.find_child("Raise", true, false) as Button
	_check(forge.selected == target and raise_button != null and raise_button.text.contains("Rara"), "la forja ofrece subir la pieza elegida de un toque [%s]" % (raise_button.text if raise_button else "sin botón"))
	# A mano, la pieza del set guardado se puede elegir, pero va marcada y con su aviso.
	var set_badge := ""
	for tile in forge.get_item_tiles():
		if tile.item == in_set:
			set_badge = tile.badge
	forge.toggle_fusion_partner(in_set)
	await process_frame
	var warned := false
	for label in forge.find_child("ModeBody", true, false).get_children():
		if label is RichTextLabel and (label as RichTextLabel).text.contains("está en tu set «Prueba»"):
			warned = true
	_check(set_badge == "SET" and not GearForge.fusion_partners(inventory, target).has(in_set) and forge.fusion_choice.has(in_set) and warned, "la pieza de un set guardado no se propone; elegida a mano, lleva su marca y su aviso [%s]" % set_badge)
	forge.select(target)
	await process_frame
	var raise := forge.open_quick_fusion(target)
	await process_frame
	var reach := raise.plan.reach if raise else -1
	var raised := raise.confirm() if raise else null
	await process_frame
	_check(raised != null and raised.problem == "" and reach == WeaponQuality.Grade.RARE and target.quality == WeaponQuality.Grade.RARE and target.id == &"stone_helm" and target.level == 3 and inventory.owns(in_set), "sube el casco de conjunto a Rara con lo que sobra, sin gastar la del set [%s]" % target.quality_name())
	progression.profile.sets.pop_back()
	inventory.bag.assign(before)
	for item in before:
		item.locked = false
	inventory.item_changed(null)
	forge.select(inventory.get_weapon())
	await process_frame


## Pociones y botica (v0.62.0): el mostrador junto a la forja, comprar y beber.
func _check_potions(main: Node, player: Player) -> void:
	var arena := main.get_node("Arena") as ArenaBuilder
	var hud := main.get_node("HUD") as Hud
	var belt := player.progression.potions
	_check(hud.health_potion_button != null and hud.health_potion_button.is_visible_in_tree() and hud.mana_potion_button.is_visible_in_tree(), "botones de poción de vida y de maná en el HUD")
	# v0.79.0: la botica la atiende Malva y está apartada de la forja y del altar de portales.
	_check(arena.apothecary != null and arena.apothecary_model != null and arena.apothecary_model.global_position.distance_to(arena.apothecary.global_position) < 1.5, "Malva atiende la botica")
	_check(arena.apothecary.global_position.distance_to(arena.forge.global_position) > 5.0 and arena.forge.global_position.distance_to(arena.ALTAR_POSITION) > 9.0, "la forja y la botica, apartadas entre sí y del altar")
	# Beber: cura el 35 % y deja una espera.
	player.health.current = 10
	var before := belt.count(PotionBelt.HEALTH)
	hud.health_potion_button.pressed.emit()
	await _frames(2)
	_check(player.animator.current_action(&"upper") == HeroClips.DRINK and player.model.find_child("Flask", true, false).visible, "el héroe bebe: gesto y frasco en la mano")
	_check(player.health.current < 20 and belt.count(PotionBelt.HEALTH) == before - 1, "la poción se gasta y la vida aún no ha subido (%d)" % player.health.current)
	_check(player.drink(PotionBelt.HEALTH) == "Aún no", "hay que esperar para la siguiente")
	_check(hud.health_potion_button.cooldown_ratio > 0.0 and hud.health_potion_button.count == before - 1, "el botón muestra la espera y cuántas quedan")
	var expected := 10 + roundi(player.health.max_health * belt.potency(PotionBelt.HEALTH))
	var middle := -1
	for i in 120:
		await physics_frame
		if i == 50:
			middle = player.health.current
	_check(middle > 10 and middle < expected, "la vida sube poco a poco (%d a mitad)" % middle)
	_check(player.health.current >= expected and player.health.current <= expected + 3, "la poción de vida cura lo suyo (%d de %d)" % [player.health.current, expected])
	_check(not player.model.find_child("Flask", true, false).visible, "al acabar se guarda el frasco")
	player.energy = 0.0
	_check(player.drink(PotionBelt.MANA) == "", "se bebe la de maná")
	for i in 100:
		await physics_frame
	_check(player.energy > player.get_max_energy() * 0.38, "la poción de maná devuelve maná")
	player.health.current = player.health.max_health
	# Botica: comprar lo que falta.
	var back := player.global_position
	player.global_position = arena.apothecary.global_position
	_check(Interactable.find_nearest(player, self) == arena.apothecary, "delante del mostrador se abre la botica")
	arena.apothecary.interact(player)
	await process_frame
	var shop: ApothecaryScreen = null
	for child in hud.get_children():
		if child is ApothecaryScreen:
			shop = child
	_check(shop != null and paused, "la botica se abre y pausa el juego")
	if shop:
		player.progression.wallet.add_gold(2000)
		_check(shop.refill() == 2 and belt.refill_price() == 0, "«Llenar todo» compra lo que falta")
		_check(shop.upgrade(PotionBelt.CAPACITY) and belt.capacity() == 4, "la mejora de Capacidad se compra con oro")
		shop.close()
		await process_frame
		_check(not paused, "al cerrar la botica sigue el juego")
	player.global_position = back


## Guías (v0.51.0): la de equipar lleva del botón del menú a «Equipar»; mientras dura,
## el juego está en pausa y un toque fuera del hueco no llega a nada.
func _check_guides(main: Node, player: Player) -> void:
	var hud := main.get_node("HUD") as Hud
	var guides := hud.guides
	Guides.enabled = true
	# Lo que se apuntó con las guías apagadas no cuenta aquí.
	player.progression.story.set_flag(Guides.PENDING_FLAG, [])
	hud.dialogue.skip_all()
	await _frames(2)
	var helm := GearItem.create(&"iron_helm", WeaponQuality.Grade.UNCOMMON, "", 1)
	player.progression.inventory.add(helm)
	player.progression.story.profile.story["flags"].erase("guide_equip")
	_check(guides.start(Guides.EQUIP), "la guía de equipo empieza")
	await _frames(3)
	hud.dialogue.skip_all()
	_check(paused and guides.holding and guides.hole().has_area() and guides.hole().is_equal_approx(hud.menu_button.get_global_rect()), "resalta el botón del menú y pausa el juego")
	# Un toque fuera del hueco no llega a la interfaz: el botón de esquivar no responde.
	var dodged := [false]
	hud.dodge_button.pressed.connect(func() -> void: dodged[0] = true, CONNECT_ONE_SHOT)
	hud.dodge_button.process_mode = Node.PROCESS_MODE_ALWAYS
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = down
		touch.position = hud.dodge_button.get_global_rect().get_center()
		root.push_input(touch)
	await _frames(2)
	hud.dodge_button.process_mode = Node.PROCESS_MODE_INHERIT
	_check(not dodged[0], "un toque fuera del hueco no llega a ningún botón")
	hud.menu_button.pressed.emit()
	await _frames(3)
	hud.dialogue.skip_all()
	var menu: GameMenu = null
	for child in hud.get_children():
		if child is GameMenu:
			menu = child
	_check(menu != null and guides.step_index() == 1, "con la guía en marcha, el menú se abre igual")
	if menu == null:
		guides.skip()
		Guides.enabled = false
		return
	menu.get_button(GameMenu.INVENTORY).pressed.emit()
	await _frames(4)
	hud.dialogue.skip_all()
	var sheet: CharacterSheet = null
	for child in hud.get_children():
		if child is CharacterSheet:
			sheet = child
	_check(sheet != null and guides.step_index() == 2 and guides.hole().has_area(), "en el Inventario resalta la pieza nueva (paso %d, %s)" % [guides.step_index(), guides.hole()])
	if sheet:
		sheet.equipment_tab.select_bag_item(helm)
		await _frames(3)
		hud.dialogue.skip_all()
		_check(guides.step_index() == 3, "y luego enseña «Equipar»")
		# «Toca para seguir» sólo explica: el toque sobre «Equipar» no la equipa (v0.65.1).
		var action := hud.find_child("Action", true, false) as Control
		for down in [true, false]:
			var touch := InputEventScreenTouch.new()
			touch.pressed = down
			touch.position = action.get_global_rect().get_center() if action else Vector2(10, 10)
			root.push_input(touch)
		await _frames(3)
		hud.dialogue.skip_all()
		_check(player.progression.inventory.get_equipped(helm.slot()) != helm, "la guía no equipa la pieza por ti")
		_check(guides.current == &"" and guides.has_seen(Guides.EQUIP), "la guía se marca como vista")
		_check(not guides.start(Guides.EQUIP), "y no se repite")
		sheet.close()
		await _frames(2)
	_check(not paused, "al acabar la guía y cerrar la ficha, sigue el juego")
	# Saltar: la de atributos se salta con su botón y queda vista.
	player.progression.story.profile.story["flags"].erase("guide_attributes")
	guides.start(Guides.ATTRIBUTES)
	await _frames(2)
	guides._skip.pressed.emit()
	await _frames(2)
	_check(guides.current == &"" and guides.has_seen(Guides.ATTRIBUTES) and not paused, "«Saltar guía» la cierra, la marca y devuelve el juego")
	# Hitos (v0.65.1): una función nueva deja una lección que espera un rato de calma; al
	# contarla Lumo, su guía va justo detrás.
	player.progression.story.profile.story["flags"].erase("guide_map")
	guides._on_milestone(&"map_charted", [StoryFeatures.MAP] as Array[StringName])
	_check(guides.pending_lessons().size() == 1, "un hito deja su lección pendiente")
	await _frames(6)
	_check(guides.current == &"" and guides.pending_lessons().size() == 1, "sin rato de calma, la lección espera")
	guides._unqueue(StringName(guides.pending_lessons()[0]))
	guides._teach(PackedStringArray([String(StoryFeatures.MAP)]))
	_check(hud.dialogue.is_busy(), "Lumo cuenta lo nuevo")
	hud.dialogue.skip_all()
	await _frames(20)
	_check(guides.current == Guides.MAP, "y su guía arranca justo después (%s)" % guides.current)
	guides.skip()
	await _frames(2)
	Guides.enabled = false


## Un muñeco de práctica delante del héroe (no muere y siempre admite aturdimientos).
func _dummy_at(main: Node, at: Vector3) -> Enemy:
	var dummy := (load("res://scenes/enemies/training_dummy.tscn") as PackedScene).instantiate() as Enemy
	main.add_child(dummy)
	dummy.global_position = at
	return dummy


## Lanza la Ejecución sobre `dummy`, puesto en `at` de cara a +Z, desde 3 m por delante, y
## devuelve dónde aparece el héroe.
func _execution_spot(player: Player, dummy: Enemy, at: Vector3) -> Vector3:
	dummy.global_position = at
	dummy.model.rotation.y = 0.0
	player.global_position = at + Vector3(0, 0, 3.0)
	player.skills.reset()
	player.energy = player.get_max_energy()
	player.combat.target = dummy
	await _frames(2)
	player.request_skill(PlayerSkill.Slot.MAIN)
	await _frames(3)
	var spot := player.global_position
	for i in 200:
		if not player.skills.is_active():
			break
		await physics_frame
	return spot


## v1.0 (AUDIT §50): la Ejecución aparece a la espalda del objetivo; con el objetivo de
## espaldas a un muro dejaba al pícaro dentro del muro o al otro lado, y ya no volvía.
func _check_execution_lands(main: Node, player: Player, dummy: Enemy) -> void:
	await _senda_setup(player, &"twin_daggers", [])
	_check(player.skills.get_skill(PlayerSkill.Slot.MAIN) is ExecutionSkill, "dagas: la habilidad principal es la Ejecución")
	var at := dummy.global_position
	var radius := dummy.get_radius()
	# Quieto: el remate lo empujaría y el muro dejaría de estar a su espalda.
	dummy.process_mode = Node.PROCESS_MODE_DISABLED
	var open: Vector3 = await _execution_spot(player, dummy, at)
	_check(open.z < at.z - radius and absf(open.x - at.x) < 0.3, "Ejecución: en campo abierto aparece a la espalda del objetivo")
	# Un muro como los del templo (0,8 m de grueso, 3 de alto) a su espalda, cada vez más cerca.
	var wall := StaticBody3D.new()
	wall.collision_layer = WorldQuery.WORLD_LAYER_MASK
	wall.collision_mask = 0
	var piece := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 3.0, 0.8)
	piece.shape = box
	wall.add_child(piece)
	main.add_child(wall)
	var held := true
	var notes: PackedStringArray = []
	for gap: float in [0.6, 0.3, 0.1]:
		# La cara del muro que mira al objetivo queda a `gap` de su espalda.
		var face := at.z - radius - gap
		wall.global_position = Vector3(at.x, at.y + 1.5, face - 0.4)
		await _frames(3)
		var spot: Vector3 = await _execution_spot(player, dummy, at)
		notes.append("%.2f" % (spot.z - face))
		# Entero a este lado del muro (el héroe mide 0,38 de radio) y junto al objetivo.
		if spot.z - face < 0.36 or TargetFinder.flat_distance(spot, at) > radius + 1.2 or TargetFinder.flat_distance(spot, at) < 0.3:
			held = false
	_check(held, "Ejecución: con el objetivo de espaldas a un muro aparece a su lado, no dentro ni detrás (a %s m de la pared)" % ", ".join(notes))
	wall.queue_free()
	dummy.process_mode = Node.PROCESS_MODE_INHERIT
	await _frames(2)


## v1.0 (AUDIT §51): con algo sólido entre un enemigo y el héroe, el enemigo lo bordea.
## Antes se quedaba empujando contra ello hasta que el jugador se movía.
func _check_enemies_go_around(main: Node, player: Player, around: Vector3) -> void:
	# Una línea despejada de 9 m, y un pilar en su punto medio.
	var middle := Vector3.INF
	var line := Vector3.ZERO
	for k in 8:
		var dir := Vector3(0, 0, 1).rotated(Vector3.UP, TAU * k / 8.0)
		for shift: float in [0.0, 5.0, 10.0]:
			var at := around + dir * (shift + 1.0)
			var clear := WorldQuery.hit_point(player, at - dir * 5.5 + Vector3(0, 0.5, 0), at + dir * 5.5 + Vector3(0, 0.5, 0)) == null
			for step in 10:
				clear = clear and WorldQuery.can_stand(player, at, at + dir * (step - 4.5), 1.2)
			if clear and middle == Vector3.INF:
				middle = at
				line = dir
	_check(middle != Vector3.INF, "rodeo: hay sitio para la prueba")
	if middle == Vector3.INF:
		return
	var pillar := StaticBody3D.new()
	pillar.collision_layer = WorldQuery.WORLD_LAYER_MASK
	pillar.collision_mask = 0
	var piece := CollisionShape3D.new()
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.7
	trunk.height = 3.0
	piece.shape = trunk
	pillar.add_child(piece)
	main.add_child(pillar)
	pillar.global_position = middle + Vector3(0, 1.5, 0)
	for kind: String in ["ash_wolf", "slime"]:
		player.global_position = middle + line * 4.5
		player.health.heal(99999)
		await _frames(3)
		var foe := (load("res://scenes/enemies/%s.tscn" % kind) as PackedScene).instantiate() as Enemy
		main.add_child(foe)
		foe.global_position = middle - line * 4.5
		var reach := foe.get_radius() + 1.4
		var frames := 0
		var rounded := false
		while frames < 600 and TargetFinder.flat_distance(foe.global_position, player.global_position) > reach:
			await physics_frame
			frames += 1
			rounded = rounded or foe.brain.detour.is_active()
			player.global_position = middle + line * 4.5
			player.health.heal(99999)
		_check(frames < 600 and rounded, "rodeo: %s bordea el pilar y llega al héroe (%.1f s)" % [foe.data.display_name, frames / 60.0])
		foe.queue_free()
		await _frames(3)
	pillar.queue_free()
	player.health.heal(99999)
	await _frames(2)


## Pone al héroe ese arma y exactamente esos talentos (a rango 1).
func _senda_setup(player: Player, weapon_id: StringName, talents: Array) -> void:
	var progression := player.progression
	if progression.profile.equipped_weapon != String(weapon_id) and progression.inventory.find_in_bag(weapon_id) == null:
		progression.inventory.add(GearItem.create(weapon_id))
	progression.equip_weapon(weapon_id)
	progression.profile.talents.clear()
	for id: StringName in talents:
		progression.profile.talents[String(id)] = 1
	progression.talents.changed.emit()
	player.skills.reset()
	player.clear_buffs()
	player.health.heal(99999)
	player.energy = player.get_max_energy()
	player.stamina = player.get_max_stamina()
	await _frames(2)


## Sendas de talentos (docs/TALENTS.md): los cuatro estados sobre un enemigo de verdad,
## la regla de cada senda golpeando y la forma de cada primera habilidad lanzada.
func _check_sendas(main: Node, player: Player) -> void:
	(main.get_node("EnemySpawner") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	for node in get_nodes_in_group(&"enemies"):
		node.queue_free()
	await _frames(2)
	var progression := player.progression
	var saved_talents := progression.profile.talents.duplicate()
	var saved_weapon := StringName(progression.profile.equipped_weapon)
	var saved_skills := progression.loadout.snapshot()
	progression.profile.bonus_talent_points += 100
	player.global_position = Vector3(0, player.global_position.y, -2.0)
	player.facing = Vector3(0, 0, 1)
	var origin := player.global_position
	var dummy := _dummy_at(main, origin + Vector3(0, 0, 2.0))
	var other := _dummy_at(main, origin + Vector3(2.2, 0, 2.0))
	await _frames(4)
	var combat := player.combat
	const K := EnemyStatus.Kind

	# --- Estados ---
	await _senda_setup(player, &"arcane_staff", [])
	_check(player.sendas.current() == null, "sendas: sin talentos no hay senda")
	_check(dummy.status == null, "estados: un enemigo sin estados no lleva nodo")
	var life := dummy.health.current
	_check(combat.apply_status(dummy, K.BURN), "estados: se pone la Quemadura")
	await _frames(75)
	_check(dummy.health.current < life, "estados: la Quemadura quita vida sola (%d → %d)" % [life, dummy.health.current])
	_check(dummy.status.stacks(K.BURN) == 1 and not combat.apply_status(dummy, K.BURN, 3) == false and dummy.status.stacks(K.BURN) == 1, "estados: la Quemadura no acumula")
	for i in 7:
		combat.apply_status(dummy, K.POISON)
	_check(dummy.status.stacks(K.POISON) == 5, "estados: el Veneno acumula hasta cinco (%d)" % dummy.status.stacks(K.POISON))
	combat.apply_status(dummy, K.BREACH, 3)
	_check(is_equal_approx(dummy.status.damage_taken_multiplier(), 1.0 + EnemyStatus.BREACH_BONUS * 3.0), "estados: tres Brechas suben el daño recibido")
	dummy.status.clear_all()
	dummy.health.heal(99999)
	life = dummy.health.current
	dummy.take_hit(100, origin, 0.0, false)
	var plain := life - dummy.health.current
	combat.apply_status(dummy, K.BREACH, 3)
	life = dummy.health.current
	dummy.take_hit(100, origin, 0.0, false)
	_check(life - dummy.health.current > plain, "estados: con Brecha un golpe quita más (%d frente a %d)" % [life - dummy.health.current, plain])
	dummy.status.clear_all()
	combat.apply_status(dummy, K.CHILL, 2)
	_check(dummy.status.speed_multiplier() < 0.8 and not dummy.status.is_frozen(), "estados: dos cargas de Escarcha frenan sin congelar")
	combat.apply_status(dummy, K.CHILL)
	_check(dummy.status.is_frozen() and dummy.is_stunned() and dummy.has_node(^"FrostShell"), "estados: la tercera carga congela, con su corona de hielo")
	_check(dummy.status.stacks(K.CHILL) == 0 and not combat.apply_status(dummy, K.CHILL), "estados: congelado no se le puede enfriar más")
	await _frames(100)
	_check(not dummy.status.is_frozen() and not dummy.has_node(^"FrostShell"), "estados: el hielo se va solo")
	combat.apply_status(dummy, K.CHILL, 3)
	_check(dummy.status.stacks(K.CHILL) == 2 and not dummy.status.is_frozen() and not dummy.is_stunned(), "estados: recién descongelado se le puede frenar, pero no congelar otra vez (%d cargas)" % dummy.status.stacks(K.CHILL))
	combat.afflict(dummy, -1, 0, 1.0)
	_check(dummy.status.is_frozen(), "estados: una habilidad que congela lo hace también en esa pausa")
	# Un jefe los resiste a medias.
	var boss_data := other.data.duplicate() as EnemyData
	boss_data.rank = EnemyData.Rank.BOSS
	var normal_data := other.data
	other.data = boss_data
	combat.apply_status(other, K.BREACH, 3)
	_check(is_equal_approx(other.status.damage_taken_multiplier(), 1.0 + EnemyStatus.BREACH_BONUS * 3.0 * EnemyStatus.BOSS_RESIST), "estados: un jefe resiste la Brecha a medias")
	other.data = normal_data
	other.status.clear_all()
	dummy.status.clear_all()
	# Dos estados, un hielo y lo que dura la pausa de la Escarcha: se espera a que no quede nada.
	await _frames(450)

	# --- Reglas (golpes del héroe de verdad, por PlayerCombat.deal_damage) ---
	var basic := func(target: Enemy) -> int: return combat.deal_damage(target, 1.0, 0.0, player.global_position)
	var skill_hit := func(target: Enemy) -> int: return combat.deal_damage(target, 1.0, 0.0, player.global_position, -1, true)
	var rules := player.sendas

	await _senda_setup(player, &"arcane_staff", [&"st_ascua_rule"])
	_check(rules.current_id() == SendaRules.ASCUA, "Ascua: activa con el bastón")
	basic.call(dummy)
	_check(dummy.status != null and dummy.status.has(K.BURN), "Ascua: el golpe básico quema")
	dummy.status.clear_all()
	skill_hit.call(dummy)
	_check(dummy.status.has(K.BURN), "Ascua: las habilidades también queman")
	dummy.status.clear_all()

	await _senda_setup(player, &"arcane_staff", [&"st_escarcha_rule"])
	_check(rules.current_id() == SendaRules.ESCARCHA, "Escarcha: activa con el bastón")
	basic.call(dummy)
	basic.call(dummy)
	_check(dummy.status.stacks(K.CHILL) == 1, "Escarcha: dos golpes seguidos dan una sola carga (%d)" % dummy.status.stacks(K.CHILL))
	_check(is_equal_approx(rules.damage_multiplier(dummy, false), 1.0 + SendaRules.CHILLED_BONUS), "Escarcha: algo más de daño a un enfriado")
	for i in 2:
		await _frames(34)
		basic.call(dummy)
	_check(dummy.status.is_frozen(), "Escarcha: con la tercera carga el enemigo se congela")
	_check(is_equal_approx(rules.damage_multiplier(dummy, false), 1.0 + SendaRules.FROZEN_BONUS), "Escarcha: más daño a un congelado")
	_check(is_equal_approx(rules.damage_multiplier(other, false), 1.0), "Escarcha: sin congelar, daño normal")
	await _senda_setup(player, &"hunter_bow", [&"st_escarcha_rule"])
	_check(rules.current() == null, "sendas: la del bastón no vale con el arco")
	dummy.status.clear_all()
	# El muñeco sigue aturdido por el hielo: se espera, o contaría como «aturdido» en el Juicio.
	await _frames(110)

	await _senda_setup(player, &"knight_sword", [&"sw_baluarte_rule"])
	_check(rules.current_id() == SendaRules.BALUARTE and rules.block_bonus() > 0.0, "Baluarte: activa, con más bloqueo")
	player.health.take_damage(player.health.max_health / 2)
	_clear_iframes(player)
	var hero_life := player.health.current
	dummy.health.heal(99999)
	life = dummy.health.current
	rules.on_block(dummy.global_position)
	_check(player.health.current > hero_life, "Baluarte: bloquear cura")
	_check(dummy.health.current < life, "Baluarte: bloquear devuelve el golpe")

	await _senda_setup(player, &"knight_sword", [&"sw_juicio_rule"])
	_check(rules.current_id() == SendaRules.JUICIO and not rules.sentence_ready(), "Juicio: activa, sin Sentencia")
	rules.on_block(dummy.global_position)
	_check(rules.sentence_ready() and rules.charge() == Vector2i(1, 1), "Juicio: bloquear carga la Sentencia")
	_check(is_equal_approx(rules.damage_multiplier(dummy, true), 1.0), "Juicio: la Sentencia no vale para habilidades")
	_check(is_equal_approx(rules.damage_multiplier(dummy, false), 1.0 + SendaRules.SENTENCE_BONUS), "Juicio: el golpe cargado pega el doble")
	basic.call(dummy)
	_check(not rules.sentence_ready(), "Juicio: el golpe gasta la Sentencia")
	dummy.stun(1.0)
	_check(is_equal_approx(rules.damage_multiplier(dummy, false), 1.0 + SendaRules.STUNNED_BONUS), "Juicio: más daño a un aturdido")
	await _frames(70)

	await _senda_setup(player, &"greatsword", [&"gs_furia_rule"])
	_check(rules.current_id() == SendaRules.FURIA and is_equal_approx(rules.damage_multiplier(dummy, false), 1.0), "Furia: con la vida entera, daño normal")
	player.health.take_damage(roundi(player.health.max_health * 0.6))
	_clear_iframes(player)
	_check(is_equal_approx(rules.damage_multiplier(dummy, false), 1.0 + SendaRules.FURY_MAX), "Furia: con poca vida, el tope de daño")
	rules.tick(0.0)
	_check(rules._raging and player.model._hand_meshes()[0].material_overlay != null, "Furia: bajo la mitad de vida el mandoble late en rojo")
	hero_life = player.health.current
	basic.call(dummy)
	_check(player.health.current > hero_life, "Furia: bajo la mitad de la vida, el básico cura")

	await _senda_setup(player, &"greatsword", [&"gs_coloso_rule"])
	_check(rules.current_id() == SendaRules.COLOSO, "Coloso: activa con el mandoble")
	basic.call(dummy)
	_check(dummy.status.stacks(K.BREACH) == 1, "Coloso: el básico abre una Brecha")
	skill_hit.call(dummy)
	_check(dummy.status.stacks(K.BREACH) == 1, "Coloso: las habilidades no abren Brecha por sí solas")
	dummy.status.clear_all()

	await _senda_setup(player, &"twin_daggers", [&"dg_veneno_rule"])
	_check(rules.current_id() == SendaRules.VENENO, "Veneno: activa con las dagas")
	for i in 3:
		basic.call(dummy)
	_check(dummy.status.stacks(K.POISON) == 3, "Veneno: cada básico da una carga (%d)" % dummy.status.stacks(K.POISON))
	dummy.health.heal(99999)
	life = dummy.health.current
	var dealt: int = skill_hit.call(dummy)
	_check(dummy.status.stacks(K.POISON) == 0, "Veneno: una habilidad gasta las cargas")
	_check(life - dummy.health.current > dealt, "Veneno: la detonación hace daño aparte (%d con un golpe de %d)" % [life - dummy.health.current, dealt])
	# Un segundo golpe de la misma habilidad no vuelve a detonar lo que se acaba de poner.
	combat.apply_status(dummy, K.POISON, 3)
	skill_hit.call(dummy)
	_check(dummy.status.stacks(K.POISON) == 3, "Veneno: no se detona dos veces seguidas al mismo enemigo")
	await _frames(70)
	skill_hit.call(dummy)
	_check(dummy.status.stacks(K.POISON) == 0, "Veneno: pasado un segundo, vuelve a detonar")
	dummy.status.clear_all()

	await _senda_setup(player, &"twin_daggers", [&"dg_sombra_rule"])
	_check(rules.current_id() == SendaRules.SOMBRA and not rules.shadow_ready(), "Sombra: activa, sin golpe preparado")
	rules.on_dodge()
	_check(rules.shadow_ready() and is_equal_approx(rules.crit_bonus(dummy, false), 1.0), "Sombra: rodar prepara un crítico seguro")
	_check(is_equal_approx(rules.crit_bonus(dummy, true), 0.0), "Sombra: no vale para habilidades")
	var crits := [0]
	var count_crit := func(_enemy: Enemy, critical: bool, _killed: bool) -> void: crits[0] += 1 if critical else 0
	combat.hit_dealt.connect(count_crit)
	basic.call(dummy)
	combat.hit_dealt.disconnect(count_crit)
	_check(crits[0] == 1 and not rules.shadow_ready(), "Sombra: el golpe es crítico y gasta la carga")

	await _senda_setup(player, &"hunter_bow", [&"bw_halcon_rule"])
	_check(rules.current_id() == SendaRules.HALCON, "Halcón: activa con el arco")
	for i in 7:
		basic.call(dummy)
	_check(rules.focus_stacks() == SendaRules.FOCUS_MAX, "Halcón: cinco flechas seguidas llenan el Ojo (%d)" % rules.focus_stacks())
	_check(is_equal_approx(rules.damage_multiplier(dummy, true), 1.0 + SendaRules.FOCUS_PER_STACK * SendaRules.FOCUS_MAX), "Halcón: todo tu daño a ese enemigo sube")
	_check(is_equal_approx(rules.damage_multiplier(other, false), 1.0), "Halcón: a otro enemigo, daño normal")
	basic.call(other)
	_check(rules.focus_stacks() == 1, "Halcón: cambiar de enemigo lo reinicia")

	await _senda_setup(player, &"hunter_bow", [&"bw_zarza_rule"])
	_check(rules.current_id() == SendaRules.ZARZA, "Zarza: activa con el arco")
	other.health.heal(99999)
	life = other.health.current
	for i in SendaRules.THORN_EVERY - 1:
		basic.call(dummy)
	_check(not dummy.is_stunned() and other.health.current == life, "Zarza: las tres primeras flechas son normales (aturdido %s · vida del otro %d → %d · cargas %s)" % [dummy.is_stunned(), life, other.health.current, rules.charge()])
	basic.call(dummy)
	_check(dummy.is_stunned(), "Zarza: la cuarta flecha enraíza")
	_check(other.health.current < life, "Zarza: y daña a los de alrededor")
	await _frames(70)

	# --- Remate del arco: la Flecha cargada daña lo que atraviesa, a cualquier distancia.
	# (v1.0: sólo miraba cada 9 m de vuelo y pasaba por encima del enemigo sin tocarlo.) ---
	for bow_id: StringName in [&"hunter_bow", &"ivy_bow"]:
		await _senda_setup(player, bow_id, [])
		var bow := player.equipment.get_weapon_data()
		var aside := Vector3(-1, 0, 0)
		for distance: float in [3.0, 6.0, 8.5]:
			var mark := _dummy_at(main, origin + aside * distance)
			var behind := _dummy_at(main, origin + aside * (distance + 1.5))
			await _frames(3)
			var before := mark.health.current
			var before_behind := behind.health.current
			MagicProjectile.launch(combat, bow.finisher.projectile, origin + aside * 0.5, aside, bow.finisher.damage_multiplier, 0.0, CharacterStats.DamageKind.PHYSICAL)
			await _frames(40)
			_check(mark.health.current < before, "%s: el remate (%s) daña a un enemigo a %.1f m (%d → %d)" % [bow.display_name, bow.finisher.display_name, distance, before, mark.health.current])
			_check(behind.health.current < before_behind, "%s: y atraviesa hasta el de detrás, a %.1f m" % [bow.display_name, distance + 1.5])
			mark.queue_free()
			behind.queue_free()
			await _frames(2)

	# --- Guardia (v1.0): la defensa del caballero suma daño, en golpes de verdad ---
	# Sin nombrar aquí la clase de la pasiva: con sólo citarla en este script, la carga en
	# hilos del arranque de esta prueba no termina (ya pasaba antes de la v1.0; la pantalla
	# de carga del juego no la cita y carga en 2 s).
	for sword_id: StringName in [&"knight_sword", &"antler_aegis"]:
		await _senda_setup(player, sword_id, [])
		var guard := player.equipment.get_weapon_data().passive
		var per_point: float = guard.get(&"damage_per_defense") if guard and guard.get(&"damage_per_defense") != null else 0.0
		var defense := player.stats.get_value(Stat.DEFENSE)
		var guard_rule := 1.0 + defense * per_point
		_check(per_point > 0.0 and absf(guard.damage_multiplier(combat) - guard_rule) < 0.001 and guard_rule > 1.0,
				"%s: la Guardia multiplica el daño por la defensa (%.0f de defensa, ×%.3f)" % [sword_id, defense, guard_rule])
		var guard_dummy := _dummy_at(main, origin + Vector3(-2, 0, 0))
		await _frames(3)
		# El golpe más flojo de una tanda es uno sin crítico: se comparan ésos. Golpes de
		# ×10 para que el redondeo a enteros no mueva la proporción.
		var weakest_hit := func() -> int:
			var least := 1 << 30
			for i in 14:
				least = mini(least, combat.deal_damage(guard_dummy, 10.0, 0.0, player.global_position))
			return least
		var bare_hit: int = weakest_hit.call()
		player.stats.set_source(&"smoke_guard", [StatModifier.make(Stat.DEFENSE, 80.0)])
		var raised_rule := 1.0 + (defense + 80.0) * per_point
		var armored_hit: int = weakest_hit.call()
		player.stats.clear_source(&"smoke_guard")
		var hit_ratio := float(armored_hit) / maxf(1.0, float(bare_hit))
		_check(absf(hit_ratio - raised_rule / guard_rule) < 0.015, "%s: con 80 de defensa más, el golpe sube lo que dice la regla (%d → %d, ×%.3f; regla ×%.3f)" % [sword_id, bare_hit, armored_hit, hit_ratio, raised_rule / guard_rule])
		_check(absf(guard.damage_multiplier(combat) - guard_rule) < 0.001, "%s: y al quitarla vuelve a lo de antes" % sword_id)
		guard_dummy.queue_free()
		await _frames(2)
	await _senda_setup(player, &"greatsword", [])
	var other_defense := player.stats.get_value(Stat.DEFENSE)
	player.stats.set_source(&"smoke_guard", [StatModifier.make(Stat.DEFENSE, 80.0)])
	_check(is_equal_approx(player.equipment.get_weapon_data().passive.stat_damage_multiplier(player.stats), 1.0) and player.stats.get_value(Stat.DEFENSE) > other_defense,
			"Guardia: con otra arma la defensa no da daño")
	player.stats.clear_source(&"smoke_guard")

	# --- Formas: la habilidad cambia sola y se puede lanzar ---
	var forms := [
		[&"knight_sword", &"sw_shield_wall", &"sw_baluarte", "Muro de espinas"], [&"knight_sword", &"sw_shield_wall", &"sw_juicio", "Veredicto"],
		[&"greatsword", &"gs_rising_cleave", &"gs_furia", "Tajo sangriento"], [&"greatsword", &"gs_rising_cleave", &"gs_coloso", "Tajo del coloso"],
		[&"twin_daggers", &"dg_blade_fan", &"dg_veneno", "Abanico ponzoñoso"], [&"twin_daggers", &"dg_blade_fan", &"dg_sombra", "Abanico de sombras"],
		[&"arcane_staff", &"st_frost_nova", &"st_ascua", "Nova ígnea"], [&"arcane_staff", &"st_frost_nova", &"st_escarcha", "Nova glacial"],
		[&"hunter_bow", &"bw_frost_arrow", &"bw_halcon", "Flecha de halcón"], [&"hunter_bow", &"bw_frost_arrow", &"bw_zarza", "Flecha de zarza"],
	]
	for entry: Array in forms:
		var senda_id: StringName = entry[2]
		var skill_node := StringName("%s_skill_%s" % [String(senda_id).get_slice("_", 0), String(entry[1]).substr(3)])
		await _senda_setup(player, entry[0], [skill_node, StringName("%s_rule" % senda_id), StringName("%s_form1" % senda_id)])
		var data := player.equipment.get_weapon_data()
		_check(progression.select_skill(data.style, 0, entry[1]) == "", "%s: se pone su habilidad" % entry[3])
		var shaped := player.skills.get_skill(PlayerSkill.Slot.SECONDARY)
		var senda := progression.catalog.senda(senda_id)
		_check(shaped.display_name == entry[3] and shaped.form_senda == senda_id and shaped.color == senda.color, "%s: la habilidad cambia sola, con el color de su senda" % entry[3])
		for target: Enemy in [dummy, other]:
			target.health.heal(99999)
			if target.status:
				target.status.clear_all()
		dummy.global_position = origin + Vector3(0, 0, 2.0)
		other.global_position = origin + Vector3(1.2, 0, 2.4)
		player.global_position = origin
		player.facing = Vector3(0, 0, 1)
		player.combat.target = dummy
		life = dummy.health.current
		hero_life = player.health.current
		if senda_id == &"gs_furia":
			player.health.take_damage(player.health.max_health / 2)
			_clear_iframes(player)
			hero_life = player.health.current
		player.request_skill(PlayerSkill.Slot.SECONDARY)
		var fields := 0
		var froze := false
		var rooted := false
		for i in 110:
			fields = maxi(fields, current_scene.get_children().filter(func(node: Node) -> bool: return node is LingeringField).size())
			froze = froze or (dummy.status != null and dummy.status.is_frozen())
			rooted = rooted or dummy.is_stunned()
			await physics_frame
		_check(player.skills.get_cooldown_left(PlayerSkill.Slot.SECONDARY) > 0.0, "%s: se lanza" % entry[3])
		_check(dummy.health.current < life, "%s: golpea" % entry[3])
		match senda_id:
			&"sw_baluarte":
				_check(rules.thorns_active(), "Muro de espinas: las espinas duran con el muro")
				dummy.health.heal(99999)
				_clear_iframes(dummy)
				_clear_iframes(player)
				var thorn_life := dummy.health.current
				player.receive_hit(5, dummy.global_position, 0.0)
				_check(dummy.health.current < thorn_life, "Muro de espinas: el golpe recibido vuelve contra quien lo dio (%d → %d)" % [thorn_life, dummy.health.current])
			&"sw_juicio":
				_check(rules.sentence_ready(), "Veredicto: deja la Sentencia cargada")
			&"gs_furia":
				_check(player.health.current > hero_life, "Tajo sangriento: cura al golpear")
			&"gs_coloso":
				_check(dummy.status != null and dummy.status.stacks(K.BREACH) == 3, "Tajo del coloso: deja tres Brechas")
			&"dg_veneno":
				_check(dummy.status != null and dummy.status.stacks(K.POISON) >= 3, "Abanico ponzoñoso: deja al menos tres cargas de Veneno (%d)" % (dummy.status.stacks(K.POISON) if dummy.status else 0))
			&"dg_sombra":
				_check(rules.shadow_ready(), "Abanico de sombras: deja listo el golpe desde la sombra")
			&"st_ascua":
				_check(fields >= 1 and not froze and dummy.status != null and dummy.status.has(K.BURN), "Nova ígnea: brasas en el suelo, quema y no congela")
			&"st_escarcha":
				_check(froze, "Nova glacial: congela")
			&"bw_halcon":
				_check(rules.focus_stacks() == SendaRules.FOCUS_MAX and not froze, "Flecha de halcón: llena el Ojo y no congela")
			&"bw_zarza":
				_check(fields >= 1 and rooted and not froze, "Flecha de zarza: enraíza y deja un zarzal")
		for i in 300:
			if not player.skills.is_active():
				break
			await physics_frame
	# Sin el nodo de forma, la habilidad es la de siempre.
	await _senda_setup(player, &"arcane_staff", [&"st_skill_frost_nova", &"st_ascua_rule"])
	progression.select_skill(WeaponData.Style.STAFF, 0, &"st_frost_nova")
	_check(player.skills.get_skill(PlayerSkill.Slot.SECONDARY).display_name == "Nova de escarcha", "formas: sin su nodo, la habilidad no cambia")

	await _check_execution_lands(main, player, dummy)
	player.global_position = origin

	# Se deja todo como estaba.
	for i in 320:
		if current_scene.get_children().filter(func(node: Node) -> bool: return node is LingeringField).is_empty():
			break
		await physics_frame
	dummy.queue_free()
	other.queue_free()
	progression.loadout.restore(saved_skills)
	progression.profile.talents = saved_talents
	progression.profile.bonus_talent_points -= 100
	progression.talents.changed.emit()
	if saved_weapon != &"":
		progression.equip_weapon(saved_weapon)
	player.clear_buffs()
	player.skills.reset()
	player.health.heal(99999)
	await _frames(4)
	# Ya sin los muñecos: un enemigo no rodea a otro enemigo, sólo el decorado.
	await _check_enemies_go_around(main, player, origin)
	player.global_position = origin
	await _frames(2)
	(main.get_node("EnemySpawner") as Node).process_mode = Node.PROCESS_MODE_INHERIT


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
	var spore := EnemyProjectile.fire(caster, caster.global_position, Vector3(0, 0, -1))
	var caster_life := caster.health.current
	MagicProjectile.launch(player.combat, staff.projectile, player.global_position + Vector3(0, 0, 0.6), Vector3(0, 0, 1), 1.0, 0.0, CharacterStats.DamageKind.MAGIC)
	# Se sigue la espora en sí (antes se miraba la vida del héroe, y cualquier otro daño
	# en esos dos segundos hacía fallar la comprobación).
	var spore_min_z := INF
	for i in 120:
		if is_instance_valid(spore):
			spore_min_z = minf(spore_min_z, spore.global_position.z)
		await process_frame
	_check(not is_instance_valid(spore) and spore_min_z > 1.5, "la espora enemiga no atraviesa la columna (llega a z=%.1f)" % spore_min_z)
	_check(caster.health.current == caster_life, "el disparo del bastón no atraviesa la columna")
	# Sin obstáculos sí impactan.
	player.global_position = Vector3(0, player.global_position.y, -2.0)
	caster.global_position = Vector3(0, caster.global_position.y, 4.0)
	await _frames(2)
	_clear_iframes(player)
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
	# Guías (v0.51.0): apagadas en toda la prueba salvo en _check_guides, para que su
	# pausa no se cruce con lo que se comprueba.
	Guides.enabled = false
	GameSession.use_storage(SAVE_DIR)
	GameSession.get_storage().delete_all()
	# Ajustes aparte: no tocar los del usuario.
	DirAccess.remove_absolute(SAVE_DIR + "/settings.cfg")
	GameSettings.use_path(SAVE_DIR + "/settings.cfg")

	# 0. Pantalla de carga: al terminar espera al botón «Comenzar».
	change_scene_to_file("res://scenes/boot/loading.tscn")
	var loading := await _wait_scene(func(node: Node) -> bool: return node is LoadingScreen) as LoadingScreen
	if loading == null:
		_abort("se abre la pantalla de carga")
		return
	# La carga va en un hilo: se espera por reloj (con --fixed-fps los fotogramas vuelan).
	var load_deadline := Time.get_ticks_msec() + 30000
	while not loading.is_ready_to_start() and Time.get_ticks_msec() < load_deadline:
		await process_frame
	_check(loading.is_ready_to_start() and loading.start_button != null, "al terminar la carga aparece «Comenzar»")
	await _frames(30)
	_check(current_scene == loading, "no entra sola: espera al jugador")
	loading.start_button.pressed.emit()
	await _frames(5)
	var slots := loading.slot_screen
	_check(slots != null and slots.get_card(1) != null and slots.get_card(3) != null, "«Comenzar» abre las tres partidas")
	if slots:
		var empty := slots.get_card(1).find_child("Play", true, false) as Button
		_check(empty != null and empty.text == "Nueva partida", "una ranura vacía ofrece «Nueva partida»")
		empty.pressed.emit()

	# 1. Sin héroe, el juego manda a la creación.
	var creation := await _wait_scene(func(node: Node) -> bool: return node is CharacterCreation) as CharacterCreation
	if creation:
		creation.select_look("barbarian")
		var affinity := creation.find_child("Affinity", true, false) as Label
		_check(affinity != null and affinity.text.contains("Mandoble"), "al elegir clase se ve su afinidad (%s)" % (affinity.text if affinity else "—"))
	if creation == null:
		_abort("sin héroe guardado se abre la creación de personaje")
		return
	_check(true, "sin héroe guardado se abre la creación de personaje")
	creation.select_look("ranger")
	_check(creation.get_look() == "ranger", "se elige personaje en la creación")
	creation.select_beard(&"full")
	_check(creation.get_style().beard == &"full", "el héroe puede llevar barba")
	creation.select_sex(CharacterProfile.Sex.FEMALE)
	_check(creation.get_style().beard == &"none" and not (creation.find_child("Beard", true, false) as Control).visible, "la heroína no lleva barba ni ve sus opciones")
	creation.select_hair(&"long")
	creation.select_hair_color(&"platinum")
	_check(creation.get_style().hair == &"long" and creation.get_style().hair_color == &"platinum", "peinado y color se eligen aparte")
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
	_check(player.progression.at_base == (main.location == StoryProgress.PLAZA), "reiniciar y cambiar de set sólo en la Plaza")
	# El arma sólo se cambia fuera de combate; la prueba cambia de arma entre enemigos.
	main.set("weapon_lock", false)
	_check(player.progression.profile.display_name == "Lyra", "el jugador es el héroe creado")
	var saved_style := player.progression.profile.get_style()
	_check(player.progression.profile.sex == CharacterProfile.Sex.FEMALE and saved_style.hair == &"long" and saved_style.hair_color == &"platinum" and HeroAppearance.for_profile(player.progression.profile).display_name == "Exploradora", "se guardan sexo, peinado y color, y la clase va en femenino")
	_check(player.progression.profile.look == "ranger", "el perfil guarda la clase elegida")
	_check(player.model.wears_part("Ranger_Body"), "lleva la ropa de su clase")
	_check(player.progression.profile.level == 1, "empieza en el nivel 1")
	_check(GameSession.get_storage().has_save(), "el perfil se guarda al crearlo")
	# Historia: un héroe nuevo empieza con lo básico; Lumo abre lo demás poco a poco.
	var story := player.progression.story
	var hud0 := main.get_node("HUD") as Hud
	_check(not hud0.skill_button.visible and not hud0.main_skill_button.visible, "sin habilidades al empezar (las abre la historia)")
	var fresh_menu := GameMenu.new()
	fresh_menu.story = story
	_check(not fresh_menu.is_available(GameMenu.SHOP) and not fresh_menu.is_available(GameMenu.TALENTS) and fresh_menu.is_available(GameMenu.QUESTS), "el menú sólo enseña lo abierto")
	fresh_menu.free()
	var clearing := main.get("arena") as ClearingBuilder
	_check(main.get("in_prologue") and clearing != null and player.global_position.distance_to(clearing.player_start()) < 1.0, "un héroe nuevo llega por el portal del claro (prólogo)")
	_check(not clearing.portal.enabled and clearing.secret_spots().is_empty(), "el portal está apagado y el claro no tiene secretos de la arena")
	for i in 400:
		if story.is_active(&"prologue_arrival"):
			break
		await process_frame
	await _frames(3)
	_check(story.is_active(&"prologue_arrival") and hud0.dialogue.is_talking() and paused, "Lumo presenta la primera misión (pausa)")
	_check(hud0.quest_tracker.objective == "Derrota a los apagados", "el seguimiento muestra el paso de la misión")
	hud0.dialogue.skip_all()
	await process_frame
	_check(not paused, "al acabar el diálogo sigue el juego")
	# v0.84.0: los grupos del prólogo salen de uno en uno.
	var prologue_spawner: EnemySpawner = main.get("spawner")
	for i in 900:
		if prologue_spawner.camp_alive_count() > 0:
			break
		await process_frame
	_check(prologue_spawner.camp_alive_count() == 2 and prologue_spawner.camps_waiting() == prologue_spawner.camps.size() - 1, "prólogo: primero sale un solo grupo (%d vivos, %d esperando)" % [prologue_spawner.camp_alive_count(), prologue_spawner.camps_waiting()])
	story.notify(QuestObjective.Type.KILL, &"", 3)
	_check(story.step_of(story.tracked()) == 1 and hud0.quest_tracker.objective == "Usa el truco de tu arma", "la misión pasa al siguiente paso")
	hud0.dialogue.skip_all()
	# Prólogo de corrido: el Guardián de gel (jefe del prólogo desde la v0.51.0) y el portal se enciende.
	# (Sin la XP de las misiones: el resto de la prueba cuenta desde el nivel 1.)
	for quest in story.catalog.quests:
		quest.reward_xp = 0
	story.notify(QuestObjective.Type.USE_SKILL, &"secondary")
	story.notify(QuestObjective.Type.DEFEAT_BOSS, &"gel_guard")
	_check(story.is_unlocked(StoryFeatures.MAIN_SKILL), "el golpe fuerte está abierto al acabar el prólogo")
	_check(story.is_active(&"prologue_portal") and story.is_unlocked(StoryFeatures.TALENTS) and not clearing.portal.enabled, "el Guardián abre los talentos (el portal espera a la primera luz)")
	# Primera luz: vuela al farol, vuelve el color y se enciende el portal.
	for i in 900:
		hud0.dialogue.skip_all()
		if clearing.portal.enabled:
			break
		await process_frame
	_check(clearing.restored and clearing.portal.enabled, "la primera luz devuelve el color al claro y enciende el portal")
	hud0.dialogue.skip_all()
	await _frames(2)
	player.global_position = clearing.portal.global_position + Vector3(1.5, 0, 1.5)
	clearing.portal.interact(player)
	await _frames(2)
	hud0.dialogue.skip_all()
	var old_main_id := main.get_instance_id()
	var plaza := await _wait_scene(func(node: Node) -> bool: return node.name == "Main" and node.get_instance_id() != old_main_id, 400)
	_check(plaza != null and not plaza.get("in_prologue") and not (plaza.get("arena") is ClearingBuilder) and story.is_unlocked(StoryFeatures.FORGE), "al cruzar el portal se llega a la Plaza (forja abierta)")
	if plaza == null:
		_abort("se llega a la Plaza")
		return
	main = plaza
	await _frames(5)
	player = main.get_node("Player") as Player
	hud0 = main.get_node("HUD") as Hud
	story = player.progression.story
	for i in 300:
		if story.is_active(&"arena_bram"):
			break
		await process_frame
	_check(story.is_active(&"arena_bram") and hud0.quest_tracker.objective == "Habla con Bram en la forja", "en la Plaza, Lumo manda a ver a Bram")
	hud0.dialogue.skip_all()
	# El resto de la prueba usa todas las funciones: se abren y se cierran las misiones.
	story.unlock_all()
	for quest in story.catalog.quests:
		story.profile.story["active"].erase(String(quest.id))
		story.profile.story["done"][String(quest.id)] = true
	story.changed.emit()
	await process_frame
	_check(hud0.skill_button.visible and hud0.main_skill_button.visible, "con la historia abierta se ven las habilidades")
	# Plaza en calma: sólo muñecos; nunca salen enemigos y golpear no da nada.
	var dummies := get_nodes_in_group(&"enemies").filter(func(e: Node) -> bool: return e is Enemy and (e as Enemy).data.id == &"training_dummy")
	_check(dummies.size() == 3 and main.spawner.paused and main.practice and player.practice, "la Plaza está en calma con 3 muñecos de entrenamiento")
	var dummy := dummies[0] as Enemy
	var style := player.equipment.get_weapon_data().style
	var mastery_before := player.progression.mastery.xp(style)
	var xp_before := player.progression.profile.xp
	dummy.take_hit(99999, dummy.global_position + Vector3(1, 0, 0), 0.0, false)
	player.call("_on_enemy_hit", dummy, false)
	await _frames(2)
	_check(dummy.is_alive() and dummy.health.current >= 1, "un muñeco no cae ni con un golpe enorme")
	_check(player.progression.mastery.xp(style) == mastery_before and player.progression.profile.xp == xp_before, "golpear muñecos no da maestría ni experiencia")
	await _frames(180)
	_check(get_nodes_in_group(&"enemies").filter(func(e: Node) -> bool: return (e as Enemy).data.id != &"training_dummy").is_empty(), "en la Plaza no salen enemigos")
	# El resto de la prueba necesita combate con recompensas: se abren a mano (sólo aquí).
	main.set_practice(false)
	main.spawner.paused = false
	_check(player.health.current == player.health.max_health and player.health.max_health == 120 + _gear_bonus(player, Stat.MAX_HEALTH), "vida completa calculada por CharacterStats (120 + equipo)")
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
	# v1.0: las nubecillas de un golpe de jefe van en una sola malla múltiple y se borran solas.
	var poofs_before := _count_named(current_scene, "Poof")
	CombatFX.boss_impact(player.global_position + Vector3(3, 0, 0), 2.5)
	await _frames(2)
	var poofs_now := _count_named(current_scene, "Poof")
	_check(poofs_now == poofs_before + 2, "el golpe de jefe pone sus nubes en dos mallas múltiples (%d → %d)" % [poofs_before, poofs_now])
	await _frames(70)
	_check(_count_named(current_scene, "Poof") == poofs_before, "las nubes del golpe de jefe se borran solas")

	for i in 300:
		if _real_enemy():
			break
		await physics_frame

	# 3. Experiencia derrotando enemigos (no los muñecos).
	var enemy := _real_enemy()
	var xp_reward := enemy.data.xp_reward
	enemy.take_hit(99999, enemy.global_position + Vector3(1, 0, 0), 0.0, false)
	await _frames(5)
	_check(player.progression.profile.xp == xp_reward, "derrotar un enemigo da %d XP" % xp_reward)
	player.progression.grant_xp(915)
	_check(player.level.level == 4, "puede subir varios niveles de golpe")
	_check(player.health.max_health == player.stats.get_int(Stat.MAX_HEALTH) and player.health.max_health == 165 + _gear_bonus(player, Stat.MAX_HEALTH), "la vida máxima sube con el nivel")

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
	await _check_hud(main, player, hud)
	await _check_joystick(player, hud)
	await _check_no_push(player)
	await _check_walls_block(player)
	await _check_terrace(main, player)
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
	sheet.talents_tab.open_path(TalentData.Path.SWORD_SHIELD)
	await process_frame
	await process_frame
	_check(sheet.talents_tab.is_in_branch() and sheet.talents_tab.find_child("*", true, false) != null, "se abre el árbol de la rama de espada y escudo")
	var max_before := player.health.max_health
	_check(player.progression.invest_talent(&"sw_g1") == "", "se invierte un punto en Piel curtida (general)")
	await process_frame
	await process_frame
	_check(player.health.max_health > max_before, "el talento aumenta la vida máxima del jugador")
	sheet.talents_tab.show_overview()
	sheet.show_tab(CharacterSheet.Tab.SETS)
	await process_frame
	var saved_set := sheet.sets_tab.save_into(-1)
	await process_frame
	_check(saved_set == 0 and sheet.sets_tab.visible and player.progression.sets.count() == 1, "se guarda un set desde la ficha")
	_check(sheet.sets_tab.find_child("Set0", true, false) != null, "la pestaña Sets muestra los huecos")
	player.progression.sets.remove(0)
	sheet.show_tab(CharacterSheet.Tab.TALENTS)
	# La mochila empieza vacía: se simula un botín con dagas y una cota rara.
	var bonus := LootRoll.Drop.new()
	bonus.gold = 30
	bonus.gear.append(GearItem.create(&"twin_daggers"))
	bonus.gear.append(GearItem.create(&"chain_mail", WeaponQuality.Grade.RARE))
	var gold_before := player.progression.wallet.gold()
	_check(player.progression.collect_loot(bonus).size() == 2, "el botín entra en la mochila")
	hud.show_loot(bonus, bonus.gear)
	sheet.show_tab(CharacterSheet.Tab.EQUIPMENT)
	await process_frame
	var gear := sheet.equipment_tab
	_check(player.progression.wallet.gold() == gold_before + 30 and gear.wallet_bar.entries()[0][2] == player.progression.wallet.gold(), "el oro se ve en Equipo")
	_check(gear.visible and gear.get_slot_tile(GearSlot.Slot.WEAPON).item != null and gear.get_bag_tiles().size() > 0, "Equipo muestra las ranuras y la mochila")
	player.progression.wallet.add_material(&"iron_ore", 3)
	gear.set_bag_view(EquipmentTab.BagView.MATERIALS)
	await process_frame
	await process_frame
	var material_tiles := gear.get_material_tiles()
	_check(material_tiles.size() == MaterialCatalog.get_default().materials.size() and gear.wallet_bar.entries().size() <= 2, "los materiales tienen su sección (y no llenan la fila del oro)")
	gear.select_material(MaterialCatalog.get_default().find(&"iron_ore"))
	_check(gear.find_child("ItemName", true, false).text == "Mineral de hierro", "tocar un material enseña para qué sirve")
	gear.set_bag_view(EquipmentTab.BagView.GEAR)
	await process_frame
	await process_frame
	var mail_tile := _bag_tile(gear, &"chain_mail")
	var health_before := player.health.max_health
	var defense_before := player.stats.get_value(Stat.DEFENSE)
	if mail_tile:
		mail_tile.pressed.emit()
		var stats_text := (gear.find_child("ItemStats", true, false) as RichTextLabel).text
		_check(stats_text.contains("▲"), "al elegir la cota se compara con la túnica (%s)" % stats_text.replace("\n", " | "))
		_check(gear.equip_selected() == "", "se pone la cota de malla")
		await process_frame
		_check(player.stats.get_value(Stat.DEFENSE) != defense_before or player.health.max_health != health_before, "el equipo cambia las estadísticas del jugador")
		_check(player.model.worn_look(GearSlot.Slot.CHEST) == &"knight_mail" and player.model.wears_part("Knight_Body"), "la cota de malla se ve puesta en el héroe")
	var daggers_tile := _bag_tile(gear, &"twin_daggers")
	_check(daggers_tile != null, "las dagas están en la mochila")
	if daggers_tile:
		daggers_tile.pressed.emit()
		_check(gear.equip_selected() == "", "se equipan las dagas desde la mochila")
	await process_frame
	_check(player.equipment.get_weapon_data().variant_id == &"twin_daggers" and player.model.style == WeaponData.Style.DAGGERS, "el jugador lleva las dagas (modelo incluido)")
	# Candado (v1.0): la pieza elegida se guarda y deja de poder venderse.
	var keepsake := GearItem.create(&"iron_helm")
	player.progression.inventory.add(keepsake)
	await _frames(2)
	gear.select_bag_item(keepsake)
	var lock_button := gear.find_child("Lock", true, false) as Button
	var sell_button := gear.find_child("Sell", true, false) as Button
	_check(lock_button != null and lock_button.is_visible_in_tree() and gear.toggle_lock() and keepsake.locked and sell_button.disabled, "el candado guarda la pieza elegida y apaga «Vender»")
	_check(gear.sell_selected(true) == 0 and player.progression.inventory.owns(keepsake), "con candado no se vende")
	_check(not gear.toggle_lock() and not sell_button.disabled, "al quitarlo se puede vender otra vez")
	player.progression.inventory.remove_from_bag(keepsake)
	# Venta rápida (v1.0): de dos cascos de conjunto iguales vende uno y dice por qué se
	# queda el otro. Se cierra sin vender: las pruebas siguientes cuentan con la mochila.
	var twins: Array[GearItem] = [GearItem.create(&"stone_helm", WeaponQuality.Grade.COMMON, "", 4), GearItem.create(&"stone_helm")]
	for twin in twins:
		player.progression.inventory.add(twin)
	await _frames(2)
	# v1.0.1: con los tres botones (y el texto más largo) el panel de la pieza no se ensancha.
	if not gear._progression.inventory.bag.is_empty():
		gear.select_bag_item(gear._progression.inventory.bag[0])
		gear._sell.text = "¿Seguro? +160"
		await process_frame
		await process_frame
		var detail_side := gear.find_child("DetailColumn", true, false) as Control
		_check(gear._sell.visible and detail_side.size.x <= EquipmentTab.DETAIL_WIDTH + 1.0, "el panel de la pieza cabe con sus tres botones (%d)" % int(detail_side.size.x))
	var quick_sell := gear.open_quick_sell()
	await process_frame
	var offered := player.progression.quick_sell_items(WeaponQuality.Grade.COMMON)
	var kept_note := (quick_sell.find_child("Kept", true, false) as Label).text if quick_sell else ""
	_check(quick_sell != null and offered.has(twins[1]) and not offered.has(twins[0]) and kept_note.contains("mejor copia"), "la venta rápida vende la copia repetida de un casco de conjunto y guarda la mejor [%s]" % kept_note)
	if quick_sell:
		quick_sell.close()
	for twin in twins:
		player.progression.inventory.remove_from_bag(twin)
	await _frames(2)
	sheet.close()
	await process_frame
	var diary := hud.open_codex(CodexScreen.Section.DIARY)
	await process_frame
	_check(diary != null and diary.find_child("Milestones", true, false) != null and diary.find_child("Milestones", true, false).get_child_count() == 3, "el Diario enseña sus tres metas (50, 75 y 100 %)")
	if diary:
		diary.close()
		await process_frame
	var codex := hud.open_codex()
	await process_frame
	_check(codex != null and codex.weapons_tab.find_children("Weapon_*", "", true, false).size() == 5, "el Códice muestra las 5 armas")
	_check(codex.weapons_tab.find_child("EquipButton", true, false) == null, "en el Códice no se equipa: se hace en Equipo")
	var daggers_card := codex.weapons_tab.find_child("Weapon_twin_daggers", true, false)
	var locked := daggers_card.find_child("Variant_dance_extra", true, false) as Button if daggers_card else null
	_check(daggers_card and daggers_card.find_child("Mastery", true, false) != null and locked and locked.disabled, "la tarjeta muestra la maestría y la variante bloqueada")
	var daggers := WeaponData.Style.DAGGERS
	while player.progression.mastery.level(daggers) < 3:
		player.progression.grant_mastery_xp(daggers, float(player.progression.mastery.xp_to_next(daggers)))
	await process_frame
	await process_frame
	var still := codex.weapons_tab.find_child("Variant_dance_extra", true, false) as Button
	_check(still and still.disabled, "la maestría no abre la variante (prompt 5)")
	_check(hud.banner.visible, "subir de maestría se anuncia en el HUD")
	_learn_variant(player, daggers)
	codex.show_section(CodexScreen.Section.WEAPONS)
	await process_frame
	await process_frame
	var unlocked := codex.weapons_tab.find_child("Variant_dance_extra", true, false) as Button
	_check(unlocked and not unlocked.disabled, "con su talento la variante se puede elegir")
	if unlocked:
		unlocked.pressed.emit()
	await process_frame
	_check(player.skills.get_skill(PlayerSkill.Slot.SECONDARY).variant_id == &"dance_extra", "elegida desde el Códice, el botón usa Danza eterna")
	for section: int in CodexScreen.Section.values():
		codex.show_section(section)
		await process_frame
		_check(codex.find_child("*", true, false) != null, "el Códice abre la sección %d" % section)
	codex.close()
	await process_frame
	_check(not paused, "al cerrar la ficha se reanuda el juego")

	_check(not GameSession.is_dirty(), "atributos, talentos y arma se guardan al momento")

	# 4b. Cada arma: ataque básico y habilidad sobre un enemigo delante.
	for weapon_id: StringName in [&"knight_sword", &"greatsword", &"twin_daggers", &"hunter_bow", &"arcane_staff"]:
		await _try_weapon(player, weapon_id)

	# 4c. Hongo lanzaesporas y disparos frenados por obstáculos.
	await _check_ranged(main, player)

	# 4c1. Sendas de talentos (v1.0): estados, reglas del golpe básico y formas de habilidad.
	await _check_sendas(main, player)

	# 4c2. Jefe: aparece, ocupa la barra grande y su primera derrota da el arma avanzada.
	await _check_boss(main, player)
	await _check_root_boss(main, player)
	await _check_burrow(main, player)

	# 4d. Forja de Bram: se abre junto al yunque y sube de nivel lo puesto.
	await _check_forge(main, player)
	await _check_music_swap()
	# 4e. Guías paso a paso: resaltan, bloquean lo demás y salen una sola vez.
	await _check_guides(main, player)

	# 5. Guardado y recarga ("cerrar y abrir").
	_check(player.progression.wallet.gold() > 30, "derrotar enemigos da oro (%d)" % player.progression.wallet.gold())
	GameSession.save_blocking()
	var reloaded := SaveSystem.new(SAVE_DIR).load_profile()
	_check(reloaded.has_profile() and reloaded.profile.equipped_weapon == "arcane_staff", "el arma equipada se guarda")
	_check(reloaded.has_profile() and int(reloaded.profile.wallet.get("gold", 0)) == player.progression.wallet.gold(), "el oro se guarda")
	_check(reloaded.has_profile() and int(reloaded.profile.mastery.get("greatsword", {}).get("level", 1)) >= 3, "la maestría se guarda")
	_check(reloaded.has_profile() and reloaded.profile.level == player.progression.profile.level and reloaded.profile.level >= 4 and int(reloaded.profile.talents.get("sw_g1", 0)) == 1 and int(reloaded.profile.attributes.get("agility", 0)) == 4, "el progreso se recupera del disco (nivel %d, talentos %s, agi %s)" % [reloaded.profile.level, reloaded.profile.talents, reloaded.profile.attributes])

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
		found_retry = found_retry or (button as Button).text.strip_edges() in ["Reintentar", "Volver a la fogata", "Volver a la Plaza"]
	_check(found_retry, "aparece la pantalla de derrota con su botón de volver")
	var dead_scene := current_scene
	hud.restart_requested.emit()
	# Antes de recargar se tapa la pantalla con «Volviendo a la fogata» (v0.64.0).
	await _frames(2)
	_check(SceneTransition.is_covering(), "al reaparecer sale la cortina de carga")
	for i in 300:
		if current_scene != dead_scene and current_scene != null:
			break
		await physics_frame
	await _frames(10)
	var new_player := current_scene.get_node("Player") as Player
	_check(new_player != null and not new_player.health.is_dead, "el reinicio crea un jugador vivo")
	_check(new_player.level.level >= 4 and new_player.progression.talents.rank(&"sw_g1") == 1, "el reinicio conserva nivel y talentos")
	_check(new_player.equipment.get_weapon_data().variant_id == &"arcane_staff", "el reinicio conserva el arma")

	# 7. Ajustes y borrar partida.
	await _frames(30)
	await _check_forest()
	await _frames(30)
	await _check_temple()
	await _frames(30)
	await _check_tide(current_scene)
	await _check_world_travel()
	await _frames(30)
	var game_hud := current_scene.get_node("HUD") as Hud
	var menu := game_hud.open_menu()
	await process_frame
	menu.choose(GameMenu.SETTINGS)
	await process_frame
	var screens := game_hud.get_children().filter(func(node: Node) -> bool: return node is SettingsScreen)
	_check(screens.size() == 1 and paused, "desde el menú se abren los Ajustes y pausan")
	if screens.size() == 1:
		var settings := screens[0] as SettingsScreen
		(settings.get_control("vibration") as Button).pressed.emit()
		_check(not GameSettings.vibration and FileAccess.file_exists(SAVE_DIR + "/settings.cfg"), "apagar la vibración se guarda al momento")
		(settings.get_control("damage_numbers") as Button).pressed.emit()
		_check(not GameSettings.damage_numbers, "se pueden ocultar los números de daño")
		(settings.get_control("damage_numbers") as Button).pressed.emit()
		(settings.find_child("PlaytestLog", true, false) as Button).pressed.emit()
		var log_view := settings.find_child("LogView", true, false)
		_check(log_view != null and settings.log_text().length() > 20, "Ajustes enseña el registro de partida")
		(settings.find_child("CopyLog", true, false) as Button).pressed.emit()
		settings.close_log()
		(settings.find_child("DeleteSave", true, false) as Button).pressed.emit()
		_check(settings.is_confirming_delete() and GameSession.get_storage().has_save(), "el primer toque sólo pide confirmar")
		(settings.find_child("CancelDelete", true, false) as Button).pressed.emit()
		_check(not settings.is_confirming_delete() and GameSession.get_storage().has_save(), "cancelar no borra nada")
		(settings.find_child("DeleteSave", true, false) as Button).pressed.emit()
		(settings.find_child("ConfirmDelete", true, false) as Button).pressed.emit()
		var fresh := await _wait_scene(func(node: Node) -> bool: return node is CharacterCreation)
		_check(fresh != null and not paused, "tras borrar se vuelve a la creación de héroe")
		_check(not GameSession.get_storage().has_save() and not GameSession.has_hero(), "la partida queda borrada")
		var kept := ConfigFile.new()
		_check(kept.load(SAVE_DIR + "/settings.cfg") == OK and kept.get_value("feel", "vibration", true) == false, "los ajustes se conservan al borrar la partida")
	DirAccess.remove_absolute(SAVE_DIR + "/settings.cfg")
	GameSettings.use_path(GameSettings.DEFAULT_PATH)

	GameSession.get_storage().delete_all()
	print("\nSmoke: %s" % ("OK" if _failures.is_empty() else "%d fallos" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


## v1.0: los jefes llevan freno de ráfagas (BossGuard). Para matarlos de un golpe en la
## prueba se les quita.
func _unguard(enemy: Enemy) -> void:
	if enemy and is_instance_valid(enemy) and enemy.brain:
		enemy.brain.guard = null


## Mallas múltiples sueltas en la escena (las nubecillas de CombatFX.poof). Por tipo y no
## por nombre: dos con el mismo nombre en el mismo padre, Godot renombra la segunda.
func _count_named(root: Node, prefix: String) -> int:
	var total := 0
	for node: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		if node.get_parent() == root and (node.name.contains(prefix) or node.name.begins_with("@")):
			total += 1
	return total
