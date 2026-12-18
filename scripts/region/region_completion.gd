class_name RegionCompletion
extends RefCounted
## Cuánto llevas de la región 1 (v0.76.0): lo usan el Diario del bosque (Códice) y la
## pantalla de «Capítulo 1 completado». Sólo lee datos: [nombre, icono, tienes, total].
## El porcentaje es la media de cada apartado (cada uno pesa lo mismo, así diez cofres no
## tapan tres higueras).

const ICONS := {
	"Misiones": &"scroll", "Higueras": &"leaf", "Llamas de guardián": &"flame",
	"Fogatas": &"campfire", "Atajos": &"key", "Esquirlas": &"gem", "Cofres": &"chest",
	"Secretos": &"star", "Miradores": &"compass", "Retos": &"sword",
}


static func entries(story: StoryProgress, state: RegionState, progression: CharacterProgression) -> Array:
	var list: Array = []
	var quests := quest_ids(story.catalog if story.catalog else QuestCatalog.get_default())
	list.append(["Misiones", quests.filter(func(id: StringName) -> bool: return story.is_done(id)).size(), quests.size()])
	list.append(["Higueras", state.figs_restored(), RegionOne.FIGS.size()])
	list.append(["Llamas de guardián", state.flames_lit(), RegionOne.GUARDIAN_FLAMES.size()])
	list.append(["Fogatas", state.discovered().size(), RegionOne.WAYPOINTS.size()])
	list.append(["Atajos", state.shortcuts_open(), ForestLayout.SHORTCUTS.size()])
	list.append(["Esquirlas", state.shard_count(), RegionOne.SHARDS.size()])
	var opened := 0
	for id: StringName in RegionOne.CHESTS:
		if state.is_chest_open(id):
			opened += 1
	list.append(["Cofres", opened, RegionOne.CHESTS.size()])
	var secrets := secret_ids()
	var found := 0
	if progression:
		found = secrets.filter(func(id: StringName) -> bool: return GemRewards.has_claimed(progression, id)).size()
	list.append(["Secretos", found, secrets.size()])
	list.append(["Miradores", state.lookouts_found(), SideQuests.LOOKOUTS.size()])
	var challenges := challenge_ids()
	list.append(["Retos", challenges.filter(func(id: StringName) -> bool: return state.challenge_done(id)).size(), challenges.size()])
	for entry: Array in list:
		entry.insert(1, ICONS.get(entry[0], &"star"))
	return list


## 0–100, la media de los apartados.
static func percent(list: Array) -> int:
	if list.is_empty():
		return 0
	var sum := 0.0
	for entry: Array in list:
		sum += clampf(float(entry[2]) / maxf(1.0, float(entry[3])), 0.0, 1.0)
	return floori(100.0 * sum / list.size())


## Misiones de la región 1 (las del bosque y las «r1_»), sin el prólogo.
static func quest_ids(catalog: QuestCatalog) -> Array[StringName]:
	var ids: Array[StringName] = []
	for quest in catalog.quests:
		var id := String(quest.id)
		if id.begins_with("r1_") or id.begins_with("forest_"):
			ids.append(quest.id)
	return ids


static func secret_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in RegionOne.FOREST_SECRETS:
		ids.append(id)
	ids.append(RegionOne.CAVE_SECRET)
	ids.append(RegionOne.ROOT_HEART_SECRET)
	return ids


static func challenge_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in TempleLayout.CHALLENGES:
		ids.append(id)
	ids.append(SideQuests.DUSK_CHALLENGE)
	ids.append(CaveDepths.CHALLENGE)
	return ids


## Lo que falta, para el Diario: una pista corta por apartado incompleto.
static func missing_hints(list: Array) -> PackedStringArray:
	const HINTS := {
		"Misiones": "Habla con Rama, Sefi y los vecinos: alguno tiene encargos.",
		"Fogatas": "Hay fogatas sin descubrir: recorre los caminos del mapa.",
		"Atajos": "Algunos atajos se abren desde el otro lado.",
		"Esquirlas": "Sefi sabe dónde brillan las esquirlas que faltan.",
		"Cofres": "Hay cofres escondidos que el mapa no marca hasta pasar cerca.",
		"Secretos": "Busca corros de setas o piedras fuera de los caminos.",
		"Miradores": "Los miradores de Sefi están en lo alto de cada zona.",
		"Retos": "Las salas de reto del templo, la cueva y la Prueba de la Penumbra.",
	}
	var hints: PackedStringArray = []
	for entry: Array in list:
		if int(entry[2]) < int(entry[3]) and HINTS.has(entry[0]):
			hints.append(HINTS[entry[0]])
	return hints
