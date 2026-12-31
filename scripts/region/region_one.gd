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
## v0.82.0: el jefe semanal de la región (WeeklyBoss) vive en la Hondonada del Draco (LAIR).

## Lugares (StoryProgress.location()). El exterior reutiliza el id «forest».
const FOREST := "forest"
const CAVE := "cave"
const TEMPLE := "temple"
## v0.82.0: la Hondonada del Draco, guarida de Sylvaryn (el Draco semanal, WeeklyBoss).
const LAIR := "lair"
## v1.0: la gruta tras la cascada, ahora un interior propio (GrottoBuilder). Antes era un
## hueco de 9 × 5 m en el exterior, abierto por detrás hasta el río.
const GROTTO := "grotto"
## v1.2: la Cámara del Alba, bajo la aldea (DawnMirror, DawnBuilder).
const DAWN := "dawn"
## v1.2: el Molino hundido, bajo el molino de la cascada (MillBuilder, MillPlay).
const MILL := "mill"
## v1.2: el Túmulo de ceniza, bajo la Cresta (BarrowBuilder, BarrowPlay).
const BARROW := "barrow"
## La Torre de la Marea (v1.4): modo de reto; se entra desde la Plaza (TidePlay).
const TIDE := "tide"
const LOCATIONS: Array[String] = [FOREST, CAVE, TEMPLE, LAIR, GROTTO, DAWN, MILL, BARROW, TIDE]
const INTERIORS: Array[String] = [CAVE, TEMPLE, LAIR, GROTTO, DAWN, MILL, BARROW, TIDE]
const TIDE_HALF := 13.0
const TIDE_ENTRY := Vector3(10.0, 0.0, 10.0)
const TIDE_BOARD := Vector3(3.0, 0, 9.5)
const TIDE_ALTAR := Vector3(10.0, 0.0, 3.5)
const TEMPLE_FLOORS := 3

# --- Exterior ------------------------------------------------------------------------

## Medio ancho (x) y medio alto (z) del exterior: 240 × 200 m (v0.52.0, antes 80 × 80).
## Se carga por trozos (ChunkStreamer); el trazado (caminos, río, acantilados, raíces y
## zarzas) está en ForestLayout.
const HALF_EXTENTS := Vector2(120.0, 100.0)
## Portal de vuelta a la Plaza y llegada desde ella.
const PLAZA_PORTAL := Vector3(96.0, 0.0, 80.0)
const ENTRY := Vector3(93.0, 0.0, 77.0)

## Subzonas: id → [nombre, centro, radio]. La aldea es la base de la región.
## v0.52.0: las cuatro de antes, más grandes y separadas, y tres nuevas (Hondonada
## húmeda, Cresta de ceniza y Ciénaga de raíces). Ver docs/REGION1.md («Mapa grande»).
const ZONES := {
	&"village": ["Aldea de Rama", Vector3(88.0, 0.0, 72.0), 12.0],
	&"withered": ["Bosque marchito", Vector3(20.0, 0.0, 28.0), 24.0],
	&"waterfall": ["Cascada gris", Vector3(40.0, 0.0, -78.0), 16.0],
	&"fig_glade": ["Claro de la higuera", Vector3(-62.0, 0.0, 40.0), 16.0],
	&"hollow": ["Hondonada húmeda", Vector3(-18.0, 0.0, 70.0), 18.0],
	&"ridge": ["Cresta de ceniza", Vector3(90.0, 0.0, -32.0), 20.0],
	&"marsh": ["Ciénaga de raíces", Vector3(-42.0, 0.0, -30.0), 22.0],
	&"cave": ["Cueva de raíces", Vector3(-112.0, 0.0, -18.0), 6.0],
	&"temple": ["Templo del Bosque", Vector3(-78.0, 0.0, -88.0), 9.0],
}

const RAMA := Vector3(81.5, 0.0, 65.5)
const SEFI := Vector3(91.5, 0.0, 66.5)
## Piedra de los sets (cambiar de set sólo en la aldea o en la Plaza).
const SET_STONE := Vector3(92.5, 0.0, 74.5)
const VILLAGE_HUTS: Array[Vector3] = [Vector3(95.0, 0, 69.0), Vector3(84.5, 0, 79.5), Vector3(94.5, 0, 76.5)]
## Puerta de la cueva y del templo en el exterior.
const CAVE_DOOR := Vector3(-113.0, 0.0, -18.0)
const TEMPLE_DOOR := Vector3(-78.0, 0.0, -90.0)
## v0.82.0: la boca de la Hondonada del Draco, al norte del escarpe (pasado el canal). Mira
## hacia +Z. Se abre con «El latido bajo el templo» (r1_dragon).
const LAIR_DOOR := Vector3(-4.0, 0.0, -91.5)

## La Hondonada por dentro: un círculo de raíces gigantes (LairBuilder). Centro en el
## origen; la entrada al sureste (cerca de la cámara), el mural al noroeste.
const LAIR_HALF := 20.0
const LAIR_RADIUS := 15.0
const LAIR_ENTRY := Vector3(10.2, 0.0, 10.2)
const LAIR_MURAL := Vector3(-9.0, 0.0, -9.0)
## Dónde duerme Sylvaryn (aparece al cruzar LAIR_WAKE desde la entrada).
const LAIR_NEST := Vector3(-2.0, 0.0, -2.0)
const LAIR_WAKE := 9.5

## La gruta de la cascada por dentro (GrottoBuilder, v1.0): una sala redonda de roca húmeda
## con una poza en el centro. Centro en el origen; la salida al sureste (cerca de la cámara,
## donde se ve la luz de la cascada), el altar de Ondra al noroeste.
const GROTTO_HALF := 14.0
const GROTTO_RADIUS := 10.5
const GROTTO_ENTRY := Vector3(7.0, 0.0, 7.0)
const GROTTO_POOL := Vector3(-0.5, 0.0, 0.5)
const GROTTO_POOL_RADIUS := 2.6
const GROTTO_SHRINE := Vector3(-5.6, 0.0, -5.6)
## Boca de la gruta en el exterior: al fondo del hueco, tras la cortina de agua.
## v1.0: la boca está en la roca, justo detrás de la cortina (no hay hueco que pisar).
const GROTTO_DOOR := Vector3(40.0, 0.0, -86.3)
## v1.2 · El Espejo del Alba: el marco (en la aldea) y la bajada a la Cámara, que aparece
## con el espejo entero; y la Cámara por dentro (redonda, como la gruta).
const MIRROR_FRAME := Vector3(87.6, 0.0, 63.6)
const MIRROR_FRAME_YAW := PI * 0.25
## El Túmulo de ceniza: el dolmen (al fondo de la meseta de la Cresta) y su planta.
const BARROW_DOOR := Vector3(108.0, 0.0, -43.4)
const BARROW_HALF := 22.0
const BARROW_ENTRY := Vector3(16.0, 0.0, 16.0)
## Pebeteros: el 0 (antesala) arde siempre; los otros cuatro alzan la reja de la cripta.
const BARROW_BRAZIERS: Array[Vector3] = [Vector3(11.0, 0.0, 12.0), Vector3(-13.0, 0.0, 1.5), Vector3(13.5, 0.0, 1.0), Vector3(15.0, 0.0, -11.0), Vector3(4.0, 0.0, -18.0)]
const BARROW_GATE := Vector3(-2.0, 0.0, -14.0)
const BARROW_CRYPT := Vector3(-12.0, 0.0, -14.0)
## Pebetero de la cripta, siempre encendido: el Soplo de ceniza del Centinela apaga la
## llama y aquí se recupera.
const BARROW_CRYPT_FLAME := Vector3(-5.5, 0.0, -19.5)
## El Molino hundido: la puerta (la del molino, de cara a la poza) y su planta.
const MILL_DOOR := Vector3(35.9, 0.0, -79.7)
const MILL_HALF := 22.0
const MILL_ENTRY := Vector3(16.0, 0.0, 16.0)
## Ruedas de compuerta (MillPlay.turn): a en la entrada, b al suroeste, c junto a la alberca.
const MILL_WHEELS := {&"a": Vector3(4.6, 0.0, 4.6), &"b": Vector3(-4.6, 0.0, 4.6), &"c": Vector3(7.2, 0.0, -6.6)}
## Esquina del muro que separa la alcoba de la esquirla de la sala de la muela.
const MILL_SPLIT := Vector3(-7.0, 0.0, -8.0)
const MILL_HALL := Vector3(-12.0, 0.0, -15.0)
const DAWN_DOOR := Vector3(92.8, 0.0, 60.2)
const DAWN_HALF := 12.0
const DAWN_RADIUS := 8.5
const DAWN_ENTRY := Vector3(5.6, 0.0, 5.6)
const DAWN_MIRROR := Vector3(-4.2, 0.0, -4.2)

## Fogatas de viaje: id → [lugar, posición, nombre, piso del templo (0 si no)].
## La de la aldea es el altar de portales (también lleva a la Plaza).
const WAYPOINTS := {
	&"village": [FOREST, Vector3(86.4, 0.0, 70.4), "Aldea de Rama", 0],
	&"withered": [FOREST, Vector3(28.0, 0.0, 37.5), "Bosque marchito", 0],
	&"fig_glade": [FOREST, Vector3(-53.5, 0.0, 46.5), "Claro de la higuera", 0],
	&"waterfall": [FOREST, Vector3(49.5, 0.0, -71.5), "Cascada gris", 0],
	&"hollow": [FOREST, Vector3(-6.0, 0.0, 62.0), "Hondonada húmeda", 0],
	&"ridge": [FOREST, Vector3(80.0, 0.0, -22.0), "Cresta de ceniza", 0],
	&"marsh": [FOREST, Vector3(-28.0, 0.0, -14.0), "Ciénaga de raíces", 0],
	&"cave": [CAVE, Vector3(11.0, 0.0, 11.5), "Cueva de raíces", 0],
	&"temple": [TEMPLE, Vector3(13.0, 0.0, 22.0), "Templo del Bosque", 1],
}
const VILLAGE_WAYPOINT := &"village"
## Distancia a la que una fogata se descubre (y se enciende) sola.
const DISCOVER_RADIUS := 7.0

## Las tres higueras sagradas (historia secundaria): una por misión. v0.52.0: la primera
## en su claro, la segunda en la Hondonada húmeda y la tercera en la Ciénaga de raíces.
const FIGS: Array[Vector3] = [Vector3(-67.0, 0.0, 34.5), Vector3(-20.0, 0.0, 70.0), Vector3(-40.0, 0.0, -28.0)]
## Radio de color que devuelve cada higuera al restaurarse (color parcial).
const FIG_REACH := 16.0
## Semillas de la primera higuera: una en el bosque, una en la cascada y otra en la cueva.
## Como esquirlas y cofres: id → [lugar, piso, posición].
const SEEDS := {
	&"seed_withered": [FOREST, 0, Vector3(34.5, 0.0, 16.0)],
	&"seed_waterfall": [FOREST, 0, Vector3(51.0, 0.0, -82.0)],
	&"seed_cave": [CAVE, 0, Vector3(-14.5, 0.0, -4.0)],
}
## Focos de Penumbra que rodean la tercera higuera («limpiar la corrupción»).
const CORRUPTION: Array[Vector3] = [Vector3(-45.5, 0.0, -24.0), Vector3(-36.0, 0.0, -34.5), Vector3(-45.0, 0.0, -33.5)]
## Guarida de la Raíz Apagada (subjefe del bosque, v0.51.0): brota junto a la tercera
## higuera cuando se han quemado los tres focos (misión «Savia corrupta»). Despierta al
## acercarse a menos de ROOT_WAKE.
## Delante de la higuera (detrás, la copa la tapaba desde la cámara).
const ROOT_LAIR := Vector3(-42.0, 0.0, -20.5)
const ROOT_WAKE := 10.0
## Nido de alimañas junto a la segunda higuera («ahuyentar alimañas»).
const VERMIN_NEST := Vector3(-20.0, 0.0, 75.0)
const VERMIN_COUNT := 6

## Puzzle de la cascada: compuertas que desvían el agua (SluicePuzzle).
## v1.0: el agua tiene un recorrido entero: la cascada cae en la poza, de la poza sale un
## arroyo al río (FALL_STREAM) y, del arroyo, el caz del molino toma el agua (SLUICE_SOURCE),
## pasa por las tres compuertas y mueve la rueda; de allí sigue el canal viejo a la alberca.
## En el orden en que las cruza el caz (del arroyo, al este, a la rueda, al oeste).
const SLUICE_GATES: Array[Vector3] = [Vector3(46.6, 0.0, -79.0), Vector3(44.0, 0.0, -76.0), Vector3(38.5, 0.0, -73.5)]
const WATERFALL := Vector3(40.0, 0.0, -86.0)
const POOL := Vector3(40.0, 0.0, -81.0)
const POOL_RADIUS := 3.6
## Pie de la cortina (se abre al resolver el puzzle: la poza baja y se llega a la gruta).
const FALL_HOLLOW := Vector3(40.0, 0.0, -85.0)
## Toma del caz en el arroyo y rueda del molino (al oeste, contra la pared de su casa).
const SLUICE_SOURCE := Vector3(47.6, 0.0, -81.3)
const SLUICE_WHEEL := Vector3(34.0, 0.0, -76.0)
## Casa del molino: centro y tamaño (x, z). La rueda queda contra su pared sur.
const MILL_HOUSE := Vector3(33.0, 0.0, -79.3)
const MILL_SIZE := Vector2(4.0, 3.6)
## Arroyo de la poza al río: su cauce (ancho FALL_STREAM_WIDTH) se vadea.
const FALL_STREAM: Array[Vector2] = [Vector2(43.0, -81.2), Vector2(46.0, -81.6), Vector2(49.5, -81.5), Vector2(53.0, -80.9), Vector2(56.5, -80.5), Vector2(60.0, -80.3)]
const FALL_STREAM_WIDTH := 1.9

## v0.73.0, «El sello de raíces» (r1_seal): las tres llamas de los guardianes que hay que
## encender antes de que el templo se abra. id → [lugar, piso, posición, dónde].
const GUARDIAN_FLAMES := {
	&"flame_falls": [GROTTO, 0, GROTTO_SHRINE + Vector3(0.6, 0.0, 0.6), "Gruta de la cascada"],
	&"flame_ridge": [FOREST, 0, Vector3(93.0, 0.0, -37.0), "Cresta de ceniza"],
	&"flame_cave": [CAVE, 0, Vector3(-14.5, 0.0, 4.5), "Galería de la cueva"],
}
## Lo que dice cada llama al encenderse: un guardián lumenari que dejó su voz en ella.
## Juntas cuentan por qué cerraron el templo y sólo insinúan la revelación (docs/STORY.md §5):
## v1.0 quitó «la mitad del día» y «un mundo sin noche», que la contaban ya en la región 1.
const FLAME_ECHOES := {
	&"flame_falls": ["Soy Ondra, del agua. Cerramos el templo con agua, ceniza y raíz, y guardamos dentro la luz del bosque.", "Que nadie suba a su corazón con prisa: lo que se guarda con prisa se pierde igual de deprisa."],
	&"flame_ridge": ["Soy Cendal, de la ceniza. La ceniza recuerda lo que el fuego olvida.", "No encerramos a un monstruo, caminante. Encerramos algo que no quisimos entender."],
	&"flame_cave": ["Soy Raíz Vieja, de la tierra. Si me oyes, la savia ha vuelto a correr: gracias.", "Quisimos un bosque sin sombra… y la sombra aprendió a esperar. Perdónanos."],
}

## Pie de la cortina en el exterior (v1.0): la franja bajo el agua, delante de la boca de
## la gruta (GROTTO). Detrás, roca: no hay hueco. El cofre del canal, la llama de Ondra y
## la esquirla están dentro.
const FALL_GROTTO := Rect2(35.8, -86.0, 8.4, 1.2)

## Recinto de rocas con espinas en la entrada (zona de habilidad: se cruza rodando).
const THORN_POCKET := Vector3(47.0, 0.0, 10.0)
## v0.91.0: lugares de referencia de los parajes que no tenían ninguno, junto al camino.
## El Gran Seco (Bosque marchito): un árbol muerto enorme que florece al final del capítulo.
const GREAT_DEADWOOD := Vector3(20.0, 0.0, 22.0)
## El Hito de ceniza (Cresta de ceniza): tres piedras altas con una losa encima.
const ASH_CAIRN := Vector3(96.0, 0.0, -31.0)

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
## v0.59.0, las Raíces hondas (piso 1 de la cueva, bajo la sima de la cámara honda;
## SapSpots.sd_sink): la raíz para subir (sala A), la sala de las raíces (B, sala de reto
## CaveDepths) y el corazón de raíz (C), con su destello escondido detrás.
const CAVE_FLOORS := 2
const CAVE_DEPTHS_UP := Vector3(14.0, 0.0, 14.0)
const CAVE_DEPTHS_A := Rect2(0.0, 0.0, 20.0, 20.0)
const CAVE_DEPTHS_B := Rect2(-20.0, -20.0, 20.0, 40.0)
const CAVE_DEPTHS_C := Rect2(0.0, -20.0, 20.0, 20.0)
const ROOT_HEART := Vector3(11.0, 0.0, -11.0)
const ROOT_HEART_SECRET := &"r1_root_heart"
const ROOT_HEART_SPOT := Vector3(17.5, 0.0, -17.5)

# --- Templo del Bosque (interior, un piso por carga) ---------------------------------

## v0.55.0: cada piso es una mazmorra de 3 × 3 salas (TempleLayout). Llegada en la sala
## (2, 2), escalera en la (0, 0). Los muros interiores son bajos: la cámara mira desde +X+Z.
const TEMPLE_HALF := TempleLayout.HALF
const TEMPLE_ARRIVAL := Vector3(21.0, 0.0, 21.0)
const TEMPLE_STAIRS := Vector3(-21.0, 0.0, -21.0)
## Piso 1 · antorchas en orden (TorchPuzzle), en la sala central (1, 1).
const TORCHES: Array[Vector3] = [Vector3(-5.0, 0, -1.0), Vector3(-1.0, 0, -5.0), Vector3(3.0, 0, -1.0), Vector3(-1.0, 0, 3.0)]
## v0.86.0: el mural ya no está junto a las antorchas: es un friso de la sala de los
## guardianes (1, 2), en su muro oeste, entre las demás tallas de la sala.
const MURAL := Vector3(-7.4, 0.0, 23.4)
## Piso 2 · bloques de presión (BlockPuzzle) en la sala (1, 2): centro de la rejilla y celda.
const BLOCK_ORIGIN := Vector3(0.0, 0.0, 18.0)
const BLOCK_CELL := 2.0
## Sala del Rey Limo (piso 2, sala (0, 1)): aparece aquí al entrar.
const KING_HALL := Vector3(-16.0, 0.0, 0.0)
## Piso 3 · espejos de luz (BeamPuzzle) en la sala central: centro de la rejilla y celda.
const BEAM_ORIGIN := Vector3(0.0, 0.0, 0.0)
const BEAM_CELL := 2.6
## Sala del corazón (piso 3, sala (0, 0)): el Ciervo de Ceniza aparece aquí; el cristal está
## en el altar.
const HEART_ROOM := Vector3(-15.0, 0.0, -15.0)
## v0.57.0, puzzles encadenados: manivela del tragaluz (piso 3, mirador), sumidero (piso 2,
## tesoro) y la poza que vacía (piso 1, sala del mapa, justo debajo).
const SKYLIGHT_CRANK := Vector3(14.5, 0.0, -22.5)
const DRAIN := Vector3(13.0, 0.0, -14.0)
const SAP_POOL := Vector3(13.0, 0.0, -14.0)
const ALTAR := Vector3(-22.0, 0.0, -22.0)

# --- Esquirlas (12) -------------------------------------------------------------------

## id → [lugar, piso, posición, nombre]. Visibles, tras puzzles, en la cueva y en zonas
## de habilidad (espinas que se cruzan rodando).
const SHARDS := {
	&"shard_village": [FOREST, 0, Vector3(-95.0, 0.0, -64.0), "Balcón del oeste"],
	&"shard_stumps": [FOREST, 0, Vector3(15.0, 0.0, 41.0), "Corro de tocones"],
	&"shard_thorns": [FOREST, 0, Vector3(48.0, 0.0, 9.0), "Entre espinas"],
	&"shard_pool": [FOREST, 0, Vector3(19.5, 0.0, -94.0), "Sobre la cascada"],
	&"shard_fall": [MILL, 0, Vector3(-16.0, 0.0, -4.8), "Alcoba del Molino hundido"],
	&"shard_fig": [FOREST, 0, Vector3(65.5, 0.0, 29.0), "Recodo del río"],
	&"shard_ledge": [BARROW, 0, Vector3(-18.6, 0.0, 17.2), "Nicho del Túmulo de ceniza"],
	&"shard_alcove": [FOREST, 0, Vector3(102.6, 0.0, -38.2), "Pebetero de la Cresta"],
	&"shard_deep": [CAVE, 1, Vector3(15.5, 0.0, -14.5), "Fondo de las Raíces hondas"],
	&"shard_torches": [TEMPLE, 1, Vector3(15.4, 0.0, -3.0), "Lecho de la galería"],
	&"shard_blocks": [TEMPLE, 2, Vector3(-4.6, 1.2, -6.0), "Reflejo de la antesala"],
	&"shard_light": [TEMPLE, 3, Vector3(-25.0, 0.0, 18.6), "Alcoba de los reflejos"],
}
## Se ven (y quedan marcadas en el mapa) al pasar a menos de esto.
const SHARD_REVEAL := 6.0
const SHARD_GEMS := 5

# --- Cofres -------------------------------------------------------------------------------

enum Chest { COMMON, RARE, EPIC, LEGENDARY }
const CHEST_NAMES: Array[String] = ["Cofre común", "Cofre raro", "Cofre épico", "Cofre legendario"]
const CHEST_COLORS: Array[Color] = [Color(0.62, 0.38, 0.2), Color(0.32, 0.6, 1.0), Color(0.72, 0.4, 1.0), Color(1.0, 0.7, 0.2)]

## id → [lugar, piso, posición, tipo, condición]. Condición: &"" = siempre está;
## si no, sólo aparece cuando se cumple (puzzle, higuera, jefe, todas las esquirlas).
const CHESTS := {
	&"c_withered_1": [FOREST, 0, Vector3(-1.0, 0.0, 33.0), Chest.COMMON, &""],
	&"c_withered_2": [FOREST, 0, Vector3(37.5, 0.0, 45.5), Chest.COMMON, &""],
	&"c_scarp": [FOREST, 0, Vector3(-14.6, 0.0, -48.0), Chest.COMMON, &""],
	&"c_waterfall": [FOREST, 0, Vector3(53.0, 0.0, -78.0), Chest.COMMON, &""],
	&"c_cave": [CAVE, 0, Vector3(2.0, 0.0, 15.0), Chest.COMMON, &""],
	&"c_temple": [TEMPLE, 1, Vector3(-21.0, 0.0, 21.0), Chest.COMMON, &""],
	&"r_fig_1": [FOREST, 0, FIGS[0] + Vector3(2.6, 0, 2.6), Chest.RARE, &"fig_0"],
	&"r_fig_2": [FOREST, 0, FIGS[1] + Vector3(2.6, 0, 2.6), Chest.RARE, &"fig_1"],
	&"r_fig_3": [FOREST, 0, FIGS[2] + Vector3(2.6, 0, 2.6), Chest.RARE, &"fig_2"],
	&"r_thorns": [FOREST, 0, Vector3(47.5, 0.0, 11.5), Chest.RARE, &""],
	&"r_alcove": [CAVE, 0, Vector3(17.0, 0.0, -1.5), Chest.RARE, &""],
	&"e_fall": [GROTTO, 0, Vector3(3.6, 0.0, -6.2), Chest.EPIC, &"sluice"],
	&"e_ledge": [CAVE, 0, Vector3(-15.5, 0.0, 11.0), Chest.EPIC, &""],
	# v1.2: el fondo de la galería, donde estuvo la esquirla que se mudó al Túmulo.
	&"r_sima": [CAVE, 0, Vector3(-15.5, 0.0, -15.0), Chest.RARE, &""],
	&"e_torches": [TEMPLE, 1, Vector3(-22.0, 0.0, -4.0), Chest.EPIC, &"torches"],
	&"e_king": [TEMPLE, 2, Vector3(-22.0, 0.0, -5.0), Chest.EPIC, &"king"],
	&"l_stag": [TEMPLE, 3, Vector3(-12.0, 0.0, -23.0), Chest.LEGENDARY, &"stag"],
	# v0.55.0, el templo como mazmorra: cofres de llaves, mapa, brújula y llave grande
	# (TempleLayout.CHEST_ITEMS: dan el objeto, no botín) y algo de botín por las salas.
	# Condición "ch_<reto>": aparece al ganar esa sala de reto.
	&"t_key1a": [TEMPLE, 1, Vector3(0.0, 0.0, 22.0), Chest.COMMON, &"ch_t1_guard"],
	&"t_key1b": [TEMPLE, 1, Vector3(4.0, 0.0, -22.0), Chest.COMMON, &""],
	&"t_map": [TEMPLE, 1, Vector3(21.0, 0.0, -21.0), Chest.COMMON, &"ch_t1_map"],
	&"t_compass": [TEMPLE, 1, Vector3(-4.0, 0.0, -22.0), Chest.COMMON, &""],
	&"t_key2a": [TEMPLE, 2, Vector3(22.0, 0.0, 0.0), Chest.COMMON, &"ch_t2_jars"],
	&"t_key2b": [TEMPLE, 2, Vector3(21.0, 0.0, -21.0), Chest.COMMON, &""],
	&"c_temple2": [TEMPLE, 2, Vector3(-21.0, 0.0, 21.0), Chest.COMMON, &""],
	&"r_temple2": [TEMPLE, 2, Vector3(0.0, 0.0, -22.0), Chest.RARE, &"ch_t2_roots"],
	&"t_key3a": [TEMPLE, 3, Vector3(0.0, 0.0, 22.0), Chest.COMMON, &"ch_t3_trial"],
	&"t_bigkey": [TEMPLE, 3, Vector3(-25.3, 0.0, 5.5), Chest.COMMON, &""],
	&"c_temple3": [TEMPLE, 3, Vector3(-14.0, 0.0, 24.0), Chest.COMMON, &""],
	&"r_temple3": [TEMPLE, 3, Vector3(21.0, 0.0, -21.0), Chest.RARE, &""],
	# v0.56.0, detrás de los pasos del Cántaro de savia (hay que volver con él).
	&"r_columns": [TEMPLE, 1, Vector3(-21.0, 0.0, 13.0), Chest.RARE, &""],
	&"r_nest": [TEMPLE, 3, Vector3(4.0, 0.0, -23.0), Chest.RARE, &""],
	# v0.57.0: la poza de savia del piso 1 (se vacía desde el sumidero del piso 2) y el reto
	# de la guardia.
	&"e_pool": [TEMPLE, 1, Vector3(13.0, 0.0, -14.0), Chest.EPIC, &"drain"],
	&"r_guard": [TEMPLE, 3, Vector3(22.0, 0.0, 4.0), Chest.RARE, &"ch_t3_guard"],
	# v1.1, la savia del templo: en el lecho de dos estanques, que sólo se pisa en seco.
	&"r_tank1": [TEMPLE, 1, Vector3(19.2, 0.0, -3.0), Chest.RARE, &""],
	&"r_tank2": [TEMPLE, 2, Vector3(-4.6, 0.0, 7.4), Chest.RARE, &""],
	# v0.51.0: las esquirlas dan su anillo en Épica (las Legendarias de la región 1 sólo
	# salen del jefe final y del gran secreto).
	&"l_shards": [FOREST, 0, Vector3(89.4, 0.0, 61.2), Chest.EPIC, &"mirror_8"],
	&"l_dawn": [DAWN, 0, Vector3(1.6, 0.0, -4.6), Chest.LEGENDARY, &"mirror_whole"],
	# El gran secreto: sólo aparece al examinar el destello escondido al fondo de la grieta.
	&"l_secret": [CAVE, 0, Vector3(2.0, 0.0, -16.0), Chest.LEGENDARY, &"cave_secret"],
	# v0.54.0, fuera del camino (escondidos: el mapa no los marca hasta pasar cerca).
	&"r_west_bank": [FOREST, 0, Vector3(50.0, 0.0, 95.0), Chest.RARE, &""],
	&"r_marsh_pocket": [FOREST, 0, Vector3(-80.0, 0.0, -50.0), Chest.RARE, &""],
	&"e_alpha_den": [FOREST, 0, Vector3(108.0, 0.0, -66.0), Chest.EPIC, &""],
	# v0.59.0, tras los pasos del cántaro fuera del templo (SapSpots): se ven desde fuera.
	&"r_river_bend": [FOREST, 0, Vector3(67.0, 0.0, 31.0), Chest.RARE, &""],
	&"e_marsh_seal": [FOREST, 0, Vector3(-28.0, 0.0, -42.0), Chest.EPIC, &""],
	&"r_crest_ledge": [FOREST, 0, Vector3(105.5, 0.0, -12.5), Chest.RARE, &""],
	# v1.0: en la Peña del Alba, junto al manantial (se llega por el árbol caído, sd_falls).
	&"e_falls_top": [FOREST, 0, Vector3(42.6, 0.0, -95.8), Chest.EPIC, &""],
	# v1.0, rincones en alto y escondidos: el mirador de lo alto de la cascada (se sube por el
	# sendero del molinero) y el valle escondido del escarpe norte (se entra por una grieta).
	&"r_millers_view": [FOREST, 0, Vector3(19.6, 0.0, -96.4), Chest.RARE, &""],
	&"r_hidden_vale": [FOREST, 0, Vector3(-37.0, 0.0, -95.0), Chest.RARE, &""],
	# v0.60.0 (SideQuests): la alberca vieja (tras la reja que sube el agua del canal), un
	# cofre por mirador de Sefi (aparece al llegar: condición "look_<zona>") y el de la
	# Prueba de la Penumbra (reto "f_dusk").
	&"e_canal": [FOREST, 0, Vector3(-30.0, 0.0, -73.0), Chest.EPIC, &""],
	&"c_look_withered": [FOREST, 0, Vector3(3.6, 0.0, 21.6), Chest.COMMON, &"look_withered"],
	&"c_look_waterfall": [FOREST, 0, Vector3(37.6, 0.0, -62.4), Chest.COMMON, &"look_waterfall"],
	&"c_look_fig_glade": [FOREST, 0, Vector3(-54.4, 0.0, 29.6), Chest.COMMON, &"look_fig_glade"],
	&"c_look_hollow": [FOREST, 0, Vector3(-6.4, 0.0, 83.6), Chest.COMMON, &"look_hollow"],
	&"c_look_ridge": [FOREST, 0, Vector3(77.6, 0.0, -31.4), Chest.COMMON, &"look_ridge"],
	&"c_look_marsh": [FOREST, 0, Vector3(-48.4, 0.0, -12.4), Chest.COMMON, &"look_marsh"],
	&"e_dusk": [FOREST, 0, Vector3(-86.0, 0.0, 79.0), Chest.EPIC, &"ch_f_dusk"],
	# v1.2 · Molino hundido: el islote de la alberca y la sala de la muela.
	&"r_mill_pond": [MILL, 0, Vector3(13.0, 0.0, -13.0), Chest.RARE, &""],
	&"e_mill": [MILL, 0, Vector3(-17.5, 0.0, -18.5), Chest.EPIC, &"mill_done"],
	# v1.2 · Túmulo de ceniza: la sala de los dos fuegos y la cripta del Centinela.
	&"c_barrow": [BARROW, 0, Vector3(19.0, 0.0, -19.5), Chest.COMMON, &""],
	&"e_barrow": [BARROW, 0, Vector3(-18.5, 0.0, -19.0), Chest.EPIC, &"barrow_done"],
	# v1.2 · Santuarios de reto (Shrines): un cofre raro junto a cada altar, al superarlo.
	&"r_shrine_time": [FOREST, 0, Vector3(24.6, 0.0, -26.0), Chest.RARE, &"shrine_time"],
	&"r_shrine_poise": [FOREST, 0, Vector3(-23.4, 0.0, 16.0), Chest.RARE, &"shrine_poise"],
	&"r_shrine_path": [FOREST, 0, Vector3(86.6, 0.0, -74.0), Chest.RARE, &"shrine_path"],
	# Las Raíces hondas: el reto de la sala de las raíces y el corazón de raíz.
	&"r_depths": [CAVE, 1, Vector3(-14.0, 0.0, -14.0), Chest.RARE, &"ch_c_depths"],
	&"e_root_heart": [CAVE, 1, Vector3(15.0, 0.0, -6.0), Chest.EPIC, &""],
}
const HIDDEN_CHESTS: Array[StringName] = [&"r_west_bank", &"r_marsh_pocket", &"e_alpha_den"]
## Pieza única fija de algunos cofres: id → [pieza, calidad] (sólo sale de ahí;
## tools/items/make_armor.gd).
const UNIQUE_ITEMS := {
	&"l_stag": [&"stag_pendant", WeaponQuality.Grade.LEGENDARY],
	&"l_shards": [&"shard_ring", WeaponQuality.Grade.EPIC],
	&"l_dawn": [&"dawn_mirror", WeaponQuality.Grade.LEGENDARY],
	&"l_secret": [&"eternal_seed", WeaponQuality.Grade.LEGENDARY],
}
## Destello del gran secreto (GemRewards.SECRETS): al examinarlo aparece el cofre.
const CAVE_SECRET := &"r1_cave_hollow"
## Destellos del bosque (v0.54.0, GemRewards.SECRETS): fuera de los caminos, sin marca;
## un corro de piedras o setas alrededor los delata de cerca.
const FOREST_SECRETS := {
	&"r1_alpha_den": Vector3(112.0, 0.0, -60.0),
	&"r1_hollow_stump": Vector3(-46.0, 0.0, 86.0),
	&"r1_old_fire": Vector3(-14.0, 0.0, -80.0),
}
## Setas de luz de «Luz para la Hondonada» (v0.54.0): sólo están mientras se buscan.
const GLOWCAPS := {
	&"glow_0": Vector3(-28.0, 0.0, 57.0),
	&"glow_1": Vector3(-1.0, 0.0, 80.0),
	&"glow_2": Vector3(-38.0, 0.0, 76.0),
	&"glow_3": Vector3(-14.0, 0.0, 88.0),
	&"glow_4": Vector3(7.0, 0.0, 63.0),
}

# --- Enemigos -----------------------------------------------------------------------------

## Campamentos fijos por lugar (y piso). Vuelven al descansar en una fogata.
## Sólo los cuatro tipos base del bosque (decisión del prompt 4). Con "leader", el primer
## miembro es el jefe de grupo de ese nombre (v0.54.0: EnemyData.as_leader).
const LEADER_WOLF := "Lobo alfa"
const LEADER_BEETLE := "Escarabajo coloso"
const LEADER_SHROOM := "Champiñón anciano"
const LEADER_WRAITH := "Espectro mayor"
const CAMPS := {
	"forest": [
		{"at": Vector3(-36.0, 0, -19.5), "members": [&"wolf", &"wolf", &"wraith"]},
		{"at": Vector3(34.5, 0, 20.0), "members": [&"shroom", &"shroom"]},
		{"at": Vector3(10.5, 0, 45.5), "members": [&"beetle"]},
		{"at": Vector3(41.0, 0, 29.5), "members": [&"wraith", &"shroom"]},
		{"at": Vector3(-52.0, 0, 54.0), "members": [&"wolf", &"wolf"]},
		{"at": Vector3(-69.0, 0, 24.5), "members": [&"shroom", &"beetle"]},
		{"at": Vector3(48.0, 0, -79.0), "members": [&"beetle", &"wolf"]},
		# v1.0: 8 m al norte. En (31, −80) caía dentro de la casa del molino (fase F).
		{"at": Vector3(31.0, 0, -72.0), "members": [&"wraith", &"wraith", &"shroom"], "leader": LEADER_WRAITH},
		{"at": Vector3(-70.0, 0, -74.0), "members": [&"beetle", &"shroom", &"wolf"]},
		{"at": Vector3(-100.0, 0, -26.0), "members": [&"wolf", &"wraith", &"shroom"], "leader": LEADER_WOLF},
		# v0.52.0: las subzonas nuevas.
		{"at": Vector3(-10.0, 0, 67.0), "members": [&"shroom", &"shroom", &"shroom"], "leader": LEADER_SHROOM},
		{"at": Vector3(-29.0, 0, 80.0), "members": [&"shroom", &"beetle"]},
		{"at": Vector3(86.0, 0, -27.0), "members": [&"wolf", &"wolf", &"wolf"], "leader": LEADER_WOLF},
		{"at": Vector3(97.0, 0, -44.0), "members": [&"wolf", &"beetle", &"wraith"]},
		{"at": Vector3(-52.0, 0, -38.0), "members": [&"wraith", &"wraith", &"beetle"], "leader": LEADER_WRAITH},
		# v0.54.0: el camino del tronco, el camino del oeste, el del este y el vado del norte.
		# v0.60.0: los del final (Ciénaga, caminos del templo, Cresta y vado del norte) mezclan
		# más tipos, y dos más llevan jefe de grupo (el ritmo pide seguir en el nivel 8 al
		# salir del bosque).
		{"at": Vector3(34.0, 0, 83.0), "members": [&"wolf", &"wolf", &"shroom"], "leader": LEADER_WOLF},
		{"at": Vector3(-95.0, 0, -50.0), "members": [&"wraith", &"beetle", &"wolf"], "leader": LEADER_WRAITH},
		{"at": Vector3(100.0, 0, 24.0), "members": [&"beetle", &"wraith"]},
		{"at": Vector3(70.0, 0, -55.0), "members": [&"beetle", &"shroom", &"wolf"], "leader": LEADER_BEETLE},
	],
	"cave": [
		{"at": Vector3(5.0, 0, 6.0), "members": [&"wraith", &"wraith"]},
		{"at": Vector3(12.0, 0, -1.0), "members": [&"beetle", &"shroom"]},
		{"at": Vector3(-14.0, 0, 9.0), "members": [&"shroom", &"shroom"]},
		{"at": Vector3(9.0, 0, -15.0), "members": [&"wolf", &"wolf", &"wolf"], "leader": LEADER_WOLF},
	],
	# v1.2 · Túmulo de ceniza: la galería de las espinas y la sala de los dos fuegos.
	"barrow": [
		{"at": Vector3(17.0, 0, -2.5), "members": [&"wraith", &"wraith"]},
		{"at": Vector3(10.0, 0, -17.5), "members": [&"shroom", &"beetle", &"wraith"]},
	],
	# v1.2 · Molino hundido: la cámara suroeste y la de la alberca.
	"mill": [
		{"at": Vector3(-12.0, 0, 12.5), "members": [&"beetle", &"shroom", &"shroom"]},
		{"at": Vector3(5.5, 0, -17.0), "members": [&"wraith", &"wraith", &"wolf"]},
	],
	# v0.59.0: los guardianes del corazón de raíz (Raíces hondas).
	"cave_1": [
		{"at": Vector3(6.0, 0, -13.0), "members": [&"wraith", &"wraith", &"beetle"], "leader": LEADER_WRAITH},
	],
	"temple_1": [
		# v1.1: apartados del estanque de la Galería y de la sima de las Columnas.
		{"at": Vector3(15.0, 0, 4.5), "members": [&"wraith", &"wolf"]},
		{"at": Vector3(-12.0, 0, 15.0), "members": [&"shroom", &"shroom"]},
	],
	"temple_2": [
		{"at": Vector3(0.0, 0, 0.0), "members": [&"beetle", &"shroom"]},
		{"at": Vector3(-18.0, 0, 16.0), "members": [&"wraith", &"wraith"], "leader": LEADER_WRAITH},
	],
	"temple_3": [
		{"at": Vector3(0.0, 0, -18.0), "members": [&"wolf", &"wolf", &"wolf"], "leader": LEADER_WOLF},
		# v1.1: fuera de la rejilla de espejos.
		{"at": Vector3(-13.0, 0, 23.0), "members": [&"beetle", &"shroom"]},
	],
}
## Franja de niveles de cada lugar (EnemyScaling): lleva al héroe al nivel ~10–12.
const LEVELS := {
	"forest": Vector2i(2, 9),
	"cave": Vector2i(5, 10),
	"temple": Vector2i(7, 12),
	# v0.59.0: las Raíces hondas son de después del templo.
	"cave_1": Vector2i(9, 12),
	# v0.82.0: el Draco semanal, por encima del tope del bosque (luego lo sube el nivel de mundo).
	"lair": Vector2i(13, 14),
	"grotto": Vector2i(2, 9),
	"mill": Vector2i(5, 9),
	"barrow": Vector2i(7, 10),
	# La torre pone el nivel de cada piso (TideTower.level_of).
	"tide": Vector2i(8, 80),
}


## Franja de niveles de un lugar y piso (la del piso si la tiene; si no, la del lugar).
static func levels_for(place: String, floor_: int) -> Vector2i:
	return LEVELS.get(camp_key(place, floor_), LEVELS.get(place, Vector2i.ZERO))


static func is_location(place: String) -> bool:
	return place in LOCATIONS


static func is_interior(place: String) -> bool:
	return place in INTERIORS


## Clave de campamentos y niveles del lugar (el templo, por piso).
static func camp_key(place: String, floor_: int) -> String:
	if place == TEMPLE:
		return "temple_%d" % floor_
	return "%s_%d" % [place, floor_] if floor_ > 0 else place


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
		if entry[0] == place and (place == FOREST or int(entry[1]) == floor_):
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
