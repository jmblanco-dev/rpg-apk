class_name RegionState
extends RefCounted
## Estado guardado de la región 1, sobre las banderas de la historia
## (`profile.story.flags`, se guarda con el perfil). Sin nodos: lo usan main.gd, el HUD
## y los tests. Claves:
##   r1_wp_<id>         fogata descubierta
##   r1_shard_<id>      esquirla recogida          r1_seen_<id>  esquirla vista (mapa)
##   r1_chest_<id>      cofre abierto
##   r1_seed_<id>       semilla recogida
##   r1_fig_<i>         higuera restaurada
##   r1_corrupt_<i>     foco de corrupción limpiado
##   r1_puzzle_<id>     puzzle resuelto (sluice, torches, blocks, beam)
##   r1_key             llave del piso 3 (la suelta el Rey Limo)
##   r1_floor           piso del templo en el que se está (1–3)
##   r1_arrive          fogata o puerta donde aparecer en la próxima carga
##   r1_tkeys           llaves pequeñas del templo en mano (v0.55.0)
##   r1_tdoor_<id>      puerta con candado o del jefe abierta
##   r1_tbig / r1_tmap / r1_tcompass   llave grande, mapa y brújula del templo
##   r1_troom_<p>_<c>_<f>  sala del templo ya pisada (mapa)
##   r1_tch_<id>        sala de reto ganada
##   r1_jug             Cántaro de savia (v0.56.0; lo guarda el Rey Limo)
##   r1_sd_<id>         semillero regado (su raíz abre un paso del templo)
##   r1_skylight        tragaluz del piso 3 abierto (manivela del mirador; v0.57.0)
##   r1_drain           sumidero del piso 2 abierto: la poza del piso 1 se vacía
##   r1_cave_floor      piso de la cueva en el que se está (0 la cueva, 1 las Raíces
##                      hondas; v0.59.0). Los semilleros de SapSpots usan r1_sd_<id>.
##   r1_look_<zona>     mirador de Sefi encontrado (v0.60.0, SideQuests)
##   r1_canal_<i>       compuerta del canal del molino abierta (0–2); la alberca usa
##                      r1_sd_canal (su reja es un paso de SapSpots)
##   tracked            misión seguida (QuestLog → «Seguir»)

const PUZZLES: Array[StringName] = [&"sluice", &"torches", &"blocks", &"beam"]
const TEMPLE_PUZZLES: Array[StringName] = [&"torches", &"blocks", &"beam"]

var story: StoryProgress


func _init(progress: StoryProgress) -> void:
	story = progress


func _is(key: String) -> bool:
	return bool(story.flag(key, false))


func _set_true(key: String) -> void:
	story.set_flag(key, true)


# --- Atajos (v0.54.0) ---------------------------------------------------------------------

func is_shortcut_open(id: StringName) -> bool:
	return _is("r1_sc_%s" % id)


## Devuelve true si se acaba de abrir.
func open_shortcut(id: StringName) -> bool:
	if is_shortcut_open(id):
		return false
	_set_true("r1_sc_%s" % id)
	return true


func shortcuts_open() -> int:
	var count := 0
	for id: StringName in ForestLayout.SHORTCUTS:
		if is_shortcut_open(id):
			count += 1
	return count


# --- Fogatas -----------------------------------------------------------------------------

func is_discovered(waypoint: StringName) -> bool:
	return _is("r1_wp_%s" % waypoint)


## Devuelve true si no estaba descubierta.
func discover(waypoint: StringName) -> bool:
	if is_discovered(waypoint) or not RegionOne.WAYPOINTS.has(waypoint):
		return false
	_set_true("r1_wp_%s" % waypoint)
	return true


## Fogatas descubiertas, en el orden de RegionOne.WAYPOINTS.
func discovered() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in RegionOne.WAYPOINTS:
		if is_discovered(id):
			result.append(id)
	return result


## Traslado sólo entre puntos descubiertos (restricción del prompt).
func can_travel(from: StringName, to: StringName) -> bool:
	return from != to and is_discovered(from) and is_discovered(to)


# --- Esquirlas -----------------------------------------------------------------------------

func has_shard(id: StringName) -> bool:
	return _is("r1_shard_%s" % id)


func take_shard(id: StringName) -> bool:
	if has_shard(id) or not RegionOne.SHARDS.has(id):
		return false
	_set_true("r1_shard_%s" % id)
	_set_true("r1_seen_%s" % id)
	return true


func shard_count() -> int:
	var total := 0
	for id: StringName in RegionOne.SHARDS:
		if has_shard(id):
			total += 1
	return total


func all_shards() -> bool:
	return shard_count() == RegionOne.SHARDS.size()


func is_shard_seen(id: StringName) -> bool:
	return _is("r1_seen_%s" % id)


func see_shard(id: StringName) -> void:
	if not is_shard_seen(id):
		_set_true("r1_seen_%s" % id)


## v1.2 (DawnMirror): prueba de una esquirla ya superada (la jaula no vuelve).
func trial_done(id: StringName) -> bool:
	return _is("r1_trial_%s" % id)


func win_trial(id: StringName) -> bool:
	if trial_done(id):
		return false
	_set_true("r1_trial_%s" % id)
	return true


## v1.2 (Shrines): santuario de reto superado alguna vez.
func shrine_done(id: StringName) -> bool:
	return _is("r1_shrine_%s" % id)


func win_shrine(id: StringName) -> bool:
	if shrine_done(id):
		return false
	_set_true("r1_shrine_%s" % id)
	return true


func shrines_done() -> int:
	var total := 0
	for id: StringName in Shrines.SHRINES:
		total += int(shrine_done(id))
	return total


## Esquirlas ya encajadas en el marco del Espejo del Alba.
func mirror_placed() -> int:
	return clampi(int(story.flag("r1_mirror", 0)), 0, RegionOne.SHARDS.size())


## Encaja las que se llevan encima; devuelve cuántas eran nuevas.
func place_shards() -> int:
	var before := mirror_placed()
	var now := shard_count()
	if now <= before:
		return 0
	story.set_flag("r1_mirror", now)
	return now - before


func mirror_whole() -> bool:
	return mirror_placed() >= RegionOne.SHARDS.size()


# --- Cofres y semillas ------------------------------------------------------------------

func is_chest_open(id: StringName) -> bool:
	return _is("r1_chest_%s" % id)


func open_chest(id: StringName) -> bool:
	if is_chest_open(id) or not RegionOne.CHESTS.has(id):
		return false
	_set_true("r1_chest_%s" % id)
	return true


## ¿Está ya en el mundo? (Los de condición aparecen al cumplirse.)
func chest_available(id: StringName) -> bool:
	if not RegionOne.CHESTS.has(id) or is_chest_open(id):
		return false
	return condition_met(RegionOne.CHESTS[id][4])


func condition_met(condition: StringName) -> bool:
	match condition:
		&"":
			return true
		&"all_shards":
			return all_shards()
		&"mirror_8":
			return mirror_placed() >= 8
		&"mirror_whole":
			return mirror_whole()
		&"barrow_done":
			return _is(BarrowPlay.FLAG_DONE)
		&"mill_done":
			return _is(MillPlay.FLAG_DONE)
		&"cave_secret":
			return story.profile.gem_awards.has(String(RegionOne.CAVE_SECRET))
		&"king":
			return has_key()
		&"stag":
			return story.is_done(&"r1_heart") or _is("r1_stag_down")
		&"fig_0", &"fig_1", &"fig_2":
			return is_fig_restored(int(String(condition).right(1)))
	if String(condition).begins_with("look_"):
		return _is("r1_%s" % condition)
	if String(condition).begins_with("shrine_"):
		return shrine_done(StringName(String(condition).trim_prefix("shrine_")))
	if String(condition).begins_with("ch_"):
		return challenge_done(StringName(String(condition).substr(3)))
	if String(condition).begins_with("sd_"):
		return is_seed_grown(condition)
	if condition == &"drain":
		return is_drained()
	return is_solved(condition)


func has_seed(id: StringName) -> bool:
	return _is("r1_seed_%s" % id)


func take_seed(id: StringName) -> bool:
	if has_seed(id) or not RegionOne.SEEDS.has(id):
		return false
	_set_true("r1_seed_%s" % id)
	return true


# --- Higueras y corrupción ---------------------------------------------------------------

func is_flame_lit(id: StringName) -> bool:
	return _is("r1_flame_%s" % id)


## Enciende una llama de los guardianes. true si no lo estaba.
func light_flame(id: StringName) -> bool:
	if is_flame_lit(id):
		return false
	_set_true("r1_flame_%s" % id)
	return true


func flames_lit() -> int:
	var count := 0
	for id: StringName in RegionOne.GUARDIAN_FLAMES:
		if is_flame_lit(id):
			count += 1
	return count


func is_fig_restored(index: int) -> bool:
	return _is("r1_fig_%d" % index)


func restore_fig(index: int) -> bool:
	if index < 0 or index >= RegionOne.FIGS.size() or is_fig_restored(index):
		return false
	_set_true("r1_fig_%d" % index)
	return true


func figs_restored() -> int:
	var total := 0
	for i in RegionOne.FIGS.size():
		if is_fig_restored(i):
			total += 1
	return total


func is_corruption_cleansed(index: int) -> bool:
	return _is("r1_corrupt_%d" % index)


func cleanse(index: int) -> bool:
	if is_corruption_cleansed(index):
		return false
	_set_true("r1_corrupt_%d" % index)
	return true


# --- Puzzles, llave y templo ------------------------------------------------------------

func is_solved(puzzle: StringName) -> bool:
	return _is("r1_puzzle_%s" % puzzle)


func solve(puzzle: StringName) -> bool:
	if is_solved(puzzle):
		return false
	_set_true("r1_puzzle_%s" % puzzle)
	return true


func temple_puzzles_solved() -> int:
	var total := 0
	for puzzle in TEMPLE_PUZZLES:
		if is_solved(puzzle):
			total += 1
	return total


func has_key() -> bool:
	return _is("r1_key")


func take_key() -> void:
	_set_true("r1_key")


# --- Templo como mazmorra (v0.55.0, TempleLayout) --------------------------------------

func small_keys() -> int:
	return int(story.flag("r1_tkeys", 0))


func add_small_key() -> void:
	story.set_flag("r1_tkeys", small_keys() + 1)


## v0.83.0: ¿sin salida? Las llaves pequeñas valen para cualquier candado, y hay llaves
## dentro de salas con candado: gastar la última en el candado «equivocado» dejaba una
## sala cerrada para siempre. Sin salida = sin llaves, con algún candado cerrado al que se
## llega, y sin ningún cofre de llave por abrir al que se pueda llegar (contando como
## abiertos los pasos que se abren sin llave: sellos, savia y la del jefe).
func temple_key_stranded() -> bool:
	if small_keys() > 0:
		return false
	var frontier := 0
	var reachable_keys := 0
	for floor_: int in TempleLayout.ROOMS:
		var reach := {Vector2i(2, 2): true}
		var grew := true
		while grew:
			grew = false
			for id: StringName in TempleLayout.DOORS:
				var door: Array = TempleLayout.DOORS[id]
				if int(door[0]) != floor_ or (door[3] == &"lock" and not is_temple_door_open(id)):
					continue
				for pair: Array in [[door[1], door[2]], [door[2], door[1]]]:
					if reach.has(pair[0]) and not reach.has(pair[1]):
						reach[pair[1]] = true
						grew = true
		for id: StringName in TempleLayout.DOORS:
			var door: Array = TempleLayout.DOORS[id]
			if int(door[0]) == floor_ and door[3] == &"lock" and not is_temple_door_open(id) and (reach.has(door[1]) or reach.has(door[2])):
				frontier += 1
		for chest_id: StringName in TempleLayout.CHEST_ITEMS:
			var chest: Array = RegionOne.CHESTS[chest_id]
			if TempleLayout.CHEST_ITEMS[chest_id] == &"small_key" and int(chest[1]) == floor_ and not is_chest_open(chest_id) and reach.has(TempleLayout.cell_at(chest[2])):
				reachable_keys += 1
	return frontier > 0 and reachable_keys == 0


## Si no hay salida, da una llave de rescate (y cuenta cuántas). true si la dio.
func rescue_temple_key() -> bool:
	if not temple_key_stranded():
		return false
	add_small_key()
	story.set_flag("r1_tkeys_rescued", int(story.flag("r1_tkeys_rescued", 0)) + 1)
	return true


## Abre una puerta del templo: con candado gasta una llave pequeña; la del jefe pide la
## llave grande (no se gasta). Devuelve "" si se abre o el motivo si no.
func open_temple_door(id: StringName) -> String:
	if not TempleLayout.DOORS.has(id):
		return "no existe"
	if is_temple_door_open(id):
		return ""
	match TempleLayout.DOORS[id][3]:
		&"lock":
			# v1.1: el cerrojo de la Sala del Rey lo traba un flotador mientras haya savia.
			if id == TempleLayout.FLOAT_LOCK and sap_floods(int(TempleLayout.DOORS[id][0])):
				return "Un flotador traba el cerrojo: no cede mientras la savia esté alta"
			if small_keys() <= 0:
				return "Necesitas una llave pequeña"
			story.set_flag("r1_tkeys", small_keys() - 1)
		&"boss":
			if not has_big_key():
				return "Necesitas la llave grande"
		_:
			return "no tiene cerradura"
	_set_true("r1_tdoor_%s" % id)
	return ""


## ¿Se pasa por la puerta? Huecos siempre; sellos con su puzzle; candados y la del jefe
## abiertas (o ya superadas antes de la v0.55.0: su condición).
func is_temple_door_open(id: StringName) -> bool:
	var door: Array = TempleLayout.DOORS[id]
	match door[3]:
		&"open":
			return true
		&"seal", &"pit", &"ledge", &"stone", &"grate":
			return condition_met(door[4])
	if _is("r1_tdoor_%s" % id):
		return true
	return door[4] != &"" and condition_met(door[4])


## El Cántaro de savia. Quien ya venció al Ciervo antes de la v0.56.0 también lo tiene.
func has_jug() -> bool:
	return _is("r1_jug") or _is("r1_stag_down")


func take_jug() -> bool:
	if _is("r1_jug"):
		return false
	_set_true("r1_jug")
	return true


func is_seed_grown(id: StringName) -> bool:
	return _is("r1_%s" % id)


## Riega un semillero (con el cántaro). true si es la primera vez.
func grow_seed(id: StringName) -> bool:
	if not has_jug() or is_seed_grown(id):
		return false
	_set_true("r1_%s" % id)
	return true


# --- v0.60.0: secundarias (SideQuests) ---------------------------------------------------

const CANAL_GATES := 3


## Compuertas del canal del molino abiertas (en orden: la cuenta para en la primera cerrada).
func canal_open() -> int:
	var count := 0
	while count < CANAL_GATES and _is("r1_canal_%d" % count):
		count += 1
	return count


## Abre la compuerta `index` si es la siguiente. true si se ha abierto ahora.
func open_canal(index: int) -> bool:
	if index != canal_open():
		return false
	_set_true("r1_canal_%d" % index)
	if canal_open() == CANAL_GATES:
		# El agua llega a la alberca y sube su reja (paso sd_canal de SapSpots, sin cántaro).
		_set_true("r1_sd_canal")
	return true


func is_lookout_found(id: StringName) -> bool:
	return _is("r1_look_%s" % id)


func find_lookout(id: StringName) -> bool:
	if is_lookout_found(id):
		return false
	_set_true("r1_look_%s" % id)
	return true


func lookouts_found() -> int:
	var count := 0
	for id: StringName in SideQuests.LOOKOUTS:
		if is_lookout_found(id):
			count += 1
	return count


## El tragaluz: sin él, los espejos del piso 3 no tienen luz que guiar. Las partidas que ya
## resolvieron la luz lo tienen abierto.
func skylight_open() -> bool:
	return _is("r1_skylight") or is_solved(&"beam")


func open_skylight() -> bool:
	if skylight_open():
		return false
	_set_true("r1_skylight")
	return true


# --- La savia del templo (v1.1, TempleSap) ------------------------------------------------

## Hasta qué piso llega la savia (0 a 3; el templo empieza lleno).
func sap_level() -> int:
	return clampi(int(story.flag("r1_sap", TempleSap.FULL)), 0, TempleSap.FULL)


func sap_floods(floor_: int) -> bool:
	return TempleSap.flooded(sap_level(), floor_)


## Gira la compuerta de ese piso. Devuelve el nivel nuevo.
func turn_sap_gate(floor_: int) -> int:
	var level := TempleSap.toggled(sap_level(), floor_)
	story.set_flag("r1_sap", level)
	_settle_root()
	return level


## La raíz viva del cántaro (&"" = ninguna) y la que sujeta una balsa.
func live_root() -> StringName:
	return StringName(String(story.flag("r1_live_root", "")))


func root_held() -> StringName:
	return StringName(String(story.flag("r1_root_held", "")))


## Riega un brote: su raíz pasa a ser la viva y la anterior se seca. false si ya lo era.
func water_sprout(id: StringName) -> bool:
	if live_root() == id:
		return false
	story.set_flag("r1_live_root", String(id))
	_settle_root()
	return true


func _settle_root() -> void:
	story.set_flag("r1_root_held", String(TempleSap.held_after(live_root(), root_held(), sap_level())))


func raft_up(tank: StringName) -> bool:
	return TempleSap.raft_up(tank, sap_level(), root_held())


## El pebetero de las Columnas caídas, encendido: suelta la rueda de la compuerta 1.
func is_gate_free(floor_: int) -> bool:
	match floor_:
		1:
			return _is("r1_flame_carried")
		3:
			return is_solved(&"mirrors")
	return true


func carry_flame() -> bool:
	if _is("r1_flame_carried"):
		return false
	_set_true("r1_flame_carried")
	return true


## El cajón del examen (TempleSap.Crate).
func crate() -> int:
	return int(story.flag("r1_crate", TempleSap.Crate.ON_GALLERY))


func push_crate() -> bool:
	var now := crate()
	if now == TempleSap.Crate.ON_PLATE or (now == TempleSap.Crate.IN_BED and sap_floods(3)):
		return false
	story.set_flag("r1_crate", now + 1)
	return true


func exam_open() -> bool:
	return TempleSap.plate_pressed(crate(), sap_level())


func is_drained() -> bool:
	return _is("r1_drain")


func drain() -> bool:
	if is_drained():
		return false
	_set_true("r1_drain")
	return true


func has_big_key() -> bool:
	return _is("r1_tbig")


func has_temple_map() -> bool:
	return _is("r1_tmap")


func has_compass() -> bool:
	return _is("r1_tcompass")


## Da el objeto de un cofre del templo (TempleLayout.CHEST_ITEMS).
func take_temple_item(item: StringName) -> void:
	match item:
		&"small_key":
			add_small_key()
		&"big_key":
			_set_true("r1_tbig")
		&"map":
			_set_true("r1_tmap")
		&"compass":
			_set_true("r1_tcompass")


func is_room_seen(floor_: int, cell: Vector2i) -> bool:
	return _is("r1_troom_%d_%d_%d" % [floor_, cell.x, cell.y])


## Devuelve true si es la primera vez.
func see_room(floor_: int, cell: Vector2i) -> bool:
	if is_room_seen(floor_, cell):
		return false
	_set_true("r1_troom_%d_%d_%d" % [floor_, cell.x, cell.y])
	return true


func challenge_done(id: StringName) -> bool:
	return _is("r1_tch_%s" % id)


func win_challenge(id: StringName) -> bool:
	if challenge_done(id):
		return false
	_set_true("r1_tch_%s" % id)
	return true


func temple_floor() -> int:
	return clampi(int(story.flag("r1_floor", 1)), 1, RegionOne.TEMPLE_FLOORS)


func set_temple_floor(value: int) -> void:
	story.set_flag("r1_floor", clampi(value, 1, RegionOne.TEMPLE_FLOORS))


## Dónde aparecer en la próxima carga: una fogata (id) o una puerta ("door:<lugar>").
func cave_floor() -> int:
	return clampi(int(story.flag("r1_cave_floor", 0)), 0, RegionOne.CAVE_FLOORS - 1)


func set_cave_floor(value: int) -> void:
	story.set_flag("r1_cave_floor", clampi(value, 0, RegionOne.CAVE_FLOORS - 1))


## Piso de `place` en el que se está (el templo y la cueva; el exterior es el 0).
func floor_in(place: String) -> int:
	match place:
		RegionOne.TEMPLE:
			return temple_floor()
		RegionOne.CAVE:
			return cave_floor()
	return 0


func arrival() -> String:
	return String(story.flag("r1_arrive", ""))


func set_arrival(spot: String) -> void:
	story.set_flag("r1_arrive", spot)


func take_arrival() -> String:
	var spot := arrival()
	story.profile.story["flags"].erase("r1_arrive")
	return spot


# --- Partidas que ya terminaron el capítulo anterior ------------------------------------

## Las partidas que acabaron el capítulo 1 anterior lo dan por terminado (decisión del
## prompt 4): higueras restauradas, puzzles y jefe resueltos y la aldea descubierta.
## Esquirlas, cofres y el resto de fogatas siguen por encontrar.
func complete_story() -> void:
	for i in RegionOne.FIGS.size():
		restore_fig(i)
		cleanse(i)
	for id: StringName in RegionOne.SEEDS:
		take_seed(id)
	for puzzle in PUZZLES:
		solve(puzzle)
	take_key()
	_set_true("r1_stag_down")
	_set_true("r1_tbig")
	_set_true("r1_jug")
	_set_true("r1_skylight")
	for id: StringName in TempleLayout.SEEDS:
		_set_true("r1_%s" % id)
	for id: StringName in TempleLayout.CHALLENGES:
		win_challenge(id)
	for id: StringName in TempleLayout.DOORS:
		if TempleLayout.DOORS[id][3] in [&"lock", &"boss"]:
			_set_true("r1_tdoor_%s" % id)
	discover(RegionOne.VILLAGE_WAYPOINT)
