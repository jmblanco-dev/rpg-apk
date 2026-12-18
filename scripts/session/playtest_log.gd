class_name PlaytestLog
extends Node
## Registro de partida para afinar la región 1 con datos reales (v0.50.4). Se guarda
## SÓLO en el móvil, junto a la partida (playtest.json en la carpeta de la ranura): no
## se envía a ningún sitio. Desde Ajustes → «Registro de partida» se ve el resumen y se
## copia al portapapeles para pasárselo a quien ajusta el juego.
##
## Qué apunta (todo con el tiempo de juego, que no cuenta las pausas ni los menús):
##  - Rendimiento por lugar: FPS medio y mínimo, segundos por debajo de 30 y tirones
##    (fotogramas de más de 40 ms) con lo que pasaba justo antes (PerfMonitor.mark).
##  - Misiones: cuándo empiezan y acaban, y cuántas veces mueres mientras tanto.
##  - Nivel e hitos: en qué momento y dónde.
##  - Muertes: dónde, a qué nivel y qué te golpeó por última vez.
##  - Fallos de puzzle (antorchas, bloques) con `PlaytestLog.note()`.
## main.gd lo crea en cada carga de escena; los datos siguen en el archivo.
##
## Coste: un muestreo por segundo y un guardado cada SAVE_EVERY s de juego.

const FILE := "playtest.json"
const FORMAT := 1
const HITCH_MS := 40.0
const LOW_FPS := 30
const SAVE_EVERY := 30.0
## Tras cargar un lugar, unos segundos de compilación de shaders y aparición de
## enemigos: no cuentan para los FPS ni los tirones (sí para el tiempo de juego).
const WARMUP := 3.0
## Para que el archivo no crezca sin fin.
const MAX_DEATHS := 60
const MAX_EVENTS := 120

## El registro de la escena actual (para `note()` desde cualquier sistema).
static var current: PlaytestLog

var data: Dictionary = {}
var _zone := ""
var _story: StoryProgress
var _progression: CharacterProgression
var _last_hit := ""
var _second := 0.0
var _since_save := 0.0
var _last_tick := 0
var _warmup := WARMUP


## Ruta del archivo de la partida actual.
static func path() -> String:
	return GameSession.slot_directory(GameSession.slot).path_join(FILE)


static func load_data() -> Dictionary:
	if not FileAccess.file_exists(path()):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path()))
	return parsed if parsed is Dictionary and int(parsed.get("format", 0)) == FORMAT else {}


static func clear() -> void:
	if FileAccess.file_exists(path()):
		DirAccess.remove_absolute(path())


## Apunta algo suelto (un fallo de puzzle…). No hace nada fuera de una partida.
static func note(kind: String, detail: String = "") -> void:
	if current:
		current._event(kind, detail)


## `zone`: nombre legible del lugar (main.gd _zone_label).
func setup(player: Player, zone: String) -> void:
	name = "PlaytestLog"
	current = self
	_zone = zone
	_progression = player.progression
	_story = _progression.story
	data = load_data()
	restart()
	data["loads"] = int(data.get("loads", 0)) + 1
	_story.quest_started.connect(_on_quest_started)
	_story.quest_completed.connect(_on_quest_completed)
	_story.milestone_reached.connect(_on_milestone)
	_progression.leveled_up.connect(_on_leveled_up)
	player.died.connect(_on_died.bind(player))
	player.health.damaged.connect(_on_damaged.bind(player))
	# Las misiones que ya estaban en curso al instalar el registro también cuentan.
	for quest in _story.active_quests():
		_on_quest_started(quest)
	_mark_finished_elsewhere()
	_last_tick = Time.get_ticks_usec()


## v0.76.1: las misiones que se acabaron sin el registro escuchando (p. ej. «La forja de
## Bram», que se entrega al cambiar de escena) salían como «sin acabar» para siempre.
func _mark_finished_elsewhere() -> void:
	var quests: Dictionary = data["quests"]
	for key: Variant in quests:
		var entry: Dictionary = quests[key]
		if not entry.has("done_t") and _story.is_done(StringName(str(key))):
			entry["done_t"] = -1.0


## Rellena lo que falte (registro nuevo o vaciado desde Ajustes) y la cabecera.
func restart() -> void:
	if data.is_empty():
		data = {"format": FORMAT, "created": Time.get_datetime_string_from_system(false, true).left(16), "play_s": 0.0,
			"zones": {}, "quests": {}, "levels": [], "milestones": [], "deaths": [], "events": [], "loads": 0}
	data["device"] = "%s · %s" % [OS.get_model_name(), OS.get_name()]
	# v0.61.0: con qué dibuja (Vulkan o OpenGL de reserva) y la tarjeta gráfica.
	data["renderer"] = "%s · %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()]
	data["screen"] = "%d×%d" % [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y]
	data["version"] = UpdateChecker.current_version()
	data["quality"] = ["baja", "media", "alta"][GameSettings.quality]
	_zone_entry()


func _exit_tree() -> void:
	if current == self:
		current = null
	if _write_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_write_task)
		_write_task = -1
	save()


func save() -> void:
	if data.is_empty():
		return
	_write(path(), JSON.stringify(data))


## v0.76.0: el guardado periódico escribe en un hilo de trabajo (antes, un tirón cada
## SAVE_EVERY s en el móvil). El texto se prepara aquí; el hilo sólo escribe el archivo.
var _write_task := -1


func save_in_background() -> void:
	if data.is_empty():
		return
	if _write_task >= 0:
		if not WorkerThreadPool.is_task_completed(_write_task):
			return
		WorkerThreadPool.wait_for_task_completion(_write_task)
	var text := JSON.stringify(data)
	var target := path()
	_write_task = WorkerThreadPool.add_task(func() -> void: _write(target, text), false, "Registro")


static func _write(target: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file:
		file.store_string(text)


func play_seconds() -> float:
	return float(data.get("play_s", 0.0))


## Al volver de una pausa (menú, Ajustes) el primer fotograma no es un tirón.
func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_last_tick = Time.get_ticks_usec()


func _process(delta: float) -> void:
	# Tiempo real entre fotogramas (el delta del juego lo frena el hitstop).
	var now := Time.get_ticks_usec()
	var ms := (now - _last_tick) / 1000.0
	_last_tick = now
	if data.is_empty():
		return
	# Tiempo real, acotado (el hitstop no lo frena y un tirón no suma de más).
	data["play_s"] = play_seconds() + minf(ms / 1000.0, 0.25)
	if _warmup > 0.0:
		_warmup -= delta
		return
	var zone := _zone_entry()
	if ms > HITCH_MS and ms < 2000.0:
		zone["hitches"] = int(zone["hitches"]) + 1
		var cause := String(PerfMonitor.recent_mark(int(ms)))
		var causes: Dictionary = zone["causes"]
		causes[cause] = int(causes.get(cause, 0)) + 1
	_second += delta
	if _second >= 1.0:
		var fps := Engine.get_frames_per_second()
		zone["s"] = int(zone["s"]) + 1
		zone["fps_sum"] = int(zone["fps_sum"]) + fps
		zone["fps_min"] = mini(int(zone["fps_min"]), fps)
		if fps < LOW_FPS:
			zone["low_s"] = int(zone["low_s"]) + 1
		_second = 0.0
	_since_save += delta
	if _since_save >= SAVE_EVERY:
		_since_save = 0.0
		save_in_background()


func _zone_entry() -> Dictionary:
	var zones: Dictionary = data["zones"]
	if not zones.has(_zone):
		zones[_zone] = {"s": 0, "fps_sum": 0, "fps_min": 999, "low_s": 0, "hitches": 0, "causes": {}}
	return zones[_zone]


func _stamp() -> Dictionary:
	return {"t": snappedf(play_seconds(), 0.1), "lv": _progression.profile.level, "zone": _zone}


func _event(kind: String, detail: String) -> void:
	var entry := _stamp()
	entry["kind"] = kind
	entry["detail"] = detail
	_push(data["events"], entry, MAX_EVENTS)


static func _push(list: Array, entry: Dictionary, limit: int) -> void:
	list.append(entry)
	while list.size() > limit:
		list.pop_front()


func _on_quest_started(quest: QuestData) -> void:
	var quests: Dictionary = data["quests"]
	var key := String(quest.id)
	if quests.has(key):
		return
	var entry := _stamp()
	entry["title"] = quest.title
	entry["deaths"] = 0
	quests[key] = entry


func _on_quest_completed(quest: QuestData) -> void:
	var quests: Dictionary = data["quests"]
	var key := String(quest.id)
	if not quests.has(key):
		_on_quest_started(quest)
	var entry: Dictionary = quests[key]
	if entry.has("done_t"):
		return
	entry["done_t"] = snappedf(play_seconds(), 0.1)
	entry["done_lv"] = _progression.profile.level
	save()


func _on_milestone(milestone: StringName, _features: Array[StringName]) -> void:
	var entry := _stamp()
	entry["id"] = String(milestone)
	_push(data["milestones"], entry, MAX_EVENTS)


func _on_leveled_up(_level: int, _rewards: LevelRewards) -> void:
	_push(data["levels"], _stamp(), 100)
	save()


## Lo que te golpeó: el enemigo más cercano al origen del golpe (o el entorno).
func _on_damaged(_amount: int, source: Vector3, _player: Player) -> void:
	var best := "entorno"
	var best_distance := 4.0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy and enemy.data:
			var distance := enemy.global_position.distance_to(source)
			if distance < best_distance:
				best_distance = distance
				best = enemy.data.display_name
	_last_hit = best


func _on_died(player: Player) -> void:
	var entry := _stamp()
	entry["at"] = [snappedf(player.global_position.x, 0.1), snappedf(player.global_position.z, 0.1)]
	entry["by"] = _last_hit if _last_hit != "" else "?"
	_push(data["deaths"], entry, MAX_DEATHS)
	for quest in _story.active_quests():
		var quests: Dictionary = data["quests"]
		if quests.has(String(quest.id)):
			quests[String(quest.id)]["deaths"] = int(quests[String(quest.id)]["deaths"]) + 1
	save()


# --- Resumen para copiar -----------------------------------------------------------------

## Texto corto y legible con todo lo apuntado (lo que se copia desde Ajustes).
static func summary(source: Dictionary) -> String:
	if source.is_empty():
		return "Aún no hay nada apuntado: juega un rato y vuelve aquí."
	var lines: Array[String] = []
	lines.append("REGISTRO DE PARTIDA · Brilloria v%s" % source.get("version", "?"))
	lines.append("Móvil: %s · pantalla %s · calidad %s" % [source.get("device", "?"), source.get("screen", "?"), source.get("quality", "?")])
	lines.append("Gráficos: %s" % source.get("renderer", "?"))
	lines.append("Desde %s · %s de juego · cargas de escena: %d" % [source.get("created", "?"), clock(float(source.get("play_s", 0.0))), int(source.get("loads", 0))])
	lines.append("")
	lines.append("RENDIMIENTO POR LUGAR")
	var zones: Dictionary = source.get("zones", {})
	for zone: String in zones:
		var z: Dictionary = zones[zone]
		var seconds := int(z.get("s", 0))
		if seconds <= 0:
			continue
		var causes: Dictionary = z.get("causes", {})
		var top: Array = causes.keys()
		top.sort_custom(func(a: Variant, b: Variant) -> bool: return int(causes[a]) > int(causes[b]))
		var cause_text: Array[String] = []
		for cause: Variant in top.slice(0, 3):
			cause_text.append("%s ×%d" % [cause, int(causes[cause])])
		lines.append("· %s — %s: media %d FPS, mínimo %d, %d %% bajo 30, %d tirones%s" % [zone, clock(seconds), int(z.get("fps_sum", 0)) / seconds, int(z.get("fps_min", 0)),
			roundi(100.0 * int(z.get("low_s", 0)) / seconds), int(z.get("hitches", 0)), (" (" + ", ".join(cause_text) + ")") if not cause_text.is_empty() else ""])
	lines.append("")
	lines.append("MISIONES (inicio → fin, duración, muertes)")
	var quests: Dictionary = source.get("quests", {})
	var ordered: Array = quests.keys()
	ordered.sort_custom(func(a: Variant, b: Variant) -> bool: return float(quests[a].get("t", 0.0)) < float(quests[b].get("t", 0.0)))
	for key: Variant in ordered:
		var q: Dictionary = quests[key]
		var start := float(q.get("t", 0.0))
		if float(q.get("done_t", 0.0)) < 0.0:
			lines.append("· %s: empezada en %s (nv %d), hecha (fin sin registrar), %d muertes" % [q.get("title", key), clock(start), int(q.get("lv", 0)), int(q.get("deaths", 0))])
		elif q.has("done_t"):
			lines.append("· %s: %s → %s (%s), nv %d→%d, %d muertes" % [q.get("title", key), clock(start), clock(float(q["done_t"])), clock(float(q["done_t"]) - start), int(q.get("lv", 0)), int(q.get("done_lv", 0)), int(q.get("deaths", 0))])
		else:
			lines.append("· %s: empezada en %s (nv %d), sin acabar, %d muertes" % [q.get("title", key), clock(start), int(q.get("lv", 0)), int(q.get("deaths", 0))])
	lines.append("")
	lines.append("NIVELES")
	var level_text: Array[String] = []
	for entry: Dictionary in source.get("levels", []):
		level_text.append("nv %d en %s" % [int(entry.get("lv", 0)), clock(float(entry.get("t", 0.0)))])
	lines.append(", ".join(level_text) if not level_text.is_empty() else "—")
	lines.append("")
	var deaths: Array = source.get("deaths", [])
	lines.append("MUERTES (%d)" % deaths.size())
	for entry: Dictionary in deaths:
		var at: Array = entry.get("at", [0, 0])
		lines.append("· %s, %s (%.0f, %.0f), nv %d, por %s" % [clock(float(entry.get("t", 0.0))), entry.get("zone", "?"), float(at[0]), float(at[1]), int(entry.get("lv", 0)), entry.get("by", "?")])
	var events: Array = source.get("events", [])
	if not events.is_empty():
		lines.append("")
		lines.append("OTROS")
		for entry: Dictionary in events:
			lines.append("· %s, %s: %s — %s" % [clock(float(entry.get("t", 0.0))), entry.get("zone", "?"), entry.get("kind", "?"), entry.get("detail", "")])
	var milestones: Array = source.get("milestones", [])
	if not milestones.is_empty():
		lines.append("")
		var hito_text: Array[String] = []
		for entry: Dictionary in milestones:
			hito_text.append("%s (%s, nv %d)" % [entry.get("id", "?"), clock(float(entry.get("t", 0.0))), int(entry.get("lv", 0))])
		lines.append("HITOS: " + ", ".join(hito_text))
	return "\n".join(lines)


## 3725 s → «1 h 02 min»; 95 s → «1 min 35 s».
static func clock(seconds: float) -> String:
	var total := int(seconds)
	if total >= 3600:
		return "%d h %02d min" % [total / 3600, (total % 3600) / 60]
	if total >= 60:
		return "%d min %02d s" % [total / 60, total % 60]
	return "%d s" % total
