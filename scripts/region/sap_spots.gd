class_name SapSpots
extends RefCounted
## Pasos del Cántaro de savia fuera del templo (v0.59.0): semilleros del bosque y de la
## cueva que sólo se riegan al volver con el cántaro. Cada uno hace crecer una raíz que
## abre un sitio que se veía y no se alcanzaba. Son datos puros: los usan el ForestBuilder,
## el CaveBuilder, el SapJug, el mapa, el test del trazado y los tests.
##
## id del semillero (se guarda como r1_<id>, RegionState.grow_seed) → {
##   "name": nombre del sitio que abre,
##   "place", "floor": lugar y piso (la cueva tiene un piso 1, las Raíces hondas),
##   "bed": dónde está el semillero (del lado por el que se llega),
##   "gate": centro del paso, "yaw": giro del paso (su Z local cruza de un lado al otro),
##   "kind": como los pasos del templo (TempleDoor: &"stone", &"ledge", &"pit", &"grate"),
##     &"river" (un puente de raíces sobre el río) o &"shaft" (una raíz que baja por la sima
##     de la cámara honda hasta las Raíces hondas),
##   "inside": un punto del otro lado (lo que abre: el test del trazado lo mira),
##   "chest": el cofre que guarda (RegionOne.CHESTS; &"" = ninguno),
##   "by" (opcional): no tiene semillero; lo abre otra cosa (&"canal": SideQuests) }
##
## Los sitios cerrados del bosque los rodean raíces gigantes y acantilados de
## ForestLayout.ROOTS y CLIFFS (los marcados «v0.59.0»), con el paso como único hueco.

const SPOTS := {
	# Bosque.
	&"sd_bend": {"name": "Recodo del río", "place": RegionOne.FOREST, "floor": 0,
		"bed": Vector3(53.4, 0.0, 36.6), "gate": Vector3(57.9, 0.0, 36.0), "yaw": 1.72, "kind": &"river",
		"inside": Vector3(67.0, 0.0, 30.0), "chest": &"r_river_bend"},
	&"sd_marsh": {"name": "Cámara sellada de la Ciénaga", "place": RegionOne.FOREST, "floor": 0,
		"bed": Vector3(-28.0, 0.0, -33.2), "gate": Vector3(-28.0, 0.0, -36.6), "yaw": 0.0, "kind": &"stone",
		"inside": Vector3(-28.0, 0.0, -41.0), "chest": &"e_marsh_seal"},
	&"sd_crest": {"name": "Cornisa de la Cresta", "place": RegionOne.FOREST, "floor": 0,
		"bed": Vector3(107.0, 0.0, -2.9), "gate": Vector3(106.0, 0.0, -6.15), "yaw": 0.298, "kind": &"ledge",
		"inside": Vector3(105.0, 0.0, -12.0), "chest": &"r_crest_ledge"},
	# v1.0: lo alto de la cascada se sube andando (sendero del molinero); su semillero hace
	# crecer una raíz que tumba el árbol seco del borde sobre el barranco: el tronco es el
	# puente a la Peña del Alba, donde nace el agua (&"fell"; el semillero está arriba).
	&"sd_falls": {"name": "Peña del Alba", "place": RegionOne.FOREST, "floor": 0,
		"bed": Vector3(30.2, 2.4, -93.2), "gate": Vector3(34.2, 0.0, -94.6), "yaw": PI * 0.5, "kind": &"fell",
		"inside": Vector3(40.0, 0.0, -94.6), "chest": &"e_falls_top"},
	# v0.60.0: la reja de la alberca vieja no la abre una raíz sino el agua del canal del
	# molino («by»: la abre esa misión, SideQuests; no tiene semillero: «bed» es la última
	# compuerta, desde donde se llega).
	&"sd_canal": {"name": "Alberca vieja", "place": RegionOne.FOREST, "floor": 0,
		"bed": Vector3(-8.6, 0.0, -68.6), "gate": Vector3(-22.0, 0.0, -70.0), "yaw": PI * 0.5, "kind": &"grate",
		"inside": Vector3(-28.0, 0.0, -70.0), "chest": &"e_canal", "by": &"canal"},
	# Cueva: la sima de la cámara honda y las Raíces hondas (piso 1).
	&"sd_sink": {"name": "Raíces hondas", "place": RegionOne.CAVE, "floor": 0,
		"bed": Vector3(0.8, 0.0, -11.6), "gate": Vector3(-2.6, 0.0, -14.0), "yaw": 0.0, "kind": &"shaft",
		"inside": Vector3(-2.6, 0.0, -14.0), "chest": &""},
	&"sd_deep_pit": {"name": "Sala de las raíces", "place": RegionOne.CAVE, "floor": 1,
		"bed": Vector3(5.2, 0.0, 13.6), "gate": Vector3(0.0, 0.0, 10.0), "yaw": PI * 0.5, "kind": &"pit",
		"inside": Vector3(-8.0, 0.0, 10.0), "chest": &"r_depths"},
	# Dos pasos: el semillero está en la sala de las raíces, pero su raíz trepa por la pared
	# y levanta la reja de la entrada (como los semilleros entre pisos del templo).
	&"sd_deep_root": {"name": "Corazón de raíz", "place": RegionOne.CAVE, "floor": 1,
		"bed": Vector3(-3.2, 0.0, 3.6), "gate": Vector3(7.0, 0.0, 0.0), "yaw": 0.0, "kind": &"grate",
		"inside": Vector3(10.0, 0.0, -10.0), "chest": &"e_root_heart"},
}

## Ancho del hueco de un paso del bosque (más que las puertas del templo: los acantilados
## y raíces de sus lados son gruesos y redondos).
const OUTDOOR_GAP := 4.4
## Barrera de un paso del río mientras está cerrado: a lo largo del agua, en su centro
## (como el atajo del tronco), del largo del hueco seco del cruce.
const RIVER_BARRIER := 9.6
## Lado cerrado de un paso del bosque, de grosor (para ForestLayout.sap_blocked).
const GATE_DEPTH := 1.6


static func here(place: String, floor_: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in SPOTS:
		if SPOTS[id]["place"] == place and int(SPOTS[id]["floor"]) == floor_:
			ids.append(id)
	return ids


static func is_spot(id: StringName) -> bool:
	return SPOTS.has(id)


## ¿Tiene semillero (se riega con el cántaro)? Los de «by» los abre otra cosa.
static func has_bed(id: StringName) -> bool:
	return SPOTS.has(id) and not SPOTS[id].has("by")


## Ejes del paso en el plano: [a lo largo del hueco, a través (hacia el semillero o no)].
static func axes(id: StringName) -> Array[Vector2]:
	var yaw: float = SPOTS[id]["yaw"]
	var across := Vector2(sin(yaw), cos(yaw))
	return [Vector2(across.y, -across.x), across]


## La barrera de un paso del bosque mientras está cerrado: [a, b, grosor].
static func barrier(id: StringName) -> Array:
	var gate: Vector3 = SPOTS[id]["gate"]
	var center := Vector2(gate.x, gate.z)
	var along: Vector2 = axes(id)[0]
	if SPOTS[id]["kind"] == &"river":
		return [center - along * RIVER_BARRIER * 0.5, center + along * RIVER_BARRIER * 0.5, 1.2]
	return [center - along * OUTDOOR_GAP * 0.5, center + along * OUTDOOR_GAP * 0.5, GATE_DEPTH]


## Cruces del río que abren los pasos del cántaro (sin colisión de agua propia: la pone
## la barrera del paso mientras está cerrado).
static func river_crossings() -> Array:
	var list: Array = []
	for id: StringName in SPOTS:
		if SPOTS[id]["kind"] == &"river":
			var gate: Vector3 = SPOTS[id]["gate"]
			list.append(Vector2(gate.x, gate.z))
	return list
