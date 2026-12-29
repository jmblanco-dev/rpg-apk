class_name RegionCompletion
extends RefCounted
## Cuánto llevas de la región 1 (v0.76.0): lo usan el Diario del bosque (Códice) y la
## pantalla de «Capítulo 1 completado». Sólo lee datos: [nombre, icono, tienes, total].
## El porcentaje es la media de cada apartado (cada uno pesa lo mismo, así diez cofres no
## tapan tres higueras).

const ICONS := {
	"Misiones": &"scroll", "Higueras": &"leaf", "Llamas de guardián": &"flame",
	"Fogatas": &"campfire", "Atajos": &"key", "Esquirlas": &"gem", "Cofres": &"chest",
	"Secretos": &"star", "Miradores": &"compass", "Retos": &"sword", "Mapa": &"map",
}
## v0.80.1: el apartado del mapa explorado (MapFog) se cuenta en % (de 100).
const MAP := "Mapa"


## v0.77.0: metas del Diario. [porcentaje, logro (GemRewards), nombre, premio en texto].
## Se recogen en el Diario (Códice) en cuanto se llega.
const MILESTONES := [
	[50, &"r1_diary_50", "Medio bosque", "600 de oro y una pieza épica"],
	[75, &"r1_diary_75", "El bosque te conoce", "1 000 de oro y los cofres escondidos, en el mapa"],
	[100, &"r1_diary_100", "Corazón del bosque", "1 500 de oro, una pieza legendaria y el título «Corazón del bosque»"],
]
const MILESTONE_GOLD := {&"r1_diary_50": 600, &"r1_diary_75": 1000, &"r1_diary_100": 1500}


## El porcentaje del Diario ahora mismo, para quien no tiene la lista a mano (el objetivo
## de pantalla, Lumo en las Dunas). `state`: el de la región si se está en ella.
static func percent_now(story: StoryProgress, progression: CharacterProgression, state: RegionState = null) -> int:
	if story == null:
		return 0
	return percent(entries(story, state if state else RegionState.new(story), progression))


## El objetivo de pantalla del Bosque con el capítulo acabado y sin misión que seguir
## (v1.0): el Diario con su cifra y la meta que viene, en vez de «Explora el bosque».
## En dos líneas (el recuadro del objetivo es estrecho): la cifra arriba y el premio debajo.
static func objective_text(percent_done: int, pending_claims: int) -> String:
	if pending_claims > 0:
		return "Diario del Bosque: %d %%\npremio por recoger" % percent_done
	for milestone: Array in MILESTONES:
		if percent_done < int(milestone[0]):
			return "Diario del Bosque: %d %%\npremio al %d %%" % [percent_done, milestone[0]]
	return "Diario del Bosque: completo"


## Metas alcanzadas con `percent` y aún sin recoger.
static func claimable(progression: CharacterProgression, percent_done: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for milestone: Array in MILESTONES:
		if percent_done >= int(milestone[0]) and not GemRewards.has_claimed(progression, milestone[1]):
			ids.append(milestone[1])
	return ids


## Recoge una meta: la marca como cobrada y devuelve su botín (aún sin dar: lo da quien
## llama con `progression.collect_loot`). null si no se puede.
static func claim(progression: CharacterProgression, story: StoryProgress, id: StringName, rng: RandomNumberGenerator = null) -> LootRoll.Drop:
	if not MILESTONE_GOLD.has(id) or GemRewards.has_claimed(progression, id):
		return null
	GemRewards.claim(progression, id)
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var drop := LootRoll.Drop.new()
	drop.gold = int(MILESTONE_GOLD[id])
	var grade := -1
	match id:
		&"r1_diary_50":
			grade = WeaponQuality.Grade.EPIC
		&"r1_diary_100":
			grade = WeaponQuality.Grade.LEGENDARY
		&"r1_diary_75":
			# Los cofres escondidos del bosque quedan marcados en el mapa.
			for chest_id: StringName in RegionOne.HIDDEN_CHESTS:
				story.set_flag("r1_hseen_%s" % chest_id, true)
	if grade >= 0:
		var pool := LootRoll.all_gear_ids()
		var item := GearItem.create(pool[rng.randi_range(0, pool.size() - 1)], grade, "", progression.profile.level)
		if item:
			drop.gear.append(item)
	return drop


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
	list.append([MAP, MapFog.explored_percent(story), 100])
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
		"Mapa": "Quedan rincones con niebla en el mapa del bosque o de la cueva (también su piso hondo).",
	}
	var hints: PackedStringArray = []
	for entry: Array in list:
		if int(entry[2]) < int(entry[3]) and HINTS.has(entry[0]):
			hints.append(HINTS[entry[0]])
	return hints
