# BRILLORIA — Hoja de ruta

## MVP (TASK 001) — etapas

| Etapa | Contenido | Estado |
|---|---|---|
| 1. Fundamentos | Proyecto Godot (Mobile, horizontal), carpetas, entrada, datos de armas, fusión atómica, tests headless | ✅ |
| 2. Arena y jugador | Arena decorada con límites, caballero, cámara isométrica ortográfica, joystick + WASD | ✅ |
| 3. Combate | Esquiva con resistencia e invulnerabilidad, ataque automático en arco, slime con telegrafía | ✅ |
| 4. Interfaz y efectos | HUD (vida, resistencia, nivel/XP, botón de esquiva, barras de enemigos), VFX, hitstop | ✅ |
| 5. Android | Plantillas de exportación, JDK 17 + Android SDK, `export_presets.cfg`, prueba en dispositivo real y medición de FPS | ⏳ siguiente |

## TASK 002 — Héroe y progresión ✅

Creación del héroe (personaje visual + nombre), nivel y curva de XP configurables, atributos
(Fuerza/Agilidad/Espíritu), estadísticas centralizadas, 9 talentos en 3 caminos combinables, ficha del
héroe y guardado local versionado. Ver `docs/CHARACTER.md`.

Siguiente relacionado: **guardado en la nube con cuenta de Google** (Play Games Saved Games o Firebase).
Requiere un build con Gradle, un plugin nativo y registrar el juego en Play Console.

## TASK 003 — Armas y habilidades ✅

Cuatro armas que se juegan distinto (espada y escudo, mandoble, dagas dobles, bastón arcano): combo con
remate, movilidad al atacar, pasiva, habilidad secundaria y principal, rodar más suave, daño mágico y energía. Se eligen en
la ficha (pestaña Armas) y el arma equipada se guarda. Ver `docs/WEAPONS.md`.

Siguiente relacionado: **arco** (segunda tanda), equilibrado tras probar en el móvil.

## v0.5.0 — Control manual y enemigo a distancia ✅

- Botón de ataque (sin ataque automático) con rodar, secundaria y principal en arco encima.
- Los disparos (bastón y enemigos) se detienen en rocas, columnas y muros.
- Nuevo enemigo: **hongo lanzaesporas**, mantiene la distancia, apunta con aviso y dispara.
- Animación más viva: estelas de arma, squash/stretch al golpear, polvo y aterrizaje al rodar.

## Animación articulada ✅

- Héroe con cintura, codos y rodillas; `AnimationPlayer` + `AnimationTree` (locomoción en 8
  direcciones, ataques del torso mientras se corre, acciones de cuerpo entero, muerte).
- Golpes con carga, impacto sincronizado con el daño e inercia; pausa y sacudida según el peso del arma.
- Enemigos con rebote elástico al recibir golpes y muertes propias (charco del slime, sombrero del hongo).
- Botones de acción más separados (sus zonas táctiles ya no se solapan).

## v0.7.0 — Héroes KayKit ✅

- Seis personajes con esqueleto (KayKit, CC0) a elegir al crear el héroe: Caballero, Pícara,
  Bárbaro, Explorador, Arcanista y Sombra. Las partidas anteriores conservan su aspecto.
- Animaciones de KayKit por arma y habilidad, con el impacto encajado en el instante del daño;
  golpes de cuerpo entero cuando el héroe está parado.
- Slime: destello blanco más fuerte al recibir golpes y muerte en gotas que salpican el suelo.

## v0.7.1 — Rendimiento y voltereta ✅

- Vuelve la voltereta al esquivar (giro completo sobre el centro del cuerpo).
- Menos tirones: 60 FPS fijos y 3D a menor resolución en móvil, precalentamiento de shaders,
  imágenes residuales sin hornear mallas y HUD que sólo se redibuja al cambiar.
- Panel de rendimiento (pulsación larga en el contador de bajas) que apunta cada tirón y su causa.

## TASK 004 — HUD de exploración y combate ✅

- Zonas dentro de la zona segura del móvil (cámara frontal, esquinas) y escala para tabletas.
- Panel del héroe con retrato, nombre, nivel y XP; vida, resistencia y energía abajo a la izquierda.
- Minimapa orientado como la cámara, botón de menú (pausa; secciones futuras marcadas «Próximamente»)
  y objetivo activo que se contrae.
- Enemigo seleccionado arriba al centro; barra de jefe, avisos de botín y botón de interacción
  preparados. Ver `docs/HUD.md`.

## TASK 005 — Maestría de arma ✅

- Maestría 1–5 por tipo de arma: sube golpeando y derrotando enemigos con ella.
- En maestría 3, una variante elegible de la habilidad secundaria de cada arma (Doble embestida,
  Tierra quebrada, Danza eterna, Éter fragmentado).
- Anillo de maestría y selector en la pestaña Armas; cinta en el HUD y rombo en el botón.
- Guardado formato 3 con migración. Punto único de multiplicador para los orígenes.
- Pendiente (ver `docs/PROGRESSION.md`): variantes de la habilidad principal y en maestría 5,
  orígenes con su arma afín.

## v0.9.0 — Ajustes del HUD tras probarlo en el móvil ✅

- Vida, resistencia y energía arriba junto al retrato; la XP, anillo alrededor del retrato.
- Arriba al centro sólo subjefes y jefes; los demás enemigos, barra sobre la cabeza.
- Botón de menú fiable (se ignoran los clics emulados de Android) y con zona táctil mayor.
- Mapa grande al tocar el minimapa o desde el menú.

## Identidad: BRILLORIA ✅

- Nombre visible **Brilloria** (el paquete sigue siendo `com.projectaether.game`, así que las
  actualizaciones y partidas guardadas en Android siguen funcionando).
- Icono y arte de carga a partir del arte original del proyecto (`assets/branding/source/`):
  `tools/branding/render_icons.gd` genera los PNG de icono (normal y adaptativo de Android) y el splash.
- Pantalla de carga (`LoadingScreen`) sobre la ilustración del portal: se ilumina y se encienden los
  seis cristales con el progreso real de la carga.
- Historia documentada en `docs/STORY.md` (pendiente de aprobar antes de implementar la campaña).

## v0.11.0 — Ajustes y vibración ✅

- **Ajustes** desde el menú (`SettingsScreen`), guardados en `user://settings.cfg` (`GameSettings`),
  aparte de la partida:
  - volumen de música y efectos (buses `Music` y `SFX`, listos para cuando haya audio);
  - vibración (permiso `VIBRATE` de Android): al recibir daño, esquivar, derrotar a un élite o jefe
    y subir de nivel, con una separación mínima para no zumbar sin parar;
  - números de daño sí/no, calidad gráfica baja/alta (resolución 3D) y contador de FPS.
- **Borrar partida** con confirmación: borra el héroe y vuelve a la creación; los ajustes se quedan.
- El permiso de vibración cambia el APK: esta versión se instala como APK, no como parche.

## v0.12.0 — Sonido ✅

- Sistema de sonido por eventos (`Sfx`, `SoundBank`): efectos por el bus SFX y música por Music.
- 44 efectos CC0 de Kenney (combate, progreso, interfaz) y dos pistas CC0 (carga y juego) con
  fundido entre ellas. Va como parche: no cambia el APK.
- La pantalla de carga espera al botón **Comenzar** en lugar de entrar sola.
- **Afinidad de clase:** cada clase da +25 % de experiencia de maestría con su arma (Caballero:
  espada y escudo; Bárbaro: mandoble; Pícara y Sombra: dagas; Arcanista: bastón; Explorador: arco,
  cuando exista). Se explica al elegir la clase.

## v0.13.0 — Inventario y equipamiento (fase 1) ✅

- Seis ranuras: arma, casco, pechera, botas, anillo y amuleto (`GearSlot`). Diez piezas de
  armadura y accesorios (`ArmorData`, `resources/items/armor/`) que sólo dan estadísticas; la
  calidad (común → legendaria) las multiplica.
- **Equipo** en la ficha (y «Inventario» en el menú): el héroe con sus ranuras, la mochila
  (30 huecos) y el detalle del objeto con la comparación frente a lo puesto (▲ mejora, ▼ empeora).
  Las armas ya sólo se cambian aquí; la pestaña Armas queda para maestría y variantes.
- El héroe empieza con el arma afín de su clase, túnica y botas. Mientras no haya botín, la
  mochila trae un **suministro de prueba** (las demás armas y piezas de varias calidades).
- **Aspecto:** el modelo no cambia de piezas, pero capa, casco/sombrero, ropa y piernas se tiñen
  con el color de la calidad; épico y legendario brillan un poco (`GearLook`).
  (Sustituido en v0.37.0 por el equipo visible: cada pieza cambia la forma; la calidad no tiñe.)
- Guardado formato 4: `inventory` en el perfil; las partidas anteriores reciben el equipo inicial
  y conservan su arma.

## v0.14.0 — Bases del equipo ✅

Diseño completo acordado en `docs/EQUIPMENT.md` (sin estadísticas aleatorias: afinación elegida).

- Ocho ranuras: arma, casco, pechera, **guantes**, **pantalones**, botas, **collar** y anillo.
  Cuatro piezas nuevas (guantes de cuero y de duelista, pantalones de viaje, grebas de hierro).
- Calidad **Mítica**. La calidad ya sólo suma +10 % por grado a la base (antes hasta ×2,8).
- **Nivel de objeto**, independiente de la calidad: las estadísticas principales crecen un 8 % por
  nivel (las armas, con su `damage_per_level`). Se subirá en la forja.
- **Huecos de afinación** según la calidad (0/1/2/2/3/3) y qué se puede afinar en cada ranura
  (`GearTuning`). Se ven en el detalle del objeto; se rellenan en la forja (paso 3).
- Las partidas de la v0.13.0 conservan todo («amulet» pasa a Collar) y reciben las piezas nuevas.

## v0.46.0 — Sistema de personaje: atributos, ramas por arma, habilidades, sets y el arco

- Cuatro atributos: **Fuerza, Agilidad, Intelecto** (antes Espíritu) y **Vitalidad** (nuevo). 3 puntos
  por nivel desde el 1; **nivel máximo 80** (240 puntos). Reinicio gratis.
- **Daño 80/20** por arma (`WeaponScaling`): espada y escudo FUE/VIT, mandoble FUE/AGI, dagas AGI/FUE,
  bastón INT/VIT. El crítico y la precisión siguen al atributo de crítico del arma.
- **Tramos**: completo hasta 40, al 70 % hasta 70 y al 40 % después.
- Nuevos efectos: la Vitalidad da vida, defensa y resistencia (y regeneración o aguante según el
  arma); la Fuerza, algo de vida e **impacto** (empuje y aturdimiento) con espada y mandoble; la
  Agilidad, **evasión** (rodar más barato y más invulnerable) y movimiento con dagas; el Intelecto,
  **maná** (antes «energía») y **enfriamientos** más cortos, y efectos y utilidad con el bastón.
- La ficha muestra cuánto pesa cada atributo en el arma puesta.
- Las partidas de prueba no se migran: los puntos de Espíritu se devuelven al cargar.
- **Ramas de talentos por arma** (42 puntos; al nivel 80 hay justo una): pasivos que sólo valen con su
  arma, nodos generales para cualquier arma y nodos que piden atributos. Puntos sólo en niveles pares
  (+1 en el 40 y el 80). Los talentos antiguos desaparecen (las partidas de prueba recuperan los puntos).
- **15 habilidades nuevas**, tres por arma, que se desbloquean en su rama: 3 estándar y 2 ultis por arma.
  Ranuras fijas estándar / ulti y elección por arma.
- La maestría refuerza todas las habilidades de su arma (+5 % por nivel).
- El arma sólo se cambia fuera de combate; reiniciar talentos o atributos y cargar sets, en la Plaza.
- **Sets**: hasta 5 con nombre (atributos, talentos, habilidades, arma y armadura).
- **El arco**: Arco de cazador con Lejanía, Disparo perforante y Lluvia de flechas, y su rama. El
  Explorador ya tiene afinidad y empieza con él. Sin clips de arco propios (se reutilizan otros).

## v0.46.1 — Pulido del arco

- El arco se ve como arco: en la mano derecha, vertical, más grande y con la cuerda visible desde la
  cámara del juego.
- Flechas con forma de flecha (astil, punta y plumas) en el ataque, el Disparo perforante y la Flecha
  de escarcha.
- **Lluvia de flechas**: aviso en el suelo durante el lanzamiento y 12 flechas que caen al impactar.
- Sonidos propios del arco: tañido de cuerda al disparar y golpe seco de flecha al impactar.

## v0.45.0 — Capítulo 1 (C3): el santuario, el Ciervo de Ceniza y el Cristal de Vida

- Tras encender las tres hogueras se abre el **arco del santuario** al norte del bosque
  (_El santuario dormido_). El santuario (`SanctuaryBuilder`) tiene tres salas en fila:
  - **Atrio**: dos sellos de piedra que se encienden con el farol (con una guardia de apagados);
    queman la primera puerta de raíces de Penumbra.
  - **Sala del Rey**: el Rey Limo despierta al entrar (subjefe); al caer se abre la segunda puerta.
  - **Corazón**: el **Ciervo de Ceniza** (`StagAI`, `StagAnimator`, `StagModel`). Escarba y marca
    su carga con una franja roja: embiste en línea recta, así que hay que rodar hacia un lado. Si
    se estrella contra un pilar o un muro queda aturdido. También barre con la cornamenta de cerca
    y, a media vida, se enfurece: dos cargas seguidas y un pisotón en área.
- Al vencerle sube el **Cristal de Vida** de su altar; al tomarlo, vuelta al bosque. Llevárselo a la
  Abuela Rama (_El bosque florece_) extiende el color por todo el bosque, Rama recupera su vigor
  y se alcanza el hito `chapter1_done`: se abren los **portales**. En el bosque restaurado los
  enemigos vuelven a tener color.
- Logro «Derrota al Ciervo de Ceniza» (+30 gemas) y el Ciervo en el códice. Sellos, puertas y
  progreso del santuario se guardan.

## v0.44.0 — Capítulo 1 (C2): Pip, Sefi y el reto de Lumo

- **Pip** (`ForestNpcModel`): duendecillo con farol en el claro central. _Las luciérnagas de Pip_:
  recoger 6 luciérnagas apagadas repartidas por el bosque (se recogen al pasar) y llevárselas.
  Recompensa: su farol se enciende, vuelven las luciérnagas al bosque y unas acompañan al héroe.
- **Sefi**, la lechuza cartógrafa. _El atajo de Sefi_: mirar por el catalejo del mirador del oeste
  y apartar las zarzas de Penumbra que cierran el atajo hasta el portal. Abre el **mapa grande**.
- **Reto de Lumo** _Danza sin rasguños_ (tras la primera hoguera): usar la habilidad principal y
  derrotar a 3 apagados seguidos sin recibir daño (si te tocan, vuelta a empezar). Da maestría
  del arma que lleves (`QuestData.reward_mastery`).
- Las misiones de región empiezan al hablar con su vecino; una «!» dorada marca quién tiene algo.
  Luciérnagas recogidas, atajo abierto y misiones se guardan.

## v0.43.0 — Capítulo 1 (C1): el Bosque Esmeralda y las tres hogueras

- **Viaje Plaza ↔ Bosque**: el lugar se guarda en la historia (`StoryProgress.location()`, banderas
  en `profile.story.flags`) y la escena se construye según él. Portales de piedra (`PortalArch`):
  el verde de la Plaza se enciende con el capítulo; el del bosque devuelve a la Plaza.
- **Bosque Esmeralda** (`ForestBuilder`, sobre la base del claro): más grande, gris por la
  Penumbra, con arboledas, claros y caminos; enemigos apagados.
- **Abuela Rama** (`RamaModel`): árbol anciano con cara; sus hojas reverdecen con cada hoguera.
- **Tres hogueras grises**, cada una con su guardia: al caer, el farol la enciende; llama dorada,
  flores y el color vuelve a su zona en una onda. La Penumbra admite ahora hasta cuatro focos.
- Misiones: _El bosque que no respira_ (ir al bosque y hablar con Rama) y _Raíces sin savia_
  (encender las tres hogueras). Las hogueras encendidas se guardan.
- Textos largos del botón de interacción se encogen para caber.
- **Arreglo — bloqueo al cruzar el portal del prólogo**: la misión de Bram empezaba en el mismo
  instante del fundido; su diálogo pausaba el juego, el fundido se detenía y la cortina (invisible)
  no dejaba tocar la pantalla. Ahora el fundido no se para con pausas, no bloquea toques y la
  presentación de una misión que empieza al cambiar de lugar se cuenta al llegar.
- **Campo de entrenamiento sólo con muñecos**: fuera la piedra del desafío y las oleadas; en la
  Plaza nunca salen enemigos ni jefe. Golpear los muñecos muestra el daño y el daño por segundo,
  pero no da experiencia, maestría ni nada más.

## v0.42.0 — La Plaza del Corazón y el campo de entrenamiento ✅

- La antigua arena es ya la **Plaza del Corazón**: tranquila al llegar (sin oleadas), con el
  Corazón de Brilloria dorado sobre su santuario.
- **Campo de entrenamiento**: tres muñecos de paja que no atacan ni caen (vida mínima 1), se
  tambalean con los golpes y, tras una tanda, muestran el daño total y por segundo; balas de
  paja, armero y la **piedra del desafío**.
- La piedra empieza y termina el **entrenamiento**: oleadas de enemigos y, tras 15 bajas, el Rey
  Limo (como la arena de antes). Con el jefe en pie no se puede parar; al terminar se retiran
  los enemigos sin contar como bajas.

## v0.41.0 — Primera luz: el color vuelve al claro ✅

- **Penumbra en el sombreador** (`shaders/penumbra.gdshaderinc`, incluido en `toon` y `ground`):
  `penumbra` apaga el color y `restore_center` / `restore_radius` lo devuelven en una onda con un
  frente dorado. Con `penumbra = 0` (arena, personajes) no se calcula nada. El claro usa
  materiales propios, así que sólo se apaga su decorado y su suelo.
- **Primera luz**: al vencer a la Raíz, una chispa sale de ella y vuela al farol del Viajero; desde
  ahí el color se extiende por el claro (4 s), florecen flores, vuelven las luciérnagas, se va la
  ceniza y el charco de Penumbra, y al final se enciende el portal. Lumo habla después.
- Volver a entrar tras vencer a la Raíz: el claro ya está restaurado.

## v0.40.0 — Prólogo: claro del portal y Raíz Apagada ✅

- **Raíz Apagada**, jefe del prólogo con aspecto propio hecho por código: golpe de brazos,
  raíces bajo el jugador y túnel bajo tierra, todo con aviso en el suelo; furia a media vida.
  Piezas fijas unidas por color (14 mallas en total). Ver `docs/STORY.md` §9.
- **Claro del portal** (`ClearingBuilder`, hereda de `ArenaBuilder`): bosque de ceniza, árboles
  secos, portal de piedra y guarida de la Raíz. Un héroe nuevo empieza aquí (`StoryProgress.in_prologue()`);
  `main.gd` cambia el guion del nodo `Arena` antes de construirlo, así que es la misma escena.
- **Enemigos apagados**: Limo apagado, Hongo apagado y el subjefe **Guardián de gel** (ELITE).
- **Misiones del prólogo** (sustituyen a la cadena de prueba de la arena): *La llegada* (derrota a
  3 apagados, usa el truco del arma), *El guardián de gel*, *La Raíz Apagada* y *Hacia el
  Corazón* (cruzar el portal reavivado: fundido y llegada a la Plaza, donde Lumo manda a ver a Bram).
  Mientras hay un jefe del prólogo no aparecen más enemigos; tras la Raíz, el claro queda en calma.
- Partidas: las anteriores a la historia van a la Plaza; quien acabó la cadena de la arena
  (v0.39.0) también; quien la dejó a medias empieza el prólogo sin perder lo abierto.

## v0.39.0 — Fase A de la historia, sonido de armas y mochila en dos secciones ✅

- **Misiones en datos** (`scripts/story/`): `QuestData` (pasos en orden, requisitos, diálogos de
  entrada y salida, recompensa de XP y oro, hitos), `QuestObjective` (derrotar, jefe, usar
  habilidad, hablar…), `DialogueLine`, `QuestCatalog`. Se generan con
  `tools/story/make_quests.gd`.
- **`StoryProgress`** (en `CharacterProgression.story`, guardado en `profile.story`, formato 8):
  misiones activas y completadas, contadores, hitos alcanzados y diálogos vistos. Las misiones
  automáticas empiezan solas al cumplir sus requisitos.
- **Funciones por hitos** (`StoryFeatures`, `docs/STORY.md` §13): un héroe nuevo empieza con
  moverse, atacar y esquivar; Lumo abre el resto (habilidades, equipo, atributos y talentos,
  forja, afinación, fusión, Códice, conjuntos, tienda, venta rápida, mapa). El menú sólo enseña
  lo abierto; las pestañas y modos cerrados salen con candado. **Las partidas anteriores tienen
  todo abierto.**
- **Diálogos** (`DialogueBox`): conversaciones con retrato que pausan, y comentarios de Lumo que
  no detienen el juego. **Misiones** en el menú (`QuestLog`).
- **Sonido de armas**: espada, dagas y crítico del mandoble con sonidos propios sintetizados (antes,
  un cuchillo cortando y un puñetazo del pack de Kenney). El tajo llega a su máximo justo antes del
  golpe y el impacto lo apaga (−30 dB, antes −12): ya no se mezclan.
- **Mochila en dos secciones**: «Equipo y armas» (lo de siempre) y «Materiales», agrupados en
  Mejora (mineral, gel, esporas) y Ascenso (esencias de jefe, fragmentos), con cantidad y para qué
  sirve cada uno. La fila de arriba sólo muestra oro y gemas (`MaterialData.group`).
- **Cadena de prueba en la arena** (hasta que llegue el prólogo): *Despierta, Viajero* (derrota
  3 enemigos y usa la habilidad → golpe fuerte), *La corona de gel* (el Rey Limo aparece al
  empezarla → atributos, talentos, forja y mapa) y *La forja de Bram* (hablar con Bram, marcado
  en el minimapa).

## v0.38.0 — Sexo y cara en la creación ✅

- **Creación**: además de la clase se elige **sexo** (Hombre / Mujer) y **cara**. Caras de KayKit:
  Rubio, Barbudo y Bigote (hombre), Pelirroja (mujer) y Pelo largo (los dos). Mientras no se
  elija cara, sigue a la de la clase. Se guarda en el perfil (`face`); las partidas anteriores
  conservan la cara de su clase.
- **Nombre de clase según el sexo**: Caballero/Caballera, Bárbaro/Bárbara, Explorador/Exploradora,
  Pícaro/Pícara, Arcanista (`HeroAppearance.female_name`, `name_for`, `compose`).
- **Capuchas con la cara elegida**: de la cabeza encapuchada sólo se usa la tela (triángulos
  verdes de la textura, inflados hacia fuera); bajo ella la cara se recorta (fuera el pelo) y se
  adelanta un poco, igual que la máscara (`Wardrobe.hooded_face`).

## v0.37.0 — Equipo visible, ropa de clase y sonido del mandoble ✅

- **El equipo se ve puesto** (`Wardrobe`, `ArmorData.look` / `dye`): cada prenda viste su zona del
  héroe con piezas de los personajes KayKit, que comparten esqueleto. Casco (yelmo, gorro de
  oso, sombrero, capucha), torso (cuerpo y capa), guantes (brazos), pantalones y botas (las
  piernas de KayKit se parten por los pesos del esqueleto: pie y resto). El collar es un
  colgante en el pecho y el anillo, una gema en la mano. Del personaje elegido sólo queda la
  cara; con la ranura vacía se ve ropa sencilla.
- **Sin color por calidad**: cada pieza tiene su forma y su tinte propio (los conjuntos: piedra
  azulada, duelista carmesí, eterista turquesa). El tinte (shader toon, `dye`) no toca la piel.
- **Ropa inicial de clase**: cada clase empieza con piezas comunes reales de su estilo
  (`StarterKit.OUTFITS`, 24 piezas nuevas): escudero, pieles, aprendiz, explorador y pícara.
  Se ven en la creación de héroe y se cambian por otras. Las partidas anteriores reciben la
  suya (puesta donde no haya nada; si no, en la mochila).
- **Pícara y Sombra, una sola clase**: «Pícara» con el aspecto de la Sombra (su capucha y su
  máscara son la ropa inicial). Las partidas de Sombra pasan a Pícara.
- **Armario de pruebas** (`StarterKit.test_wardrobe`): mientras se prueba, la mochila trae
  una pieza de cada armadura y arma. Hay que apagarlo antes de abrir el juego al público.
- La Diadema del eterista pasa a **Sombrero del eterista** (icono de sombrero nuevo).

Sonido:

- **Mandoble**: soplido más grave (banda de 160–520 Hz) con un retumbo sub debajo y final
  limpio, y **golpe propio en capas** alineadas: clic seco, cuerpo medio y peso grave (sub de
  80 a 40 Hz). 3 variantes de cada uno.
- **Mezcla tajo + impacto**: al sonar un impacto, la cola del tajo que siga sonando baja 12 dB
  en 50 ms (`SoundEvent.duck_prefix` / `duck_db`), así no se emborronan. Tajos e impactos
  varían también de volumen (`volume_jitter`, ±1,5 dB) además de tono, para que no cansen.
  Referencias: capas de impacto (transitorio + cuerpo + grave) alineadas al contacto, tajo
  corto que no domine, y variación de tono y volumen entre repeticiones.

## v0.36.0 — Sonidos por arma y extras de habilidad ✅

- **Cada arma suena distinta** al atacar y al golpear: el **mandoble** con un soplido grave y
  golpes pesados (crítico metálico), las **dagas** con tajos rápidos y agudos y golpes ligeros,
  y el **bastón** con un lanzamiento mágico (barrido de tono y chispas) y un impacto sordo con
  campanillas. La espada conserva los de siempre.
  - `Sfx.play_weapon(id, familia)` busca `id_familia` (p. ej. `hit_staff`) y si no existe usa el
    genérico. `SoundEvent.pitch` da el tono base de cada evento.
  - Los sonidos del bastón y el soplido del mandoble se **sintetizan** con
    `tools/audio/gen_weapon_sfx.py` (sin descargas); el resto reutiliza los de Kenney con otro tono.
- **Brillo del arma** al preparar una habilidad: la mano del arma (y la segunda daga) se tiñe del
  color de la habilidad y suelta chispas (`HeroModel.glow_weapon`).
- **Golpes de habilidad** más visibles: destello blanco más largo y un rebote del enemigo
  (`deal_damage(..., from_skill)` → `Enemy.take_hit(..., skill_hit)`).

## v0.35.0 — Tormenta arcana: runas y cometas ✅

- Al lanzarla, un **círculo de runas** violeta gira bajo el héroe hasta que cae el último
  meteoro (el sello del Salto del Juicio, sin el rayo y girando más rápido:
  `JudgmentSealFX.spawn(..., beam, spin_speed)`).
- Los meteoros son **cometas**: cuerpo toon con contorno (como el orbe de la Esfera) y una
  **cola** en cono, y bajan **en diagonal** para que su trayectoria se vea desde la cámara
  cenital (`DelayedBlast`).

## v0.34.0 — Esfera de Éter: brillitos ✅

- La estela en cono (sólo se veía a ratos) se cambia por **brillitos**: estrellas de cuatro
  puntas que salen por detrás del orbe, titilan y se apagan, y viajan **con** él (no se
  quedan por donde pasa). Un emisor de 14 partículas por orbe.
- `CombatFX.shrink_curve()` comparte la curva que encoge las partículas.

## v0.33.0 — Esfera de Éter: orbe con anillos ✅

- El orbe tiene **cuerpo toon** (como slimes y setas) con brillo, **contorno de tinta**,
  **dos anillos** inclinados que giran en sentidos contrarios y una **estela** en cono que se
  afina hacia atrás y se recoge cuando el orbe desaparece (`EtherOrbFX`). También los
  fragmentos del «Éter fragmentado».
- `MagicProjectile.dim_glow` / `trail_sparks`: el orbe vestido apaga el halo aditivo y las
  chispas (lo dejaban en una mancha blanca sobre la arena). Los disparos normales no cambian.

## v0.32.0 — Ejecución: humo, tajos y remate rojo ✅

- **Humo violeta** donde desaparece y donde aparece, con un **rastro** recto entre ambos.
- Cada puñalada dibuja un **tajo** sobre el objetivo con un ángulo distinto; la última, una
  **cruz** más grande. Si el objetivo está malherido (bonus de daño), tajos y cruz son
  **rojos**, y el remate congela un instante y sacude la cámara.
- Los tajos (también los de la Danza) tienen forma de hoja con **contorno de tinta** y se
  dibujan por encima del enemigo, así se leen sobre su destello blanco.
  Colores: `ExecutionSkill.fx_color` / `execute_color`.

## v0.31.0 — Danza de sombras: recorrido y cortes ✅

- El recorrido de todas las acometidas queda dibujado como una **línea quebrada morada**
  (tinta ancha y núcleo brillante, más fina en la cola) que se apaga al acabar.
- Cada enemigo atravesado recibe un **destello en cruz**: dos tajos de frente a la cámara,
  uno tras otro (`ShadowDanceFX`). Color: `ShadowDanceSkill.fx_color`.

## v0.30.0 — Embestida: frente de escudo ✅

- Durante la carga: un **frente de energía** curvo por delante (franjas que corren), el
  **escudo brilla**, **imágenes residuales** azules y **polvo** que salta de los pies
  (`ShieldBashFX`, `CombatFX.kick_dust`, `HeroModel.glow_offhand`).
- Cada choque estampa un **emblema de escudo** de frente a la cámara que se abre y se apaga.
  En «Doble embestida» cada carga tiene su propio frente. Color: `ShieldBashSkill.fx_color`.

## v0.29.0 — Salto del Juicio: sello ✅

- Al saltar, una **marca dorada** en el suelo indica dónde caerá y se rellena durante el salto.
- La hoja deja una **estela larga** en arco (`trail_boost`), además de las imágenes residuales.
- Al caer se **estampa un sello** (`JudgmentSealFX`, shader `seal.gdshader`): anillo doble,
  runas que giran, rayos y cruz, con borde de tinta; dura lo que el aturdimiento. Un **rayo
  de luz** fino cae del cielo y se cierra. Color propio: `JudgmentLeapSkill.fx_color`.

## v0.28.0 — Ajustes de efectos ✅

- El remolino de la Tormenta de acero tiene color propio de fuego (`SteelStormSkill.fx_color`)
  en vez del color del tajo del arma: con la Cuchilla del Rey salía verde. Las armas
  elementales podrán darle el suyo.
- **Tierra quebrada** (variante de maestría del Golpe sísmico) ya no dibuja un círculo: las
  grietas y los picos se quedan mientras el suelo daña, con brasa naranja, y en cada golpe
  de daño las grietas se avivan y los picos parpadean y botan (`GroundFissureFX.linger`,
  `pulse()`, `LingeringField` con efecto visual).

## v0.27.0 — Golpe sísmico: grietas ✅

- El Golpe sísmico deja de usar tajo y anillos: **grietas en zigzag** con línea de tinta y
  núcleo incandescente avanzan en cono por el suelo (`GroundFissureFX`), con ramas,
  **picos de roca** que brotan y se hunden al paso del frente, piedras que saltan y polvo
  que queda flotando. Anillo y polvo en el punto del golpe. Todo en una sola malla.
- Arreglo: si el jefe salía de la arena sin morir, el objetivo se quedaba en «jefe en 0»;
  ahora la siguiente baja lo vuelve a traer.

## v0.26.0 — Tormenta de acero: remolino ✅

- Primer paso de la mejora de efectos de habilidades. La Tormenta de acero deja de lanzar
  tajos sueltos: un **remolino continuo** (`WhirlwindFX`, shader `whirlwind.gdshader`) con
  dos capas de viento, espiral en el suelo con borde de tinta, polvo que gira
  (`CombatFX.dust_emitter`) y un **viento en bucle** generado por código, más el silbido
  de la hoja en cada vuelta. Crece al empezar y se deshace al acabar o si se interrumpe.
- La estela del arma dura más y es más ancha mientras gira (`SkillAction.trail_boost`).
- Los shaders nuevos se precalientan al empezar la partida.

## v0.25.0 — Códice ✅

- La pestaña «Armas» de la ficha se sustituye por el **Códice** (menú → Códice): una
  pantalla de consulta con Armas (maestría y elección de versión de habilidad), Avanzadas
  (de qué jefe salen y si ya las tienes), Conjuntos (piezas, bonos y los que llevas activos),
  Pasivas (Épica / Legendaria / Mítica) y Enemigos (vida, golpe, botín y victorias sobre jefes).
- La ficha queda en Héroe · Equipo · Talentos. El detalle de un arma en Equipo muestra su
  maestría. `CodexScreen`, `Hud.open_codex()`.

## v0.24.0 — Mochila sin límite ✅

- La mochila ya no tiene tope (antes 30): las piezas sobrantes son material de fusión.
- En Equipo: filtros por ranura, orden (calidad, nivel, nuevas) y **Venta rápida**: vende de
  golpe hasta Comunes, Poco comunes o Raras (nunca lo puesto, piezas de conjunto ni afinadas).
- **Venta al recoger** (por partida): las piezas de la calidad elegida o menor se venden solas al
  caer, salvo las de conjunto. `CharacterProgression.quick_sell` / `profile.auto_sell_quality`.

## v0.23.0 — Iconos propios por pieza ✅

- Cada pieza tiene su icono (`ItemIcon`): una forma propia (yelmo, capucha, diadema, coraza,
  cota, túnica, jubón, guanteletes, vendas, grebas, zapatillas, sello, medallón, sol…) con los
  colores de su material (cuero, hierro, tela, piedra, seda, Éter, cobre, ascuas, cristal, oro).
  La calidad va en el marco, el fondo y los puntos; las piezas de conjunto llevan su emblema y
  las armas avanzadas, una corona.
- `ArmorData.icon` / `WeaponData.icon`: cuando existan las imágenes definitivas, sustituyen al
  dibujo sin tocar código.

## v0.22.0 — Fusión por ranura y forja más clara ✅

- **Fusión:** basta con 3 piezas de la misma ranura y calidad (cualquier modelo); la base
  conserva su modelo, conjunto y afinación. Se eligen las dos que se sacrifican tocándolas.
- **Forja:** la lista se separa en «Equipado» (etiqueta PUESTO) y «Mochila (N)»; en Fusionar,
  las piezas que sirven se marcan en naranja y las elegidas llevan «USAR».

## v0.21.0 — Tres partidas y título ✅

- **Tres partidas** independientes: «Comenzar» lleva a elegir partida (héroe, personaje, nivel,
  oro y gemas de cada una, o «Nueva partida»), con borrado confirmado en la propia tarjeta. La
  partida de antes es la Partida 1. En Ajustes, «Cambiar de partida» vuelve a elegir.
  `GameSession.select_slot` / `peek_slot` / `delete_slot`, `SlotScreen`.
- **Destello del título** con un sombreador (`title_glint.gdshader`): sólo ilumina las letras,
  con núcleo blanco, halo dorado y una chispa; pasa cada ~4 s en lugar de la franja anterior.

## v0.20.0 — Gemas y cofres ✅

- **Gemas**, por ahora sólo de logros (vencer por primera vez a un jefe) y de secretos
  escondidos en la arena; cada uno una vez. Más fuentes, más adelante. Sin compras, anuncios
  ni pagos.
- **Tienda** en el menú del juego: cofres de aventurero, mágico y legendario, con sus
  probabilidades y la garantía a la vista antes de abrir.
- **Cofre del tesoro** al caer el jefe: oro, materiales y a veces un fragmento comodín. Apertura transaccional con
  semilla guardada (reiniciar no cambia el resultado).
- **Fragmento comodín:** completa la esencia que falte en la forja.

## v0.19.0 — Conjuntos ✅

- Tres conjuntos de 6 piezas (18 piezas nuevas): **Guardián de piedra** (defensa), **Filo del
  duelista** (crítico) y **Manto del eterista** (magia). Bonificaciones con 2, 4 y 6 piezas
  Épicas o mejores; cada conjunto deja una ranura libre para combinar.
- En Equipo: el conjunto de cada pieza con sus bonificaciones (las activas, en color) y los
  conjuntos que llevas bajo el héroe.

## v0.18.0 — Jefe y armas avanzadas ✅

- **Rey Limo**, jefe de la arena: llega tras 15 bajas (el objetivo cuenta las que faltan) con
  su barra grande, y vuelve cada 15 bajas más.
- Su **primera derrota** da un **arma avanzada** Épica de tu estilo; las siguientes, **Esencia
  real**. Con ella Bram **asciende** el arma a Legendaria y Mítica (sin duplicados) y puede
  **fabricar** las otras tres de la arena. Cada arma avanzada tiene su habilidad propia.
- Guardado formato 6 (`boss_kills`).

## v0.17.0 — Pasivas del equipo ✅

- Diez pasivas, una por arma, guantes, collar y anillo. Se activan desde **Épica** y se
  refuerzan en Legendaria y Mítica. Saltan al golpear, hacer un crítico, derrotar, recibir daño,
  esquivar o usar una habilidad; todas con enfriamiento y sin bucles.
- Al saltar, su nombre aparece sobre el héroe. En Equipo se ve la pasiva (o, en gris, la que
  dará al llegar a Épica) y la forja avisa de que una fusión la activa o la mejora.
- Arreglo: el oro de la cabecera de Equipo ya no se corta con cifras de tres dígitos.

## v0.16.0 — Forja de Bram ✅

- **Yunque y horno en la arena** (lado norte de la plaza, marcado en el minimapa). Cerca aparece
  el botón «Forja de Bram».
- **Mejorar** cualquier pieza hasta tu nivel, **fusionar** tres iguales (la elegida es la base:
  conserva su afinación y el nivel más alto) y **afinar** cada hueco con la estadística que
  quieras, las veces que quieras. Paga con oro y materiales (`GearForge`, `ForgeScreen`).
- Detalle de costes en docs/EQUIPMENT.md §10b.

## v0.15.0 — Cartera y botín ✅

- **Cartera** (`Wallet`): oro, gemas (aún sin uso) y materiales. Todo cobro pasa por un único
  punto que cobra todo o nada. Guardado formato 5 (`wallet`).
- **Botín al derrotar enemigos** (`LootTable`, `LootRoll`): oro, materiales propios de cada
  enemigo, Mineral de hierro y, a veces, una pieza al nivel del héroe. Avisos en el HUD (las
  piezas Raras o mejores, también en grande).
- Tres materiales: Mineral de hierro, Gel de limo y Polvo de esporas (`MaterialData`).
- **Equipo:** oro y materiales junto a la mochila, oro en la cabecera y botón **Vender**.
- Se acabó el **suministro de prueba**: los héroes nuevos empiezan con la mochila vacía (las
  partidas que lo recibieron lo conservan).

## Después del MVP (orden propuesto)

> **Siguiente (diciembre de 2026):** historia aprobada (`docs/STORY.md` §12–13): fase A hecha
> (v0.39.0) → fase B (prólogo, con la arena convertida en campo de
> entrenamiento de la Plaza del Corazón). Antes de abrir el juego al público: apagar
> `StarterKit.test_wardrobe`.

Diseño propuesto de progresión (orígenes, maestría de arma, atributos, talentos, temporadas y
monetización): ver `docs/PROGRESSION.md`.

1. **Arte definitivo de la arena**: sustituir los modelos provisionales de enemigos y escenario por
   packs CC0 (ver `ASSETS.md`). El héroe ya usa KayKit desde la v0.7.0.
2. ~~Audio~~: hecho en v0.12.0 (mejorable: pasos, sonidos propios por habilidad, más música).
3. ~~Inventario y equipamiento~~: fase 1 en v0.13.0. Fase 2: botín de enemigos (sustituye al
   suministro de prueba) y oro.
4. **Mejora y fusión**: UI sobre `WeaponUpgrade` y `WeaponFusion` (la lógica ya existe y está testeada).
   Requiere un `Wallet` (oro y materiales).
5. ~~Guardado del inventario~~: hecho en v0.13.0 (formato 4, `profile.inventory`). La fusión
   debe pasar a trabajar sobre `HeroInventory` en lugar de `WeaponInventory`.
6. ~~Habilidades especiales~~: hecho en TASK 003 (una por arma).
7. **Nuevos enemigos** (carga, escudo; el de distancia ya está) y oleadas; después mazmorras y regiones.

## v0.47.0 — Mejoras gráficas: vida y ambiente

- **Viento**: la hierba, las flores, las copas de los árboles y los arbustos se mecen.
- **Partículas de ambiente**: hojas que caen girando (otoñales en la Plaza; secas en el claro y el
  bosque marchitos, verdes al restaurarlos), ceniza y brasas en el santuario.
- **Inercia del héroe**: se inclina al arrancar y en los giros, se balancea al frenar y levanta
  polvo al correr.
- **Luz por zona**: Plaza cálida, bosque y claro frescos y verdosos, santuario gris ceniza; niebla de
  profundidad suave hacia el fondo de la pantalla.
- **Oclusión de contacto**: sombra suave en la base de árboles, rocas y columnas.

## Sin publicar — Tutoriales del prólogo en su momento

- **Problema** (medido con `tools/story/prologue_timeline.gd`, un bot que juega el claro y apunta cuándo
  pasa cada cosa y cuándo se enseña): todas las lecciones esperaban 4 s sin enemigos cerca, y en el
  prólogo los grupos y el jefe salen seguidos. El truco del arma se abría al sexto golpe (segundo 5,6) y
  Lumo lo explicaba en el 32,6, con el jefe ya muerto y junto a todo lo demás.
- **Lo que se usa peleando, en el momento** (`Guides.URGENT_FEATURES`): el truco del arma al sexto golpe
  y el golpe fuerte al llegar a nivel 2, con un enemigo a tiro (4 m): el juego se para, se resalta el
  botón y el toque lo usa.
- **Rodar, la primera vez que te pegan** (`Guides.DODGE`); la frase de llegada ya sólo cuenta moverse y
  atacar.
- **Lo que se hace en un menú, al acabar la pelea en curso**: la primera pieza y el primer nivel esperan
  1,5 s sin enemigos cerca (`CALM_WAIT`) y 4 s desde la lección anterior. Para que ese rato exista, en el
  prólogo el grupo siguiente (`EnemySpawner.stage_hold`) y el jefe (`Main._after_lessons`) esperan a que
  se cuente lo pendiente, con tope.
- **Atributos y talentos**: si esperan los dos, se cuentan juntos y con una sola guía; los talentos
  tienen guía propia cuando llegan solos (los abre el jefe). Durante la primera luz no se enseña nada;
  Lumo habla primero.

## v0.99.1 — Enemigos más ligeros

Tres arreglos de rendimiento y estabilidad que salieron al medir la v0.98.0.

- **Slime**:
  - Las cejas y la boca eran cápsulas de Godot con 64 lados (miles de triángulos en piezas
    de 3 cm). Ahora tienen 8 lados, las esferas son más ligeras y las piezas van fundidas.
  - Slime, slime tenue, guardia de gel y rey slime pasan de 13 162 triángulos a 2 090, y
    de 17 mallas a 7.
- **Ciervo de ceniza**: las piezas grandes usan la esfera media y las puntas de brasa, los
  ojos y las pezuñas una piedrecita. Pasa de 11 117 triángulos a 4 345, con el mismo
  aspecto.
- **Patas y brazos en una malla** (`ModelMerger.rig`):
  - Las piezas de pivotes distintos van a una malla con esqueleto, con un hueso por
    pivote; la animación no cambia.
  - El contorno guarda en la tangente la dirección de cada pieza suelta, así que no se
    deforma.
  - Llamadas por enemigo: lobo 19 → 7, escarabajo 22 → 7, espectro de raíz 22 → 8,
    champiñón saltarín 15 → 7 y lanzaesporas 21 → 11.
  - Pelea junto a la higuera (−40, −30): de 196 a 157 llamadas. Cascada: de unas 160 a 143.
- **Errores de RID en las pruebas**: el renderizador vacío de Godot (modo sin pantalla)
  no admite crear mallas desde otro hilo, y los trozos del bosque se generaban en hilos.
  Sin pantalla ahora se generan en el hilo principal; en el móvil siguen en hilos. El
  smoke sale limpio.

## v0.99.0 — Lomas con sentido

Los elevados de la v0.85.0 eran cajas en medio de la nada. Ahora están donde tiene
sentido que haya un repecho, y parecen terreno.

- **Sitios nuevos**:
  - **Cueva**: la cornisa del cofre sale de la pared de +Z, con el fondo metido en la roca
    del borde. Se sube por la escalera tallada desde el centro de la caverna y se baja por
    el tobogán hacia la fogata.
  - **Bosque**: la loma del claro del oeste pasa a ser un rellano de tierra caída al pie
    del escarpe entre la marisma y la cascada, con el fondo apoyado en la roca. Escalera
    de troncos al sur y tobogán al este. Su cofre pasa de `c_glade` a `c_scarp`.
- **Bordes naturales** (`TerraceBuilder`, estilos EARTH y CAVE):
  - En vez del bloque, un montículo de talud irregular y más ancho abajo, con esquinas
    redondeadas.
  - Tiene el borde de hierba (o de roca) que vuela un poco y franjas de tierra en la cara.
  - Lleva piedras al pie y clavadas en el talud.
  - En el bosque, matas, hierba y flores; en la cueva, musgo, piedrecitas y estalagmitas.
- **Suelo de arriba**: lleva manchas de color, y el suelo está gastado donde llega la
  escalera.
- **Escaleras**:
  - En el bosque son peldaños de tierra sujetos con troncos; en la cueva, losas talladas
    algo torcidas.
  - Las flanquean piedras, en vez de pretiles de caja.
- **Tobogán**:
  - Es una pendiente de tierra con los bordes algo altos y faldones que bajan al suelo.
  - Al pie tiene un derrame de tierra con piedrecitas.
  - Es más corto y empinado que la escalera (1,8–2 m frente a 2,6–3 m): se baja de un
    resbalón y no se sube.
- **La grada del templo**: sigue de losas.
- **Coste**: una loma son unas 8 llamadas de dibujo y unos 4 800 triángulos. El montículo
  y el tobogán van en una malla, las piedras y matas en otra, la hierba en otra y los
  peldaños en otra. Usa el material nuevo `ToonMaterials.terrain`.

## v0.98.0 — Menos llamadas de dibujo

La zona de la cascada pasaba del presupuesto de escena (≤ 150 llamadas de dibujo): unas
181. Casi todo eran piezas sueltas, cada una con su llamada y otra para el contorno.

- **Héroe**: las prendas que comparten material (capucha, capa, brazos, piernas, botas…)
  son una malla con una piel común (`SkinMerger`). De unas 45 llamadas a 24, en todas
  las escenas, y también en el retrato y la vista previa. Las cuatro pestañas, una malla.
- **Enemigos**: `ModelMerger` funde también piezas toon de distinto color del mismo pivote
  (el color va en el vértice). Ciervo de 25 mallas a 15, Sylvaryn de 46 a 28.
- **Triángulos**: patas, hocicos y empuñaduras finas con menos lados. Lobo de 3 370 a
  2 034 triángulos, escarabajo de 3 806 a 2 510, raíz de 3 034 a 1 738; las empuñaduras
  del héroe de 672 a 144 cada una.
- **Decorado**: la rueda del molino (de 21 llamadas a 3), las higueras (de 77 a 17)
  y los núcleos de Penumbra funden sus piezas.
- Medido (llamadas de dibujo): cascada 181 → unas 160; pelea junto a la higuera de la
  Raíz Apagada 249 → 196; Plaza 137 → 125; Dunas 110 → 98.
- Lo que aún pasa de 150 son peleas con 4–6 enemigos en pantalla: cada uno son unas 20
  llamadas (patas, cola y cabeza se mueven por separado). Bajarlo más pediría enemigos
  con esqueleto.
- Los cambios no se notan a la vista: capturas antes y después iguales.

## v0.97.1 — Sin velo amarillo

En un Galaxy S24 Ultra, a veces media pantalla del Bosque (o toda) salía de un amarillo
pálido que tapaba también al héroe, con un borde recto en diagonal. Ese borde era la
arista de la caja de las **sombras de nubes**, un `Decal` de 96 × 96 m que se proyecta
sobre todo lo que toca, personajes incluidos. En ese móvil el decal se pinta mal (el
amarillo es casi el inverso exacto del azul de la sombra), y la caja salta con el héroe:
según dónde esté, cubre parte de la pantalla o toda. Es probablemente la misma «pantalla
amarilla al entrar al bosque» de versiones anteriores, que en el ordenador nunca salía.

- Las nubes ya no son un decal: las pinta el sombreador del suelo (`cloud` en
  `ground.gdshader`, `CloudShadows.track`). Mismo dibujo y misma deriva con el viento; una
  lectura de textura por píxel de suelo, y ahora también con OpenGL.
- Ya no oscurecen el decorado ni a los personajes, sólo el suelo.
- Sin probar en ese móvil: el arreglo quita la pieza que encaja con lo que se ve, pero no
  he podido reproducir el fallo en el ordenador.

## v0.97.0 — Agua que parece agua

El río ya se veía bien; la poza de la cascada, el canal de piedra y la cortina, no:

- **La poza parecía hielo**: un anillo de espuma blanca, grueso y quebrado, sobre agua
  clara. Ahora es honda y azul casi hasta la orilla, con una espuma fina y a trozos, y
  donde cae la cascada el agua **bulle**: manchas de espuma y anillos que se abren
  (`source` y `churn` por instancia en `water.gdshader`).
- **El canal tenía vetas blancas como grietas** (la red de celdas de la espuma). Ahora
  lleva hebras de espuma que corren con el agua y es más hondo en medio que junto a las
  paredes.
- **La cortina de la cascada**: láminas y hilos que bajan a dos ritmos sobre un azul hondo
  (antes, hilos claros sobre claro, con bordes en escalera) y un labio de luz arriba, donde
  el agua salta.
- **Bruma y gotas**: discos suaves que miran a la cámara; antes eran esferas de cuatro
  caras sumando luz, que se veían como cuadrados blancos.
- La roca del acantilado junto a la cascada tapaba al héroe entero: ahora también se ve a
  través (v0.96.0).
- Pendiente: junto a la cascada la escena pasa del presupuesto (unos 112 000–122 000
  triángulos y 160–180 llamadas de dibujo). No es el agua: son el héroe, los enemigos y los
  tres PNJ de la zona; ya pasaba con la cámara de antes (unos 107 000 y 171).

## v0.96.0 — Una cámara que deja ver

La cámara veía sólo unos 6 m por delante del héroe: en un móvil apaisado lo corto es
arriba y abajo, y los enemigos que venían de ahí aparecían casi encima.

- **Se adelanta hacia donde caminas** (`IsoCamera.ahead_offset`): unos 3 m al ir hacia
  arriba o abajo de la pantalla (antes 1,4) y 2 m de lado, donde ya sobra anchura.
- **Encuadra el combate** (`framing_offset`): con un objetivo a menos de 11 m, el encuadre
  se corre hacia él (un 35 % del camino, hasta 2,6 m) para que se vean los dos.
- **Un poco más de mundo**: 12 m de alto en lugar de 11,5. Con 12,5 m el rincón más
  poblado del Bosque pasaba de 100 000 triángulos; con 12 se queda en unos 99 600.
- **Ver a través de copas y tejados**: el héroe ya no desaparece bajo un árbol. Lo que queda
  por encima de su cabeza y delante de la cámara se trama alrededor de él (patrón 4×4,
  sin transparencias). Vale para el decorado grande con contorno que comparte material.

## v0.95.0 — Muertes que se ven y habilidades con cuerpo

Revisión en el juego de las muertes de los enemigos y las 15 habilidades de maestría:

- **Muertes**: cada enemigo ya tenía su caída (el escarabajo se voltea, el lobo cae de
  lado…), pero un charco opaco del color del cuerpo, de vez y media su tamaño, aparecía al
  instante y la tapaba. Ahora el charco es sólo de los limos (son líquido); los demás, al
  terminar su caída, **se hunden en la tierra** con un poco de polvo (antes encogían a nada
  en 0,14 s) y dejan una **mancha oscura y suave** que se borra.
- **Grito de guerra**: tres ondas seguidas que empujan hacia fuera, polvo levantado y un
  golpe de cámara.
- **Nova de escarcha**: el suelo se cubre de escarcha y brota una corona de cristales de
  hielo que luego se funden.
- **Muro de escudo**: una cúpula translúcida delante del héroe que se planta y se apaga.
- **Tajo ascendente y Hendidura del titán**: el aviso es una franja con los bordes marcados
  (antes, un rectángulo plano de color) y el golpe abre el suelo: una grieta oscura y púas
  de piedra que brotan una tras otra a lo largo de la línea. La hendidura, con púas más
  grandes y una onda al final.
- **Rayo arcano**: un haz con núcleo blanco y halo de color que late con cada daño, y una
  marca bajo él (antes, un cilindro sobrebrillante que se lavaba en la hierba).
- Los efectos nuevos usan mezcla normal y colores que contrastan con la hierba clara
  (`BurstFX`, `LineFX`); `BurstSkill.fx_style` elige el de cada estallido.

## v0.94.0 — Suelos con oficio

Los interiores usan el mismo sombreador de suelo que el Bosque, sólo con otros colores: el
templo y la Hondonada del Draco se veían como una superficie lisa. `ground.gdshader` tiene
ahora `floor_detail` (todo pintado por píxel, sin texturas ni mallas: mismos triángulos y
llamadas de dibujo; apagado en calidad baja):

- **Templo (losas)**: losas de 1,6 m a hilo con junta oscura, un tono propio por losa, un
  bisel claro, alguna rota con una grieta fina y musgo en las juntas por manchas.
- **Cueva y Hondonada (cantos y musgo)**: manchas de musgo fuera de los caminos (de color
  propio: verde azulado en la cueva, verde vivo en la Hondonada), gravilla y cantos más
  claros que el suelo, para que se lean también en la cueva oscura.
- **Dunas Doradas**: algún canto suelto en la arena, fuera del camino.
- Las Dunas ya tenían sus ondas de arena; la luz por paraje no les hace falta (son un mapa
  pequeño de un solo paraje) y la luz del momento (jefe, victoria) ya les llega desde la
  v0.92.0.

## v0.93.0 — Un HUD que deja ver

En el móvil, el panel de objetivo y los avisos tapaban buena parte de la esquina superior
derecha, también en mitad de una pelea:

- **El objetivo se compacta en combate** (`QuestTracker.update_quiet`): una sola línea con
  «OBJETIVO» y el progreso («2 / 3» sigue a la vista y salta al cambiar). Al calmarse se
  vuelve a abrir, con 1,5 s de margen para no parpadear entre golpe y golpe. Un objetivo
  nuevo se ve entero 4 s aunque haya pelea. Plegarlo a mano sigue igual. El HUD lo mira
  cuatro veces por segundo (con `Player.is_in_combat`, el mismo criterio que bloquea el
  cambio de arma) y el aviso lateral se queda pegado debajo.
- **Avisos del mismo tipo juntos** (`HudNotice`): varios en cola con el mismo título (tres
  misiones nuevas a la vez) salen en uno, «Nombre y 2 más», en vez de encadenarse durante
  medio minuto.
- Tests del objetivo compacto y de los avisos juntos.

## v0.92.0 — La luz del momento

`ZoneLight` pasa a estar en todas las escenas y, encima de la luz del sitio, mezcla la del
momento:

- **Pelea de jefe**: mientras hay un jefe vivo en la barra de jefe, la luz se cierra en
  un par de segundos: las luces bajan con un deje rojizo, las sombras se enfrían, hay
  menos luz ambiente, la niebla se oscurece y sube el contraste.
- **Victoria**: al caer ese jefe, un golpe de luz dorada que se apaga en 3,5 s. Si el jefe
  se va sin caer, no hay destello.
- **Penumbra**: donde el color no ha vuelto (`ClearingBuilder.penumbra_at`, el mismo
  cálculo que `penumbra.gdshaderinc`), sombras de pizarra fría, niebla lila y más
  contraste. Antes era sólo gris plano.
- **Bruma de la Penumbra**: una docena de nubes planas, lilas y muy transparentes que se
  arrastran a ras de suelo con el viento (claro del prólogo y Bosque; en el Bosque, sólo
  donde no ha vuelto el color). Desaparece al restaurar. Apagada en calidad baja.
- **Arreglo**: editar en su sitio el `Gradient` de la gradación no llegaba a la pantalla,
  así que en la v0.91.0 la parte de la gradación de la luz por paraje no se veía (sí el
  sol, la luz ambiente y la niebla). Ahora se pone una textura nueva cuando el cambio se
  nota, como mucho cada 0,1 s.
- Test: la pelea, la victoria y la Penumbra cambian la luz en el sentido esperado.

## v0.91.0 — Cada paraje con su luz

- **Luz por paraje** (`ZoneLight`, sólo en el Bosque): el mapa tiene nueve parajes y
  tenía una sola luz. Ahora, según dónde esté el héroe, el color del sol, la luz ambiente,
  la niebla y la gradación de color van en unos dos segundos hacia el tono del paraje, y
  entre parajes vuelven al del Bosque: aldea cálida, Bosque marchito de polvo amarillento,
  Cascada fría y azulada, Claro de la higuera dorado, Hondonada verde de bruma, Cresta gris
  tibia y Ciénaga verde oscura. No toca la saturación, el brillo ni la fuerza del sol (los
  anima RestoreWave). Coste: unas asignaciones por fotograma; la rampa de la gradación se
  rehace sólo cuando cambia.
- **Lugares de referencia** en los dos parajes que no tenían nada propio:
  - **El Gran Seco** (Bosque marchito, `RegionOne.GREAT_DEADWOOD`): un árbol muerto de unos
    6 m con raíces que asoman; al volver el color florece con una copa rosa y verde.
  - **El Hito de ceniza** (Cresta de ceniza, `RegionOne.ASH_CAIRN`): tres piedras altas
    inclinadas con una losa encima y un anillo de cantos.
  - Los dos están reservados en el trazado (el decorado no planta árboles encima). Más
    altos se saldrían por arriba de la vista cenital.
- Tests: la luz de cada paraje y que los lugares de referencia caen en su paraje, fuera
  del camino y lejos del río.

## v0.90.0 — Una pradera con flores

El Bosque ya tenía hojas que caen, luciérnagas, niebla de profundidad, gradación por zona,
rayos de luz y sombras de nubes; lo que se veía plano era el suelo: hierba lisa y caminos
de bordes perfectos. Ahora `ground.gdshader` tiene un modo `meadow` (bosque y claro del
prólogo; apagado en calidad baja, en la Plaza y en las dunas):

- **Flores** pintadas en el suelo (blancas, amarillas y lilas), sólo en manchas sueltas de
  pradera. Bajo la Penumbra se ven mustias, casi del gris de la hierba.
- **Trébol**: manchas más oscuras y frías, de otro tamaño que las de tono.
- **Bordes de camino irregulares** y **guijarros** sueltos a lo largo del borde.
- Todo en el shader, sin texturas ni mallas nuevas: mismos triángulos y llamadas de dibujo
  (medido en cinco zonas del bosque). Las motas se calculan sin ramas por celda: con un
  `if` por celda, `fwidth` dibujaba una retícula.

## v0.89.0 — Disparos cargados y una Ejecución que se nota

Revisadas en el juego las diez habilidades de base, ocho ya tenían efectos propios que se
leen bien (Salto del Juicio, Golpe sísmico, Tormenta de acero, Danza de sombras, Lluvia de
flechas, Esfera de Éter, Tormenta arcana y Embestida). Flojeaban dos:

- **Disparos de habilidad** (`ShotSkill`: Disparo perforante y Andanada perforante del
  arco, Flecha helada, Flecha estelar y Abanico de cuchillas de las dagas):
  - Al cargar, una franja del color de la habilidad marca la trayectoria en el suelo y se
    ensancha y aviva; la mano chispea (`CombatFX.aim_strip`).
  - Al soltar, una estela luminosa recorre todo el alcance y se estrecha al apagarse (una
    por proyectil del abanico), con un anillo y un leve acercamiento de cámara
    (`CombatFX.tracer`). Antes sólo se veía una flecha diminuta.
- **Ejecución** (dagas, principal): misma duración y daño.
  - Una marca de sombra bajo el objetivo al fijarlo, que se cierra con la ráfaga.
  - Cortes más grandes, con motas oscuras.
  - El remate siempre pesa: cruz grande, onda, pausa y sacudida (más si estaba malherido).
- Smoke: la carga y la estela de los cinco disparos se quitan solas.

## v0.88.0 — Tajos que se ven

Al revisar los golpes en el juego, el problema principal no era la animación sino que el
tajo casi no se veía: se dibujaba sumando luz y sobre la hierba clara se lavaba.

- **Tajo visible** (`slash.gdshader`): mezcla normal en vez de suma. El cuerpo es del
  color del arma, con el filo blanco junto a la cabeza y un borde oscuro fino por fuera,
  como el contorno toon. La banda es más ancha y llena, y dura algo más (0,32 s, estela
  más larga).
- **Estela del arma** (`WeaponTrail`): también en mezcla normal, por la misma razón.
- **Remate con peso**: el tajo barre un 12 % más lejos y, en los remates que no giran,
  golpea el suelo delante (onda, polvo y un leve acercamiento de la cámara).
- **El combo siempre igual**: los clips y el lado del tajo van por el paso dentro del combo
  (`PlayerCombat.combo_step`), no por el total de golpes. Antes, desde el segundo combo, el
  primer golpe usaba el clip del segundo.
- Ya existían y no cambian: la carga antes del impacto (v0.66.0), la pausa al golpear y
  la reacción de cada enemigo al recibir el golpe.

## v0.87.0 — Enemigos que se entierran a la vista

El Champiñón saltarín y el Espectro de raíz ya no desaparecen ni aparecen de golpe al
moverse bajo tierra (`BeastAI`, `BeastAnimator`):

- **Se hunden a la vista**: tiemblan y bajan al suelo soltando terrones. La seta lo hace
  durante el aviso de «Enterrarse», que pasa de 0,3 a 0,45 s. El espectro, en un estado
  nuevo (`SINKING`, 0,4 s) en el que todavía se le puede golpear y aturdir.
- **Bajo tierra se ve por dónde van**: un montículo de tierra avanza por el suelo, con más
  polvo detrás. Si el espectro espera emboscado, el montículo es más bajo y no se mueve.
- **Marca de salida**: un anillo ocre (no rojo: salir no hace daño) se rellena donde va a
  salir. El espectro lo marca desde que empieza a hundirse; la seta, a mitad del viaje.
- **Brotan del suelo**: al salir suben con un rebote en vez de aparecer de golpe.
- Smoke: los dos se hunden, viajan con el montículo y la salida marcada, y brotan.

## v0.86.0 — Enigmas del templo con más miga

- **Bloques** (`BlockPuzzle`): cuatro bloques en vez de tres (dos pesados), cinco columnas
  y dos placas de hierro que sólo se hunden con un bloque pesado. La solución más corta
  pasa de 7 a 13 empujones, y el orden importa: los ligeros cierran el paso a los pesados.
  Las placas de hierro se ven oscuras y con bandas, como los bloques pesados.
- **Cristales** (`BeamPuzzle`):
  - Siete discos-espejo en vez de cuatro, y la luz baja en zigzag por toda la sala.
  - Dos discos están unidos a otro por un eje de bronce (se ve en el suelo): al girarlos,
    gira también el otro.
  - Sólo una de las 128 orientaciones lleva la luz al receptor.
  - Los surcos del suelo ya no dibujan el camino entero, sólo el principio y el final.
  - La última pista de Lumo hace brillar los discos que faltan por girar.
- **El mural, como decoración de otra sala**: el cuento de los símbolos (hoja, gota, sol,
  piedra) es ahora un friso de la sala de los guardianes, con guardianes tallados,
  cornisa de hojas y hiedra. Ya no está junto a las antorchas ni marcado en el mapa, y el
  objetivo señala las antorchas: hay que fijarse al pasar. Las pistas de Lumo recuerdan
  dónde estaba.

## v0.85.0 — Lomas, escaleras y una cascada que se ve caer

- **Desniveles que se pisan** (`Terrace`, `Ground`, `TerraceBuilder`):
  - Hay llanos más altos dentro de una misma zona. Se suben andando por escaleras, peldaño
    a peldaño (se ve cada escalón, sin botón de trepar).
  - Algunos tienen un tobogán de tierra para bajar deprisa, con polvo. No se sube: te empuja
    hacia abajo más rápido de lo que andas.
  - El borde tiene muro, así que no se cae al vacío. Los enemigos no suben: tienen una
    barrera al pie de cada rampa (capa 6).
  - El héroe, los enemigos, los cofres, las esquirlas y las llamas toman su altura de
    `Ground.height_at`.
- **Entrada del templo**:
  - El templo se alza sobre una grada de piedra de 1,2 m, con una escalinata ancha hasta la
    puerta.
  - El tejado plano en triángulo pasa a ser un frontón a dos aguas, con faldones de losa,
    alero, cumbrera y un tímpano con la hoja de cristal.
- **Loma del claro del oeste**: un llano de hierba con el cofre arriba, una escalera de
  piedra y un tobogán de tierra. En la v0.99.0 pasó al pie del escarpe.
- **Repecho de la cueva**: el cofre de la entrada está ahora en lo alto de una cornisa de
  roca, con una escalera tallada y una rampa de tierra para bajar.
- **Cascada**:
  - Se quitan las rocas del techo de la gruta: tapaban el agua que cae.
  - La cortina es más ancha y más alta, y ella sola esconde el hueco de detrás. Con el héroe
    dentro se vuelve casi transparente y se apartan las rocas del lado de la cámara.
  - Al vaciar el estanque, el agua sigue cayendo y se cruza andando. El estanque se queda en
    una poza poco honda que se vadea, con salpicaduras y espuma donde cae el agua.
- **Llamas de los guardianes**:
  - Están desde el principio y se pueden examinar: Lumo cuenta que están frías y que alguien
    de la aldea sabrá qué las enciende.
  - La de la cascada está en el hueco de detrás del agua.

## v0.84.0 — Un prólogo con calma y consejos a su tiempo

- **Enemigos del prólogo por grupos** (`EnemySpawner.staged`): primero salen dos limos
  junto al portal. Cada grupo siguiente aparece (con una nube) cuando del anterior queda uno
  o ninguno. Antes salían los cinco grupos a la vez, doce enemigos, mientras aún se
  aprendía a moverse. Los dos primeros grupos no llevan esporas.
- **Cada guía, cuando pasa lo que enseña** (`StoryFeatures.MILESTONES`):
  - el truco del arma, tras 6 golpes (o a la tercera baja), no con la primera baja;
  - el inventario, con la primera pieza (como antes);
  - los atributos, al subir de nivel por primera vez. Antes salían con el jefe del
    prólogo, junto a los talentos, que siguen ahí.
- **«Mejor que lo tuyo» mira tu clase** (`GearAdvisor`): calcula tus estadísticas finales
  con la pieza puesta y con la tuya, con el escalado de tu arma, y compara el ataque (daño,
  crítico, velocidad, enfriamiento) y el aguante (vida y defensa). A una pícara ya no le
  ofrece un sombrero de maga Épico por ser Épico. Las armas siguen igual: del mismo tipo y
  con más daño.

## v0.83.0 — Ningún cuarto sin llave y fuego de verdad

- **Templo sin callejones** (`RegionState.temple_key_stranded`, `rescue_temple_key`): si te
  quedas sin llaves pequeñas con una puerta cerrada al alcance y ningún cofre de llave por
  abrir en las salas a las que llegas, las raíces del templo sueltan una llave. Pasaba al
  gastar la última llave en otra cerradura: una sala con llave dentro quedaba cerrada para
  siempre y no se podía llegar al 100 %. Se comprueba al entrar al templo y tras cada
  puerta, así que también arregla las partidas que ya estaban atascadas.
- **Fuego nuevo** (`campfire_flame.gdshader`): cuatro lenguas de fuego que se mecen, se
  estiran y laten, con el núcleo amarillo y las puntas naranjas. Sin mezcla aditiva y con la
  luz más pequeña (3,4 m en vez de 5) y anaranjada, que parpadea con las llamas.
- **Brillo que no se iba**: cada escena tiene su propio ambiente. El de `main.tscn` lo
  compartían todas, y lo que un efecto le dejaba a medias pasaba a la siguiente hasta cerrar
  el juego. El anillo de «se puede usar» y los rayos de luz ya no usan parámetros por
  instancia: en algunas GPU de Android llegaban mal y el anillo aditivo se volvía una mancha
  de luz amarilla o blanca. El color de los rayos, el anillo y los tajos queda limitado.
- **Inventario**: deslizar el dedo desplaza la lista y ya no selecciona la pieza que había
  debajo. Un toque solo cuenta si el dedo se movió menos de 14 px.
- **Ningún golpe atraviesa muros**: los ataques y todas las habilidades (también la Danza de
  sombras) solo alcanzan a los enemigos a la vista, sin decorado sólido en medio. Antes, en
  la cueva, se golpeaba a enemigos de la sala de al lado. El fijado automático de objetivo
  tampoco elige a nadie tras una pared.
- **Tirones del bosque**:
  - La niebla del mapa ya no rehace su imagen entera ni crea una textura nueva en la GPU
    cada 0,35 s al explorar: solo cambia las celdas nuevas y actualiza la misma textura (de
    1,2 ms a 0,02 ms en el ordenador). En el templo solo se rehace cuando ves una sala nueva.
  - Las mallas fundidas de los enemigos (`ModelMerger`) ya no se quedan en memoria para
    siempre: unas 330 mallas por cada viaje entre fogatas.

## v0.82.0 — El Draco de Musgo: jefe semanal del Bosque

- **El arma avanzada la da el jefe del templo.** La primera victoria contra el Ciervo de
  Ceniza da la avanzada Épica de tu clase. Las cuatro cambian de nombre y de colores para
  ser del Bosque: Égida de Asta, Hoja de Ceniza Viva, Colmillos de Corteza y Báculo de
  Savia, con sus pasivas (Coraza de asta, Furia de ceniza, Frenesí de corteza, Marea de
  savia). El Rey Limo ya no cuenta como jefe de región.
- **La esencia es la Escama de Sylvaryn.** Costes sin cambios: ascender 12 + 600 y
  24 + 1500; fabricar otra del Bosque, 20 + 800. Los fragmentos comodín siguen sirviendo.
  La forja y el Códice dicen de qué jefe y de qué draco sale cada cosa (`BossRewards`,
  `WeeklyBoss`).
- **Jefe semanal** (`WeeklyBoss`): vencido el Ciervo, se despierta el Draco guardián del
  Bosque. Se puede luchar siempre, pero el premio sale una vez por semana: se reinicia el
  lunes a las 00:00, hora local. El premio son 6 escamas (10 desde v1.0), 900 de oro y una pieza Épica (25 %
  Legendaria) de vida o regeneración. Las demás peleas son de práctica y no dan botín. La
  primera victoria da el título «Domador de musgo».
- **Historia.** Cada cristal guarda a un Draco guardián cuyo sueño mantiene cerrada la Noche,
  y cada semana la Marea gris lo posee. Nueva misión **«El latido bajo el templo»**: Lumo,
  la leyenda de Rama, Sefi marca la Hondonada, un mural lumenari y la pelea. Tras cada
  victoria habla Noctra: «No le duele a él. Me duele a mí, a través de él». Los otros cinco
  dracos (Solkhar, Glacivern, Pyrrhavel, Aerothyn, Umbravel) quedan para sus regiones.
- **La Hondonada del Draco** (`LairBuilder`, `DragonLair`): un claro redondo entre raíces
  gigantes, al norte del bosque. La boca se abre cuando Sefi la marca. Dentro solo está el
  Draco, que despierta al acercarte al nido. Al calmarlo, el musgo se enciende.
- **Sylvaryn, el Draco de Musgo** (`SylvarynModel`, `SylvarynAI`, `SylvarynAnimator`; unos
  3 300 triángulos, nivel 13–14). Tres fases, todo avisado en el suelo:
  - Mordisco, coletazo en círculo y aliento de esporas en cono, que deja nubes venenosas.
  - Al 60 % alza el vuelo: es invulnerable y suelta semillas que estallan. Luego cae sobre
    una marca y se queda aturdido.
  - Al 25 % lo cubre la Penumbra: invoca dos apagados, su aliento barre de lado a lado y una
    coraza en el pecho reduce el daño a la mitad. Al romperla queda aturdido.
  Tiene sonidos propios: rugido, aleteo y aliento.
- **Interfaz.** En el mapa, la boca lleva el icono del draco con «Disponible» o «Vuelve en
  3 d 4 h». El Códice tiene su ficha en «Avanzadas», con la cuenta atrás, las escamas y las
  victorias, y otra en «Enemigos». Lumo avisa en el bosque el día que vuelve el premio.
- Tests: la semana empieza el lunes, el cambio de año, un premio por semana, y en la prueba
  de humo la visita completa a la Hondonada.

## v0.81.0 — Curva de experiencia por tramos

- **La XP va por tramos** (`ProgressionConfig.xp_tiers`, datos en
  `resources/progression/progression_config.tres`). Cada tramo tiene su fórmula, y el
  siguiente arranca un poco por encima de donde acaba el anterior:
  - 1–11, la región 1: 130 · n^1,2.
  - 12–29: n^1,6.
  - 30–79: n^1,8.
  Los tramos 2 y 3 son provisionales hasta que haya región 2.
- **La región 1 se reparte mejor**:

  | Momento | Antes | Ahora |
  |---|---|---|
  | Fin del prólogo | nivel 4, en un minuto | nivel 3 |
  | Fin del bosque | 9 | 8 |
  | Fin del templo | 11 | 10 |
  | Contenido opcional del final | ningún nivel | el 11 |

  El 12 llega repitiendo campamentos. Antes el nivel 2 caía con la primera misión: ahora
  pide 130 XP en vez de 60.
- Los enemigos siguen escalando con el nivel del héroe dentro de la franja de cada zona.
  Subir algo más despacio también los deja algo más suaves.
- Sin cambios: puntos de atributo (3 por nivel), de talento (niveles pares) y maestría
  de armas. Los atributos por tramos siguen en `docs/PENDING.md`.
- Tests: la curva sube siempre, el cambio de tramo se nota sin dar un salto brusco y el
  ritmo de la región 1 (prólogo en el 3, templo en el 10, lo opcional da un nivel).

## v0.80.1 — El mapa cuenta en el Diario

- **Nuevo apartado «Mapa» en el Diario del bosque**, en %. Cuenta la parte pisable que
  has visto del Bosque, la cueva y su piso hondo; las rocas y el agua no cuentan. Cada
  lugar cuenta entero al ver el 85 % (`MapFog.FULL_AT`), porque siempre quedan rincones
  sin pisar. Medido: recorriendo con calma lo accesible se llega al 100 % en el Bosque y
  en el piso hondo, y al 86 % en la cueva (algunos pasos se abren más adelante). Sale
  también en el resumen del capítulo («Mapa explorado»). El Diario pasa de 10 a 11
  apartados.
- Smoke más estable: la Tormenta arcana deja quieto al limo hasta golpear, como el Salto
  del Juicio. Si no queda ningún limo, las pruebas de habilidades usan cualquier enemigo
  despierto. Esos dos huecos del test hacían fallar a veces Ejecución y Tormenta arcana.

## v0.80.0 — Niebla en el mapa y tenderos con vida

- **Niebla en el mapa** (`MapFog`): en el Bosque y la cueva el mapa empieza cubierto y se
  despeja a tu paso (15 m fuera, 10 m dentro) y alrededor de cada fogata descubierta.
  Bajo la niebla no salen nombres de zona, enemigos ni marcas; el objetivo de la misión
  y tu marca sí. Se guarda por lugar y piso en la historia (`map_fog_<lugar>`).
- **El templo, con el mapa nuevo**: suelo de piedra, muros entre salas y huecos en las
  puertas, como el Bosque. Las salas no vistas quedan cubiertas, a medias si tienes el
  mapa del templo.
- **Plaza más ligera**: pasaba de 100 000 triángulos (hasta 109 000 según hacia dónde
  mires); ahora queda entre 96 700 y 99 800 desde cualquier punto, con 147 llamadas como
  mucho. Hay menos matas de hierba y manchas de flores, y las piedras pequeñas van sin
  contorno. La valla tiene las esquinas redondeadas.
- **Bram y Malva, con vida** (`NpcBark`): Bram saca chispas del yunque en cada
  martillazo y Malva da vueltas al mortero, con un soplo verde de vez en cuando. Al
  acercarte te dicen algo según cómo vas (frascos vacíos, una pieza que ya puedes subir,
  el templo hecho…). Un **«+» verde** sobre ellos avisa de que tienes oro y materiales
  para mejorar algo en su tienda; la «!» de misión manda sobre él.
- **Invulnerabilidad en tiempo de juego**: la que dan la esquiva, las habilidades y el
  golpe recibido ya no cuenta con el reloj real. No se gasta con el juego en pausa ni
  va más rápida con la cámara lenta.
- **Fuera el código de partidas antiguas**: sin migraciones de formato del guardado, sin
  reparto del kit nuevo a kits viejos y sin arreglos de capítulos rehechos. Un guardado
  de otro formato se trata como no reconocido. Sólo había partidas de prueba.
- Tests: niebla (descubrir, guardar y recuperar), el «+» de los tenderos y las comprobaciones
  del smoke de niebla y tenderos; fuera los tests de partidas antiguas.

## v0.79.0 — Cofres por calidad, una Plaza con aire y mapas de verdad

- **Un cofre por calidad** (`ChestModel`): común (madera y hierro, tapa plana), raro (tapa
  abovedada, esquineras, remaches y gema azul), épico (madera violeta, oro, asas, banda y
  destellos) y legendario (marfil y oro, aletas, garras, corona, dos gemas y un halo que
  gira). De menos a más vistoso. El mismo diseño en el mundo, en el minimapa y el mapa
  grande (icono por calidad) y en la Tienda (`ChestData.tier`: aventurero, mágico, legendario).
- **El cofre abierto se queda**: con la tapa levantada y el interior apagado, sin brillo ni
  marca, también al volver a cargar el lugar. Así se ve lo que ya cogiste.
- **Plaza**: la forja de Bram y la botica se apartan del altar de portales (que queda solo,
  más importante) y entre sí. Bram sale del tejadillo: se le ve junto al yunque. La forja
  tiene suelo de losas, armero, piedra de afilar y el tejadillo sólo sobre el horno.
- **Malva, la boticaria** (`ForestNpcModel.Who.MALVA`): una caracola con la concha cargada
  de frascos y un mortero. Atiende la botica (pociones y sus mejoras): «Hablar con Malva».
- **Mapas como los de otros juegos de aventura** (`MapTerrain`): una imagen del terreno por
  lugar (suelo, caminos, agua, roca, simas, galería alta) con un trazo oscuro en el borde de
  lo pisable y sombra hacia fuera. Minimapa: un disco con esa imagen, sin el cuadrado
  dorado. Mapa grande: la imagen girada con la cámara y recortada al panel. Se calcula una
  vez al cargar (unos 60 ms el bosque).
- **La cueva ya no es un cuadrado**: recinto de esquinas redondeadas y borde ondulado,
  cerrado por rocas con colisión (altas lejos, bajas cerca). El borde no se ondula junto a
  cofres, esquirlas, fogatas, campamentos ni pasos del cántaro.
- **El bosque, con esquinas redondeadas** (`ForestLayout.edge_distance`, radio 18 m): las
  peñas, el bosque de fuera, el talud, la colisión y el mapa siguen la curva.
- Tests: revisado su tiempo y su utilidad (unitarios ~7 s, smoke ~4,5 min); nuevas
  comprobaciones de Malva, de la Plaza separada y del cofre que se queda abierto.

## v0.78.0 — Un mapa más útil y puertas con hondura

- **Tu marca** (`MapPin`): tocar el mapa grande pone una chincheta roja (tocarla otra vez
  la quita). Una por lugar y piso, guardada en la historia (`map_pin_<lugar>`). Sale en
  los dos mapas; lejos, en el borde del minimapa, es una flecha que apunta hacia ella.
  Al llegar se quita sola («Has llegado a tu marca»).
- **Lo ya hecho, en el mapa grande**: los cofres abiertos y los miradores de Sefi vistos,
  apagados y con una marca de hecho (con su leyenda). Así no se vuelve a sitios acabados.
- `capture_place.gd --pin X,Z`: una marca ahí y unos cofres y miradores ya hechos.
- **Puertas y escaleras con hondura** (`Doorway`, hija de `PortalArch` con la misma
  interfaz): antes todas eran el arco de los portales con un disco de luz en medio.
  - Puerta del templo (bosque): metida en la fachada, con jambas, derrame, dintel, capas de
    oscuridad hacia dentro y la gema que se enciende al romper el sello.
  - Boca de la cueva (bosque): capas cada vez más oscuras y tierra que entra hacia dentro.
  - Salidas al bosque desde dentro: umbral con la luz del día entrando (abanico en el
    suelo) entre pilares con dintel (templo) o bajo una peña (cueva).
  - Escalera del templo: peldaños que suben entre contrafuertes hasta una boca en un macizo
    contra la esquina, con braseros que se encienden y una reja que se levanta al abrir
    el piso. La que baja es un hueco con peldaños que se pierden en lo oscuro.
- Smoke: la emboscada delante del templo se espera a que salte (antes, fotogramas fijos).

## v0.77.0 — Élites y metas del Diario

- **Élites con rasgo** (`EliteAffix`): en los campamentos de mapas con franja de niveles,
  uno de cada diez enemigos normales sale con un rasgo y un aura de su color. Es subjefe
  (nombre arriba, botín de subjefe, ×1,7 de vida, ×2,2 de experiencia). Rasgos:
  **Veloz** (corre y repite el golpe antes), **Acorazado** (escudo que se come un golpe
  entero y vuelve a los 6 s), **Venenoso** (charcos que hacen daño), **Divisor** (al caer
  salen dos pequeños) y **Vampírico** (se cura con el 60 % del daño que hace). Consejo de
  primera vez. Las pruebas ponen `EliteAffix.chance = 0` para que los campamentos no
  cambien.
- **Metas del Diario del bosque** (`RegionCompletion.MILESTONES`, logros `r1_diary_*`):
  al 50 %, 600 de oro y una pieza épica; al 75 %, 1 000 de oro y los cofres escondidos
  marcados en el mapa; al 100 %, 1 500 de oro, una pieza legendaria y el título «Corazón
  del bosque». Se recogen en el Diario. Sin gemas: la región ya está en su tope.
- `capture_place.gd --elite`: los cinco rasgos delante del héroe.

## v0.76.1 — Misiones y bloques más claros

Lo que quedaba del registro de partida de la v0.71.0:

- **Los miradores de Sefi**: el primer mirador que se pisa empieza la misión (Lumo lo
  cuenta) y se ve 1/6, 2/6… Antes se encontraban los seis sin saberlo y, al hablar con
  Sefi, la misión duraba 3 s.
- **Puzle de bloques (piso 2)**: la palanca deshace el último empujón en vez de devolverlo
  todo (se tiró tres veces en 22 s y se perdía lo hecho); sin empujones no se puede usar.
  Cada placa pisada sale como «Placa 2/3».
- **Registro de partida**: las misiones acabadas mientras el registro no escuchaba (como «La
  forja de Bram», que se entrega al cambiar de escena) ya no salen «sin acabar».

## v0.76.0 — El final del capítulo

Cerrar el capítulo 1 con buena sensación, y lo que salió del registro de partida del móvil
(72 min, ninguna caída, 208 tirones en el bosque: 131 sin causa y 53 «golpe»).

- **Tirones**: los guardados escriben el archivo en un hilo de trabajo (`GameSession`,
  `SaveSystem.build_document`/`write_document`). Antes cada baja y el autoguardado
  escribían y releían el JSON en el hilo del juego. El registro de partida también escribe
  aparte. Al salir de la app, cambiar de ranura o crear héroe se sigue guardando al momento.
  Más marcas en el registro (baja, botín, nivel, misión, diálogo, aviso, guardado); una baja
  ya no se apunta como «golpe».
- **Fin del capítulo** (`ChapterFinale`): tras entregar el cristal, los vecinos y Sefi se
  juntan con Rama, fanfarria y pétalos, una frase de cada uno, Noctra habla desde la sombra
  y Lumo señala el portal a las Dunas. Después, **«Capítulo 1 completado»**
  (`ChapterScreen`): tiempo en el bosque, nivel, enemigos, caídas, esquirlas, cofres,
  secretos, retos y el porcentaje descubierto.
- **Música por lugar** (`tools/audio/gen_music.py`, originales): tema de la aldea, del
  templo (también en la cueva) y de jefe mientras hay uno en la barra.
- **Jefes** (`BossPhase`): a media vida se enfurecen (aviso, destello, temblor) y hacen
  caer círculos rojos que estallan alrededor del héroe. El Rey Limo y el Guardián de gel
  llaman a dos limos. La barra lleva sobrenombre («Señor del lodo gris») y se vuelve
  naranja en la segunda fase.
- **Jefes de grupo** (`LeaderSlam`): golpe en anillo naranja avisado cada 7,5 s.
- **Diario del bosque** (Códice → Diario, y lo primero que abre el menú): porcentaje de la
  región, diez apartados con su barra (misiones, higueras, llamas, fogatas, atajos,
  esquirlas, cofres, secretos, miradores y retos) y pistas de lo que falta
  (`RegionCompletion`).
- **Consejos de primera vez** (`MechanicTips`): bloques del templo, coraza, anillo de jefe de
  grupo y segunda fase de jefe. En combate, sólo el cartel.
- **Algo más de reto**: el daño de los enemigos crece un 6,5 % por nivel (antes un 5 %) y
  los jefes de grupo pegan ×1,4 (antes ×1,3).
- `capture_place.gd`: `--codex SECCIÓN`, `--chapter`, `--boss ID`.

## v0.75.0 — Una aldea con vida

Pulido de la primera zona: sonido, gente, encuentros, ritmo y menús.

- **Inventario reordenado**: tres columnas. A la izquierda el héroe, en el centro la lista
  de objetos a toda la altura (filtros que bajan de línea, orden y venta rápida en la
  cabecera, columnas según el ancho: 3 en 16:9, 6 en pantallas anchas) y a la derecha la
  ficha de la pieza (icono grande, estadísticas con scroll y los botones abajo).
- **Sonido**: llama de guardián, sello que se abre, candado, objeto del templo (un motivo
  propio) y gotas hondas, sintetizados (`tools/audio/gen_dungeon_sfx.py`). En la gruta de la
  cascada el agua suena más apagada y gotea; el templo tiene eco de gotas, campanillas y
  piedra.
- **Vecinos en la aldea** (`RegionVillagers`): Brezo (eriza herbolaria), Tilo (sapito
  aprendiz de guardián) y el abuelo Cano (tortuga anciana). Lo que dicen cambia con el
  bosque: gris, primera higuera, las tres higueras, templo y bosque restaurado.
- **Noctra asoma** al encender la tercera llama de guardián: una niebla violeta junto a la
  llama y dos frases que anuncian lo que viene, sin desvelarlo.
- **Encuentros hechos a mano** (`RegionEncounters`), una vez por partida: emboscada al cruzar
  el puente nuevo, los guardianes de la higuera del claro de los espectros (mientras siga
  dormida) y las sombras delante del sello del templo.
- **Ritmo**: con los encuentros, el bosque deja al héroe en el nivel 9 y la región en el 11
  (`docs/REGION1.md`).
- **Sets**: «Equipar» pone el arma y la armadura de un set en cualquier sitio fuera de
  combate, sin tocar atributos ni talentos. «Cargar todo» sigue siendo de la Plaza.
- Coste: las piedras de las fogatas y las piezas pequeñas de los PNJ del bosque usan mallas
  más ligeras (`PropFactory.blob_mid`); la aldea sigue por debajo de 100 000 triángulos con
  los vecinos nuevos. `capture_place.gd`: `--wide` (pantalla de 1540×720).

## v0.74.0 — El templo como una mazmorra

Sin flecha dentro, el templo necesitaba las ayudas de una mazmorra clásica.

- **Bolsa del templo** (`DungeonPouch`): bajo el panel del héroe, sólo en el templo.
  Llaves pequeñas con su número, llave grande, mapa y brújula. Lo que falta sale apagado y
  lo que se consigue da un salto.
- **Minimapa del templo**: la planta del piso, igual que el mapa grande (salas vistas, o
  todas con el mapa; puertas por color), recortada al disco y más alejada. Ya no enseña
  los obstáculos de salas sin pisar.
- **Mapa grande**: la escalera de subida dibujada en su sala y una leyenda de puertas
  (candado, sello, paso de raíz, jefe). Arreglado: los pasos de raíz no tenían color y,
  con el mapa del templo, cortaban el dibujo del mapa.
- **Pista de Lumo si te atascas** (`TempleHints`): tras 2,5 minutos explorando sin avanzar
  (sin sala, cofre, puerta, enigma ni objeto nuevos), Lumo dice lo siguiente que sirve.
  Por orden: salas abiertas sin mirar, un candado si llevas llave, el enigma de un sello,
  un semillero que regar, un reto o un cofre pendientes, la puerta del jefe, y al final la
  escalera. Nunca da la solución entera.
- **Nombre de cada sala** al pisarla por primera vez («Templo · piso 1 · Vestíbulo»).
- Iconos nuevos: llave, llave grande y brújula. `capture_place.gd`: `--map` abre el mapa.

## v0.73.0 — El sello del templo

Lo que salió al probar el capítulo 1 en el móvil.

- **Manchas amarillas y blancas**
  - La franja dorada del frente de restauración ya sólo se ve mientras avanza la ola
    (`restore_fronts` en `penumbra.gdshaderinc`). Antes se quedaba pintada en el suelo.
  - Las olas que se solapaban sumaban brillo y saturación sin volver nunca al reposo.
    Ahora cada pulso vuelve al aspecto de la zona.
- **Tronco y puente**: el puente del río sube al norte (z ≈ 18). El tronco que hay que
  tumbar al sur vuelve a ser un atajo con sentido.
- **Templo como mazmorra**
  - Muros altos con cornisa y dintel sobre cada puerta, y un velo negro sobre las salas
    en las que no estás. Al acercarte a una puerta abierta se asoma la sala de al lado.
  - Los enemigos de una sala sin ver duermen: no se ven, no atacan, no se les puede
    apuntar y no reciben daño. Se acabó lanzar una definitiva a otra sala y quedarse
    encerrado.
  - Fuera dos candados que sólo acortaban camino (piso 1 B↔T, piso 2 R↔A). Cada candado
    abre ahora salas nuevas (test).
  - Dentro del templo no hay flecha de objetivo: se resuelve con el mapa.
- **Entrada del templo**: un edificio de verdad, con nave de tres alturas, torres con
  braseros, muros laterales, obeliscos y losas. Ya no se puede pasar por detrás.
- **Nueva misión «El sello de raíces»** (entre las pistas y el templo)
  - Pide el mapa de Sefi y encender las tres llamas de los guardianes: la gruta de la
    cascada, la cresta de ceniza y la galería de la cueva.
  - Cada llama cuenta lo que dejó escrito un guardián lumenari (adelanta la revelación).
    Con las tres, se abre el sello de raíces de la puerta.
- **Gruta de la cascada**: detrás del agua hay una gruta con techo de roca, con la llama
  y el cofre épico dentro. Desde fuera no se ve nada; el techo se aparta al entrar.
- **Equipar al recoger**: si un cofre o un botín trae una pieza mejor que la tuya, sale
  «▲ Mejor que lo tuyo · Equipar» bajo los avisos de botín. Fuera de combate se pone sin
  abrir la ficha. «En combate» ya sólo cuenta a los enemigos que de verdad te ven.
- **Plaza del Corazón**
  - En el centro, un sol de piedra con tachones dorados, y faroles entre los caminos.
  - El altar de portales, sobre un estrado de dos gradas, con cuatro estandartes y un
    camino de faroles.
  - La forja de Bram, con tejadillo, su enseña del martillo, un tonel de espadas y humo.
  - La botica, con toldo a rayas y un caldero que borbotea.
  - Carteles con el nombre de cada sitio. Sigue por debajo de 100 000 triángulos y 150
    llamadas de dibujo.
- Herramienta `capture_place.gd`: `--far` (vista más amplia), `--flag NOMBRE` (pone una
  marca de historia) y `--offer` (la oferta de equipar).

## v0.72.0 — Forja, misiones y cofres por dentro

El interior de las pantallas que en la v0.71.0 sólo estrenaron marco.

- **Forja de Bram**
  - Mejorar, fusionar y ascender comparan en dos tarjetas, «Ahora» y el resultado, con una
    flecha en medio; lo que sube sale en verde con ▲.
  - Barra de nivel de la pieza: un tramo por nivel, rellenos hasta el actual y una marca
    en tu tope (tu nivel).
  - Al mejorar, un estallido (`UiBurst`: destello, aro, rayos y chispas) con el texto
    («+1 nivel», «¡Épica!», «Afinado»…) que sube desde la pieza.
- **Misiones**
  - Tarjetas con medallón por tipo (estrella la principal, pergamino la secundaria),
    pasos con casillas, barra «Paso N de M» y recompensas en píldoras con icono.
  - «Siguiendo» en una píldora dorada; las completadas, en dos columnas con una marca
    verde. Si una pestaña está vacía, lo dice con un dibujo y una pista.
- **Tienda de cofres**
  - Cada cofre se dibuja con su color, y las probabilidades llevan una barra del color de
    la calidad.
  - Apertura (`ChestReveal`): el cofre tiembla (más cuanto mejor es lo que trae), se abre,
    sale un haz del color de la calidad y la pieza aparece con un estallido y su nombre
    en una placa. Un toque la adelanta o la cierra; si no, se cierra sola.
- **Ajustes**: fuera el aviso «El juego aún no tiene sonido» (ya lo tiene).
- Herramienta `capture_place.gd`: `--rich` (oro, gemas y materiales), `--confirm` (pulsa
  la acción de la pantalla y saca la foto en mitad del efecto), `--bag` junto con `--hud`
  ya no abre la ficha, y las guías no tapan la foto.

## v0.71.0 — Menús de grimorio

Los menús con un estilo propio y más útiles.

- **Marco común** (`UiStyle.ornate_frame`, `UiCard.ornate`, `UiStyle.ornate_panel`): sombra,
  degradado, doble filete dorado, remates en las esquinas y un blasón arriba. Lo llevan la
  ficha, el Códice, la forja, el boticario, el cofre, el menú, Ajustes, Misiones, el mapa y
  los paneles de viaje. Detrás, una viñeta (`UiStyle.vignette`). Títulos de ventana con
  rombos (`UiStyle.window_title`) y títulos de sección con rombo y línea que se apaga.
- **Iconos nuevos** en `UiIcons`: casco, pergamino, mochila, libro, mapa, tienda, engranaje,
  marcador, estrella, nota musical, pantalla, guardado y reproducir.
- **Ficha**: cada pestaña lleva su icono (casco, mochila, estrella, marcador).
- **Menú de pausa**: casillas con medallón, nombre y un dato al día (nivel, misiones en
  curso, objetos en la mochila, gemas), globo rojo con los puntos por gastar y, a la
  izquierda, el héroe con su experiencia, oro y gemas.
- **Ajustes**: cada ajuste en una placa con su icono; interruptores deslizantes en vez de
  botones «Sí/No».
- **Sets**: medallón con el número, el arma dibujada con sus habilidades, los atributos
  con icono y las ramas de talento con su color. Los huecos vacíos dicen qué hacer y los
  que aún no se pueden usar llevan candado.
- **Talentos sin abrir**: las cinco ramas en sombra con candado y una barra de
  experiencia hasta el nivel que los abre.
- **Arreglos**: la pestaña Equipo y el Códice se salían por la derecha (filtros y nombres
  de variante demasiado anchos).
- Herramienta: `capture_place.gd --bag SETS` guarda un set de ejemplo; las capturas de
  menús esperan en tiempo real y fuerzan el dibujo.

## v0.70.0 — Luz, vida y remates

Lo que quedaba de la lista de mejoras gráficas.

- **Luz y atmósfera**
  - Sombras de nubes (`CloudShadows`): un decal con manchas de ruido que se desplaza
    despacio sobre el suelo al aire libre. Su fuerza va por zona (`ZoneAtmosphere.clouds_for`);
    en la cueva y el templo no hay.
  - Rayos de luz entre los árboles del bosque (`LightShafts`): cinco haces suaves y
    aditivos detrás del héroe, en el plano de la pantalla, que aparecen y se apagan.
  - Color propio de cada región: `adjustment_color_correction` con una curva por zona
    (sombras y luces algo teñidas).
  - Vuelta del color más grande (`RestoreWave`): chispas doradas que suben desde el frente
    de la onda mientras avanza, un pilar de luz en el centro, un pulso de saturación,
    brillo y sol, y una sacudida suave. En cada higuera, al final del bosque y en el claro
    del prólogo.
- **Suelo**
  - Flores en manchas de 6–12 con un color principal y otro salpicado, más juntas en el
    centro.
  - Flor nueva: pétalos planos y anchos y botón amarillo, ~0,25 m. Antes casi no se veía y
    ahora cuesta menos (96 triángulos en vez de 150).
  - Raíces que asoman en los bordes de los caminos del bosque (`PropFactory.root_arc`).
- **Enemigos**
  - Salen de la Penumbra: se abre un charco violeta (`CombatFX.penumbra_pool`) y el enemigo
    sube de él estirándose.
  - Muerte propia de cada bestia: el lobo cae de lado, el escarabajo se da la vuelta y
    patalea, la seta se desinfla soltando esporas y el espectro sube y se deshace.
  - El aviso antes de atacar, el retroceso y el aplastamiento al recibir golpes ya existían.
- **Héroe**
  - Capa que ondea: la capa tiene ahora un hueso propio, hijo del pecho, y la tela del bajo
    pesa sobre él (`Wardrobe._cape`). Un muelle la levanta con la marcha y la mece de lado.
  - Gesto de reposo: tras 6 s quieto sin hacer nada, Idle_B (mira alrededor). Se corta al
    moverse o con cualquier acción.
  - El polvo al correr y al esquivar y las salpicaduras en los vados ya existían.
- **Cámara**
  - Se acerca un momento con la habilidad principal y con los críticos fuertes (un 25 % de
    la vida del enemigo o más).
  - Cámara lenta (`CombatFX.slow_motion`) cuando cae un jefe, y con el último enemigo de
    una pelea: no queda ninguno a 18 m y hubo tres bajas en 12 s, o era un subjefe.
- **Interfaz**
  - «Nueva misión» y «Fogata descubierta» entran por la derecha bajo el objetivo
    (`HudNotice`) y hacen cola. Antes salían centrados encima del combate.
  - Iconos de arma sacados de los modelos 3D (`tools/preview/render_weapon_icons.gd` →
    `assets/icons/weapons/`). ItemIcon los usa si el arma no trae su `icon`.
  - Marcos de calidad: halo desde rara, rombos en las esquinas desde épica y filete
    interior desde legendaria.
- **Calidad gráfica Baja / Media / Alta** (`GraphicsSettings`, tabla en su cabecera): alto
  del 3D (620/760/900 px), sombras del sol, hierba y adornos (60/80/100 %), partículas de
  combate (50/75/100 %), nubes y rayos de luz.
- Herramientas: `capture_place.gd` gana `--restore`, `--quiet`, `--bag [pestaña]` y
  `--hud <método>`; `capture_combat.gd` gana `--spawn`.

## v0.69.0 — Personajes de una pieza

- **Piezas unidas** (`MergedParts`): los PNJ y el muñeco de práctica estaban hechos de
  piezas sueltas (bolas, cajas, conos) y cada una era una llamada de dibujo, más otra por su
  contorno. Ahora las piezas fijas se juntan en una malla con el color en el vértice: una
  con contorno y otra sin él, con el mismo sombreado toon y el mismo grosor de contorno.
  Lo que se mueve por su cuenta va en su propio grupo colgado del nodo que se mueve: el
  brazo del martillo de Bram, las orejas de Tamsa y la copa de Rama.
- Siguen aparte lo que cambia de material: el farol de Pip, la campanilla de Tamsa, los
  ojos y las hojas de Rama (las cinco matas, unidas en una malla con su material), los
  cristales del altar.
- Mallas por modelo (antes → ahora): Bram 29 → 5, muñeco 19 → 3, Pip 21 → 4, Sefi 24 → 3,
  Tamsa 27 → 6, Rama 31 → 7. Mismo aspecto en las hojas de vista previa; el muñeco sigue
  destellando entero al recibir golpes.
- Llamadas de dibujo (antes → ahora): Plaza al entrar 152 → 112, esquina de los muñecos
  197 → 149, junto a Rama 168 → 124, junto a Sefi 131 → 112. Triángulos iguales, salvo
  cuando un modelo asoma por el borde de la vista: la caja de la malla unida es más grande
  y se dibuja entero (junto a Sefi, +5 000 por la copa de Rama; el bosque sigue por debajo
  de 100 000).
- `capture_place.gd --hide <nombre>`: oculta ese nodo antes de medir.
- Pendiente: los enemigos (11–25 mallas, articulados; habría que unir pieza a pieza por
  hueso) y el héroe KayKit (25 llamadas, con esqueleto).

## v0.68.1 — La Plaza y las dunas dentro del presupuesto de dibujo

- **Mallas ligeras para el decorado** (`PropFactory`): `blob_lite` (14 lados y 3 anillos,
  112 triángulos en vez de 396) para matas, rocas y copas de los mapas; `pebble` (80) para
  las piedrecitas sueltas; `mound` (18 lados, 180) para los montículos grandes de las dunas,
  con el contorno igual de redondo. Desde la cámara alta el contorno lo dan los lados, no
  los anillos. Los personajes siguen con `blob`, salvo los detalles pequeños de Bram (ojos,
  nariz, gafas, orejas, pies: 8 400 → 5 000 triángulos, mismo aspecto).
- **Lotes en celdas más pequeñas** (`ArenaBuilder.BATCH_CELL` 16 → 10 m, `split_min` 12):
  la cámara deja de dibujar lo que queda fuera de cuadro. Antes un lote de 24 matas cubría
  todo el mapa y se dibujaba entero.
- **Suelo de la Plaza con rejilla desigual**: 1 m sólo en el talud del borde, 2 m en el
  resto (15 500 → 5 200 triángulos, misma forma).
- La fila de atrás del borde lleva matas de una sola bola (la segunda no se veía) y los
  pinos del borde, conos de 10 lados.
- `capture_place.gd --breakdown`: oculta cada parte de la escena y apunta cuánto baja el
  coste; también el total por malla.
- Coste medido (antes → ahora, triángulos · llamadas): Plaza al entrar 304 000 · 158 →
  91 000 · 152; esquina de los muñecos 302 000 · 175 → 123 000 · 197; dunas 158 000 · 94 →
  75 000 · 107, norte de las dunas 213 000 · 147 → 96 000 · 125; bosque 96 000 → 82 000.
  Más llamadas en algunos puntos porque las celdas son más pequeñas. En la esquina de los
  muñecos, unas 125 de las 197 llamadas son de personajes (héroe, Bram, tres muñecos, el
  altar: una por pieza y otra por su contorno).

## v0.68.0 — Suelo pintado y hierba viva

- **Suelo pintado** (`shaders/ground.gdshader`, todo por píxel y sin texturas): manchas
  grandes de tono, unas más cálidas y otras más frías, y trazos cortos de pincel sobre la
  hierba, unos claros y otros oscuros. En las Dunas Doradas, ondas de arena dobladas por el
  viento (`ripples`).
- **Matas nuevas** (`PropFactory.grass_tuft`): seis hojas planas y afiladas de alturas
  distintas, pie oscuro y punta clara, 36 triángulos (antes cuatro prismas, 32).
- **Hierba en manchas** (`PropFactory.meadow`): prados espesos y calvas en vez de matas
  repartidas por igual, en la Plaza, el bosque, el claro del prólogo y las dunas.
- **La hierba se aparta**: se tumba hacia fuera al pasar el héroe (empuje en
  `shaders/wind.gdshaderinc`; `ToonMaterials.set_push` cada fotograma). Sin parámetros
  globales de shader: tocar `project.godot` cambiaría la huella nativa.
- **Borde de los caminos**: una orla de hierba y piedrecitas donde la hierba se encuentra
  con la arena (Plaza y bosque). La hierba no atraviesa el arco del portal ni las puertas.
- **Huellas en la arena** (`Footprints`): el héroe deja pisadas alternas en las dunas, que
  se borran en 5 s. Un solo MultiMesh.
- `capture_place.gd` imprime el coste de dibujo (mediana de 15 fotogramas: triángulos y
  llamadas), y `--walk` hace andar al héroe antes de la foto.
- Coste medido (antes → ahora): bosque 90 000 → 96 000 triángulos, dunas 155 000 → 158 000,
  Plaza 294 000 → 304 000; llamadas de dibujo iguales (±1). La Plaza y las dunas ya
  pasaban del presupuesto de 100 000 antes de este cambio (resuelto en v0.68.1).

## v0.67.0 — Más efectos: estelas, bajas con luz y botín que vuela

- **Estelas en cinta** (`RibbonTrail`): los proyectiles mágicos dejan una cinta de su color
  con el centro blanco, y las flechas y cuchillos un trazo fino. La cola se apaga sola cuando
  el proyectil desaparece.
- **Disparo e impacto de proyectiles**: destello al lanzar y en el punto del choque, y motas
  que caen después de la explosión.
- **Bajas**: al caer un enemigo de la Penumbra sube una chispa de luz girando y se deshace
  arriba con un destello (dorada en jefes y subjefes). Los muñecos de práctica no la tienen.
- **Oro que vuela**: las monedas saltan del enemigo y vuelan al héroe (sólo efecto: el oro
  ya está sumado).
- **Golpes recibidos**: chispas rojas y un destello en el lado por el que llega el golpe.
- **Lluvia de flechas** (ulti del arco): cada flecha deja un trazo de luz al caer, destella,
  levanta polvo y vibra al clavarse.
- `capture_combat.gd`: `--enemy <id>` pone un enemigo de verdad, `--hurt` deja que te pegue y
  `--loot` (fuera del entrenamiento, muere al primer golpe) muestra la baja con su botín.
  Salta los diálogos de historia que pausarían la captura.

## v0.66.0 — Golpes con más peso y la Tormenta arcana donde están los enemigos

- **Tajo nuevo** (`shaders/slash.gdshader`, `CombatFX.slash`): una media luna que se dibuja
  al paso de la hoja, con filo blanco en la cabeza, cuerpo del color del arma y una cola
  que se apaga en 0,2 s. Barre hacia donde va la hoja de verdad (lo lee de su estela,
  `PlayerAnimator.blade_sweep`) y cada golpe de la serie inclina el plano a un lado; el
  remate y las armas pesadas, más largo. Antes era una media luna lisa y pálida que se
  quedaba quieta desvaneciéndose y a veces iba al revés que la espada.
- **Destello de impacto** (`CombatFX.impact_flash`): una estrella que salta y gira en el
  punto del golpe, más grande en los críticos y con el mandoble.
- **Golpes básicos con anticipación**: la carga va más lenta y el golpe sale de golpe (el
  impacto cae en el mismo instante que antes), y el cuerpo se recoge al cargar y gira
  inclinándose hacia delante al soltar, alternando el lado en cada golpe de la serie.
- **Tormenta arcana** (Bastón arcano y Cetro gelatinoso): los meteoros caen sobre el grupo
  de enemigos más nutrido (uno sobre cada uno y el resto en espiral por esa zona), con el
  círculo de runas sobre la zona. Antes, con pocos enemigos, el resto caía en corro
  alrededor del héroe. Sin enemigos, cae delante. Lógica pura en `plan_storm` (tests).
- Herramienta: `tools/preview/capture_combat.gd -- <arma> [skill|main] [--wide]` hace una
  hoja de fotogramas del héroe golpeando un muñeco de la Plaza.

## v0.65.1 — Un prólogo con calma y guías que no deciden por ti

- **Empezar sin golpes.** La primera vez en el claro, los apagados aparecen cuando Lumo
  ya ha dado la bienvenida y explicado los controles, con dos segundos para probar a
  moverse. Antes salían a la vez que el héroe y pegaban antes del primer cartel.
- **Una cosa nueva cada vez.** Al abrirse una función (el truco del arma, el equipo, el
  golpe fuerte, los atributos…) el botón aparece ya, pero lo que cuenta Lumo, el cartel
  «¡NUEVO!» y su guía esperan a un rato de calma: sin enemigos a menos de 11 m, sin
  diálogos ni pantallas abiertas y tras 4 s tranquilos desde lo último que se enseñó. Van
  de una en una y la guía sale justo después de su explicación (`Guides`, lecciones en
  `guides_pending`). Antes, en la primera pelea salían tres explicaciones seguidas.
- **Las guías ya no aplican, mejoran ni equipan por ti.** Los pasos «Toca para seguir» sólo
  explican: el toque se lo queda la guía aunque caiga sobre el botón resaltado (antes
  pulsaba «Mejorar» o «Fusionar»). La guía de atributos ya no obliga a repartir un punto ni
  a pulsar «Aplicar», y la de equipo enseña «Equipar» sin ponerte la pieza.
- El jefe del prólogo aparece 1,5 s después de su presentación (antes 0,6 s), y el paso
  «Usa el truco de tu arma» ya no repite lo que Lumo acaba de contar.
- `tools/preview/capture_place.gd`: `--prologue` (partida nueva), `--fresh` (primera vez en
  el Bosque) y `--seq` (una captura por segundo).

## v0.65.0 — Fase D: viaje entre regiones y la llegada a las Dunas Doradas

Primer paso de la fase D de la historia (`docs/STORY.md` §11): el mundo ya tiene seis
regiones y se viaja entre ellas desde un altar.

- **Seis regiones en datos** (`WorldRegions`): nombre, cristal, color, sitio en el mapa del
  mundo, franja de niveles y requisitos. Orden semilibre (§6.2): el Bosque primero; con el
  Cristal de Vida se abren Dunas y Picos a la vez; con esos dos, Tierras Ardientes e Islas;
  con los cinco, el Reino del Ocaso. Una región está cerrada, abierta o restaurada, y todo
  sale de las misiones y los hitos (`chapterN_done`): **no cambia el guardado** ni hace falta
  migrar partidas. Las partidas antiguas («legacy») ven todo abierto, pero sin cristales.
- **Nivel de mundo**: un punto por cristal recuperado (0–5). Sube a 12 × nivel el nivel
  mínimo de los enemigos de **todas** las regiones (al volver al Bosque con el Cristal de
  Vida, sus enemigos van a nivel 12) y suma Épicas y Legendarias al botín
  (`LootRoll.quality_weights`: +2 % y +0,5 % del peso de la tabla por cristal). La Mítica
  nunca sale de botín. El prólogo no cambia.
- **Altar de portales en la Plaza** (`PortalAltar`, sustituye al arco del Bosque): el arco
  con un velo dorado y tres pilares a cada lado con el cristal de cada región. Gris si está
  cerrada, pálido con su color si está abierta y brillante, con un disco de luz, si está
  restaurada. Lo que cambia mientras estás delante se celebra con un estallido de su color.
  2 896 triángulos, 11 mallas.
- **Mapa del mundo** (`WorldTravelPanel`): el archipiélago con el Corazón en el centro y una
  isla por región, con su estado, sus niveles y lo que falta para abrirla. Las restauradas
  tienen un rayo de luz hasta el Corazón. Se abre desde el altar de la Plaza y desde el altar
  de la aldea de Rama (botón «Otras regiones»).
- **Dunas Doradas, la llegada** (`DunesBuilder`, región 2): un valle de arena entre dunas y
  mesas de roca, apagado por la Penumbra, con el portal de vuelta, el oasis seco, palmeras
  secas y la caravana atascada. Cuatro campamentos de apagados de nivel 12–22. Al morir se
  vuelve a la entrada. El resto del capítulo 2 llegará en otra versión.
- **Tamsa, la caravanera** (`DunesNpcModel`): un fénec con pañuelo turquesa, abrigo de
  cuero y un bastón con campanilla. Misión nueva **«El sol que se enfría»** (`r2_arrival`):
  empieza al devolver el Cristal de Vida; se cruza a las Dunas y se habla con Tamsa.
- El TODO del altar de portales de `docs/PENDING.md` queda hecho.
- Herramienta nueva: `tools/preview/capture_place.gd` hace una captura de un lugar del juego
  con el capítulo 1 terminado (`-- dunes`, `-- plaza -1,-7.5 nombre`, `--world`).

## v0.64.1 — Diseño propio para todas las armas avanzadas

Como los Colmillos de gel, el resto de las armas del Rey Limo ya tienen forma propia, modelada
en Blender por script (`tools/blender/<id>.py`, con las piezas comunes en `weapon_kit.py`):

- **Égida real**: espada de hoja ancha con un canal de gel, guarda en forma de corona y pomo
  en gota, y un **escudo propio** (rodela abombada con borde de gel, corona dorada en relieve y
  un umbo de gel). `WeaponData.offhand_model` sustituye al escudo redondo procedural.
- **Cuchilla del Rey**: mandoble de cuchilla con la punta en bisel, una veta de gel y tres
  trozos de la corona del Rey clavados en el lomo; guarda con dos ganchos.
- **Cetro gelatinoso**: asta de gel con anillos dorados, una corona de cinco puntas que abraza
  el orbe (brilla con el color del Éter) y una gota de gel que resbala por el asta.
- `HeroModel` acepta modelos propios también en el bastón y dos papeles nuevos de pieza:
  `Gold` (oro) y `Haft` (asta de gel del color de acento). Cada arma, de 280 a 480 triángulos.

## v0.64.0 — Pantallas de carga, series de golpes y el parpadeo del mago

- **Pantalla de carga con lo que está pasando.** Al cambiar de lugar ya no se queda la
  pantalla de un color liso mientras carga. Sale una cortina oscura con el texto de la acción
  («Entrando al mundo», «Entrando en la cueva», «Saliendo del templo», «Volviendo a la Plaza
  del Corazón», «Viajando a la fogata», «Volviendo a la fogata»…), seis cristales que se
  encienden en bucle y un consejo. Se quita sola cuando la escena nueva está montada
  (`SceneTransition`), y si algo fallara desaparece a los 15 s.
- **Series de golpes en todas las armas.** Cada golpe seguido tiene su animación. Las dagas
  pegan con la izquierda, luego con la derecha y rematan con un tajo cruzado de las dos. La
  espada remata con una estocada de verdad. El arco dispara dos flechas y la tercera es una
  **Flecha cargada** dorada que atraviesa y pega el doble. El bastón lanza dos descargas y la
  tercera es una **Triple descarga**: tres orbes en abanico.
- **El mago parpadea en lugar de rodar.** Con el bastón, esquivar es un teletransporte corto:
  desaparece en un destello violeta y reaparece unos metros más allá. Gasta maná en lugar de
  resistencia, tarda más en volver, y el mago ya no tiene barra de resistencia.
- **Línea dorada en el arco del portal del bosque.** En el móvil se veía una línea vertical
  fija sobre el arco (no sale en el ordenador). Las chispas del portal nacían en el origen
  del mundo, porque se precalentaban antes de colocar el portal: ahora van en coordenadas
  del portal. Además, el portal ya no tiene luz propia, porque el velo ya brilla solo. Es lo que
  diferenciaba este arco de la fogata, que se ve bien. Pendiente de confirmar en el móvil.
- El borde dorado de un foco de color ya no se dibuja dentro del color de otro foco.

## v0.63.1 — La onda dorada ya no tapa el mapa y el río con forma natural

- **El brillo amarillo era la onda dorada de la vuelta del color.** Es un anillo que crece
  desde la higuera, o desde Rama hasta 70 m. Su borde era una parte fija del radio, así que
  a 70 m medía unos 9 m: una franja amarilla que tapaba todo. Además, los diálogos pausan
  el juego y la onda se quedaba congelada a medio camino, fija en esa zona del mapa.
- Ahora el frente mide 1,3 m sea cual sea el tamaño (`ground_marker.gdshader`, parámetro
  `band`), es más transparente y termina aunque haya un diálogo abierto. La mancha de
  color que se abre tampoco se para. El brillo dorado que deja ese frente sobre lo que
  toca es más suave.
- **El río tiene forma de río.** Antes cada tramo era una tira recta: bordes de regla, una
  junta solapada en cada curva y una franja de barro oscuro recta fuera del agua. Ahora el
  agua es una cinta continua que sigue una curva suave por el cauce
  (`ForestLayout.river_samples`), con el ancho que varía algo (menos junto a los cruces).
  La corriente sigue la curva sin costuras y el borde del agua es irregular y suave.
- **Orilla natural.** El lecho de barro va sólo bajo el agua honda. Junto a la orilla, a
  través del agua poco honda, se ve la arena, y la arena del suelo sigue la curva hasta el
  agua. Las rocas y las piedras del fondo también se colocan sobre la curva.

## v0.63.0 — Agua viva

- **Un río con profundidad.** Turquesa en la orilla, azul hondo en medio y un toque verdoso,
  con degradados suaves en vez de bandas duras. La corriente se nota aunque la cámara esté
  quieta: dos capas que bajan a distinto ritmo, más deprisa en medio que en las orillas, y
  vetas largas muy suaves.
- **Brillos controlados.** Manchas de luz suaves y chispas pequeñas que bajan con el agua.
  Nada de franjas largas.
- **Orillas transparentes.** Junto a la orilla el agua se aclara y deja ver el lecho y unas
  piedras del fondo. En medio es opaca. La espuma de la orilla sale a trozos.
- **Espuma en los obstáculos.** Las piedras de los vados, los postes del puente y unas rocas
  nuevas que asoman en la corriente tienen un anillo de espuma, ondas que laten y una estela
  en hebras río abajo. Cada tramo del río sólo mira sus obstáculos, para que salga barato.
- **Rocío en los vados**: 6 gotas por vado, donde el agua choca con las piedras.
- **El héroe en el agua.** Al vadear se abren ondas en círculo a cada paso, y al entrar y
  al salir hay una salpicadura pequeña. Quieto en el agua también hace alguna onda suave.
  Enemigos u objetos podrán usar lo mismo con `WaterFX.ripple`.
- **El mismo agua en todas partes.** El estanque de la cascada, el del molino y el canal
  usan el mismo aspecto (colores, brillos, ondas); sólo cambian la corriente y la forma.
- **Calidad gráfica Baja**: el agua quita los brillos, la espuma de los obstáculos, las
  ondas y el rocío, y se queda con color y corriente.
- Por dentro: `WaterFX` (`scripts/world/water_fx.gd`) tiene el material compartido, los
  obstáculos y las ondas. El sombreador no lee la profundidad ni la imagen de la pantalla,
  que en el renderizador Mobile obligaría a copiarla en cada fotograma: la profundidad sale
  de la distancia a la orilla. Sin reflejos reales, olas en la malla ni simulación de
  fluidos.

## v0.62.1 — Beber pociones, cruzar el río y agua nueva

- **Se ve beber.** Al tomar una poción el héroe se lleva un frasco del color de la poción a
  la boca y echa la cabeza atrás. El gesto va en la mitad de arriba, así que se puede seguir
  andando, y lo que lleve en la mano izquierda se esconde mientras dura. La barra ya no salta
  de golpe: empieza a subir con el sorbo (0,4 s) y se llena en 0,9 s, con un destello.
  El paquete de animaciones no trae un gesto de beber, así que se calcula al empezar la
  partida a partir de la espera, con el esqueleto del héroe (`HeroClips.ensure_drink`).
- **El puente y el tronco se cruzan otra vez.** En la v0.61.0 la colisión del río se
  alargaba en cada tramo y tapaba el puente y el tronco; sólo se podía pasar por los vados.
  Ahora los tramos de colisión se cortan exactamente en cada cruce
  (`ForestLayout.river_collision_runs`). Un test lo comprueba en todos los cruces, y el
  smoke hace cruzar al héroe andando por el puente, el tronco y los dos vados.
- **Los vados parecen un camino.** Dos hileras de piedras planas juntas y algo escalonadas,
  cada una con su contorno, en una franja de 1,4 m a cada lado (antes 3 m de piedras
  sueltas). Los caminos que llegan a los vados se ajustaron.
- **Agua nueva en el río.** Fuera las crestas y destellos claros que desde arriba parecían
  un rayo de luz. Ahora es agua dibujada, al estilo de los juegos de móvil sencillos: tres
  bandas de color planas (honda, media y orilla) con el borde ondulado, y una red de espuma
  que baja con la corriente, más en las orillas. La espuma es una textura pequeña que se
  repite (256 px, generada por `tools/textures/make_water_foam.gd`); no hace falta Blender
  ni nada descargado. Sigue siendo un solo material para toda el agua.
- **El botón del cántaro lleva rótulo.** Pone «Savia» debajo y está algo más arriba, para no
  confundirlo con las pociones. Es el Cántaro de savia del templo (tecla F): sólo sale
  cuando ya lo tienes.

## v0.62.0 — Regeneración, pociones y la botica

- **La regeneración se nota.** El maná ya no vuelve a 6 por segundo: ahora son 1,2 + 0,04 por
  punto de Intelecto, siempre igual (en combate y fuera). Llenar la barra del mago lleva
  casi un minuto, así que lanzar habilidades se piensa. La vida se regenera también en combate:
  0,6 por segundo con cualquier arma, más la Vitalidad con espada o bastón. Las dos son
  estadísticas nuevas en la ficha («+x/s» junto a la vida y el maná) y se afinan en el equipo:
  regeneración de vida en la pechera, regeneración de maná en el collar.
- **Para recuperarse más deprisa**: pociones, descansar en una hoguera o volver a la Plaza.
  Antes cada escena empezaba con todo lleno, y bastaba cruzar una puerta para curarse. Ahora
  la vida y el maná se conservan al cambiar de escena y al cerrar la app.
- **Pociones de vida y de maná.** Dos frascos en el HUD, a la izquierda de la esquiva,
  con cuántas quedan y la espera. La de vida cura el 35 % y la de maná devuelve el 40 %. Entre
  una y otra del mismo tipo hay 8 s de espera. Se llevan como mucho 3 de cada una. No se
  gastan si ya está lleno, y no se reponen solas: las hogueras curan, pero no rellenan
  pociones. Las partidas anteriores empiezan con el cinturón lleno.
- **Botica junto a la forja de Bram** (la atiende él: no hay personaje nuevo). Un mostrador
  con estantería de frascos, alambique y letrero. Cada poción cuesta 20 de oro, y «Llenar
  todo» compra lo que falta. Mejoras con oro:
  - Potencia (150 / 400 / 900): vida 35 → 65 %, maná 40 → 70 %.
  - Capacidad (300 / 800): 3 → 5 de cada.
  - Destilado (600): 8 → 6 s de espera.
- Sólo oro: ni gemas ni pagos. La «Gacha / tienda» de docs/PENDING.md sigue sin hacer.

## v0.61.0 — Pulido: agua, puentes, luz, rocas y entradas

Lo que se vio probando en el móvil:

- **Ya no se cruza el río por el agua junto al puente.** Cada cruce abría un hueco seco de
  9 m de ancho, y el puente mide 2,6 m. Ahora el hueco es una franja con el ancho de lo que
  se pisa: el puente hasta sus barandillas, el tronco y el puente de raíces lo que miden, y
  los vados sus piedras (más anchos, porque se cruzan en diagonal).
- **Las peñas de los acantilados paran al héroe en la piedra.** Antes sólo chocaban con una
  franja estrecha a lo largo del acantilado y el héroe se metía dentro de la roca. Ahora cada
  peña tiene colisión con la forma de sus tres bloques. Junto a los derrumbes del cántaro las
  peñas se encogen para no tapar el paso, y el test del trazado cuenta las peñas.
- **Brillos amarillos y blancos.** Había dos causas:
  - Los móviles sin Vulkan usan OpenGL (el renderizador de compatibilidad). Ahí el sol se suma
    de otra manera y los caminos, la piedra y las fogatas se quemaban de blanco y amarillo.
    Además, lo pintado por vértice (rocas, puente, casas) salía casi negro. Los sombreadores
    lo corrigen sólo en ese renderizador, y con OpenGL el juego se ve ya como con Vulkan.
  - Las luces de fogatas, cofres y portales aportaban luz también fuera de su alcance y eran
    demasiado fuertes. Ahora se apagan con la distancia y se quedan en el 70 %. El velo de
    los portales también es más suave.
  - El registro de partida apunta con qué dibuja el móvil (Vulkan u OpenGL) y su tarjeta
    gráfica.
- **Agua más real.** El río es más hondo y oscuro en medio, y más claro y turquesa en las
  orillas. Tiene manchas que bajan con la corriente (más rápida en el centro), rizos finos,
  destellos sueltos y espuma rota en las orillas. Debajo hay un lecho de barro que asoma como
  orilla mojada. Los vados tienen menos piedras y más sueltas.
- **Entrada de la cueva**: ya no es el arco de los portales. Es una boca oscura metida en un
  montículo de peñas, con dintel de roca, colmillos de piedra, raíces colgando, musgo, setas
  de luz a los lados y tierra pisada.
- **Entrada del templo**: hueco oscuro de la puerta, basas y capiteles, entablamento y
  cornisa, alas a los lados, el emblema de la hoja sobre la puerta, dos pebeteros con llama
  verde, hiedra que cuelga, una columna rota y losas hasta el camino.
- **Estabilidad**: el smoke fallaba a veces en el Salto del Juicio, porque el limo saltaba
  justo cuando caía el héroe. Ahora se queda quieto en esa prueba.
- Otro arreglo de carga: el test del trazado y los trozos del bosque preguntan miles de veces
  si un punto está en un cruce. La lista de cruces se guarda en caché.

## v0.60.0 — Secundarias y la Prueba de la Penumbra (fase 5 del brief, segunda parte)

- **Tres misiones secundarias del final** (`SideQuests`, `SideProps`):
  - **El canal del molino** (Rama, tras «Semillas perdidas»). Con el molino de la cascada ya
    girando, hay que abrir en orden las tres compuertas de un canal de piedra que baja por el
    escarpado. Si se abre una antes de tiempo, Lumo avisa de que aún no llega el agua. Con la
    tercera, el agua llena la **Alberca vieja**: una rueda sube su reja y deja pasar a un
    rincón cercado de raíces con un cofre épico.
  - **Los miradores de Sefi** (Sefi, tras su mapa): seis miradores con un banderín azul, uno
    por zona. Cada uno da un cofre y descubre en el mapa los cofres escondidos que hay a menos
    de 60 m.
  - **La Prueba de la Penumbra** (Lumo, al acabar la región). Es un círculo de piedras con
    runas al noroeste, cerrado por raíces. Pide nivel 10. Al tocar la piedra se cierran los
    barrotes y salen cinco oleadas de niveles 10–12, con jefes de grupo mezclados. Si el héroe
    cae, la prueba se puede repetir. Superarla da el título **Vencedor de la Penumbra** y un
    cofre épico (sin gemas: la economía de gemas ya está en su tope).
- **Campamentos del final más mezclados**: cinco campamentos del exterior pasan a tener
  tipos mezclados, y dos de ellos ganan un jefe de grupo (*Lobo alfa* al oeste y
  *Espectro mayor* en la Ciénaga). El bosque sigue acabando en el nivel 8.
- **Tiempo de juego por tramos** (`TimeBudget`, `tools/region/time_budget.gd`): cuenta los
  minutos de cada actividad y lo que se tarda en caminar. Un test pide que la región dure
  entre 2 y 3 horas; ahora sale **≈ 2 h 47 min**.
- **Experiencia**: nuevo tramo «Secundarias y la Prueba», de 1 474 XP. La región acaba en el
  nivel 11, muy cerca del 12.
- El decorado deja libres el canal, la alberca, los miradores y el círculo, sin árboles
  encima.
- Piezas nuevas con su hoja (`tools/preview/side_pieces.gd`): compuerta con palanca,
  mirador y círculo de la Penumbra.

## v0.59.0 — El cántaro fuera del templo (fase 5 del brief, primera parte)

- **Siete semilleros nuevos fuera del templo** (`SapSpots`). Sólo se riegan con el Cántaro
  de savia, así que hay que volver al bosque y a la cueva después del templo:
  - **Recodo del río**: un puente de raíces cruza el río hasta un rincón cercado de raíces
    gigantes (cofre raro).
  - **Cámara sellada de la Ciénaga**: la raíz aparta la roca que tapa el hueco (cofre épico).
  - **Cornisa de la Cresta** y **Lo alto de la cascada**: una raíz trepa por un derrumbe del
    acantilado (cofre raro y cofre épico).
  - **La sima de la cámara honda** (cueva): una raíz baja a un piso nuevo.
- **Las Raíces hondas** (piso 1 de la cueva, niveles 9–12), tres salas:
  - **Llegada**, con la raíz para volver a subir y una reja que deja ver el corazón.
  - **Sala de las raíces**: se llega por un puente de raíces sobre una sima y es una sala de
    reto, con tres oleadas y jefes de grupo. Su premio es un cofre raro.
  - **Puzzle de dos pasos**: el semillero de la sala de las raíces trepa por dentro de la
    pared y levanta la reja de la llegada. Detrás está el **corazón de raíz**, con sus
    guardianes, un cofre épico y un destello escondido de 10 gemas.
- **Lumo** avisa del primer semillero seco que se ve con el cántaro y dice qué abre cada uno.
  Los semilleros pendientes salen en el minimapa y en el mapa.
- **Trazado**: el test del exterior comprueba que se llega a cada semillero sin el cántaro,
  que lo que guardan no se alcanza sin la raíz y que con ella sí.
- **Experiencia**: nuevo tramo «Cántaro y Raíces hondas», de 449 XP. La región acaba en el
  nivel 11 (antes, 10), sin tocar la curva.
- **Arreglo de rendimiento en el bosque**: al cargarlo, un fallo en el precalentamiento
  dejaba todo el decorado sin recortar. Con el arreglo, las llamadas de dibujo bajan de
  ~380–440 a ~190–290 en los mismos sitios.
- Otro arreglo: los pétalos de la floración ya no dan error si se sale del bosque antes de
  que acabe.
- Piezas nuevas con su hoja (`tools/preview/sap_outdoor_pieces.gd`): puente de raíces, sima
  cerrada y abierta, roca y derrumbe sin marco, y el corazón de raíz.

## v0.58.0 — Descargas de actualización que sobreviven al segundo plano

- **En Android, el `DownloadManager` del sistema** (llamado desde GDScript con
  `JavaClassWrapper`): la descarga del APK o del parche sigue aunque el jugador minimice, bloquee
  el móvil o Android congele o cierre el juego, con su notificación de progreso. Al volver, el
  diálogo enseña el progreso real; si el juego se cerró, «Continuar» recupera la misma descarga.
  «Seguir jugando» la deja terminar sola. Misma comprobación de SHA-256 de `update.json`.
- **Respaldo propio reanudable** (PC, o si el sistema falla): hilo propio, archivo parcial y
  cabecera `Range`; un corte o un cierre ya no obligan a empezar de cero. Reintentos solos y
  reconexión inmediata al volver a la app. «Pausar» conserva lo bajado.
- Sin cambios nativos ni de manifiesto: se distribuye como parche. El código Java sólo se ha
  probado con un `DownloadManager` falso: **probar en un móvil** antes de dar por cerrada la tarea.

## v0.57.2 — Pelea con el Ciervo más ligera (rendimiento)

- **Enemigos con menos mallas**: las piezas que cuelgan del mismo pivote y comparten material
  se funden en una (`ModelMerger`), con los mismos triángulos y el mismo aspecto. Ciervo 41 → 25
  mallas, lobo 20 → 13, espectro 22 → 14, escarabajo 18 → 13.
- **Sombras del templo**: un lote de sombra por pieza para todo el piso en lugar de uno por
  celda: de 33 a 16 llamadas.
- **Diálogo en lote** (`CanvasBatch`) y chispas de la coraza de brasas más espaciadas.
- **Templo**: el recorrido queda en 110–156 llamadas; el peor fotograma de la pelea con el
  Ciervo (jefe, tres lobos, diálogo y chispas), de ~550 en la v0.57.0 a ~165–177.

## v0.57.1 — HUD en lotes (rendimiento)

- **Llamadas de dibujo del HUD: de ~307 a ~30.** Cada círculo, arco, polígono y caja
  redondeada era una llamada; ahora cada control del HUD junta sus figuras en un solo lote
  de triángulos (`CanvasBatch`). Lo usan los botones, el joystick, el retrato, las barras, el
  minimapa, el objetivo, los avisos, la barra del jefe, las barras de los enemigos, el panel
  del objetivo, el aviso de interacción, la flecha del objetivo y el botín.
- **Total del templo: de ~393–560 a ~115–230 llamadas.** Fuera de combate queda dentro del
  presupuesto de 150; en la pelea con el Ciervo el resto es 3D (jefe, avisos en el suelo y
  partículas).
- Mismo aspecto: comparado píxel a píxel antes y después; sólo cambian bordes suavizados.
  Las polilíneas llevan inglete en los codos para que las flechas no se estrechen.

## v0.57.0 — Puzzles encadenados, retos y el Ciervo con el cántaro (fase 4 del brief, tercera parte)

- **Puzzles entre salas y pisos**:
  - **Tragaluz**: los espejos del piso 3 no tienen luz hasta girar la manivela del mirador,
    en otra sala. Lumo lo avisa si se tocan los discos a oscuras.
  - **Sumidero y poza**: en la sala del tesoro del piso 2 se quita el tapón de un sumidero;
    la savia baja y vacía la poza de la sala del mapa del piso 1, justo debajo, que esconde
    un cofre épico.
  - **Raíz que baja del techo**: el semillero de la reja de la galería pasa al piso 2. Su
    raíz atraviesa el suelo y levanta la reja del piso 1 (vuelta atrás obligada para el atajo).
- **Tres salas de reto más**, una por piso: la del mapa (piso 1), la de las raíces (piso 2,
  con un Escarabajo coloso) y la de la guardia (piso 3, con un Lobo alfa). Sus campamentos
  se quitan y dan el mapa, un cofre raro y otro cofre raro nuevo. Las oleadas pueden traer
  un jefe de grupo.
- **El Ciervo de Ceniza usa el cántaro**: cada 15 s (10 s en furia) se cubre de **brasas** que
  paran el 85 % del daño. El chorro de savia las apaga y lo deja aturdido 3 s. A los jefes
  el chorro no los ata: sólo les quita la coraza. Lumo lo explica la primera vez.
- **Experiencia**: con los retos nuevos el templo da 3 408 XP. La región sigue acabando en el
  nivel 10 (`tools/region/xp_budget.gd`), sin tocar la curva.
- **Duración estimada** del templo: unos 50–60 min. Son 27 salas, 6 retos, 2 jefes, 6 puzzles
  y vueltas atrás. Es una estimación por contenido, no una partida cronometrada.
- **Llamadas de dibujo**: medido por separado, el templo cuesta en 3D unas 55 llamadas más
  ~30 de sombras, dentro del presupuesto de 150. Las ~300 restantes del contador son el
  lienzo 2D del HUD, y pasan igual en todas las zonas: queda como tarea aparte.
- Piezas nuevas con su hoja (`tools/preview/chain_pieces.gd`): manivela, sumidero (cerrado y
  abierto) y poza.

## v0.56.0 — El Cántaro de savia (fase 4 del brief, segunda parte)

- **El objeto del templo**: un cántaro de barro con una ventana por la que brilla su
  núcleo de savia. Lo guarda el Rey Limo: al vencerlo aparece en un pedestal de su sala.
  Tiene botón propio junto a la esquiva (tecla F en escritorio).
- **Semilleros**: regados con el cántaro (con el botón o tocándolos), crece una raíz viva
  que abre el paso de al lado:
  - una **sima**: puente de raíces;
  - un **muro derrumbado**: una raíz en arco por la que se trepa;
  - una **roca**: la raíz la aparta;
  - una **reja**: las raíces trepan por los pilares y la levantan.
- **Vuelta atrás**: en el piso 1 la sala de las columnas queda tras una sima (con un cofre
  raro nuevo) y la galería gana un atajo con reja hasta las antorchas. En el piso 2 la sala
  de los ecos queda tras un muro. En el piso 3 el camino principal pasa por una roca y el
  ala opcional por una sima (otro cofre raro).
- **En combate**: el chorro ata con raíces a los enemigos de delante unos segundos y rompe
  la coraza de los escarabajos del piso 3, que paran la mitad del daño mientras la tienen.
- **Partidas de antes**: quien ya venció al Rey encuentra el cántaro en su pedestal, y quien
  venció al Ciervo ya lo tiene. El test sin atascos ahora sabe del cántaro: los pisos 1 y 2
  se acaban sin él; el 3, no.
- Piezas nuevas con su hoja (`tools/preview/sap_pieces.gd`): cántaro, semillero, sima,
  muro derrumbado, roca, reja y raíces que atan.

## v0.55.0 — El templo como mazmorra (fase 4 del brief, primera parte)

- **Pisos de 54 × 54 m con nueve salas** (rejilla de 3 × 3, `TempleLayout`) unidas por
  puertas en muros bajos: se llega a la sala más cercana a la cámara y la escalera está en
  la del fondo. Cada sala tiene nombre en el mapa.
- **Llaves pequeñas, llave grande, mapa y brújula** en cofres propios. Las llaves abren
  portones con candado (se gastan); la grande, la puerta del Ciervo de Ceniza. El mapa del
  templo dibuja todas las salas (sin él, sólo las pisadas) y la brújula marca los cofres y
  la sala del jefe. El panel del mapa dice qué se lleva.
- **Salas de reto**: una por piso; al entrar se cierran con barrotes de piedra hasta vencer
  dos o tres oleadas, y entonces aparece su cofre (la llave del piso). Las salas del Rey Limo
  y del Ciervo también se cierran mientras dura la pelea.
- **Los tres puzzles** (antorchas, bloques, luz) pasan a su sala y su sello es una puerta de
  raíces; los jefes despiertan al entrar en su sala. Nueve campamentos (dos con jefe de
  grupo) y cofres extra por las salas.
- **Sin atascos**: un test recorre todos los órdenes posibles de gastar las llaves de cada
  piso. Las partidas de antes conservan lo hecho (las puertas de lo ya vencido se abren
  solas) y la flecha de guía va de puerta en puerta.
- Piezas nuevas (`TempleDoor`): portón con candado, puerta del jefe con astas de brasa y
  barrotes; tres mallas y un material por puerta. Hojas con `tools/preview/temple_pieces.gd`.

## v0.54.0 — Contenido y dificultad del bosque (fase 3 del brief, tercera parte)

- **Jefes de grupo**: 7 campamentos llevan al frente un jefe con corona de brasas (lobo alfa,
  escarabajo coloso, champiñón anciano, espectro mayor): más vida, daño y experiencia, rango
  élite y su botín. Variantes de los cuatro tipos base, sin especies nuevas.
- **19 campamentos** en el exterior (4 nuevos) y 4 en la cueva.
- **Atajos que se abren al volver**: un tronco que cae sobre el río y dos raíces secas que se
  queman con el farol, cada una entre murallas de raíces. Sólo se abren desde su lado.
- **Secretos fuera del camino**: tres destellos con su corro de setas y tres cofres que el
  mapa no marca hasta pasar cerca.
- **Tres secundarias**: *Jefes de manada* (Sefi), *Luz para la Hondonada* (Rama, con setas de
  luz) y *Atajos del bosque* (Lumo).
- **Ritmo**: `XpBudget` suma la experiencia por tramos; los enemigos base dan la mitad y el
  bosque deja al héroe en el nivel 8 y la región en el 10 (la curva no cambia).
- Herramientas: `render_preview.gd --leader`, `tools/preview/region_extras.gd` y
  `tools/region/xp_budget.gd`. Detalle en `docs/REGION1.md` y costes en `docs/ASSETS.md`.

## v0.53.0 — Piezas propias de cada subzona (fase 3 del brief, segunda parte)

- **Piezas nuevas** en `PropFactory`, hechas con el bucle de la skill de arte (hoja antes y
  después de cada una): **setas gigantes** con lunares, láminas y pie con bulbo (Hondonada),
  **pino de ceniza** ralo y pajizo con la punta pelada (Cresta), **árbol muerto** retorcido
  con raíces y ramas que salen del tronco (Ciénaga y bosque marchito), **peñas** de bloques
  de seis caras para los acantilados (antes, esferas estiradas de 10 m), **charcos** con
  orilla de barro y reflejo, **espadañas** y **tocones** con raíces y anillo.
- **Una instancia por pieza**: cada pieza lleva sus colores en los vértices
  (`PropFactory.painted`), así un pino o un árbol muerto pasan de 4–5 instancias a una.
- `tools/preview/forest_pieces.gd`: hojas de vista previa de las piezas del bosque con el
  mismo código que los trozos. Costes en `docs/ASSETS.md`.

## v0.52.0 — El mapa grande de la región 1 (fase 3 del brief, primera parte)

- **Exterior de 240 × 200 m** (antes 80 × 80) que se carga por trozos de 16 m alrededor del
  héroe (`ChunkStreamer` + `ForestDecor`, en hilos aparte): suelo, árboles, hierba, rocas,
  acantilados y bordes. Se dibujan unos 200 000 triángulos por fotograma (antes 4,6 M) y no
  hay tirones al andar ni al viajar.
- **Trazado hecho a mano** (`ForestLayout`): caminos entre subzonas, un **río** con un
  **puente** y dos **vados**, **acantilados** (la Cresta en alto con tres subidas, un escarpe
  y la pared de la cascada), **raíces gigantes** caídas y **zarzas** de Penumbra que cierran
  un atajo (rodando se pasan). Una prueba recorre el mapa y comprueba que se llega a todo.
- **Siete subzonas**: las cuatro de antes, más grandes y separadas, y tres nuevas con su
  fogata y su estilo de decorado: **Hondonada húmeda** (setas azul-violeta y niebla; la
  segunda higuera y el nido de alimañas), **Cresta de ceniza** (pinos secos y rocas, lobos)
  y **Ciénaga de raíces** (árboles muertos, charcos y juncos; la tercera higuera, sus focos y
  la Raíz Apagada). Todo conserva sus ids: las partidas guardadas siguen valiendo.
- **15 campamentos** (5 nuevos en las subzonas nuevas).
- **Minimapa, mapa grande y panel de viaje** con el mapa rectangular, caminos, río,
  acantilados y raíces.
- **Plaza, claro, cueva y templo**: los lotes grandes de decorado se parten en celdas de
  16 m y la cámara deja fuera lo que no ve (Plaza: de 1,31 M a 0,74 M triángulos).
- Las piezas de decorado nuevas (setas, pinos secos, charcos…) llegan en la v0.53.0; los
  atajos, secretos, jefes de grupo y el ajuste de experiencia, en la v0.54.0.

## Prueba técnica: mapa por trozos (fase 2 del brief, sin versión)

- Prototipo aparte, sin uso en el juego: `ChunkStreamer` (trozos de 16 m que se generan
  en el WorkerThreadPool y se liberan por distancia), `ForestChunks` (bosque de prueba con
  las piezas y materiales del juego) y un banco de pruebas en `tools/streaming/`.
- Resultados y propuesta en `docs/STREAMING.md`: un mapa de 384×384 m cuesta por
  fotograma lo mismo que uno pequeño, se entra en 16 ms y ocupa 3,4 MB, sin tirones. De
  paso: el bosque actual dibuja 4,6 M de triángulos por fotograma porque sus MultiMesh
  abarcan todo el mapa y nunca quedan fuera de cámara.

## v0.51.0 — Arreglos de base de la región 1 (fase 1 del brief `docs/prompts/region1_expansion.md`)

- **Mochila sin límite de verdad**: ya no se vende nada al recoger (la venta automática
  salía como un falso «Mochila llena»). La venta rápida a mano se queda. Guardado formato
  10: borra la preferencia antigua y Lumo avisa una vez a quien la tenía puesta.
- **Prólogo pausado**: cada consejo de Lumo en el prólogo pausa hasta tocarlo, y los
  anuncios de funciones nuevas («¡Nuevo!») pausan siempre: ya no te pegan mientras lees.
- **Guías paso a paso** (`Guides`): la primera vez que se abre algo, la pantalla se
  oscurece salvo el botón que toca, con un globo que dice qué hacer; lo demás no responde.
  Equipo (menú → Inventario → la pieza → «Equipar»), truco y golpe fuerte, atributos y
  talentos, forja, fusión, mapa y viaje entre fogatas. Cada una sale una vez y se puede
  saltar; si un viaje la corta, vuelve a la cola.
- **Jefes**: el Guardián de gel es el único jefe del prólogo (cierra el claro, enciende el
  portal y abre atributos y talentos; la habilidad principal se abre en nivel 2). La
  **Raíz Apagada** pasa a ser el subjefe del bosque: brota con su nombre en pantalla junto
  a la tercera higuera al quemar los tres focos de «Savia corrupta» (el templo ya tenía al
  Rey Limo y al Ciervo; el bosque no tenía ninguno, y ella es la fuente de la Penumbra).
  Más vida y daño para su franja de nivel. Las partidas a medio prólogo siguen con el
  portal; quien ya acabó «Savia corrupta» la encuentra una vez en su guarida.
- **Modelo de la Raíz** (primera prueba de la skill de arte): núcleo de Penumbra en el
  corte de arriba (lo que más ve la cámara alta) y grietas violetas; de 19 254 a 1 754
  triángulos y de 15 a 12 mallas.
- **Rarezas como en otros ARPG** (`docs/EQUIPMENT.md` §2b): tope de calidad por región
  (`GearForge.quality_cap`: Épica en la región 1, Legendaria al acabarla, Mítica más
  adelante) en fusión, Ascender, cofres de gemas y `WeaponFusion`. Cofres épicos: arma Rara
  (Épica el 10 %). Las esquirlas dan su anillo en Épica. El cofre del gran secreto de la
  cueva sólo aparece al examinar un destello escondido. El cofre Legendario de la tienda
  está cerrado hasta acabar la región.
- Pruebas: la comprobación del joystick «el héroe se queda quieto al soltar» ya no falla a
  ratos (miraba la Y de la gravedad tras 3 fotogramas que en headless podían no traer
  física).

## v0.50.8 — Hojas de vista previa y guía de arte

- `tools/preview/render_preview.gd`: fotografía un héroe, arma, armadura, enemigo, PNJ o
  cualquier modelo con la luz, el sombreado y la cámara del juego, en cuatro vistas más la
  isométrica a tamaño real, e imprime triángulos, mallas y materiales.
- Skill de arte (`brilloria-art`): estilo, materiales, paleta, lectura desde la cámara alta
  y presupuesto móvil.
- Capuchas sin grietas en la nuca y los lados.
- Colmillos de gel con forma propia, modelados en Blender por script
  (`tools/blender/royal_fangs.py`).

## v0.50.7 — Waypoint también dentro, y cofres que se celebran

- Waypoint (`RegionDirector.objective_point`): ahora también dentro de la cueva y del
  templo. Lleva a cada semilla por separado (la más cercana), y por la ruta: desde fuera,
  a la puerta; dentro, a la salida o a la escalera del piso que toca; en la cueva, si lo
  que buscas está en la galería alta, primero a las raíces. En el templo señala el mural,
  los bloques, la sala del Rey, los espejos, el corazón y el altar según el paso.
- Sin objetivo que señalar, la flecha lleva a la esquirla de la que habló Sefi (que sale
  también en el minimapa) o a una ya vista y no recogida.
- Cofres: el común se abre al momento; los demás tiemblan antes (más cuanto mejor) y al
  abrirse sueltan columna de luz de su color, onda y monedas, y de ellos sube el nombre
  de la mejor pieza con su calidad (sustituye al aviso de arriba, que se solapaba). El
  épico tiene fanfarria; el legendario, fanfarria más larga, cámara lenta, la música
  bajada, temblor de cámara y vibración.

## v0.50.6 — La vuelta del color se siente y pistas en los puzzles

- Al despertar una higuera (y al volver el color a todo el bosque): una onda dorada
  recorre el suelo justo en el borde del color que se abre, llueven pétalos, suena un
  acorde propio (`bloom_fig` / `bloom_forest`, generado) con la música bajada
  (`Sfx.duck_music`), un instante a cámara lenta, vibración, Lumo lo celebra y se
  animan los pájaros. El aviso pasa a «La higuera despierta (n/3)» (no cabía).
- Pistas de Lumo en los puzzles (`RegionPuzzles.Hints`): según los intentos fallidos
  (antorchas en mal orden, bloques atascados o reiniciados, giros de disco y tirones de
  palanca sin resolver) llegan hasta tres pistas, cada vez más claras; la última de la
  cascada calcula qué palancas faltan desde como está. Los intentos se guardan en la
  partida y cada pista queda en el registro de partida.

## v0.50.5 — Trepar de verdad y sonido ambiente

- Raíces de la cueva: el héroe ya no aparece arriba tras un fundido a negro. Sube
  andando por la raíz central (la misma curva que la dibuja, `CaveBuilder.vine_point`),
  con un balanceo a cada paso, hojas que se sueltan y crujido de hojas, y baja igual.
  Mientras trepa no se controla ni choca (`Player.scripted`).
- Sonido ambiente (`Ambience`, sonidos de `tools/audio/gen_ambience.py`, bus de Efectos):
  - Bosque gris: viento seco y apagado, algún graznido y crujido de madera. Al despertar
    las higueras pasa poco a poco a brisa con hojas y pájaros.
  - Cascada: agua en 3D junto al salto, más fuerte cuando el agua vuelve a la vida.
  - Cueva: zumbido grave y gotas con eco. Templo: aire hueco, campanas lejanas y piedras.

## v0.50.4 — Registro de partida

- `PlaytestLog` (scripts/session/playtest_log.gd): apunta en el móvil, junto a la
  partida (`playtest.json`), cómo va la partida real para afinar la región 1. No envía
  nada a ningún sitio.
  - Rendimiento por lugar (Bosque, Cueva, Templo · piso N): FPS medio y mínimo, % del
    tiempo por debajo de 30 y tirones (> 40 ms) con su causa (`PerfMonitor.mark`). Los
    3 s tras cargar un lugar no cuentan.
  - Misiones: inicio, fin, duración, nivel al empezar y al acabar, muertes mientras.
  - Niveles e hitos con su momento; muertes con lugar, posición, nivel y quién te golpeó.
  - Fallos de puzzle (antorchas en mal orden, bloque atascado, palanca de reinicio).
- Ajustes → «Registro de partida»: resumen legible, «Copiar» (al portapapeles, para
  pegarlo en un mensaje) y «Vaciar» (empezar de cero antes de una prueba).
- El test del brillo de cofres no llegaba a comprobar nada (en los tests unitarios
  `_ready` no salta solo); ahora sí.

## v0.50.3 — Arranque directo a la pantalla de carga

- El splash de Godot ya no es el icono: es el primer fotograma de la pantalla de carga
  (la ilustración del portal en penumbra), generado por `tools/branding/render_icons.gd`.
  Al abrir el juego se ve directamente la carga. No se toca `project.godot`.
- Cambia la huella nativa (el splash va en el APK): esta versión pide instalar APK nuevo.
- Sin cartel de controles en el centro al entrar a cada zona (el prólogo ya los explica).
- Bram, por fin, en su forja: un tejón herrero junto al yunque (`BramModel`) que da
  martillazos de vez en cuando. La forja se abre hablando con él («Hablar con Bram») y
  lleva la «!» cuando una misión te manda con él.
- Viaje rápido con mapa: la fogata abre el mapa de la región (con caminos y la
  orientación de la cámara) y cada fogata es un pin; se toca y se pulsa «Viajar». Las de
  la cueva y el templo están en su entrada; las no descubiertas salen como «?». El altar
  de la aldea añade el portal a la Plaza (`TravelPanel`).
- Bosque: tres caminos nuevos (este: aldea → cascada; sur: higuera → aldea; oeste:
  cueva → templo).
- Bordes de todos los mapas exteriores: hilera continua de rocas y matas justo tras el
  muro invisible, un talud bajo y hierba oscura fuera (`ArenaBuilder._build_edge_wall`).
  Antes llegabas al borde y parecía que se podía seguir.
- Agua animada (`shaders/water.gdshader`, un material para todo): el estanque tiene ondas
  que salen del centro, brillos y espuma en la orilla; el canal, corriente que avanza
  hacia su compuerta; la cascada, hilos que caen y espuma abajo. Gris con la Penumbra,
  azul al volver la vida, y el vaciado del estanque encoge también la espuma.
- Raíces de la cueva: ya no son tres cilindros rectos. Salen del suelo como una maraña,
  se arquean sobre la sima y se clavan en la pared, con nudos, hojas y lianas colgando.
  Al trepar se sueltan hojas.

## v0.50.2 — El bosque gris se lee mejor

- Caminos: con la Penumbra, la hierba se oscurece, el borde del camino se marca y el
  centro guarda algo de su tono cálido (`ground.gdshader`; `apply_penumbra_dim`).
- Lo que se puede usar brilla: anillo dorado que late en el suelo bajo cofres, semillas,
  esquirlas, higueras, hogueras, nodos de corrupción, palancas, antorchas, discos, raíces
  de la cueva y el cristal (`Interactable.glint`). Se apaga al gastarse. Un solo
  material compartido y el pulso en el shader: sin partículas ni coste de CPU.
- Pisos 2 y 3 del templo: losas sueltas, columnas caídas, escombro y musgo (mismo lote
  de mallas, sin luces).

## v0.50.1 — Textos que no se cortan

- El objetivo de la misión pasa a dos líneas si no cabe (antes se cortaba).
- Los nombres largos de los talentos encogen o se parten en dos líneas.
- La distancia del waypoint va siempre más allá de la flecha, sin taparse con el héroe.
- `tools/items/make_armor.gd` ya no borra el aspecto de las piezas ni quita del catálogo los
  trajes iniciales de cada clase: sólo actualiza lo que define.
- Sistemas pendientes guardados como referencia en `docs/PENDING.md` (prompt 6).

## v0.50.0 — Misiones, progresión y botín (prompt 5)

- **La maestría mejora, no desbloquea**: cada nivel da a las habilidades de su arma +5 % de daño
  (ya lo hacía) y ahora también −3 % de recarga. Las cinco variantes de habilidad pasan al árbol
  de talentos (un nodo de 1 punto por rama; la rama sigue costando 42). Quien tenía una variante
  elegida conserva su nodo y recibe un punto de talento extra (guardado formato 9).
- **Mapa**: el objetivo de una misión principal es una estrella; el de una secundaria, un rombo.
- **Gemas**: sin cambios, sólo de logros, esquirlas y secretos (fuentes raras, 260 en total
  hasta ahora). Test que lo vigila.
- Panel de misiones, waypoint, nivel máximo 80 y región 1 → nivel 10–12 ya estaban (v0.48–v0.49).
- **Pendiente, marcado en el código como `TODO(prompt 5, pendiente…)`** y sin implementar:
  jefe semanal por zona, misiones diarias (pestaña y gemas), nodos mixtos de talentos, sets
  de armadura avanzados, altar de portales entre regiones, gacha/tienda ampliada y curva fina
  de XP y atributos por tramos. Detalle (prompt 6) en `docs/PENDING.md`.

## v0.49.0 — Región 1: Bosque sin color (prompt 4)

Rehace el capítulo 1 desde cero (detalle en `docs/REGION1.md`).

- **Mapa semiabierto**: aldea de Rama (nueva base, con altar a la Plaza), bosque marchito,
  cascada gris y claro de la higuera, más dos interiores: la cueva de raíces (dos niveles) y el
  templo de tres pisos.
- **Fogatas de viaje**: se descubren al pasar; desde una se descansa o se viaja a otra descubierta.
- **Historia secundaria de las higueras** (5 misiones encadenadas): semillas, alimañas y focos de
  Penumbra despiertan las tres higueras y abren el templo.
- **Templo**: antorchas en el orden del mural, bloques sobre placas (el pesado, rodando) y espejos
  de luz. Rey Limo (llave) y Ciervo de Ceniza (Cristal de Vida).
- **12 esquirlas** (gemas cada una; todas: +10 % de vida máxima) y **cofres** común, raro, épico y
  legendario. Tres piezas únicas legendarias.
- **Misiones**: pestañas Principales y Secundarias y botón «Seguir». **Waypoint**: flecha con la
  distancia hacia el objetivo seguido (no en interiores).
- **Logros con título**: se elige en el códice y se ve en el panel del héroe.
- Las partidas que habían terminado el capítulo anterior lo dan por hecho; las que iban a medias
  empiezan la región. Pip, el reto de Lumo y el santuario desaparecen.

## v0.48.1 — Correcciones del capítulo 1 (prompt 3)

- **Joystick pegado**: el héroe seguía andando (casi siempre hacia abajo) si se soltaba el dedo
  mientras se abría un diálogo, un cofre o un menú. El joystick y el botón de ataque se sueltan al
  pausar, ocultarse o cambiar de pantalla, y un toque nuevo con el mismo dedo ya no los deja pegados.
- **Empujones**: rodar y las habilidades que atraviesan (Danza de sombras, Ejecución, acometidas,
  Salto del Juicio) ya no desplazan a nadie. Jefes y subjefes no retroceden con nada.
- **Peinado y barba independientes**: cinco peinados para los dos sexos (Rapado, Corto,
  Despeinado, Coleta, Largo), barba para el héroe (Completa o Perilla), y ocho colores naturales
  para el pelo y la barba por separado. Las cejas toman el color del pelo. Rostro fijo por sexo.
  Las partidas guardadas conservan su aspecto.
- **Cascos y capuchas sin huecos**: ya no se recorta la cabeza. Con capucha, yelmo o gorro de oso
  se oculta el pelo y se ve la cara completa; con máscara, tampoco la barba. El sombrero de mago
  sólo deja ver el pelo largo (los demás peinados lo atravesaban).
- **Códice de armas**: cada arma muestra todos sus niveles de maestría (1 a 5) con lo que da cada
  uno, el nivel actual, la experiencia y la variante que abre. La sección se desplaza: antes las
  tarjetas se cortaban.

## v0.48.0 — Sistema de combate (prompt 2)

- **Números de daño por tipo**: blanco normal, amarillo con ventaja (enemigo en su ventana de
  castigo o bonificación de la pasiva), azul elemental y rojo crítico, más grande y con rayo.
- **Sensación**: *hitstop* de 0,05 a 0,1 s, sacudida sólo en críticos y ultis, partículas de impacto
  propias de cada arma (chispas, polvo y astillas, motas mágicas).
- **Guardia del escudo**: 25 % de probabilidad de bloquear del todo un golpe frontal. Es el único
  bloqueo del juego y no hay bloqueo activo.
- **Enemigos en campamentos fijos**: no aparecen sin parar. Vuelven al descansar en una hoguera, al
  morir o al entrar desde la Plaza. Las hogueras encendidas sirven para **descansar** (cura y repone).
- **Muerte**: se reaparece en la última hoguera (o en la Plaza) y se pierde el 30 % del oro y los
  materiales de la incursión, nunca equipo.
- **Cuatro enemigos nuevos en el bosque**:
  - **Lobo de ceniza**: en manada; mordisco y zarpazo, y se abalanza con aviso.
  - **Escarabajo acorazado**: cornada; caparazonazo y embestida con aviso.
  - **Champiñón saltarín**: cabezazo, nube de esporas con aviso y se entierra.
  - **Espectro de raíz**: sale del suelo; latigazo, raíces bajo el héroe con aviso, y se mueve
    bajo tierra.
- **Limos y hongos** tienen ahora un ataque rápido sin aviso; sólo los fuertes se marcan en el suelo.
- **Escalado suave por zona** (+7 % vida y +5 % daño por nivel, con tope por zona). Ningún golpe
  quita más del 40 % de la vida.
- **Experiencia**: la región 1 lleva al nivel ~10–12.
- **Afinación de armas**: seis opciones propias por estilo.
- **Sonidos nuevos**: habilidad y ulti para cada arma, y apertura de cofre (antes usaba el de subir
  de nivel).
