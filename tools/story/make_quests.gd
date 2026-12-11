extends SceneTree
## Genera las misiones (resources/story/quests/ y el catálogo).
##   Godot --headless --path . -s res://tools/story/make_quests.gd
## Prólogo (fase B, docs/STORY.md §6.1 y §11): llegada, subjefe, Raíz Apagada y
## vuelta por el portal; después, Bram en la Plaza.
## Capítulo 1 (fase C, §8.2): el Bosque Esmeralda, la Abuela Rama y las tres hogueras;
## y las de región (Pip, Sefi) y el reto de Lumo (C2).

const O := QuestObjective.Type
const L := StorySpeakers.LUMO
const B := StorySpeakers.BRAM
const R := StorySpeakers.RAMA
const P := StorySpeakers.PIP
const S := StorySpeakers.SEFI


func _initialize() -> void:
	var quests: Array[QuestData] = []

	# --- Prólogo: La llegada (claro del portal) -------------------------------------
	var arrival := _quest(&"prologue_arrival", "La llegada", "Un portal te ha dejado en un claro gris. Lumo te enseña a defenderte.", [
		_step(O.KILL, &"", 3, "Derrota a los apagados", [
			[L, "Esas criaturas grises son apagados: la Penumbra les ha robado el color."],
			[L, "Muévete con el círculo de la izquierda y ataca con el botón grande. ¡Y rueda para esquivar!"],
		]),
		_step(O.USE_SKILL, &"secondary", 1, "Usa el truco de tu arma", [
			[L, "¡Eso es! Tu arma guarda un truco: el botón pequeño junto al de atacar. ¡Pruébalo!"],
		]),
	])
	arrival.chapter = 0
	arrival.intro = _lines([
		[L, "¡Eh! ¿Estás bien? Has salido de ese portal como una estrella fugaz."],
		[L, "Soy Lumo, una chispa del Corazón de Brilloria. El Corazón pidió ayuda… y has venido tú."],
		[L, "Mira a tu alrededor: la Penumbra ha dejado este bosque sin color."],
	])
	arrival.outro = _lines([[L, "¡Qué brillo! Pero algo grande se mueve entre los árboles…"]])
	arrival.reward_xp = 40
	arrival.reward_gold = 20
	quests.append(arrival)

	var guard := _quest(&"prologue_gel_guard", "El guardián de gel", "Un limo enorme y apagado cierra el paso.", [
		_step(O.DEFEAT_BOSS, &"gel_guard", 1, "Derrota al Guardián de gel"),
	])
	guard.chapter = 0
	guard.prerequisites = [&"prologue_arrival"] as Array[StringName]
	guard.intro = _lines([
		[L, "¡Ahí está! Un guardián de gel, gris como todo lo demás."],
		[L, "Cuando se encoja, va a saltar: verás un círculo rojo en el suelo. ¡Sal de él rodando!"],
	])
	guard.outro = _lines([
		[L, "¡Tu arma brilla más! Has despertado su golpe fuerte: el botón grande con estrella."],
		[L, "Y lo que sueltan los enemigos es para ti: póntelo desde el menú."],
	])
	guard.reward_xp = 60
	guard.reward_gold = 30
	guard.milestones = [&"prologue_subboss"] as Array[StringName]
	quests.append(guard)

	var root := _quest(&"prologue_root", "La Raíz Apagada", "La Penumbra del claro nace de una raíz enorme.", [
		_step(O.DEFEAT_BOSS, &"withered_root", 1, "Derrota a la Raíz Apagada"),
	])
	root.chapter = 0
	root.prerequisites = [&"prologue_gel_guard"] as Array[StringName]
	root.intro = _lines([
		[L, "¿Sientes ese frío? Viene de la Raíz Apagada: de ella sale la Penumbra de este claro."],
		[L, "Antes de cada ataque marca el suelo. Rojo es un golpe, violeta son raíces. ¡No te quedes dentro!"],
		[L, "Y cuando se le apague el ojo, está agotada: ¡ese es tu momento!"],
	])
	root.outro = _lines([
		[L, "¡Lo has logrado! Mira esa chispa que ha soltado: es luz del Corazón."],
		[L, "Guárdala en tu farol. Con ella el portal vuelve a brillar… y tú te haces más fuerte: ya puedes repartir puntos en tu ficha."],
	])
	root.reward_xp = 150
	root.reward_gold = 60
	root.milestones = [&"prologue_boss"] as Array[StringName]
	quests.append(root)

	var portal := _quest(&"prologue_portal", "Hacia el Corazón", "El portal ha recuperado la luz y lleva a la Plaza del Corazón.", [
		_step(O.REACH, &"portal", 1, "Cruza el portal"),
	])
	portal.chapter = 0
	portal.prerequisites = [&"prologue_root"] as Array[StringName]
	portal.reward_xp = 20
	portal.milestones = [&"reach_plaza", &"map_charted"] as Array[StringName]
	quests.append(portal)

	var forge := _quest(&"arena_bram", "La forja de Bram", "Bram puede mejorar tu equipo.", [
		_step(O.TALK, &"forge", 1, "Habla con Bram en la forja"),
	])
	forge.giver = B
	forge.chapter = 0
	forge.prerequisites = [&"prologue_portal"] as Array[StringName]
	forge.intro = _lines([
		[L, "¡Bienvenido a la Plaza del Corazón! Aquí volveremos entre aventura y aventura."],
		[L, "El campo de alrededor sirve para entrenar. Y ese de la forja es Bram: ¡ve a saludarle!"],
	])
	forge.outro = _lines([
		[B, "¡Un Viajero! Trae lo que encuentres y lo dejo como nuevo."],
		[B, "Con oro subo el nivel de tus piezas. Lo demás, ya lo irás viendo."],
	])
	forge.reward_gold = 150
	quests.append(forge)

	# --- Capítulo 1: El bosque que no respira (Bosque Esmeralda) ---------------------
	var call := _quest(&"forest_call", "El bosque que no respira", "El Bosque Esmeralda se apaga. La Abuela Rama necesita ayuda.", [
		_step(O.REACH, &"forest", 1, "Cruza el portal del bosque"),
		_step(O.TALK, &"rama", 1, "Habla con la Abuela Rama", [
			[L, "Qué silencio… Ni un pájaro. La Penumbra ha llegado hasta el corazón del bosque."],
			[L, "¿Ves ese árbol enorme junto al camino? Es la Abuela Rama, la más vieja del bosque. ¡Vamos a saludarla!"],
		]),
	])
	call.chapter = 1
	call.giver = R
	call.prerequisites = [&"arena_bram"] as Array[StringName]
	call.intro = _lines([
		[L, "¿Lo notas? El Corazón tiembla. El Bosque Esmeralda se está quedando sin color."],
		[L, "Su portal acaba de encenderse en la Plaza: el arco verde. ¡Crucémoslo!"],
	])
	call.outro = _lines([
		[R, "Ay… un farol encendido. Hacía tantas lunas que no veía una luz así…"],
		[R, "La Penumbra ha ahogado tres hogueras del bosque. Sin ellas la savia no corre y mis hojas se apagan."],
		[R, "Los apagados las guardan. Échalos, pequeño farol, y prende las hogueras con tu luz."],
	])
	call.reward_xp = 60
	call.reward_gold = 30
	quests.append(call)

	var bonfires := _quest(&"forest_bonfires", "Raíces sin savia", "Tres hogueras grises ahogan el bosque. Vence a su guardia y enciéndelas.", [
		_step(O.REACH, &"bonfire", 3, "Enciende las hogueras grises"),
	])
	bonfires.chapter = 1
	bonfires.giver = R
	bonfires.prerequisites = [&"forest_call"] as Array[StringName]
	bonfires.intro = _lines([
		[L, "Las hogueras están marcadas en tu mapa. Cuando caiga su guardia, acércate y enciéndela."],
	])
	bonfires.outro = _lines([
		[R, "¡Lo siento! La savia sube por mis raíces… mira, ¡mis hojas!"],
		[R, "Pero el corazón del bosque sigue frío: el santuario del Cristal de Vida está más allá. Descansa, que pronto te necesitaré."],
	])
	bonfires.reward_xp = 220
	bonfires.reward_gold = 120
	quests.append(bonfires)

	# --- Capítulo 1 · región y Lumo (C2) ------------------------------------------
	var pip := _quest(&"forest_pip", "Las luciérnagas de Pip", "Las luciérnagas del bosque se han apagado. Pip quiere encender su farol con ellas.", [
		_step(O.COLLECT, &"firefly", 6, "Recoge luciérnagas apagadas"),
		_step(O.TALK, &"pip", 1, "Lleva las luciérnagas a Pip", [
			[L, "¡Seis! Brillan un poquito al estar juntas. Vamos a llevárselas a Pip."],
		]),
	])
	pip.chapter = 1
	pip.kind = QuestData.Kind.REGION
	pip.giver = P
	pip.auto_start = false
	pip.prerequisites = [&"forest_call"] as Array[StringName]
	pip.intro = _lines([
		[P, "¡Hola, hola! Soy Pip. ¿Tú también eres una luz? ¡Qué suerte!"],
		[P, "Mis luciérnagas se han apagado y se han perdido por el bosque. Sin ellas mi farol no brilla…"],
		[P, "Son seis lucecitas grises que flotan. ¡Pasa cerca de ellas y te seguirán!"],
	])
	pip.outro = _lines([
		[P, "¡Mis luciérnagas! Mira cómo vuelven a brillar… ¡y mi farol!"],
		[P, "Toma, unas cuantas quieren quedarse contigo. Te harán compañía."],
	])
	pip.reward_xp = 90
	pip.reward_gold = 40
	quests.append(pip)

	var sefi := _quest(&"forest_sefi", "El atajo de Sefi", "Sefi dibuja el mapa del bosque, pero la Penumbra le tapa el camino del oeste.", [
		_step(O.REACH, &"lookout", 1, "Mira por el catalejo del mirador"),
		_step(O.REACH, &"shortcut", 1, "Aparta las zarzas del atajo", [
			[S, "(Desde el mirador se ve todo el bosque. Sefi lo apunta en su mapa sin parar.)"],
			[L, "¡Mira! Al sur del mirador hay un atajo hasta el portal, pero lo cierran unas zarzas de Penumbra."],
			[L, "Mi luz las quema. ¡Acércate y apartémoslas!"],
		]),
	])
	sefi.chapter = 1
	sefi.kind = QuestData.Kind.REGION
	sefi.giver = S
	sefi.auto_start = false
	sefi.prerequisites = [&"forest_call"] as Array[StringName]
	sefi.intro = _lines([
		[S, "Hum… ¿Un viajero con farol? Perfecto. Soy Sefi, cartógrafa."],
		[S, "Estoy dibujando el bosque, pero la Penumbra lo cambia todo. Desde el mirador del oeste podría verlo entero."],
		[S, "Allí dejé mi catalejo. ¿Echarías un vistazo por mí? Mis alas ya no están para tanto camino."],
	])
	sefi.outro = _lines([
		[S, "¡Un atajo del mirador al portal! Ya lo tengo en el mapa."],
		[S, "Toma una copia: toca el minimapa para ver el mapa grande. Cada región que dibuje, la tendrás tú también."],
	])
	sefi.reward_xp = 90
	sefi.reward_gold = 80
	sefi.milestones = [&"map_charted"] as Array[StringName]
	quests.append(sefi)

	var dance := _quest(&"forest_dance", "Danza sin rasguños", "Un reto de Lumo: usa el golpe fuerte de tu arma y vence sin que te toquen.", [
		_step(O.USE_SKILL, &"main", 1, "Usa la habilidad principal de tu arma"),
		_step(O.KILL, &"flawless", 3, "Derrota a 3 apagados sin recibir daño", [
			[L, "¡Bien! Ahora lo difícil: tres apagados seguidos sin que te rocen. Si te tocan, vuelta a empezar."],
		]),
	])
	dance.chapter = 1
	dance.kind = QuestData.Kind.LUMO
	dance.giver = L
	dance.auto_start = false
	dance.prerequisites = [&"forest_call"] as Array[StringName]
	dance.intro = _lines([
		[L, "¡Qué bien luchas! ¿Te atreves con un reto? Con las dagas lo llaman la Danza sin rasguños."],
		[L, "Usa el golpe fuerte de tu arma, el botón grande con su icono."],
	])
	dance.outro = _lines([[L, "¡Ni un rasguño! Tu arma ha aprendido algo de ti."]])
	dance.reward_xp = 70
	dance.reward_mastery = 120
	quests.append(dance)

	# --- Capítulo 1 · santuario, Ciervo y final (C3) ---------------------------------
	var sanctuary := _quest(&"forest_sanctuary", "El santuario dormido", "El Cristal de Vida duerme en un santuario apagado. Algo grande lo guarda.", [
		_step(O.REACH, &"sanctuary", 1, "Entra en el santuario del bosque"),
		_step(O.REACH, &"seal", 2, "Enciende los dos sellos del atrio", [
			[L, "Unas raíces de Penumbra cierran el paso… y esos sellos de piedra están apagados."],
			[L, "¡Seguro que se encienden con tu farol! Acércate a cada uno."],
		]),
		_step(O.DEFEAT_BOSS, &"slime_king", 1, "Derrota al Rey Limo", [
			[L, "Las raíces se queman… ¡Cuidado! Algo enorme y pegajoso bloquea la sala."],
		]),
		_step(O.DEFEAT_BOSS, &"ash_stag", 1, "Derrota al Ciervo de Ceniza", [
			[L, "Al fondo está el corazón del santuario. ¿Oyes eso? Cascos…"],
			[L, "Es el Ciervo de Ceniza, el guardián del cristal. La Penumbra lo ha vuelto ceniza."],
			[L, "Embiste en línea recta: cuando veas la franja roja, ¡rueda hacia un lado! Si se estrella contra un pilar, quedará aturdido."],
		]),
		_step(O.REACH, &"crystal", 1, "Toma el Cristal de Vida", [
			[L, "Se ha deshecho en ceniza… y mira: ¡el Cristal de Vida ha despertado en el altar!"],
		]),
	])
	sanctuary.chapter = 1
	sanctuary.giver = R
	sanctuary.prerequisites = [&"forest_bonfires"] as Array[StringName]
	sanctuary.intro = _lines([
		[L, "¡La puerta del santuario se ha abierto! El arco de raíces, al norte del cruce."],
		[L, "Allí duerme el Cristal de Vida. Si lo despertamos, el bosque entero recuperará su color."],
	])
	sanctuary.outro = _lines([
		[L, "¡Lo tienes! Late como un corazón pequeñito…"],
		[L, "Vamos a llevárselo a la Abuela Rama. ¡Rápido!"],
	])
	sanctuary.reward_xp = 400
	sanctuary.reward_gold = 200
	quests.append(sanctuary)

	var bloom := _quest(&"forest_bloom", "El bosque florece", "El Cristal de Vida debe volver a la Abuela Rama.", [
		_step(O.TALK, &"rama", 1, "Lleva el Cristal de Vida a la Abuela Rama"),
	])
	bloom.chapter = 1
	bloom.giver = R
	bloom.prerequisites = [&"forest_sanctuary"] as Array[StringName]
	bloom.outro = _lines([
		[R, "Oh… oh. ¿Lo sientes? La savia corre por todas mis raíces a la vez."],
		[R, "El Bosque Esmeralda respira de nuevo, pequeño farol. Gracias."],
		[L, "¡Y el Corazón brilla más! Mira: los portales de la Plaza despiertan. Hay más regiones grises esperando."],
		[R, "Ve, ve. Y vuelve cuando quieras: aquí siempre habrá sombra fresca para ti."],
	])
	bloom.reward_xp = 300
	bloom.reward_gold = 150
	bloom.milestones = [&"chapter1_done"] as Array[StringName]
	quests.append(bloom)

	var catalog := QuestCatalog.new()
	for quest in quests:
		var path := "res://resources/story/quests/%s.tres" % quest.id
		quest.take_over_path(path)
		_check(ResourceSaver.save(quest, path), path)
		catalog.quests.append(load(path) as QuestData)
	_check(ResourceSaver.save(catalog, QuestCatalog.DEFAULT_PATH), QuestCatalog.DEFAULT_PATH)
	print("Misiones: %d" % quests.size())
	quit()


func _quest(id: StringName, title: String, summary: String, steps: Array[QuestObjective]) -> QuestData:
	var quest := QuestData.new()
	quest.id = id
	quest.chapter = 0
	quest.title = title
	quest.summary = summary
	quest.objectives = steps
	return quest


func _step(type: QuestObjective.Type, target: StringName, count: int, text: String, intro: Array = []) -> QuestObjective:
	var objective := QuestObjective.make(type, target, count, text)
	objective.intro = _lines(intro)
	return objective


func _lines(specs: Array) -> Array[DialogueLine]:
	var result: Array[DialogueLine] = []
	for spec: Array in specs:
		result.append(DialogueLine.make(spec[0], spec[1]))
	return result


func _check(error: Error, path: String) -> void:
	if error != OK:
		push_error("No se pudo guardar %s (%d)" % [path, error])
