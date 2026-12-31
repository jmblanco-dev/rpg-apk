class_name TideTower
extends RefCounted
## Reglas de la Torre de la Marea (v1.4, fase 1): qué hay en cada piso, a qué nivel y cómo
## se guarda la marca. Sin estado: lo usan TidePlay, la tarjeta de resultado y las pruebas.
##
## Bloques de cinco pisos: cuatro de oleadas y el quinto con un jefe. No tiene techo: tras
## el último jefe de la lista vuelven a empezar, cada vez con más nivel. La dificultad sale
## del piso y no del nivel del héroe.
##
## Los pisos salen de una semilla: con la misma, la misma torre. Desde la fase 2 la semilla
## es la semana (lunes a domingo, como el Draco: WeeklyBoss.week_of): todos suben la misma
## torre, con la misma regla y las mismas bendiciones a elegir. Cada semana tiene su marca
## y sus premios, uno por cada jefe vencido por primera vez esa semana (oro, gemas y
## materiales; nunca equipo).

const BLOCK := 5
## Jefes, en orden (el Centinela sale como jefe de grupo: es una bestia).
const BOSSES: Array[StringName] = [&"withered_root", &"slime_king", &"gel_guard", &"ash_stag", &"ash_sentinel"]
const BOSS_NAMES := {
	&"withered_root": "Raíz Apagada", &"slime_king": "Rey Limo", &"gel_guard": "Guardián de gel",
	&"ash_stag": "Ciervo de ceniza", &"ash_sentinel": "Centinela de ceniza",
}
## Comunes, por el piso en que empiezan a salir.
const POOL: Array = [[&"slime", 1], [&"spore", 1], [&"wolf", 1], [&"shroom", 3], [&"beetle", 4], [&"wraith", 6]]
const LEADERS := {&"wolf": "Lobo de la Marea", &"beetle": "Escarabajo de la Marea", &"shroom": "Champiñón de la Marea", &"wraith": "Espectro de la Marea"}
const BASE_LEVEL := 7
const LEVEL_PER_FLOOR := 0.6
const MAX_LEVEL := 80
## Marcas de la historia.
const BEST_FLOOR := "tide_best_floor"
const BEST_TIME := "tide_best_time"
const RUNS := "tide_runs"
const WEEK := "tide_week"
const WEEK_FLOOR := "tide_week_floor"
const WEEK_TIME := "tide_week_time"
## Jefes ya premiados esta semana (cuántos bloques).
const WEEK_CLAIMED := "tide_week_claimed"

## Reglas de la semana: id → [nombre, qué hace]. Rotan en este orden.
const RULE_ELITE := &"elite"
const RULE_COLD := &"cold"
const RULE_HIGH := &"high"
const RULE_SWIFT := &"swift"
const RULES := {
	RULE_ELITE: ["Marea brava", "Cada oleada trae un enemigo de élite"],
	RULE_COLD: ["Marea fría", "Recibes un 25 % más de daño"],
	RULE_HIGH: ["Marea alta", "Cada piso trae una oleada más"],
	RULE_SWIFT: ["Marea viva", "Los enemigos se mueven un 25 % más rápido"],
}
const COLD_DAMAGE := 0.25
const SWIFT_SPEED := 1.25

## Bendiciones: id → [nombre, qué da, [[estadística, valor], …]] (siempre en porcentaje).
## Se elige una de tres al vencer a cada jefe; duran la subida y se pueden repetir.
const BLESSINGS := {
	&"edge": ["Filo de la Marea", "+12 % de daño", [[Stat.PHYSICAL_DAMAGE, 0.12], [Stat.MAGIC_DAMAGE, 0.12]]],
	&"shell": ["Concha", "-10 % de daño recibido", [[Stat.DAMAGE_TAKEN, -0.1]]],
	&"vigor": ["Pleamar", "+15 % de vida máxima", [[Stat.MAX_HEALTH, 0.15]]],
	&"breeze": ["Brisa", "+8 % de velocidad al andar", [[Stat.MOVE_SPEED, 0.08]]],
	&"haste": ["Resaca", "+10 % de velocidad de ataque", [[Stat.ATTACK_SPEED, 0.1]]],
	&"breath": ["Aliento", "+30 % de resistencia recuperada", [[Stat.STAMINA_REGEN, 0.3]]],
	&"focus": ["Calma", "Habilidades un 10 % antes", [[Stat.COOLDOWN, -0.1]]],
}
const BLESSING_CHOICES := 3

## Premio de la semana por cada jefe vencido por primera vez esa semana, por bloque:
## [oro, gemas, material, cantidad]. Pasado el último, no hay más esa semana.
const REWARDS: Array = [
	[200, 5, &"slime_gel", 3], [300, 5, &"spore_dust", 3], [400, 5, &"iron_ore", 3],
	[500, 5, &"wild_fragment", 2], [600, 5, &"wild_fragment", 3],
]
## Fase 3: marcas de otros, pegadas por código, de esta semana: [{"name", "floors", "time"}].
const RIVALS := "tide_rivals"
const MAX_RIVALS := 20
const NAME_LENGTH := 14
const CODE_PREFIX := "MAREA"
## El código lleva una comprobación para que un error al copiarlo se note. No es un candado:
## sin servidor, quien quiera inventarse una marca puede.
const CODE_SALT := "torre-de-la-marea-1"
## Títulos por pisos superados en una subida (logro → pisos). Los textos, en GemRewards.
const TITLE_FLOORS := {&"tide_10": 10, &"tide_25": 25, &"tide_50": 50}
## Para capturas y pruebas: semana fija (-1 = la de verdad).
static var week_override := -1


static func is_boss_floor(floor_: int) -> bool:
	return floor_ > 0 and floor_ % BLOCK == 0


static func boss_of(floor_: int) -> StringName:
	return BOSSES[(floor_ / BLOCK - 1) % BOSSES.size()]


## Nivel de los enemigos del piso.
static func level_of(floor_: int) -> int:
	return clampi(BASE_LEVEL + ceili(floor_ * LEVEL_PER_FLOOR), 1, MAX_LEVEL)


# --- Semana -------------------------------------------------------------------------------

static func week(now: int = -1) -> int:
	if week_override >= 0:
		return week_override
	return WeeklyBoss.week_of(WeeklyBoss.local_now() if now < 0 else now)


static func rule_of(week_: int) -> StringName:
	return RULES.keys()[posmod(week_, RULES.size())]


static func rule_name(rule: StringName) -> String:
	return RULES[rule][0] if RULES.has(rule) else ""


static func rule_text(rule: StringName) -> String:
	return RULES[rule][1] if RULES.has(rule) else ""


## Tres bendiciones distintas para elegir tras el jefe de `floor_` (las mismas para todos
## esa semana).
static func blessing_options(floor_: int, seed_: int = 0) -> Array[StringName]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_, floor_, "bless"])
	var ids := BLESSINGS.keys()
	var options: Array[StringName] = []
	while options.size() < BLESSING_CHOICES:
		var id: StringName = ids[rng.randi_range(0, ids.size() - 1)]
		if not id in options:
			options.append(id)
	return options


static func blessing_name(id: StringName) -> String:
	return BLESSINGS[id][0]


static func blessing_text(id: StringName) -> String:
	return BLESSINGS[id][1]


## Modificadores de todas las bendiciones tomadas (para Player.add_buff).
static func blessing_modifiers(taken: Array) -> Array:
	var all: Array = []
	for id: StringName in taken:
		for pair: Array in BLESSINGS[id][2]:
			all.append(StatModifier.make(pair[0], pair[1], StatModifier.Op.PERCENT))
	return all


## «Filo de la Marea ×2, Concha».
static func describe_blessings(taken: Array) -> String:
	var counts := {}
	for id: StringName in taken:
		counts[id] = int(counts.get(id, 0)) + 1
	var parts: PackedStringArray = []
	for id: StringName in counts:
		parts.append(blessing_name(id) if counts[id] == 1 else "%s ×%d" % [blessing_name(id), counts[id]])
	return ", ".join(parts)


## Oleadas de un piso sin jefe: [[tipo, título de jefe de grupo o "", rasgo de élite o &""], …]
## por oleada. `rule`: la regla de la semana.
static func waves_of(floor_: int, seed_: int = 0, rule: StringName = &"") -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_, floor_])
	var kinds: Array[StringName] = []
	for entry: Array in POOL:
		if floor_ >= int(entry[1]):
			kinds.append(entry[0])
	var count := clampi(3 + (floor_ - 1) / BLOCK, 3, 6)
	var waves: Array = []
	for w in (3 if floor_ > 2 * BLOCK else 2) + int(rule == RULE_HIGH):
		var members: Array = []
		for k in count:
			members.append([kinds[rng.randi_range(0, kinds.size() - 1)], "", &""])
		waves.append(members)
	# El cuarto piso de cada bloque acaba con un jefe de grupo.
	if floor_ % BLOCK == BLOCK - 1:
		var last: Array = waves[waves.size() - 1]
		var options := LEADERS.keys().filter(func(kind: StringName) -> bool: return kind in kinds)
		var kind: StringName = options[rng.randi_range(0, options.size() - 1)]
		last[0] = [kind, LEADERS[kind], &""]
	# Marea brava: el segundo de cada oleada sale de élite (el primero puede ser el jefe de grupo).
	if rule == RULE_ELITE:
		var affixes := EliteAffix.AFFIXES.keys()
		for members: Array in waves:
			members[1][2] = affixes[rng.randi_range(0, affixes.size() - 1)]
	return waves


## ¿Es mejor (a_floor, a_time) que (b_floor, b_time)? Más pisos; a igualdad, menos tiempo.
static func better(a_floor: int, a_time: float, b_floor: int, b_time: float) -> bool:
	if a_floor != b_floor:
		return a_floor > b_floor
	return a_floor > 0 and a_time < b_time


static func best_floor(story: StoryProgress) -> int:
	return int(story.flag(BEST_FLOOR, 0))


static func best_time(story: StoryProgress) -> float:
	return float(story.flag(BEST_TIME, 0.0))


## Apunta una subida acabada. Devuelve si es la mejor marca.
static func record(story: StoryProgress, floors: int, seconds: float) -> bool:
	story.set_flag(RUNS, int(story.flag(RUNS, 0)) + 1)
	if not better(floors, seconds, best_floor(story), best_time(story)):
		return false
	story.set_flag(BEST_FLOOR, floors)
	story.set_flag(BEST_TIME, seconds)
	return true


## Pone al día las marcas de la semana: al cambiar de semana, la marca y los premios vuelven a cero.
static func sync_week(story: StoryProgress, now: int = -1) -> void:
	var current := week(now)
	if int(story.flag(WEEK, -1)) == current:
		return
	story.set_flag(WEEK, current)
	story.set_flag(WEEK_FLOOR, 0)
	story.set_flag(WEEK_TIME, 0.0)
	story.set_flag(WEEK_CLAIMED, 0)
	story.set_flag(RIVALS, [])


static func week_floor(story: StoryProgress, now: int = -1) -> int:
	return int(story.flag(WEEK_FLOOR, 0)) if int(story.flag(WEEK, -1)) == week(now) else 0


static func week_time(story: StoryProgress, now: int = -1) -> float:
	return float(story.flag(WEEK_TIME, 0.0)) if int(story.flag(WEEK, -1)) == week(now) else 0.0


## Apunta una subida en la marca de la semana. Devuelve si es la mejor de la semana.
static func record_week(story: StoryProgress, floors: int, seconds: float, now: int = -1) -> bool:
	sync_week(story, now)
	if not better(floors, seconds, week_floor(story, now), week_time(story, now)):
		return false
	story.set_flag(WEEK_FLOOR, floors)
	story.set_flag(WEEK_TIME, seconds)
	return true


## Da los premios de la semana que tocan con `floors` pisos superados (un jefe, un premio;
## cada uno una vez por semana). Devuelve {"gold", "gems", "materials": {id: n}} con lo dado.
static func claim(progression: CharacterProgression, story: StoryProgress, floors: int, now: int = -1) -> Dictionary:
	sync_week(story, now)
	var given := {"gold": 0, "gems": 0, "materials": {}}
	var claimed := int(story.flag(WEEK_CLAIMED, 0))
	var blocks := mini(floors / BLOCK, REWARDS.size())
	for block in range(claimed, blocks):
		var reward: Array = REWARDS[block]
		given["gold"] += int(reward[0])
		given["gems"] += int(reward[1])
		given["materials"][reward[2]] = int(given["materials"].get(reward[2], 0)) + int(reward[3])
	if blocks > claimed:
		story.set_flag(WEEK_CLAIMED, blocks)
		progression.wallet.add_gold(given["gold"])
		progression.wallet.add_gems(given["gems"])
		for id: StringName in given["materials"]:
			progression.wallet.add_material(id, given["materials"][id])
	return given


## «500 de oro · 10 gemas · 3 Gel de limo», o "" si no hay nada.
static func describe_reward(given: Dictionary) -> String:
	var parts: PackedStringArray = []
	if int(given.get("gold", 0)) > 0:
		parts.append("%d de oro" % given["gold"])
	if int(given.get("gems", 0)) > 0:
		parts.append("%d gemas" % given["gems"])
	var catalog := MaterialCatalog.get_default()
	for id: StringName in given.get("materials", {}):
		parts.append("%d %s" % [given["materials"][id], catalog.display_name(id)])
	return " · ".join(parts)


## Jefes que aún dan premio esta semana.
static func rewards_left(story: StoryProgress, now: int = -1) -> int:
	var claimed := int(story.flag(WEEK_CLAIMED, 0)) if int(story.flag(WEEK, -1)) == week(now) else 0
	return REWARDS.size() - claimed


# --- Compartir (fase 3) -------------------------------------------------------------------

## Código de una marca: «MAREA-<datos>-<comprobación>». Vacío si no hay marca.
static func make_code(hero: String, week_: int, floors: int, seconds: float) -> String:
	if floors <= 0:
		return ""
	var payload := "%d.%d.%d.%s" % [week_, floors, int(seconds), clean_name(hero)]
	var data := Marshalls.utf8_to_base64(payload).replace("+", "-").replace("/", "_").replace("=", "")
	return "%s-%s-%s" % [CODE_PREFIX, data, _check(payload)]


## Lee un código: {"name", "week", "floors", "time"}, o vacío si no vale.
static func read_code(text: String) -> Dictionary:
	var clean := text.strip_edges().replace(" ", "").replace("\n", "")
	if not clean.to_upper().begins_with(CODE_PREFIX + "-"):
		return {}
	var rest := clean.substr(CODE_PREFIX.length() + 1)
	var cut := rest.rfind("-")
	if cut <= 0:
		return {}
	var data := rest.substr(0, cut).replace("-", "+").replace("_", "/")
	while data.length() % 4 != 0:
		data += "="
	var payload := Marshalls.base64_to_utf8(data)
	if payload == "" or _check(payload) != rest.substr(cut + 1).to_lower():
		return {}
	var parts := payload.split(".", true, 3)
	if parts.size() != 4 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return {}
	var entry := {"name": clean_name(parts[3]), "week": int(parts[0]), "floors": int(parts[1]), "time": float(int(parts[2]))}
	if entry["floors"] <= 0 or entry["floors"] > 9999 or entry["time"] < 0.0:
		return {}
	return entry


static func clean_name(hero: String) -> String:
	var name := hero.strip_edges().replace("\n", " ").left(NAME_LENGTH)
	return name if name != "" else "Sin nombre"


static func _check(payload: String) -> String:
	return (payload + CODE_SALT).sha256_text().left(6)


## Mi código de esta semana («» si aún no hay marca).
static func my_code(story: StoryProgress, now: int = -1) -> String:
	return make_code(story.profile.display_name, week(now), week_floor(story, now), week_time(story, now))


static func rivals(story: StoryProgress, now: int = -1) -> Array:
	if int(story.flag(WEEK, -1)) != week(now):
		return []
	var list: Variant = story.flag(RIVALS, [])
	return list if list is Array else []


## Apunta la marca de un código pegado. Devuelve "" si entró, o por qué no.
static func add_rival(story: StoryProgress, text: String, now: int = -1) -> String:
	var entry := read_code(text)
	if entry.is_empty():
		return "Ese código no vale"
	if entry["week"] != week(now):
		return "Ese código es de otra semana"
	sync_week(story, now)
	var list := rivals(story, now).duplicate()
	for k in list.size():
		if str(list[k]["name"]) == entry["name"]:
			if not better(entry["floors"], entry["time"], int(list[k]["floors"]), float(list[k]["time"])):
				return "Ya tienes una marca mejor de %s" % entry["name"]
			list.remove_at(k)
			break
	if list.size() >= MAX_RIVALS:
		return "El tablón está lleno (%d marcas)" % MAX_RIVALS
	list.append({"name": entry["name"], "floors": entry["floors"], "time": entry["time"]})
	story.set_flag(RIVALS, list)
	return ""


## El tablón de la semana, del mejor al peor: [{"name", "floors", "time", "me"}].
static func board(story: StoryProgress, now: int = -1) -> Array:
	var rows: Array = []
	if week_floor(story, now) > 0:
		rows.append({"name": clean_name(story.profile.display_name), "floors": week_floor(story, now), "time": week_time(story, now), "me": true})
	for rival: Dictionary in rivals(story, now):
		rows.append({"name": str(rival["name"]), "floors": int(rival["floors"]), "time": float(rival["time"]), "me": false})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return better(a["floors"], a["time"], b["floors"], b["time"]))
	return rows


## Da los títulos que tocan con `floors` pisos superados. Devuelve los nuevos (texto).
static func claim_titles(progression: CharacterProgression, floors: int) -> Array[String]:
	var fresh: Array[String] = []
	for id: StringName in TITLE_FLOORS:
		if floors >= TITLE_FLOORS[id] and not GemRewards.has_claimed(progression, id):
			GemRewards.claim(progression, id)
			if GemRewards.has_claimed(progression, id):
				fresh.append(GemRewards.title_text(id, progression))
	return fresh


static func format_time(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


## «3 pisos · 2:41», o «sin marca».
static func describe(floors: int, seconds: float) -> String:
	if floors <= 0:
		return "sin marca"
	return "%d %s · %s" % [floors, "piso" if floors == 1 else "pisos", format_time(seconds)]


## ¿Está abierta? Al terminar el capítulo del Bosque.
static func unlocked(story: StoryProgress) -> bool:
	return WorldRegions.is_restored(story, WorldRegions.FOREST)
