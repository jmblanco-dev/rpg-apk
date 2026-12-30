extends "res://tests/test_case.gd"
## La savia del templo (v1.1): nivel y compuertas, raíz viva, el examen de la llave grande,
## los bloques con espejo y que la geometría de TempleSap cuadre con las salas.


func _state() -> RegionState:
	return RegionState.new(StoryProgress.new(CharacterProfile.new()))


func test_level_floods_from_below() -> void:
	assert_true(TempleSap.flooded(3, 1) and TempleSap.flooded(3, 3), "lleno, anega los tres pisos")
	assert_true(TempleSap.flooded(1, 1) and not TempleSap.flooded(1, 2), "a nivel 1, sólo el primero")
	assert_false(TempleSap.flooded(0, 1), "a nivel 0, ninguno")


func test_gate_dries_its_floor_and_those_above() -> void:
	assert_eq(TempleSap.toggled(3, 2), 1, "la compuerta 2 seca los pisos 2 y 3")
	assert_eq(TempleSap.toggled(1, 2), 2, "y otra vez, anega hasta el suyo")
	assert_eq(TempleSap.toggled(1, 3), 3, "la 3 llena el templo")
	assert_eq(TempleSap.toggled(3, 1), 0, "la 1 lo seca entero")


func test_state_keeps_the_level() -> void:
	var state := _state()
	assert_eq(state.sap_level(), TempleSap.FULL, "el templo empieza lleno")
	assert_eq(state.turn_sap_gate(2), 1)
	assert_true(state.sap_floods(1) and not state.sap_floods(2) and not state.sap_floods(3))
	assert_eq(RegionState.new(state.story).sap_level(), 1, "y se guarda")


func test_king_lock_only_opens_dry() -> void:
	var state := _state()
	state.add_small_key()
	assert_true(state.open_temple_door(TempleLayout.FLOAT_LOCK) != "", "con savia, el flotador lo traba")
	assert_eq(state.small_keys(), 1, "y la llave no se gasta")
	state.turn_sap_gate(2)
	assert_eq(state.open_temple_door(TempleLayout.FLOAT_LOCK), "", "en seco se abre")


func test_raft_floats_or_hangs_from_the_root() -> void:
	assert_true(TempleSap.raft_up(&"gallery", 3, &""), "con savia, la balsa flota")
	assert_false(TempleSap.raft_up(&"gallery", 0, &""), "en seco, baja al lecho")
	assert_false(TempleSap.raft_up(&"exam", 1, &""), "la del examen también")
	assert_true(TempleSap.raft_up(&"exam", 1, &"sp_moor"), "salvo que la raíz la sujete")
	assert_false(TempleSap.raft_up(&"antechamber", 1, &"sp_moor"), "y sólo a la suya")


func test_one_live_root_at_a_time() -> void:
	var state := _state()
	state.take_jug()
	state.turn_sap_gate(2)
	assert_true(state.water_sprout(&"sp_store"))
	assert_eq(state.live_root(), &"sp_store")
	assert_true(state.water_sprout(&"sp_moor"))
	assert_eq(state.live_root(), &"sp_moor", "regar otro brote seca el anterior")
	assert_eq(state.root_held(), &"", "con la balsa abajo, la raíz no agarra nada")
	state.water_sprout(&"sp_store")
	state.turn_sap_gate(3)
	state.water_sprout(&"sp_moor")
	assert_eq(state.root_held(), &"sp_moor", "con la balsa arriba, la amarra")
	state.turn_sap_gate(2)
	assert_true(state.raft_up(&"exam"), "y la sostiene al bajar la savia")
	state.water_sprout(&"sp_columns")
	assert_false(state.raft_up(&"exam"), "al llevarse la raíz a otro sitio, la balsa cae")


func test_crate_floats_on_sap() -> void:
	assert_false(TempleSap.plate_pressed(TempleSap.Crate.ON_PLATE, 3), "con savia no pesa en la placa")
	assert_true(TempleSap.plate_pressed(TempleSap.Crate.ON_PLATE, 1))
	var state := _state()
	assert_true(state.push_crate(), "de la galería cae al estanque")
	assert_false(state.push_crate(), "y flotando no se asienta")
	state.turn_sap_gate(2)
	assert_true(state.push_crate() and state.exam_open(), "en seco llega a la placa y abre la reja")


func test_exam_needs_both_floors() -> void:
	var steps := TempleSap.exam_solution(TempleSap.exam_start(1))
	assert_eq(steps.size(), 7, "siete pasos: %s" % [steps])
	assert_true(steps.has(&"gate2") and steps.has(&"gate3"), "usa las compuertas de los dos pisos")
	assert_true(steps.find(&"water_store") < steps.find(&"gate3") and steps.find(&"gate3") < steps.find(&"water_moor"), "puente, compuerta y amarre, en ese orden")
	assert_eq(steps[-1], &"key")
	# Desde cualquier estado alcanzable hay salida: no existen callejones.
	var seen := {}
	var queue: Array = [TempleSap.exam_start(1), TempleSap.exam_start(3)]
	while not queue.is_empty():
		var here: Dictionary = queue.pop_back()
		var key := TempleSap._exam_key(here)
		if seen.has(key) or here["key"]:
			continue
		seen[key] = true
		assert_false(TempleSap.exam_solution(here).is_empty(), "sin salida desde %s" % key)
		for action in TempleSap.EXAM_ACTIONS:
			queue.append(TempleSap.exam_step(here, action))
	assert_true(seen.size() > 10, "%d estados recorridos" % seen.size())


func test_gates_wait_for_their_riddle() -> void:
	var state := _state()
	assert_false(state.is_gate_free(1), "la 1, trabada hasta llevar la llama")
	assert_true(state.is_gate_free(2))
	assert_false(state.is_gate_free(3), "la 3, tras la reja de los espejos")
	assert_true(state.carry_flame() and state.is_gate_free(1))
	state.solve(&"mirrors")
	assert_true(state.is_gate_free(3))


func test_mirrors_have_a_nine_push_solution() -> void:
	var puzzle := RegionPuzzles.MirrorPuzzle.new()
	assert_false(puzzle.is_solved(), "de entrada el rayo no llega")
	var steps := puzzle.solution()
	assert_eq(steps.size(), 9)
	var start := puzzle.blocks.duplicate()
	assert_true(puzzle.push(int(steps[0][0]), steps[0][1]))
	assert_true(puzzle.undo() and puzzle.blocks == start, "la palanca deshace el último empujón")
	for step: Array in steps:
		assert_true(puzzle.push(int(step[0]), step[1]))
	assert_true(puzzle.is_solved(), "siguiéndola, el rayo entra por la boca")
	assert_false(puzzle.undo(), "resuelto, ya no se deshace")


func test_mirrors_never_dead_end_with_undo() -> void:
	var puzzle := RegionPuzzles.MirrorPuzzle.new()
	# Un empujón contra el borde no cuenta ni mueve.
	var before := puzzle.blocks.duplicate()
	assert_false(puzzle.push(0, Vector2i(0, 1)), "contra el borde no se mueve")
	assert_eq(puzzle.blocks, before)
	assert_false(puzzle.undo(), "sin empujones no hay nada que deshacer")


func test_geometry_fits_the_rooms() -> void:
	for id: StringName in TempleSap.TANKS:
		var tank: Dictionary = TempleSap.TANKS[id]
		var rect: Rect2 = tank["rect"]
		var cell := TempleLayout.cell_at(Vector3(rect.get_center().x, 0, rect.get_center().y))
		for key: String in ["a", "b", "raft"]:
			var piece: Rect2 = tank[key]
			assert_eq(TempleLayout.cell_at(Vector3(piece.get_center().x, 0, piece.get_center().y)), cell, "%s.%s cae en la sala del estanque" % [id, key])
		assert_true(rect.encloses(tank["raft"]), "%s: la balsa cabe en el vaso" % id)
		assert_true(TempleSap.tanks_of(int(tank["floor"])).has(id))
		assert_false(TempleLayout.in_fight_zone(int(tank["floor"]), Vector3(rect.get_center().x, 0, rect.get_center().y)), "%s no pisa una zona de pelea" % id)
	for id: StringName in TempleSap.SPROUTS:
		var sprout: Dictionary = TempleSap.SPROUTS[id]
		assert_true(TempleSap.sprouts_of(int(sprout["floor"])).has(id))
		if sprout["kind"] == &"bridge":
			assert_true((TempleSap.CHASMS[sprout["over"]]["rect"] as Rect2).intersects(sprout["span"]), "%s: el puente cruza su sima" % id)
	for floor_ in [1, 2, 3]:
		assert_true(TempleSap.GATES.has(floor_), "compuerta en el piso %d" % floor_)


func test_hints_walk_the_exam() -> void:
	var state := _state()
	state.take_jug()
	state.turn_sap_gate(2)
	var reach := {Vector2i(0, 1): true, Vector2i(0, 2): true}
	assert_true(TempleHints.sap_hint(3, state, reach).contains("espejo"), "primero, los espejos")
	state.solve(&"mirrors")
	assert_true(TempleHints.sap_hint(3, state, reach).contains("brote junto a la sima"))
	state.water_sprout(&"sp_store")
	assert_true(TempleHints.sap_hint(3, state, reach).contains("gira la compuerta"))
	state.turn_sap_gate(3)
	assert_true(TempleHints.sap_hint(3, state, reach).contains("amarrará"))
	state.water_sprout(&"sp_moor")
	assert_true(TempleHints.sap_hint(3, state, reach).contains("piso de abajo"))
	state.turn_sap_gate(2)
	assert_true(TempleHints.sap_hint(3, state, reach).contains("cajón"))
	state.push_crate()
	state.push_crate()
	assert_true(TempleHints.sap_hint(3, state, reach).contains("cofre"))
	state.take_temple_item(&"big_key")
	assert_eq(TempleHints.sap_hint(3, state, reach), "")
	var wet := _state()
	assert_true(TempleHints.sap_hint(2, wet, {Vector2i(1, 1): true}).contains("flotador"), "piso 2 anegado: la compuerta de la Antesala")


## Ningún campamento nace dentro de un estanque, una galería, una sima o la rejilla de espejos.
func test_camps_keep_off_the_works() -> void:
	for floor_ in [1, 2, 3]:
		var rects: Array[Rect2] = []
		for id in TempleSap.tanks_of(floor_):
			for key: String in ["rect", "a", "b"]:
				rects.append(TempleSap.TANKS[id][key])
		for id in TempleSap.chasms_of(floor_):
			rects.append(TempleSap.CHASMS[id]["rect"])
		if floor_ == 3:
			var size := Vector2(RegionPuzzles.MirrorPuzzle.SIZE) * TempleSap.MIRROR_CELL
			rects.append(Rect2(Vector2(TempleSap.MIRROR_ORIGIN.x, TempleSap.MIRROR_ORIGIN.z) - Vector2.ONE * TempleSap.MIRROR_CELL * 0.5, size))
		for camp: Dictionary in RegionOne.camps_for(RegionOne.TEMPLE, floor_):
			var at := Vector2(camp["at"].x, camp["at"].z)
			for rect in rects:
				assert_false(rect.grow(1.5).has_point(at), "piso %d: el campamento de %s cae en %s" % [floor_, at, rect])


func test_pouch_and_map_show_the_level() -> void:
	assert_eq(DungeonPouch.sap_level({}), TempleSap.FULL, "sin dato, lleno")
	assert_eq(DungeonPouch.sap_level({"sap": 1}), 1)
	assert_true(WorldMap.temple_items_text({"keys": 0, "sap": 1}).contains("savia hasta el piso 1"))
	assert_true(WorldMap.temple_items_text({"keys": 0, "sap": 0}).contains("sin savia"))
