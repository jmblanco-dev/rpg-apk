class_name DragonLair
extends RefCounted
## El Draco semanal del Bosque en la región (v0.82.0), aparte de RegionDirector:
##   - «El latido bajo el templo» (r1_dragon): Lumo la propone en la aldea con la región
##     acabada; la boca de la Hondonada (en el bosque) se abre al empezarla.
##   - Dentro (RegionOne.LAIR): al cruzar LAIR_WAKE hacia el nido despierta Sylvaryn. Se
##     puede luchar siempre; el premio (WeeklyBoss) sólo una vez por semana. Al calmarlo el
##     musgo se enciende y Noctra habla.
##   - El mural lumenari (opcional): un eco que cuenta por qué hay que calmarlo.
## Los datos del jefe y del premio están en WeeklyBoss; el combate, en SylvarynAI.

const QUEST := &"r1_dragon"
const REGION := WorldRegions.FOREST
const MURAL_FLAG := "r1_dragon_mural"
## Paso de r1_dragon desde el que la boca está abierta (0 Rama, 1 Sefi, 2 llegar).
const OPEN_STEP := 2
## Lo que dice Noctra tras cada victoria de después de la primera (rota por semana).
const NOCTRA_AFTER: Array[String] = [
	"No le duele a él. Me duele a mí, a través de él.",
	"Cada semana empujo un poco más. Cada semana me devuelves a dormir.",
	"Él sueña conmigo. Yo sueño con salir.",
]

var director: RegionDirector
## Este viaje ya se calmó al Draco (no vuelve a despertar hasta volver a entrar).
var calmed_here := false
var dragon: Enemy


func _init(owner: RegionDirector) -> void:
	director = owner


## La boca se abre cuando Sefi la marca (el paso «llega a la Hondonada»), no antes.
static func is_open(story: StoryProgress) -> bool:
	if story.is_done(QUEST):
		return true
	return story.is_active(QUEST) and story.step_of(story.catalog.find(QUEST)) >= OPEN_STEP


# --- Bosque -----------------------------------------------------------------------------------

func setup_forest() -> void:
	var forest := director.arena as ForestBuilder
	if forest.lair_door == null:
		return
	forest.lair_door.interactable.interacted.connect(_on_door)
	if is_open(director.story):
		forest.open_lair(false)
	_tell_new_week()


## El día que vuelve el premio (ya calmado alguna vez), Lumo avisa una vez por semana.
func _tell_new_week() -> void:
	var story := director.story
	var info := WeeklyBoss.dragon(REGION)
	if WeeklyBoss.wins(story, REGION) <= 0 or not WeeklyBoss.reward_ready(director.player.progression, story, REGION):
		return
	var week := WeeklyBoss.week_of(WeeklyBoss.local_now())
	var key := "weekly_%s_told" % info["id"]
	if int(story.flag(key, -1)) == week:
		return
	story.set_flag(key, week)
	director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "¿Lo notas? El suelo late raro otra vez… %s vuelve a soñar con la Marea gris. La Hondonada nos espera." % info["name"]))


func _on_door(_who: Player) -> void:
	if not is_open(director.story):
		var line := "Raíces vivas, gruesas como troncos… Y detrás, algo respira. Ahora no se abren." if director.story.is_done(&"r1_heart") else "Raíces vivas, gruesas como troncos. Ni con el farol se apartan."
		director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, line))
		return
	director.state.set_arrival("")
	director.main.travel(RegionOne.LAIR)


## La misión: Lumo la propone en la aldea con el bosque ya en flor.
func poll_forest(at: Vector3) -> void:
	var story := director.story
	if story.is_done(&"r1_heart") and RegionOne.in_village(at) and story.can_start(story.catalog.find(QUEST)):
		story.start(QUEST)


func on_quest_started(quest: QuestData) -> void:
	if quest.id == QUEST:
		refresh_door()


## Tras cada paso de la misión: si Sefi ya la marcó, la boca se abre (con su animación).
func refresh_door() -> void:
	if director.place != RegionOne.FOREST:
		return
	var forest := director.arena as ForestBuilder
	if forest.lair_door and is_open(director.story) and not forest.lair_is_open():
		forest.open_lair(true)


# --- Hondonada --------------------------------------------------------------------------------

func setup_lair() -> void:
	var lair := director.arena as LairBuilder
	lair.exit_door.interactable.interacted.connect(func(_who: Player) -> void: director._go(RegionOne.FOREST, "door:lair"))
	lair.mural.interacted.connect(_on_mural)
	lair.set_calm(false, false)
	director.story.notify(QuestObjective.Type.REACH, &"dragon_lair")


func process_lair(_delta: float) -> void:
	if calmed_here or director.main.boss and is_instance_valid(director.main.boss):
		return
	var at := director.player.global_position
	if Vector2(at.x - RegionOne.LAIR_NEST.x, at.z - RegionOne.LAIR_NEST.z).length() > RegionOne.LAIR_WAKE:
		return
	if not WeeklyBoss.is_unlocked(director.player.progression, REGION):
		return
	dragon = director.main.spawn_boss(WeeklyBoss.dragon(REGION)["id"])
	if dragon == null:
		return
	var ready := WeeklyBoss.reward_ready(director.player.progression, director.story, REGION)
	if not ready:
		director.hud.show_toast("Combate de práctica: el premio de esta semana ya es tuyo", Color(0.7, 0.9, 0.7), 2.6)


func on_enemy_killed(enemy: Enemy) -> void:
	if not WeeklyBoss.is_dragon(enemy.data.id):
		return
	calmed_here = true
	dragon = null
	var story := director.story
	var progression := director.player.progression
	var first := WeeklyBoss.wins(story, REGION) == 0
	var drop := WeeklyBoss.claim(progression, story, REGION)
	if director.arena is LairBuilder:
		(director.arena as LairBuilder).set_calm(true)
	Sfx.play(Sfx.BLOOM_FIG)
	if drop:
		var kept := progression.collect_loot(drop)
		director.hud.show_loot(drop, kept)
		# La experiencia, sólo con el premio de la semana (main.gd no la da por los dracos).
		progression.grant_xp(enemy.data.xp_reward, ExperienceSystem.SOURCE_ENEMY)
	else:
		var left := WeeklyBoss.countdown_text(WeeklyBoss.seconds_to_reset(WeeklyBoss.local_now()))
		director.hud.show_toast("Práctica: las escamas vuelven en %s" % left, Color(0.7, 0.9, 0.7), 3.0)
	if first:
		var title := GemRewards.title_text(GemRewards.boss_achievement(enemy.data.id), director.player.progression)
		if title != "":
			director.hud.show_toast("Título nuevo: %s" % title, ChestScreen.GEM_COLOR, 2.8)
	elif drop:
		# Tras la primera (la cuenta la misión), Noctra habla con cada premio.
		var week := WeeklyBoss.week_of(WeeklyBoss.local_now())
		director.hud.dialogue.say(DialogueLine.make(StorySpeakers.NOCTRA, NOCTRA_AFTER[week % NOCTRA_AFTER.size()]))
	GameSession.save_now()


## El mural lumenari: un eco de quienes criaron a los Dracos.
func _on_mural(_who: Player) -> void:
	var story := director.story
	var lines: Array[DialogueLine] = [
		DialogueLine.make(StorySpeakers.LUMENARI, "Bajo cada cristal, un guardián dormido. Su sueño es la cerradura; la Noche, lo que guarda."),
		DialogueLine.make(StorySpeakers.LUMENARI, "Si sube la Marea gris, no lo matéis: calmadlo. Un guardián muerto ya no sueña."),
	]
	if not story.flag(MURAL_FLAG, false):
		lines.append(DialogueLine.make(StorySpeakers.LUMO, "Seis marcas, una por región… Hay un Draco bajo cada cristal. Y éste vuelve cada semana: por eso hay que calmarlo, no vencerlo."))
		story.set_flag(MURAL_FLAG, true)
		GameSession.save_now()
	director.hud.play_dialogue(lines)
