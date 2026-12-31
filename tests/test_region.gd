extends "res://tests/test_case.gd"
## Región 1 · Bosque sin color (prompt 4, docs/REGION1.md): datos, estado guardado,
## puzzles, cofres, esquirlas, logros, títulos y el +10 % de vida.


func _hero() -> CharacterProgression:
	return CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, "knight"))


func _state() -> RegionState:
	return RegionState.new(StoryProgress.new(CharacterProfile.new()))


## Los datos están completos y sin solapes evidentes.
func test_region_data_is_complete() -> void:
	assert_eq(RegionOne.ZONES.size(), 9, "aldea, bosque, cascada, claro, hondonada, cresta, ciénaga, cueva y templo")
	assert_eq(RegionOne.WAYPOINTS.size(), 9, "una fogata por subzona (la cueva y el templo, dentro)")
	assert_true(RegionOne.SHARDS.size() >= 10 and RegionOne.SHARDS.size() <= 12, "10-12 esquirlas")
	var kinds := {}
	for id: StringName in RegionOne.CHESTS:
		kinds[RegionOne.CHESTS[id][3]] = true
	assert_eq(kinds.size(), 4, "cuatro tipos de cofre")
	for id: StringName in RegionOne.UNIQUE_ITEMS:
		var armor := ArmorCatalog.get_default().find(RegionOne.UNIQUE_ITEMS[id][0])
		assert_true(armor != null and armor.unique, "%s da una pieza única" % id)
	for camp_key: String in RegionOne.CAMPS:
		for camp: Dictionary in RegionOne.CAMPS[camp_key]:
			for member: StringName in camp["members"]:
				assert_true(member in [&"wolf", &"beetle", &"shroom", &"wraith"], "enemigos base del bosque")
	assert_eq(RegionOne.zone_at(RegionOne.RAMA), &"village", "Rama vive en la aldea")
	assert_eq(RegionOne.here(RegionOne.SHARDS, RegionOne.TEMPLE, 2), [&"shard_blocks"] as Array[StringName], "el templo filtra por piso")


func test_unique_pieces_never_drop_at_random() -> void:
	for id in LootRoll.all_gear_ids():
		var armor := ArmorCatalog.get_default().find(id)
		assert_false(armor != null and armor.unique, "%s no sale al azar" % id)


## Fogatas: se descubren una vez y sólo se viaja entre descubiertas.
func test_waypoints_and_travel() -> void:
	var state := _state()
	assert_false(state.can_travel(&"village", &"withered"), "sin descubrir no se viaja")
	assert_true(state.discover(&"village"))
	assert_false(state.discover(&"village"), "una sola vez")
	assert_false(state.can_travel(&"village", &"withered"))
	state.discover(&"withered")
	assert_true(state.can_travel(&"village", &"withered"))
	assert_false(state.can_travel(&"village", &"village"), "no a la misma")
	assert_eq(state.discovered(), [&"village", &"withered"] as Array[StringName])
	assert_eq(RegionDirector.prepare_waypoint(state.story, &"temple"), RegionOne.TEMPLE)
	assert_eq(state.temple_floor(), 1, "la fogata del templo está en el piso 1")
	assert_eq(state.take_arrival(), "temple", "se aparece en ella")
	assert_eq(state.arrival(), "", "una sola vez")


func test_chest_conditions() -> void:
	var state := _state()
	assert_true(state.chest_available(&"c_withered_1"), "los comunes están desde el principio")
	assert_false(state.chest_available(&"e_torches"), "el épico de las antorchas espera al puzzle")
	state.solve(&"torches")
	assert_true(state.chest_available(&"e_torches"))
	assert_false(state.chest_available(&"r_fig_1"))
	state.restore_fig(0)
	assert_true(state.chest_available(&"r_fig_1"), "despertar la higuera trae su cofre raro")
	assert_false(state.chest_available(&"e_king"))
	state.take_key()
	assert_true(state.chest_available(&"e_king"), "la llave del Rey Limo")
	# v1.2 (DawnMirror): los premios son del marco, no de llevarlas encima.
	assert_false(state.chest_available(&"l_shards"))
	var taken := 0
	for id: StringName in RegionOne.SHARDS:
		state.take_shard(id)
		taken += 1
		if taken == 8:
			assert_false(state.chest_available(&"l_shards"), "llevarlas encima no basta: hay que encajarlas")
			assert_eq(state.place_shards(), 8, "el marco recibe las ocho")
			assert_true(state.chest_available(&"l_shards"), "ocho en el marco: cofre épico")
			assert_false(state.chest_available(&"l_dawn"))
	assert_true(state.all_shards() and not state.mirror_whole(), "las doce encima no recomponen el espejo")
	assert_eq(state.place_shards(), 4)
	assert_eq(state.place_shards(), 0, "no hay más que encajar")
	assert_true(state.mirror_whole() and state.chest_available(&"l_dawn"), "el espejo entero: cofre legendario de la Cámara")
	state.open_chest(&"l_shards")
	assert_false(state.chest_available(&"l_shards"), "una sola vez")
	assert_eq(DawnMirror.tiers_reached(3, 9), [4, 8] as Array[int], "dos escalones de golpe")
	assert_eq(DawnMirror.tiers_reached(8, 12), [12] as Array[int])


func test_chest_contents_by_tier() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 20:
		var common := RegionChest.roll(RegionOne.Chest.COMMON, 5, rng)
		assert_true(common.gold > 0 and common.gear.is_empty(), "común: oro y materiales")
		var rare := RegionChest.roll(RegionOne.Chest.RARE, 5, rng)
		assert_eq(rare.gear.size(), 1, "raro: una pieza")
		assert_eq(rare.gear[0].quality, WeaponQuality.Grade.RARE, "v1.0: al menos de calidad Rara")
		var epic := RegionChest.roll(RegionOne.Chest.EPIC, 5, rng)
		assert_true(epic.gear.size() == 1 and epic.gear[0].is_weapon() and epic.gear[0].quality in [WeaponQuality.Grade.RARE, WeaponQuality.Grade.EPIC], "épico: siempre un arma Rara (o Épica)")
		assert_true(int(epic.materials.get(ChestOpening.FRAGMENT, 0)) > 0, "y fragmentos de mejora")
	var legendary := RegionChest.roll(RegionOne.Chest.LEGENDARY, 5, rng, RegionOne.UNIQUE_ITEMS[&"l_stag"])
	assert_eq(legendary.gear[0].id, &"stag_pendant", "legendario: la pieza única")
	assert_eq(legendary.gear[0].quality, WeaponQuality.Grade.LEGENDARY)


## v0.51.0: las Épicas, raras; las Legendarias, sólo del jefe final y del gran secreto.
func test_region_one_rarity_sources() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var epics := 0
	for i in 400:
		var drop := RegionChest.roll(RegionOne.Chest.EPIC, 5, rng)
		epics += 1 if drop.gear[0].quality == WeaponQuality.Grade.EPIC else 0
	assert_true(epics > 10 and epics < 80, "el cofre épico da Épica sólo a veces (%d de 400)" % epics)
	var legendary_chests: Array[StringName] = []
	for id: StringName in RegionOne.CHESTS:
		if RegionOne.CHESTS[id][3] == RegionOne.Chest.LEGENDARY:
			legendary_chests.append(id)
	assert_eq(legendary_chests, [&"l_stag", &"l_dawn", &"l_secret"] as Array[StringName], "legendarios: el jefe final, el Espejo del Alba y el gran secreto")
	var dawn := RegionChest.roll(RegionOne.Chest.LEGENDARY, 9, rng, RegionOne.UNIQUE_ITEMS[&"l_dawn"])
	assert_true(dawn.gear.size() == 1 and dawn.gear[0].id == &"dawn_mirror" and dawn.gear[0].quality == WeaponQuality.Grade.LEGENDARY, "la Cámara del Alba da su collar legendario")
	assert_eq(RegionOne.CHESTS[&"l_secret"][4], &"cave_secret", "el gran secreto está escondido")
	var shards := RegionChest.roll(RegionOne.Chest.EPIC, 5, rng, RegionOne.UNIQUE_ITEMS[&"l_shards"])
	assert_true(shards.gear.size() == 1 and shards.gear[0].id == &"shard_ring" and shards.gear[0].quality == WeaponQuality.Grade.EPIC, "las esquirlas dan su anillo en Épica")
	for path in ["ash_wolf", "armored_beetle", "hop_shroom", "root_wraith", "withered_root", "slime_king", "ash_stag", "gel_guard"]:
		var table := (load("res://resources/enemies/%s.tres" % path) as EnemyData).loot
		if table:
			assert_true(table.quality_weights.size() < 5 or (table.quality_weights[4] <= 0.0 and table.quality_weights[5] <= 0.0), "%s no suelta Legendarias ni Míticas" % path)


func test_cave_secret_reveals_the_legendary_chest() -> void:
	var hero := _hero()
	var state := RegionState.new(hero.story)
	assert_false(state.chest_available(&"l_secret"), "sin encontrar el destello no hay cofre")
	GemRewards.claim(hero, RegionOne.CAVE_SECRET)
	assert_true(state.chest_available(&"l_secret"), "al examinarlo aparece")


func test_torch_puzzle_follows_the_mural() -> void:
	var puzzle := RegionPuzzles.TorchPuzzle.new()
	assert_eq(puzzle.ORDER, [1, 3, 0, 2] as Array[int], "hoja, gota, sol, piedra")
	assert_eq(puzzle.light(1), &"lit")
	assert_eq(puzzle.light(0), &"reset", "fallar apaga todas")
	assert_false(puzzle.is_lit(1))
	for i in [1, 3, 0]:
		assert_eq(puzzle.light(i), &"lit")
	assert_eq(puzzle.light(2), &"solved")
	assert_eq(puzzle.light(2), &"none", "resuelto ya no cambia")


func test_block_puzzle_needs_rolling_for_the_heavy_one() -> void:
	var puzzle := RegionPuzzles.BlockPuzzle.new()
	assert_false(puzzle.push(2, Vector2i.RIGHT, false), "el pesado no se mueve andando")
	assert_true(puzzle.push(2, Vector2i.RIGHT, true), "rodando sí")
	puzzle.reset()
	# v0.86.0: la solución más corta, 13 empujones (los pesados, rodando).
	var moves: Array = RegionPuzzles.BlockPuzzle.SOLUTION
	assert_eq(moves.size(), 13)
	for move: Array in moves:
		assert_false(puzzle.is_solved(), "no se resuelve antes de tiempo")
		assert_true(puzzle.push(move[0], move[1], puzzle.heavy[move[0]]), "empuje %s" % [move])
	assert_true(puzzle.is_solved(), "las cuatro placas pisadas")
	# Placas de hierro: un bloque ligero encima no la hunde.
	var iron := RegionPuzzles.BlockPuzzle.new()
	iron.blocks[0] = RegionPuzzles.BlockPuzzle.PLATES[2]
	assert_false(iron.plate_pressed(2), "la placa de hierro no se hunde con un ligero")
	iron.blocks[0] = RegionPuzzles.BlockPuzzle.PLATES[1]
	assert_true(iron.plate_pressed(1), "la lisa, sí")
	var stuck := RegionPuzzles.BlockPuzzle.new()
	stuck.push(0, Vector2i.UP, false)
	stuck.push(0, Vector2i.DOWN, false)
	stuck.push(0, Vector2i.LEFT, false)
	assert_true(stuck.is_stuck(), "un bloque entre el borde y una columna, sin placa, no tiene arreglo")
	assert_true(stuck.undo(), "la palanca deshace el último empujón")
	assert_false(stuck.is_stuck(), "y el bloque vuelve a tener salida")
	assert_eq(stuck.blocks[0], Vector2i(1, 3))
	assert_true(stuck.undo())
	assert_eq(stuck.blocks[0], Vector2i(1, 2))
	assert_true(stuck.undo())
	assert_eq(stuck.blocks[0], Vector2i(1, 3), "otra vez: a donde empezó")
	assert_false(stuck.undo(), "sin empujones, nada que deshacer")
	assert_false(stuck.push(2, Vector2i.RIGHT, false))
	assert_true(stuck.history.is_empty(), "un empujón que no mueve no se apunta")


func test_beam_puzzle_reaches_the_receptor() -> void:
	var puzzle := RegionPuzzles.BeamPuzzle.new()
	assert_false(puzzle.is_solved(), "empieza sin resolver")
	# v0.86.0: los discos 1 y 6 giran también el 5 y el 3 (ejes de bronce).
	puzzle.rotate(1)
	assert_eq(puzzle.turns[5], 1 - int(RegionPuzzles.BeamPuzzle.DISCS[5][1]), "el eje gira también el disco unido")
	puzzle.rotate(1)
	var presses := puzzle.discs_to_solve()
	assert_eq(presses.size(), 7, "hacen falta los siete discos")
	for i in presses:
		assert_false(puzzle.is_solved())
		puzzle.rotate(i)
	assert_eq(puzzle.turns, RegionPuzzles.BeamPuzzle.SOLUTION)
	assert_true(puzzle.discs_to_solve().is_empty())
	# Sólo hay una orientación buena (2^7 combinaciones).
	var good := 0
	for mask in 128:
		var trial := RegionPuzzles.BeamPuzzle.new()
		for i in 7:
			trial.turns[i] = (mask >> i) & 1
		if trial.is_solved():
			good += 1
	assert_eq(good, 1, "una sola solución")
	puzzle = RegionPuzzles.BeamPuzzle.new()
	for i in presses:
		puzzle.rotate(i)
	assert_true(puzzle.is_solved(), "la luz llega al receptor")
	assert_eq(puzzle.path()[-1], RegionPuzzles.BeamPuzzle.RECEPTOR)


func test_sluice_levers_are_linked() -> void:
	var puzzle := RegionPuzzles.SluicePuzzle.new()
	assert_eq(puzzle.reach(), 0, "el agua no pasa de la primera")
	puzzle.pull(2)
	assert_false(puzzle.is_solved(), "una sola no basta")
	puzzle.pull(2)
	puzzle.pull(0)
	puzzle.pull(1)
	assert_true(puzzle.is_solved(), "palanca 1 y luego 2")


## Logros de la región: gemas una vez, título elegible y +5 % de vida a las 4 y a las 8
## esquirlas encajadas en el Espejo del Alba (v1.2).
func test_achievements_titles_and_shard_bonus() -> void:
	var hero := _hero()
	assert_false(hero.set_title("Amigo de las higueras"), "un título no ganado no se elige")
	assert_eq(GemRewards.claim(hero, &"r1_figs"), 30)
	assert_eq(GemRewards.claim(hero, &"r1_figs"), 0, "una sola vez")
	assert_true(hero.set_title("Amigo de las higueras"))
	assert_eq(CharacterProfile.from_dict(hero.profile.to_dict()).title, "Amigo de las higueras", "el título se guarda")
	assert_true(hero.set_title(""), "se puede quitar")
	assert_eq(GemRewards.claim(hero, &"shard_fig"), RegionOne.SHARD_GEMS, "cada esquirla es un logro con gemas")
	assert_true(GemRewards.display_name(&"shard_fig").begins_with(GemRewards.SHARD_PREFIX))
	var health := hero.stats.get_value(&"max_health")
	assert_eq(GemRewards.claim(hero, &"r1_mirror_4"), 20)
	hero.refresh_region_bonus()
	assert_true(absf(hero.stats.get_value(&"max_health") - health * 1.05) < 0.6, "cuatro esquirlas: +5 % de vida máxima")
	assert_eq(GemRewards.claim(hero, &"r1_mirror_8"), 30)
	hero.refresh_region_bonus()
	assert_true(absf(hero.stats.get_value(&"max_health") - health * 1.1) < 0.6, "ocho: +10 % en total")
	assert_eq(GemRewards.claim(hero, &"r1_all_shards"), 60)
	hero.refresh_region_bonus()
	assert_true(absf(hero.stats.get_value(&"max_health") - health * 1.1) < 0.6, "las doce no dan más vida: dan la Cámara")
	assert_true(&"r1_all_shards" in GemRewards.achievement_ids())
	assert_true("Quien recompuso el alba" in GemRewards.earned_titles(hero), "y su título")
	for id: StringName in RegionOne.SHARDS:
		assert_true(DawnMirror.riddle(id) != "" and DawnMirror.echo(id) != "", "%s tiene acertijo y eco" % id)
		assert_false(String(RegionOne.SHARDS[id][3]).to_lower() in DawnMirror.riddle(id).to_lower(), "el acertijo de %s no dice el nombre del sitio" % id)
	# v1.2 · Santuarios de reto: logro, cofre y título de los tres.
	var shrine_state := RegionState.new(hero.story)
	for id: StringName in Shrines.SHRINES:
		assert_true(GemRewards.ACHIEVEMENTS.has(Shrines.achievement(id)) and RegionOne.CHESTS.has(Shrines.chest(id)), "el santuario %s tiene logro y cofre" % id)
		assert_false(shrine_state.chest_available(Shrines.chest(id)), "su cofre espera al reto")
		assert_true(shrine_state.win_shrine(id) and not shrine_state.win_shrine(id), "se gana una vez")
		assert_true(shrine_state.chest_available(Shrines.chest(id)))
		var data: Dictionary = Shrines.SHRINES[id]
		assert_true((RegionOne.CHESTS[Shrines.chest(id)][2] as Vector3).distance_to(data["at"]) < 4.0, "y está junto al altar")
	assert_eq(shrine_state.shrines_done(), 3)
	var course: Array = Shrines.SHRINES[&"path"]["marks"]
	var length := (course[0] as Vector3).distance_to(Shrines.SHRINES[&"path"]["at"])
	for k in course.size() - 1:
		length += (course[k] as Vector3).distance_to(course[k + 1])
	var straight := length / StatBlock.new().move_speed
	assert_true(straight < float(Shrines.SHRINES[&"path"]["limit"]) and straight > float(Shrines.SHRINES[&"path"]["limit"]) * 0.55, "la senda se puede acabar en línea recta, sin sobrar (%.1f s de %d)" % [straight, int(Shrines.SHRINES[&"path"]["limit"])])
	# v1.2 · Molino hundido: las reglas del agua (MillPlay) y que cada cosa está en su cámara.
	assert_eq(MillPlay.turn(&"b", false, MillPlay.POND), [false, MillPlay.POND, false], "con el agua en la alberca, la rueda b gira en vacío")
	assert_eq(MillPlay.turn(&"c", false, MillPlay.WEST), [false, MillPlay.WEST, false], "con el agua al oeste, la rueda c gira en vacío")
	# Cámaras unidas por la balsa de un brazo, y la rueda de cada una.
	var mill_links := {&"s": ["se", "sw"], &"e": ["se", "ne"], &"w": ["sw", "alcove"], &"n": ["ne", "hall"]}
	var mill_wheels := {"se": &"a", "sw": &"b", "ne": &"c"}
	var seen := {}
	var queue: Array = [["se", false, MillPlay.NORTH]]
	while not queue.is_empty():
		var at: Array = queue.pop_back()
		if seen.has(at):
			continue
		seen[at] = true
		for arm: StringName in mill_links:
			var ends: Array = mill_links[arm]
			if at[0] in ends and MillPlay.flooded(arm, at[1], at[2]):
				queue.append([ends[1] if at[0] == ends[0] else ends[0], at[1], at[2]])
		if mill_wheels.has(at[0]):
			var turned := MillPlay.turn(mill_wheels[at[0]], at[1], at[2])
			queue.append([at[0], turned[0], turned[1]])
	var mill_rooms := {}
	var pond_reached := false
	for at: Array in seen:
		mill_rooms[at[0]] = true
		pond_reached = pond_reached or (at[0] == "ne" and at[2] == MillPlay.POND)
		assert_true(at[0] in ["se", "sw", "ne"] or seen.has([("sw" if at[0] == "alcove" else "ne"), at[1], at[2]]), "de %s se sale por donde se entró" % [at])
	assert_eq(mill_rooms.size(), 5, "se llega a las cinco cámaras del molino")
	assert_true(pond_reached, "y la alberca se llena estando junto a ella")
	var mill_shard: Vector3 = RegionOne.SHARDS[&"shard_fall"][2]
	assert_true(RegionOne.SHARDS[&"shard_fall"][0] == RegionOne.MILL and mill_shard.x < RegionOne.MILL_SPLIT.x - 1.5 and mill_shard.z > RegionOne.MILL_SPLIT.z + 1.5 and mill_shard.z < -MillBuilder.CHANNEL - 1.5, "la esquirla del molino está en la alcoba")
	var mill_epic: Vector3 = RegionOne.CHESTS[&"e_mill"][2]
	assert_true(mill_epic.z < RegionOne.MILL_SPLIT.z - 1.5 and mill_epic.x < -MillBuilder.CHANNEL - 1.5 and mill_epic.distance_to(RegionOne.MILL_HALL) > 4.0, "y el cofre épico, en la sala de la muela, fuera del corro")
	assert_true(RegionOne.MILL_WHEELS[&"a"].x > 2.5 and RegionOne.MILL_WHEELS[&"a"].z > 2.5 and RegionOne.MILL_WHEELS[&"b"].x < -2.5 and RegionOne.MILL_WHEELS[&"b"].z > 2.5 and RegionOne.MILL_WHEELS[&"c"].x > 2.5 and RegionOne.MILL_WHEELS[&"c"].z < -2.5, "cada rueda está en su cámara")
	for camp: Dictionary in RegionOne.CAMPS["mill"]:
		assert_true(absf(camp["at"].x) > 4.5 and absf(camp["at"].z) > 4.5 and maxf(absf(camp["at"].x), absf(camp["at"].z)) < RegionOne.MILL_HALF - 3.0, "campamento del molino fuera del caz")
	var mill_state := RegionState.new(hero.story)
	assert_false(mill_state.chest_available(&"e_mill"), "el cofre épico del molino espera a la sala de la muela")
	hero.story.set_flag(MillPlay.FLAG_DONE, true)
	assert_true(mill_state.chest_available(&"e_mill") and GemRewards.ACHIEVEMENTS.has(MillPlay.ACHIEVEMENT))
	# v1.2 · Túmulo de ceniza: andando (sin rodar, con la llama) se llega a los pebeteros y,
	# con la reja alzada, a la cripta; al nicho de la esquirla sólo cruzando las espinas.
	var barrow_reach := func(thorns: bool, gate_open: bool) -> Dictionary:
		var cells := {}
		var todo: Array[Vector2i] = [Vector2i(roundi((RegionOne.BARROW_ENTRY.x - 2.0) * 2.0), roundi((RegionOne.BARROW_ENTRY.z - 2.0) * 2.0))]
		while not todo.is_empty():
			var cell: Vector2i = todo.pop_back()
			if cells.has(cell) or BarrowBuilder.blocked(Vector2(cell) * 0.5, 0.45, thorns, gate_open):
				continue
			cells[cell] = true
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				todo.append(cell + step)
		return cells
	var barrow_near := func(cells: Dictionary, at: Vector3) -> bool:
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				if cells.has(Vector2i(roundi(at.x * 2.0) + dx, roundi(at.z * 2.0) + dz)):
					return true
		return false
	var walked: Dictionary = barrow_reach.call(true, false)
	for brazier: Vector3 in RegionOne.BARROW_BRAZIERS:
		assert_true(barrow_near.call(walked, brazier), "al pebetero %s se llega con la llama (sin rodar)" % brazier)
	for camp: Dictionary in RegionOne.CAMPS["barrow"]:
		assert_true(barrow_near.call(walked, camp["at"]), "campamento del túmulo en suelo libre")
	assert_true(barrow_near.call(walked, RegionOne.CHESTS[&"c_barrow"][2]))
	var barrow_shard: Vector3 = RegionOne.SHARDS[&"shard_ledge"][2]
	assert_true(RegionOne.SHARDS[&"shard_ledge"][0] == RegionOne.BARROW and not barrow_near.call(walked, barrow_shard), "al nicho de la esquirla no se llega sin cruzar las espinas")
	assert_true(barrow_near.call(barrow_reach.call(false, false), barrow_shard), "y rodando por ellas, sí")
	assert_false(barrow_near.call(walked, RegionOne.BARROW_CRYPT) or barrow_near.call(walked, RegionOne.CHESTS[&"e_barrow"][2]), "la cripta está cerrada hasta alzar la reja")
	var opened: Dictionary = barrow_reach.call(true, true)
	assert_true(barrow_near.call(opened, RegionOne.BARROW_CRYPT) and barrow_near.call(opened, RegionOne.CHESTS[&"e_barrow"][2]), "con la reja alzada se entra a la cripta")
	assert_false(barrow_near.call(walked, RegionOne.BARROW_CRYPT_FLAME), "el pebetero de la cripta queda tras la reja")
	assert_true(barrow_near.call(opened, RegionOne.BARROW_CRYPT_FLAME), "con la reja alzada se llega al pebetero de la cripta")
	assert_false(BarrowBuilder.blocked(Vector2(RegionOne.BARROW_CRYPT_FLAME.x + 0.9, RegionOne.BARROW_CRYPT_FLAME.z + 0.9), 0.4, true, true), "junto al pebetero de la cripta se puede estar")
	var kit := BeastAI.kit_attacks(BeastAI.Kit.SENTINEL)
	assert_eq(kit.size(), 4, "el Centinela tiene cuatro ataques")
	for item: Dictionary in kit:
		assert_true(item["kind"] == BeastAI.Kind.STRIKE or item.get("telegraph", false), "%s avisa (sólo el golpe corto va sin aviso)" % item["name"])
	for index: int in BarrowPlay.AMBUSHES:
		assert_true(index > 0 and index < RegionOne.BARROW_BRAZIERS.size())
	var barrow_state := RegionState.new(hero.story)
	assert_false(barrow_state.chest_available(&"e_barrow"), "el cofre épico del túmulo espera al Centinela")
	hero.story.set_flag(BarrowPlay.FLAG_DONE, true)
	assert_true(barrow_state.chest_available(&"e_barrow") and GemRewards.ACHIEVEMENTS.has(BarrowPlay.ACHIEVEMENT))
	for id: StringName in DawnMirror.TRIALS:
		assert_true(RegionOne.SHARDS.has(id) and RegionOne.SHARDS[id][0] == RegionOne.FOREST, "la prueba de %s es del bosque" % id)


## Prompt 5: gemas moderadas y sólo de fuentes raras (logros, esquirlas y secretos).
## Si alguien añade una fuente grande, este total lo delata.
func test_gem_supply_is_moderate() -> void:
	var total := 0
	for id: StringName in GemRewards.ACHIEVEMENTS:
		total += int(GemRewards.ACHIEVEMENTS[id][1])
	for id: StringName in GemRewards.SECRETS:
		total += int(GemRewards.SECRETS[id][1])
	total += RegionOne.SHARDS.size() * RegionOne.SHARD_GEMS
	assert_eq(total, 380, "logros 255 (v1.2: tres santuarios de 5) + esquirlas 60 + secretos 65 (v0.54.0: tres destellos del bosque de 5; v0.59.0: el del corazón de raíz, 10; v0.60.0: la Prueba de la Penumbra sólo da título; v1.2: el Espejo del Alba da 20 + 30 + 60 en lugar de 40)")
	var magic := ChestCatalog.get_default().find(&"magic")
	# v1.2: el tope sube de diez a trece cofres mágicos: 70 gemas más, todas del Espejo.
	assert_true(total < magic.cost_gems * 13, "no da ni para trece cofres mágicos")
	for property in ["reward_gems", "gems"]:
		assert_false(property in QuestData.new(), "las misiones no dan gemas")


## Prompt 5: el objetivo de una principal es una estrella en el mapa; el de una
## secundaria, un rombo de otro color.
func test_main_and_side_objectives_look_different() -> void:
	assert_true(MinimapMarker.KIND_COLORS[MinimapMarker.Kind.OBJECTIVE] != MinimapMarker.KIND_COLORS[MinimapMarker.Kind.SIDE_OBJECTIVE])
	assert_eq(MinimapMarker.KIND_NAMES[MinimapMarker.Kind.OBJECTIVE], "Misión principal")
	assert_eq(MinimapMarker.KIND_NAMES[MinimapMarker.Kind.SIDE_OBJECTIVE], "Misión secundaria")


## Lo que se puede usar en la región brilla en el suelo, y el brillo se apaga al gastarse.
func test_usable_things_glint_until_spent() -> void:
	var chest := RegionChest.new()
	chest.setup(RegionOne.CHESTS.keys()[0])
	var holder := Node3D.new()
	Engine.get_main_loop().root.add_child(holder)
	holder.add_child(chest)
	# El árbol de los tests aún no está activo en _initialize: _ready no salta solo.
	if not chest.is_node_ready():
		chest.notification(Node.NOTIFICATION_READY)
	assert_true(chest.interactable != null, "el cofre monta su punto de uso")
	if chest.interactable == null:
		holder.free()
		return
	if not chest.interactable.is_node_ready():
		chest.interactable.notification(Node.NOTIFICATION_READY)
	var glint := chest.interactable.get_node_or_null(^"Glint") as MeshInstance3D
	assert_true(glint != null and glint.visible, "el cofre cerrado brilla")
	chest.interactable.enabled = false
	assert_false(glint.visible, "abierto, deja de brillar")
	var plain := Interactable.new()
	holder.add_child(plain)
	if not plain.is_node_ready():
		plain.notification(Node.NOTIFICATION_READY)
	assert_true(plain.get_node_or_null(^"Glint") == null, "por defecto, sin brillo (personajes, puertas…)")
	assert_eq(Interactable.make_glint(1.0).material_override, Interactable.make_glint(2.0).material_override, "un solo material compartido")
	holder.queue_free()


## Pistas de los puzzles (v0.50.6): llegan a cada umbral de fallos y se acaban en la 3.ª.
func test_puzzle_hints_escalate() -> void:
	var hints := RegionPuzzles.Hints.new()
	var levels: Array[int] = []
	for i in 8:
		levels.append(hints.fail(&"torches"))
	assert_eq(levels, [-1, 0, -1, 1, -1, 2, -1, -1] as Array[int], "una pista cada 2 fallos, tres como mucho")
	assert_eq(hints.fail(&"nada"), -1)
	for puzzle: StringName in RegionPuzzles.Hints.STEP:
		assert_eq(RegionPuzzles.Hints.TEXT[puzzle].size(), 3, "%s tiene tres pistas" % puzzle)


## La última pista de la cascada dice qué palancas faltan, y esas palancas lo resuelven.
func test_sluice_hint_solves() -> void:
	for start in 8:
		var puzzle := RegionPuzzles.SluicePuzzle.new()
		for lever in 3:
			if start & (1 << lever):
				puzzle.pull(lever)
		if puzzle.is_solved():
			continue
		var pulls := puzzle.levers_to_solve()
		for lever in pulls:
			puzzle.pull(lever)
		assert_true(puzzle.is_solved(), "desde el estado %d, %s lo resuelve" % [start, pulls])


## Cofres (v0.50.7): lo que sube del cofre es la pieza de mejor calidad del botín.
func test_chest_reveals_best_item() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var drop := RegionChest.roll(RegionOne.Chest.LEGENDARY, 5, rng, RegionOne.UNIQUE_ITEMS[&"l_stag"])
	var best := RegionChest.best_item(drop)
	assert_true(best != null, "el legendario trae una pieza")
	for item in drop.gear:
		assert_true(best.quality >= item.quality)
	assert_true(RegionChest.best_item(LootRoll.Drop.new()) == null, "sólo oro: no sube nada")
	assert_true(RegionChest.SUSPENSE[RegionOne.Chest.COMMON] == 0.0 and RegionChest.SUSPENSE[RegionOne.Chest.LEGENDARY] > RegionChest.SUSPENSE[RegionOne.Chest.RARE], "más expectación cuanto mejor")


## Waypoint (v0.50.7): dentro de la cueva lleva a las raíces si lo que buscas está arriba.
func test_cave_route_climbs_first() -> void:
	assert_true(CaveBuilder.is_upper(RegionOne.SEEDS[&"seed_cave"][2]), "la semilla de la cueva está en la galería alta")
	assert_true(CaveBuilder.is_upper(RegionOne.CAVE_CLIMB_HIGH) and not CaveBuilder.is_upper(RegionOne.CAVE_CLIMB_LOW), "las raíces unen las dos alturas")


# --- v0.54.0: jefes de grupo, atajos y secundarias nuevas ---------------------------

func test_group_leaders_are_tougher_copies_of_the_base_beast() -> void:
	var wolf := load("res://resources/enemies/ash_wolf.tres") as EnemyData
	var alpha := wolf.as_leader(RegionOne.LEADER_WOLF)
	assert_eq(alpha.id, wolf.id, "mismo id: las misiones de bajas lo cuentan")
	assert_true(alpha.leader and alpha.rank == EnemyData.Rank.ELITE, "jefe de grupo de rango élite")
	assert_eq(alpha.display_name, "Lobo alfa")
	assert_true(alpha.max_health > wolf.max_health * 2 and alpha.xp_reward > wolf.xp_reward * 3, "más vida y más experiencia")
	assert_true(alpha.model_scale > wolf.model_scale, "y se ve más grande")
	assert_false(wolf.leader, "el recurso original no cambia")
	var leaders := 0
	for camp: Dictionary in RegionOne.camps_for(RegionOne.FOREST, 0):
		if camp.has("leader"):
			leaders += 1
	assert_true(RegionOne.camps_for(RegionOne.FOREST, 0).size() >= 18 and leaders >= 5, "18+ campamentos y 5+ jefes en el bosque")


func test_shortcuts_open_once_and_are_saved() -> void:
	var hero := _hero()
	var state := RegionState.new(hero.story)
	assert_eq(state.shortcuts_open(), 0)
	assert_true(state.open_shortcut(&"sc_log"), "se abre")
	assert_false(state.open_shortcut(&"sc_log"), "sólo una vez")
	assert_true(RegionState.new(hero.story).is_shortcut_open(&"sc_log"), "y queda guardado")
	var gate: Dictionary = ForestLayout.SHORTCUTS[&"sc_log"]
	var cross: Vector2 = gate["cross"]
	assert_true(ForestLayout.gate_blocked(cross), "cerrado, el tronco no deja cruzar")
	assert_false(ForestLayout.gate_blocked(cross, [&"sc_log"]), "abierto, sí")
	assert_false(ForestLayout.blocked(cross, 0.4), "y el río se cruza por él")


func test_new_side_quests_exist_with_their_targets() -> void:
	var catalog := QuestCatalog.get_default()
	var expected := {&"r1_leaders": &"leader", &"r1_glowcaps": &"glowcap", &"r1_shortcuts": &"shortcut"}
	for id: StringName in expected:
		var quest := catalog.find(id)
		assert_true(quest != null, "existe %s" % id)
		assert_eq(quest.objectives[0].target, expected[id])
		assert_false(quest.auto_start, "%s empieza al hablar o al verlo" % id)
	assert_eq(catalog.find(&"r1_shortcuts").objectives[0].count, ForestLayout.SHORTCUTS.size(), "un paso por atajo")
	assert_true(catalog.find(&"r1_glowcaps").objectives[0].count <= RegionOne.GLOWCAPS.size(), "hay setas para todas")


# --- v0.55.0: el templo como mazmorra -----------------------------------------------

## Cofres con objeto de ese piso del templo → su sala.
func _temple_chest_cells(floor_: int) -> Dictionary:
	var cells := {}
	for id: StringName in RegionOne.here(RegionOne.CHESTS, RegionOne.TEMPLE, floor_):
		cells[id] = TempleLayout.cell_at(RegionOne.CHESTS[id][2])
	return cells


func test_temple_floors_never_lock_the_player_out() -> void:
	# La luz pide también la manivela del tragaluz (v0.57.0, otra sala).
	var puzzles := {&"torches": TempleLayout.cell_at(RegionOne.TORCHES[0]), &"blocks": TempleLayout.cell_at(RegionOne.BLOCK_ORIGIN), &"beam": [TempleLayout.cell_at(RegionOne.BEAM_ORIGIN), TempleLayout.cell_at(RegionOne.SKYLIGHT_CRANK)]}
	assert_eq(puzzles[&"torches"], Vector2i(1, 1))
	for floor_ in RegionOne.TEMPLE_FLOORS:
		var f := floor_ + 1
		var goal := TempleLayout.cell_at(RegionOne.TEMPLE_STAIRS) if f < RegionOne.TEMPLE_FLOORS else TempleLayout.cell_at(RegionOne.HEART_ROOM)
		var problems := TempleLayout.solve(f, _temple_chest_cells(f), goal, puzzles)
		assert_eq(problems.size(), 0, "piso %d sin atascos: %s" % [f, "; ".join(problems)])
	# El cántaro sale en el piso 2 (Rey Limo): los pisos 1 y 2 se acaban sin él; el 3, no.
	for f in [1, 2]:
		var goal := TempleLayout.cell_at(RegionOne.TEMPLE_STAIRS)
		assert_eq(TempleLayout.solve(f, _temple_chest_cells(f), goal, puzzles, 0, false, false).size(), 0, "piso %d sin el cántaro" % f)
	assert_false(TempleLayout.solve(3, _temple_chest_cells(3), TempleLayout.cell_at(RegionOne.HEART_ROOM), puzzles, 0, false, false).is_empty(), "el piso 3 pide el cántaro")
	assert_eq(TempleLayout.cell_at(RegionOne.KING_HALL), TempleLayout.BOSS_ROOMS[&"slime_king"][1])
	# Sin la llave grande no se llega al Ciervo.
	var without := _temple_chest_cells(3)
	without.erase(&"t_bigkey")
	assert_false(TempleLayout.solve(3, without, TempleLayout.cell_at(RegionOne.HEART_ROOM), puzzles).is_empty(), "el Ciervo pide la llave grande")


## v0.73.0: ningún candado es un atajo. Con todo lo demás abierto (sellos, raíces, los
## otros candados y la puerta del jefe), sin ese candado queda al menos una sala sin pisar.
func test_temple_locks_always_open_new_rooms() -> void:
	var puzzles := {&"torches": TempleLayout.cell_at(RegionOne.TORCHES[0]), &"blocks": TempleLayout.cell_at(RegionOne.BLOCK_ORIGIN), &"beam": [TempleLayout.cell_at(RegionOne.BEAM_ORIGIN), TempleLayout.cell_at(RegionOne.SKYLIGHT_CRANK)]}
	for f in range(1, RegionOne.TEMPLE_FLOORS + 1):
		var doors := TempleLayout.doors_of(f)
		for lock in doors:
			if TempleLayout.DOORS[lock][3] != &"lock":
				continue
			var others: Array = []
			for id in doors:
				if id != lock and TempleLayout.DOORS[id][3] in [&"lock", &"boss"]:
					others.append(id)
			var reach := TempleLayout._reach(f, others, puzzles)
			var data: Array = TempleLayout.DOORS[lock]
			assert_false(reach.has(data[1]) and reach.has(data[2]), "piso %d: el candado %s abre salas nuevas" % [f, lock])


## v0.73.0: las llamas de los guardianes están en sitios por los que se anda.
func test_guardian_flames_stand_on_open_ground() -> void:
	assert_eq(RegionOne.GUARDIAN_FLAMES.size(), 3)
	for id: StringName in RegionOne.GUARDIAN_FLAMES:
		var entry: Array = RegionOne.GUARDIAN_FLAMES[id]
		assert_true(RegionOne.FLAME_ECHOES.has(id), "%s tiene su eco" % id)
		if entry[0] == RegionOne.FOREST:
			var at: Vector3 = entry[2]
			# La de la cascada está en la gruta: con el agua apartada (el puzzle del canal).
			assert_false(ForestLayout.blocked(Vector2(at.x + 1.2, at.z + 1.2), 0.3), "%s: se llega hasta ella" % id)
	# v1.0: la gruta de la cascada es un interior propio; la llama, el cofre del canal y la
	# esquirla están dentro, en suelo libre (ni en la poza ni en la pared).
	for entry: Array in [RegionOne.GUARDIAN_FLAMES[&"flame_falls"], RegionOne.CHESTS[&"e_fall"]]:
		assert_eq(entry[0], RegionOne.GROTTO, "%s está en la gruta" % [entry])
		var at: Vector3 = entry[2]
		assert_true(at.length() < RegionOne.GROTTO_RADIUS - 2.5, "%s queda lejos de la pared" % at)
		assert_true(at.distance_to(RegionOne.GROTTO_POOL) > RegionOne.GROTTO_POOL_RADIUS + 1.0, "%s queda fuera de la poza" % at)


func test_temple_rooms_have_doors_and_things_sit_inside_rooms() -> void:
	for floor_ in RegionOne.TEMPLE_FLOORS:
		var f := floor_ + 1
		for cell: Vector2i in TempleLayout.ROOMS[f]:
			assert_false(TempleLayout.doors_of_room(f, cell).is_empty(), "piso %d: la sala %s tiene puerta" % [f, cell])
		var spots: Array = []
		for table: Dictionary in [RegionOne.CHESTS, RegionOne.SHARDS]:
			for id: StringName in RegionOne.here(table, RegionOne.TEMPLE, f):
				spots.append([id, table[id][2]])
		for camp: Dictionary in RegionOne.camps_for(RegionOne.TEMPLE, f):
			spots.append(["campamento", camp["at"]])
		for spot: Array in spots:
			var at: Vector3 = spot[1]
			assert_true(TempleRooms.inside(TempleLayout.cell_at(at), at, 1.5), "piso %d: %s dentro de su sala, lejos de los muros" % [f, spot[0]])
	for id: StringName in TempleLayout.CHEST_ITEMS:
		assert_eq(RegionOne.CHESTS[id][0], RegionOne.TEMPLE, "%s es un cofre del templo" % id)
	for id: StringName in TempleLayout.CHALLENGES:
		var reward := StringName("ch_%s" % id)
		var found := false
		for chest: StringName in RegionOne.CHESTS:
			found = found or RegionOne.CHESTS[chest][4] == reward
		assert_true(found, "el reto %s da un cofre" % id)


func test_temple_doors_use_keys() -> void:
	var hero := _hero()
	var state := RegionState.new(hero.story)
	assert_true(state.open_temple_door(&"t1_g_t") != "", "sin llave no se abre")
	state.take_temple_item(&"small_key")
	assert_eq(state.small_keys(), 1)
	assert_eq(state.open_temple_door(&"t1_g_t"), "", "con llave sí")
	assert_true(state.is_temple_door_open(&"t1_g_t") and state.small_keys() == 0, "y la llave se gasta")
	assert_true(state.open_temple_door(&"t3_k_h") != "", "la del jefe pide la llave grande")
	state.take_temple_item(&"big_key")
	assert_eq(state.open_temple_door(&"t3_k_h"), "")
	assert_false(state.is_temple_door_open(&"t1_t_s"), "el sello espera a su puzzle")
	state.solve(&"torches")
	assert_true(state.is_temple_door_open(&"t1_t_s"))
	assert_false(state.chest_available(&"t_key1a"), "el cofre del reto no está hasta ganarlo")
	state.win_challenge(&"t1_guard")
	assert_true(state.chest_available(&"t_key1a"))
	# Partidas que ya habían vencido al Rey: su puerta está abierta.
	var old := RegionState.new(_hero().story)
	old.take_key()
	assert_true(old.is_temple_door_open(&"t2_a_k"))


# --- v0.56.0: el Cántaro de savia ------------------------------------------------------

func test_sap_jug_grows_seedbeds_that_open_paths() -> void:
	var state := RegionState.new(_hero().story)
	assert_false(state.grow_seed(&"sd_boulder"), "sin el cántaro no se riega")
	assert_false(state.is_temple_door_open(&"t3_c_l"), "la roca tapa el paso")
	assert_true(state.take_jug() and state.has_jug())
	assert_true(state.grow_seed(&"sd_boulder"), "con el cántaro, sí")
	assert_false(state.grow_seed(&"sd_boulder"), "una sola vez")
	assert_true(state.is_temple_door_open(&"t3_c_l"), "la raíz aparta la roca")
	for id: StringName in TempleLayout.DOORS:
		var door: Array = TempleLayout.DOORS[id]
		if door[3] in TempleLayout.SAP_KINDS:
			var seed: Array = TempleLayout.SEEDS[door[4]]
			var cell := TempleLayout.cell_at(seed[1])
			assert_true(cell == door[1] or cell == door[2], "%s: el semillero junto al paso (o justo encima)" % id)
			if TempleLayout.cross_floor(door[4], door[0]):
				assert_eq(int(seed[0]), int(door[0]) + 1, "%s: el semillero de otro piso está en el de arriba" % id)
			assert_true(TempleRooms.inside(cell, seed[1], 0.8), "%s: el semillero dentro de la sala" % id)
	# Quien ya venció al Ciervo lo tiene.
	var old := RegionState.new(_hero().story)
	old.story.set_flag("r1_stag_down", true)
	assert_true(old.has_jug())


# --- v0.57.0: puzzles encadenados, retos y el Ciervo -----------------------------------

func test_chained_temple_puzzles_are_saved() -> void:
	var state := RegionState.new(_hero().story)
	assert_false(state.skylight_open(), "el tragaluz empieza cerrado")
	assert_true(state.open_skylight() and state.skylight_open())
	assert_false(state.open_skylight(), "una sola vez")
	assert_false(state.chest_available(&"e_pool"), "el cofre de la poza espera al sumidero")
	assert_true(state.drain())
	assert_true(state.chest_available(&"e_pool"), "vaciada la poza, el cofre")
	# Quien ya resolvió la luz tiene el tragaluz abierto.
	var old := RegionState.new(_hero().story)
	old.solve(&"beam")
	assert_true(old.skylight_open())
	# La manivela está en otra sala que la luz, y la poza bajo el sumidero.
	assert_ne_cells(TempleLayout.cell_at(RegionOne.SKYLIGHT_CRANK), TempleLayout.cell_at(RegionOne.BEAM_ORIGIN))
	assert_eq(TempleLayout.cell_at(RegionOne.SAP_POOL), TempleLayout.cell_at(RegionOne.DRAIN))


func assert_ne_cells(a: Vector2i, b: Vector2i) -> void:
	assert_true(a != b, "%s y %s son salas distintas" % [a, b])


func test_challenge_rooms_hold_no_camps_and_leaders_are_valid() -> void:
	for id: StringName in TempleLayout.CHALLENGES:
		var data: Array = TempleLayout.CHALLENGES[id]
		for camp: Dictionary in RegionOne.camps_for(RegionOne.TEMPLE, int(data[0])):
			assert_true(TempleLayout.cell_at(camp["at"]) != data[1], "%s: sin campamento en la sala de reto" % id)
		if data.size() > 3:
			for wave: int in data[3]:
				assert_true(wave < (data[2] as Array).size(), "%s: el jefe va en una oleada que existe" % id)
	assert_eq(TempleLayout.CHALLENGES.size(), 6, "dos salas de reto por piso")


## v1.0: el decorado sólido deja libre la zona de pelea de las salas de reto y de jefe (una
## columna caída a medio metro del centro de la Sala de la prueba dejaba a los enemigos, y
## al héroe, empujando contra ella).
func test_fight_rooms_keep_their_middle_clear() -> void:
	# Cabe el corro de las oleadas (a 4,5 m del centro) con su margen, y queda sitio junto
	# a los muros para el decorado.
	assert_true(TempleLayout.FIGHT_CLEAR >= 4.5 + 1.5 and TempleLayout.FIGHT_CLEAR < TempleLayout.ROOM * 0.5 - 1.0, "la zona libre cubre el corro de las oleadas y no toda la sala")
	for id: StringName in TempleLayout.CHALLENGES:
		var floor_: int = TempleLayout.CHALLENGES[id][0]
		var cell: Vector2i = TempleLayout.CHALLENGES[id][1]
		var middle := TempleLayout.center(cell)
		assert_true(TempleLayout.is_fight_room(floor_, cell), "%s es sala de pelea" % id)
		assert_true(TempleLayout.in_fight_zone(floor_, middle), "%s: su centro" % id)
		assert_true(TempleLayout.in_fight_zone(floor_, middle + Vector3(0, 0, 4.5)), "%s: donde salen las oleadas" % id)
		assert_true(not TempleLayout.in_fight_zone(floor_, middle + Vector3(TempleLayout.FIGHT_CLEAR + 0.5, 0, 0)), "%s: junto al muro, no" % id)
	for id: StringName in TempleLayout.BOSS_ROOMS:
		var floor_: int = TempleLayout.BOSS_ROOMS[id][0]
		var cell: Vector2i = TempleLayout.BOSS_ROOMS[id][1]
		assert_true(TempleLayout.is_fight_room(floor_, cell) and TempleLayout.in_fight_zone(floor_, TempleLayout.center(cell)), "%s: su sala" % id)
	# La misma celda en otro piso, o una sala sin pelea, no cuenta.
	var stag_cell: Vector2i = TempleLayout.BOSS_ROOMS[&"ash_stag"][1]
	assert_true(not TempleLayout.is_fight_room(1, stag_cell) and not TempleLayout.in_fight_zone(1, TempleLayout.center(stag_cell)), "la sala del Ciervo sólo es de pelea en su piso")


## v1.0: los pilares de una puerta llenan lo que queda entre el hueco y el muro (AUDIT §50).
func test_door_jambs_reach_the_wall() -> void:
	assert_true(TempleDoor.WIDTH + TempleDoor.JAMB * 2.0 >= TempleBuilder.DOOR_GAP, "sin ranura entre los barrotes y el muro")
	assert_true(TempleDoor.WIDTH >= 2.4, "y el hueco que queda deja pasar a un escarabajo con holgura")


# --- v0.59.0: el cántaro fuera del templo y las Raíces hondas ---------------------------

## Cada semillero de fuera abre un paso de un tipo conocido; su cofre está en su lugar y
## piso, y sólo los sitios del bosque cuentan para el trazado del exterior.
func test_sap_spots_outside_the_temple_are_consistent() -> void:
	assert_eq(SapSpots.here(RegionOne.FOREST, 0).size(), 5, "cinco sitios en el bosque (v0.60.0: la reja de la alberca, que abre el canal)")
	assert_eq(SapSpots.here(RegionOne.FOREST, 0).filter(SapSpots.has_bed).size(), 4, "cuatro con semillero")
	assert_eq(SapSpots.here(RegionOne.CAVE, 0).size() + SapSpots.here(RegionOne.CAVE, 1).size(), 3, "y tres en la cueva")
	for id: StringName in SapSpots.SPOTS:
		var spot: Dictionary = SapSpots.SPOTS[id]
		assert_true(String(id).begins_with("sd_"), "%s: se guarda como un semillero" % id)
		assert_false(TempleLayout.SEEDS.has(id), "%s: no choca con los del templo" % id)
		assert_true(spot["kind"] in TempleLayout.SAP_KINDS or spot["kind"] in TempleLayout.OUTDOOR_SAP_KINDS, "%s: tipo de paso conocido" % id)
		if spot["chest"] != &"":
			var chest: Array = RegionOne.CHESTS[spot["chest"]]
			assert_eq(chest[0], spot["place"], "%s: su cofre en el mismo lugar" % id)
			assert_eq(int(chest[1]), int(spot["floor"]), "%s: y en el mismo piso" % id)
		if spot["place"] == RegionOne.FOREST:
			var bed: Vector3 = spot["bed"]
			assert_false(ForestLayout.blocked(Vector2(bed.x, bed.z), 0.3), "%s: el semillero no cae en un obstáculo" % id)
			var gate: Vector3 = spot["gate"]
			assert_true(ForestLayout.sap_blocked(Vector2(gate.x, gate.z)), "%s: cerrado, corta el paso" % id)
			assert_false(ForestLayout.sap_blocked(Vector2(gate.x, gate.z), [id]), "%s: regado, ya no" % id)
	assert_true(SapSpots.river_crossings().size() == 1, "un puente de raíces sobre el río")


## Los pasos de fuera del templo crecen como los de dentro: el del río sin colisión, el de
## la sima con su raíz para bajar.
func test_outdoor_sap_gates_grow() -> void:
	var host := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(host)
	var gates := {}
	for kind: StringName in [&"river", &"shaft", &"stone", &"ledge"]:
		var door := TempleDoor.new()
		door.setup(StringName("t_%s" % kind), kind, Vector3(0, 0, 4.0), true)
		host.add_child(door)
		# El árbol de los tests aún no está activo en _initialize: _ready no salta solo.
		if not door.is_node_ready():
			door.notification(Node.NOTIFICATION_READY)
		gates[kind] = door
		assert_true(door.outdoor and door.is_sap() and not door.is_open, "%s: empieza cerrado" % kind)
		door.open(false)
		assert_true(door.is_open, "%s: la raíz lo abre" % kind)
	assert_true((gates[&"shaft"] as TempleDoor).climb != null and (gates[&"shaft"] as TempleDoor).climb.prompt.begins_with("Bajar"), "por la sima se baja")
	assert_true((gates[&"ledge"] as TempleDoor).climb != null, "por el derrumbe se trepa")
	assert_true((gates[&"river"] as TempleDoor).climb == null, "el puente se cruza andando")
	host.free()
	# v1.0: el árbol seco de lo alto (&"fell") cae al regarlo y su tronco pasa a ser suelo.
	Ground.reset()
	var holder := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	var spot: Dictionary = SapSpots.SPOTS[&"sd_falls"]
	var tree := TempleDoor.new()
	tree.setup(&"sd_falls", spot["kind"], spot["bed"], true)
	tree.position = spot["gate"]
	tree.rotation.y = spot["yaw"]
	holder.add_child(tree)
	if not tree.is_node_ready():
		tree.notification(Node.NOTIFICATION_READY)
	var middle := Vector3((ForestLayout.FALLS_TOP.end.x + ForestLayout.DAWN_ROCK.position.x) * 0.5, 0, ForestLayout.DAWN_BRIDGE_Z)
	assert_eq(Ground.height_at(middle), 0.0, "de pie, no hay puente")
	tree.open(false)
	assert_true(tree.is_open and tree.climb == null, "cae y se cruza andando")
	assert_eq(Ground.height_at(middle), ForestLayout.FALLS_TOP_HEIGHT, "el tronco caído es suelo")
	holder.free()
	Ground.reset()


## El piso de la cueva se guarda; las Raíces hondas tienen sus niveles, sus guardianes y
## su sala de reto, con el cofre al ganarla.
func test_cave_depths_floor_and_challenge() -> void:
	var state := RegionState.new(_hero().story)
	assert_eq(state.cave_floor(), 0)
	state.set_cave_floor(1)
	assert_eq(state.floor_in(RegionOne.CAVE), 1)
	state.set_cave_floor(5)
	assert_eq(state.cave_floor(), RegionOne.CAVE_FLOORS - 1, "no pasa del último piso")
	assert_eq(RegionOne.camp_key(RegionOne.CAVE, 1), "cave_1")
	assert_eq(RegionOne.camp_key(RegionOne.CAVE, 0), "cave", "el piso de siempre no cambia de clave")
	assert_eq(RegionOne.levels_for(RegionOne.CAVE, 1), Vector2i(9, 12), "las Raíces hondas son de después del templo")
	assert_eq(RegionOne.levels_for(RegionOne.TEMPLE, 2), RegionOne.LEVELS["temple"], "el templo sigue con su franja")
	assert_eq(RegionOne.here(RegionOne.CHESTS, RegionOne.CAVE, 1), [&"r_depths", &"e_root_heart"] as Array[StringName], "la cueva filtra por piso")
	assert_false(&"r_depths" in RegionOne.here(RegionOne.CHESTS, RegionOne.CAVE, 0))
	assert_false(state.chest_available(&"r_depths"), "el cofre de la sala espera al reto")
	assert_true(state.win_challenge(CaveDepths.CHALLENGE))
	assert_true(state.chest_available(&"r_depths"))
	for wave: int in CaveDepths.LEADERS:
		assert_true(wave < CaveDepths.WAVES.size(), "el jefe de grupo va en una oleada que existe")
	for camp: Dictionary in RegionOne.camps_for(RegionOne.CAVE, 1):
		assert_false(CaveDepths.in_hall(camp["at"]), "sin campamento en la sala de reto")
		assert_true(RegionOne.CAVE_DEPTHS_C.has_point(Vector2(camp["at"].x, camp["at"].z)), "los guardianes, en el corazón")
	# Cada sala tiene lo suyo: la raíz para subir en A, el reto en B y el corazón en C.
	var up := RegionOne.CAVE_DEPTHS_UP
	assert_true(RegionOne.CAVE_DEPTHS_A.has_point(Vector2(up.x, up.z)))
	var pit_bed: Vector3 = SapSpots.SPOTS[&"sd_deep_pit"]["bed"]
	assert_true(RegionOne.CAVE_DEPTHS_A.has_point(Vector2(pit_bed.x, pit_bed.z)), "el primer semillero, junto a la llegada")
	var root_bed: Vector3 = SapSpots.SPOTS[&"sd_deep_root"]["bed"]
	assert_true(RegionOne.CAVE_DEPTHS_B.has_point(Vector2(root_bed.x, root_bed.z)), "el segundo, en la sala de las raíces")
	var heart: Vector3 = RegionOne.CHESTS[&"e_root_heart"][2]
	assert_true(RegionOne.CAVE_DEPTHS_C.has_point(Vector2(heart.x, heart.z)), "el cofre del corazón, tras la reja")


# --- v0.60.0: secundarias del final (SideQuests) ------------------------------------------

## Las tres misiones nuevas: quién las da, qué piden antes y cuánto dan.
func test_late_side_quests_exist() -> void:
	var catalog := QuestCatalog.get_default()
	var givers := {&"r1_canal": StorySpeakers.RAMA, &"r1_lookouts": StorySpeakers.SEFI, &"r1_dusk": StorySpeakers.LUMO}
	for id: StringName in givers:
		var quest := catalog.find(id)
		assert_true(quest != null, "%s está en el catálogo" % id)
		if quest == null:
			continue
		assert_eq(quest.giver, givers[id], "%s: la da quien toca" % id)
		assert_eq(quest.kind, QuestData.Kind.REGION)
		assert_false(quest.auto_start, "%s: se ofrece, no salta sola" % id)
		assert_true(quest.reward_xp > 0)
	assert_true(&"r1_heart" in catalog.find(&"r1_dusk").prerequisites, "la Prueba es para el final")
	assert_eq(catalog.find(&"r1_lookouts").objectives[0].count, SideQuests.LOOKOUTS.size(), "un mirador por zona")


## Las compuertas sólo se abren en orden; con la última, la reja de la alberca (sin cántaro).
func test_canal_gates_open_in_order() -> void:
	var state := _state()
	assert_eq(state.canal_open(), 0)
	assert_false(state.open_canal(1), "sin agua arriba no se abre")
	assert_true(state.open_canal(0))
	assert_false(state.open_canal(0), "una vez")
	assert_false(state.is_seed_grown(&"sd_canal"))
	assert_true(state.open_canal(1))
	assert_true(state.open_canal(2))
	assert_eq(state.canal_open(), RegionState.CANAL_GATES)
	assert_true(state.is_seed_grown(&"sd_canal"), "el agua sube la reja")
	assert_false(state.has_jug(), "sin el cántaro")
	assert_true(state.chest_available(&"e_canal"))
	assert_false(SapSpots.has_bed(&"sd_canal"), "la reja no tiene semillero")
	var course := SideQuests.canal_course()
	assert_eq(course.size(), SideQuests.CANAL_GATES.size() + 2, "molino → tres compuertas → reja")
	for i in SideQuests.CANAL_GATES.size():
		var lever := SideQuests.canal_lever(i)
		assert_false(ForestLayout.blocked(Vector2(lever.x, lever.z), 0.3), "la palanca %d no cae en un obstáculo" % i)


## Cada mirador está en su zona, con su cofre al lado, que aparece al llegar.
func test_lookouts_have_their_chests() -> void:
	var state := _state()
	for id: StringName in SideQuests.LOOKOUTS:
		var at: Vector3 = SideQuests.LOOKOUTS[id][1]
		assert_eq(RegionOne.zone_at(at), id, "el mirador %s está en su zona" % id)
		var chest := SideQuests.lookout_chest(id)
		assert_true(RegionOne.CHESTS.has(chest), "%s tiene su cofre" % id)
		assert_true((RegionOne.CHESTS[chest][2] as Vector3).distance_to(at) < 4.0, "%s: el cofre al lado" % id)
		assert_false(state.chest_available(chest), "%s: el cofre espera al mirador" % id)
	assert_true(state.find_lookout(&"marsh"))
	assert_false(state.find_lookout(&"marsh"))
	assert_true(state.chest_available(&"c_look_marsh"))
	assert_eq(state.lookouts_found(), 1)


## La Prueba: cinco oleadas con jefes combinados, más fuertes que el bosque; el círculo
## está cerrado salvo su entrada, y el cofre espera a ganarla.
func test_dusk_trial_data() -> void:
	assert_eq(SideQuests.DUSK_WAVES.size(), 5)
	var combined := 0
	for wave: Array in SideQuests.DUSK_WAVES:
		var leaders := 0
		for member: Array in wave:
			assert_true(XpBudget.NAMES.has(member[0]), "sólo los cuatro tipos base")
			if member[1] != "":
				leaders += 1
		if leaders >= 2:
			combined += 1
	assert_true(combined >= 2, "jefes de grupo combinados en varias oleadas")
	assert_true(SideQuests.DUSK_LEVELS.x >= RegionOne.LEVELS["forest"].y + 1, "más fuerte que el resto del bosque")
	var state := _state()
	assert_false(state.chest_available(&"e_dusk"))
	assert_true(state.win_challenge(SideQuests.DUSK_CHALLENGE))
	assert_true(state.chest_available(&"e_dusk"))
	assert_true(GemRewards.TITLES.has(&"r1_dusk_trial"), "da un título")
	assert_true(SideQuests.in_dusk(SideQuests.DUSK_CENTER + Vector3(3, 0, 0)))
	# Por la entrada se pasa; al otro lado del círculo, la raíz corta.
	var gate := Vector2(SideQuests.DUSK_GATE.x, SideQuests.DUSK_GATE.z)
	assert_false(ForestLayout.blocked(gate, 0.4), "la entrada está abierta")
	var center := Vector2(SideQuests.DUSK_CENTER.x, SideQuests.DUSK_CENTER.z)
	var back := center - (gate - center)
	assert_true(ForestLayout.blocked(back, 0.4), "el resto del corro, cerrado")


## La duración estimada de la región: las 2–3 h del brief, más el cuarto de hora largo que
## añade la savia del templo (v1.1, pedida como mazmorra de enigmas complejos).
func test_region_one_takes_two_to_three_hours() -> void:
	var minutes := TimeBudget.total()
	# v1.2: el Espejo del Alba alarga la región (el usuario la quiere más larga): tope 270.
	assert_true(minutes >= 120.0 and minutes <= 270.0, "la región 1 dura unos %d min" % roundi(minutes))
	assert_eq(TimeBudget.stages().size(), XpBudget.stages().size(), "mismos tramos que la experiencia")


## v0.74.0: Lumo da la pista que sirve según lo que llevas, nunca la solución entera.
func test_temple_hints_follow_what_blocks_you() -> void:
	var state := _state()
	# Recién llegado: hay salas abiertas por mirar.
	state.see_room(1, Vector2i(2, 2))
	assert_true(TempleHints.next_hint(1, state).contains("no has cruzado"), "primero, explorar lo abierto")
	# Todo lo alcanzable visto: queda algún cofre.
	for cell: Vector2i in TempleHints.reachable(1, state):
		state.see_room(1, cell)
	var hint := TempleHints.next_hint(1, state)
	assert_true(hint.contains("reto"), "luego, las salas de reto: %s" % hint)
	for id: StringName in TempleLayout.CHALLENGES:
		if int(TempleLayout.CHALLENGES[id][0]) == 1:
			state.win_challenge(id)
	hint = TempleHints.next_hint(1, state)
	assert_true(hint.contains("cofre"), "y los cofres a mano: %s" % hint)
	# Con una llave, el candado.
	for id: StringName in RegionOne.here(RegionOne.CHESTS, RegionOne.TEMPLE, 1):
		if TempleHints.reachable(1, state).has(TempleLayout.cell_at(RegionOne.CHESTS[id][2])):
			state.open_chest(id)
	state.add_small_key()
	hint = TempleHints.next_hint(1, state)
	assert_true(hint.contains("candado") and hint.contains("una llave"), "con llave, el candado: %s" % hint)
	# Avanzar cambia la marca de progreso (reinicia el reloj de la pista).
	var before := TempleHints.progress_mark(1, state)
	state.add_small_key()
	assert_true(TempleHints.progress_mark(1, state) != before, "una llave más cuenta como avanzar")
	# En cualquier estado hay una pista con texto.
	for f in range(1, RegionOne.TEMPLE_FLOORS + 1):
		assert_true(TempleHints.next_hint(f, _state()).length() > 10, "piso %d tiene pista" % f)


## v0.75.0: los vecinos de la aldea hablan según cómo va el bosque.
func test_villagers_follow_the_forest() -> void:
	var state := _state()
	var story := state.story
	assert_eq(RegionVillagers.stage(story, state), RegionVillagers.Stage.GREY)
	for id: StringName in RegionVillagers.FOLK:
		var entry: Array = RegionVillagers.FOLK[id]
		assert_true(StorySpeakers.INFO.has(id), "%s tiene retrato" % id)
		var at: Vector3 = entry[1]
		assert_false(ForestLayout.blocked(Vector2(at.x + 1.0, at.z + 1.0), 0.3), "a %s se le puede hablar" % id)
		for stage in RegionVillagers.Stage.values():
			assert_true((entry[2][stage] as Array).size() >= 2, "%s tiene frases en la etapa %d" % [id, stage])
		# Hablar seguido no repite la misma frase.
		assert_true(RegionVillagers.line(id, RegionVillagers.Stage.GREY, 0) != RegionVillagers.line(id, RegionVillagers.Stage.GREY, 1))
	story.profile.story["done"]["r1_heart"] = true
	assert_eq(RegionVillagers.stage(story, state), RegionVillagers.Stage.RESTORED)


## v0.75.0: los encuentros hechos a mano salen una vez, en su sitio y cuando tienen sentido.
func test_encounters_fire_once_where_they_belong() -> void:
	var state := _state()
	var story := state.story
	for id: StringName in RegionEncounters.LIST:
		var entry: Dictionary = RegionEncounters.LIST[id]
		var center: Vector3 = entry["at"]
		var points := RegionEncounters.spawn_points(id, center)
		assert_eq(points.size(), (entry["members"] as Array).size(), "%s tiene sitio para todos" % id)
		for member: Array in entry["members"]:
			assert_true(member[0] in [&"wolf", &"beetle", &"shroom", &"wraith"], "%s usa bichos del bosque" % id)
		assert_false(RegionEncounters.due(id, center + Vector3(40, 0, 0), story, state), "%s no sale de lejos" % id)
	var bridge: Vector3 = RegionEncounters.LIST[&"bridge_ambush"]["at"]
	assert_true(RegionEncounters.due(&"bridge_ambush", bridge, story, state))
	story.set_flag(RegionEncounters.flag_key(&"bridge_ambush"), true)
	assert_false(RegionEncounters.due(&"bridge_ambush", bridge, story, state), "la emboscada sale una vez")
	# Las sombras del sello sólo con la misión del sello en marcha.
	var seal: Vector3 = RegionEncounters.LIST[&"seal_shadows"]["at"]
	assert_false(RegionEncounters.due(&"seal_shadows", seal, story, state))
	# Los guardianes, sólo con la higuera dormida.
	var fig: Vector3 = RegionEncounters.LIST[&"fig_guard"]["at"]
	assert_true(RegionEncounters.due(&"fig_guard", fig, story, state))
	assert_eq(fig, RegionOne.FIGS[RegionEncounters.LIST[&"fig_guard"]["fig"]])


## v0.76.0: el Diario del bosque cuenta lo hecho y el resumen del capítulo lo enseña.
func test_completion_and_chapter_summary() -> void:
	var state := _state()
	var story := state.story
	var list := RegionCompletion.entries(story, state, null)
	assert_eq(list.size(), 11, "once apartados (con el mapa, v0.80.1)")
	for entry: Array in list:
		assert_true(int(entry[3]) > 0, "%s tiene algo que encontrar" % entry[0])
		assert_true(int(entry[2]) <= int(entry[3]))
	var before := RegionCompletion.percent(list)
	state.restore_fig(0)
	state.restore_fig(1)
	state.restore_fig(2)
	var after := RegionCompletion.percent(RegionCompletion.entries(story, state, null))
	assert_true(after >= before + 9, "las tres higueras suben un apartado entero (%d → %d)" % [before, after])
	assert_true(RegionCompletion.missing_hints(list).size() > 0, "dice qué falta")
	ChapterFinale.count(story, ChapterFinale.KILLS)
	ChapterFinale.count(story, ChapterFinale.KILLS)
	story.set_flag(ChapterFinale.TIME, 3900.0)
	var rows := ChapterFinale.summary(story, state, null)
	var by_label := {}
	for row: Array in rows:
		by_label[row[0]] = row[1]
	assert_eq(by_label["Enemigos derrotados"], "2")
	assert_eq(by_label["Tiempo en el bosque"], "1 h 05 min")
	assert_true(by_label.has("Bosque descubierto") and by_label.has("Cofres"))


## v0.76.0: los consejos de primera vez salen una vez.
func test_mechanic_tips_show_once() -> void:
	var state := _state()
	MechanicTips.story = state.story
	MechanicTips.hud = null
	assert_true(MechanicTips.notify(&"blocks"))
	assert_false(MechanicTips.notify(&"blocks"), "la segunda vez, no")
	assert_false(MechanicTips.notify(&"nada"), "sólo los que existen")
	MechanicTips.story = null
	assert_false(MechanicTips.notify(&"armor"), "sin región activa no hace nada")
	for id: StringName in [&"gel_guard", &"withered_root", &"slime_king", &"ash_stag"]:
		assert_true(BossPhase.epithet(id) != "", "%s tiene sobrenombre" % id)


## v0.77.0: metas del Diario: se recogen una vez, al llegar al porcentaje.
func test_diary_milestones_claim_once() -> void:
	var progression := CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, "knight"))
	var story := progression.story
	assert_true(RegionCompletion.claimable(progression, 40).is_empty(), "al 40 % aún nada")
	assert_eq(RegionCompletion.claimable(progression, 80).size(), 2, "al 80 %: la del 50 y la del 75")
	var gold_before := progression.wallet.gold()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var drop := RegionCompletion.claim(progression, story, &"r1_diary_50", rng)
	assert_true(drop != null and drop.gold == 600 and drop.gear.size() == 1 and drop.gear[0].quality == WeaponQuality.Grade.EPIC, "oro y una pieza épica")
	progression.collect_loot(drop)
	assert_eq(progression.wallet.gold(), gold_before + 600)
	assert_true(RegionCompletion.claim(progression, story, &"r1_diary_50", rng) == null, "una sola vez")
	RegionCompletion.claim(progression, story, &"r1_diary_75", rng)
	for chest_id: StringName in RegionOne.HIDDEN_CHESTS:
		assert_true(story.flag("r1_hseen_%s" % chest_id, false), "el 75 %% marca %s en el mapa" % chest_id)
	var last := RegionCompletion.claim(progression, story, &"r1_diary_100", rng)
	assert_true(last.gear[0].quality == WeaponQuality.Grade.LEGENDARY, "el 100 % da una legendaria")
	assert_true("Corazón del bosque" in GemRewards.earned_titles(progression), "y el título")
	assert_true(RegionCompletion.claimable(progression, 100).is_empty())


## v0.77.0: élites con rasgo.
func test_elite_affixes() -> void:
	var base := load("res://resources/enemies/slime.tres") as EnemyData
	for affix: StringName in EliteAffix.AFFIXES:
		var data := EliteAffix.make_data(base, affix)
		assert_eq(data.rank, EnemyData.Rank.ELITE, "%s es subjefe" % affix)
		assert_true(data.max_health > base.max_health and data.xp_reward > base.xp_reward, "%s: más vida y experiencia" % affix)
		assert_true(data.attack_damage > base.attack_damage, "%s: también pega más (v1.0)" % affix)
		assert_true(data.display_name.ends_with(EliteAffix.display(affix).to_lower()))
	assert_eq(base.rank, EnemyData.Rank.NORMAL, "los datos compartidos no se tocan")
	var beetle := EliteAffix.make_data(load("res://resources/enemies/armored_beetle.tres") as EnemyData, EliteAffix.ARMORED)
	assert_eq(beetle.display_name, "Escarabajo acorazado de élite", "el rasgo no repite lo que el nombre ya dice")
	assert_true(EliteAffix.make_data(base, EliteAffix.SWIFT).move_speed > base.move_speed, "el veloz corre más")
	var old_zone := EnemyScaling.zone_levels
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	EnemyScaling.zone_levels = Vector2i.ZERO
	var none := 0
	for i in 200:
		if EliteAffix.roll(rng, base) == &"":
			none += 1
	assert_eq(none, 200, "sin franja de niveles (prólogo, Plaza) no salen élites")
	EnemyScaling.zone_levels = Vector2i(5, 12)
	var some := 0
	for i in 1000:
		if EliteAffix.roll(rng, base) != &"":
			some += 1
	var expected := EliteAffix.CHANCE * 1000.0
	assert_true(some > expected * 0.6 and some < expected * 1.5, "alrededor de %d de cada 1000 (%d)" % [roundi(expected), some])
	assert_eq(EliteAffix.roll(rng, base.as_leader("Jefe")), &"", "un jefe de grupo no lleva rasgo")
	EnemyScaling.zone_levels = old_zone


## v0.79.0: la cueva tiene planta irregular; nada de lo que hay que alcanzar puede quedar
## dentro de la roca del borde (cofres, esquirlas, fogata, campamentos, pasos, entradas).
func test_cave_outline_keeps_everything_reachable() -> void:
	for floor_ in [0, 1]:
		var cave := CaveBuilder.new()
		cave.half_size = RegionOne.CAVE_HALF
		cave.shaped = true
		cave.set("_floor", floor_)
		cave._collect_outline_keep()
		var points: Array[Vector3] = [RegionOne.CAVE_ENTRY, RegionOne.CAVE_DEPTHS_UP, RegionOne.CAVE_CLIMB_LOW, RegionOne.CAVE_CLIMB_HIGH]
		for table: Dictionary in [RegionOne.CHESTS, RegionOne.SHARDS]:
			for id: StringName in RegionOne.here(table, RegionOne.CAVE, floor_):
				points.append(table[id][2])
		for camp: Dictionary in RegionOne.camps_for(RegionOne.CAVE, floor_):
			points.append(camp["at"])
		for id: StringName in SapSpots.here(RegionOne.CAVE, floor_):
			for key: String in ["bed", "gate", "inside"]:
				if SapSpots.SPOTS[id].has(key):
					points.append(SapSpots.SPOTS[id][key])
		for id: StringName in RegionOne.WAYPOINTS:
			if RegionOne.waypoint_location(id) == RegionOne.CAVE and RegionOne.waypoint_floor(id) == floor_:
				points.append(RegionOne.waypoint_position(id))
		for point in points:
			assert_true(cave.inside_outline(Vector2(point.x, point.z), 1.0), "piso %d: %s queda dentro de la cueva" % [floor_, point])
		# Y las esquinas ya no son el cuadrado: la punta queda fuera.
		assert_false(cave.inside_outline(Vector2(RegionOne.CAVE_HALF - 1.0, RegionOne.CAVE_HALF - 1.0)), "piso %d: la esquina es roca" % floor_)
		cave.free()


## v0.79.0: el bosque redondea sus esquinas; lo que hay que alcanzar sigue dentro.
func test_forest_corners_are_round_and_keep_content() -> void:
	var half := RegionOne.HALF_EXTENTS
	assert_true(ForestLayout.blocked(half - Vector2(2.0, 2.0)), "la punta de la esquina está cerrada")
	assert_false(ForestLayout.blocked(Vector2(0.0, half.y - 2.0)), "el borde recto sigue donde estaba")
	for table: Dictionary in [RegionOne.CHESTS, RegionOne.SHARDS]:
		for id: StringName in RegionOne.here(table, RegionOne.FOREST, 0):
			var at: Vector3 = table[id][2]
			assert_true(ForestLayout.inside(Vector2(at.x, at.z), 2.0), "%s dentro del bosque" % id)


## v0.83.0: gastar la llave en el candado «equivocado» ya no deja una sala cerrada para siempre.
func test_temple_never_strands_a_locked_room() -> void:
	var state := _state()
	# Piso 1 y 3 hechos, piso 2: sólo la llave de las vasijas.
	for chest: StringName in [&"t_key1a", &"t_key1b", &"t_key3a"]:
		state.open_chest(chest)
	for door: StringName in [&"t1_g_t", &"t1_m_b", &"t3_g_x"]:
		state.add_small_key()
		assert_eq(state.open_temple_door(door), "")
	state.open_chest(&"t_key2a")
	state.add_small_key()
	assert_false(state.temple_key_stranded(), "con una llave no hay problema")
	assert_true(state.open_temple_door(&"t2_a_k") != "" and state.small_keys() == 1, "con savia, el flotador traba el cerrojo del Rey y no gasta la llave")
	state.turn_sap_gate(2)
	assert_eq(state.open_temple_door(&"t2_a_k"), "", "en seco, la gasta en la puerta del Rey")
	assert_true(state.temple_key_stranded(), "el Tesoro guarda la otra llave: sin salida")
	assert_true(state.rescue_temple_key(), "las raíces dan una llave")
	assert_eq(state.small_keys(), 1)
	assert_false(state.rescue_temple_key(), "sólo cuando hace falta")
	assert_eq(state.open_temple_door(&"t2_p_t"), "", "y se abre el Tesoro")
	state.open_chest(&"t_key2b")
	state.add_small_key()
	assert_false(state.temple_key_stranded(), "sobra una llave: no hay candados cerrados")


func test_temple_in_order_needs_no_rescue() -> void:
	var state := _state()
	state.open_chest(&"t_key1a")
	state.add_small_key()
	assert_eq(state.open_temple_door(&"t1_m_b"), "", "primero la brújula, que guarda otra llave")
	assert_false(state.temple_key_stranded(), "la llave de la brújula está al alcance")


## v1.0: los títulos tienen forma femenina para las heroínas.
func test_titles_follow_the_hero_sex() -> void:
	var hero := CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.FEMALE, "rogue"))
	assert_eq(GemRewards.title_text(&"r1_figs", hero), "Amiga de las higueras")
	assert_eq(GemRewards.title_text(&"r1_explorer", hero), "Caminante del bosque", "los neutros no cambian")
	assert_eq(GemRewards.title_text(&"r1_figs", _hero()), "Amigo de las higueras")
	for id: StringName in GemRewards.TITLES_FEMALE:
		assert_true(GemRewards.TITLES.has(id), "%s existe en TITLES" % id)


## v1.0: el cofre épico da un arma del estilo que lleva el héroe.
func test_epic_chest_matches_worn_style() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for style in [WeaponData.Style.GREATSWORD, WeaponData.Style.STAFF, WeaponData.Style.BOW]:
		for i in 10:
			var drop := RegionChest.roll(RegionOne.Chest.EPIC, 5, rng, [], style)
			assert_eq(int(drop.gear[0].weapon.style), int(style), "estilo %d" % style)


## v1.0: al cerrar la llegada a las Dunas (donde se acaba la historia de momento), Lumo
## recuerda lo que queda en el Bosque: sólo lo que falte, y por este orden.
func test_lumo_reminds_only_what_is_left_in_the_forest() -> void:
	var story := _state().story
	assert_eq(ChapterFinale.forest_reminder(story, null), ChapterFinale.REMINDER_DRAGON, "sin calmar al Draco: el latido bajo el templo")
	story.profile.story["done"]["r1_dragon"] = true
	assert_eq(ChapterFinale.forest_reminder(story, null), ChapterFinale.REMINDER_DUSK, "con el Draco calmado: la Prueba de la Penumbra")
	story.profile.story["done"]["r1_dusk"] = true
	assert_eq(ChapterFinale.forest_reminder(story, null), ChapterFinale.REMINDER_DIARY, "con las dos hechas: el Diario")
	assert_eq(ChapterFinale.forest_reminder(null, null), "", "sin historia no añade nada")
	var texts := [ChapterFinale.REMINDER_DRAGON, ChapterFinale.REMINDER_DUSK, ChapterFinale.REMINDER_DIARY]
	for text: String in texts:
		assert_true(text.begins_with("Mientras, ") and text.length() <= 90, "una frase corta que sigue a «Volveremos…»: %s" % text)
		assert_eq(texts.count(text), 1, "tres frases distintas")


## v1.0: con el capítulo acabado y sin misión, el objetivo del Bosque es el Diario: su cifra
## y la meta que viene. Con un premio sin recoger lo dice, y al 100 % pone «completo».
func test_diary_objective_names_the_next_goal() -> void:
	assert_eq(RegionCompletion.objective_text(0, 0), "Diario del Bosque: 0 %\npremio al 50 %")
	assert_eq(RegionCompletion.objective_text(62, 0), "Diario del Bosque: 62 %\npremio al 75 %")
	assert_eq(RegionCompletion.objective_text(75, 0), "Diario del Bosque: 75 %\npremio al 100 %", "la meta ya alcanzada no se repite")
	assert_eq(RegionCompletion.objective_text(62, 1), "Diario del Bosque: 62 %\npremio por recoger")
	assert_eq(RegionCompletion.objective_text(100, 1), "Diario del Bosque: 100 %\npremio por recoger")
	assert_eq(RegionCompletion.objective_text(100, 0), "Diario del Bosque: completo")
	# En el recuadro del objetivo: dos líneas, la cifra arriba y el premio debajo.
	var tracker := QuestTracker.new()
	for text: String in [RegionCompletion.objective_text(5, 0), RegionCompletion.objective_text(75, 0), RegionCompletion.objective_text(100, 1)]:
		tracker.set_objective(text)
		assert_eq(Array(tracker.layout_lines()[0]), Array(text.split("\n")), "cada mitad en su línea")
	tracker.free()
	var state := _state()
	var story := state.story
	var before := RegionCompletion.percent_now(story, null)
	assert_eq(before, RegionCompletion.percent(RegionCompletion.entries(story, state, null)), "la misma cifra que enseña el Diario")
	for index in RegionOne.FIGS.size():
		state.restore_fig(index)
	assert_true(RegionCompletion.percent_now(story, null) > before, "sube con lo que se hace en el bosque")
	assert_eq(RegionCompletion.percent_now(story, null, state), RegionCompletion.percent_now(story, null), "con el estado de la región o sin él")
	assert_eq(RegionCompletion.percent_now(null, null), 0)


## v1.4: reglas de la Torre de la Marea.
func test_tide_tower_rules() -> void:
	assert_true(TideTower.is_boss_floor(5) and TideTower.is_boss_floor(10) and not TideTower.is_boss_floor(4) and not TideTower.is_boss_floor(0), "hay jefe cada cinco pisos")
	var seen := {}
	for block in TideTower.BOSSES.size():
		var id := TideTower.boss_of((block + 1) * TideTower.BLOCK)
		seen[id] = true
		assert_true(ResourceLoader.exists("res://scenes/enemies/%s.tscn" % id) and TideTower.BOSS_NAMES.has(id), "el jefe %s existe y tiene nombre" % id)
	assert_eq(seen.size(), TideTower.BOSSES.size(), "en los primeros bloques sale cada jefe una vez")
	assert_eq(TideTower.boss_of((TideTower.BOSSES.size() + 1) * TideTower.BLOCK), TideTower.BOSSES[0], "tras el último jefe vuelve el primero: no hay techo")
	var level := 0
	for floor_ in range(1, 200):
		assert_true(TideTower.level_of(floor_) >= level and TideTower.level_of(floor_) <= TideTower.MAX_LEVEL, "el nivel no baja al subir ni pasa del máximo (piso %d)" % floor_)
		level = TideTower.level_of(floor_)
	for floor_ in [1, 4, 9, 14, 23]:
		var waves := TideTower.waves_of(floor_)
		assert_eq(str(waves), str(TideTower.waves_of(floor_)), "el mismo piso sale siempre igual (%d)" % floor_)
		var leaders := 0
		for wave: Array in waves:
			assert_true(wave.size() >= 3 and wave.size() <= 6, "cada oleada lleva de tres a seis enemigos")
			for member: Array in wave:
				assert_true(member[0] in [&"slime", &"spore", &"wolf", &"shroom", &"beetle", &"wraith"], "sólo salen comunes conocidos")
				leaders += int(member[1] != "")
		assert_eq(leaders, int(floor_ % TideTower.BLOCK == TideTower.BLOCK - 1), "el cuarto piso de cada bloque lleva un jefe de grupo, y sólo él (piso %d)" % floor_)
	assert_true(str(TideTower.waves_of(3, 1)) != str(TideTower.waves_of(3, 2)), "otra semilla, otra torre")
	assert_true(TideTower.better(3, 90.0, 2, 10.0) and TideTower.better(3, 80.0, 3, 90.0) and not TideTower.better(3, 90.0, 3, 90.0) and not TideTower.better(0, 0.0, 0, 0.0), "gana quien supera más pisos; a igualdad, quien tarda menos")
	assert_eq(TideTower.describe(3, 161.0), "3 pisos · 2:41", "la marca se escribe en pisos y tiempo")
	assert_eq(TideTower.describe(0, 0.0), "sin marca", "sin pisos no hay marca")


## v1.5: la semana de la torre: regla, bendiciones, marca y premios.
func test_tide_tower_week() -> void:
	var seen := {}
	for week in TideTower.RULES.size():
		seen[TideTower.rule_of(week)] = true
		assert_true(TideTower.rule_name(TideTower.rule_of(week)) != "" and TideTower.rule_text(TideTower.rule_of(week)) != "", "cada regla tiene nombre y texto")
	assert_eq(seen.size(), TideTower.RULES.size(), "las reglas rotan: una distinta cada semana")
	assert_eq(TideTower.week(WeeklyBoss.WEEK * 100 - WeeklyBoss.MONDAY_SHIFT), TideTower.week(WeeklyBoss.WEEK * 100 - WeeklyBoss.MONDAY_SHIFT + WeeklyBoss.WEEK - 1), "de lunes a domingo es la misma semana")
	assert_true(TideTower.week(WeeklyBoss.WEEK * 100 - WeeklyBoss.MONDAY_SHIFT) != TideTower.week(WeeklyBoss.WEEK * 101 - WeeklyBoss.MONDAY_SHIFT), "el lunes cambia")
	assert_eq(TideTower.waves_of(3, 7, TideTower.RULE_HIGH).size(), TideTower.waves_of(3, 7).size() + 1, "Marea alta: una oleada más")
	for floor_ in [2, 4, 9]:
		for wave: Array in TideTower.waves_of(floor_, 7, TideTower.RULE_ELITE):
			var elites := 0
			for member: Array in wave:
				elites += int(member[2] != &"")
				assert_true(member[2] == &"" or (EliteAffix.AFFIXES.has(member[2]) and member[1] == ""), "el élite lleva un rasgo conocido y no es el jefe de grupo")
			assert_eq(elites, 1, "Marea brava: un élite por oleada (piso %d)" % floor_)
	for wave: Array in TideTower.waves_of(4, 7):
		for member: Array in wave:
			assert_eq(member[2], &"", "sin esa regla no hay élites")
	var options := TideTower.blessing_options(5, 7)
	assert_true(options.size() == 3 and options[0] != options[1] and options[1] != options[2] and options[0] != options[2], "se ofrecen tres bendiciones distintas")
	assert_eq(str(options), str(TideTower.blessing_options(5, 7)), "las mismas para todos esa semana")
	for id: StringName in TideTower.BLESSINGS:
		assert_true(TideTower.blessing_name(id) != "" and TideTower.blessing_text(id) != "" and not TideTower.blessing_modifiers([id]).is_empty(), "la bendición %s tiene nombre, texto y efecto" % id)
	assert_eq(TideTower.describe_blessings([&"edge", &"shell", &"edge"]), "Filo de la Marea ×2, Concha", "las bendiciones se cuentan juntas")
	# Marca y premios de la semana.
	var profile := CharacterProfile.new()
	var story := StoryProgress.new(profile)
	var progression := CharacterProgression.create(profile)
	var monday := WeeklyBoss.WEEK * 100 - WeeklyBoss.MONDAY_SHIFT
	assert_true(TideTower.record_week(story, 6, 300.0, monday) and not TideTower.record_week(story, 4, 100.0, monday), "la marca de la semana se queda con la mejor subida")
	var gold := progression.wallet.gold()
	var gems := progression.wallet.gems()
	var given := TideTower.claim(progression, story, 11, monday)
	assert_eq(given["gold"], TideTower.REWARDS[0][0] + TideTower.REWARDS[1][0], "once pisos son dos jefes: dos premios")
	assert_true(progression.wallet.gold() == gold + given["gold"] and progression.wallet.gems() == gems + given["gems"] and progression.wallet.material(&"slime_gel") == TideTower.REWARDS[0][3], "el premio llega a la cartera")
	assert_eq(TideTower.claim(progression, story, 11, monday)["gold"], 0, "cada premio, una vez por semana")
	assert_eq(TideTower.claim(progression, story, 16, monday)["gold"], TideTower.REWARDS[2][0], "subir más da sólo lo que faltaba")
	assert_eq(TideTower.claim(progression, story, 999, monday)["gems"], TideTower.REWARDS[3][1] + TideTower.REWARDS[4][1], "pasado el último premio no hay más")
	assert_eq(TideTower.rewards_left(story, monday), 0, "premios de la semana cobrados")
	assert_true(TideTower.week_floor(story, monday + WeeklyBoss.WEEK) == 0 and TideTower.rewards_left(story, monday + WeeklyBoss.WEEK) == TideTower.REWARDS.size(), "la semana siguiente la marca y los premios vuelven a cero")
	assert_eq(TideTower.claim(progression, story, 5, monday + WeeklyBoss.WEEK)["gold"], TideTower.REWARDS[0][0], "y se vuelven a cobrar")
	for reward: Array in TideTower.REWARDS:
		assert_true(MaterialCatalog.get_default().find(reward[2]) != null and reward[2] != &"sylvaryn_scale", "el material del premio existe y no es del Draco")
	assert_eq(TideTower.describe_reward({"gold": 200, "gems": 5, "materials": {}}), "200 de oro · 5 gemas", "el premio se escribe en una línea")


## v1.6: compartir la marca de la torre por código, tablón y títulos.
func test_tide_tower_sharing() -> void:
	var monday := WeeklyBoss.WEEK * 100 - WeeklyBoss.MONDAY_SHIFT
	var week := TideTower.week(monday)
	var code := TideTower.make_code("  Ana María la del Río  ", week, 17, 1100.9)
	assert_true(code.begins_with("MAREA-") and not " " in code and not "=" in code and not "+" in code and not "/" in code, "el código es una sola palabra que se puede pegar en un mensaje (%s)" % code)
	var entry := TideTower.read_code("  %s \n" % code)
	assert_true(entry.get("name") == "Ana María la d" and entry.get("week") == week and entry.get("floors") == 17 and entry.get("time") == 1100.0, "el código se lee de vuelta: nombre recortado, semana, pisos y tiempo")
	assert_eq(TideTower.make_code("Ana", week, 0, 0.0), "", "sin pisos no hay código")
	var broken := code.replace("-", "-x") if false else code.left(code.length() - 1) + ("0" if not code.ends_with("0") else "1")
	for bad: String in ["", "hola", "MAREA-", "MAREA-abc", broken, code.substr(0, 12), TideTower.make_code("Ana", week, 18, 1100.0).left(20) + code.substr(20)]:
		assert_true(TideTower.read_code(bad).is_empty(), "un código roto o cambiado no vale («%s»)" % bad)
	var profile := CharacterProfile.create("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := StoryProgress.new(profile)
	assert_eq(TideTower.my_code(story, monday), "", "sin marca esta semana no hay código propio")
	TideTower.record_week(story, 12, 734.0, monday)
	assert_eq(TideTower.read_code(TideTower.my_code(story, monday)).get("name"), "Lia", "mi código lleva mi nombre")
	assert_eq(TideTower.add_rival(story, code, monday), "", "se apunta la marca de un código")
	assert_eq(TideTower.add_rival(story, TideTower.make_code("Kai", week, 9, 500.0), monday), "", "y otra")
	assert_true(TideTower.add_rival(story, TideTower.make_code("Kai", week, 8, 100.0), monday) != "" and TideTower.rivals(story, monday).size() == 2, "una marca peor del mismo nombre no entra")
	assert_true(TideTower.add_rival(story, TideTower.make_code("Kai", week, 12, 800.0), monday) == "" and TideTower.rivals(story, monday).size() == 2, "una mejor sustituye a la anterior")
	assert_eq(TideTower.add_rival(story, TideTower.make_code("Leo", week - 1, 30, 900.0), monday), "Ese código es de otra semana", "un código de otra semana no entra")
	assert_eq(TideTower.add_rival(story, "MAREA-zzz-000000", monday), "Ese código no vale", "ni uno inventado")
	var names: Array = TideTower.board(story, monday).map(func(row: Dictionary) -> String: return row["name"])
	assert_eq(str(names), str(["Ana María la d", "Lia", "Kai"]), "el tablón va de la mejor a la peor: a igualdad de pisos gana el tiempo")
	assert_true(TideTower.board(story, monday)[1]["me"] and not TideTower.board(story, monday)[0]["me"], "y marca cuál es la tuya")
	for k in TideTower.MAX_RIVALS + 3:
		TideTower.add_rival(story, TideTower.make_code("Rival %d" % k, week, 3 + k, 100.0), monday)
	assert_eq(TideTower.rivals(story, monday).size(), TideTower.MAX_RIVALS, "el tablón tiene tope")
	assert_true(TideTower.board(story, monday + WeeklyBoss.WEEK).is_empty(), "la semana siguiente el tablón empieza vacío")
	# El guardado pasa por JSON: los números vuelven como decimales.
	story.set_flag(TideTower.RIVALS, JSON.parse_string(JSON.stringify(story.flag(TideTower.RIVALS))))
	assert_eq(TideTower.board(story, monday).size(), TideTower.MAX_RIVALS + 1, "el tablón se lee igual tras guardar y cargar")
	# Títulos.
	var progression := CharacterProgression.create(profile)
	assert_true(TideTower.claim_titles(progression, 9).is_empty(), "con nueve pisos no hay título")
	assert_eq(str(TideTower.claim_titles(progression, 26)), str(["Rompeolas", "Quien remonta la Marea"]), "veintiséis pisos dan los dos primeros")
	assert_true(TideTower.claim_titles(progression, 26).is_empty() and "Rompeolas" in GemRewards.earned_titles(progression), "cada título se gana una vez y queda en la lista")
	assert_eq(str(TideTower.claim_titles(progression, 50)), str(["Señora de la Marea"]), "el último, con su forma femenina")
	for id: StringName in TideTower.TITLE_FLOORS:
		assert_true(GemRewards.TITLES.has(id) and GemRewards.gems_of(id) == 0, "el logro %s da título y no gemas" % id)

