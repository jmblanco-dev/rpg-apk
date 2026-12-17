class_name WorldRegions
extends RefCounted
## Las seis regiones de Brilloria (docs/STORY.md §2 y §6.2, fase D): datos fijos y
## reglas del viaje entre ellas. Sin nodos ni guardado propio: el estado sale de la
## historia (misiones e hitos), así que no hace falta migrar las partidas.
##
## Estados de una región:
##   - LOCKED: aún no se ha abierto (sus requisitos no tienen el cristal).
##   - OPEN: abierta; si ya está construida (`built`) se puede viajar.
##   - RESTORED: su cristal ha vuelto al Corazón.
## Orden semilibre (§6.2): el Bosque primero; con su cristal, Dunas y Picos a la vez;
## con esos dos, Tierras Ardientes e Islas; con los cinco, el Reino del Ocaso.
##
## Nivel de mundo: un punto por cristal recuperado (0 al empezar, 5 antes del Ocaso).
## Sube el nivel mínimo de los enemigos de todas las regiones (`with_floor`) y la
## probabilidad de piezas Épicas y Legendarias (LootRoll). Así el orden libre no rompe la
## dificultad y volver a una región antigua sigue mereciendo la pena.

enum State { LOCKED, OPEN, RESTORED }

const FOREST := &"forest"
const DUNES := &"dunes"
const PEAKS := &"peaks"
const EMBERS := &"embers"
const WINDS := &"winds"
const DUSK := &"dusk"
const ORDER: Array[StringName] = [FOREST, DUNES, PEAKS, EMBERS, WINDS, DUSK]

## Niveles de enemigo que suma cada cristal recuperado.
const WORLD_LEVEL_STEP := 12
const MAX_WORLD_LEVEL := 5

## id → datos. `map`: posición en el mapa del mundo (el Corazón en el centro, -1..1).
## `levels`: franja de niveles de sus enemigos sin nivel de mundo. `arrival`: lugar al
## que lleva su portal (StoryProgress.location()). `built`: ya se puede visitar.
## `preview`: sólo está construida la llegada (el capítulo sigue en otra versión).
const DATA := {
	FOREST: {
		"name": "Bosque Esmeralda", "crystal": "Cristal de Vida", "chapter": 1,
		"color": Color(0.45, 1.0, 0.5), "milestone": &"chapter1_done", "final_quest": &"r1_heart", "requires": [],
		"map": Vector2(-0.62, 0.38), "levels": Vector2i(2, 12), "arrival": "forest", "built": true,
		"blurb": "Las higueras dormían y la Abuela Rama se apagaba.",
	},
	DUNES: {
		"name": "Dunas Doradas", "crystal": "Cristal del Sol", "chapter": 2,
		"color": Color(1.0, 0.78, 0.3), "milestone": &"chapter2_done", "requires": [FOREST],
		"map": Vector2(0.62, 0.38), "levels": Vector2i(12, 22), "arrival": "dunes", "built": true,
		"preview": true,
		"blurb": "Un sol frío y una caravana atrapada en una tormenta gris.",
	},
	PEAKS: {
		"name": "Picos de Cristal", "crystal": "Cristal de Hielo", "chapter": 3,
		"color": Color(0.55, 0.88, 1.0), "milestone": &"chapter3_done", "requires": [FOREST],
		"map": Vector2(0.0, -0.74), "levels": Vector2i(12, 22), "arrival": "", "built": false,
		"blurb": "Lagos que ya no reflejan y un hielo turbio.",
	},
	EMBERS: {
		"name": "Tierras Ardientes", "crystal": "Cristal de Fuego", "chapter": 4,
		"color": Color(1.0, 0.42, 0.28), "milestone": &"chapter4_done", "requires": [DUNES, PEAKS],
		"map": Vector2(0.62, -0.38), "levels": Vector2i(24, 34), "arrival": "", "built": false,
		"blurb": "Volcanes apagados y forjas frías.",
	},
	WINDS: {
		"name": "Islas del Viento", "crystal": "Cristal del Viento", "chapter": 5,
		"color": Color(0.94, 0.96, 1.0), "milestone": &"chapter5_done", "requires": [DUNES, PEAKS],
		"map": Vector2(-0.62, -0.38), "levels": Vector2i(24, 34), "arrival": "", "built": false,
		"blurb": "Una calma total: las islas se hunden.",
	},
	DUSK: {
		"name": "Reino del Ocaso", "crystal": "Cristal del Equilibrio", "chapter": 6,
		"color": Color(0.72, 0.5, 1.0), "milestone": &"chapter6_done", "requires": [FOREST, DUNES, PEAKS, EMBERS, WINDS],
		"map": Vector2(0.0, 0.76), "levels": Vector2i(48, 60), "arrival": "", "built": false,
		"blurb": "Un crepúsculo detenido.",
	},
}

## Lugar de la Dunas Doradas (StoryProgress.location()).
const DUNES_LOCATION := "dunes"


static func display_name(id: StringName) -> String:
	return String(DATA[id]["name"]) if DATA.has(id) else String(id)


static func crystal_name(id: StringName) -> String:
	return String(DATA[id]["crystal"]) if DATA.has(id) else ""


static func color(id: StringName) -> Color:
	return DATA[id]["color"] if DATA.has(id) else Color.WHITE


static func map_point(id: StringName) -> Vector2:
	return DATA[id]["map"] if DATA.has(id) else Vector2.ZERO


static func blurb(id: StringName) -> String:
	return String(DATA[id].get("blurb", "")) if DATA.has(id) else ""


static func is_built(id: StringName) -> bool:
	return DATA.has(id) and bool(DATA[id]["built"])


static func is_preview(id: StringName) -> bool:
	return DATA.has(id) and bool(DATA[id].get("preview", false))


static func arrival(id: StringName) -> String:
	return String(DATA[id]["arrival"]) if DATA.has(id) else ""


static func requirements(id: StringName) -> Array:
	return DATA[id]["requires"] if DATA.has(id) else []


## Región a la que pertenece un lugar (&"" en la Plaza y el prólogo).
static func region_of(place: String) -> StringName:
	if RegionOne.is_location(place):
		return FOREST
	if place == DUNES_LOCATION:
		return DUNES
	return &""


## Lugares de las regiones nuevas (las de la región 1 los da RegionOne).
static func is_location(place: String) -> bool:
	return place == DUNES_LOCATION


# --- Estado (sale de la historia) -------------------------------------------------------

## Hitos alcanzados de verdad. Las partidas «legacy» los dan todos por abiertos
## (StoryProgress.has_milestone), pero no tienen cristales: no suben el nivel de mundo.
static func _reached(story: StoryProgress) -> Dictionary:
	if story == null:
		return {}
	return story.profile.story.get("milestones", {})


## El cristal de la región ha vuelto al Corazón: su hito o su misión final. (Las partidas
## «legacy» no guardan hitos al alcanzarlos, porque ya los tienen todos abiertos: para
## ellas cuenta la misión.)
static func is_restored(story: StoryProgress, id: StringName) -> bool:
	if story == null or not DATA.has(id):
		return false
	if _reached(story).has(String(DATA[id]["milestone"])):
		return true
	var final_quest: StringName = DATA[id].get("final_quest", &"")
	return final_quest != &"" and story.is_done(final_quest)


static func is_open(story: StoryProgress, id: StringName) -> bool:
	return state(story, id) != State.LOCKED


static func state(story: StoryProgress, id: StringName) -> State:
	if story == null or not DATA.has(id):
		return State.LOCKED
	if is_restored(story, id):
		return State.RESTORED
	if story.is_legacy():
		return State.OPEN
	if id == FOREST:
		# El Bosque se abre con su llamada (forest_call), al llegar a la Plaza.
		return State.OPEN if story.is_active(&"forest_call") or story.is_done(&"forest_call") else State.LOCKED
	for required: StringName in requirements(id):
		if not is_restored(story, required):
			return State.LOCKED
	return State.OPEN


## Se puede viajar ya: abierta y construida.
static func can_travel(story: StoryProgress, id: StringName) -> bool:
	return is_open(story, id) and is_built(id)


## Cristales recuperados (0–5; el del Ocaso cierra la campaña y no cuenta).
static func world_level(story: StoryProgress) -> int:
	var level := 0
	for id in ORDER:
		if is_restored(story, id):
			level += 1
	return mini(level, MAX_WORLD_LEVEL)


## Nivel mínimo de los enemigos que marca el nivel de mundo.
static func enemy_floor(level: int) -> int:
	return WORLD_LEVEL_STEP * clampi(level, 0, MAX_WORLD_LEVEL)


## La franja de niveles de una zona subida al mínimo del nivel de mundo. Sin franja
## (Plaza, pruebas) no se toca.
static func with_floor(levels: Vector2i, level: int) -> Vector2i:
	if levels == Vector2i.ZERO:
		return levels
	var floor_ := enemy_floor(level)
	return Vector2i(maxi(levels.x, floor_), maxi(levels.y, floor_))


## Franja de niveles de los enemigos de una región para este héroe (la del mapa).
static func levels(story: StoryProgress, id: StringName) -> Vector2i:
	if not DATA.has(id):
		return Vector2i.ZERO
	return with_floor(DATA[id]["levels"], world_level(story))


## Lo que falta para abrir una región (texto para el mapa).
static func lock_reason(story: StoryProgress, id: StringName) -> String:
	if id == FOREST:
		return "Se abre cuando el Corazón te llame."
	var missing: PackedStringArray = []
	for required: StringName in requirements(id):
		if not is_restored(story, required):
			missing.append(crystal_name(required))
	if missing.is_empty():
		return ""
	return "Necesita: %s." % ", ".join(missing)
