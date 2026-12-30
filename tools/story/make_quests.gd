extends SceneTree
## Genera las misiones (resources/story/quests/ y el catálogo).
##   Godot --headless --path . -s res://tools/story/make_quests.gd
## Prólogo (fase B, docs/STORY.md §6.1 y §11): llegada, el Guardián de gel (jefe del
## prólogo desde la v0.51.0) y vuelta por el portal; después, Bram en la Plaza.
## La Raíz Apagada es desde la v0.51.0 el subjefe del bosque (misión «Savia corrupta»).
## Capítulo 1 (prompt 4, docs/REGION1.md): el Bosque sin color. La historia secundaria
## de las tres higueras abre el templo; el templo da el fragmento; Sefi, las fogatas.

const O := QuestObjective.Type
const L := StorySpeakers.LUMO
const B := StorySpeakers.BRAM
const R := StorySpeakers.RAMA
const S := StorySpeakers.SEFI
const T := StorySpeakers.TAMSA


func _initialize() -> void:
	var quests: Array[QuestData] = []

	# --- Prólogo: La llegada (claro del portal) -------------------------------------
	var arrival := _quest(&"prologue_arrival", "La llegada", "Un portal te ha dejado en un claro gris. Lumo te enseña a defenderte.", [
		_step(O.KILL, &"", 3, "Derrota a los apagados", [
			[L, "Esas criaturas grises son apagados: la Penumbra les ha robado el color."],
			# v1.0.1: sólo lo que hace falta ya. Rodar se enseña con el primer golpe recibido (Guides.DODGE).
			[L, "Muévete con el círculo de la izquierda y ataca con el botón grande."],
		]),
		# Sin presentación propia: Lumo ya lo cuenta al abrirse la habilidad (Guides).
		_step(O.USE_SKILL, &"secondary", 1, "Usa el truco de tu arma"),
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

	# Jefe del prólogo (v0.51.0: antes había un segundo jefe, la Raíz, que ahora es el
	# subjefe del bosque). Al caer suelta la chispa que enciende el portal.
	var guard := _quest(&"prologue_gel_guard", "El guardián de gel", "Un limo enorme y apagado guarda el corazón del claro.", [
		_step(O.DEFEAT_BOSS, &"gel_guard", 1, "Derrota al Guardián de gel"),
	])
	guard.chapter = 0
	guard.prerequisites = [&"prologue_arrival"] as Array[StringName]
	guard.intro = _lines([
		[L, "¡Ahí está! Un guardián de gel, gris como todo lo demás. Él guarda la luz de este claro."],
		[L, "Cuando se encoja, va a saltar: verás un círculo rojo en el suelo. ¡Sal de él rodando!"],
	])
	guard.outro = _lines([
		[L, "¡Lo has logrado! Mira esa chispa que ha soltado: es luz del Corazón."],
		[L, "Guárdala en tu farol. Con ella el portal vuelve a brillar… y tú te haces más fuerte: se te abren los talentos."],
	])
	guard.reward_xp = 150
	guard.reward_gold = 60
	# La habilidad principal se abre al llegar a nivel 2 (main.gd); aquí, por si aún no.
	guard.milestones = [&"prologue_subboss", &"prologue_boss"] as Array[StringName]
	quests.append(guard)

	var portal := _quest(&"prologue_portal", "Hacia el Corazón", "El portal ha recuperado la luz y lleva a la Plaza del Corazón.", [
		_step(O.REACH, &"portal", 1, "Cruza el portal"),
	])
	portal.chapter = 0
	portal.prerequisites = [&"prologue_gel_guard"] as Array[StringName]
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
		[L, "¡Te doy la bienvenida a la Plaza del Corazón! Aquí volveremos entre aventura y aventura."],
		[L, "El campo de alrededor sirve para entrenar. Y ese de la forja es Bram: ¡ve a saludarle!"],
	])
	forge.outro = _lines([
		[B, "¡Alguien que viene de fuera! Trae lo que encuentres y lo dejo como nuevo."],
		[B, "Con oro subo el nivel de tus piezas. Lo demás, ya lo irás viendo."],
	])
	forge.reward_gold = 150
	quests.append(forge)

	# --- Capítulo 1: Región 1, el Bosque sin color (prompt 4, docs/REGION1.md) --------
	# Principal: llegar a la aldea → (historia secundaria de las higueras, que abre el
	# templo) → el templo de tres pisos → devolver el fragmento a Rama.
	var call := _quest(&"forest_call", "El bosque sin color", "El bosque de la Abuela Rama ha perdido el color y la vida.", [
		_step(O.REACH, &"forest", 1, "Cruza el portal del bosque"),
		_step(O.TALK, &"rama", 1, "Habla con la Abuela Rama en la aldea", [
			[L, "Qué silencio… Ni un pájaro. Todo gris, hasta la hierba."],
			[L, "Eso de ahí es una aldea. ¿Y ese árbol tan viejo? Es la Abuela Rama. ¡Vamos a saludarla!"],
		]),
	])
	call.chapter = 1
	call.giver = R
	call.prerequisites = [&"arena_bram"] as Array[StringName]
	call.intro = _lines([
		[L, "¿Lo notas? El Corazón tiembla. El bosque de la Abuela Rama se está quedando sin color."],
		[L, "Su portal acaba de encenderse en la Plaza: el arco verde. ¡Crucémoslo!"],
	])
	call.outro = _lines([
		[R, "Ay… un farol encendido. Hacía tantas lunas que no veía una luz así…"],
		[R, "Un fragmento del Corazón, el Cristal de Vida, dormía en el Templo del Bosque. La Penumbra lo ha encerrado allí."],
		[R, "El templo sólo se abre para quien despierta a las tres higueras sagradas. Y las tres duermen grises."],
		[L, "¡Pues las despertamos! Las fogatas grises del camino se encienden al pasar: luego podremos ir de una a otra."],
	])
	call.reward_xp = 60
	call.reward_gold = 30
	quests.append(call)

	# Historia secundaria (5 encadenadas): restaurar las higueras abre el templo.
	var figs := _quest(&"r1_figs_call", "Las higueras dormidas", "Rama habla de tres higueras sagradas. La primera está en el claro del oeste.", [
		_step(O.REACH, &"fig_glade", 1, "Ve al Claro de la higuera"),
		_step(O.REACH, &"fig_0", 1, "Acércate a la higuera sagrada", [
			[L, "Ahí está, en el centro del claro. Gris como la ceniza…"],
		]),
	])
	figs.chapter = 1
	figs.kind = QuestData.Kind.REGION
	figs.giver = R
	figs.prerequisites = [&"forest_call"] as Array[StringName]
	figs.intro = _lines([[R, "La primera higuera está en el claro del oeste. Ve a verla, pequeño farol."]])
	figs.outro = _lines([
		[L, "No tiene ni un higo… ni una semilla. Las alimañas se las han llevado por todo el bosque."],
		[L, "Si le devolvemos sus semillas, despertará. ¡Las encontraremos!"],
	])
	figs.reward_xp = 60
	figs.reward_gold = 30
	quests.append(figs)

	var seeds := _quest(&"r1_seeds", "Semillas perdidas", "Recupera las tres semillas de la higuera del claro: una en el bosque, otra junto a la cascada y otra en la cueva.", [
		_step(O.COLLECT, &"seed", 3, "Recupera las semillas de la higuera"),
		_step(O.REACH, &"fig_0", 1, "Devuelve las semillas a la higuera del claro", [
			[L, "¡Las tres! Laten calentitas. Vamos a devolvérselas a la higuera."],
		]),
	])
	seeds.chapter = 1
	seeds.kind = QuestData.Kind.REGION
	seeds.giver = R
	seeds.prerequisites = [&"r1_figs_call"] as Array[StringName]
	seeds.intro = _lines([[L, "Las semillas brillan un poco: se ven al acercarse. Te las marco en el mapa en cuanto las veamos."]])
	seeds.outro = _lines([
		[L, "¡Mira! Las hojas se abren… y el color vuelve alrededor del claro."],
		[R, "(Desde lejos se oye a la Abuela Rama suspirar de alivio.)"],
		[L, "La segunda higuera está en la Hondonada húmeda. Algo rasca sus raíces…"],
	])
	seeds.reward_xp = 220
	seeds.reward_gold = 90
	quests.append(seeds)

	var vermin := _quest(&"r1_vermin", "Alimañas en las raíces", "Un nido de alimañas roe la segunda higuera, en la Hondonada húmeda.", [
		_step(O.KILL, &"vermin", 6, "Ahuyenta a las alimañas del nido"),
		_step(O.REACH, &"fig_1", 1, "Despierta la segunda higuera", [
			[L, "¡Se han ido! Las raíces están mordidas, pero vivas. Acércate a la higuera."],
		]),
	])
	vermin.chapter = 1
	vermin.kind = QuestData.Kind.REGION
	vermin.giver = R
	vermin.prerequisites = [&"r1_seeds"] as Array[StringName]
	vermin.intro = _lines([[L, "Escarabajos y lobos de ceniza han hecho un nido bajo la higuera. ¡Fuera de ahí!"]])
	vermin.outro = _lines([
		[L, "¡Otra más! La hondonada ya no parece tan gris."],
		[L, "La última higuera está en la Ciénaga de raíces. Dicen que la Penumbra la tiene atrapada."],
	])
	vermin.reward_xp = 260
	vermin.reward_gold = 110
	quests.append(vermin)

	var corruption := _quest(&"r1_corruption", "Savia corrupta", "Tres focos de Penumbra envenenan la tercera higuera, en la Ciénaga de raíces.", [
		_step(O.REACH, &"corruption", 3, "Limpia los focos de Penumbra"),
		# Subjefe del bosque (v0.51.0): la raíz de la que salía la Penumbra.
		_step(O.DEFEAT_BOSS, &"withered_root", 1, "Derrota a la Raíz Apagada", [
			[L, "¿Sientes ese frío? Los focos eran sólo sus brotes. Bajo la higuera duerme la Raíz Apagada: de ella sale la Penumbra."],
			[L, "Antes de cada ataque marca el suelo. Rojo es un golpe, violeta son raíces. ¡No te quedes dentro!"],
			[L, "Y cuando se le apague el ojo, está agotada: ¡ese es tu momento!"],
		]),
		_step(O.REACH, &"fig_2", 1, "Despierta la tercera higuera", [
			[L, "Ya no queda Penumbra alrededor. ¡Ahora sí, a despertarla!"],
		]),
	])
	corruption.chapter = 1
	corruption.kind = QuestData.Kind.REGION
	corruption.giver = R
	corruption.prerequisites = [&"r1_vermin"] as Array[StringName]
	corruption.intro = _lines([[L, "Esos bultos violetas que laten son focos de Penumbra. Tu farol los quema… pero algo saldrá de ellos."]])
	corruption.outro = _lines([
		[L, "¡Las tres higueras despiertas! ¿Has oído eso? Como una puerta de piedra muy lejos…"],
		[L, "Volvamos con la Abuela Rama."],
	])
	corruption.reward_xp = 400
	corruption.reward_gold = 160
	quests.append(corruption)

	var clues := _quest(&"r1_clues", "Pistas del Cristal de Vida", "Las tres higueras han despertado. Rama sabe algo del templo.", [
		_step(O.TALK, &"rama", 1, "Habla con la Abuela Rama"),
	])
	clues.chapter = 1
	clues.kind = QuestData.Kind.REGION
	clues.giver = R
	clues.prerequisites = [&"r1_corruption"] as Array[StringName]
	clues.outro = _lines([
		[R, "Las siento a las tres… Mis raíces ya no tienen frío."],
		[R, "El templo os espera al norte, pasada la última higuera. El Cristal de Vida duerme arriba, en su tercer piso… pero sus raíces aún lo guardan."],
		[R, "Los antiguos guardianes lo escondieron tras tres pruebas: fuego que cuenta una historia, piedra que hay que mover y luz que hay que guiar."],
		[R, "Mirad bien las paredes. Ellos siempre dejaban dicho el camino… sin decirlo."],
	])
	clues.reward_xp = 120
	clues.reward_gold = 60
	quests.append(clues)

	# Principal: el sello de raíces (v0.95; antes sólo estaba en su .tres y regenerar lo
	# borraba): tres llamas de los guardianes abren el templo.
	var seal := _quest(&"r1_seal", "El sello de raíces", "El templo está cerrado por raíces. Los tres guardianes que lo sellaron dejaron una llama dormida cada uno: con las tres encendidas, el sello cede.", [
		_step(O.REACH, &"guardian_flame", 3, "Enciende las tres llamas de los guardianes"),
		_step(O.REACH, &"temple_seal", 1, "Abre el sello de raíces del templo", [
			[L, "¡Las tres arden! Algo se mueve al norte… las raíces del templo están temblando."],
		]),
	])
	seal.chapter = 1
	seal.giver = R
	seal.prerequisites = [&"r1_clues", &"r1_sefi"] as Array[StringName]
	seal.intro = _lines([
		[R, "Antes de que subas al templo, escucha: sus puertas no se abren a quien llega con prisa."],
		[R, "Los tres guardianes que lo cerraron dejaron cada uno una llama dormida: tras el agua de la cascada, en lo alto de la Cresta de ceniza y en la galería de la cueva."],
		[L, "¡Las tres con mi farol! Si están dormidas como las higueras, mi luz las despierta."],
	])
	seal.outro = _lines([
		[L, "Se apartan… Mira la puerta: es la hoja de los guardianes, la misma de la cascada y de la cueva."],
		[L, "Dentro no habrá flecha que valga. Habrá que mirar, pensar y encontrar su mapa."],
	])
	seal.reward_xp = 50
	seal.reward_gold = 90
	quests.append(seal)

	# Principal: el templo (tras el sello).
	var temple := _quest(&"r1_temple", "El Templo del Bosque", "El Cristal de Vida duerme en lo alto del templo, tras tres pruebas.", [
		_step(O.REACH, &"temple", 1, "Entra en el Templo del Bosque"),
		_step(O.REACH, &"puzzle_torches", 1, "Enciende las antorchas en orden", [
			[L, "Cuatro antorchas apagadas, cada una con un dibujo… y un mural en la pared."],
		]),
		_step(O.REACH, &"puzzle_blocks", 1, "Pon un bloque en cada placa", [
			[L, "Placas en el suelo y bloques de piedra. Ese musgoso parece pesadísimo…"],
		]),
		_step(O.DEFEAT_BOSS, &"slime_king", 1, "Derrota al Rey Limo", [
			[L, "¡La puerta se abre! Y detrás… algo enorme y pegajoso. ¡Lleva algo colgado!"],
		]),
		_step(O.REACH, &"puzzle_beam", 1, "Lleva la luz al receptor", [
			[L, "La llave del Rey abre la escalera. Arriba: un rayo de sol y discos de piedra pulida."],
		]),
		_step(O.DEFEAT_BOSS, &"ash_stag", 1, "Derrota al Ciervo de Ceniza", [
			[L, "¿Oyes eso? Cascos… Es el Ciervo de Ceniza, el guardián del Cristal de Vida."],
			[L, "Embiste en línea recta: cuando veas la franja roja, ¡rueda hacia un lado! Si se estrella contra un pilar, quedará aturdido."],
		]),
		_step(O.REACH, &"crystal", 1, "Toma el Cristal de Vida", [
			[L, "Se ha deshecho en ceniza… ¡y el Cristal de Vida ha despertado en el altar!"],
		]),
	])
	temple.chapter = 1
	temple.giver = R
	temple.prerequisites = [&"r1_seal"] as Array[StringName]
	temple.intro = _lines([[L, "¡El templo está abierto! Al norte, pasada la tercera higuera."]])
	temple.outro = _lines([
		[L, "¡Lo tienes! Late como un corazón pequeñito…"],
		[L, "Vamos a llevárselo a la Abuela Rama. ¡Rápido!"],
	])
	temple.reward_xp = 600
	temple.reward_gold = 260
	quests.append(temple)

	var heart := _quest(&"r1_heart", "El bosque florece", "El Cristal de Vida debe volver a la Abuela Rama.", [
		_step(O.TALK, &"rama", 1, "Lleva el Cristal de Vida a la Abuela Rama"),
	])
	heart.chapter = 1
	heart.giver = R
	heart.prerequisites = [&"r1_temple"] as Array[StringName]
	heart.outro = _lines([
		[R, "Oh… oh. ¿Lo sientes? La savia corre por todas mis raíces a la vez."],
		[R, "El bosque respira de nuevo, pequeño farol. Gracias."],
		[L, "¡Y el Corazón brilla más! Mira: los portales de la Plaza despiertan. Hay más regiones grises esperando."],
		[R, "Ve, ve. Y vuelve cuando quieras: aquí siempre habrá sombra fresca para ti."],
	])
	heart.reward_xp = 300
	heart.reward_gold = 150
	heart.milestones = [&"chapter1_done"] as Array[StringName]
	quests.append(heart)

	# Secundaria de Sefi: explorar (fogatas) y las esquirlas.
	var sefi := _quest(&"r1_sefi", "El mapa de Sefi", "Sefi quiere dibujar el bosque entero. Enciende fogatas por la región.", [
		_step(O.REACH, &"waypoint", 4, "Descubre fogatas de la región"),
		_step(O.TALK, &"sefi", 1, "Vuelve con Sefi a la aldea", [
			[L, "¡Cuatro fogatas! Sefi estará encantada."],
		]),
	])
	sefi.chapter = 1
	sefi.kind = QuestData.Kind.REGION
	sefi.giver = S
	sefi.auto_start = false
	sefi.prerequisites = [&"forest_call"] as Array[StringName]
	sefi.intro = _lines([
		[S, "Hum… ¿Alguien de fuera, y con farol? Perfecto. Soy Sefi, cartógrafa."],
		[S, "La Penumbra lo cambia todo y mi mapa está en blanco. Cada fogata que enciendas me deja ver un trozo de bosque."],
		[S, "Enciende cuatro y vuelve. Mis alas ya no están para tanto camino."],
	])
	sefi.outro = _lines([
		[S, "¡Ya lo tengo casi entero! Y fíjate: brillos rosados en las cuatro esquinas del mapa."],
		[S, "Son esquirlas del Corazón, doce por lo menos. Sólo se ven de cerca; cuando las veas, te las apunto en el mapa."],
		[S, "Unas están a la vista, otras tras pruebas o en la cueva… y alguna detrás de espinas. Dicen que rodando no pinchan."],
	])
	sefi.reward_xp = 150
	sefi.reward_gold = 90
	quests.append(sefi)

	# v0.54.0: tres secundarias más del bosque.
	var leaders := _quest(&"r1_leaders", "Jefes de manada", "Sefi ha visto bestias con corona de brasas al frente de los campamentos.", [
		_step(O.KILL, &"leader", 4, "Derrota a jefes de grupo (los de corona dorada)"),
		_step(O.TALK, &"sefi", 1, "Cuéntaselo a Sefi", [
			[L, "¡Cuatro coronas apagadas! Sefi querrá tacharlas del mapa."],
		]),
	])
	leaders.chapter = 1
	leaders.kind = QuestData.Kind.REGION
	leaders.giver = S
	leaders.auto_start = false
	leaders.prerequisites = [&"r1_sefi"] as Array[StringName]
	leaders.intro = _lines([
		[S, "Desde lo alto he visto algo raro: en algunos campamentos manda una bestia más grande, con una corona de brasas."],
		[S, "Mientras ellos sigan ahí, los demás no se dispersan. Derrota a cuatro y mi mapa será mucho más tranquilo."],
		[L, "Coronas doradas… Las veremos de lejos. ¡Y seguro que guardan algo bueno!"],
	])
	leaders.outro = _lines([
		[S, "¡Cuatro! Ya veo las manadas desperdigadas. Toma, para tu bolsa, y gracias por las alas que me ahorras."],
	])
	leaders.reward_xp = 200
	leaders.reward_gold = 140
	quests.append(leaders)

	var glowcaps := _quest(&"r1_glowcaps", "Luz para la Hondonada", "Rama necesita setas de luz para que la Hondonada no se quede a oscuras.", [
		_step(O.COLLECT, &"glowcap", 5, "Recoge setas de luz en la Hondonada"),
		_step(O.TALK, &"rama", 1, "Lleva las setas a la Abuela Rama", [
			[L, "¡Cinco! Brillan como linternitas. A Rama le van a encantar."],
		]),
	])
	glowcaps.chapter = 1
	glowcaps.kind = QuestData.Kind.REGION
	glowcaps.giver = R
	glowcaps.auto_start = false
	glowcaps.prerequisites = [&"r1_vermin"] as Array[StringName]
	glowcaps.intro = _lines([
		[R, "La Penumbra se come la luz de la Hondonada. Allí crecían setas que brillan solas, azules como el agua."],
		[R, "Tráeme cinco y las plantaré junto a las raíces. Con un poco de luz, el bosque recuerda cómo era."],
	])
	glowcaps.outro = _lines([
		[R, "Mira cómo laten… Ya noto menos frío en la Hondonada. Eres buena compañía, farolillo."],
	])
	glowcaps.reward_xp = 150
	glowcaps.reward_gold = 120
	quests.append(glowcaps)

	var shortcuts := _quest(&"r1_shortcuts", "Atajos del bosque", "Raíces secas y un tronco muerto cortan caminos. Desde el lado bueno se abren.", [
		_step(O.REACH, &"shortcut", 3, "Abre los atajos del bosque"),
	])
	shortcuts.chapter = 1
	shortcuts.kind = QuestData.Kind.REGION
	shortcuts.giver = L
	shortcuts.auto_start = false
	shortcuts.prerequisites = [&"forest_call"] as Array[StringName]
	shortcuts.intro = _lines([
		[L, "¿Ves eso? El camino sigue al otro lado, pero está cortado. Desde aquí no se abre…"],
		[L, "Hay tres sitios así en el bosque. Si damos la vuelta y llegamos por el otro lado, ¡la próxima vez iremos en un momento!"],
	])
	shortcuts.outro = _lines([
		[L, "¡Los tres abiertos! Ahora el bosque es mucho más pequeño… bueno, más cómodo."],
	])
	shortcuts.reward_xp = 150
	shortcuts.reward_gold = 120
	quests.append(shortcuts)

	# v0.60.0: tres secundarias más (SideQuests): el canal del molino (Rama), los miradores
	# (Sefi) y la Prueba de la Penumbra (Lumo, para el final de la región).
	var canal := _quest(&"r1_canal", "El canal del molino", "Con el molino girando, el agua se pierde. Antes bajaba por un canal viejo hasta la alberca del escarpe.", [
		_step(O.REACH, &"canal_0", 1, "Abre la compuerta junto al molino"),
		_step(O.REACH, &"canal_1", 1, "Abre la compuerta del escarpe", [
			[L, "¡Ya corre! Sigue el canal: la siguiente compuerta está más abajo."],
		]),
		_step(O.REACH, &"canal_2", 1, "Abre la última compuerta", [
			[L, "Una más y el agua llega a la alberca."],
		]),
		_step(O.REACH, &"canal_pool", 1, "Entra en la alberca vieja", [
			[L, "¡La rueda gira y la reja sube! ¿Qué guardaba Rama ahí dentro?"],
		]),
		_step(O.TALK, &"rama", 1, "Cuéntaselo a la Abuela Rama"),
	])
	canal.chapter = 1
	canal.kind = QuestData.Kind.REGION
	canal.giver = R
	canal.auto_start = false
	canal.prerequisites = [&"r1_seeds"] as Array[StringName]
	canal.intro = _lines([
		[R, "¿Oyes el molino? Gira otra vez, pero el agua se pierde entre las piedras."],
		[R, "Antes bajaba por un canal hasta la alberca del escarpe, donde guardábamos lo bueno de la cosecha. Tiene tres compuertas."],
		[R, "Ábrelas en orden, de la del molino hacia abajo: si no, el agua no llega."],
	])
	canal.outro = _lines([
		[R, "¡La alberca llena! Como cuando era joven. Quédate lo que hayas encontrado: es tuyo por derecho."],
	])
	canal.reward_xp = 220
	canal.reward_gold = 160
	quests.append(canal)

	var lookouts := _quest(&"r1_lookouts", "Los miradores de Sefi", "Sefi marcó un mirador escondido en cada parte del bosque. Desde ellos se ve lo que el camino esconde.", [
		_step(O.REACH, &"lookout", 6, "Encuentra los miradores de Sefi (uno por zona)"),
		_step(O.TALK, &"sefi", 1, "Vuelve con Sefi", [
			[L, "¡Seis miradores! Sefi va a tener el mapa más completo del mundo."],
		]),
	])
	lookouts.chapter = 1
	lookouts.kind = QuestData.Kind.REGION
	lookouts.giver = S
	lookouts.auto_start = false
	lookouts.prerequisites = [&"r1_sefi"] as Array[StringName]
	lookouts.intro = _lines([
		[S, "Cuando hacía el mapa dejé una cinta azul en un sitio alto de cada zona: mis miradores."],
		[S, "Hay seis, uno por zona, un poco apartados del camino. Desde ellos se ven cosas que no se ven andando."],
		[S, "Dejé algo para quien los encontrara. ¡Ve a buscarlos!"],
	])
	lookouts.outro = _lines([
		[S, "¡Los seis! Ya no queda rincón sin pintar en mi mapa. Toma, te lo has ganado."],
	])
	lookouts.reward_xp = 240
	lookouts.reward_gold = 180
	quests.append(lookouts)

	var dusk := _quest(&"r1_dusk", "La Prueba de la Penumbra", "Al suroeste del Claro, la Penumbra dejó un círculo de raíces muertas. Su piedra guarda una prueba.", [
		_step(O.REACH, &"dusk", 1, "Ve al círculo de la Penumbra (suroeste del Claro)"),
		_step(O.REACH, &"dusk_won", 1, "Supera la Prueba: cinco oleadas (nivel 10 o más)", [
			[L, "Esa piedra oscura… Si la tocas, la Penumbra mandará todo lo que le queda. Ve con nivel 10, al menos."],
		]),
	])
	dusk.chapter = 1
	dusk.kind = QuestData.Kind.REGION
	dusk.giver = L
	dusk.auto_start = false
	dusk.prerequisites = [&"r1_heart"] as Array[StringName]
	dusk.intro = _lines([
		[L, "El bosque ha vuelto a brillar… pero noto un frío al suroeste del Claro, donde nadie va."],
		[L, "Es la Penumbra. Lo que queda de ella se ha juntado en un círculo de raíces muertas. ¿Vamos a ver?"],
	])
	dusk.outro = _lines([
		[L, "¡Se acabó! Ni una sombra queda en el círculo. Ahora sí que este bosque es libre."],
	])
	dusk.reward_xp = 300
	dusk.reward_gold = 220
	quests.append(dusk)

	# v0.82.0: el Draco semanal (WeeklyBoss). Lumo siente un latido bajo el norte; Rama
	# cuenta la leyenda de los Dracos Guardianes y Sefi marca la Hondonada del Draco.
	var N := StorySpeakers.NOCTRA
	var dragon := _quest(&"r1_dragon", "El latido bajo el templo", "Desde que el bosque florece, Lumo siente un latido lento bajo la tierra, al norte.", [
		_step(O.TALK, R, 1, "Pregunta a la Abuela Rama por el latido"),
		_step(O.TALK, S, 1, "Pide a Sefi que busque la entrada", [
			[R, "Así que lo has sentido… Escucha, pequeño farol. Los Lumenari no sólo guardaron cristales."],
			[R, "Bajo cada uno criaron un Draco Guardián. Mientras el Draco soñaba, su sueño era el cerrojo que tenía dormida a la Noche."],
			[R, "Cuando la Penumbra se escapó, los Dracos la soñaron. El nuestro es Sylvaryn, el Draco de Musgo."],
			[R, "Sefi conoce cada raíz del norte. Pregúntale por la Hondonada del Draco."],
		]),
		_step(O.REACH, &"dragon_lair", 1, "Entra en la Hondonada del Draco (al norte, pasado el canal)", [
			[S, "¿La Hondonada del Draco? Creía que era un cuento… Pero desde que el bosque florece, las raíces del norte se han abierto."],
			[S, "Te la marco en el mapa: sube por la senda del escarpe, pasa el canal y sigue hasta la pared de raíces."],
		]),
		_step(O.DEFEAT_BOSS, &"sylvaryn", 1, "Calma a Sylvaryn, el Draco de Musgo", [
			[L, "Ahí, enroscado entre las raíces… Sylvaryn. Respira gris: la Marea lo tiene."],
			[L, "No hay que matarlo: hay que calmarlo. Ojo con la cola y con su aliento de esporas. Y si echa a volar, ¡mira el suelo!"],
		]),
	])
	dragon.chapter = 1
	dragon.kind = QuestData.Kind.REGION
	dragon.giver = L
	dragon.auto_start = false
	dragon.prerequisites = [&"r1_heart"] as Array[StringName]
	dragon.intro = _lines([
		[L, "¿Lo notas? Bajo los pies… un latido lento, enorme. No es el Corazón: es otra cosa."],
		[L, "Viene del norte, de debajo del templo. La Abuela Rama sabrá qué duerme ahí."],
	])
	dragon.outro = _lines([
		[L, "Se ha calmado… y ha soltado escamas limpias, verdes como hojas nuevas."],
		[N, "No le duele a él. Me duele a mí, a través de él."],
		[L, "¿Esa voz…? Ya no está. Bram sabrá qué hacer con las escamas: con ellas puede mejorar tu arma del Bosque."],
		[L, "Sylvaryn volverá a soñar gris cada semana, cuando suba la Marea. Y aquí estaremos."],
	])
	dragon.reward_xp = 400
	dragon.reward_gold = 200
	quests.append(dragon)

	# --- Capítulo 2 (fase D): la llegada a las Dunas Doradas -----------------------------
	# Con el Cristal de Vida se abren Dunas y Picos (docs/STORY.md §6.2). De momento sólo
	# está construida la llegada a las Dunas: la caravana de Tamsa atrapada por la tormenta.
	var dunes := _quest(&"r2_arrival", "El sol que se enfría", "Un portal dorado se ha encendido en el altar de la Plaza. Al otro lado, una caravana pide ayuda.", [
		_step(O.REACH, &"dunes", 1, "Cruza a las Dunas Doradas desde el altar de portales"),
		_step(O.TALK, T, 1, "Habla con la caravanera", [
			[L, "¡Uf, qué frío para ser un desierto! El sol está ahí… pero no calienta."],
			[L, "Mira, una caravana medio hundida en la arena. ¡Y alguien junto a los carros!"],
		]),
	])
	dunes.chapter = 2
	dunes.prerequisites = [&"r1_heart"] as Array[StringName]
	dunes.intro = _lines([
		[L, "¿Has visto el altar de la Plaza? Con el Cristal de Vida han despertado dos pilares más: uno dorado y uno azul."],
		[L, "El dorado lleva a las Dunas Doradas. El azul, a los Picos de Cristal… pero ese aún está helado."],
		[L, "Toca el arco del altar y elige las Dunas en el mapa. ¡Vamos!"],
	])
	dunes.outro = _lines([
		[T, "¡Un farol! Por las dunas benditas, una luz de verdad…"],
		[T, "Me llamo Tamsa. Llevábamos agua y semillas al oasis grande cuando nos alcanzó una tormenta gris."],
		[T, "Desde entonces el sol no calienta, los pozos se secan y la arena se traga los carros. Mis camellos no quieren dar un paso."],
		[L, "Es la Penumbra. Aquí también se ha llevado el color… y el calor del Cristal del Sol."],
		[T, "Si vas a buscarlo, no irás sin compañía, farolito. Pero hasta que amaine el viento, ni la caravana puede moverse."],
		[L, "Volveremos en cuanto el viento lo permita. ¡Aguanta, Tamsa!"],
	])
	dunes.reward_xp = 160
	dunes.reward_gold = 90
	quests.append(dunes)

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
