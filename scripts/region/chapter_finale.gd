class_name ChapterFinale
extends RefCounted
## El cierre del capítulo 1 (v0.76.0). Al acabar «El corazón del bosque» con Rama:
##  1. Los vecinos y Sefi se acercan a Rama y lo celebran (pétalos, fanfarria, pájaros).
##  2. Cada uno dice algo; Noctra deja una última frase desde la sombra de Rama y Lumo
##     señala el camino: el altar de portales de la aldea ya lleva a las Dunas Doradas.
##  3. Sale la pantalla «Capítulo 1 completado» (ChapterScreen) con el resumen.
## Sólo una vez por partida (marca FLAG). Aquí también se cuentan las bajas, las caídas y
## el tiempo en la región (marcas de la historia), que salen en el resumen.

const FLAG := "r1_finale_seen"
const KILLS := "r1_kills"
const DEATHS := "r1_deaths"
const TIME := "r1_play_s"

const LINES := [
	[&"brezo", "¡Huele a bosque! He traído pastel de higo. Bueno, la mitad. El camino era largo."],
	[&"tilo", "¡Lo sabía! ¡Sabía que lo conseguirías! Yo… vigilaba la aldea mientras. Con el palo."],
	[&"cano", "Ochenta inviernos esperando una primavera así. Gracias, pequeña luz."],
	[&"sefi", "Tengo que rehacer el mapa entero. ¡Con colores! Ya no me alcanzan los lápices."],
]
const NOCTRA_LINES := [
	"Bien hecho, pequeña luz. Has devuelto lo que los Lumenari guardaron con tanto miedo.",
	"Pero la luz que se reparte también se apaga en algún sitio. Lo verás en las dunas.",
]
const LUMO_LINES := [
	"¡Otra vez esa voz! ¿Por qué siempre aparece cuando todo va bien?",
	"Da igual. El altar de portales de la aldea ya lleva a las Dunas Doradas. ¿Vamos?",
]

## v1.0: la llegada a las Dunas («El sol que se enfría») es donde se acaba la historia de
## momento. Al cerrarla, Lumo recuerda lo que queda en el Bosque: sólo lo que falte.
const LAST_QUEST := &"r2_arrival"
const REMINDER_DRAGON := "Mientras, en el Bosque aún nos necesitan: algo late bajo el templo."
const REMINDER_DUSK := "Mientras, en el Bosque aún queda Penumbra escondida, al suroeste del Claro."
const REMINDER_DIARY := "Mientras, al Diario del Bosque aún le quedan páginas en blanco."


## Lo que queda por hacer en el Bosque, en boca de Lumo: el Draco, la Prueba de la Penumbra
## o el Diario, por ese orden. "" si ya no queda nada (no añade ninguna frase).
static func forest_reminder(story: StoryProgress, progression: CharacterProgression) -> String:
	if story == null:
		return ""
	if not story.is_done(DragonLair.QUEST):
		return REMINDER_DRAGON
	if not story.is_done(&"r1_dusk"):
		return REMINDER_DUSK
	if RegionCompletion.percent_now(story, progression) < 100:
		return REMINDER_DIARY
	return ""


static func seen(story: StoryProgress) -> bool:
	return bool(story.flag(FLAG, false))


static func count(story: StoryProgress, key: String) -> void:
	if story:
		# Sin «changed»: un contador no debe rehacer la región ni guardar en cada baja.
		story.set_quiet_flag(key, int(story.flag(key, 0)) + 1)


## Tiempo en la región, a saltos de 30 s: cada salto marca la partida para guardar, y a
## 5 s el móvil escribía el guardado sin parar aunque el jugador no hiciera nada.
static var _time_buffer := 0.0


static func tick_time(story: StoryProgress, delta: float) -> void:
	if story == null or seen(story):
		return
	_time_buffer += delta
	if _time_buffer >= 30.0:
		story.set_quiet_flag(TIME, float(story.flag(TIME, 0.0)) + _time_buffer)
		_time_buffer = 0.0


## Filas del resumen: [etiqueta, valor].
static func summary(story: StoryProgress, state: RegionState, progression: CharacterProgression) -> Array:
	var list := RegionCompletion.entries(story, state, progression)
	var seconds := int(float(story.flag(TIME, 0.0)))
	var rows: Array = [
		["Tiempo en el bosque", "%d h %02d min" % [seconds / 3600, (seconds / 60) % 60] if seconds >= 3600 else "%d min" % maxi(1, seconds / 60)],
		["Nivel", str(progression.profile.level if progression else 1)],
		["Enemigos derrotados", str(int(story.flag(KILLS, 0)))],
		["Caídas", str(int(story.flag(DEATHS, 0)))],
	]
	for entry: Array in list:
		if entry[0] in ["Cofres", "Esquirlas", "Secretos", "Retos"]:
			rows.append([entry[0], "%d / %d" % [entry[2], entry[3]]])
		elif entry[0] == RegionCompletion.MAP:
			rows.append(["Mapa explorado", "%d %%" % entry[2]])
	rows.append(["Bosque descubierto", "%d %%" % RegionCompletion.percent(list)])
	return rows


## La secuencia entera (la llama RegionDirector tras el diálogo de cierre de r1_heart).
static func run(director: RegionDirector) -> void:
	var story := director.story
	if seen(story) or director.has_meta(&"finale_running") or director.place != RegionOne.FOREST:
		return
	# v1.0: la marca se pone al salir el resumen, no al empezar: si el jugador cerraba el
	# juego a mitad de la celebración, se quedaba sin ella para siempre. Ahora se repite al
	# volver al bosque (RegionDirector._resume_finale).
	director.set_meta(&"finale_running", true)
	await _sequence(director)
	if is_instance_valid(director):
		director.remove_meta(&"finale_running")


static func _sequence(director: RegionDirector) -> void:
	var story := director.story
	var hud := director.hud
	while hud.dialogue.is_busy():
		await hud.dialogue.finished
	if not director.is_inside_tree():
		return
	var forest := director.arena as ForestBuilder
	_gather(forest)
	Sfx.play_music(Sfx.MUSIC_VILLAGE)
	Sfx.play(Sfx.FANFARE_EPIC)
	await director.get_tree().create_timer(1.6, false).timeout
	_celebrate(director, forest)
	var lines: Array[DialogueLine] = []
	for line: Array in LINES:
		lines.append(DialogueLine.make(line[0], line[1]))
	await hud.play_dialogue(lines)
	if not director.is_inside_tree():
		return
	director._noctra_shadow(RegionOne.RAMA + Vector3(-1.5, 0, 1.5))
	var dark: Array[DialogueLine] = []
	for text: String in NOCTRA_LINES:
		dark.append(DialogueLine.make(StorySpeakers.NOCTRA, text))
	for text: String in LUMO_LINES:
		dark.append(DialogueLine.make(StorySpeakers.LUMO, text))
	await hud.play_dialogue(dark)
	if not director.is_inside_tree():
		return
	story.set_flag(FLAG, true)
	GameSession.mark_dirty()
	var screen := ChapterScreen.new()
	hud.add_child(screen)
	screen.open(1, "El bosque sin color", summary(story, director.state, director.player.progression))
	await screen.closed
	if director.is_inside_tree():
		hud.show_toast("Nuevo destino: las Dunas Doradas\n(altar de portales de la aldea)", Color(1.0, 0.82, 0.45), 3.2)
		GameSession.save_now()


## Vecinos y Sefi se acercan a Rama dando saltitos y se quedan mirándola.
static func _gather(forest: ForestBuilder) -> void:
	var models: Array[Node3D] = [forest.sefi_model]
	var spots: Array[Interactable] = [forest.sefi]
	for id: StringName in forest.villager_models:
		models.append(forest.villager_models[id])
		spots.append(forest.villagers[id])
	for k in models.size():
		var model := models[k]
		if model == null or not is_instance_valid(model):
			continue
		var angle := lerpf(0.35, 2.4, k / maxf(1.0, models.size() - 1.0))
		var target := RegionOne.RAMA + Vector3(cos(angle), 0, sin(angle)) * 4.2
		var look := RegionOne.RAMA - target
		var tween := model.create_tween()
		tween.tween_interval(k * 0.25)
		tween.tween_property(model, "position", target, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.parallel().tween_property(model, "rotation:y", atan2(look.x, look.z), 0.6)
		if spots[k]:
			spots[k].global_position = target
		if model is ForestNpcModel:
			(model as ForestNpcModel).set_mark(false)


## Pétalos y chispas de colores alrededor de Rama, y los pájaros.
static func _celebrate(director: RegionDirector, forest: ForestBuilder) -> void:
	var colors := [Color(1.0, 0.6, 0.75), Color(1.0, 0.9, 0.4), Color(0.6, 1.0, 0.55), Color(0.55, 0.8, 1.0)]
	for i in 6:
		var angle := TAU * i / 6.0
		var at := RegionOne.RAMA + Vector3(cos(angle) * 3.0, 2.5 + (i % 2), sin(angle) * 3.0)
		director.get_tree().create_timer(i * 0.3, false).timeout.connect(func() -> void:
			if is_instance_valid(forest):
				CombatFX.burst(at, colors[i % colors.size()], 18, 3.0, 0.12, 1.4, -1.5, 180.0))
	CombatFX.shockwave(RegionOne.RAMA, Color(1.0, 0.9, 0.5, 0.8), 7.0, 0.9)
	GameSettings.vibrate(GameSettings.Haptic.LEVEL_UP)
	if director.ambience:
		for i in 5:
			director.get_tree().create_timer(0.5 + i * 0.6, false).timeout.connect(func() -> void:
				if is_instance_valid(director.ambience):
					director.ambience.play_accent(&"bird"))
