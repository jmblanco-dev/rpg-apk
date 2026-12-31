class_name TimeBudget
extends RefCounted
## Cuánto se tarda en la región 1 por tramos (v0.60.0), como XpBudget con la experiencia:
## una estimación por contenido, no una partida cronometrada. Suma minutos por actividad
## con los mismos tramos y los mismos datos (RegionOne, TempleLayout, SapSpots,
## SideQuests…), para ver si la región llega a las 2–3 h del brief y dónde se queda corta.
##
## Supuestos (los minutos de abajo): un jugador que no corre, que lee los diálogos, pelea
## cada campamento una vez y media (como XpBudget), anda los caminos varias veces (ida,
## vuelta y rodeos) y muere o descansa de vez en cuando (OVERHEAD). Lo que tarda de verdad
## lo dice el registro de partida (PlaytestLog): cuando llegue uno, se ajustan aquí.
##
## Lo usa tools/region/time_budget.gd (la tabla de docs/REGION1.md) y el test del ritmo.

## Minutos por cosa.
const CAMP := 0.5
const WAVE := 0.4
const CHEST := 0.15
## v1.2 (DawnMirror): cada esquirla es un acertijo, un desvío y a menudo una prueba; y
## hay que llevarlas al marco (MIRROR: los viajes a la aldea y la Cámara del Alba).
const SHARD := 1.6
const MIRROR := 4.0
const SHRINE := 3.0
## v1.2 · Molino hundido: tres ruedas, cuatro balsas, dos campamentos y la sala de la muela.
const MILL := 12.0
## v1.2 · Túmulo de ceniza: cuatro pebeteros, dos emboscadas, dos campamentos y el Centinela.
const BARROW := 15.0
const SECRET := 0.5
const QUEST := 0.6
const PUZZLE := 2.5
const BOSS := 3.0
const SUBBOSS := 2.0
const TEMPLE_ROOM := 0.6
const SEEDBED := 1.0
## v1.1, la savia del templo: cruzar y entender un estanque, y las idas y vueltas entre
## pisos del examen de la llave grande (dos cargas y el camino a la compuerta de abajo).
const SAP_TANK := 2.0
const SAP_EXAM := 4.0
const LOOKOUT := 1.5
## Andar: m/s del héroe sin bonos (StatBlock.move_speed) y veces que se recorre cada
## camino del exterior en el tramo del bosque (ida, vuelta, rodeos y recados).
const WALK_SPEED := 5.6
const FOREST_WALKS := 2.5
## Muertes, descansos, menús, forja… (fracción de lo demás).
const OVERHEAD := 0.15
const PROLOGUE := 5.0


## [[nombre del tramo, minutos], …] en el orden de XpBudget.stages().
static func stages() -> Array:
	var forest := 0.0
	var temple := 0.0
	var sap := 0.0
	var late := 0.0
	var paths := 0.0
	for path: Array in ForestLayout.PATHS:
		for i in path.size() - 1:
			paths += (path[i] as Vector2).distance_to(path[i + 1])
	forest += paths * FOREST_WALKS / WALK_SPEED / 60.0
	forest += camps(RegionOne.FOREST) + camps(RegionOne.CAVE)
	forest += SUBBOSS
	forest += PUZZLE
	forest += SHARD * RegionOne.SHARDS.size() + MIRROR
	forest += SECRET * (RegionOne.FOREST_SECRETS.size() + 1)
	forest += CHEST * _chests(func(id: StringName, entry: Array) -> bool: return entry[0] != RegionOne.TEMPLE and not _is_late(id) and entry[1] == 0)
	forest += QUEST * _quests(func(id: String) -> bool: return (id.begins_with("r1_") or id.begins_with("forest_")) and not id in [&"r1_temple", &"r1_heart"] and not StringName(id) in XpBudget.LATE_QUESTS)
	forest += 2.0 * (RegionOne.VERMIN_COUNT / 3.0 + RegionOne.CORRUPTION.size()) * CAMP
	temple += TEMPLE_ROOM * TempleLayout.ROOMS.size() * 9
	temple += camps(RegionOne.TEMPLE, [1, 2, 3])
	for id: StringName in TempleLayout.CHALLENGES:
		temple += WAVE * (TempleLayout.CHALLENGES[id][2] as Array).size()
	temple += SUBBOSS + BOSS
	temple += PUZZLE * (RegionState.TEMPLE_PUZZLES.size() + 2)
	temple += SEEDBED * (TempleLayout.SEEDS.size() + TempleSap.SPROUTS.size())
	# Espejos y la llama, un enigma cada uno; los tres estanques y el examen.
	temple += PUZZLE * 2 + SAP_TANK * TempleSap.TANKS.size() + SAP_EXAM
	temple += CHEST * _chests(func(_id: StringName, entry: Array) -> bool: return entry[0] == RegionOne.TEMPLE)
	temple += QUEST * 2
	# Vuelta con el cántaro: andar hasta cada semillero (media vuelta al exterior) y las
	# Raíces hondas.
	sap += paths * 0.5 / WALK_SPEED / 60.0
	sap += SEEDBED * SapSpots.SPOTS.size()
	sap += camps(RegionOne.CAVE, [1])
	sap += WAVE * CaveDepths.WAVES.size()
	sap += CHEST * _chests(func(id: StringName, entry: Array) -> bool: return entry[0] == RegionOne.CAVE and int(entry[1]) == 1 or _is_sap_chest(id))
	sap += SECRET
	# Secundarias del final: el canal (tres compuertas lejos entre sí), los miradores y la
	# Prueba de la Penumbra (con algún intento fallido).
	late += QUEST * XpBudget.LATE_QUESTS.size()
	late += PUZZLE + SEEDBED * RegionState.CANAL_GATES
	late += LOOKOUT * SideQuests.LOOKOUTS.size()
	late += WAVE * SideQuests.DUSK_WAVES.size() * 1.5
	late += CHEST * (SideQuests.LOOKOUTS.size() + 2)
	# v1.2 · Santuarios de reto (Shrines): llegar, un par de intentos y su cofre.
	late += SHRINE * Shrines.SHRINES.size()
	late += MILL + BARROW
	var result := [["Prólogo", PROLOGUE]]
	for stage: Array in [["Bosque y cueva", forest], ["Templo y Rama", temple], ["Cántaro y Raíces hondas", sap], ["Secundarias y la Prueba", late]]:
		result.append([stage[0], float(stage[1]) * (1.0 + OVERHEAD)])
	return result


static func total() -> float:
	var minutes := 0.0
	for stage: Array in stages():
		minutes += float(stage[1])
	return minutes


## Minutos de pelear los campamentos de un lugar (una vez y media, como XpBudget).
static func camps(place: String, floors: Array = [0]) -> float:
	var count := 0
	for floor_: int in floors:
		count += RegionOne.camps_for(place, floor_).size()
	return count * CAMP * (1.0 + XpBudget.FOREST_SWEEPS)


static func _chests(keep: Callable) -> int:
	var count := 0
	for id: StringName in RegionOne.CHESTS:
		if keep.call(id, RegionOne.CHESTS[id]):
			count += 1
	return count


static func _quests(keep: Callable) -> int:
	var count := 0
	for quest in QuestCatalog.get_default().quests:
		if keep.call(String(quest.id)):
			count += 1
	return count


## Cofres de las secundarias del final (no cuentan en el tramo del bosque).
static func _is_late(id: StringName) -> bool:
	return String(id).begins_with("c_look_") or id in [&"e_canal", &"e_dusk"] or _is_sap_chest(id)


static func _is_sap_chest(id: StringName) -> bool:
	for spot: StringName in SapSpots.SPOTS:
		if SapSpots.SPOTS[spot]["chest"] == id and SapSpots.has_bed(spot):
			return true
	return false
