class_name RegionOne
extends RefCounted
## Región 1 — Bosque sin color (docs/REGION1.md). Datos fijos de la región: lugares,
## subzonas, fogatas de viaje, esquirlas, cofres, semillas e higueras. Es la única fuente
## de posiciones: los builders dibujan aquí, main.gd y el HUD leen de aquí.
##
## Decisiones (prompt 4, ver docs/REGION1.md):
## - Mapa exterior continuo (aldea, bosque marchito, cascada, claro de la higuera) y dos
##   interiores con carga propia: la cueva y el templo (un piso por carga).
## - La cámara mira desde +X+Z: avanzar hacia -X-Z es «subir» por la pantalla. Lo alto
##   (cascada, templo, acantilados) va en los lados lejanos.
## TODO(prompt 5, pendiente — no implementar sin que lo pida el usuario): jefe semanal por zona (repetible una vez por
## semana, jefe difícil con mejoras específicas de esa zona como recompensa; docs/PENDING.md).

## Lugares (StoryProgress.location()). El exterior reutiliza el id «forest».
const FOREST := "forest"
const CAVE := "cave"
const TEMPLE := "temple"
const LOCATIONS: Array[String] = [FOREST, CAVE, TEMPLE]
const INTERIORS: Array[String] = [CAVE, TEMPLE]
const TEMPLE_FLOORS := 3

# --- Exterior ------------------------------------------------------------------------

const HALF_SIZE := 40.0
## Portal de vuelta a la Plaza y llegada desde ella.
const PLAZA_PORTAL := Vector3(32.0, 0.0, 30.0)
const ENTRY := Vector3(29.0, 0.0, 27.0)

## Subzonas: id → [nombre, centro, radio]. La aldea es la base de la región.
const ZONES := {
	&"village": ["Aldea de Rama", Vector3(24.0, 0.0, 22.0), 9.5],
	&"withered": ["Bosque marchito", Vector3(0.0, 0.0, 2.0), 15.0],
	&"waterfall": ["Cascada gris", Vector3(10.0, 0.0, -29.0), 11.0],
	&"fig_glade": ["Claro de la higuera", Vector3(-26.0, 0.0, 10.0), 10.0],
	&"cave": ["Cueva de raíces", Vector3(-33.0, 0.0, -14.0), 5.0],
	&"temple": ["Templo del Bosque", Vector3(-24.0, 0.0, -31.0), 7.0],
}

const RAMA := Vector3(17.5, 0.0, 15.5)
const SEFI := Vector3(27.5, 0.0, 16.5)
## Piedra de los sets (cambiar de set sólo en la aldea o en la Plaza).
const SET_STONE := Vector3(28.5, 0.0, 24.5)
const VILLAGE_HUTS: Array[Vector3] = [Vector3(31.0, 0, 19.0), Vector3(20.5, 0, 29.5), Vector3(30.5, 0, 26.5)]
## Puerta de la cueva y del templo en el exterior.
const CAVE_DOOR := Vector3(-34.0, 0.0, -14.0)
const TEMPLE_DOOR := Vector3(-24.0, 0.0, -33.0)

## Fogatas de viaje: id → [lugar, posición, nombre, piso del templo (0 si no)].
## La de la aldea es el altar de portales (también lleva a la Plaza).
const WAYPOINTS := {
	&"village": [FOREST, Vector3(21.0, 0.0, 24.5), "Aldea de Rama", 0],
	&"withered": [FOREST, Vector3(5.0, 0.0, 8.0), "Bosque marchito", 0],
	&"fig_glade": [FOREST, Vector3(-20.0, 0.0, 14.5), "Claro de la higuera", 0],
	&"waterfall": [FOREST, Vector3(19.5, 0.0, -22.5), "Cascada gris", 0],
	&"cave": [CAVE, Vector3(11.0, 0.0, 11.5), "Cueva de raíces", 0],
	&"temple": [TEMPLE, Vector3(9.5, 0.0, 8.5), "Templo del Bosque", 1],
}
const VILLAGE_WAYPOINT := &"village"
## Distancia a la que una fogata se descubre (y se enciende) sola.
const DISCOVER_RADIUS := 7.0

## Las tres higueras sagradas (historia secundaria): una por misión.
const FIGS: Array[Vector3] = [Vector3(-29.5, 0.0, 6.0), Vector3(-3.0, 0.0, -26.0), Vector3(-9.0, 0.0, -9.0)]
## Radio de color que devuelve cada higuera al restaurarse (color parcial).
const FIG_REACH := 16.0
## Semillas de la primera higuera: una en el bosque, una en la cascada y otra en la cueva.
## Como esquirlas y cofres: id → [lugar, piso, posición].
const SEEDS := {
	&"seed_withered": [FOREST, 0, Vector3(9.0, 0.0, -5.5)],
	&"seed_waterfall": [FOREST, 0, Vector3(21.0, 0.0, -33.0)],
	&"seed_cave": [CAVE, 0, Vector3(-14.5, 0.0, -4.0)],
}
## Focos de Penumbra que rodean la tercera higuera («limpiar la corrupción»).
const CORRUPTION: Array[Vector3] = [Vector3(-13.0, 0.0, -6.0), Vector3(-6.0, 0.0, -13.5), Vector3(-12.5, 0.0, -13.0)]
## Guarida de la Raíz Apagada (subjefe del bosque, v0.51.0): brota junto a la tercera
## higuera cuando se han quemado los tres focos (misión «Savia corrupta»). Despierta al
## acercarse a menos de ROOT_WAKE.
## Delante de la higuera (detrás, la copa la tapaba desde la cámara).
const ROOT_LAIR := Vector3(-10.5, 0.0, -3.5)
const ROOT_WAKE := 10.0
## Nido de alimañas junto a la segunda higuera («ahuyentar alimañas»).
const VERMIN_NEST := Vector3(-3.0, 0.0, -21.0)
const VERMIN_COUNT := 6

## Puzzle de la cascada: compuertas que desvían el agua (SluicePuzzle).
## En el orden en que las cruza el canal (de la fuente, al este, a la rueda, al oeste).
const SLUICE_GATES: Array[Vector3] = [Vector3(17.0, 0.0, -31.0), Vector3(14.0, 0.0, -27.0), Vector3(8.5, 0.0, -24.5)]
const WATERFALL := Vector3(10.0, 0.0, -37.0)
const POOL := Vector3(10.0, 0.0, -32.0)
const POOL_RADIUS := 3.6
## Hueco tras la cascada (se abre al resolver el puzzle).
const FALL_HOLLOW := Vector3(10.0, 0.0, -36.0)

## Recinto de rocas con espinas en la entrada (zona de habilidad: se cruza rodando).
const THORN_POCKET := Vector3(17.0, 0.0, -9.0)

# --- Cueva de raíces (interior) -------------------------------------------------------

const CAVE_HALF := 20.0
const CAVE_ENTRY := Vector3(15.5, 0.0, 15.5)
## Tres partes en el mismo plano: la caverna baja, la galería alta (rodeada de sima: se
## sube trepando raíces) y la cámara honda tras las espinas.
const CAVE_LOWER := Rect2(-7.0, -7.0, 26.0, 26.0)
const CAVE_UPPER := Rect2(-19.0, -19.0, 10.0, 38.0)
const CAVE_DEEP := Rect2(-7.0, -19.0, 26.0, 11.0)
## Raíces para trepar: abajo ↔ arriba.
const CAVE_CLIMB_LOW := Vector3(-5.0, 0.0, 3.0)
const CAVE_CLIMB_HIGH := Vector3(-11.5, 0.0, 3.0)
## Pasillo de espinas entre la caverna baja y la cámara honda.
const CAVE_THORNS := Rect2(3.5, -9.5, 4.0, 4.0)

# --- Templo del Bosque (interior, un piso por carga) ---------------------------------

const TEMPLE_HALF := 16.0
const TEMPLE_ARRIVAL := Vector3(12.0, 0.0, 12.0)
const TEMPLE_STAIRS := Vector3(-12.5, 0.0, -12.5)
## Cada piso tiene una parte sellada en la esquina lejana (x y z menores que SEAL_LINE en
## los pisos 1 y 2; x menor que SEAL_LINE en el 3) que abre su puzzle. Los muros
## interiores son bajos: la cámara mira desde +X+Z y no deben tapar al héroe.
const SEAL_LINE := -5.0
## Hueco de la puerta de la parte sellada (pisos 1 y 2: en el muro x = SEAL_LINE).
const SEAL_DOOR := Vector3(-5.0, 0.0, -10.5)
## Piso 1 · antorchas en orden (TorchPuzzle).
const TORCHES: Array[Vector3] = [Vector3(-5.0, 0, -1.0), Vector3(-1.0, 0, -5.0), Vector3(3.0, 0, -1.0), Vector3(-1.0, 0, 3.0)]
const MURAL := Vector3(-9.0, 0.0, 3.5)
## Piso 2 · bloques de presión (BlockPuzzle): centro de la rejilla y celda.
const BLOCK_ORIGIN := Vector3(3.0, 0.0, 3.0)
const BLOCK_CELL := 2.0
## Sala del Rey Limo (piso 2), tras la puerta de las placas: aparece aquí al entrar.
const KING_HALL := Vector3(-10.5, 0.0, -10.0)
## Piso 3 · espejos de luz (BeamPuzzle): centro de la rejilla y celda.
const BEAM_ORIGIN := Vector3(3.5, 0.0, 1.5)
const BEAM_CELL := 2.6
## Piso 3: el muro x = SEAL_LINE se abre por aquí cuando la luz llega al receptor.
const BEAM_DOOR := Vector3(-5.0, 0.0, 6.7)
## Sala del corazón: el Ciervo de Ceniza aparece aquí; el cristal está en el altar.
const HEART_ROOM := Vector3(-10.0, 0.0, 0.0)
const ALTAR := Vector3(-12.0, 0.0, -12.0)

# --- Esquirlas (12) -------------------------------------------------------------------

## id → [lugar, piso, posición, nombre]. Visibles, tras puzzles, en la cueva y en zonas
## de habilidad (espinas que se cruzan rodando).
const SHARDS := {
	&"shard_village": [FOREST, 0, Vector3(33.0, 0.0, 14.0), "Tras la cabaña"],
	&"shard_stumps": [FOREST, 0, Vector3(-3.0, 0.0, 10.0), "Corro de tocones"],
	&"shard_thorns": [FOREST, 0, Vector3(18.0, 0.0, -10.0), "Entre espinas"],
	&"shard_pool": [FOREST, 0, Vector3(3.5, 0.0, -34.0), "Orilla gris"],
	&"shard_fall": [FOREST, 0, Vector3(12.0, 0.0, -36.5), "Tras la cascada"],
	&"shard_fig": [FOREST, 0, Vector3(-33.5, 0.0, 13.0), "Raíces de la higuera"],
	&"shard_ledge": [CAVE, 0, Vector3(-15.5, 0.0, -15.0), "Cornisa de la sima"],
	&"shard_alcove": [CAVE, 0, Vector3(17.0, 0.0, -4.0), "Rincón de la cueva"],
	&"shard_deep": [CAVE, 0, Vector3(15.0, 0.0, -16.0), "Cámara honda"],
	&"shard_torches": [TEMPLE, 1, Vector3(-13.0, 0.0, -8.5), "Sala de las antorchas"],
	&"shard_blocks": [TEMPLE, 2, Vector3(-14.0, 0.0, -7.0), "Sala del Rey"],
	&"shard_light": [TEMPLE, 3, Vector3(-14.0, 0.0, 6.0), "Sala de la luz"],
}
## Se ven (y quedan marcadas en el mapa) al pasar a menos de esto.
const SHARD_REVEAL := 9.0
const SHARD_GEMS := 5

# --- Cofres -------------------------------------------------------------------------------

enum Chest { COMMON, RARE, EPIC, LEGENDARY }
const CHEST_NAMES: Array[String] = ["Cofre común", "Cofre raro", "Cofre épico", "Cofre legendario"]
const CHEST_COLORS: Array[Color] = [Color(0.62, 0.38, 0.2), Color(0.32, 0.6, 1.0), Color(0.72, 0.4, 1.0), Color(1.0, 0.7, 0.2)]

## id → [lugar, piso, posición, tipo, condición]. Condición: &"" = siempre está;
## si no, sólo aparece cuando se cumple (puzzle, higuera, jefe, todas las esquirlas).
const CHESTS := {
	&"c_withered_1": [FOREST, 0, Vector3(-13.0, 0.0, 5.0), Chest.COMMON, &""],
	&"c_withered_2": [FOREST, 0, Vector3(11.0, 0.0, 13.0), Chest.COMMON, &""],
	&"c_glade": [FOREST, 0, Vector3(-35.0, 0.0, 19.0), Chest.COMMON, &""],
	&"c_waterfall": [FOREST, 0, Vector3(25.0, 0.0, -31.0), Chest.COMMON, &""],
	&"c_cave": [CAVE, 0, Vector3(2.0, 0.0, 15.0), Chest.COMMON, &""],
	&"c_temple": [TEMPLE, 1, Vector3(12.0, 0.0, -7.0), Chest.COMMON, &""],
	&"r_fig_1": [FOREST, 0, FIGS[0] + Vector3(2.6, 0, 2.6), Chest.RARE, &"fig_0"],
	&"r_fig_2": [FOREST, 0, FIGS[1] + Vector3(2.6, 0, 2.6), Chest.RARE, &"fig_1"],
	&"r_fig_3": [FOREST, 0, FIGS[2] + Vector3(2.6, 0, 2.6), Chest.RARE, &"fig_2"],
	&"r_thorns": [FOREST, 0, Vector3(17.5, 0.0, -7.5), Chest.RARE, &""],
	&"r_alcove": [CAVE, 0, Vector3(17.0, 0.0, -1.5), Chest.RARE, &""],
	&"e_fall": [FOREST, 0, Vector3(8.0, 0.0, -36.5), Chest.EPIC, &"sluice"],
	&"e_ledge": [CAVE, 0, Vector3(-15.5, 0.0, 11.0), Chest.EPIC, &""],
	&"e_torches": [TEMPLE, 1, Vector3(-9.5, 0.0, -13.5), Chest.EPIC, &"torches"],
	&"e_king": [TEMPLE, 2, Vector3(-8.5, 0.0, -14.0), Chest.EPIC, &"king"],
	&"l_stag": [TEMPLE, 3, Vector3(-8.0, 0.0, -13.5), Chest.LEGENDARY, &"stag"],
	# v0.51.0: las esquirlas dan su anillo en Épica (las Legendarias de la región 1 sólo
	# salen del jefe final y del gran secreto).
	&"l_shards": [FOREST, 0, Vector3(25.5, 0.0, 19.0), Chest.EPIC, &"all_shards"],
	# El gran secreto: sólo aparece al examinar el destello escondido al fondo de la grieta.
	&"l_secret": [CAVE, 0, Vector3(2.0, 0.0, -16.0), Chest.LEGENDARY, &"cave_secret"],
}
## Pieza única fija de algunos cofres: id → [pieza, calidad] (sólo sale de ahí;
## tools/items/make_armor.gd).
const UNIQUE_ITEMS := {
	&"l_stag": [&"stag_pendant", WeaponQuality.Grade.LEGENDARY],
	&"l_shards": [&"shard_ring", WeaponQuality.Grade.EPIC],
	&"l_secret": [&"eternal_seed", WeaponQuality.Grade.LEGENDARY],
}
## Destello del gran secreto (GemRewards.SECRETS): al examinarlo aparece el cofre.
const CAVE_SECRET := &"r1_cave_hollow"

# --- Enemigos -----------------------------------------------------------------------------

## Campamentos fijos por lugar (y piso). Vuelven al descansar en una fogata.
## Sólo los cuatro tipos base del bosque (decisión del prompt 4).
const CAMPS := {
	"forest": [
		{"at": Vector3(-6.0, 0, -3.0), "members": [&"wolf", &"wolf", &"wolf"]},
		{"at": Vector3(9.0, 0, -3.0), "members": [&"shroom", &"shroom"]},
		{"at": Vector3(-6.0, 0, 13.0), "members": [&"beetle"]},
		{"at": Vector3(13.0, 0, 3.0), "members": [&"wraith", &"shroom"]},
		{"at": Vector3(-19.0, 0, 20.0), "members": [&"wolf", &"wolf"]},
		{"at": Vector3(-31.0, 0, -1.0), "members": [&"shroom", &"beetle"]},
		{"at": Vector3(18.0, 0, -31.0), "members": [&"beetle", &"wolf"]},
		{"at": Vector3(1.0, 0, -31.0), "members": [&"wraith", &"wraith"]},
		{"at": Vector3(-18.0, 0, -22.0), "members": [&"beetle", &"shroom"]},
		{"at": Vector3(-24.0, 0, -12.0), "members": [&"wolf", &"wolf", &"wraith"]},
	],
	"cave": [
		{"at": Vector3(5.0, 0, 6.0), "members": [&"wraith", &"wraith"]},
		{"at": Vector3(12.0, 0, -1.0), "members": [&"beetle", &"shroom"]},
		{"at": Vector3(-14.0, 0, 9.0), "members": [&"shroom", &"shroom"]},
		{"at": Vector3(9.0, 0, -15.0), "members": [&"wolf", &"wolf", &"wolf"]},
	],
	"temple_1": [{"at": Vector3(6.0, 0, 6.0), "members": [&"wraith", &"wolf"]}],
	"temple_2": [{"at": Vector3(-10.0, 0, 8.0), "members": [&"beetle", &"shroom"]}],
	"temple_3": [{"at": Vector3(11.0, 0, -10.0), "members": [&"wraith", &"wraith"]}],
}
## Franja de niveles de cada lugar (EnemyScaling): lleva al héroe al nivel ~10–12.
const LEVELS := {
	"forest": Vector2i(2, 9),
	"cave": Vector2i(5, 10),
	"temple": Vector2i(7, 12),
}


static func is_location(place: String) -> bool:
	return place in LOCATIONS


static func is_interior(place: String) -> bool:
	return place in INTERIORS


## Clave de campamentos y niveles del lugar (el templo, por piso).
static func camp_key(place: String, floor_: int) -> String:
	return "temple_%d" % floor_ if place == TEMPLE else place


static func camps_for(place: String, floor_: int) -> Array:
	return CAMPS.get(camp_key(place, floor_), [])


static func waypoint_name(id: StringName) -> String:
	return WAYPOINTS[id][2] if WAYPOINTS.has(id) else String(id)


static func waypoint_location(id: StringName) -> String:
	return WAYPOINTS[id][0] if WAYPOINTS.has(id) else FOREST


static func waypoint_position(id: StringName) -> Vector3:
	return WAYPOINTS[id][1] if WAYPOINTS.has(id) else ENTRY


static func waypoint_floor(id: StringName) -> int:
	return int(WAYPOINTS[id][3]) if WAYPOINTS.has(id) else 0


## Ids de una tabla (SHARDS, CHESTS, SEEDS: [lugar, piso, posición, …]) en este lugar y piso.
static func here(table: Dictionary, place: String, floor_: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in table:
		var entry: Array = table[id]
		if entry[0] == place and (place != TEMPLE or int(entry[1]) == floor_):
			ids.append(id)
	return ids


## Subzona a la que pertenece un punto del exterior (&"" = camino entre subzonas).
static func zone_at(point: Vector3) -> StringName:
	for id: StringName in ZONES:
		var entry: Array = ZONES[id]
		var center: Vector3 = entry[1]
		if Vector2(point.x - center.x, point.z - center.z).length() <= float(entry[2]):
			return id
	return &""


static func in_village(point: Vector3) -> bool:
	return zone_at(point) == &"village"
