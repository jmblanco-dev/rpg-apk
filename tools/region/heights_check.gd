extends SceneTree
## Comprueba en el juego las reglas de las alturas (v1.0.2), con el bosque cargado:
##   1. Desde arriba no se golpea a quien está abajo, ni al revés; en el mismo nivel, sí.
##   2. Un enemigo sube la escalinata detrás del héroe.
##   3. La escala sube y baja con su acción, y un golpe a media subida devuelve al pie.
##   4. El enemigo que pierde al héroe por una escala se rinde y se cura.
##
##   Godot --headless --fixed-fps 60 --path . -s res://tools/region/heights_check.gd
##
## Sale con 1 si algo falla.

const SAVE_DIR := "user://tests/heights_check"

var _failed := 0
var _main: Node
var _player: Player


func _initialize() -> void:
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
	story.profile.story["active"].clear()
	story.set_location(RegionOne.FOREST)
	GameSession.save_now()
	Guides.enabled = false
	change_scene_to_file("res://scenes/main/main.tscn")
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["✓" if ok else "✗", what])
	if not ok:
		_failed += 1


func _wait(seconds: float) -> void:
	var frames := int(seconds * 60.0)
	for i in frames:
		_unpause()
		await physics_frame


## Una frase de Lumo o un aviso pausan el juego: el bot los pasa.
func _unpause() -> void:
	if paused and _main.has_node("HUD"):
		_main.get_node("HUD").dialogue.skip_all()
		if paused:
			# Una guía (la de los élites sale al ver el primero).
			Guides.enabled = false
			(_main.get_node("HUD/Guides") as Guides).skip()
		# La pantalla de capítulo completado (la partida de prueba tiene la historia hecha).
		for node in _main.get_node("HUD").get_children():
			if node is ChapterScreen:
				(node as ChapterScreen).close()


func _place(at: Vector3) -> void:
	_player.global_position = Vector3(at.x, Ground.height_at(at), at.z)
	_player.velocity = Vector3.ZERO


func _nearest_enemy(at: Vector3, rank: int = EnemyData.Rank.NORMAL) -> Enemy:
	var best: Enemy = null
	for node in get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy and enemy.is_alive() and enemy.data.rank == rank and not enemy.elite:
			if best == null or enemy.global_position.distance_to(at) < best.global_position.distance_to(at):
				best = enemy
	return best


func _run() -> void:
	for i in 120:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player") as Player
	if _main.has_node("HUD"):
		_main.get_node("HUD").dialogue.skip_all()
	_player.health.invulnerable = false
	var h := ForestLayout.CREST_HEIGHT
	var crest := ForestLayout.crest()
	var south := crest.ramp_rect(crest.ramps[1])
	var head := Vector3(south.get_center().x, 0, south.position.y - 1.2)
	var foot := Vector3(south.get_center().x, 0, south.end.y + 1.5)

	print("1 · Sólo se pelea en el mismo nivel")
	_place(Vector3(88, 0, -29))
	await _wait(2.5)
	var wolf := _nearest_enemy(_player.global_position)
	_check(wolf != null, "hay un enemigo de la Cresta")
	if wolf == null:
		quit(1)
		return
	_check(is_equal_approx(Ground.height_at(wolf.global_position), h), "vive arriba, a %.1f m" % wolf.global_position.y)
	# El héroe en el borde de arriba; el enemigo, al pie del talud, a 3 m en planta.
	var top_edge := Vector3(95, 0, -20.2)
	var below := Vector3(95, 0, -17.4)
	_place(top_edge)
	wolf.global_position = below
	await _wait(0.1)
	var life := wolf.health.current
	_check(not Ground.same_level(_player.global_position, wolf.global_position), "están en niveles distintos (%.1f y %.1f)" % [Ground.height_at(_player.global_position), Ground.height_at(wolf.global_position)])
	_check(_player.combat.deal_damage(wolf, 1.0, 0.0, _player.global_position) == 0 and wolf.health.current == life, "desde arriba no se le golpea")
	_check(TargetFinder.find_nearest(_player.global_position, get_nodes_in_group(&"enemies"), 6.0) != wolf, "ni se le apunta")
	_check(_player.combat.enemies_in_radius(_player.global_position, 6.0).find(wolf) < 0, "ni lo coge una habilidad en área")
	var hero_life := _player.health.current
	_check(not _player.receive_hit(10, wolf.global_position, 0.0) and _player.health.current == hero_life, "y él no golpea hacia arriba")
	wolf.global_position = Vector3(95, h, -22.5)
	await _wait(0.1)
	_check(_player.combat.deal_damage(wolf, 1.0, 0.0, _player.global_position) > 0, "arriba, juntos, sí")

	print("1b · Nada queda enterrado bajo la meseta")
	var buried: Array[String] = []
	for node in root.find_children("*", "Node3D", true, false):
		var body := node as Node3D
		if not (body is Interactable or body is MinimapMarker or body is RegionCampfire or body is Light3D):
			continue
		var at := body.global_position
		var up := ForestLayout.plateau_at(Vector2(at.x, at.z))
		if up > 0.0 and at.y < up - 0.3:
			buried.append("%s (y = %.1f)" % [body.get_path(), at.y])
	_check(buried.is_empty(), "interacciones, marcas, luces y fogatas, arriba: %s" % ", ".join(buried.slice(0, 12)))

	print("2 · Los enemigos suben la escalinata")
	wolf.global_position = foot
	wolf.stunned_left = 0.0
	_place(head)
	_player.health.invulnerable = true
	var climbed := false
	for i in 480:
		_unpause()
		await physics_frame
		if is_instance_valid(wolf) and wolf.global_position.y > h - 0.3:
			climbed = true
			break
	_check(climbed, "el enemigo llega arriba tras el héroe (y = %.1f)" % (wolf.global_position.y if is_instance_valid(wolf) else -1.0))
	_player.health.invulnerable = false

	print("2b · En la escalinata se pelea, también con habilidades de área")
	wolf = _nearest_enemy(head)
	if wolf:
		var mid := south.get_center()
		_place(Vector3(mid.x, 0, mid.y - 0.9))
		wolf.global_position = Ground.on(Vector3(mid.x + 0.4, 0, mid.y + 0.9))
		await physics_frame
		_check(absf(_player.global_position.y - wolf.global_position.y) > 0.5, "los dos en peldaños distintos (%.1f y %.1f)" % [_player.global_position.y, wolf.global_position.y])
		_check(_player.combat.enemies_in_radius(_player.global_position, 3.0).has(wolf), "un área del héroe lo alcanza")
		_check(_player.combat.deal_damage(wolf, 1.0, 0.0, _player.global_position) > 0, "y un golpe también")
		# Del pie de la escalinata al llano de arriba, con toda la subida en medio, no.
		_place(foot)
		wolf.global_position = Ground.on(head)
		await physics_frame
		_check(not _player.combat.enemies_in_radius(_player.global_position, 12.0).has(wolf), "del pie a lo alto, un área grande no llega")
		_unpause()

	print("3 · La escala")
	var ladder: Ladder = null
	for node in get_nodes_in_group(Ladder.GROUP):
		if (node as Ladder).dropped and (ladder == null or (node as Ladder).height < ladder.height):
			ladder = node
	_check(ladder != null, "hay escalas en el bosque (%d)" % get_nodes_in_group(Ladder.GROUP).size())
	if ladder:
		var low := ladder.to_global(ladder.foot_point())
		_place(low)
		await _wait(0.3)
		_check(is_zero_approx(Ground.height_at(low)), "su pie está en el suelo de abajo y libre")
		_check(ladder.foot.can_interact(_player) and not ladder.top.can_interact(_player), "abajo se ofrece subir, no bajar")
		ladder.foot.interact(_player)
		await _wait(2.5)
		_check(not _player.scripted and absf(_player.global_position.y - ladder.height) < 0.1 and is_equal_approx(Ground.height_at(_player.global_position), ladder.height), "sube al llano (y = %.2f)" % _player.global_position.y)
		_check(ladder.top.can_interact(_player) and not ladder.foot.can_interact(_player), "arriba se ofrece bajar")
		await _wait(0.5)
		_check(absf(_player.global_position.y - ladder.height) < 0.1, "y se queda arriba")
		ladder.top.interact(_player)
		await _wait(2.5)
		_check(not _player.scripted and absf(_player.global_position.y) < 0.1, "baja al pie (y = %.2f)" % _player.global_position.y)
		ladder.foot.interact(_player)
		await _wait(0.45)
		_check(_player.scripted, "a media subida no manda el jugador")
		_player.receive_hit(1, _player.global_position, 0.0)
		await _wait(0.4)
		_check(not _player.scripted and absf(_player.global_position.y) < 0.1, "un golpe lo devuelve al pie")

	print("4 · El enemigo que te pierde se rinde")
	wolf = _nearest_enemy(_player.global_position)
	if ladder and wolf:
		var low := ladder.to_global(ladder.foot_point())
		wolf.global_position = low + Vector3(1.5, 0, 1.5)
		_place(low)
		await _wait(0.5)
		_check(wolf.brain.find_player() == _player, "abajo, lo persigue")
		wolf.health.current = maxi(1, wolf.health.max_health / 2)
		_player.health.invulnerable = true
		ladder.foot.interact(_player)
		await _wait(2.0)
		_player.health.invulnerable = false
		_check(absf(_player.global_position.y - ladder.height) < 0.1, "el héroe sube")
		_check(wolf.brain.find_player() == _player, "al principio aún lo busca")
		await _wait(3.5)
		_check(wolf.brain.find_player() == null, "a los 3 s se rinde")
		_check(wolf.health.current == wolf.health.max_health, "y se cura")
		_check(wolf.global_position.y < 0.2, "sin haber subido")

	print("5 · La escala de cuerda de la cornisa del oeste")
	var rope: Ladder = null
	var miller: Ladder = null
	for node in get_nodes_in_group(Ladder.GROUP):
		var one := node as Ladder
		if one.rope:
			rope = one
		elif ForestLayout.MILL_LANDING.grow(1.0).has_point(Vector2(one.to_global(one.foot_point()).x, one.to_global(one.foot_point()).z)):
			miller = one
	_check(rope != null, "existe")
	if rope:
		var up := rope.to_global(rope.top_point())
		var down := rope.to_global(rope.foot_point())
		_check(is_equal_approx(Ground.height_at(up), ForestLayout.LEDGE_HEIGHT) and is_zero_approx(Ground.height_at(down)), "une la cornisa (%.1f) con el camino (%.1f)" % [Ground.height_at(up), Ground.height_at(down)])
		_check(not ForestLayout.blocked(Vector2(down.x, down.z), 0.4), "su pie cae en suelo libre")
		_place(down)
		await _wait(0.3)
		_check(not rope.dropped and not rope.foot.can_interact(_player), "recogida, desde abajo no se puede subir")
		_place(up)
		await _wait(0.3)
		_check(rope.top.can_interact(_player) and rope.top.prompt.begins_with("Soltar"), "desde arriba se ofrece soltarla")
		rope.top.interact(_player)
		await _wait(0.3)
		_check(rope.dropped and _player.progression.story.flag("r1_sc_ladder_west_ledge", false) == true, "se suelta y queda guardada")
		rope.top.interact(_player)
		await _wait(2.5)
		_check(absf(_player.global_position.y) < 0.1, "y se baja por ella")
		_check(rope.foot.can_interact(_player), "ya se puede subir desde abajo")

	print("6 · El rellano del molino y la escala del molinero")
	_check(miller != null, "la escala sale del rellano")
	if miller:
		var low := miller.to_global(miller.foot_point())
		_check(is_equal_approx(low.y, ForestLayout.LEDGE_HEIGHT), "su pie está a la altura del rellano (%.2f)" % low.y)
		_place(low)
		await _wait(0.3)
		_check(miller.foot.can_interact(_player), "desde el rellano se ofrece subir")
		miller.foot.interact(_player)
		await _wait(2.5)
		_check(is_equal_approx(_player.global_position.y, ForestLayout.FALLS_TOP_HEIGHT), "sube a lo alto de la cascada (y = %.2f)" % _player.global_position.y)

	print("7 · El templo, sobre sus dos gradas")
	var door := RegionOne.TEMPLE_DOOR
	_check(is_equal_approx(Ground.height_at(door), ForestLayout.LEDGE_HEIGHT + ForestBuilder.TEMPLE_LIFT), "la puerta, a %.1f m" % Ground.height_at(door))
	_check(is_equal_approx(Ground.height_at(door + Vector3(0, 0, 12)), ForestLayout.LEDGE_HEIGHT), "la primera grada, a %.1f m" % Ground.height_at(door + Vector3(0, 0, 12)))

	print("Alturas: %s" % ("OK" if _failed == 0 else "%d fallos" % _failed))
	quit(0 if _failed == 0 else 1)
