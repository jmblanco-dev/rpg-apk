extends SceneTree
## Juega la savia del templo (v1.1, TempleSap) con un bot que anda de verdad: lo que tiene
## que poder cruzarse se cruza y lo que no, no.
##   Piso 2: con savia se cruza por la balsa; el cerrojo del Rey no cede; la compuerta lo
##     seca; se baja, se abre y se cruza por el lecho.
##   Piso 3: espejos, puente de raíz, compuerta, amarre, bajar al 2 a secar y volver: llave
##     grande.
##   Piso 1: balsa de la galería, la llama (sin puente no llega; con él, sí), compuerta y
##     lecho con su cofre.
##
##   Godot --headless --fixed-fps 60 --path . -s res://tools/region/temple_check.gd
##
## Sale con 1 si algo falla.

const SAVE_DIR := "user://tests/temple_check"

var _failed := 0
var _main: Node
var _player: Player
var _region: RegionDirector
var _works: TempleWorks
var _play: TempleSapPlay
var _state: RegionState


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
	story.set_location(RegionOne.TEMPLE)
	Guides.enabled = false
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["✓" if ok else "✗", what])
	if not ok:
		_failed += 1


func _unpause() -> void:
	if _main == null or not is_instance_valid(_main) or not _main.has_node("HUD"):
		return
	_main.get_node("HUD").dialogue.skip_all()
	if paused:
		Guides.enabled = false
		(_main.get_node("HUD/Guides") as Guides).skip()
		for node in _main.get_node("HUD").get_children():
			if node is ChapterScreen:
				(node as ChapterScreen).close()


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		_unpause()
		await physics_frame


## Carga ese piso del templo y deja al bot listo, sin enemigos que estorben.
func _load(floor_: int) -> void:
	var state := RegionState.new(GameSession.progression.story)
	state.set_temple_floor(floor_)
	GameSession.save_now()
	change_scene_to_file("res://scenes/main/main.tscn")
	for i in 160:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player") as Player
	_region = _main.region as RegionDirector
	_works = (_main.arena as TempleBuilder).works
	_play = _region.sap_play
	_state = _region.state
	_player.health.invulnerable = true
	await _wait(0.5)
	for node in _main.find_children("*", "CharacterBody3D", true, false):
		if node is Enemy:
			node.queue_free()
	await _wait(0.2)


func _place(at: Vector3) -> void:
	_player.global_position = Vector3(at.x, Ground.height_at(at), at.z)
	_player.velocity = Vector3.ZERO


## Empuja el joystick hacia `goal` hasta llegar (≤ 0,6 m en planta) o agotar `seconds`.
func _walk(goal: Vector3, seconds: float = 6.0) -> bool:
	var camera := _main.get_viewport().get_camera_3d()
	var reached := false
	for i in int(seconds * 60.0):
		_unpause()
		var to := goal - _player.global_position
		to.y = 0.0
		if to.length() < 0.6:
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
	await _wait(0.15)
	return reached


func _ladder_near(at: Vector3) -> Ladder:
	var best: Ladder = null
	for node in get_nodes_in_group(Ladder.GROUP):
		var ladder := node as Ladder
		if best == null or ladder.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = ladder
	return best


## Sube o baja por la escala más cercana a `at`.
func _climb(at: Vector3, up: bool) -> void:
	var ladder := _ladder_near(at)
	var end := ladder.foot if up else ladder.top
	_place(end.global_position)
	await _wait(0.1)
	end.interact(_player)
	for i in 300:
		_unpause()
		await physics_frame
		if not ladder.climbing:
			break
	await _wait(0.2)


## Vierte el cántaro mirando a `target`.
func _pour(target: Vector3) -> void:
	var facing := target - _player.global_position
	facing.y = 0.0
	_player.facing = facing.normalized()
	_region.sap_jug._cooldown = 0.0
	_region.sap_jug.use()
	await _wait(0.8)


func _y() -> float:
	return _player.global_position.y


func _run() -> void:
	var story := GameSession.progression.story
	var state := RegionState.new(story)
	state.solve(&"torches")
	state.solve(&"blocks")
	state.add_small_key()
	var deck := TempleSap.DECK

	print("Piso 2 · con savia, por arriba")
	await _load(2)
	_check(_state.sap_level() == 3 and _state.sap_floods(2), "el templo empieza lleno de savia")
	var tank: Dictionary = TempleSap.TANKS[&"antechamber"]
	var bed_point := Vector3(-4.6, 0, 4.0)
	_place(Vector3(0.5, 0, 4.0))
	_check(not await _walk(bed_point, 2.5), "con savia no se entra al lecho (x = %.1f)" % _player.global_position.x)
	await _climb(Vector3(1.5, 0, -6.0), true)
	_check(absf(_y() - deck) < 0.1, "la escala sube a la galería (%.2f m)" % _y())
	var far := Vector3(-7.6, 0, -6.0)
	_check(await _walk(far, 5.0) and absf(_y() - deck) < 0.1, "la balsa cruza a la galería de la compuerta (x = %.1f)" % _player.global_position.x)
	await _climb(far, false)
	_check(_y() < 0.1 and _player.global_position.x < -6.4, "y de ella se baja al pasillo del Rey")
	_region.temple_rooms._try_door(&"t2_a_k")
	await _wait(0.2)
	_check(not _state.is_temple_door_open(&"t2_a_k") and _state.small_keys() == 1, "con savia, el flotador traba el cerrojo del Rey (y no gasta la llave)")
	await _climb(far, true)
	_check(_works.gate.can_interact(_player), "la compuerta se gira desde la galería")
	_works.gate.interact(_player)
	await _wait(2.0)
	_check(_state.sap_level() == 1 and not _state.sap_floods(2), "la compuerta 2 baja la savia al piso 1")
	_check(Ground.height_at(Vector3(-4.6, 0, -6.0)) < 0.1 and absf(_y() - deck) < 0.1, "la balsa baja al lecho y el héroe sigue en la galería")
	await _climb(far, false)
	_region.temple_rooms._try_door(&"t2_a_k")
	await _wait(0.2)
	_check(_state.is_temple_door_open(&"t2_a_k") and _state.small_keys() == 0, "en seco, el cerrojo del Rey se abre")
	_place(Vector3(-7.7, 0, 4.0))
	_check(await _walk(bed_point, 4.0) and await _walk(Vector3(-0.5, 0, 4.0), 4.0), "en seco se cruza por el lecho, de trampilla a trampilla")
	_check(_region._chests.has(&"r_tank2"), "y en el lecho hay un cofre")
	await _climb(Vector3(1.5, 0, -6.0), true)
	_check(not await _walk(far, 3.0) and _player.global_position.x > -3.2 and absf(_y() - deck) < 0.1, "sin balsa, la galería no tiene paso (x = %.1f)" % _player.global_position.x)

	print("Piso 3 · el examen")
	state = RegionState.new(GameSession.progression.story)
	state.take_key()
	state.take_jug()
	state.solve(&"beam")
	await _load(3)
	_check(not _state.sap_floods(3), "el piso 3 llega seco")
	var grate := Vector3(TempleSap.STORE_WALL_X - 1.6, 0, TempleSap.STORE_GRATE_Z)
	_place(Vector3(TempleSap.STORE_WALL_X + 2.0, 0, TempleSap.STORE_GRATE_Z))
	_check(not await _walk(grate, 2.5), "la reja de la alcoba está cerrada")
	var steps := _play.mirrors.solution()
	_check(steps.size() == 9, "los espejos se resuelven en 9 empujones (%d)" % steps.size())
	# El primero, andando contra el bloque; el resto, por la regla.
	var first: Array = steps[0]
	var block := TempleWorks.mirror_cell_center(_play.mirrors.blocks[int(first[0])])
	var push := Vector3(first[1].x, 0, first[1].y)
	_place(block - push * 1.4)
	await _walk(block + push * 3.0, 1.6)
	_check(_play.mirrors.history.size() == 1, "andando contra un bloque con espejo, se mueve una celda")
	if _play.mirrors.history.size() != 1:
		_play.push_mirror(int(first[0]), first[1])
	_place(Vector3(-10.5, 0, 24.0))
	for step: Array in _play.mirrors.solution():
		_play.push_mirror(int(step[0]), step[1])
	await _wait(1.0)
	_check(_state.is_solved(&"mirrors") and _state.is_gate_free(3), "el rayo llega a la boca de bronce")
	_place(Vector3(TempleSap.STORE_WALL_X + 2.0, 0, TempleSap.STORE_GRATE_Z))
	_check(await _walk(grate, 4.0), "la reja baja y se entra a la alcoba")
	var gate_at: Vector3 = TempleSap.GATES[3]
	var gate_side := gate_at + Vector3(0.4, 0, 1.2)
	_check(not await _walk(gate_side, 3.0) and _player.global_position.z > 15.4, "la sima corta el paso a la compuerta (z = %.1f)" % _player.global_position.z)
	var sprout: Vector3 = TempleSap.SPROUTS[&"sp_store"]["at"]
	_place(sprout + Vector3(0.4, 0, 1.3))
	await _pour(sprout)
	_check(_state.live_root() == &"sp_store", "el cántaro despierta el brote: puente de raíz")
	_check(await _walk(Vector3(sprout.x, 0, 15.0), 3.0) and await _walk(gate_side, 4.0), "por el puente se llega a la compuerta 3")
	_works.gate.interact(_player)
	await _wait(2.0)
	_check(_state.sap_level() == 3, "la compuerta 3 llena el templo")
	_check(await _walk(Vector3(sprout.x, 0, 17.4), 5.0), "y se vuelve por el puente")
	var exam: Dictionary = TempleSap.TANKS[&"exam"]
	await _climb(Vector3(-15.5, 0, 5.5), true)
	var key_side := Vector3(-25.3, 0, 5.5)
	_check(not await _walk(key_side, 3.5) and _player.global_position.x > -24.6, "con savia se cruza la balsa, pero la reja de la llave está echada (x = %.1f)" % _player.global_position.x)
	var moor: Vector3 = TempleSap.SPROUTS[&"sp_moor"]["at"]
	_place(Vector3(moor.x + 1.2, 0, moor.z - 0.6))
	await _pour(moor)
	_check(_state.live_root() == &"sp_moor" and _state.root_held() == &"sp_moor", "la raíz viva pasa al amarre y coge la balsa")
	_check(not (_works._bridges[&"sp_store"]["node"] as Node3D).visible, "y el puente de la alcoba se seca: la compuerta 3 queda al otro lado")
	_place(TempleSap.CRATE_START + Vector3(0.9, 0, 0.5))
	await _wait(0.1)
	_check(_works.crate.can_interact(_player), "el cajón espera en la galería")
	_works.crate.interact(_player)
	await _wait(0.8)
	_check(_state.crate() == TempleSap.Crate.IN_BED, "empujado, cae al estanque")
	_works.crate.interacted.emit(_player)
	await _wait(0.3)
	_check(_state.crate() == TempleSap.Crate.IN_BED and not _state.exam_open(), "y con savia flota: no se asienta en la placa")

	print("Piso 2 · secar desde abajo")
	await _load(2)
	_check(_state.sap_floods(2), "abajo, el piso 2 vuelve a estar anegado")
	_place(Vector3(-7.7, 0, 0.0))
	await _climb(Vector3(-7.6, 0, -4.0), true)
	_works.gate.interact(_player)
	await _wait(2.0)
	_check(_state.sap_level() == 1 and _state.root_held() == &"sp_moor", "la compuerta 2 seca los pisos 2 y 3, y la raíz sigue sujetando la balsa")

	print("Piso 3 · la llave grande")
	await _load(3)
	_check(not _state.sap_floods(3) and _state.raft_up(&"exam"), "seco, y la balsa amarrada arriba")
	_check(absf(Ground.height_at(Vector3(-21.5, 0, 5.5)) - deck) < 0.01, "se pisa a %.1f m" % Ground.height_at(Vector3(-21.5, 0, 5.5)))
	_place(Vector3(-21.5, 0, -1.0))
	_check(await _walk(Vector3(-21.5, 0, 2.2), 4.0), "por la trampilla se entra al lecho")
	_check(_works.crate.can_interact(_player), "el cajón está al alcance")
	_works.crate.interact(_player)
	await _wait(0.8)
	_check(_state.crate() == TempleSap.Crate.ON_PLATE and _state.exam_open(), "en seco, el cajón se asienta en la placa y abre la reja")
	await _climb(Vector3(-15.5, 0, 5.5), true)
	_check(await _walk(key_side, 5.0) and absf(_y() - deck) < 0.1, "por la balsa amarrada se llega al cofre (x = %.1f)" % _player.global_position.x)
	_check(_region._chests.has(&"t_bigkey") and absf((_region._chests[&"t_bigkey"] as Node3D).global_position.y - deck) < 0.1, "el cofre de la llave grande está en la galería")
	if _region._chests.has(&"t_bigkey"):
		_region._on_chest(_region._chests[&"t_bigkey"], LootRoll.Drop.new())
	_check(_state.has_big_key(), "la llave grande")

	print("Piso 1 · la galería, la llama y el lecho")
	state = RegionState.new(GameSession.progression.story)
	state.grow_seed(&"sd_columns")
	await _load(1)
	_check(_state.sap_floods(1), "el piso 1 sigue anegado")
	_place(Vector3(23.5, 0, 4.0))
	await _climb(Vector3(23.5, 0, 2.0), true)
	_check(await _walk(Vector3(23.5, 0, -6.5), 5.0) and absf(_y() - deck) < 0.1, "la balsa de la galería cruza al otro lado (z = %.1f)" % _player.global_position.z)
	await _climb(Vector3(21.0, 0, -6.5), false)
	_check(_y() < 0.1 and _player.global_position.z < -5.0, "y se baja al lado del mapa")
	_place(Vector3(16.5, 0, 1.0))
	_check(not await _walk(Vector3(16.5, 0, -3.0), 2.5), "con savia no se entra al lecho")
	_place(TempleSap.GATES[1] + Vector3(0.5, 0, 0.5))
	await _wait(0.1)
	_works.gate.interact(_player)
	await _wait(0.5)
	_check(_state.sap_level() == 1 and not _state.is_gate_free(1), "la compuerta 1 está trabada")
	var source := TempleSap.FLAME_SOURCE + Vector3(0.6, 0, 0.6)
	var target := TempleSap.FLAME_TARGET + Vector3(0.6, 0, 0.6)
	_place(source)
	_works.flame_source.interact(_player)
	_check(_play.flame_left > 0.0, "se toma la llama")
	# Rodeando la sima por el norte.
	await _walk(Vector3(-13.0, 0, 11.0), 6.0)
	await _walk(Vector3(-21.0, 0, 11.0), 6.0)
	await _walk(target, 6.0)
	_works.flame_target.interact(_player)
	await _wait(0.2)
	_check(not _state.is_gate_free(1), "rodeando la sima, la llama se consume antes de llegar")
	var columns: Vector3 = TempleSap.SPROUTS[&"sp_columns"]["at"]
	_place(columns + Vector3(1.3, 0, 0.3))
	await _pour(columns)
	_check(_state.live_root() == &"sp_columns" and _state.root_held() == &"", "la raíz viva viene al puente de las Columnas (y suelta la balsa del piso 3)")
	_place(source)
	_works.flame_source.interact(_player)
	await _walk(Vector3(-15.0, 0, 23.5), 3.0)
	var crossed := await _walk(target, 4.0)
	_works.flame_target.interact(_player)
	await _wait(0.5)
	_check(crossed and _state.is_gate_free(1), "por el puente de raíz, la llama llega y suelta la compuerta")
	_place(TempleSap.GATES[1] + Vector3(0.5, 0, 0.5))
	await _wait(0.1)
	_works.gate.interact(_player)
	await _wait(2.0)
	_check(_state.sap_level() == 0, "la compuerta 1 seca el templo entero")
	_place(Vector3(16.5, 0, 1.0))
	_check(await _walk(Vector3(16.5, 0, -3.0), 4.0) and await _walk(Vector3(16.5, 0, -7.0), 4.0), "en seco, la galería se cruza por el lecho")
	_check(_region._chests.has(&"r_tank1"), "y en el lecho hay un cofre")
	_place(Vector3(23.5, 0, 4.0))
	await _climb(Vector3(23.5, 0, 2.0), true)
	_check(not await _walk(Vector3(23.5, 0, -6.5), 3.0) and _player.global_position.z > -1.4, "sin balsa, la galería no tiene paso")

	print("\nTemplo: %s" % ("OK" if _failed == 0 else "%d FALLOS" % _failed))
	quit(1 if _failed > 0 else 0)
