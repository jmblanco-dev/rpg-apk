class_name StoryProgress
extends RefCounted
## Progreso de la historia del héroe, guardado en `profile.story`:
##   {"legacy": bool, "milestones": {id: true}, "active": {quest: {"step", "count"}},
##    "done": {quest: true}, "seen": {dialogo: true}, "flags": {clave: valor}}
## - `flags`: estado del mundo que deja la historia (dónde está el héroe, qué
##   hogueras ha encendido…).
## - `legacy`: partidas anteriores a la historia (todo abierto).
## - Los pasos de una misión se cumplen en orden; `notify()` recibe los sucesos
##   del juego (bajas, jefes, habilidades, conversaciones…).
## No da recompensas: avisa con `quest_completed` y CharacterProgression las entrega.

signal milestone_reached(milestone: StringName, features: Array[StringName])
signal quest_started(quest: QuestData)
signal quest_step_started(quest: QuestData, step: int)
signal quest_progressed(quest: QuestData)
signal quest_completed(quest: QuestData)
signal changed

## Última misión del prólogo: al terminarla se llega a la Plaza.
const PROLOGUE_END := &"prologue_portal"
const PROLOGUE_QUESTS: Array[StringName] = [&"prologue_arrival", &"prologue_gel_guard", &"prologue_portal"]
## Cadena de prueba de la arena (v0.39.0), sustituida por el prólogo.
const OLD_ARENA_QUESTS: Array[String] = ["arena_awakening", "arena_slime_king"]
## Lugares (la escena de juego se construye según `location()`). La región 1 añade
## la cueva y el templo (RegionOne). El santuario era el capítulo 1 anterior.
const CLEARING := "clearing"
const PLAZA := "plaza"
const FOREST := "forest"
const SANCTUARY := "sanctuary"
## Misiones del capítulo 1 anterior (Bosque Esmeralda), rehecho en el prompt 4.
const OLD_FOREST_QUESTS: Array[String] = ["forest_bonfires", "forest_pip", "forest_sefi", "forest_dance", "forest_sanctuary", "forest_bloom"]
## Misiones de la historia del capítulo 1 nuevo (sin la de Sefi, que es exploración).
const REGION_ONE_STORY: Array[String] = ["forest_call", "r1_figs_call", "r1_seeds", "r1_vermin", "r1_corruption", "r1_clues", "r1_seal", "r1_temple", "r1_heart"]

var profile: CharacterProfile
var catalog: QuestCatalog


func _init(character: CharacterProfile, quests: QuestCatalog = null) -> void:
	profile = character
	catalog = quests if quests else QuestCatalog.get_default()
	for key: String in ["milestones", "active", "done", "seen", "flags"]:
		if not profile.story.get(key) is Dictionary:
			profile.story[key] = {}
	_replace_arena_chain()
	_replace_old_forest()
	_retire_prologue_root()


## Quien acabó la cadena de prueba de la arena ya no repite el prólogo; quien la
## dejó a medias empieza el prólogo (los hitos alcanzados se conservan).
func _replace_arena_chain() -> void:
	if profile.story["done"].has("arena_slime_king"):
		for quest_id in PROLOGUE_QUESTS:
			profile.story["done"][String(quest_id)] = true
	for old in OLD_ARENA_QUESTS:
		profile.story["active"].erase(old)


## Capítulo 1 rehecho (prompt 4): quien lo había terminado lo da por terminado (con la
## historia de la región hecha); quien iba a medias empieza la región nueva. El nivel,
## el equipo y la cartera no se tocan.
func _replace_old_forest() -> void:
	var finished: bool = profile.story["done"].has("forest_bloom")
	var touched := finished
	for old in OLD_FOREST_QUESTS:
		touched = touched or profile.story["active"].has(old) or profile.story["done"].has(old)
		profile.story["active"].erase(old)
		profile.story["done"].erase(old)
	if not touched:
		return
	if finished:
		for quest_id in REGION_ONE_STORY:
			profile.story["active"].erase(quest_id)
			profile.story["done"][quest_id] = true
		RegionState.new(self).complete_story()
	if String(flag("location", PLAZA)) == SANCTUARY:
		profile.story["flags"]["location"] = FOREST


## v0.51.0: la Raíz Apagada deja el prólogo (ahora es el subjefe del bosque). Quien
## estaba a punto de enfrentarse a ella sigue con el portal (el Guardián ya cayó) y
## recibe lo que ella abría (atributos y talentos); quien ya la venció no pierde nada.
func _retire_prologue_root() -> void:
	var was_active: bool = profile.story["active"].has("prologue_root")
	profile.story["active"].erase("prologue_root")
	profile.story["done"].erase("prologue_root")
	if was_active:
		profile.story["milestones"]["prologue_boss"] = true


## Héroe nuevo que aún no ha salido del claro del portal.
func in_prologue() -> bool:
	return not is_legacy() and not is_done(PROLOGUE_END)


## Dónde está el héroe: el claro del portal en el prólogo; luego la Plaza o una región.
func location() -> String:
	if in_prologue():
		return CLEARING
	var place := String(flag("location", PLAZA))
	return place if place == PLAZA or RegionOne.is_location(place) or WorldRegions.is_location(place) else PLAZA


func set_location(place: String) -> void:
	set_flag("location", place)


func flag(key: String, default: Variant = null) -> Variant:
	return profile.story["flags"].get(key, default)


func set_flag(key: String, value: Variant) -> void:
	profile.story["flags"][key] = value
	changed.emit()


# --- Funciones e hitos ----------------------------------------------------------------

func is_legacy() -> bool:
	return bool(profile.story.get("legacy", false))


func has_milestone(milestone: StringName) -> bool:
	return is_legacy() or profile.story["milestones"].has(String(milestone))


func is_unlocked(feature: StringName) -> bool:
	if is_legacy():
		return true
	var milestone := StoryFeatures.milestone_for(feature)
	return milestone == &"" or profile.story["milestones"].has(String(milestone))


## Alcanza un hito. Devuelve las funciones que se acaban de abrir (vacío si ya estaba).
func reach(milestone: StringName) -> Array[StringName]:
	var opened: Array[StringName] = []
	if has_milestone(milestone):
		return opened
	profile.story["milestones"][String(milestone)] = true
	for feature: StringName in StoryFeatures.MILESTONES.get(milestone, []):
		opened.append(feature)
	milestone_reached.emit(milestone, opened)
	changed.emit()
	return opened


## Abre todo (partidas anteriores a la historia, pruebas).
func unlock_all() -> void:
	profile.story["legacy"] = true
	changed.emit()


# --- Diálogos vistos --------------------------------------------------------------------

func has_seen(dialogue_id: String) -> bool:
	return profile.story["seen"].has(dialogue_id)


func mark_seen(dialogue_id: String) -> void:
	profile.story["seen"][dialogue_id] = true


# --- Misiones -----------------------------------------------------------------------------

func is_done(quest_id: StringName) -> bool:
	return profile.story["done"].has(String(quest_id))


func is_active(quest_id: StringName) -> bool:
	return profile.story["active"].has(String(quest_id))


func can_start(quest: QuestData) -> bool:
	if quest == null or is_done(quest.id) or is_active(quest.id):
		return false
	for required: StringName in quest.prerequisites:
		if not is_done(required):
			return false
	return true


func start(quest_id: StringName) -> bool:
	var quest := catalog.find(quest_id)
	if not can_start(quest):
		return false
	profile.story["active"][String(quest.id)] = {"step": 0, "count": 0}
	quest_started.emit(quest)
	quest_step_started.emit(quest, 0)
	changed.emit()
	return true


## Empieza las misiones automáticas cuyos requisitos ya se cumplen.
func start_available() -> void:
	for quest in catalog.quests:
		if quest.auto_start and can_start(quest):
			start(quest.id)


func active_quests() -> Array[QuestData]:
	var result: Array[QuestData] = []
	for quest in catalog.quests:
		if is_active(quest.id):
			result.append(quest)
	return result


func done_quests() -> Array[QuestData]:
	var result: Array[QuestData] = []
	for quest in catalog.quests:
		if is_done(quest.id):
			result.append(quest)
	return result


## La que se sigue en el HUD: la que eligió el jugador («Seguir», una sola a la vez);
## si no eligió ninguna o ya acabó, la primera principal activa; si no, la primera activa.
func tracked() -> QuestData:
	var chosen := catalog.find(StringName(str(flag("tracked", ""))))
	if chosen and is_active(chosen.id):
		return chosen
	var active := active_quests()
	for quest in active:
		if quest.kind == QuestData.Kind.MAIN:
			return quest
	return active[0] if not active.is_empty() else null


## Elige la misión que se sigue (QuestLog → «Seguir»). Sólo una activa.
func set_tracked(quest_id: StringName) -> bool:
	if not is_active(quest_id):
		return false
	set_flag("tracked", String(quest_id))
	# El seguimiento del HUD escucha el progreso: así cambia al momento.
	quest_progressed.emit(catalog.find(quest_id))
	return true


func main_quests(active: bool) -> Array[QuestData]:
	return (active_quests() if active else done_quests()).filter(func(q: QuestData) -> bool: return q.kind == QuestData.Kind.MAIN)


func side_quests(active: bool) -> Array[QuestData]:
	return (active_quests() if active else done_quests()).filter(func(q: QuestData) -> bool: return q.kind != QuestData.Kind.MAIN)


func step_of(quest: QuestData) -> int:
	return int(profile.story["active"].get(String(quest.id), {}).get("step", 0))


func count_of(quest: QuestData) -> int:
	return int(profile.story["active"].get(String(quest.id), {}).get("count", 0))


func current_objective(quest: QuestData) -> QuestObjective:
	return quest.objective(step_of(quest)) if quest and is_active(quest.id) else null


## Texto de progreso del paso actual («2 / 5»; vacío si sólo hay que hacerlo una vez).
func progress_text(quest: QuestData) -> String:
	var objective := current_objective(quest)
	if objective == null or objective.count <= 1:
		return ""
	return "%d / %d" % [count_of(quest), objective.count]


## Un suceso del juego. Avanza los pasos que coincidan; devuelve si cambió algo.
func notify(type: QuestObjective.Type, target: StringName = &"", amount: int = 1) -> bool:
	var any := false
	for quest in active_quests():
		var objective := current_objective(quest)
		if objective == null or not objective.matches(type, target):
			continue
		any = true
		var state: Dictionary = profile.story["active"][String(quest.id)]
		state["count"] = int(state["count"]) + amount
		if int(state["count"]) < objective.count:
			quest_progressed.emit(quest)
			continue
		_advance(quest)
	if any:
		changed.emit()
	return any


## Vuelve a 0 la cuenta del paso actual (un reto que se rompe, como recibir daño).
func reset_count(quest_id: StringName) -> void:
	var state: Dictionary = profile.story["active"].get(String(quest_id), {})
	if state.is_empty() or int(state.get("count", 0)) == 0:
		return
	state["count"] = 0
	var quest := catalog.find(quest_id)
	if quest:
		quest_progressed.emit(quest)
	changed.emit()


func _advance(quest: QuestData) -> void:
	var state: Dictionary = profile.story["active"][String(quest.id)]
	var next := int(state["step"]) + 1
	if next < quest.objectives.size():
		state["step"] = next
		state["count"] = 0
		quest_progressed.emit(quest)
		quest_step_started.emit(quest, next)
		return
	profile.story["active"].erase(String(quest.id))
	profile.story["done"][String(quest.id)] = true
	quest_completed.emit(quest)
	for milestone in quest.milestones:
		reach(milestone)
	start_available()
